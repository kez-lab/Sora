import Foundation

public enum TranscriptExportFormat: String, CaseIterable, Identifiable, Sendable {
    case markdown = "md"
    case srt = "srt"
    case plainText = "txt"

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .markdown: return "Markdown (.md)"
        case .srt: return "자막 파일 (.srt)"
        case .plainText: return "일반 텍스트 (.txt)"
        }
    }
}

public enum TranscriptExporter {
    public static func export(_ meeting: Meeting, format: TranscriptExportFormat) -> String {
        switch format {
        case .markdown:
            return exportMarkdown(meeting)
        case .srt:
            return exportSRT(meeting)
        case .plainText:
            return exportPlainText(meeting)
        }
    }

    private static func exportMarkdown(_ meeting: Meeting) -> String {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd HH:mm"

        var lines: [String] = [
            "---",
            "title: \"\(meeting.title.replacingOccurrences(of: "\"", with: "\\\""))\"",
            "date: \(dateFormatter.string(from: meeting.createdAt))",
            "duration: \(TimeFormatter.mmss(meeting.duration))",
            "model: \(meeting.modelIdentifier)",
            "speakers: [\(meeting.speakers.map(\.displayName).joined(separator: ", "))]",
            "---",
            "",
            "# \(meeting.title)",
            ""
        ]

        if !meeting.notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            lines.append("## 메모")
            lines.append("")
            lines.append(meeting.notes)
            lines.append("")
        }

        let bookmarked = meeting.segments.filter(\.isBookmarked)
        if !bookmarked.isEmpty {
            lines.append("## 핵심 하이라이트")
            lines.append("")
            for seg in bookmarked {
                let speakerName = meeting.speaker(for: seg.speakerID).displayName
                let stamp = TimeFormatter.mmss(seg.startTime)
                lines.append("- **\(speakerName)** `\(stamp)` — \(seg.text)")
            }
            lines.append("")
        }

        lines.append("## 회의록")
        lines.append("")

        for segment in meeting.segments {
            let speakerName = meeting.speaker(for: segment.speakerID).displayName
            let stamp = TimeFormatter.mmss(segment.startTime)
            let star = segment.isBookmarked ? " ★" : ""
            lines.append("**\(speakerName)** `\(stamp)`\(star)")
            lines.append(segment.text)
            lines.append("")
        }

        return lines.joined(separator: "\n")
    }

    private static func exportSRT(_ meeting: Meeting) -> String {
        meeting.segments.enumerated().map { index, segment in
            let speakerName = meeting.speaker(for: segment.speakerID).displayName
            let start = TimeFormatter.srtTimestamp(segment.startTime)
            let end = TimeFormatter.srtTimestamp(max(segment.endTime, segment.startTime + 0.5))
            return """
            \(index + 1)
            \(start) --> \(end)
            [\(speakerName)] \(segment.text)
            """
        }.joined(separator: "\n\n")
    }

    private static func exportPlainText(_ meeting: Meeting) -> String {
        var header = "\(meeting.title)\n길이: \(TimeFormatter.mmss(meeting.duration))\n\n"
        if !meeting.notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            header += "[메모]\n\(meeting.notes)\n\n"
        }
        return header + meeting.fullTranscriptText
    }
}
