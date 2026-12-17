import Foundation

public enum AudioPermissionStatus: Equatable, Sendable {
    case notDetermined
    case authorized
    case denied
}

public enum AudioCaptureState: Equatable, Sendable {
    case idle
    case recording
    case paused
}

public struct AudioCaptureConfiguration: Equatable, Sendable {
    public var sampleRate: Double
    public var channels: Int
    public var inputDeviceUID: String?

    public init(
        sampleRate: Double = 16_000,
        channels: Int = 1,
        inputDeviceUID: String? = nil
    ) {
        self.sampleRate = sampleRate
        self.channels = channels
        self.inputDeviceUID = inputDeviceUID
    }
}

public struct AudioCaptureResult: Equatable, Sendable {
    public let url: URL
    public let duration: TimeInterval
    public let sampleRate: Double

    public init(url: URL, duration: TimeInterval, sampleRate: Double) {
        self.url = url
        self.duration = duration
        self.sampleRate = sampleRate
    }
}

public enum AudioCaptureEvent: Sendable {
    case level(Float)
    case elapsed(TimeInterval)
    case stateChanged(AudioCaptureState)
}

/// Core interface for any audio capture backend (microphone, ScreenCaptureKit system audio, mock test source).
public protocol AudioCaptureServiceProtocol: Sendable {
    func permissionStatus() -> AudioPermissionStatus
    func requestPermission() async -> Bool
    func availableInputDevices() -> [AudioInputDevice]
    func startCapture(
        to destinationURL: URL,
        configuration: AudioCaptureConfiguration,
        onEvent: @escaping @Sendable (AudioCaptureEvent) -> Void
    ) async throws
    func pauseCapture() async
    func resumeCapture() async throws
    func stopCapture() async -> AudioCaptureResult?
}
