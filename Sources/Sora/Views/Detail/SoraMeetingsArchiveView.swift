import SwiftUI
import SoraCore

/// Dedicated full-canvas hub where all meeting records are gathered by date
/// with seamless switching between Date-Categorized List and Monthly Calendar views.
struct SoraMeetingsArchiveView: View {
    @ObservedObject var viewModel: SoraViewModel
    @ObservedObject var recorder: AudioRecorder

    var body: some View {
        VStack(spacing: 0) {
            archiveHeader
            Rectangle().fill(SoraTheme.hairline).frame(height: 1)

            switch viewModel.archiveViewMode {
            case .list:
                archiveListBody
            case .calendar:
                SoraFullCalendarView(viewModel: viewModel, embedded: true)
            }
        }
        .background(SoraTheme.canvas)
    }

    // MARK: - Top Header
    private var archiveHeader: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text(viewModel.archiveViewMode == .list ? "전체 회의 기록" : "월간 회의 캘린더")
                        .font(.system(size: 21, weight: .bold))
                        .tracking(-0.35)
                        .foregroundStyle(SoraTheme.inkPrimary)

                    Text("\(viewModel.filteredMeetings.count)건")
                        .font(.system(size: 12, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(SoraTheme.accent)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(SoraTheme.accentSoft, in: Capsule())
                }

                Text(
                    viewModel.archiveViewMode == .list
                        ? "날짜별로 정리된 모든 회의 기록을 한눈에 모아보고 날짜·제목을 관리합니다"
                        : "모든 녹음이 기록된 날짜 칸에 각각 표시됩니다 · 우클릭으로 날짜 변경"
                )
                .font(.system(size: 12.5))
                .foregroundStyle(SoraTheme.inkSecondary)
                .lineLimit(1)
            }

            Spacer(minLength: 8)

