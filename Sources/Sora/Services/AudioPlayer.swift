import Foundation
import AVFoundation

/// Synchronized audio playback controller for clicking transcript timestamps and scrubbing meeting recordings.
@MainActor
final class AudioPlayer: NSObject, ObservableObject, AVAudioPlayerDelegate {
    @Published private(set) var isPlaying = false
    @Published private(set) var currentTime: TimeInterval = 0
    @Published private(set) var duration: TimeInterval = 0
    @Published private(set) var waveformPeaks: [Float] = []
    @Published var playbackRate: Float = 1.0 {
        didSet {
            player?.rate = playbackRate
        }
    }

    private var player: AVAudioPlayer?
    private var loadedURL: URL?
    private var timer: Timer?
    private var waveformTask: Task<Void, Never>?

    func load(url: URL) {
        if loadedURL == url, player != nil {
            return
        }
        stop()

        guard FileManager.default.fileExists(atPath: url.path) else {
            loadedURL = nil
            duration = 0
            currentTime = 0
            waveformPeaks = []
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
            self.waveformPeaks = []
            extractWaveformPeaks(from: url)
        } catch {
            self.player = nil
            self.loadedURL = nil
            self.duration = 0
            self.currentTime = 0
            self.waveformPeaks = []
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
        waveformTask?.cancel()
        waveformTask = nil
        player?.stop()
        player = nil
        loadedURL = nil
        isPlaying = false
        currentTime = 0
        duration = 0
        waveformPeaks = []
    }

    private func extractWaveformPeaks(from url: URL, barCount: Int = 140) {
        waveformTask?.cancel()
        waveformTask = Task.detached(priority: .utility) {
            let peaks = Self.computeNormalizedPeaks(url: url, barCount: barCount)
            guard !Task.isCancelled else { return }
            await MainActor.run { [weak self] in
                guard let self, self.loadedURL == url else { return }
                self.waveformPeaks = peaks
            }
        }
    }

    private nonisolated static func computeNormalizedPeaks(url: URL, barCount: Int) -> [Float] {
        guard barCount > 0, let file = try? AVAudioFile(forReading: url) else { return [] }
        let totalFrames = Int(file.length)
        guard totalFrames > 0 else { return [] }

        let format = file.processingFormat
        let chunkFrames: AVAudioFrameCount = 32_768
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: chunkFrames) else { return [] }

        var buckets = [Float](repeating: 0, count: barCount)
        var framesRead = 0

        while framesRead < totalFrames {
            buffer.frameLength = 0
            do {
                try file.read(into: buffer)
            } catch {
                break
            }
            let count = Int(buffer.frameLength)
            if count == 0 { break }

            if let channelData = buffer.floatChannelData {
                let channelCount = Int(format.channelCount)
                let step = max(1, count / 1024)
                var i = 0
                while i < count {
                    let globalFrame = framesRead + i
                    let bucket = min(barCount - 1, (globalFrame * barCount) / totalFrames)
                    var sampleAmp: Float = 0
                    for ch in 0..<channelCount {
                        sampleAmp = max(sampleAmp, abs(channelData[ch][i]))
                    }
                    if sampleAmp > buckets[bucket] {
                        buckets[bucket] = sampleAmp
                    }
                    i += step
                }
            }
            framesRead += count
        }

        let maxPeak = buckets.max() ?? 0
        guard maxPeak > 0.002 else { return [] }

        // Normalize against 96th percentile with subtle dynamic expansion so speech pauses remain crisp.
        let sorted = buckets.sorted()
        let refPeak = max(sorted[Int(Double(sorted.count - 1) * 0.96)], maxPeak * 0.65, 0.002)
        return buckets.map { value in
            let normalized = min(1.0, value / refPeak)
            if normalized < 0.08 { return 0.05 }
            return pow(normalized, 1.2)
        }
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
