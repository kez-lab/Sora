import Foundation
@preconcurrency import AVFoundation
import CoreAudio
import AudioToolbox

/// Default macOS on-device microphone capture backend implementing `AudioCaptureServiceProtocol`.
/// Records 16 kHz mono 16-bit PCM WAV directly with CoreAudio input device binding.
public final class AVAudioCaptureService: AudioCaptureServiceProtocol, @unchecked Sendable {
    private let stateLock = NSLock()
    private var audioEngine: AVAudioEngine?
    private var outputFile: AVAudioFile?
    private var activeURL: URL?
    private var activeSampleRate: Double = 16_000
    private var timerTask: Task<Void, Never>?
    private var isRecording = false
    private var isPaused = false
    private var accumulatedDuration: TimeInterval = 0
    private var segmentStartDate: Date?
    private var eventHandler: (@Sendable (AudioCaptureEvent) -> Void)?

    public init() {}

    public func permissionStatus() -> AudioPermissionStatus {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized:
            return .authorized
        case .notDetermined:
            return .notDetermined
        case .denied, .restricted:
            return .denied
        @unknown default:
            return .denied
        }
    }

    public func requestPermission() async -> Bool {
        switch permissionStatus() {
        case .authorized:
            return true
        case .notDetermined:
            return await AVCaptureDevice.requestAccess(for: .audio)
        case .denied:
            return false
        }
    }

    public func availableInputDevices() -> [AudioInputDevice] {
        Self.enumerateCoreAudioInputDevices()
    }

    public func startCapture(
        to destinationURL: URL,
        configuration: AudioCaptureConfiguration,
        onEvent: @escaping @Sendable (AudioCaptureEvent) -> Void
    ) async throws {
        let allowed = await requestPermission()
        guard allowed else {
            throw NSError(
                domain: "SoraCore.AudioCapture",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "마이크 접근 권한이 필요합니다. 시스템 설정 > 개인정보 보호 및 보안 > 마이크에서 Sora를 허용해 주세요."]
            )
        }

        stopEngineOnly()

        let engine = AVAudioEngine()
        let inputNode = engine.inputNode

        if let uid = configuration.inputDeviceUID,
           let device = availableInputDevices().first(where: { $0.uid == uid }),
           let audioUnit = inputNode.audioUnit {
            var devID = AudioDeviceID(device.deviceID)
            AudioUnitSetProperty(
                audioUnit,
                kAudioOutputUnitProperty_CurrentDevice,
                kAudioUnitScope_Global,
                0,
                &devID,
                UInt32(MemoryLayout<AudioDeviceID>.size)
            )
        }

        let inputFormat = inputNode.outputFormat(forBus: 0)
        guard inputFormat.sampleRate > 0, inputFormat.channelCount > 0 else {
            throw NSError(
                domain: "SoraCore.AudioCapture",
                code: 2,
                userInfo: [NSLocalizedDescriptionKey: "사용 가능한 마이크 입력 장치를 찾을 수 없습니다."]
            )
        }

        guard let targetFormat = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: configuration.sampleRate,
            channels: AVAudioChannelCount(configuration.channels),
            interleaved: false
        ) else {
            throw NSError(
                domain: "SoraCore.AudioCapture",
                code: 3,
                userInfo: [NSLocalizedDescriptionKey: "오디오 포맷 초기화에 실패했습니다."]
            )
        }

        guard let converter = AVAudioConverter(from: inputFormat, to: targetFormat) else {
            throw NSError(
                domain: "SoraCore.AudioCapture",
                code: 4,
                userInfo: [NSLocalizedDescriptionKey: "오디오 샘플레이트 변환기를 생성할 수 없습니다."]
            )
        }

        let wavSettings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVSampleRateKey: configuration.sampleRate,
            AVNumberOfChannelsKey: configuration.channels,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsBigEndianKey: false
        ]

        let file = try AVAudioFile(
            forWriting: destinationURL,
            settings: wavSettings,
            commonFormat: .pcmFormatFloat32,
            interleaved: false
        )

        let writeBox = AudioWriteBox(file: file, converter: converter, targetFormat: targetFormat)
        writeBox.installTap(on: inputNode, format: inputFormat) { [weak self] level in
            guard let self else { return }
            let shouldEmit: Bool = self.withLock { self.isRecording && !self.isPaused }
            if shouldEmit {
                onEvent(.level(level))
            }
        }

        engine.prepare()
        try engine.start()

        withLock {
            self.audioEngine = engine
            self.outputFile = file
            self.activeURL = destinationURL
            self.activeSampleRate = configuration.sampleRate
            self.accumulatedDuration = 0
            self.segmentStartDate = Date()
            self.isRecording = true
            self.isPaused = false
            self.eventHandler = onEvent
        }

        onEvent(.stateChanged(.recording))
        startElapsedTicker()
    }

    public func pauseCapture() async {
        let handler: (@Sendable (AudioCaptureEvent) -> Void)? = withLock {
            guard isRecording, !isPaused else { return nil }
            if let start = segmentStartDate {
                accumulatedDuration += Date().timeIntervalSince(start)
            }
            segmentStartDate = nil
            audioEngine?.pause()
            isPaused = true
            return eventHandler
        }
        handler?(.stateChanged(.paused))
    }

    public func resumeCapture() async throws {
        let engineToStart: AVAudioEngine? = withLock {
            guard isRecording, isPaused else { return nil }
            return audioEngine
        }
        guard let engineToStart else { return }
        try engineToStart.start()

        let handler: (@Sendable (AudioCaptureEvent) -> Void)? = withLock {
            segmentStartDate = Date()
            isPaused = false
            return eventHandler
        }
        handler?(.stateChanged(.recording))
    }

    public func stopCapture() async -> AudioCaptureResult? {
        let snapshot: (url: URL, duration: TimeInterval, sampleRate: Double, handler: (@Sendable (AudioCaptureEvent) -> Void)?)? = withLock {
            guard isRecording, let url = activeURL else { return nil }
            if !isPaused, let start = segmentStartDate {
                accumulatedDuration += Date().timeIntervalSince(start)
            }
            let result = (url, accumulatedDuration, activeSampleRate, eventHandler)
            isRecording = false
            isPaused = false
            segmentStartDate = nil
            activeURL = nil
            eventHandler = nil
            return result
        }

        stopEngineOnly()
        guard let snapshot else { return nil }
        snapshot.handler?(.stateChanged(.idle))
        return AudioCaptureResult(
            url: snapshot.url,
            duration: snapshot.duration,
            sampleRate: snapshot.sampleRate
        )
    }

    // MARK: - Internal Helpers
    private func stopEngineOnly() {
        let (task, engine): (Task<Void, Never>?, AVAudioEngine?) = withLock {
            let t = timerTask
            timerTask = nil
            let e = audioEngine
            audioEngine = nil
            outputFile = nil
            return (t, e)
        }
        task?.cancel()
        if let engine {
            engine.inputNode.removeTap(onBus: 0)
            engine.stop()
        }
    }

    private func startElapsedTicker() {
        let task = Task.detached(priority: .utility) { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(100))
                guard let self else { break }
                let payload: (TimeInterval, (@Sendable (AudioCaptureEvent) -> Void)?)? = self.withLock {
                    guard self.isRecording, !self.isPaused, let start = self.segmentStartDate else { return nil }
                    let elapsed = self.accumulatedDuration + Date().timeIntervalSince(start)
                    return (elapsed, self.eventHandler)
                }
                if let (elapsed, handler) = payload {
                    handler?(.elapsed(elapsed))
                }
            }
        }
        withLock {
            timerTask?.cancel()
            timerTask = task
        }
    }

    private func withLock<T>(_ body: () -> T) -> T {
        stateLock.lock()
        defer { stateLock.unlock() }
        return body()
    }

    // MARK: - CoreAudio Device Enumeration
    private static func enumerateCoreAudioInputDevices() -> [AudioInputDevice] {
        var propertyAddress = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDevices,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )

        var dataSize: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(
            AudioObjectID(kAudioObjectSystemObject),
            &propertyAddress,
            0,
            nil,
            &dataSize
        ) == noErr, dataSize > 0 else {
            return []
        }

        let count = Int(dataSize) / MemoryLayout<AudioDeviceID>.size
        var deviceIDs = [AudioDeviceID](repeating: 0, count: count)
        guard AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &propertyAddress,
            0,
            nil,
            &dataSize,
            &deviceIDs
        ) == noErr else {
            return []
        }

        var results: [AudioInputDevice] = []
        for devID in deviceIDs {
            guard hasInputStreams(deviceID: devID),
                  let uid = stringProperty(deviceID: devID, selector: kAudioDevicePropertyDeviceUID),
                  let name = stringProperty(deviceID: devID, selector: kAudioObjectPropertyName) else {
                continue
            }
            results.append(AudioInputDevice(deviceID: devID, uid: uid, name: name))
        }
        return results
    }

    private static func hasInputStreams(deviceID: AudioDeviceID) -> Bool {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyStreamConfiguration,
            mScope: kAudioObjectPropertyScopeInput,
            mElement: kAudioObjectPropertyElementMain
        )
        var dataSize: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(deviceID, &address, 0, nil, &dataSize) == noErr,
              dataSize > 0 else {
            return false
        }
        let rawBuffer = UnsafeMutableRawPointer.allocate(
            byteCount: Int(dataSize),
            alignment: MemoryLayout<AudioBufferList>.alignment
        )
        defer { rawBuffer.deallocate() }

        guard AudioObjectGetPropertyData(deviceID, &address, 0, nil, &dataSize, rawBuffer) == noErr else {
            return false
        }
        let listPtr = UnsafeMutableAudioBufferListPointer(rawBuffer.assumingMemoryBound(to: AudioBufferList.self))
        return listPtr.contains { $0.mNumberChannels > 0 }
    }

    private static func stringProperty(deviceID: AudioDeviceID, selector: AudioObjectPropertySelector) -> String? {
        var address = AudioObjectPropertyAddress(
            mSelector: selector,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var cfStr: Unmanaged<CFString>?
        var dataSize = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        let status = withUnsafeMutablePointer(to: &cfStr) { ptr in
            AudioObjectGetPropertyData(deviceID, &address, 0, nil, &dataSize, ptr)
        }
        guard status == noErr, let value = cfStr?.takeUnretainedValue() else { return nil }
        return value as String
    }
}

