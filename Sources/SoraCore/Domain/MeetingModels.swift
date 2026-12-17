import Foundation

/// A single recorded or imported meeting session stored completely on-device.
public struct Meeting: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var title: String
    public var createdAt: Date
    public var duration: TimeInterval
    public var audioFileName: String
    public var languageCode: String
    public var modelIdentifier: String
    public var speakers: [SpeakerProfile]
    public var segments: [TranscriptSegment]
    public var notes: String
    public var status: MeetingStatus
    public var errorMessage: String?
    public var isPinned: Bool
    public var recordingMarkers: [TimeInterval]

    enum CodingKeys: String, CodingKey {
        case id, title, createdAt, duration, audioFileName, languageCode, modelIdentifier
        case speakers, segments, notes, status, errorMessage, isPinned, recordingMarkers
    }

    public init(
        id: UUID = UUID(),
        title: String,
        createdAt: Date = Date(),
        duration: TimeInterval = 0,
        audioFileName: String,
        languageCode: String = "ko",
        modelIdentifier: String = SoraModelVariant.transcribe2_8bit.repoID,
        speakers: [SpeakerProfile] = [],
        segments: [TranscriptSegment] = [],
        notes: String = "",
        status: MeetingStatus = .recorded,
        errorMessage: String? = nil,
        isPinned: Bool = false,
        recordingMarkers: [TimeInterval] = []
    ) {
        self.id = id
        self.title = title
        self.createdAt = createdAt
        self.duration = duration
        self.audioFileName = audioFileName
        self.languageCode = languageCode
        self.modelIdentifier = modelIdentifier
        self.speakers = speakers
        self.segments = segments
        self.notes = notes
        self.status = status
        self.errorMessage = errorMessage
        self.isPinned = isPinned
        self.recordingMarkers = recordingMarkers
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        title = try c.decode(String.self, forKey: .title)
        createdAt = try c.decode(Date.self, forKey: .createdAt)
        duration = try c.decode(TimeInterval.self, forKey: .duration)
        audioFileName = try c.decode(String.self, forKey: .audioFileName)
        languageCode = try c.decode(String.self, forKey: .languageCode)
        modelIdentifier = try c.decode(String.self, forKey: .modelIdentifier)
        speakers = try c.decode([SpeakerProfile].self, forKey: .speakers)
        segments = try c.decode([TranscriptSegment].self, forKey: .segments)
        notes = try c.decode(String.self, forKey: .notes)
        status = try c.decode(MeetingStatus.self, forKey: .status)
        errorMessage = try c.decodeIfPresent(String.self, forKey: .errorMessage)
        isPinned = try c.decodeIfPresent(Bool.self, forKey: .isPinned) ?? false
        recordingMarkers = try c.decodeIfPresent([TimeInterval].self, forKey: .recordingMarkers) ?? []
    }

    public func speaker(for id: String) -> SpeakerProfile {
        if let existing = speakers.first(where: { $0.id == id }) {
            return existing
        }
        return SpeakerProfile(id: id, displayName: "화자", colorIndex: 0)
    }

    public var bookmarkedCount: Int {
        segments.filter(\.isBookmarked).count
    }

    public var fullTranscriptText: String {
        segments.map { seg in
            let name = speaker(for: seg.speakerID).displayName
            let star = seg.isBookmarked ? "★ " : ""
            return "\(star)[\(TimeFormatter.mmss(seg.startTime))] \(name): \(seg.text)"
        }.joined(separator: "\n")
    }

    /// Computes per-speaker speaking duration and share (0.0...1.0) sorted by descending talk time.
    public func speakerTalkStats() -> [SpeakerTalkStat] {
        guard !segments.isEmpty else { return [] }
        var totals: [String: TimeInterval] = [:]
        var grandTotal: TimeInterval = 0

        for seg in segments {
            let dur = max(0.2, seg.endTime - seg.startTime)
            totals[seg.speakerID, default: 0] += dur
            grandTotal += dur
        }
        guard grandTotal > 0 else { return [] }

        return speakers.compactMap { spk in
            let dur = totals[spk.id] ?? 0
            guard dur > 0 else { return nil }
            return SpeakerTalkStat(speaker: spk, duration: dur, ratio: dur / grandTotal)
        }
        .sorted { $0.duration > $1.duration }
    }
}

public struct SpeakerTalkStat: Identifiable, Hashable, Sendable {
    public var id: String { speaker.id }
    public let speaker: SpeakerProfile
    public let duration: TimeInterval
    public let ratio: Double

    public init(speaker: SpeakerProfile, duration: TimeInterval, ratio: Double) {
        self.speaker = speaker
        self.duration = duration
        self.ratio = ratio
    }
}

public enum MeetingStatus: String, Codable, Sendable {
    case recording
    case recorded
    case processing
    case completed
    case failed
}

public struct SpeakerProfile: Identifiable, Codable, Hashable, Sendable {
    public var id: String
    public var displayName: String
    public var colorIndex: Int

    public init(id: String, displayName: String, colorIndex: Int) {
        self.id = id
        self.displayName = displayName
        self.colorIndex = colorIndex
    }
}

