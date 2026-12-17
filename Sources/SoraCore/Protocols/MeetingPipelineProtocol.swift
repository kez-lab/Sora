import Foundation

public struct TranscriptionResult: Sendable {
    public let speakers: [SpeakerProfile]
    public let segments: [TranscriptSegment]
    public let detectedDuration: TimeInterval

    public init(
        speakers: [SpeakerProfile],
        segments: [TranscriptSegment],
        detectedDuration: TimeInterval
    ) {
        self.speakers = speakers
        self.segments = segments
        self.detectedDuration = detectedDuration
    }
}

/// High-level meeting processing pipeline orchestrating Audio Resampling -> Speaker Diarization -> STT -> Alignment.
public protocol MeetingPipelineProtocol: Sendable {
    func preloadModels(
        modelVariant: SoraModelVariant,
        enableDiarization: Bool,
        onStageChange: @escaping @Sendable (ProcessingStage) -> Void
    ) async throws

    func transcribeAndDiarize(
        audioURL: URL,
        modelVariant: SoraModelVariant,
        language: SoraLanguage,
        enableDiarization: Bool,
        onStageChange: @escaping @Sendable (ProcessingStage) -> Void
    ) async throws -> TranscriptionResult
}

/// Repository interface for persisting meeting metadata and local audio files.
public protocol MeetingRepositoryProtocol: Sendable {
    func audioURL(for fileName: String) -> URL
    func makeNewRecordingURL(id: UUID) -> (fileName: String, url: URL)
    func importAudioFile(from sourceURL: URL) throws -> (fileName: String, url: URL)
    func loadMeetings() -> [Meeting]
    func saveMeetings(_ meetings: [Meeting]) throws
    func deleteAudio(for meeting: Meeting)
}
