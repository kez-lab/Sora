import Foundation
import FluidAudio

/// On-device speaker diarization engine powered by FluidAudio (Pyannote CoreML on Apple Neural Engine).
public actor FluidAudioDiarizationEngine: SpeakerDiarizationEngineProtocol {
    private var cachedManager: DiarizerManager?

    public init() {}

    public func prepare(
        onStatus: @escaping @Sendable (String) -> Void
    ) async throws {
        _ = try await ensureManager(options: DiarizationOptions(), onStatus: onStatus)
    }

    public func diarize(
        samples: [Float],
        sampleRate: Int,
        options: DiarizationOptions
    ) async throws -> [DiarizationTurn] {
        let manager = try await ensureManager(options: options) { _ in }
        let result = try manager.performCompleteDiarization(samples, sampleRate: sampleRate)
        return result.segments.map { seg in
            DiarizationTurn(
                speakerID: seg.speakerId,
                startTime: TimeInterval(seg.startTimeSeconds),
                endTime: TimeInterval(seg.endTimeSeconds)
            )
        }
    }

    private func ensureManager(
        options: DiarizationOptions,
        onStatus: @escaping @Sendable (String) -> Void
    ) async throws -> DiarizerManager {
        if let cached = cachedManager, cached.isAvailable {
            return cached
        }
        onStatus("FluidAudio 화자 분리 모델 준비 중...")
        let models = try await DiarizerModels.downloadIfNeeded()
        let config = DiarizerConfig(
            clusteringThreshold: options.clusteringThreshold,
            minSpeechDuration: options.minSpeechDuration,
            minSilenceGap: options.minSilenceGap
        )
        let manager = DiarizerManager(config: config)
        manager.initialize(models: models)
        self.cachedManager = manager
        return manager
    }
}

/// Default 16 kHz mono Float32 audio resampler backed by FluidAudio's `AudioConverter`.
public struct FluidAudioResampler: AudioResamplerProtocol {
    public init() {}

    public func resampleToMono16k(url: URL) throws -> [Float] {
        let converter = AudioConverter()
        return try converter.resampleAudioFile(url)
    }
}
