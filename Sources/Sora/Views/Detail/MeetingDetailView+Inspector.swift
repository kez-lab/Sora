import SwiftUI
import SoraCore

extension MeetingDetailView {
    // MARK: - Right Inspector ("표시와 메모 N" — Side-by-Side or Narrow Slide-Over Drawer)
    func notesInspector(_ meeting: Meeting, isNarrow: Bool) -> some View {
        let notes = SoraViewModel.parsedNotes(for: meeting)
        let bookmarks = SoraViewModel.resolvedBookmarks(for: meeting)
        let totalCount = notes.count + bookmarks.count
        let activeSegID = activePlayingSegmentID(in: meeting.segments)

        return VStack(spacing: 0) {
            // Inspector Title Bar
            HStack(spacing: 7) {
                Text("표시와 메모")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(SoraTheme.inkPrimary)
                Text("\(totalCount)")
                    .font(.system(size: 13, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(SoraTheme.inkSecondary)

                Spacer()

                Button {
                    isEditingRawNotes.toggle()
                } label: {
                    Text(isEditingRawNotes ? "완료" : "원문")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(isEditingRawNotes ? SoraTheme.accent : SoraTheme.inkSecondary)
                        .padding(.horizontal, 7)
                        .frame(height: 24)
                }
                .buttonStyle(.plain)
                .soraHoverBackground(cornerRadius: 5)
                .help(isEditingRawNotes ? "메모 목록으로 돌아가기" : "전체 메모 원문 편집")

                Rectangle()
                    .fill(SoraTheme.hairline)
                    .frame(width: 1, height: 14)

                Button {
                    withAnimation(SoraTheme.animation(reduceMotion: reduceMotion)) {
                        if isNarrow {
                            viewModel.isNarrowInspectorPresented = false
                        } else {
                            viewModel.isInspectorVisible = false
                        }
                    }
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(SoraTheme.inkSecondary)
                        .frame(width: 28, height: 28)
                }
                .buttonStyle(.plain)
                .soraHoverBackground(cornerRadius: 6)
                .help("메모 닫기")
            }
            .padding(.leading, 18)
            .padding(.trailing, 10)
            .frame(height: 48)

            Rectangle()
                .fill(SoraTheme.hairline)
                .frame(height: 1)

            // Inspector Scrollable Body
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if isEditingRawNotes {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Label("전체 메모 원문", systemImage: "pencil.line")
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .foregroundStyle(SoraTheme.inkSecondary)
                                Spacer()
                                Button("현재 시각 삽입") {
                                    viewModel.appendTimestampToNotes(meetingID: meeting.id, timestamp: player.currentTime)
                                }
                                .buttonStyle(.plain)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(SoraTheme.accent)
                            }

                            TextField(
                                "회의 메모를 자유롭게 수정하세요...",
                                text: Binding(
                                    get: { meeting.notes },
                                    set: { viewModel.updateMeetingNotes(meeting.id, notes: $0) }
                                ),
                                axis: .vertical
                            )
                            .textFieldStyle(.plain)
                            .font(.system(size: 13.5))
                            .lineSpacing(4)
                            .foregroundStyle(SoraTheme.inkPrimary)
                            .padding(10)
                            .frame(minHeight: 180, alignment: .topLeading)
                            .background(SoraTheme.canvas, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .strokeBorder(SoraTheme.hairline, lineWidth: 1)
                            )
                        }
                    } else {
                        // Section 1: 내 메모
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 6) {
                                Image(systemName: "pencil")
                                    .font(.system(size: 12.5, weight: .medium))
                                Text("내 메모")
                                    .font(.system(size: 13, weight: .semibold))
                            }
                            .foregroundStyle(SoraTheme.inkSecondary)
                            .padding(.horizontal, 8)
                            .padding(.bottom, 2)

                            if notes.isEmpty {
                                Text("아래에서 메모를 남기세요.")
                                    .font(.system(size: 13))
                                    .foregroundStyle(SoraTheme.inkSecondary)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 6)
                            } else {
                                ForEach(notes) { item in
                                    let isHere: Bool = {
                                        guard let ts = item.timestamp, let activeSegID else { return false }
                                        guard let idx = SoraViewModel.closestSegmentIndex(in: meeting.segments, to: ts) else { return false }
                                        return meeting.segments[idx].id == activeSegID
                                    }()

                                    InspectorNoteRow(
                                        timestamp: item.timestamp,
                                        text: item.text,
                                        isCurrent: isHere,
                                        onPlay: {
                                            if let ts = item.timestamp {
                                                player.seek(to: ts, autoPlay: true)
                                            }
                                        },
                                        onPlayBefore3s: item.timestamp.map { ts in
                                            { player.seek(to: max(0, ts - 3), autoPlay: true) }
                                        }
                                    )
                                }
                            }
                        }

