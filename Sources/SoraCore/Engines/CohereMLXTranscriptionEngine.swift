import Foundation
import CohereTranscribeASR

/// On-device MLX STT engine powered by Cohere Transcribe 2 (`soniqo/speech-swift`).
public actor CohereMLXTranscriptionEngine: SpeechTranscriptionEngineProtocol {
    private var cachedModel: CohereTranscribeV2Model?
    private var cachedRepoID: String?

    public init() {}

    public func prepare(
        variant: SoraModelVariant,
        onStatus: @escaping @Sendable (String) -> Void
    ) async throws {
        _ = try await ensureModel(variant: variant, onStatus: onStatus)
    }

    public func transcribe(
        samples: [Float],
        sampleRate: Int,
        options: SpeechTranscriptionOptions
    ) async throws -> String {
        let model = try await ensureModel(variant: options.modelVariant) { _ in }
        let languageArg: String? = (options.language == .auto) ? nil : options.language.rawValue
        return model.transcribe(
            audio: samples,
            sampleRate: sampleRate,
            language: languageArg,
            mode: .clean
        ).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func ensureModel(
        variant: SoraModelVariant,
        onStatus: @escaping @Sendable (String) -> Void
    ) async throws -> CohereTranscribeV2Model {
        let repoID = variant.repoID
        if let cached = cachedModel, cachedRepoID == repoID {
            return cached
        }
        onStatus("\(variant.shortLabel) 모델 준비 중 (최초 1회 다운로드)...")
        let model = try await CohereTranscribeV2Model.load(repoID, offlineMode: false) { progress in
            let pct = Int((progress * 100).rounded())
            onStatus("\(variant.shortLabel) 다운로드 중 (\(pct)%)...")
        }
        self.cachedModel = model
        self.cachedRepoID = repoID
        return model
    }
}
