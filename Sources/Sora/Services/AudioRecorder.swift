import Foundation
import AppKit
import SoraCore

/// MainActor UI adapter wrapping any `SoraCore.AudioCaptureServiceProtocol` implementation for SwiftUI views.
@MainActor
final class AudioRecorder: ObservableObject {
    @Published private(set) var isRecording = false
    @Published private(set) var isPaused = false
    @Published private(set) var elapsedTime: TimeInterval = 0
    @Published private(set) var currentLevel: Float = 0
    @Published private(set) var waveformSamples: [Float] = Array(repeating: 0.06, count: 64)
    @Published private(set) var permissionDenied = false
    @Published private(set) var permissionAuthorized = false
    @Published private(set) var lastError: String?

    @Published private(set) var availableInputDevices: [AudioInputDevice] = []
    @Published var selectedInputDeviceUID: String? {
        didSet {
            UserDefaults.standard.set(selectedInputDeviceUID, forKey: "sora.selectedInputDeviceUID")
        }
    }

    private let captureService: any AudioCaptureServiceProtocol

    init(captureService: any AudioCaptureServiceProtocol = AVAudioCaptureService()) {
        self.captureService = captureService
        self.selectedInputDeviceUID = UserDefaults.standard.string(forKey: "sora.selectedInputDeviceUID")
        refreshPermissionStatusSync()
        refreshInputDevices()
    }

    var activeInputDeviceName: String {
        if let uid = selectedInputDeviceUID,
           let matched = availableInputDevices.first(where: { $0.uid == uid }) {
            return matched.name
        }
        return availableInputDevices.first?.name ?? "시스템 기본 마이크"
    }

    func refreshPermissionStatusSync() {
        let status = captureService.permissionStatus()
        permissionAuthorized = (status == .authorized)
        permissionDenied = (status == .denied)
    }

    func refreshInputDevices() {
        let devices = captureService.availableInputDevices()
        availableInputDevices = devices
        if let uid = selectedInputDeviceUID, !devices.contains(where: { $0.uid == uid }) {
            selectedInputDeviceUID = nil
        }
    }

    func checkPermission() async -> Bool {
        let granted = await captureService.requestPermission()
        permissionAuthorized = granted
        permissionDenied = !granted
        return granted
    }

    func openMicrophonePrivacySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone") {
            NSWorkspace.shared.open(url)
        }
    }

    func startRecording(to destinationURL: URL) async throws {
        lastError = nil
        refreshInputDevices()

        let config = AudioCaptureConfiguration(
            sampleRate: 16_000,
            channels: 1,
            inputDeviceUID: selectedInputDeviceUID
        )

        self.elapsedTime = 0
        self.currentLevel = 0
        self.waveformSamples = Array(repeating: 0.06, count: 64)

        try await captureService.startCapture(to: destinationURL, configuration: config) { [weak self] event in
            Task { @MainActor [weak self] in
                guard let self else { return }
                switch event {
                case .level(let level):
                    self.currentLevel = level
                    self.waveformSamples.removeFirst()
                    self.waveformSamples.append(max(0.06, min(1.0, level)))
                case .elapsed(let seconds):
                    self.elapsedTime = seconds
                case .stateChanged(let state):
                    switch state {
                    case .idle:
                        self.isRecording = false
                        self.isPaused = false
                        self.currentLevel = 0
                    case .recording:
                        self.isRecording = true
                        self.isPaused = false
                    case .paused:
                        self.isRecording = true
                        self.isPaused = true
                        self.currentLevel = 0
                    }
                }
            }
        }

        permissionAuthorized = true
        permissionDenied = false
        isRecording = true
        isPaused = false
    }

    func togglePause() {
        guard isRecording else { return }
        if isPaused {
            Task {
                try? await captureService.resumeCapture()
            }
        } else {
            Task {
                await captureService.pauseCapture()
            }
        }
    }

    func stopRecording() async -> AudioCaptureResult? {
        guard isRecording else { return nil }
        let result = await captureService.stopCapture()
        isRecording = false
        isPaused = false
        currentLevel = 0
        return result
    }
}
