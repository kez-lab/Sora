import SwiftUI
import SoraCore

struct MeetingDetailView: View {
    @ObservedObject var viewModel: SoraViewModel
    @ObservedObject var recorder: AudioRecorder
    @ObservedObject var player: AudioPlayer

    @State var showMeetingInfoPopover = false
    @State var showDatePopover = false
    @State var isHoveringDate = false
    @State var isEditingTitle = false
    @State var titleDraft = ""
    @State var isHoveringTitle = false
    @State var isEditingRawNotes = false

    @State var renamingSpeaker: SpeakerProfile?
    @State var renameDraft = ""
    @State var addingSpeakerForSegment: TranscriptSegment?
    @State var newSpeakerNameDraft = ""

    @FocusState var isSearchFocused: Bool
    @FocusState var isNoteComposerFocused: Bool
    @FocusState var isLiveMemoFocused: Bool
    @FocusState var isTitleFocused: Bool
    @Environment(\.accessibilityReduceMotion) var reduceMotion

    var body: some View {
        ZStack(alignment: .bottom) {
            SoraTheme.canvas.ignoresSafeArea()

            if let meeting = viewModel.selectedMeeting {
                meetingWorkspace(meeting)
            } else {
                emptyWorkspace
            }

            // Floating dark toast
            if let toast = viewModel.toastMessage {
                Text(toast)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(SoraTheme.darkPillSurface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(SoraTheme.darkPillBorder, lineWidth: 0.75)
                    )
                    .shadow(color: .black.opacity(0.22), radius: 14, y: 5)
                    .padding(.bottom, 96)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(SoraTheme.animation(SoraTheme.smoothTransition, reduceMotion: reduceMotion), value: viewModel.toastMessage)
        .sheet(item: $renamingSpeaker) { speaker in
            speakerRenameSheet(speaker)
        }
        .sheet(item: $addingSpeakerForSegment) { segment in
            newSpeakerSheet(for: segment)
        }
        .onChange(of: viewModel.isDocumentSearchVisible) { _, visible in
            if visible {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                    isSearchFocused = true
                }
            }
        }
        .onChange(of: viewModel.focusNoteComposerRequestID) { _, _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) {
                isNoteComposerFocused = true
            }
        }
        .onChange(of: viewModel.renameTitleRequestID) { _, _ in
            if let meeting = viewModel.selectedMeeting, meeting.status != .recording {
                beginTitleEditing(for: meeting)
            }
        }
        .onChange(of: viewModel.selectedMeetingID) { _, _ in
            isEditingTitle = false
            isEditingRawNotes = false
        }
    }

