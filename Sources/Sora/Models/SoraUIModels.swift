import Foundation

enum SoraLayoutMode: String, CaseIterable, Identifiable, Sendable {
    case unified
    case split
    case transcriptOnly

    var id: String { rawValue }

    var label: String {
        switch self {
        case .unified: return "통합"
        case .split: return "분할"
        case .transcriptOnly: return "집중"
        }
    }

    var systemImage: String {
        switch self {
        case .unified: return "rectangle.grid.1x2"
        case .split: return "rectangle.split.2x1"
        case .transcriptOnly: return "text.alignleft"
        }
    }
}

enum SidebarMeetingFilter: String, CaseIterable, Identifiable, Sendable {
    case all
    case pinned
    case bookmarked

    var id: String { rawValue }

    var label: String {
        switch self {
        case .all: return "전체"
        case .pinned: return "고정"
        case .bookmarked: return "표시됨"
        }
    }
}

enum SoraArchiveViewMode: String, CaseIterable, Identifiable, Sendable {
    case list
    case calendar

    var id: String { rawValue }

    var label: String {
        switch self {
        case .list: return "목록"
        case .calendar: return "캘린더"
        }
    }

    var systemImage: String {
        switch self {
        case .list: return "list.bullet.rectangle"
        case .calendar: return "calendar"
        }
    }
}

/// A note line parsed from `Meeting.notes` (either timestamped `[MM:SS]` or freeform text).
struct ParsedMeetingNote: Identifiable, Hashable, Sendable {
    let id: String
    let timestamp: TimeInterval?
    let text: String
    let speakerName: String?
    let matchingQuote: String?
}

/// A unified bookmark pin/entry connecting a bookmarked utterance and/or live recording marker
/// without creating duplicate pins when a recording marker falls inside a bookmarked utterance.
struct ResolvedBookmark: Identifiable, Hashable, Sendable {
    let id: String
    let timestamp: TimeInterval
    let segmentID: UUID?
    let speakerName: String?
    let excerpt: String?
}

/// A single entry in the live recording notes & markers timeline.
struct LiveTimelineEntry: Identifiable, Hashable, Sendable {
    let id: String
    let timestamp: TimeInterval
    let text: String?
}