                        // Section 2: 표시한 발화
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 6) {
                                Image(systemName: "bookmark.fill")
                                    .font(.system(size: 11.5))
                                Text("표시한 발화")
                                    .font(.system(size: 13, weight: .semibold))
                            }
                            .foregroundStyle(SoraTheme.inkSecondary)
                            .padding(.horizontal, 8)
                            .padding(.bottom, 2)

                            if bookmarks.isEmpty {
                                Text("발화 옆 책갈피를 눌러 표시하세요.")
                                    .font(.system(size: 13))
                                    .foregroundStyle(SoraTheme.inkSecondary)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 6)
                            } else {
                                ForEach(bookmarks) { item in
                                    let isHere = (item.segmentID != nil && item.segmentID == activeSegID)
                                    InspectorBookmarkRow(
                                        bookmark: item,
                                        isCurrent: isHere,
                                        onPlay: {
                                            player.seek(to: item.timestamp, autoPlay: true)
                                        },
                                        onPlayBefore3s: {
                                            player.seek(to: max(0, item.timestamp - 3), autoPlay: true)
                                        },
                                        onRemove: item.segmentID.map { segID in
                                            { viewModel.toggleSegmentBookmark(meetingID: meeting.id, segmentID: segID) }
                                        }
                                    )
                                }
                            }
                        }
                    }
                }
                .padding(.leading, 12)
                .padding(.trailing, 14)
                .padding(.top, 16)
                .padding(.bottom, 20)
            }
            .clipped()

            // Anchored Bottom Stamped Note Composer (First-Keystroke Locked Timestamp)
            VStack(spacing: 0) {
                Rectangle()
                    .fill(SoraTheme.hairline)
                    .frame(height: 1)

                inspectorNoteComposer(for: meeting)
                    .padding(14)
            }
            .background(SoraTheme.elevatedSurface)
        }
        .background(SoraTheme.elevatedSurface)
    }

    func inspectorNoteComposer(for meeting: Meeting) -> some View {
        let displayTime = viewModel.noteDraftTimestamp ?? player.currentTime
        let hasText = !viewModel.noteDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        return VStack(alignment: .leading, spacing: 4) {
            Text(TimeFormatter.mmss(displayTime))
                .font(.system(size: 12.5, weight: viewModel.noteDraftTimestamp != nil ? .semibold : .regular))
                .monospacedDigit()
                .foregroundStyle(viewModel.noteDraftTimestamp != nil ? SoraTheme.accent : SoraTheme.inkSecondary)
                .help("입력을 시작한 시각")

            HStack(spacing: 8) {
                TextField(
                    "이 순간에 메모 남기기",
                    text: Binding(
                        get: { viewModel.noteDraft },
                        set: { viewModel.updateNoteDraft($0) }
                    )
                )
                .textFieldStyle(.plain)
                .font(.system(size: 13.5))
                .foregroundStyle(SoraTheme.inkPrimary)
                .focused($isNoteComposerFocused)
                .onSubmit {
                    viewModel.submitNoteDraft(for: meeting.id)
                }

                Button {
                    viewModel.submitNoteDraft(for: meeting.id)
                } label: {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(hasText ? SoraTheme.canvas : SoraTheme.inkSecondary)
                        .frame(width: 26, height: 26)
                        .background(
                            hasText ? SoraTheme.accent : SoraTheme.subtleSurface,
                            in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                        )
                }
                .buttonStyle(.plain)
                .disabled(!hasText)
                .help("메모 추가 (Return)")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(SoraTheme.canvas, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(isNoteComposerFocused ? SoraTheme.accent : SoraTheme.hairline, lineWidth: isNoteComposerFocused ? 1.5 : 1)
        )
    }

}

// MARK: - Inspector Note Row (with "3초 전부터 듣기" quick action)
private struct InspectorNoteRow: View {
    let timestamp: TimeInterval?
    let text: String
    let isCurrent: Bool
    let onPlay: () -> Void
    let onPlayBefore3s: (() -> Void)?

    @State private var isHovered = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 9) {
            Button(action: onPlay) {
                HStack(alignment: .firstTextBaseline, spacing: 9) {
                    if let timestamp {
                        Text(TimeFormatter.mmss(timestamp))
                            .font(.system(size: 13, weight: .medium))
                            .monospacedDigit()
                            .foregroundStyle(SoraTheme.accent)
                            .fixedSize()
                    }
                    Text(text)
                        .font(.system(size: 13.5))
                        .foregroundStyle(SoraTheme.inkBody)
                        .lineSpacing(3)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if let onPlayBefore3s, isHovered {
                Button(action: onPlayBefore3s) {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(SoraTheme.inkSecondary)
                        .frame(width: 22, height: 22)
                }
                .buttonStyle(.plain)
                .soraHoverBackground(cornerRadius: 5)
                .help("3초 전부터 듣기")
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(isCurrent ? SoraTheme.accentSoft : (isHovered ? SoraTheme.subtleSurface : Color.clear))
        )
        .onHover { hovering in
            withAnimation(SoraTheme.animation(reduceMotion: reduceMotion)) {
                isHovered = hovering
            }
        }
    }
}

// MARK: - Inspector Bookmarked Utterance Row
private struct InspectorBookmarkRow: View {
    let bookmark: ResolvedBookmark
    let isCurrent: Bool
    let onPlay: () -> Void
    let onPlayBefore3s: () -> Void
    let onRemove: (() -> Void)?

    @State private var isHovered = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Button(action: onPlay) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(TimeFormatter.mmss(bookmark.timestamp))
                            .font(.system(size: 13, weight: .medium))
                            .monospacedDigit()
                            .foregroundStyle(SoraTheme.accent)
                        if let speakerName = bookmark.speakerName {
                            Text(speakerName)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(SoraTheme.inkBody)
                                .lineLimit(1)
                        }
                    }
                }
                .buttonStyle(.plain)

                Spacer(minLength: 4)

                if isHovered {
                    Button(action: onPlayBefore3s) {
                        Image(systemName: "arrow.counterclockwise")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(SoraTheme.inkSecondary)
                            .frame(width: 22, height: 22)
                    }
                    .buttonStyle(.plain)
                    .soraHoverBackground(cornerRadius: 5)
                    .help("3초 전부터 듣기")

                    if let onRemove {
                        Button(action: onRemove) {
                            Image(systemName: "xmark")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(SoraTheme.inkSecondary)
                                .frame(width: 22, height: 22)
                        }
                        .buttonStyle(.plain)
                        .soraHoverBackground(cornerRadius: 5)
                        .help("표시 해제")
                    }
                }
            }

            if let excerpt = bookmark.excerpt {
                Button(action: onPlay) {
                    Text(excerpt)
                        .font(.system(size: 12.5))
                        .foregroundStyle(SoraTheme.inkSecondary)
                        .lineSpacing(3)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(isCurrent ? SoraTheme.accentSoft : (isHovered ? SoraTheme.subtleSurface : Color.clear))
        )
        .onHover { hovering in
            withAnimation(SoraTheme.animation(reduceMotion: reduceMotion)) {
                isHovered = hovering
            }
        }
    }
}
