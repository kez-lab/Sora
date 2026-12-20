import SwiftUI
import SoraCore

struct MeetingDetailView: View {
    @ObservedObject var viewModel: SoraViewModel
    @ObservedObject var recorder: AudioRecorder
    @ObservedObject var player: AudioPlayer

    @State private var showMeetingInfoPopover = false
    @State private var isEditingTitle = false
    @State private var titleDraft = ""
    @State private var isHoveringTitle = false
    @State private var isEditingRawNotes = false

    @State private var renamingSpeaker: SpeakerProfile?
    @State private var renameDraft = ""
    @State private var addingSpeakerForSegment: TranscriptSegment?
    @State private var newSpeakerNameDraft = ""

    @FocusState private var isSearchFocused: Bool
    @FocusState private var isNoteComposerFocused: Bool
    @FocusState private var isLiveMemoFocused: Bool
    @FocusState private var isTitleFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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

    private func beginTitleEditing(for meeting: Meeting) {
        showMeetingInfoPopover = false
        titleDraft = meeting.title
        isEditingTitle = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            isTitleFocused = true
        }
    }

    private func commitTitleEditing(for meetingID: UUID) {
        guard isEditingTitle else { return }
        viewModel.commitMeetingTitle(meetingID, draft: titleDraft)
        isEditingTitle = false
    }

    private func cancelTitleEditing() {
        isEditingTitle = false
    }

    // MARK: - Main Workspace (Option A Studio Shell)
    @ViewBuilder
    private func meetingWorkspace(_ meeting: Meeting) -> some View {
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
    private func topBar(_ meeting: Meeting, isRecordingThis: Bool, isNarrow: Bool) -> some View {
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

                    // Metadata subtitle: 오늘 오후 2:30 · 01:21 · 화자 3명 (omit speaker count until transcription completes)
                    HStack(spacing: 7) {
                        Text(headerDateText(meeting.createdAt))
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

    private var metaDot: some View {
        Circle()
            .fill(SoraTheme.inkSecondary.opacity(0.65))
            .frame(width: 3, height: 3)
    }

    // MARK: - Completed Meeting Body (Option A: Transcript + Inspector Columns + Bottom Waveform Deck)
    @ViewBuilder
    private func completedMeetingBody(_ meeting: Meeting, detailWidth: CGFloat, isNarrow: Bool) -> some View {
        let showSideInspector = !isNarrow && viewModel.isInspectorVisible
        let inspectorWidth: CGFloat = min(312, max(258, detailWidth * 0.285))
        let transcriptWidth = max(280, detailWidth - (showSideInspector ? inspectorWidth : 0))
        let useStackedRow = !viewModel.hideSpeakerLabels
            && (transcriptWidth < 590 || meeting.speakers.contains(where: { $0.displayName.count > 7 }))

        VStack(spacing: 0) {
            ZStack(alignment: .trailing) {
                HStack(spacing: 0) {
                    // Center Transcript Column
                    VStack(spacing: 0) {
                        transcriptToolbar(meeting, transcriptWidth: transcriptWidth)
                        if viewModel.isDocumentSearchVisible {
                            documentSearchBar(meeting, horizontalPadding: isNarrow ? 20 : 28)
                        }
                        transcriptStreamView(
                            meeting,
                            useStackedRow: useStackedRow,
                            horizontalPadding: isNarrow ? 12 : 18
                        )
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                    // Right Inspector Column (Side-by-side on wide windows)
                    if showSideInspector {
                        Rectangle()
                            .fill(SoraTheme.hairline)
                            .frame(width: 1)
                        notesInspector(meeting, isNarrow: false)
                            .frame(width: inspectorWidth)
                    }
                }

                // Slide-over Inspector Drawer on Narrow Windows (< 780pt detail width)
                if isNarrow && viewModel.isNarrowInspectorPresented {
                    Color.black.opacity(0.22)
                        .ignoresSafeArea()
                        .onTapGesture {
                            withAnimation(SoraTheme.animation(reduceMotion: reduceMotion)) {
                                viewModel.isNarrowInspectorPresented = false
                            }
                        }

                    notesInspector(meeting, isNarrow: true)
                        .frame(width: min(320, detailWidth * 0.88))
                        .overlay(alignment: .leading) {
                            Rectangle().fill(SoraTheme.hairline).frame(width: 1)
                        }
                        .shadow(color: .black.opacity(0.18), radius: 22, x: -4)
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            // Bottom Anchored Waveform Transport Deck
            if player.duration > 0 || meeting.duration > 0 {
                Rectangle()
                    .fill(SoraTheme.hairline)
                    .frame(height: 1)
                bottomPlayerDeck(meeting, isNarrow: isNarrow)
            }
        }
    }

    // MARK: - Transcript Sub-Toolbar (전사문 N · 따라가기 · 화자 · 표시 필터 · 검색)
    private func transcriptToolbar(_ meeting: Meeting, transcriptWidth: CGFloat) -> some View {
        let visibleCount = viewModel.visibleSegments(for: meeting).count
        let padH: CGFloat = transcriptWidth < 590 ? 20 : 28
        let showFollowLabel = transcriptWidth >= 460

        return VStack(spacing: 0) {
            HStack(spacing: 6) {
                HStack(spacing: 7) {
                    Text("전사문")
                        .font(SoraTheme.Typography.sectionTitle)
                        .foregroundStyle(SoraTheme.inkPrimary)
                    Text("\(visibleCount)")
                        .font(.system(size: 13, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(SoraTheme.inkSecondary)
                }

                Spacer(minLength: 8)

                // Playback Follow Toggle ("따라가기")
                Button {
                    viewModel.followPlayback.toggle()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "scope")
                            .font(.system(size: 13.5, weight: .medium))
                        if showFollowLabel {
                            Text("따라가기")
                                .font(.system(size: 13, weight: .medium))
                        }
                    }
                    .foregroundStyle(viewModel.followPlayback ? SoraTheme.accent : SoraTheme.inkSecondary)
                    .padding(.horizontal, 8)
                    .frame(height: 30)
                }
                .buttonStyle(.plain)
                .soraHoverBackground(cornerRadius: 7)
                .help(viewModel.followPlayback ? "재생 위치 따라가기 켜짐 (⌘L)" : "재생 위치 따라가기 꺼짐 (⌘L)")

                // Speakerless View Toggle ("화자 없이")
                Button {
                    viewModel.toggleHideSpeakerLabels()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "text.alignleft")
                            .font(.system(size: 13, weight: .medium))
                        if transcriptWidth >= 500 {
                            Text("화자 없이")
                                .font(.system(size: 13, weight: .medium))
                        }
                    }
                    .foregroundStyle(viewModel.hideSpeakerLabels ? SoraTheme.accent : SoraTheme.inkSecondary)
                    .padding(.horizontal, 8)
                    .frame(height: 30)
                    .background(
                        viewModel.hideSpeakerLabels ? SoraTheme.accentSoft : Color.clear,
                        in: RoundedRectangle(cornerRadius: 7, style: .continuous)
                    )
                }
                .buttonStyle(.plain)
                .soraHoverBackground(cornerRadius: 7)
                .help(viewModel.hideSpeakerLabels ? "화자 구분 다시 표시 (⇧⌘S)" : "화자 구분 없이 보기 (⇧⌘S)")

                // Speaker Filter & Rename Menu
                if !meeting.speakers.isEmpty && !viewModel.hideSpeakerLabels {
                    speakerMenu(meeting, compact: transcriptWidth < 430)
                }

                // Bookmarked-Only Filter Toggle
                Button {
                    viewModel.showBookmarkedOnly.toggle()
                } label: {
                    Image(systemName: viewModel.showBookmarkedOnly ? "bookmark.fill" : "bookmark")
                        .font(.system(size: 13.5, weight: .regular))
                        .foregroundStyle(viewModel.showBookmarkedOnly ? SoraTheme.accent : SoraTheme.inkBody)
                        .frame(width: 30, height: 30)
                }
                .buttonStyle(.plain)
                .soraHoverBackground(cornerRadius: 7)
                .help(viewModel.showBookmarkedOnly ? "모든 발화 보기" : "표시한 발화만 보기")

                // In-Document Search Toggle
                Button {
                    if viewModel.isDocumentSearchVisible {
                        viewModel.closeDocumentSearch()
                    } else {
                        viewModel.openDocumentSearch()
                    }
                } label: {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundStyle(viewModel.isDocumentSearchVisible ? SoraTheme.accent : SoraTheme.inkBody)
                        .frame(width: 30, height: 30)
                }
                .buttonStyle(.plain)
                .soraHoverBackground(cornerRadius: 7)
                .help("전사문 검색 (⌘F)")
            }
            .padding(.leading, padH)
            .padding(.trailing, max(12, padH - 6))
            .frame(height: 48)

            Rectangle()
                .fill(SoraTheme.hairline)
                .frame(height: 1)
        }
    }

    private func speakerMenu(_ meeting: Meeting, compact: Bool) -> some View {
        let activeFilterName: String? = {
            guard let id = viewModel.selectedSpeakerFilterID else { return nil }
            return compactSpeakerLabel(meeting.speaker(for: id).displayName)
        }()

        let tintColor = activeFilterName != nil ? SoraTheme.accent : SoraTheme.inkBody

        return Menu {
            if meeting.speakers.count > 1 {
                Button {
                    viewModel.selectedSpeakerFilterID = nil
                } label: {
                    if viewModel.selectedSpeakerFilterID == nil {
                        Label("모든 화자", systemImage: "checkmark")
                    } else {
                        Text("모든 화자")
                    }
                }
                ForEach(meeting.speakers) { spk in
                    Button {
                        viewModel.selectedSpeakerFilterID = (viewModel.selectedSpeakerFilterID == spk.id) ? nil : spk.id
                    } label: {
                        if viewModel.selectedSpeakerFilterID == spk.id {
                            Label("\(spk.displayName)만 보기", systemImage: "checkmark")
                        } else {
                            Text("\(spk.displayName)만 보기")
                        }
                    }
                }
                Divider()
            }
            ForEach(meeting.speakers) { spk in
                Button("'\(spk.displayName)' 이름 변경...") {
                    renameDraft = spk.displayName
                    renamingSpeaker = spk
                }
            }
            Divider()
            Button("화자 구분 없이 보기") {
                viewModel.hideSpeakerLabels = true
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "person.2")
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(tintColor)
                if !compact {
                    Text(activeFilterName ?? "모든 화자")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(tintColor)
                        .lineLimit(1)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(tintColor.opacity(0.85))
                }
            }
            .padding(.horizontal, 8)
            .frame(height: 30)
            .background(
                activeFilterName != nil ? SoraTheme.accentSoft : Color.clear,
                in: RoundedRectangle(cornerRadius: 7, style: .continuous)
            )
            .contentShape(Rectangle())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .fixedSize()
        .soraHoverBackground(cornerRadius: 7)
        .help("화자 필터 및 이름 변경")
    }

    private func compactSpeakerLabel(_ fullName: String) -> String {
        let parts = fullName.split(separator: " ")
        if fullName.count > 9, parts.count >= 2 {
            return parts.suffix(2).joined(separator: " ")
        }
        return fullName
    }

    // MARK: - Expandable Document Search Bar (Matches A-compact.png)
    private func documentSearchBar(_ meeting: Meeting, horizontalPadding: CGFloat) -> some View {
        let matches = viewModel.searchMatchingSegmentIDs(for: meeting)
        let hasQuery = !viewModel.inDocumentSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        return HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(SoraTheme.inkSecondary)

            TextField("화자 또는 전사문 검색", text: $viewModel.inDocumentSearchQuery)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .foregroundStyle(SoraTheme.inkPrimary)
                .focused($isSearchFocused)
                .onSubmit {
                    viewModel.stepDocumentSearch(delta: 1)
                }
                .onExitCommand {
                    viewModel.closeDocumentSearch()
                }
                .onChange(of: viewModel.inDocumentSearchQuery) { _, _ in
                    viewModel.currentSearchMatchIndex = 0
                }

            if hasQuery {
                Text(matches.isEmpty ? "결과 없음" : "발화 \(viewModel.currentSearchMatchIndex + 1) / \(matches.count)")
                    .font(.system(size: 12.5))
                    .monospacedDigit()
                    .foregroundStyle(SoraTheme.inkSecondary)
                    .padding(.horizontal, 4)
            }

            Button {
                viewModel.stepDocumentSearch(delta: -1)
            } label: {
                Image(systemName: "chevron.up")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(SoraTheme.inkSecondary)
                    .frame(width: 26, height: 26)
            }
            .buttonStyle(.plain)
            .soraHoverBackground(cornerRadius: 6)
            .disabled(matches.isEmpty)
            .help("이전 검색 결과")

            Button {
                viewModel.stepDocumentSearch(delta: 1)
            } label: {
                Image(systemName: "chevron.down")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(SoraTheme.inkSecondary)
                    .frame(width: 26, height: 26)
            }
            .buttonStyle(.plain)
            .soraHoverBackground(cornerRadius: 6)
            .disabled(matches.isEmpty)
            .help("다음 검색 결과")

            Button {
                viewModel.closeDocumentSearch()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(SoraTheme.inkSecondary)
                    .frame(width: 26, height: 26)
            }
            .buttonStyle(.plain)
            .soraHoverBackground(cornerRadius: 6)
            .help("검색 닫기 (Esc)")
        }
        .padding(.leading, 12)
        .padding(.trailing, 6)
        .frame(height: 36)
        .background(SoraTheme.elevatedSurface, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(SoraTheme.hairline, lineWidth: 1)
        )
        .padding(.horizontal, horizontalPadding)
        .padding(.top, 10)
        .padding(.bottom, 4)
    }

    // MARK: - Transcript Stream (Adaptive 3-Column / Stacked 2-Row, Separate Playback & Search Highlights)
    private func transcriptStreamView(
        _ meeting: Meeting,
        useStackedRow: Bool,
        horizontalPadding: CGFloat
    ) -> some View {
        let visible = viewModel.visibleSegments(for: meeting)
        let activeSegmentID = activePlayingSegmentID(in: visible)
        let searchHighlightID = viewModel.activeSearchMatchSegmentID(for: meeting)

        return ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    if visible.isEmpty {
                        VStack(spacing: 10) {
                            Text(meeting.segments.isEmpty ? "아직 전사된 발화가 없습니다" : "조건에 맞는 발화가 없습니다")
                                .font(.system(size: 14))
                                .foregroundStyle(SoraTheme.inkSecondary)

                            if !meeting.segments.isEmpty {
                                Button("필터 초기화") {
                                    viewModel.selectedSpeakerFilterID = nil
                                    viewModel.showBookmarkedOnly = false
                                    viewModel.closeDocumentSearch()
                                }
                                .buttonStyle(.plain)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(SoraTheme.accent)
                            } else if meeting.duration > 0 {
                                Button("전사 시작") {
                                    viewModel.runTranscription(for: meeting.id)
                                }
                                .buttonStyle(.plain)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(SoraTheme.primaryButtonInk)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(SoraTheme.primaryButtonFill, in: RoundedRectangle(cornerRadius: 8))
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 64)
                    } else {
                        ForEach(Array(visible.enumerated()), id: \.element.id) { index, segment in
                            let speaker = meeting.speaker(for: segment.speakerID)
                            let isPlayingRow = (activeSegmentID == segment.id)
                            let isSearchTarget = (searchHighlightID == segment.id)

                            OptionATranscriptRow(
                                meeting: meeting,
                                segment: segment,
                                speaker: speaker,
                                showSpeakerDot: meeting.speakers.count > 1,
                                hideSpeakerLabels: viewModel.hideSpeakerLabels,
                                useStackedLayout: useStackedRow,
                                isPlaying: isPlayingRow,
                                isActiveSearchMatch: isSearchTarget,
                                searchQuery: viewModel.inDocumentSearchQuery,
                                fontScale: viewModel.transcriptFontScale,
                                canMergeWithPrevious: index > 0 && viewModel.selectedSpeakerFilterID == nil,
                                onSeek: {
                                    player.seek(to: segment.startTime, autoPlay: true)
                                },
                                onToggleBookmark: {
                                    viewModel.toggleSegmentBookmark(meetingID: meeting.id, segmentID: segment.id)
                                },
                                onReassignSpeaker: { newSpeakerID in
                                    viewModel.reassignSegmentSpeaker(meetingID: meeting.id, segmentID: segment.id, toSpeakerID: newSpeakerID)
                                },
                                onRenameSpeaker: {
                                    renameDraft = speaker.displayName
                                    renamingSpeaker = speaker
                                },
                                onAddNewSpeaker: {
                                    newSpeakerNameDraft = ""
                                    addingSpeakerForSegment = segment
                                },
                                onCopy: {
                                    viewModel.copySegmentToClipboard(meeting: meeting, segment: segment)
                                },
                                onMergePrevious: {
                                    viewModel.mergeSegmentWithPrevious(meetingID: meeting.id, segmentID: segment.id)
                                },
                                onSaveEdit: { updated in
                                    viewModel.updateSegmentText(meetingID: meeting.id, segmentID: segment.id, newText: updated)
                                }
                            )
                            .id(segment.id)
                        }
                    }
                }
                .padding(.horizontal, horizontalPadding)
                .padding(.top, 10)
                .padding(.bottom, 24)
            }
            .onChange(of: activeSegmentID) { _, newID in
                guard viewModel.followPlayback, !viewModel.isDocumentSearchVisible, let newID else { return }
                withAnimation(SoraTheme.animation(reduceMotion: reduceMotion)) {
                    proxy.scrollTo(newID, anchor: .center)
                }
            }
            .onChange(of: viewModel.followPlayback) { _, isFollowing in
                if isFollowing, let activeSegmentID {
                    withAnimation(SoraTheme.animation(reduceMotion: reduceMotion)) {
                        proxy.scrollTo(activeSegmentID, anchor: .center)
                    }
                }
            }
            .onChange(of: searchHighlightID) { _, newID in
                if let newID {
                    withAnimation(SoraTheme.animation(reduceMotion: reduceMotion)) {
                        proxy.scrollTo(newID, anchor: .center)
                    }
                }
            }
        }
    }

    // MARK: - Right Inspector ("표시와 메모 N" — Side-by-Side or Narrow Slide-Over Drawer)
    private func notesInspector(_ meeting: Meeting, isNarrow: Bool) -> some View {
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

    private func inspectorNoteComposer(for meeting: Meeting) -> some View {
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

    // MARK: - Bottom Anchored Waveform Transport Deck (Matches A.png & A-compact.png)
    private func bottomPlayerDeck(_ meeting: Meeting, isNarrow: Bool) -> some View {
        let totalDuration = max(player.duration, meeting.duration)
        let resolvedBookmarks = SoraViewModel.resolvedBookmarks(for: meeting)
        let padH: CGFloat = isNarrow ? 16 : 26
        let currentMarked = isCurrentMomentBookmarked(meeting)

        return HStack(spacing: isNarrow ? 10 : 14) {
            // Transport Controls (-10s · Play/Pause · +10s)
            HStack(spacing: 5) {
                Button {
                    player.skip(by: -10)
                } label: {
                    Image(systemName: "gobackward.10")
                        .font(.system(size: 17, weight: .regular))
                        .foregroundStyle(SoraTheme.inkBody)
                        .frame(width: 32, height: 32)
                }
                .buttonStyle(.plain)
                .soraHoverBackground(cornerRadius: 7)
                .help("10초 뒤로 (⌥←)")

                Button {
                    player.togglePlayPause()
                } label: {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(SoraTheme.primaryButtonInk)
                        .offset(x: player.isPlaying ? 0 : 1.5)
                        .frame(width: 40, height: 40)
                        .background(SoraTheme.primaryButtonFill, in: Circle())
                }
                .buttonStyle(.plain)
                .help(player.isPlaying ? "일시 정지" : "재생")

                Button {
                    player.skip(by: 10)
                } label: {
                    Image(systemName: "goforward.10")
                        .font(.system(size: 17, weight: .regular))
                        .foregroundStyle(SoraTheme.inkBody)
                        .frame(width: 32, height: 32)
                }
                .buttonStyle(.plain)
                .soraHoverBackground(cornerRadius: 7)
                .help("10초 앞으로 (⌥→)")
            }

            // Elapsed Time
            Text(TimeFormatter.mmss(player.currentTime))
                .font(.system(size: 14, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(SoraTheme.inkPrimary)
                .fixedSize()

            // Acoustic Waveform Scrubber + Deduplicated Bookmark Pins
            SpeakerTimelineScrubber(
                duration: totalDuration,
                currentTime: player.currentTime,
                segments: meeting.segments,
                speakers: meeting.speakers,
                bookmarks: resolvedBookmarks,
                waveformPeaks: player.waveformPeaks,
                onSeek: { target in
                    player.seek(to: target)
                }
            )
            .frame(maxWidth: .infinity)

            // Total Duration
            Text(TimeFormatter.mmss(totalDuration))
                .font(.system(size: 14, weight: .regular))
                .monospacedDigit()
                .foregroundStyle(SoraTheme.inkSecondary)
                .fixedSize()

            // Speed Cycle Button
            Button {
                cyclePlaybackSpeed()
            } label: {
                Text(formattedSpeed(player.playbackRate))
                    .font(.system(size: 13.5, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(SoraTheme.inkBody)
                    .frame(minWidth: 38, minHeight: 32)
            }
            .buttonStyle(.plain)
            .soraHoverBackground(cornerRadius: 7)
            .help("재생 속도 변경")

            // Current-Moment Bookmark Toggle
            Button {
                viewModel.toggleBookmarkAtCurrentTime(for: meeting)
            } label: {
                Image(systemName: currentMarked ? "bookmark.fill" : "bookmark")
                    .font(.system(size: 14.5, weight: .medium))
                    .foregroundStyle(currentMarked ? SoraTheme.accent : SoraTheme.inkBody)
                    .frame(width: 32, height: 32)
            }
            .buttonStyle(.plain)
            .soraHoverBackground(cornerRadius: 7)
            .help(currentMarked ? "현재 발화 표시 해제 (⌘M)" : "현재 발화 표시 (⌘M)")

            // Quick Memo Focus Button
            Button {
                withAnimation(SoraTheme.animation(reduceMotion: reduceMotion)) {
                    viewModel.requestNoteComposerFocus(isNarrow: isNarrow)
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "square.and.pencil")
                        .font(.system(size: 13.5, weight: .medium))
                    if !isNarrow {
                        Text("메모")
                            .font(.system(size: 13, weight: .medium))
                    }
                }
                .foregroundStyle(SoraTheme.inkBody)
                .padding(.horizontal, isNarrow ? 0 : 10)
                .frame(minWidth: 34, minHeight: 32)
                .background(SoraTheme.subtleSurface, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            }
            .buttonStyle(.plain)
            .help("현재 시각에 메모 쓰기 (⌘J)")
        }
        .padding(.horizontal, padH)
        .padding(.vertical, 12)
        .frame(minHeight: 84)
        .background(SoraTheme.canvas)
    }

    // MARK: - Live Recording View (Option A Centered Studio Layout — Matches A-live.png)
    private func liveRecordingView(_ meeting: Meeting) -> some View {
        let entries = SoraViewModel.liveTimelineEntries(
            notesDraft: viewModel.liveNotesDraft,
            recordingMarkers: meeting.recordingMarkers
        )
        let lockedTime = viewModel.liveMemoTimestamp ?? recorder.elapsedTime
        let hasLiveMemo = !viewModel.liveMemoInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        return ScrollView {
            VStack(spacing: 0) {
                // Centered Live Meter
                VStack(spacing: 14) {
                    HStack(spacing: 7) {
                        if !recorder.isPaused {
                            Circle()
                                .fill(SoraTheme.recordCrimson)
                                .frame(width: 9, height: 9)
                        }
                        Text(recorder.isPaused ? "일시 정지" : "녹음 중")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(SoraTheme.inkBody)
                    }

                    Text(TimeFormatter.mmss(recorder.elapsedTime))
                        .font(.system(size: 58, weight: .medium))
                        .monospacedDigit()
                        .tracking(-1.8)
                        .foregroundStyle(SoraTheme.inkPrimary)

                    WaveformView(
                        samples: recorder.waveformSamples,
                        isActive: !recorder.isPaused,
                        accentColor: SoraTheme.accent
                    )
                    .frame(maxWidth: 540)
                    .frame(height: 70)
                    .padding(.vertical, 4)

                    HStack(spacing: 6) {
                        Image(systemName: "mic")
                            .font(.system(size: 13))
                        Text("\(recorder.activeInputDeviceName) · \(viewModel.selectedLanguage.displayName)")
                            .font(.system(size: 13))
                    }
                    .foregroundStyle(SoraTheme.inkSecondary)

                    HStack(spacing: 10) {
                        Button {
                            recorder.togglePause()
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: recorder.isPaused ? "play.fill" : "pause.fill")
                                    .font(.system(size: 12, weight: .semibold))
                                Text(recorder.isPaused ? "재개" : "일시 정지")
                                    .font(.system(size: 13.5, weight: .semibold))
                            }
                            .foregroundStyle(SoraTheme.inkBody)
                            .padding(.horizontal, 15)
                            .frame(height: 38)
                            .background(SoraTheme.subtleSurface, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .help(recorder.isPaused ? "녹음 재개" : "녹음 일시 정지")

                        Button {
                            viewModel.addRecordingBookmark()
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "bookmark")
                                    .font(.system(size: 13, weight: .medium))
                                Text("표시")
                                    .font(.system(size: 13.5, weight: .semibold))
                            }
                            .foregroundStyle(SoraTheme.inkBody)
                            .padding(.horizontal, 15)
                            .frame(height: 38)
                            .background(SoraTheme.subtleSurface, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .help("현재 시점 표시 (⌘M)")

                        Button {
                            viewModel.stopRecordingAndTranscribe()
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "stop.fill")
                                    .font(.system(size: 11))
                                Text("녹음 종료")
                                    .font(.system(size: 13.5, weight: .semibold))
                            }
                            .foregroundStyle(.white)
                            .padding(.horizontal, 16)
                            .frame(height: 38)
                            .background(SoraTheme.finishRed, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .help("녹음 종료 및 전사 시작 (⌘R)")
                    }
                    .padding(.top, 8)
                }
                .padding(.top, 36)
                .padding(.bottom, 28)

                Rectangle()
                    .fill(SoraTheme.hairline)
                    .frame(height: 1)

                // Live Notes & Markers Section
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 7) {
                        Text("표시와 메모")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(SoraTheme.inkPrimary)
                        Text("\(entries.count)")
                            .font(.system(size: 13, weight: .medium))
                            .monospacedDigit()
                            .foregroundStyle(SoraTheme.inkSecondary)
                    }
                    .padding(.top, 16)

                    // Live Note Composer with Locked First-Keystroke Timestamp
                    HStack(spacing: 10) {
                        Text(TimeFormatter.mmss(lockedTime))
                            .font(.system(size: 13, weight: .medium))
                            .monospacedDigit()
                            .foregroundStyle(SoraTheme.accent)
                            .help("입력을 시작한 시각")

                        TextField(
                            "이 순간에 메모 남기기",
                            text: Binding(
                                get: { viewModel.liveMemoInput },
                                set: { viewModel.updateLiveMemoInput($0) }
                            )
                        )
                        .textFieldStyle(.plain)
                        .font(.system(size: 14))
                        .foregroundStyle(SoraTheme.inkPrimary)
                        .focused($isLiveMemoFocused)
                        .onSubmit {
                            viewModel.submitLiveMemo()
                        }

                        Button {
                            viewModel.submitLiveMemo()
                        } label: {
                            Image(systemName: "arrow.up")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(hasLiveMemo ? SoraTheme.canvas : SoraTheme.inkSecondary)
                                .frame(width: 28, height: 28)
                                .background(
                                    hasLiveMemo ? SoraTheme.accent : SoraTheme.subtleSurface,
                                    in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                                )
                        }
                        .buttonStyle(.plain)
                        .disabled(!hasLiveMemo)
                        .help("메모 추가 (Return)")
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 44)
                    .background(SoraTheme.canvas, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(isLiveMemoFocused ? SoraTheme.accent : SoraTheme.hairline, lineWidth: isLiveMemoFocused ? 1.5 : 1)
                    )

                    if entries.isEmpty {
                        Text("메모를 쓰기 시작한 시각이 함께 남습니다.")
                            .font(.system(size: 13))
                            .foregroundStyle(SoraTheme.inkSecondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.vertical, 20)
                    } else {
                        VStack(spacing: 0) {
                            ForEach(entries) { entry in
                                HStack(alignment: .firstTextBaseline, spacing: 14) {
                                    Text(TimeFormatter.mmss(entry.timestamp))
                                        .font(.system(size: 13, weight: .medium))
                                        .monospacedDigit()
                                        .foregroundStyle(SoraTheme.accent)
                                        .frame(width: 48, alignment: .leading)

                                    if let text = entry.text {
                                        Text(text)
                                            .font(.system(size: 14.5))
                                            .foregroundStyle(SoraTheme.inkBody)
                                            .fixedSize(horizontal: false, vertical: true)
                                    } else {
                                        HStack(spacing: 6) {
                                            Image(systemName: "bookmark.fill")
                                                .font(.system(size: 12))
                                                .foregroundStyle(SoraTheme.accent)
                                            Text("중요 표시")
                                                .font(.system(size: 14.5, weight: .medium))
                                                .foregroundStyle(SoraTheme.inkBody)
                                        }
                                    }
                                    Spacer()
                                }
                                .padding(.vertical, 13)

                                Rectangle()
                                    .fill(SoraTheme.hairline)
                                    .frame(height: 1)
                            }
                        }
                    }
                }
                .padding(.bottom, 32)
            }
            .frame(maxWidth: 700)
            .padding(.horizontal, 28)
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: - Processing, Interrupted, Failed & Empty States (Option A)
    private func processingView(_ meeting: Meeting) -> some View {
        let progressValue: Double? = {
            if case .transcribing(let progress) = viewModel.processingStage {
                return min(1, max(0, progress))
            }
            return nil
        }()

        return VStack(spacing: 14) {
            Spacer()

            Image(systemName: "waveform")
                .font(.system(size: 36, weight: .light))
                .foregroundStyle(SoraTheme.accent)

            Text("대화를 글로 옮기고 있습니다")
                .font(.system(size: 22, weight: .bold))
                .tracking(-0.5)
                .foregroundStyle(SoraTheme.inkPrimary)

            Text("이 Mac에서 음성을 처리합니다. 중단해도 녹음은 남습니다.")
                .font(.system(size: 14.5))
                .foregroundStyle(SoraTheme.inkSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 400)

            if let progressValue {
                HStack(spacing: 10) {
                    GeometryReader { barGeo in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(SoraTheme.lowline)
                                .frame(height: 5)
                            Capsule()
                                .fill(SoraTheme.accent)
                                .frame(width: max(6, barGeo.size.width * CGFloat(progressValue)), height: 5)
                        }
                        .frame(maxHeight: .infinity, alignment: .center)
                    }
                    .frame(height: 12)
                    Text("\(Int((progressValue * 100).rounded()))%")
                        .font(.system(size: 13, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(SoraTheme.inkSecondary)
                }
                .frame(maxWidth: 300)
                .padding(.top, 4)
            } else {
                HStack(spacing: 8) {
                    ProgressView()
                        .controlSize(.small)
                        .tint(SoraTheme.accent)
                    Text(viewModel.processingStage.isBusy ? viewModel.processingStage.label : "준비 중...")
                        .font(.system(size: 13))
                        .foregroundStyle(SoraTheme.inkSecondary)
                }
                .padding(.top, 4)
            }

            Button("작업 중단") {
                viewModel.cancelProcessing()
            }
            .buttonStyle(.plain)
            .font(.system(size: 13.5, weight: .semibold))
            .foregroundStyle(SoraTheme.inkBody)
            .padding(.horizontal, 16)
            .frame(height: 36)
            .background(SoraTheme.subtleSurface, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .padding(.top, 8)

            Spacer()
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func interruptedView(_ meeting: Meeting, isNarrow: Bool) -> some View {
        VStack(spacing: 0) {
            VStack(spacing: 14) {
                Spacer()

                Image(systemName: "headphones")
                    .font(.system(size: 36, weight: .light))
                    .foregroundStyle(SoraTheme.accent)

                Text("녹음은 남아 있습니다")
                    .font(.system(size: 22, weight: .bold))
                    .tracking(-0.5)
                    .foregroundStyle(SoraTheme.inkPrimary)

                Text("전사를 시작하거나 녹음된 음성을 바로 다시 들을 수 있습니다.")
                    .font(.system(size: 14.5))
                    .foregroundStyle(SoraTheme.inkSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 400)

                Button("전사 시작") {
                    viewModel.runTranscription(for: meeting.id)
                }
                .buttonStyle(.plain)
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundStyle(SoraTheme.primaryButtonInk)
                .padding(.horizontal, 18)
                .frame(height: 38)
                .background(SoraTheme.primaryButtonFill, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .padding(.top, 6)

                Spacer()
            }
            .padding(.horizontal, 24)
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            if player.duration > 0 || meeting.duration > 0 {
                Rectangle().fill(SoraTheme.hairline).frame(height: 1)
                bottomPlayerDeck(meeting, isNarrow: isNarrow)
            }
        }
    }

    private func failedView(_ meeting: Meeting, isNarrow: Bool) -> some View {
        VStack(spacing: 0) {
            VStack(spacing: 14) {
                Spacer()

                Image(systemName: "exclamationmark.triangle")
                    .font(.system(size: 36, weight: .light))
                    .foregroundStyle(SoraTheme.warningAmber)

                Text("전사를 마치지 못했습니다")
                    .font(.system(size: 22, weight: .bold))
                    .tracking(-0.5)
                    .foregroundStyle(SoraTheme.inkPrimary)

                Text(meeting.errorMessage?.isEmpty == false
                     ? meeting.errorMessage!
                     : "음성 인식 모델을 받지 못했습니다. 네트워크 연결을 확인한 다음 다시 시도하세요.")
                    .font(.system(size: 14.5))
                    .foregroundStyle(SoraTheme.inkSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 420)

                HStack(spacing: 10) {
                    Button("다시 전사") {
                        viewModel.runTranscription(for: meeting.id)
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(SoraTheme.primaryButtonInk)
                    .padding(.horizontal, 18)
                    .frame(height: 38)
                    .background(SoraTheme.primaryButtonFill, in: RoundedRectangle(cornerRadius: 8, style: .continuous))

                    Button("모델 관리") {
                        viewModel.showModelManager = true
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(SoraTheme.inkBody)
                    .padding(.horizontal, 16)
                    .frame(height: 38)
                    .background(SoraTheme.subtleSurface, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .padding(.top, 6)

                Spacer()
            }
            .padding(.horizontal, 24)
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            if player.duration > 0 || meeting.duration > 0 {
                Rectangle().fill(SoraTheme.hairline).frame(height: 1)
                bottomPlayerDeck(meeting, isNarrow: isNarrow)
            }
        }
    }

    private var emptyWorkspace: some View {
        VStack(spacing: 14) {
            Spacer()

            if recorder.permissionDenied {
                Image(systemName: "mic.slash")
                    .font(.system(size: 38, weight: .light))
                    .foregroundStyle(SoraTheme.accent)

                Text("마이크 사용이 꺼져 있습니다")
                    .font(.system(size: 23, weight: .bold))
                    .tracking(-0.5)
                    .foregroundStyle(SoraTheme.inkPrimary)

                Text("시스템 설정의 개인정보 보호 및 보안에서 Sora의 마이크 접근을 허용해 주세요.")
                    .font(.system(size: 14.5))
                    .foregroundStyle(SoraTheme.inkSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 400)

                HStack(spacing: 10) {
                    Button("시스템 설정 열기") {
                        recorder.openMicrophonePrivacySettings()
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(SoraTheme.primaryButtonInk)
                    .padding(.horizontal, 18)
                    .frame(height: 38)
                    .background(SoraTheme.primaryButtonFill, in: RoundedRectangle(cornerRadius: 8, style: .continuous))

                    Button("오디오 파일 불러오기") {
                        viewModel.importAudioFile()
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(SoraTheme.inkBody)
                    .padding(.horizontal, 16)
                    .frame(height: 38)
                    .background(SoraTheme.subtleSurface, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .padding(.top, 8)

                Text("또는 오디오 파일을 이 창으로 끌어다 놓으세요")
                    .font(.system(size: 12))
                    .foregroundStyle(SoraTheme.inkTertiary)
                    .padding(.top, 2)
            } else {
                SoraLogoMark(size: 64)

                Text("첫 회의를 기록해 보세요")
                    .font(.system(size: 23, weight: .bold))
                    .tracking(-0.5)
                    .foregroundStyle(SoraTheme.inkPrimary)

                Text("녹음을 마치면 이 Mac에서 대화를 글로 옮기고 화자를 구분합니다.")
                    .font(.system(size: 14.5))
                    .foregroundStyle(SoraTheme.inkSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 400)

                HStack(spacing: 6) {
                    Image(systemName: "mic")
                        .font(.system(size: 13))
                    Text("\(recorder.activeInputDeviceName) · \(viewModel.selectedLanguage.displayName)")
                        .font(.system(size: 13))
                }
                .foregroundStyle(SoraTheme.inkSecondary)
                .padding(.top, 12)
                .overlay(alignment: .top) {
                    Rectangle()
                        .fill(SoraTheme.hairline)
                        .frame(width: 220, height: 1)
                }

                HStack(spacing: 10) {
                    Button {
                        viewModel.startNewRecording()
                    } label: {
                        HStack(spacing: 7) {
                            Circle()
                                .fill(SoraTheme.recordCrimson)
                                .frame(width: 8.5, height: 8.5)
                            Text("새 녹음")
                                .font(.system(size: 13.5, weight: .semibold))
                        }
                        .foregroundStyle(SoraTheme.primaryButtonInk)
                        .padding(.horizontal, 18)
                        .frame(height: 38)
                        .background(SoraTheme.primaryButtonFill, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .buttonStyle(.plain)

                    Button {
                        viewModel.importAudioFile()
                    } label: {
                        Text("오디오 파일 불러오기")
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(SoraTheme.inkBody)
                            .padding(.horizontal, 16)
                            .frame(height: 38)
                            .background(SoraTheme.subtleSurface, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, 8)

                Text("또는 오디오 파일을 이 창으로 끌어다 놓으세요")
                    .font(.system(size: 12))
                    .foregroundStyle(SoraTheme.inkTertiary)
                    .padding(.top, 2)
            }

            Spacer()
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Popovers & Sheets
    private func meetingInfoPopover(_ meeting: Meeting) -> some View {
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

    private func speakerRenameSheet(_ speaker: SpeakerProfile) -> some View {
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

    private func newSpeakerSheet(for segment: TranscriptSegment) -> some View {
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
    private func activePlayingSegmentID(in segments: [TranscriptSegment]) -> UUID? {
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

    private func isCurrentMomentBookmarked(_ meeting: Meeting) -> Bool {
        guard let idx = SoraViewModel.closestSegmentIndex(in: meeting.segments, to: player.currentTime) else {
            return false
        }
        return meeting.segments[idx].isBookmarked
    }

    private func cyclePlaybackSpeed() {
        let speeds: [Float] = [0.75, 1.0, 1.25, 1.5, 2.0]
        if let idx = speeds.firstIndex(where: { abs($0 - player.playbackRate) < 0.05 }) {
            player.playbackRate = speeds[(idx + 1) % speeds.count]
        } else {
            player.playbackRate = 1.0
        }
    }

    private func formattedSpeed(_ rate: Float) -> String {
        if abs(rate - Float(Int(rate))) < 0.01 {
            return "\(Int(rate))×"
        }
        return String(format: "%.2g×", rate)
    }

    private func totalNotesAndBookmarksCount(_ meeting: Meeting) -> Int {
        SoraViewModel.parsedNotes(for: meeting).count + SoraViewModel.resolvedBookmarks(for: meeting).count
    }

    private func headerDateText(_ date: Date) -> String {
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

    private func fullDateText(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ko_KR")
        f.dateFormat = "yyyy년 M월 d일 a h:mm"
        return f.string(from: date)
    }
}

// MARK: - Option A Adaptive Transcript Row (3-Column Wide / Stacked 2-Row Compact or Long Names)
private struct OptionATranscriptRow: View {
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

    // Wide layout (matches A.png): [54pt time] [80pt speaker] [body] [bookmark]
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

    // Stacked layout (matches A-compact.png): zero speaker/body overlap for narrow windows or long names!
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

// MARK: - Inspector Note Row (with Option B's recommended "3초 전부터 듣기" quick action)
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
