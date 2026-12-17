import Foundation

public struct DiarizationOptions: Equatable, Sendable {
    public var clusteringThreshold: Float
    public var minSpeechDuration: Float
    public var minSilenceGap: Float

    public init(
        clusteringThreshold: Float = 0.7,
        minSpeechDuration: Float = 0.6,
        minSilenceGap: Float = 0.4
    ) {
        self.clusteringThreshold = clusteringThreshold
        self.minSpeechDuration = minSpeechDuration
        self.minSilenceGap = minSilenceGap
    }
}

/// Core interface for any speaker diarization backend (FluidAudio CoreML ANE, Pyannote, or test mocks).
public protocol SpeakerDiarizationEngineProtocol: Sendable {
    func prepare(
        onStatus: @escaping @Sendable (String) -> Void
    ) async throws

    func diarize(
        samples: [Float],
        sampleRate: Int,
        options: DiarizationOptions
    ) async throws -> [DiarizationTurn]
}

/// Core interface for audio loading and 16 kHz mono Float32 resampling.
public protocol AudioResamplerProtocol: Sendable {
    func resampleToMono16k(url: URL) throws -> [Float]
}
