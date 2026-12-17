import SwiftUI
import SoraCore

private enum DetailTab: String, CaseIterable, Identifiable {
    case transcript
    case notes

    var id: String { rawValue }
}

private struct ParsedStampedNote: Identifiable, Hashable {
    let id: String
    let timestamp: TimeInterval
    let text: String
    let matchingQuote: String?
    let speakerName: String?
}

struct MeetingDetailView: View {
    @ObservedObject var viewModel: SoraViewModel
    @ObservedObject var recorder: AudioRecorder
    @ObservedObject var player: AudioPlayer

    @State private var activeTab: DetailTab = .transcript
    @State private var showMeetingInfoPopover = false
    @State private var isEditingTitle = false
    @State private var showNoteComposer = false
    @State private var stampedNoteDraft = ""
    @State private var liveMemoDraft = ""

    @State private var renamingSpeaker: SpeakerProfile?
    @State private var renameDraft = ""
    @State private var addingSpeakerForSegment: TranscriptSegment?
    @State private var newSpeakerNameDraft = ""

    @FocusState private var isSearchFocused: Bool
    @FocusState private var isNoteComposerFocused: Bool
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

            // Floating obsidian toast
            if let toast = viewModel.toastMessage {
                Text(toast)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(SoraTheme.darkPillSurface, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .strokeBorder(SoraTheme.darkPillBorder, lineWidth: 0.75)
                    )
                    .shadow(color: .black.opacity(0.22), radius: 14, y: 5)
                    .padding(.bottom, 22)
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
                activeTab = .transcript
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                    isSearchFocused = true
                }
            }
        }
    }

    // MARK: - Main Workspace (Type A Structure — Waveform-Free Modern Studio)
    @ViewBuilder
    private func meetingWorkspace(_ meeting: Meeting) -> some View {
        let isRecordingThis = (meeting.status == .recording && viewModel.activeRecordingMeetingID == meeting.id)

        VStack(spacing: 0) {
            topBar(meeting, isRecordingThis: isRecordingThis)

            if isRecordingThis {
                liveRecordingView(meeting)
            } else if meeting.status == .processing {
                processingView(meeting)
            } else if meeting.status == .failed {
                failedView(meeting)
            } else {
                completedMeetingBody(meeting)
            }
        }
        .frame(maxWidth: 1120, maxHeight: .infinity, alignment: .top)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    // MARK: - Top Bar (Clean Title + Single Primary Record CTA + Share)
    private func topBar(_ meeting: Meeting, isRecordingThis: Bool) -> some View {
        HStack(spacing: 12) {
            HStack(spacing: 4) {
                if isEditingTitle {
                    TextField(
                        "회의 제목",
                        text: Binding(
                            get: { meeting.title },
                            set: { viewModel.updateMeetingTitle(meeting.id, title: $0) }
                        )
                    )
                    .textFieldStyle(.plain)
                    .font(SoraTheme.Typography.documentTitle)
                    .tracking(-0.5)
                    .foregroundStyle(SoraTheme.inkPrimary)
                    .focused($isTitleFocused)
                    .frame(maxWidth: 420)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(SoraTheme.subtleSurface, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                    .onSubmit {
                        isEditingTitle = false
                    }
                    .onChange(of: isTitleFocused) { _, focused in
                        if !focused {
                            isEditingTitle = false
                        }
                    }
                } else {
                    Button {
                        showMeetingInfoPopover.toggle()
                    } label: {
                        HStack(spacing: 7) {
                            Text(meeting.title.isEmpty ? "제목 없는 회의" : meeting.title)
                                .font(SoraTheme.Typography.documentTitle)
                                .tracking(-0.5)
                                .foregroundStyle(SoraTheme.inkPrimary)
                                .lineLimit(1)

                            Image(systemName: "chevron.down")
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(SoraTheme.inkSecondary)
                        }
                        .padding(.horizontal, 6)
                        .padding(.vertical, 4)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .soraHoverBackground(cornerRadius: 7)
                    .padding(.leading, -6)
                    .help("회의 정보 및 제목 변경")
                    .popover(isPresented: $showMeetingInfoPopover, arrowEdge: .bottom) {
                        meetingInfoPopover(meeting)
                    }
                }
            }

            Spacer(minLength: 12)

            if isRecordingThis {
                Button("녹음 취소") {
                    viewModel.cancelRecording()
                }
                .buttonStyle(.plain)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(SoraTheme.inkSecondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .soraHoverBackground(cornerRadius: 7)
            } else {
                // Quiet Export Menu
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
                        .font(.system(size: 14, weight: .regular))
                        .foregroundStyle(SoraTheme.inkBody)
                        .frame(width: 34, height: 34)
                        .contentShape(Rectangle())
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .soraHoverBackground(cornerRadius: 7)
                .help("공유 및 내보내기")

                // Single Primary Record CTA (Type A Signature)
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
                            .frame(width: 8, height: 8)
                        Text(recorder.isRecording ? "녹음 종료" : "새 녹음")
                            .font(.system(size: 13, weight: .semibold))
                    }
                    .foregroundStyle(recorder.isRecording ? .white : SoraTheme.primaryButtonInk)
                    .padding(.horizontal, 14)
                    .frame(height: 35)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(recorder.isRecording ? SoraTheme.finishRed : SoraTheme.primaryButtonFill)
                    )
                }
                .buttonStyle(.plain)
                .help(recorder.isRecording ? "녹음 종료 및 전사 (⌘R)" : "새 회의 녹음 시작 (⌘R)")
            }
        }
        .padding(.horizontal, 40)
        .frame(height: 68)
    }

    // MARK: - Completed Meeting Body (Modern Non-Waveform Player + Tabs + Stream)
    @ViewBuilder
    private func completedMeetingBody(_ meeting: Meeting) -> some View {
        // Reserved Modern Player Deck (Never floats over or obscures transcript!)
        if player.duration > 0 || meeting.duration > 0 {
            modernPlayerDeck(meeting)
                .padding(.horizontal, 40)
                .padding(.top, 4)
                .padding(.bottom, 18)
        }

        // Section Tabs + Search / Add Note Bar
        tabHeaderBar(meeting)
            .padding(.horizontal, 40)

        // Tab Body
        if activeTab == .transcript {
            transcriptStreamView(meeting)
        } else {
            notesAndBookmarksView(meeting)
        }
    }

    // MARK: - Modern Non-Waveform Player Deck
    private func modernPlayerDeck(_ meeting: Meeting) -> some View {
        let totalDuration = max(player.duration, meeting.duration)

        return VStack(spacing: 14) {
            SpeakerTimelineScrubber(
                duration: totalDuration,
                currentTime: player.currentTime,
                segments: meeting.segments,
                speakers: meeting.speakers,
                recordingMarkers: meeting.recordingMarkers,
                onSeek: { target in
                    player.seek(to: target)
                }
            )

            // Type A 3-Column Transport Bar
            ZStack {
                // Center: -10s · 44×44 Play/Pause · +10s
                HStack(spacing: 14) {
                    Button {
                        player.skip(by: -10)
                    } label: {
                        Image(systemName: "gobackward.10")
                            .font(.system(size: 18, weight: .regular))
                            .foregroundStyle(SoraTheme.inkBody)
                            .frame(width: 36, height: 36)
                    }
                    .buttonStyle(.plain)
                    .soraHoverBackground(cornerRadius: 18)
                    .help("10초 뒤로 (⌥←)")

                    Button {
                        player.togglePlayPause()
                    } label: {
                        Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(SoraTheme.primaryButtonInk)
                            .offset(x: player.isPlaying ? 0 : 1.5)
                            .frame(width: 44, height: 44)
                            .background(SoraTheme.primaryButtonFill, in: Circle())
                    }
                    .buttonStyle(.plain)
                    .help(player.isPlaying ? "일시정지" : "재생")

                    Button {
                        player.skip(by: 10)
                    } label: {
                        Image(systemName: "goforward.10")
                            .font(.system(size: 18, weight: .regular))
                            .foregroundStyle(SoraTheme.inkBody)
                            .frame(width: 36, height: 36)
                    }
                    .buttonStyle(.plain)
                    .soraHoverBackground(cornerRadius: 18)
                    .help("10초 앞으로 (⌥→)")
                }

                // Left & Right Columns
                HStack {
                    // Left: 00:32 / 01:21
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(TimeFormatter.mmss(player.currentTime))
                            .font(SoraTheme.Typography.elapsedLarge)
                            .monospacedDigit()
                            .tracking(-0.6)
                            .foregroundStyle(SoraTheme.inkPrimary)
                        Text("/")
                            .font(.system(size: 14))
                            .foregroundStyle(SoraTheme.inkTertiary)
                        Text(TimeFormatter.mmss(totalDuration))
                            .font(.system(size: 14, weight: .regular))
                            .monospacedDigit()
                            .foregroundStyle(SoraTheme.inkSecondary)
                    }

                    Spacer()

                    // Right: Speed + Bookmark Current Moment
                    HStack(spacing: 6) {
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

                        Button {
                            viewModel.toggleBookmarkAtCurrentTime(for: meeting)
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: isCurrentMomentBookmarked(meeting) ? "bookmark.fill" : "bookmark")
                                    .font(.system(size: 12.5, weight: .medium))
                                    .foregroundStyle(isCurrentMomentBookmarked(meeting) ? SoraTheme.accentStrong : SoraTheme.inkBody)
                                Text("표시")
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(isCurrentMomentBookmarked(meeting) ? SoraTheme.accentStrong : SoraTheme.inkBody)
                            }
                            .padding(.horizontal, 10)
                            .frame(height: 32)
                        }
                        .buttonStyle(.plain)
                        .soraHoverBackground(cornerRadius: 7)
                        .help("현재 시점 표시하기")
                    }
                }
            }
        }
    }

    // MARK: - Section Tab Header (전사문 | 표시와 메모 N + Search / + 메모 쓰기)
    private func tabHeaderBar(_ meeting: Meeting) -> some View {
        let notesCount = totalNotesAndBookmarksCount(meeting)

        return VStack(spacing: 0) {
            HStack(spacing: 12) {
                HStack(spacing: 26) {
                    tabButton(
                        title: "전사문",
                        count: nil,
                        isSelected: activeTab == .transcript
                    ) {
                        activeTab = .transcript
                    }

                    tabButton(
                        title: "표시와 메모",
                        count: notesCount > 0 ? notesCount : nil,
                        isSelected: activeTab == .notes
                    ) {
                        activeTab = .notes
                    }
                }

                Spacer()

                if activeTab == .transcript {
                    HStack(spacing: 8) {
                        // Compact speaker filter/rename menu (when speakers exist)
                        if !meeting.speakers.isEmpty {
                            speakerMenu(meeting)
                        }

                        if viewModel.isDocumentSearchVisible {
                            inlineSearchField(meeting)
                        } else {
                            Button {
                                viewModel.openDocumentSearch()
                            } label: {
                                Image(systemName: "magnifyingglass")
                                    .font(.system(size: 14, weight: .regular))
                                    .foregroundStyle(SoraTheme.inkBody)
                                    .frame(width: 32, height: 32)
                            }
                            .buttonStyle(.plain)
                            .soraHoverBackground(cornerRadius: 7)
                            .help("전사문 검색 (⌘F)")
                        }
                    }
                } else {
                    Button {
                        showNoteComposer = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                            isNoteComposerFocused = true
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "plus")
                                .font(.system(size: 12, weight: .semibold))
                            Text("메모 쓰기")
                                .font(.system(size: 13, weight: .semibold))
                        }
                        .foregroundStyle(SoraTheme.accentStrong)
                        .padding(.horizontal, 10)
                        .frame(height: 32)
                    }
                    .buttonStyle(.plain)
                    .soraHoverBackground(cornerRadius: 7)
                }
            }
            .frame(height: 48)

            Rectangle()
                .fill(SoraTheme.hairline)
                .frame(height: 1)
        }
    }

    private func tabButton(title: String, count: Int?, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                HStack(spacing: 5) {
                    Text(title)
                        .font(.system(size: 14.5, weight: isSelected ? .bold : .medium))
                        .foregroundStyle(isSelected ? SoraTheme.inkPrimary : SoraTheme.inkSecondary)
                    if let count {
                        Text("\(count)")
                            .font(.system(size: 13, weight: .medium))
                            .monospacedDigit()
                            .foregroundStyle(SoraTheme.inkSecondary)
                    }
                }
                .fixedSize(horizontal: true, vertical: false)
                Spacer(minLength: 0)
                Rectangle()
                    .fill(isSelected ? SoraTheme.inkPrimary : Color.clear)
                    .frame(height: 2)
            }
            .fixedSize(horizontal: true, vertical: false)
            .frame(height: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func speakerMenu(_ meeting: Meeting) -> some View {
        let activeFilterName: String? = {
            guard let id = viewModel.selectedSpeakerFilterID else { return nil }
            return meeting.speaker(for: id).displayName
        }()

        return Menu {
            if meeting.speakers.count > 1 {
                Button {
                    viewModel.selectedSpeakerFilterID = nil
                } label: {
                    if viewModel.selectedSpeakerFilterID == nil {
                        Label("모든 화자 보기", systemImage: "checkmark")
                    } else {
                        Text("모든 화자 보기")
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
        } label: {
            HStack(spacing: 5) {
                if let activeFilterName {
                    Circle()
                        .fill(SoraTheme.accent)
                        .frame(width: 6, height: 6)
                    Text(activeFilterName)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(SoraTheme.inkPrimary)
                } else {
                    Image(systemName: "person.2")
                        .font(.system(size: 12.5, weight: .regular))
                        .foregroundStyle(SoraTheme.inkSecondary)
                    if meeting.speakers.count > 1 {
                        Text("화자 \(meeting.speakers.count)")
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(SoraTheme.inkSecondary)
                    }
                }
            }
            .padding(.horizontal, 8)
            .frame(height: 30)
            .background(
                activeFilterName != nil ? SoraTheme.accentSoft : Color.clear,
                in: RoundedRectangle(cornerRadius: 7, style: .continuous)
            )
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .soraHoverBackground(cornerRadius: 7)
        .help("화자 필터 및 이름 변경")
    }

    private func inlineSearchField(_ meeting: Meeting) -> some View {
        let matches = viewModel.searchMatchingSegmentIDs(for: meeting)

        return HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 11.5))
                .foregroundStyle(SoraTheme.inkSecondary)

            TextField("전사문 검색...", text: $viewModel.inDocumentSearchQuery)
                .textFieldStyle(.plain)
                .font(.system(size: 12.5))
                .focused($isSearchFocused)
                .onSubmit {
                    viewModel.stepDocumentSearch(delta: 1)
                }

            if !viewModel.inDocumentSearchQuery.isEmpty {
                Text(matches.isEmpty ? "0" : "\(viewModel.currentSearchMatchIndex + 1)/\(matches.count)")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(SoraTheme.inkSecondary)

                Button {
                    viewModel.stepDocumentSearch(delta: -1)
                } label: {
                    Image(systemName: "chevron.up")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(SoraTheme.inkSecondary)
                        .frame(width: 18, height: 18)
                }
                .buttonStyle(.plain)

                Button {
                    viewModel.stepDocumentSearch(delta: 1)
                } label: {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(SoraTheme.inkSecondary)
                        .frame(width: 18, height: 18)
                }
                .buttonStyle(.plain)
            }

            Button {
                viewModel.closeDocumentSearch()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(SoraTheme.inkSecondary)
                    .frame(width: 20, height: 20)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 9)
        .frame(width: 230, height: 30)
        .background(SoraTheme.subtleSurface, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    // MARK: - Tab 1: Type A 3-Column Editorial Transcript Stream
    private func transcriptStreamView(_ meeting: Meeting) -> some View {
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
                            if meeting.segments.isEmpty && meeting.duration > 0 {
                                Button("지금 전사 시작") {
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

                            TypeATranscriptRow(
                                meeting: meeting,
                                segment: segment,
                                speaker: speaker,
                                showSpeakerDot: meeting.speakers.count > 1,
                                isActive: isPlayingRow || isSearchTarget,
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
                .padding(.horizontal, 26)
                .padding(.top, 10)
                .padding(.bottom, 48)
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

    // MARK: - Tab 2: 표시와 메모 (Matches notes.png + Freeform Paper Notes)
    private func notesAndBookmarksView(_ meeting: Meeting) -> some View {
        let stampedNotes = parseStampedNotes(from: meeting)
        let bookmarkedSegments = meeting.segments.filter(\.isBookmarked)

        return ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // Inline Stamped Note Composer (always shown if toggled or when adding)
                if showNoteComposer || (stampedNotes.isEmpty && bookmarkedSegments.isEmpty) {
                    HStack(spacing: 10) {
                        Image(systemName: "pencil")
                            .font(.system(size: 13))
                            .foregroundStyle(SoraTheme.inkSecondary)

                        TextField(
                            "\(TimeFormatter.mmss(player.currentTime)) 시점에 메모 남기기...",
                            text: $stampedNoteDraft
                        )
                        .textFieldStyle(.plain)
                        .font(.system(size: 14))
                        .foregroundStyle(SoraTheme.inkPrimary)
                        .focused($isNoteComposerFocused)
                        .onSubmit {
                            submitStampedNote(for: meeting)
                        }

                        Button {
                            submitStampedNote(for: meeting)
                        } label: {
                            Text("+ 추가")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(SoraTheme.accentStrong)
                                .padding(.horizontal, 10)
                                .frame(height: 32)
                        }
                        .buttonStyle(.plain)
                        .disabled(stampedNoteDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 46)
                    .background(SoraTheme.elevatedSurface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(SoraTheme.hairline, lineWidth: 1)
                    )
                }

                // Timestamped Notes List (notes.png style)
                if !stampedNotes.isEmpty {
                    VStack(spacing: 0) {
                        ForEach(stampedNotes) { item in
                            stampedNoteRow(
                                timestamp: item.timestamp,
                                title: item.text,
                                speakerName: item.speakerName,
                                quote: item.matchingQuote
                            )
                        }
                    }
                }

                // Bookmarked Segments List
                if !bookmarkedSegments.isEmpty {
                    VStack(alignment: .leading, spacing: 0) {
                        if !stampedNotes.isEmpty {
                            Text("표시한 발화")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(SoraTheme.inkSecondary)
                                .padding(.top, 8)
                                .padding(.bottom, 6)
                        }

                        ForEach(bookmarkedSegments) { seg in
                            let spk = meeting.speaker(for: seg.speakerID)
                            stampedNoteRow(
                                timestamp: seg.startTime,
                                title: seg.text,
                                speakerName: spk.displayName,
                                quote: nil,
                                onRemoveBookmark: {
                                    viewModel.toggleSegmentBookmark(meetingID: meeting.id, segmentID: seg.id)
                                }
                            )
                        }
                    }
                }

                // Freeform Borderless Meeting Memo Section
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("전체 메모")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(SoraTheme.inkSecondary)
                        Spacer()
                        Button {
                            viewModel.appendTimestampToNotes(meetingID: meeting.id, timestamp: player.currentTime)
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "clock")
                                    .font(.system(size: 11))
                                Text("현재 시각 삽입")
                                    .font(.system(size: 12, weight: .medium))
                            }
                            .foregroundStyle(SoraTheme.inkSecondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                        }
                        .buttonStyle(.plain)
                        .soraHoverBackground(cornerRadius: 6)
                    }

                    TextField(
                        "회의 핵심 내용, 결정 사항, 다음 액션을 자유롭게 메모하세요...",
                        text: Binding(
                            get: { meeting.notes },
                            set: { viewModel.updateMeetingNotes(meeting.id, notes: $0) }
                        ),
                        axis: .vertical
                    )
                    .textFieldStyle(.plain)
                    .font(.system(size: 14.5))
                    .lineSpacing(5)
                    .foregroundStyle(SoraTheme.inkPrimary)
                    .frame(minHeight: 110, alignment: .topLeading)
                }
                .padding(.top, 8)
            }
            .padding(.horizontal, 40)
            .padding(.top, 18)
            .padding(.bottom, 48)
        }
    }

    private func stampedNoteRow(
        timestamp: TimeInterval,
        title: String,
        speakerName: String?,
        quote: String?,
        onRemoveBookmark: (() -> Void)? = nil
    ) -> some View {
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 14) {
                Button {
                    player.seek(to: timestamp, autoPlay: true)
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "play.fill")
                            .font(.system(size: 9))
                        Text(TimeFormatter.mmss(timestamp))
                            .font(.system(size: 13, weight: .medium))
                            .monospacedDigit()
                    }
                    .foregroundStyle(SoraTheme.accentStrong)
                    .frame(width: 72, alignment: .leading)
                    .padding(.top, 2)
                }
                .buttonStyle(.plain)

                VStack(alignment: .leading, spacing: 5) {
                    Text(title)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(SoraTheme.inkPrimary)
                        .lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true)

                    if let speakerName {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(speakerName)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(SoraTheme.inkSecondary)
                            if let quote {
                                Text(quote)
                                    .font(.system(size: 13.5))
                                    .foregroundStyle(SoraTheme.inkSecondary)
                                    .lineLimit(2)
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                HStack(spacing: 4) {
                    Button {
                        player.seek(to: max(0, timestamp - 3), autoPlay: true)
                    } label: {
                        Image(systemName: "gobackward.5")
                            .font(.system(size: 13))
                            .foregroundStyle(SoraTheme.inkSecondary)
                            .frame(width: 30, height: 30)
                    }
                    .buttonStyle(.plain)
                    .soraHoverBackground(cornerRadius: 7)
                    .help("3초 전부터 듣기")

                    if let onRemoveBookmark {
                        Button(action: onRemoveBookmark) {
                            Image(systemName: "bookmark.fill")
                                .font(.system(size: 12))
                                .foregroundStyle(SoraTheme.accentStrong)
                                .frame(width: 28, height: 28)
                        }
                        .buttonStyle(.plain)
                        .soraHoverBackground(cornerRadius: 7)
                        .help("표시 해제")
                    }
                }
            }
            .padding(.vertical, 16)

            Rectangle()
                .fill(SoraTheme.lowline)
                .frame(height: 1)
        }
    }

    // MARK: - Live Recording View (Waveform-Free Modern Studio, inspired by wavelive.png)
    private func liveRecordingView(_ meeting: Meeting) -> some View {
        VStack(alignment: .leading, spacing: 22) {
            // Status + Large Tabular Timer
            HStack(alignment: .center) {
                HStack(spacing: 8) {
                    Circle()
                        .fill(recorder.isPaused ? SoraTheme.inkSecondary : SoraTheme.recordCrimson)
                        .frame(width: 9, height: 9)
                    Text(recorder.isPaused ? "일시정지됨" : "녹음 중")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(recorder.isPaused ? SoraTheme.inkSecondary : SoraTheme.accentStrong)
                    Text("· \(recorder.activeInputDeviceName)")
                        .font(.system(size: 12.5))
                        .foregroundStyle(SoraTheme.inkSecondary)
                }

                Spacer()

                Text(TimeFormatter.mmss(recorder.elapsedTime))
                    .font(.system(size: 29, weight: .medium))
                    .monospacedDigit()
                    .tracking(-0.8)
                    .foregroundStyle(SoraTheme.inkPrimary)
            }

            // Sleek Modern Live Level Rail (NO tall waveform)
            GeometryReader { geo in
                let level = recorder.isPaused ? 0.04 : CGFloat(max(0.05, min(1.0, recorder.currentLevel)))
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(SoraTheme.lowline)
                        .frame(height: 6)
                    Capsule()
                        .fill(recorder.isPaused ? SoraTheme.inkTertiary : SoraTheme.accent)
                        .frame(width: max(8, geo.size.width * level), height: 6)
                        .animation(reduceMotion ? nil : .easeOut(duration: 0.08), value: level)
                }
            }
            .frame(height: 8)

            // Centered Live Controls (matching wavelive.png)
            HStack(spacing: 10) {
                Spacer()

                Button {
                    recorder.togglePause()
                } label: {
                    Image(systemName: recorder.isPaused ? "play.fill" : "pause.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(SoraTheme.inkPrimary)
                        .frame(width: 40, height: 38)
                        .background(SoraTheme.subtleSurface, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                }
                .buttonStyle(.plain)
                .help(recorder.isPaused ? "녹음 재개" : "일시정지")

                Button {
                    viewModel.addRecordingBookmark()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "bookmark")
                            .font(.system(size: 13, weight: .medium))
                        Text("표시 남기기")
                            .font(.system(size: 13, weight: .medium))
                    }
                    .foregroundStyle(SoraTheme.inkPrimary)
                    .padding(.horizontal, 15)
                    .frame(height: 38)
                    .background(SoraTheme.subtleSurface, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                }
                .buttonStyle(.plain)
                .help("현재 시점 표시 (⌘M)")

                Button {
                    viewModel.stopRecordingAndTranscribe()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "stop.fill")
                            .font(.system(size: 10))
                        Text("녹음 종료")
                            .font(.system(size: 13, weight: .semibold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .frame(height: 38)
                    .background(SoraTheme.finishRed, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                }
                .buttonStyle(.plain)
                .help("녹음 종료 및 전사 시작 (⌘R)")

                Spacer()
            }

            Divider().overlay(SoraTheme.hairline)

            // Live Stamped Notes Section
            VStack(alignment: .leading, spacing: 14) {
                Text("표시와 메모")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(SoraTheme.inkPrimary)

                HStack(spacing: 10) {
                    Image(systemName: "pencil")
                        .font(.system(size: 13))
                        .foregroundStyle(SoraTheme.inkSecondary)

                    TextField("이 순간에 메모 남기기...", text: $liveMemoDraft)
                        .textFieldStyle(.plain)
                        .font(.system(size: 14))
                        .onSubmit {
                            appendLiveMemo()
                        }

                    Button {
                        appendLiveMemo()
                    } label: {
                        Text("+ 추가")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(SoraTheme.accentStrong)
                            .padding(.horizontal, 10)
                            .frame(height: 32)
                    }
                    .buttonStyle(.plain)
                    .disabled(liveMemoDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .padding(.horizontal, 14)
                .frame(height: 46)
                .background(SoraTheme.elevatedSurface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(SoraTheme.hairline, lineWidth: 1)
                )

                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        let lines = viewModel.liveNotesDraft
                            .components(separatedBy: .newlines)
                            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                            .filter { !$0.isEmpty }

                        ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                            HStack(alignment: .firstTextBaseline, spacing: 14) {
                                if let parsed = parseSingleNoteLine(line) {
                                    Text(TimeFormatter.mmss(parsed.0))
                                        .font(.system(size: 13, weight: .medium))
                                        .monospacedDigit()
                                        .foregroundStyle(SoraTheme.accentStrong)
                                        .frame(width: 54, alignment: .leading)
                                    Text(parsed.1)
                                        .font(.system(size: 14.5))
                                        .foregroundStyle(SoraTheme.inkPrimary)
                                } else {
                                    Text(line)
                                        .font(.system(size: 14.5))
                                        .foregroundStyle(SoraTheme.inkPrimary)
                                }
                                Spacer()
                            }
                            .padding(.vertical, 12)
                            Rectangle().fill(SoraTheme.lowline).frame(height: 1)
                        }

                        if !meeting.recordingMarkers.isEmpty {
                            HStack(spacing: 6) {
                                Image(systemName: "bookmark.fill")
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(SoraTheme.accentStrong)
                                Text("표시된 시점:")
                                    .font(.system(size: 12))
                                    .foregroundStyle(SoraTheme.inkSecondary)
                                ForEach(Array(meeting.recordingMarkers.enumerated()), id: \.offset) { _, stamp in
                                    Text(TimeFormatter.mmss(stamp))
                                        .font(.system(size: 12, weight: .medium))
                                        .monospacedDigit()
                                        .foregroundStyle(SoraTheme.accentStrong)
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 2)
                                        .background(SoraTheme.accentSoft, in: Capsule())
                                }
                            }
                            .padding(.top, 14)
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 40)
        .padding(.top, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    // MARK: - Processing & Error & Empty States
    private func processingView(_ meeting: Meeting) -> some View {
        VStack(spacing: 16) {
            Spacer()
            ProgressView()
                .controlSize(.large)
                .tint(SoraTheme.accent)

            Text(viewModel.processingStage.isBusy ? viewModel.processingStage.label : "회의록을 정리하는 중...")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(SoraTheme.inkPrimary)

            Text("모든 음성 인식과 화자 분리는 Apple Silicon 기기 내에서만 처리됩니다.")
                .font(.system(size: 13.5))
                .foregroundStyle(SoraTheme.inkSecondary)

            Button("작업 취소") {
                viewModel.cancelProcessing()
            }
            .buttonStyle(.plain)
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(SoraTheme.inkSecondary)
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(SoraTheme.subtleSurface, in: RoundedRectangle(cornerRadius: 8))
            .padding(.top, 6)

            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func failedView(_ meeting: Meeting) -> some View {
        VStack(spacing: 14) {
            Spacer()
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 32, weight: .light))
                .foregroundStyle(SoraTheme.accent)

            Text("전사를 완료하지 못했습니다")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(SoraTheme.inkPrimary)

            if let msg = meeting.errorMessage, !msg.isEmpty {
                Text(msg)
                    .font(.system(size: 13.5))
                    .foregroundStyle(SoraTheme.inkSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 420)
            }

            Button("다시 전사하기") {
                viewModel.runTranscription(for: meeting.id)
            }
            .buttonStyle(.plain)
            .font(.system(size: 13.5, weight: .semibold))
            .foregroundStyle(SoraTheme.primaryButtonInk)
            .padding(.horizontal, 18)
            .padding(.vertical, 9)
            .background(SoraTheme.primaryButtonFill, in: RoundedRectangle(cornerRadius: 8))
            .padding(.top, 4)

            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var emptyWorkspace: some View {
        VStack(spacing: 18) {
            Spacer()

            SoraLogoMark(size: 48)

            VStack(spacing: 6) {
                Text("새 회의 기록 시작하기")
                    .font(.system(size: 21, weight: .bold))
                    .tracking(-0.4)
                    .foregroundStyle(SoraTheme.inkPrimary)
                Text("녹음이 끝나면 기기 안에서 바로 전사와 화자 분리가 완료됩니다.")
                    .font(.system(size: 14))
                    .foregroundStyle(SoraTheme.inkSecondary)
            }

            HStack(spacing: 10) {
                Button {
                    viewModel.startNewRecording()
                } label: {
                    HStack(spacing: 7) {
                        Circle()
                            .fill(SoraTheme.recordCrimson)
                            .frame(width: 8, height: 8)
                        Text("새 녹음")
                            .font(.system(size: 13.5, weight: .semibold))
                    }
                    .foregroundStyle(SoraTheme.primaryButtonInk)
                    .padding(.horizontal, 18)
                    .frame(height: 38)
                    .background(SoraTheme.primaryButtonFill, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                }
                .buttonStyle(.plain)

                Button {
                    viewModel.importAudioFile()
                } label: {
                    Text("오디오 파일 불러오기")
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundStyle(SoraTheme.inkBody)
                        .padding(.horizontal, 14)
                        .frame(height: 38)
                        .background(SoraTheme.subtleSurface, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 4)

            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Popovers & Sheets
    private func meetingInfoPopover(_ meeting: Meeting) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(fullDateText(meeting.createdAt))
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(SoraTheme.inkPrimary)
                Text("\(TimeFormatter.mmss(meeting.duration)) · 화자 \(max(1, meeting.speakers.count))명 · 발화 \(meeting.segments.count)개")
                    .font(.system(size: 12))
                    .foregroundStyle(SoraTheme.inkSecondary)
            }

            Divider()

            Button {
                showMeetingInfoPopover = false
                isEditingTitle = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                    isTitleFocused = true
                }
            } label: {
                Label("제목 변경", systemImage: "pencil")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            .font(.system(size: 13))

            Button {
                viewModel.togglePinMeeting(meeting.id)
                showMeetingInfoPopover = false
            } label: {
                Label(meeting.isPinned ? "상단 고정 해제" : "사이드바 상단에 고정", systemImage: meeting.isPinned ? "pin.slash" : "pin")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            .font(.system(size: 13))

            Button {
                showMeetingInfoPopover = false
                viewModel.runTranscription(for: meeting.id)
            } label: {
                Label("다시 전사하기", systemImage: "arrow.clockwise")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            .font(.system(size: 13))

            Divider()

            Button(role: .destructive) {
                showMeetingInfoPopover = false
                viewModel.deleteMeeting(meeting.id)
            } label: {
                Label("회의 삭제", systemImage: "trash")
                    .foregroundStyle(SoraTheme.accentStrong)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            .font(.system(size: 13))
        }
        .padding(14)
        .frame(width: 240)
    }

    private func speakerRenameSheet(_ speaker: SpeakerProfile) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("화자 이름 변경")
                .font(.system(size: 16, weight: .bold))
            TextField("이름 입력 (예: 윤지호, 박연우)", text: $renameDraft)
                .textFieldStyle(.roundedBorder)
            HStack {
                Spacer()
                Button("취소") { renamingSpeaker = nil }
                Button("저장") {
                    if let meeting = viewModel.selectedMeeting {
                        viewModel.renameSpeaker(meetingID: meeting.id, speakerID: speaker.id, newName: renameDraft)
                    }
                    renamingSpeaker = nil
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 320)
    }

    private func newSpeakerSheet(for segment: TranscriptSegment) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("새 화자 추가 및 지정")
                .font(.system(size: 16, weight: .bold))
            TextField("화자 이름", text: $newSpeakerNameDraft)
                .textFieldStyle(.roundedBorder)
            HStack {
                Spacer()
                Button("취소") { addingSpeakerForSegment = nil }
                Button("추가") {
                    if let meeting = viewModel.selectedMeeting {
                        viewModel.createSpeakerAndAssign(meetingID: meeting.id, segmentID: segment.id, name: newSpeakerNameDraft)
                    }
                    addingSpeakerForSegment = nil
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 320)
    }

    // MARK: - Helpers
    private func activePlayingSegmentID(in segments: [TranscriptSegment]) -> UUID? {
        guard !segments.isEmpty else { return nil }
        let t = player.currentTime
        if let direct = segments.first(where: { t >= $0.startTime && t <= max($0.endTime, $0.startTime + 0.35) }) {
            return direct.id
        }
        if player.isPlaying || t > 0 {
            return segments.last(where: { $0.startTime <= t })?.id
        }
        return nil
    }

    private func isCurrentMomentBookmarked(_ meeting: Meeting) -> Bool {
        if let idx = SoraViewModel.closestSegmentIndex(in: meeting.segments, to: player.currentTime) {
            return meeting.segments[idx].isBookmarked
        }
        return false
    }

    private func cyclePlaybackSpeed() {
        let speeds: [Float] = [1.0, 1.25, 1.5, 2.0]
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

    private func submitStampedNote(for meeting: Meeting) {
        let text = stampedNoteDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        viewModel.appendStampedNote(meetingID: meeting.id, timestamp: player.currentTime, text: text)
        stampedNoteDraft = ""
    }

    private func appendLiveMemo() {
        let text = liveMemoDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        let stamp = TimeFormatter.mmss(recorder.elapsedTime)
        let entry = "[\(stamp)] \(text)"
        if viewModel.liveNotesDraft.isEmpty {
            viewModel.liveNotesDraft = entry
        } else {
            viewModel.liveNotesDraft += "\n\(entry)"
        }
        liveMemoDraft = ""
        viewModel.showToast("\(stamp)에 메모를 남겼습니다")
    }

    private func totalNotesAndBookmarksCount(_ meeting: Meeting) -> Int {
        meeting.bookmarkedCount + parseStampedNotes(from: meeting).count
    }

    private func parseStampedNotes(from meeting: Meeting) -> [ParsedStampedNote] {
        let lines = meeting.notes.components(separatedBy: .newlines)
        var results: [ParsedStampedNote] = []
        for (idx, raw) in lines.enumerated() {
            guard let (ts, text) = parseSingleNoteLine(raw) else { continue }
            var quote: String?
            var speakerName: String?
            if let segIdx = SoraViewModel.closestSegmentIndex(in: meeting.segments, to: ts) {
                let seg = meeting.segments[segIdx]
                quote = seg.text
                speakerName = meeting.speaker(for: seg.speakerID).displayName
            }
            results.append(ParsedStampedNote(
                id: "\(idx)-\(Int(ts))",
                timestamp: ts,
                text: text,
                matchingQuote: quote,
                speakerName: speakerName
            ))
        }
        return results
    }

    private func parseSingleNoteLine(_ line: String) -> (TimeInterval, String)? {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.hasPrefix("["), let closeIdx = trimmed.firstIndex(of: "]") else { return nil }
        let stampStr = String(trimmed[trimmed.index(after: trimmed.startIndex)..<closeIdx])
        let parts = stampStr.split(separator: ":").compactMap { Int($0) }
        let seconds: TimeInterval
        if parts.count == 2 {
            seconds = TimeInterval(parts[0] * 60 + parts[1])
        } else if parts.count == 3 {
            seconds = TimeInterval(parts[0] * 3600 + parts[1] * 60 + parts[2])
        } else {
            return nil
        }
        let remainder = trimmed[trimmed.index(after: closeIdx)...].trimmingCharacters(in: .whitespaces)
        guard !remainder.isEmpty else { return nil }
        return (seconds, remainder)
    }

    private func fullDateText(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ko_KR")
        f.dateFormat = "yyyy년 M월 d일 a h:mm"
        return f.string(from: date)
    }
}

// MARK: - Type A 3-Column Editorial Transcript Row
private struct TypeATranscriptRow: View {
    let meeting: Meeting
    let segment: TranscriptSegment
    let speaker: SpeakerProfile
    let showSpeakerDot: Bool
    let isActive: Bool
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
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            // Col 1: Timestamp (58pt)
            Button(action: onSeek) {
                Text(TimeFormatter.mmss(segment.startTime))
                    .font(.system(size: 13, weight: isActive ? .semibold : .regular))
                    .monospacedDigit()
                    .foregroundStyle(isActive ? SoraTheme.accentStrong : SoraTheme.inkSecondary)
                    .frame(width: 58, alignment: .leading)
            }
            .buttonStyle(.plain)

            // Col 2: Speaker (76pt) with click-to-reassign/rename Menu
            HStack(spacing: 5) {
                if showSpeakerDot {
                    Circle()
                        .fill(SoraTheme.speakerColor(index: speaker.colorIndex))
                        .frame(width: 6.5, height: 6.5)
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
                    Text(speaker.displayName)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(SoraTheme.inkPrimary)
                        .lineLimit(1)
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
            }
            .frame(width: 78, alignment: .leading)

            // Col 3: Body Text (click to seek, or inline edit)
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
                        .foregroundStyle(SoraTheme.accentStrong)

                        Button("취소") {
                            isEditing = false
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 12))
                        .foregroundStyle(SoraTheme.inkSecondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                Button(action: onSeek) {
                    highlightedText(segment.text, query: searchQuery)
                        .font(SoraTheme.Typography.scaledBody(fontScale))
                        .foregroundStyle(isActive ? SoraTheme.inkPrimary : SoraTheme.inkBody)
                        .lineSpacing(5)
                        .tracking(-0.15)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.plain)
            }

            // Rightmost Bookmark Flag (Type A: vermilion when bookmarked, revealed on hover/active)
            Button(action: onToggleBookmark) {
                Image(systemName: segment.isBookmarked ? "bookmark.fill" : "bookmark")
                    .font(.system(size: 13.5, weight: .regular))
                    .foregroundStyle(segment.isBookmarked ? SoraTheme.accentStrong : SoraTheme.inkSecondary)
                    .frame(width: 30, height: 28)
            }
            .buttonStyle(.plain)
            .opacity(segment.isBookmarked || isHovered || isActive ? 1 : 0)
            .padding(.leading, 8)
            .help(segment.isBookmarked ? "표시 해제" : "중요 발화 표시")
        }
        .padding(.vertical, 13)
        .padding(.leading, 14)
        .padding(.trailing, 8)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(isActive ? SoraTheme.accentSoft : (isHovered ? SoraTheme.hoverSurface : Color.clear))
        )
        .overlay(alignment: .leading) {
            if isActive {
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

    private func highlightedText(_ source: String, query: String) -> Text {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return Text(source) }

        var attributed = AttributedString(source)
        let lowerSource = source.lowercased()
        let lowerQuery = trimmed.lowercased()
        var searchStart = lowerSource.startIndex

        while let range = lowerSource.range(of: lowerQuery, range: searchStart..<lowerSource.endIndex) {
            if let attrRange = Range(range, in: attributed) {
                attributed[attrRange].backgroundColor = SoraTheme.accent.opacity(0.20)
                attributed[attrRange].foregroundColor = SoraTheme.inkPrimary
            }
            searchStart = range.upperBound
        }
        return Text(attributed)
    }
}
