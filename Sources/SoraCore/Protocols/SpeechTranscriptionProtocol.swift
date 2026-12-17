import Foundation

public struct SpeechTranscriptionOptions: Equatable, Sendable {
    public var modelVariant: SoraModelVariant
    public var language: SoraLanguage

    public init(
        modelVariant: SoraModelVariant = .transcribe2_8bit,
        language: SoraLanguage = .korean
    ) {
        self.modelVariant = modelVariant
        self.language = language
    }
}

/// Core interface for any speech-to-text backend (Cohere Transcribe 2 MLX, Whisper, Apple Speech, or test mocks).
public protocol SpeechTranscriptionEngineProtocol: Sendable {
    func prepare(
        variant: SoraModelVariant,
        onStatus: @escaping @Sendable (String) -> Void
    ) async throws

    func transcribe(
        samples: [Float],
        sampleRate: Int,
        options: SpeechTranscriptionOptions
    ) async throws -> String
}
