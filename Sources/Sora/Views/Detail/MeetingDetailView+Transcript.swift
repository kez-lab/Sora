import SwiftUI
import SoraCore

extension MeetingDetailView {
    // MARK: - Completed Meeting Body (Transcript + Inspector Columns + Bottom Waveform Deck)
    @ViewBuilder
    func completedMeetingBody(_ meeting: Meeting, detailWidth: CGFloat, isNarrow: Bool) -> some View {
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
    func transcriptToolbar(_ meeting: Meeting, transcriptWidth: CGFloat) -> some View {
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

    func speakerMenu(_ meeting: Meeting, compact: Bool) -> some View {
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

    func compactSpeakerLabel(_ fullName: String) -> String {
        let parts = fullName.split(separator: " ")
        if fullName.count > 9, parts.count >= 2 {
            return parts.suffix(2).joined(separator: " ")
        }
        return fullName
    }

    // MARK: - Expandable Document Search Bar
    func documentSearchBar(_ meeting: Meeting, horizontalPadding: CGFloat) -> some View {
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
    func transcriptStreamView(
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

                            TranscriptSegmentRow(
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

}