public struct TranscriptSegment: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var speakerID: String
    public var startTime: TimeInterval
    public var endTime: TimeInterval
    public var text: String
    public var words: [TranscriptWord]
    public var isBookmarked: Bool

    enum CodingKeys: String, CodingKey {
        case id, speakerID, startTime, endTime, text, words, isBookmarked
    }

    public init(
        id: UUID = UUID(),
        speakerID: String,
        startTime: TimeInterval,
        endTime: TimeInterval,
        text: String,
        words: [TranscriptWord] = [],
        isBookmarked: Bool = false
    ) {
        self.id = id
        self.speakerID = speakerID
        self.startTime = startTime
        self.endTime = endTime
        self.text = text
        self.words = words
        self.isBookmarked = isBookmarked
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        speakerID = try c.decode(String.self, forKey: .speakerID)
        startTime = try c.decode(TimeInterval.self, forKey: .startTime)
        endTime = try c.decode(TimeInterval.self, forKey: .endTime)
        text = try c.decode(String.self, forKey: .text)
        words = try c.decodeIfPresent([TranscriptWord].self, forKey: .words) ?? []
        isBookmarked = try c.decodeIfPresent(Bool.self, forKey: .isBookmarked) ?? false
    }
}

public struct TranscriptWord: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var text: String
    public var startTime: TimeInterval
    public var endTime: TimeInterval

    public init(id: UUID = UUID(), text: String, startTime: TimeInterval, endTime: TimeInterval) {
        self.id = id
        self.text = text
        self.startTime = startTime
        self.endTime = endTime
    }
}

public struct DiarizationTurn: Hashable, Sendable {
    public var speakerID: String
    public var startTime: TimeInterval
    public var endTime: TimeInterval

    public init(speakerID: String, startTime: TimeInterval, endTime: TimeInterval) {
        self.speakerID = speakerID
        self.startTime = startTime
        self.endTime = endTime
    }
}

public struct AudioInputDevice: Identifiable, Hashable, Sendable {
    public let deviceID: UInt32
    public let uid: String
    public let name: String

    public var id: String { uid }

    public init(deviceID: UInt32, uid: String, name: String) {
        self.deviceID = deviceID
        self.uid = uid
        self.name = name
    }
}

public enum SoraModelVariant: String, CaseIterable, Identifiable, Codable, Sendable {
    case transcribe2_8bit = "cohere-transcribe-2-8bit"
    case transcribe2_nano = "cohere-transcribe-2-nano"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .transcribe2_8bit: return "Cohere Transcribe 2 (2B · 8-bit)"
        case .transcribe2_nano: return "Cohere Transcribe 2 Nano (450M)"
        }
    }

    public var shortLabel: String {
        switch self {
        case .transcribe2_8bit: return "Transcribe 2 (2B)"
        case .transcribe2_nano: return "Transcribe 2 Nano"
        }
    }

    public var description: String {
        switch self {
        case .transcribe2_8bit:
            return "최고 정확도 · 통합 메모리 약 3GB · 한국어 회의록 추천"
        case .transcribe2_nano:
            return "경량 고속 · 메모리 절약 · 긴 회의 빠른 전사"
        }
    }

    public var estimatedDownloadLabel: String {
        switch self {
        case .transcribe2_8bit: return "약 2.4 GB"
        case .transcribe2_nano: return "약 620 MB"
        }
    }

    public var repoID: String {
        switch self {
        case .transcribe2_8bit:
            return "aufklarer/Cohere-Transcribe-2-2B-MLX-8bit"
        case .transcribe2_nano:
            return "aufklarer/Cohere-Transcribe-2-Nano-MLX-8bit"
        }
    }
}

public enum SoraLanguage: String, CaseIterable, Identifiable, Codable, Sendable {
    case korean = "ko"
    case english = "en"
    case japanese = "ja"
    case chinese = "zh"
    case auto = "auto"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .korean: return "한국어"
        case .english: return "English"
        case .japanese: return "日本語"
        case .chinese: return "中文"
        case .auto: return "자동 감지"
        }
    }
}

public enum ProcessingStage: Equatable, Sendable {
    case idle
    case loadingModels(detail: String)
    case transcribing(progress: Double)
    case diarizing
    case aligning
    case completed
    case failed(String)

    public var label: String {
        switch self {
        case .idle: return "대기 중"
        case .loadingModels(let detail): return detail
        case .transcribing(let progress):
            return "Cohere Transcribe 2 전사 중 (\(Int(progress * 100))%)"
        case .diarizing: return "FluidAudio 화자 분리 중 (Neural Engine)..."
        case .aligning: return "타임스탬프·화자 정렬 중..."
        case .completed: return "완료"
        case .failed(let message): return "오류: \(message)"
        }
    }

    public var isBusy: Bool {
        switch self {
        case .loadingModels, .transcribing, .diarizing, .aligning:
            return true
        default:
            return false
        }
    }
}

public enum TimeFormatter {
    public static func mmss(_ seconds: TimeInterval) -> String {
        let clamped = max(0, Int(seconds.rounded(.down)))
        let h = clamped / 3600
        let m = (clamped % 3600) / 60
        let s = clamped % 60
        if h > 0 {
            return String(format: "%d:%02d:%02d", h, m, s)
        }
        return String(format: "%02d:%02d", m, s)
    }

    public static func srtTimestamp(_ seconds: TimeInterval) -> String {
        let totalMillis = max(0, Int((seconds * 1000.0).rounded()))
        let hours = totalMillis / 3_600_000
        let minutes = (totalMillis % 3_600_000) / 60_000
        let secs = (totalMillis % 60_000) / 1000
        let millis = totalMillis % 1000
        return String(format: "%02d:%02d:%02d,%03d", hours, minutes, secs, millis)
    }
}