/// Thread-safe audio tap helper running strictly off `@MainActor` so CoreAudio's realtime queue never triggers Swift 6 isolation assertions.
private final class AudioWriteBox: @unchecked Sendable {
    private let file: AVAudioFile
    private let converter: AVAudioConverter
    private let targetFormat: AVAudioFormat
    private let lock = NSLock()

    init(file: AVAudioFile, converter: AVAudioConverter, targetFormat: AVAudioFormat) {
        self.file = file
        self.converter = converter
        self.targetFormat = targetFormat
    }

    func installTap(
        on inputNode: AVAudioInputNode,
        format: AVAudioFormat,
        onLevel: @escaping @Sendable (Float) -> Void
    ) {
        inputNode.installTap(onBus: 0, bufferSize: 2048, format: format) { [self] buffer, _ in
            let level = self.process(buffer: buffer)
            onLevel(level)
        }
    }

    private func process(buffer: AVAudioPCMBuffer) -> Float {
        lock.lock()
        defer { lock.unlock() }

        let rms = computeNormalizedRMS(buffer)

        let ratio = targetFormat.sampleRate / buffer.format.sampleRate
        let outFrameCapacity = AVAudioFrameCount(Double(buffer.frameLength) * ratio) + 64
        guard let converted = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: outFrameCapacity) else {
            return rms
        }

        var error: NSError?
        var consumed = false
        let status = converter.convert(to: converted, error: &error) { _, outStatus in
            if consumed {
                outStatus.pointee = .noDataNow
                return nil
            }
            consumed = true
            outStatus.pointee = .haveData
            return buffer
        }

        if status != .error, error == nil, converted.frameLength > 0 {
            try? file.write(from: converted)
        }

        return rms
    }

    private func computeNormalizedRMS(_ buffer: AVAudioPCMBuffer) -> Float {
        guard let channelData = buffer.floatChannelData?[0] else { return 0.06 }
        let frameLength = Int(buffer.frameLength)
        guard frameLength > 0 else { return 0.06 }

        var sumSquares: Float = 0
        for i in 0..<frameLength {
            let sample = channelData[i]
            sumSquares += sample * sample
        }
        let rms = sqrt(sumSquares / Float(frameLength))
        let db = 20 * log10(max(rms, 1e-6))
        let normalized = (db + 52.0) / 48.0
        return max(0.06, min(1.0, normalized))
    }
}
