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
        case .pinned: return "고정됨"
        case .bookmarked: return "하이라이트"
        }
    }
}