    func beginTitleEditing(for meeting: Meeting) {
        showMeetingInfoPopover = false
        titleDraft = meeting.title
        isEditingTitle = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            isTitleFocused = true
        }
    }

    func commitTitleEditing(for meetingID: UUID) {
        guard isEditingTitle else { return }
        viewModel.commitMeetingTitle(meetingID, draft: titleDraft)
        isEditingTitle = false
    }

    func cancelTitleEditing() {
        isEditingTitle = false
    }

    // MARK: - Main Workspace
    @ViewBuilder
    func meetingWorkspace(_ meeting: Meeting) -> some View {
        let isRecordingThis = (meeting.status == .recording && viewModel.activeRecordingMeetingID == meeting.id)

        GeometryReader { geo in
            let detailWidth = geo.size.width
            let isNarrow = detailWidth < 780

            VStack(spacing: 0) {
                topBar(meeting, isRecordingThis: isRecordingThis, isNarrow: isNarrow)
                Rectangle()
                    .fill(SoraTheme.hairline)
                    .frame(height: 1)

                if isRecordingThis {
                    liveRecordingView(meeting)
                } else if meeting.status == .processing {
                    processingView(meeting)
                } else if meeting.status == .failed {
                    failedView(meeting, isNarrow: isNarrow)
                } else if meeting.status == .recorded && meeting.segments.isEmpty {
                    interruptedView(meeting, isNarrow: isNarrow)
                } else {
                    completedMeetingBody(meeting, detailWidth: detailWidth, isNarrow: isNarrow)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
    }

    // MARK: - Top Header (Title + Metadata Subtitle + Inspector Toggle + Share + Record CTA)
    func topBar(_ meeting: Meeting, isRecordingThis: Bool, isNarrow: Bool) -> some View {
        let totalNotesCount = totalNotesAndBookmarksCount(meeting)
        let inspectorOpen = isNarrow ? viewModel.isNarrowInspectorPresented : viewModel.isInspectorVisible
        let padH: CGFloat = isNarrow ? 20 : 28

        return HStack(alignment: .center, spacing: 14) {
            if isRecordingThis {
                HStack(spacing: 8) {
                    Circle()
                        .fill(recorder.isPaused ? SoraTheme.inkSecondary : SoraTheme.recordCrimson)
                        .frame(width: 8, height: 8)
                    Text(recorder.isPaused ? "녹음 일시 정지" : "실시간 녹음 · \(recorder.activeInputDeviceName)")
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundStyle(SoraTheme.inkSecondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 12)

                Button("녹음 취소") {
                    viewModel.cancelRecording()
                }
                .buttonStyle(.plain)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(SoraTheme.inkBody)
                .padding(.horizontal, 14)
                .frame(height: 34)
                .background(SoraTheme.subtleSurface, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    if isEditingTitle {
                        HStack(spacing: 6) {
                            TextField("회의 제목", text: $titleDraft)
                                .textFieldStyle(.plain)
                                .font(SoraTheme.Typography.documentTitle)
                                .tracking(-0.4)
                                .foregroundStyle(SoraTheme.inkPrimary)
                                .focused($isTitleFocused)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(SoraTheme.subtleSurface, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .strokeBorder(SoraTheme.accent.opacity(0.65), lineWidth: 1.2)
                                )
                                .onSubmit { commitTitleEditing(for: meeting.id) }
                                .onExitCommand { cancelTitleEditing() }
                                .onChange(of: isTitleFocused) { _, focused in
                                    if !focused {
                                        commitTitleEditing(for: meeting.id)
                                    }
                                }

                            Button("완료") {
                                commitTitleEditing(for: meeting.id)
                            }
                            .buttonStyle(.plain)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(SoraTheme.primaryButtonInk)
                            .padding(.horizontal, 10)
                            .frame(height: 26)
                            .background(SoraTheme.accent, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                        }
                    } else {
                        HStack(spacing: 2) {
                            Button {
                                beginTitleEditing(for: meeting)
                            } label: {
                                HStack(spacing: 6) {
                                    Text(meeting.title.isEmpty ? "제목 없는 회의" : meeting.title)
                                        .font(SoraTheme.Typography.documentTitle)
                                        .tracking(-0.4)
                                        .foregroundStyle(SoraTheme.inkPrimary)
                                        .lineLimit(1)
                                        .truncationMode(.tail)

                                    Image(systemName: "pencil")
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundStyle(isHoveringTitle ? SoraTheme.accent : SoraTheme.inkTertiary.opacity(0.75))
                                }
                                .padding(.horizontal, 5)
                                .padding(.vertical, 2)
                                .background(
                                    isHoveringTitle ? SoraTheme.subtleSurface : Color.clear,
                                    in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                                )
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .offset(x: -5)
                            .onHover { hovering in
                                isHoveringTitle = hovering
                            }
                            .help("클릭하여 회의 제목 변경 (⇧⌘R)")

                            Button {
                                showMeetingInfoPopover.toggle()
                            } label: {
                                Image(systemName: "info.circle")
                                    .font(.system(size: 13.5, weight: .regular))
                                    .foregroundStyle(showMeetingInfoPopover ? SoraTheme.accent : SoraTheme.inkTertiary)
                                    .frame(width: 24, height: 24)
                            }
                            .buttonStyle(.plain)
                            .soraHoverBackground(cornerRadius: 6)
                            .help("회의 정보 및 화자 비중 보기")
                            .popover(isPresented: $showMeetingInfoPopover, arrowEdge: .bottom) {
                                meetingInfoPopover(meeting)
                            }
                        }
                    }

                    // Metadata subtitle: clickable date/time · duration · speaker count
                    HStack(spacing: 7) {
                        Button {
                            showDatePopover.toggle()
                        } label: {
                            HStack(spacing: 4) {
                                Text(headerDateText(meeting.createdAt))
                                Image(systemName: "calendar")
                                    .font(.system(size: 10.5, weight: .medium))
                                    .foregroundStyle(isHoveringDate || showDatePopover ? SoraTheme.accent : SoraTheme.inkTertiary)
                                    .opacity(isHoveringDate || showDatePopover ? 1 : 0.65)
                            }
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1.5)
                            .background(
                                (isHoveringDate || showDatePopover) ? SoraTheme.subtleSurface : Color.clear,
                                in: RoundedRectangle(cornerRadius: 5, style: .continuous)
                            )
                        }
                        .buttonStyle(.plain)
                        .offset(x: -4)
                        .onHover { hovering in
                            isHoveringDate = hovering
                        }
                        .help("클릭하여 회의 날짜 및 시간 변경 (⌥⌘D)")
                        .popover(isPresented: $showDatePopover, arrowEdge: .bottom) {
                            MeetingDatePickerContent(
                                meetingTitle: meeting.title,
                                initialDate: meeting.createdAt,
                                onSave: { newDate in
                                    viewModel.updateMeetingDate(meeting.id, to: newDate)
                                    showDatePopover = false
                                },
                                onCancel: {
                                    showDatePopover = false
                                }
                            )
                        }

                        metaDot
                        Text(TimeFormatter.mmss(max(player.duration, meeting.duration)))
                            .monospacedDigit()
                        if meeting.status == .completed && !meeting.speakers.isEmpty {
                            metaDot
                            Text("화자 \(meeting.speakers.count)명")
                        }
                    }
                    .font(.system(size: 13))
                    .foregroundStyle(SoraTheme.inkSecondary)
                    .lineLimit(1)
                }
                .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)

                // Right Header Tools
                HStack(spacing: 6) {
                    // Inspector Toggle (only when transcript/notes columns are active)
                    let showsCompletedBody = meeting.status != .processing
                        && meeting.status != .failed
                        && !(meeting.status == .recorded && meeting.segments.isEmpty)
                    if showsCompletedBody {
                        Button {
                            withAnimation(SoraTheme.animation(reduceMotion: reduceMotion)) {
                                viewModel.toggleInspector(isNarrow: isNarrow)
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "sidebar.right")
                                    .font(.system(size: 14.5, weight: .regular))
                                if isNarrow {
                                    Text("표시와 메모 \(totalNotesCount)")
                                        .font(.system(size: 13, weight: .medium))
                                        .monospacedDigit()
                                        .lineLimit(1)
                                }
                            }
                            .foregroundStyle(inspectorOpen ? SoraTheme.accent : SoraTheme.inkBody)
                            .padding(.horizontal, isNarrow ? 9 : 0)
                            .frame(minWidth: 32, minHeight: 32)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .soraHoverBackground(cornerRadius: 7)
                        .help("표시와 메모 \(totalNotesCount) (⌥⌘I)")
                    }

                    // Export / Share Menu (enabled when transcript/notes are ready)
                    if showsCompletedBody {
                        Menu {
                            Button {
                                viewModel.copyTranscriptToClipboard(meeting)
                            } label: {
                                Label("Markdown 복사", systemImage: "doc.on.doc")
                            }
                            Divider()
                            ForEach(TranscriptExportFormat.allCases) { fmt in
                                Button("파일로 내보내기 · \(fmt.label)") {
                                    viewModel.exportMeeting(meeting, format: fmt)
                                }
                            }
                        } label: {
                            Image(systemName: "square.and.arrow.up")
                                .font(.system(size: 14.5, weight: .regular))
                                .foregroundStyle(SoraTheme.inkBody)
                                .frame(width: 32, height: 32)
                                .contentShape(Rectangle())
                        }
                        .menuStyle(.borderlessButton)
                        .menuIndicator(.hidden)
                        .fixedSize()
                        .soraHoverBackground(cornerRadius: 7)
                        .help("회의록 내보내기")
                    }

                    // Single Primary Record CTA
                    Button {
                        if recorder.isRecording {
                            viewModel.stopRecordingAndTranscribe()
                        } else {
                            viewModel.startNewRecording()
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(recorder.isRecording ? .white : SoraTheme.recordCrimson)
                                .frame(width: 8.5, height: 8.5)
                            Text(recorder.isRecording ? "녹음 종료" : "새 녹음")
                                .font(.system(size: 13, weight: .semibold))
                        }
                        .foregroundStyle(recorder.isRecording ? .white : SoraTheme.primaryButtonInk)
                        .padding(.horizontal, 14)
                        .frame(height: 34)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(recorder.isRecording ? SoraTheme.finishRed : SoraTheme.primaryButtonFill)
                        )
                    }
                    .buttonStyle(.plain)
                    .padding(.leading, 4)
                    .help(recorder.isRecording ? "녹음 종료 및 전사 (⌘R)" : "새 회의 녹음 시작 (⌘R)")
                }
            }
        }
        .padding(.horizontal, padH)
        .padding(.vertical, 14)
        .frame(minHeight: 74)
    }

    var metaDot: some View {
        Circle()
            .fill(SoraTheme.inkSecondary.opacity(0.65))
            .frame(width: 3, height: 3)
    }


    // MARK: - Popovers & Sheets
    func meetingInfoPopover(_ meeting: Meeting) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(meeting.title.isEmpty ? "제목 없는 회의" : meeting.title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(SoraTheme.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(fullDateText(meeting.createdAt))
                    .font(.system(size: 12.5))
                    .foregroundStyle(SoraTheme.inkSecondary)
                Text("\(TimeFormatter.mmss(max(player.duration, meeting.duration))) · 화자 \(max(1, meeting.speakers.count))명 · 발화 \(meeting.segments.count)개")
                    .font(.system(size: 12))
                    .monospacedDigit()
                    .foregroundStyle(SoraTheme.inkSecondary)
            }

            let stats = meeting.speakerTalkStats()
            if !stats.isEmpty {
                Divider().overlay(SoraTheme.hairline)
                VStack(alignment: .leading, spacing: 6) {
                    Text("화자 발화 비중")
                        .font(SoraTheme.Typography.micro)
                        .foregroundStyle(SoraTheme.inkSecondary)
                    ForEach(stats) { stat in
                        HStack(spacing: 8) {
                            Circle()
                                .fill(SoraTheme.speakerColor(index: stat.speaker.colorIndex))
                                .frame(width: 7, height: 7)
                            Text(stat.speaker.displayName)
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundStyle(SoraTheme.inkPrimary)
                                .lineLimit(1)
                            Spacer()
                            Text("\(TimeFormatter.mmss(stat.duration)) (\(Int((stat.ratio * 100).rounded()))%)")
                                .font(.system(size: 11.5))
                                .monospacedDigit()
                                .foregroundStyle(SoraTheme.inkSecondary)
                        }
                    }
                }
            }

            Divider().overlay(SoraTheme.hairline)

            VStack(alignment: .leading, spacing: 2) {
                Button {
                    beginTitleEditing(for: meeting)
                } label: {
                    Label("회의 제목 변경", systemImage: "pencil")
                        .font(.system(size: 13))
                        .foregroundStyle(SoraTheme.inkPrimary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 5)
                }
                .buttonStyle(.plain)

                Button {
                    showMeetingInfoPopover = false
                    viewModel.requestDateEdit(for: meeting.id)
                } label: {
                    Label("회의 날짜 변경...", systemImage: "calendar")
                        .font(.system(size: 13))
                        .foregroundStyle(SoraTheme.inkPrimary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 5)
                }
                .buttonStyle(.plain)

                Button {
                    viewModel.togglePinMeeting(meeting.id)
                    showMeetingInfoPopover = false
                } label: {
                    Label(meeting.isPinned ? "상단 고정 해제" : "상단에 고정", systemImage: meeting.isPinned ? "pin.slash" : "pin")
                        .font(.system(size: 13))
                        .foregroundStyle(SoraTheme.inkPrimary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 5)
                }
                .buttonStyle(.plain)

                Button {
                    showMeetingInfoPopover = false
                    viewModel.runTranscription(for: meeting.id)
                } label: {
                    Label("현재 모델로 다시 전사", systemImage: "arrow.clockwise")
                        .font(.system(size: 13))
                        .foregroundStyle(SoraTheme.inkPrimary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 5)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .frame(width: 284)
        .background(SoraTheme.canvas)
    }

    func speakerRenameSheet(_ speaker: SpeakerProfile) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("화자 이름 변경")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(SoraTheme.inkPrimary)
            TextField("예: 김민수, 박지영", text: $renameDraft)
                .textFieldStyle(.roundedBorder)
                .onSubmit {
                    if let meeting = viewModel.selectedMeeting {
                        viewModel.renameSpeaker(meetingID: meeting.id, speakerID: speaker.id, newName: renameDraft)
                    }
                    renamingSpeaker = nil
                }
            HStack {
                Spacer()
                Button("취소") { renamingSpeaker = nil }
                Button("저장") {
                    if let meeting = viewModel.selectedMeeting {
                        viewModel.renameSpeaker(meetingID: meeting.id, speakerID: speaker.id, newName: renameDraft)
                    }
                    renamingSpeaker = nil
                }
                .buttonStyle(.borderedProminent)
                .tint(SoraTheme.accent)
            }
        }
        .padding(20)
        .frame(width: 320)
    }

    func newSpeakerSheet(for segment: TranscriptSegment) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("새 화자 추가 및 지정")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(SoraTheme.inkPrimary)
            TextField("새 화자 이름", text: $newSpeakerNameDraft)
                .textFieldStyle(.roundedBorder)
                .onSubmit {
                    if let meeting = viewModel.selectedMeeting {
                        viewModel.createSpeakerAndAssign(meetingID: meeting.id, segmentID: segment.id, name: newSpeakerNameDraft)
                    }
                    addingSpeakerForSegment = nil
                }
            HStack {
                Spacer()
                Button("취소") { addingSpeakerForSegment = nil }
                Button("추가") {
                    if let meeting = viewModel.selectedMeeting {
                        viewModel.createSpeakerAndAssign(meetingID: meeting.id, segmentID: segment.id, name: newSpeakerNameDraft)
                    }
                    addingSpeakerForSegment = nil
                }
                .buttonStyle(.borderedProminent)
                .tint(SoraTheme.accent)
            }
        }
        .padding(20)
        .frame(width: 320)
    }

    // MARK: - Helpers
    func activePlayingSegmentID(in segments: [TranscriptSegment]) -> UUID? {
        guard !segments.isEmpty else { return nil }
        let t = player.currentTime
        if let exact = segments.first(where: { t >= $0.startTime && t <= max($0.endTime, $0.startTime + 0.35) }) {
            return exact.id
        }
        if let prior = segments.last(where: { $0.startTime <= t + 0.001 }) {
            return prior.id
        }
        return segments.first?.id
    }

    func isCurrentMomentBookmarked(_ meeting: Meeting) -> Bool {
        guard let idx = SoraViewModel.closestSegmentIndex(in: meeting.segments, to: player.currentTime) else {
            return false
        }
        return meeting.segments[idx].isBookmarked
    }

    func cyclePlaybackSpeed() {
        let speeds: [Float] = [0.75, 1.0, 1.25, 1.5, 2.0]
        if let idx = speeds.firstIndex(where: { abs($0 - player.playbackRate) < 0.05 }) {
            player.playbackRate = speeds[(idx + 1) % speeds.count]
        } else {
            player.playbackRate = 1.0
        }
    }

    func formattedSpeed(_ rate: Float) -> String {
        if abs(rate - Float(Int(rate))) < 0.01 {
            return "\(Int(rate))×"
        }
        return String(format: "%.2g×", rate)
    }

    func totalNotesAndBookmarksCount(_ meeting: Meeting) -> Int {
        SoraViewModel.parsedNotes(for: meeting).count + SoraViewModel.resolvedBookmarks(for: meeting).count
    }

    func headerDateText(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ko_KR")
        if Calendar.current.isDateInToday(date) {
            f.dateFormat = "'오늘' a h:mm"
        } else if Calendar.current.isDateInYesterday(date) {
            f.dateFormat = "'어제' a h:mm"
        } else {
            f.dateFormat = "M월 d일 a h:mm"
        }
        return f.string(from: date)
    }

    func fullDateText(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ko_KR")
        f.dateFormat = "yyyy년 M월 d일 a h:mm"
        return f.string(from: date)
    }
}
