import Foundation
import AVFoundation

/// Synchronized audio playback controller for clicking transcript timestamps and scrubbing meeting recordings.
@MainActor
final class AudioPlayer: NSObject, ObservableObject, AVAudioPlayerDelegate {
    @Published private(set) var isPlaying = false
    @Published private(set) var currentTime: TimeInterval = 0
    @Published private(set) var duration: TimeInterval = 0
    @Published var playbackRate: Float = 1.0 {
        didSet {
            player?.rate = playbackRate
        }
    }

    private var player: AVAudioPlayer?
    private var loadedURL: URL?
    private var timer: Timer?

    func load(url: URL) {
        if loadedURL == url, player != nil {
            return
        }
        stop()

        guard FileManager.default.fileExists(atPath: url.path) else {
            loadedURL = nil
            duration = 0
            currentTime = 0
            return
        }

        do {
            let audioPlayer = try AVAudioPlayer(contentsOf: url)
            audioPlayer.delegate = self
            audioPlayer.enableRate = true
            audioPlayer.rate = playbackRate
            audioPlayer.prepareToPlay()
            self.player = audioPlayer
            self.loadedURL = url
            self.duration = audioPlayer.duration
            self.currentTime = 0
        } catch {
            self.player = nil
            self.loadedURL = nil
            self.duration = 0
            self.currentTime = 0
        }
    }

    func togglePlayPause() {
        guard let player else { return }
        if player.isPlaying {
            player.pause()
            isPlaying = false
            stopTimer()
        } else {
            player.rate = playbackRate
            player.play()
            isPlaying = true
            startTimer()
        }
    }

    func seek(to time: TimeInterval, autoPlay: Bool = false) {
        guard let player else { return }
        let clamped = max(0, min(time, duration))
        player.currentTime = clamped
        currentTime = clamped
        if autoPlay && !player.isPlaying {
            player.rate = playbackRate
            player.play()
            isPlaying = true
            startTimer()
        }
    }

    func skip(by delta: TimeInterval) {
        seek(to: currentTime + delta)
    }

    func stop() {
        stopTimer()
        player?.stop()
        player = nil
        loadedURL = nil
        isPlaying = false
        currentTime = 0
        duration = 0
    }

    private func startTimer() {
        stopTimer()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0 / 24.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, let player = self.player else { return }
                self.currentTime = player.currentTime
                if !player.isPlaying {
                    self.isPlaying = false
                    self.stopTimer()
                }
            }
        }
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor [weak self] in
            self?.isPlaying = false
            self?.stopTimer()
            if let duration = self?.duration {
                self?.currentTime = duration
            }
        }
    }
}
