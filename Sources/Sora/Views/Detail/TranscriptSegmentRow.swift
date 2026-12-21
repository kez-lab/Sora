import SwiftUI
import AppKit
import SoraCore

// MARK: - Adaptive Transcript Row (3-Column Wide / Stacked 2-Row Compact or Long Names)
struct TranscriptSegmentRow: View {
    let meeting: Meeting
    let segment: TranscriptSegment
    let speaker: SpeakerProfile
    let showSpeakerDot: Bool
    let hideSpeakerLabels: Bool
    let useStackedLayout: Bool
    let isPlaying: Bool
    let isActiveSearchMatch: Bool
    let searchQuery: String
    let fontScale: Double
    let canMergeWithPrevious: Bool

    let onSeek: () -> Void
    let onToggleBookmark: () -> Void
    let onReassignSpeaker: (String) -> Void
    let onRenameSpeaker: () -> Void
    let onAddNewSpeaker: () -> Void
    let onCopy: () -> Void
    let onMergePrevious: () -> Void
    let onSaveEdit: (String) -> Void

    @State private var isHovered = false
    @State private var isEditing = false
    @State private var editDraft = ""
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if hideSpeakerLabels {
                speakerlessRowBody
            } else if useStackedLayout {
                stackedRowBody
            } else {
                threeColumnRowBody
            }
        }
        .padding(.vertical, useStackedLayout ? 11 : 13)
        .padding(.leading, 14)
        .padding(.trailing, 8)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(isPlaying ? SoraTheme.accentSoft : (isHovered ? SoraTheme.hoverSurface : Color.clear))
        )
        .overlay(alignment: .leading) {
            if isPlaying {
                RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                    .fill(SoraTheme.accent)
                    .frame(width: 3)
                    .padding(.vertical, 12)
            }
        }
        .contentShape(Rectangle())
        .onHover { hovering in
            withAnimation(SoraTheme.animation(reduceMotion: reduceMotion)) {
                isHovered = hovering
            }
        }
        .contextMenu {
            Button(segment.isBookmarked ? "표시 해제" : "중요 발화 표시", action: onToggleBookmark)
            Button("발화 복사", action: onCopy)
            Button("발화 텍스트 수정") {
                editDraft = segment.text
                isEditing = true
            }
            if canMergeWithPrevious {
                Divider()
                Button("이전 발화와 병합", action: onMergePrevious)
            }
        }
    }

    // Speakerless continuous reading mode: [50pt time] [full-width body] [bookmark]
    private var speakerlessRowBody: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            timestampButton
                .frame(width: 50, alignment: .leading)

            bodyContentView
                .frame(maxWidth: .infinity, alignment: .leading)

            bookmarkButton
        }
    }

    // Wide layout: [54pt time] [80pt speaker] [body] [bookmark]
    private var threeColumnRowBody: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            timestampButton
                .frame(width: 50, alignment: .leading)

            speakerBadgeMenu(wrapName: false)
                .frame(width: 78, alignment: .leading)
                .clipped()

            bodyContentView
                .frame(maxWidth: .infinity, alignment: .leading)

            bookmarkButton
        }
    }

    // Stacked layout: zero speaker/body overlap for narrow windows or long names!
    private var stackedRowBody: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                speakerBadgeMenu(wrapName: true)
                    .frame(maxWidth: .infinity, alignment: .leading)

                timestampButton
                    .fixedSize()

                bookmarkButton
            }

            bodyContentView
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var timestampButton: some View {
        Button(action: onSeek) {
            Text(TimeFormatter.mmss(segment.startTime))
                .font(.system(size: 13, weight: isPlaying ? .semibold : .regular))
                .monospacedDigit()
                .foregroundStyle(isPlaying ? SoraTheme.accent : SoraTheme.inkSecondary)
        }
        .buttonStyle(.plain)
    }

    private func speakerBadgeMenu(wrapName: Bool) -> some View {
        HStack(alignment: .center, spacing: 6) {
            if showSpeakerDot {
                Circle()
                    .fill(SoraTheme.speakerColor(index: speaker.colorIndex))
                    .frame(width: 7, height: 7)
            }

            Menu {
                ForEach(meeting.speakers) { spk in
                    Button {
                        onReassignSpeaker(spk.id)
                    } label: {
                        if spk.id == segment.speakerID {
                            Label(spk.displayName, systemImage: "checkmark")
                        } else {
                            Text(spk.displayName)
                        }
                    }
                }
                Divider()
                Button("'\(speaker.displayName)' 이름 변경...", action: onRenameSpeaker)
                Button("새 화자 추가...", action: onAddNewSpeaker)
            } label: {
                highlightedText(speaker.displayName, query: searchQuery, isActiveMatch: isActiveSearchMatch)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(SoraTheme.inkPrimary)
                    .lineLimit(wrapName ? 2 : 1)
                    .truncationMode(.tail)
                    .fixedSize(horizontal: false, vertical: wrapName)
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
        }
        .help(speaker.displayName)
    }

    @ViewBuilder
    private var bodyContentView: some View {
        if isEditing {
            VStack(alignment: .leading, spacing: 8) {
                TextField("발화 수정", text: $editDraft, axis: .vertical)
                    .textFieldStyle(.plain)
                    .font(SoraTheme.Typography.scaledBody(fontScale))
                    .padding(8)
                    .background(SoraTheme.canvas, in: RoundedRectangle(cornerRadius: 6))
                    .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(SoraTheme.hairline))
                HStack(spacing: 8) {
                    Button("저장") {
                        onSaveEdit(editDraft)
                        isEditing = false
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(SoraTheme.accent)

                    Button("취소") {
                        isEditing = false
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 12))
                    .foregroundStyle(SoraTheme.inkSecondary)
                }
            }
        } else {
            Button(action: onSeek) {
                highlightedText(segment.text, query: searchQuery, isActiveMatch: isActiveSearchMatch)
                    .font(SoraTheme.Typography.scaledBody(fontScale))
                    .fontWeight(isPlaying ? .medium : .regular)
                    .foregroundStyle(isPlaying ? SoraTheme.inkPrimary : SoraTheme.inkBody)
                    .lineSpacing(5)
                    .tracking(-0.18)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
        }
    }

    private var bookmarkButton: some View {
        Button(action: onToggleBookmark) {
            Image(systemName: segment.isBookmarked ? "bookmark.fill" : "bookmark")
                .font(.system(size: 13.5, weight: .regular))
                .foregroundStyle(segment.isBookmarked ? SoraTheme.accent : SoraTheme.inkSecondary)
                .frame(width: 26, height: 26)
        }
        .buttonStyle(.plain)
        .opacity(segment.isBookmarked || isHovered || isPlaying ? 1 : 0)
        .help(segment.isBookmarked ? "표시 해제" : "중요 발화 표시")
    }

    private func highlightedText(_ source: String, query: String, isActiveMatch: Bool) -> Text {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return Text(source) }

        var attributed = AttributedString(source)
        let lowerSource = source.lowercased()
        let lowerQuery = trimmed.lowercased()
        var searchStart = lowerSource.startIndex

        while let range = lowerSource.range(of: lowerQuery, range: searchStart..<lowerSource.endIndex) {
            if let attrRange = Range(range, in: attributed) {
                attributed[attrRange].backgroundColor = isActiveMatch ? SoraTheme.searchMarkActiveFill : SoraTheme.searchMarkFill
                attributed[attrRange].foregroundColor = SoraTheme.searchMarkInk
                if isActiveMatch {
                    attributed[attrRange].underlineStyle = .single
                    attributed[attrRange].underlineColor = NSColor(SoraTheme.searchMarkUnderline)
                }
            }
            searchStart = range.upperBound
        }
        return Text(attributed)
    }
}