            // Connected segmented switcher: 목록 | 캘린더
            HStack(spacing: 2) {
                ForEach(SoraArchiveViewMode.allCases) { mode in
                    let selected = viewModel.archiveViewMode == mode
                    Button {
                        viewModel.archiveViewMode = mode
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: mode.systemImage)
                                .font(.system(size: 11.5, weight: .medium))
                            Text(mode.label)
                                .font(.system(size: 12.5, weight: selected ? .semibold : .medium))
                        }
                        .foregroundStyle(selected ? SoraTheme.inkPrimary : SoraTheme.inkSecondary)
                        .padding(.horizontal, 11)
                        .frame(height: 26)
                        .background {
                            if selected {
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(SoraTheme.elevatedSurface)
                                    .shadow(color: Color.black.opacity(0.06), radius: 1.5, y: 1)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(2.5)
            .background(SoraTheme.subtleSurface, in: RoundedRectangle(cornerRadius: 8, style: .continuous))

            if viewModel.selectedMeeting != nil {
                Button {
                    viewModel.isArchivePresented = false
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "doc.text")
                            .font(.system(size: 12, weight: .medium))
                        Text("전사문으로")
                            .font(.system(size: 12.5, weight: .semibold))
                    }
                    .foregroundStyle(SoraTheme.inkPrimary)
                    .padding(.horizontal, 11)
                    .frame(height: 31)
                    .background(SoraTheme.subtleSurface, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .strokeBorder(SoraTheme.hairline, lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
            }

            Button {
                if recorder.isRecording {
                    viewModel.stopRecordingAndTranscribe()
                } else {
                    viewModel.isArchivePresented = false
                    viewModel.startNewRecording()
                }
            } label: {
                HStack(spacing: 6) {
                    Circle()
                        .fill(recorder.isRecording ? .white : SoraTheme.recordCrimson)
                        .frame(width: 8, height: 8)
                    Text(recorder.isRecording ? "녹음 종료" : "새 녹음")
                        .font(.system(size: 12.5, weight: .semibold))
                }
                .foregroundStyle(recorder.isRecording ? .white : SoraTheme.primaryButtonInk)
                .padding(.horizontal, 13)
                .frame(height: 31)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(recorder.isRecording ? SoraTheme.finishRed : SoraTheme.primaryButtonFill)
                )
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 14)
        .frame(minHeight: 74)
    }

    // MARK: - Date-Categorized List Body
    private var archiveListBody: some View {
        let groups = viewModel.archiveGroupedMeetings

        return Group {
            if groups.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "tray")
                        .font(.system(size: 28, weight: .light))
                        .foregroundStyle(SoraTheme.inkTertiary)
                    Text(emptyMessage)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(SoraTheme.inkSecondary)
                    if !viewModel.searchQuery.isEmpty || viewModel.sidebarFilter != .all || viewModel.selectedCalendarDate != nil {
                        Button("필터 초기화") {
                            viewModel.searchQuery = ""
                            viewModel.sidebarFilter = .all
                            viewModel.clearCalendarDate()
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(SoraTheme.accent)
                    } else {
                        Button("오디오 파일 가져오기") {
                            viewModel.importAudioFile()
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(SoraTheme.accent)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 24) {
                        ForEach(groups, id: \.day) { group in
                            VStack(alignment: .leading, spacing: 10) {
                                HStack(spacing: 8) {
                                    Text(group.title)
                                        .font(.system(size: 13.5, weight: .bold))
                                        .foregroundStyle(SoraTheme.inkPrimary)

                                    Text("\(group.items.count)건")
                                        .font(.system(size: 11.5, weight: .medium))
                                        .monospacedDigit()
                                        .foregroundStyle(SoraTheme.inkTertiary)

                                    Rectangle()
                                        .fill(SoraTheme.hairline)
                                        .frame(height: 1)
                                }

                                VStack(spacing: 8) {
                                    ForEach(group.items) { meeting in
                                        ArchiveMeetingCard(
                                            meeting: meeting,
                                            isSelected: viewModel.selectedMeetingID == meeting.id,
                                            onOpen: {
                                                viewModel.openMeetingFromCalendar(meeting.id)
                                            },
                                            onEditDate: {
                                                viewModel.requestDateEdit(for: meeting.id)
                                            },
                                            onRename: {
                                                viewModel.isArchivePresented = false
                                                viewModel.requestTitleRename(for: meeting.id)
                                            },
                                            onTogglePin: {
                                                viewModel.togglePinMeeting(meeting.id)
                                            },
                                            onExportMarkdown: {
                                                viewModel.exportMeeting(meeting, format: .markdown)
                                            },
                                            onDelete: {
                                                viewModel.deleteMeeting(meeting.id)
                                            }
                                        )
                                    }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 28)
                    .padding(.vertical, 22)
                    .frame(maxWidth: 920, alignment: .leading)
                    .frame(maxWidth: .infinity, alignment: .center)
                }
                .scrollIndicators(.automatic)
            }
        }
    }

    private var emptyMessage: String {
        if let selectedDate = viewModel.selectedCalendarDate {
            return "\(SoraViewModel.calendarChipLabel(for: selectedDate))에 기록된 회의가 없습니다"
        }
        if !viewModel.searchQuery.isEmpty {
            return "'\(viewModel.searchQuery)'와 일치하는 회의 기록이 없습니다"
        }
        return "저장된 회의 기록이 없습니다"
    }
}

private struct ArchiveMeetingCard: View {
    let meeting: Meeting
    let isSelected: Bool
    let onOpen: () -> Void
    let onEditDate: () -> Void
    let onRename: () -> Void
    let onTogglePin: () -> Void
    let onExportMarkdown: () -> Void
    let onDelete: () -> Void

    @State private var isHovered = false

    private var previewText: String? {
        if let firstSeg = meeting.segments.first(where: { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) {
            return firstSeg.text
        }
        let trimmedNotes = meeting.notes.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmedNotes.isEmpty ? nil : trimmedNotes
    }

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    if meeting.isPinned {
                        Image(systemName: "pin.fill")
                            .font(.system(size: 10.5))
                            .foregroundStyle(SoraTheme.warningAmber)
                    }
                    Text(meeting.title.isEmpty ? "제목 없는 회의" : meeting.title)
                        .font(.system(size: 14.5, weight: .semibold))
                        .foregroundStyle(SoraTheme.inkPrimary)
                        .lineLimit(1)

                    if meeting.bookmarkedCount > 0 {
                        HStack(spacing: 2) {
                            Image(systemName: "bookmark.fill")
                                .font(.system(size: 9.5))
                            Text("\(meeting.bookmarkedCount)")
                                .font(.system(size: 11, weight: .semibold))
                                .monospacedDigit()
                        }
                        .foregroundStyle(SoraTheme.accent)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(SoraTheme.accentSoft, in: Capsule())
                    }
                }

                if let preview = previewText {
                    Text(preview)
                        .font(.system(size: 12.5))
                        .foregroundStyle(SoraTheme.inkSecondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }

                HStack(spacing: 8) {
                    Text(timeLabel(meeting.createdAt))
                    Text("·")
                    Text(TimeFormatter.mmss(meeting.duration))
                        .monospacedDigit()
                    if meeting.status == .completed && !meeting.speakers.isEmpty {
                        Text("·")
                        Text("화자 \(meeting.speakers.count)명")
                    }
                    if !meeting.segments.isEmpty {
                        Text("·")
                        Text("발화 \(meeting.segments.count)개")
                            .monospacedDigit()
                    }
                }
                .font(.system(size: 11.5))
                .foregroundStyle(SoraTheme.inkTertiary)
            }

            Spacer(minLength: 8)

            HStack(spacing: 4) {
                Button {
                    onEditDate()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "calendar")
                            .font(.system(size: 11.5, weight: .medium))
                        Text("날짜 변경")
                            .font(.system(size: 11.5, weight: .medium))
                    }
                    .foregroundStyle(SoraTheme.inkSecondary)
                    .padding(.horizontal, 8)
                    .frame(height: 26)
                    .background(SoraTheme.subtleSurface, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
                .buttonStyle(.plain)
                .help("회의 날짜 및 시간 변경")

                Button {
                    onTogglePin()
                } label: {
                    Image(systemName: meeting.isPinned ? "pin.fill" : "pin")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(meeting.isPinned ? SoraTheme.warningAmber : SoraTheme.inkSecondary)
                        .frame(width: 26, height: 26)
                }
                .buttonStyle(.plain)
                .soraHoverBackground(cornerRadius: 6)
                .help(meeting.isPinned ? "상단 고정 해제" : "상단에 고정")

                Button {
                    onExportMarkdown()
                } label: {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(SoraTheme.inkSecondary)
                        .frame(width: 26, height: 26)
                }
                .buttonStyle(.plain)
                .soraHoverBackground(cornerRadius: 6)
                .help("Markdown으로 내보내기")
            }
            .opacity(isHovered || isSelected ? 1 : 0.72)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        .background(
            isSelected
                ? SoraTheme.sidebarSelectedCard.opacity(0.65)
                : (isHovered ? SoraTheme.elevatedSurface : SoraTheme.elevatedSurface.opacity(0.75)),
            in: RoundedRectangle(cornerRadius: 11, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(isSelected ? SoraTheme.accent.opacity(0.45) : SoraTheme.hairline, lineWidth: 1)
        )
        .contentShape(Rectangle())
        .onHover { hovering in
            isHovered = hovering
        }
        .onTapGesture {
            onOpen()
        }
        .contextMenu {
            Button("회의 열기") { onOpen() }
            Button("제목 변경...") { onRename() }
            Button("날짜 변경...") { onEditDate() }
            Button(meeting.isPinned ? "상단 고정 해제" : "상단에 고정") { onTogglePin() }
            Divider()
            Button("Markdown으로 내보내기") { onExportMarkdown() }
            Divider()
            Button("삭제", role: .destructive) { onDelete() }
        }
    }

    private func timeLabel(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ko_KR")
        f.dateFormat = "a h:mm"
        return f.string(from: date)
    }
}
