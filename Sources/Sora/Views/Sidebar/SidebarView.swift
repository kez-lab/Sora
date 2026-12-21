import SwiftUI
import SoraCore

struct SidebarView: View {
    @ObservedObject var viewModel: SoraViewModel
    @ObservedObject var recorder: AudioRecorder
    @State private var showEngineSettings = false

    var body: some View {
        VStack(spacing: 0) {
            headerSection
            if !viewModel.meetings.isEmpty {
                searchAndFilterSection
            }
            meetingList
            Divider().overlay(SoraTheme.hairline)
            localPrivacyFooter
        }
        .background(SoraTheme.sidebarSurface.ignoresSafeArea())
    }

    // MARK: - Brand Header
    private var headerSection: some View {
        HStack(spacing: 8) {
            SoraLogoMark(size: 21)
            Text("Sora")
                .font(.system(size: 17.5, weight: .bold))
                .tracking(-0.5)
                .foregroundStyle(SoraTheme.inkPrimary)

            Spacer()

            Button {
                viewModel.importAudioFile()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .semibold))
                    Text("가져오기")
                        .font(.system(size: 12, weight: .medium))
                }
                .foregroundStyle(SoraTheme.inkSecondary)
                .padding(.horizontal, 8)
                .frame(height: 26)
            }
            .buttonStyle(.plain)
            .soraHoverBackground(cornerRadius: 6)
            .help("오디오 파일 불러오기 (⌘I)")
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 10)
    }

    // MARK: - Search, Calendar & Segmented Filter Row
    private var searchAndFilterSection: some View {
        VStack(spacing: 9) {
            HStack(spacing: 6) {
                HStack(spacing: 7) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(SoraTheme.inkSecondary)
                    TextField("녹음, 화자, 메모 검색", text: $viewModel.searchQuery)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13))
                        .foregroundStyle(SoraTheme.inkPrimary)
                    if !viewModel.searchQuery.isEmpty {
                        Button {
                            viewModel.searchQuery = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 11.5))
                                .foregroundStyle(SoraTheme.inkTertiary)
                        }
                        .buttonStyle(.plain)
                        .help("검색어 지우기")
                    }
                }
                .padding(.horizontal, 10)
                .frame(height: 34)
                .background(SoraTheme.subtleSurface, in: RoundedRectangle(cornerRadius: 8, style: .continuous))

                let calendarActive = viewModel.isCalendarVisible || viewModel.selectedCalendarDate != nil
                Button {
                    withAnimation(.easeOut(duration: 0.16)) {
                        viewModel.isCalendarVisible.toggle()
                    }
                } label: {
                    ZStack(alignment: .topTrailing) {
                        Image(systemName: "calendar")
                            .font(.system(size: 13.5, weight: calendarActive ? .semibold : .regular))
                            .foregroundStyle(calendarActive ? SoraTheme.accent : SoraTheme.inkSecondary)
                            .frame(width: 34, height: 34)
                            .background(
                                calendarActive ? SoraTheme.accentSoft : SoraTheme.subtleSurface,
                                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                            )
                        if viewModel.selectedCalendarDate != nil && !viewModel.isCalendarVisible {
                            Circle()
                                .fill(SoraTheme.accent)
                                .frame(width: 6, height: 6)
                                .offset(x: -5, y: 5)
                        }
                    }
                }
                .buttonStyle(.plain)
                .help(viewModel.isCalendarVisible ? "캘린더 접기" : "날짜별 캘린더 열기")
            }

            HStack(spacing: 3) {
                ForEach(SidebarMeetingFilter.allCases) { filter in
                    let isSelected = viewModel.sidebarFilter == filter
                    Button {
                        viewModel.sidebarFilter = filter
                    } label: {
                        Text(filter.label)
                            .font(.system(size: 12.5, weight: isSelected ? .semibold : .regular))
                            .foregroundStyle(isSelected ? SoraTheme.inkPrimary : SoraTheme.inkSecondary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 26)
                            .background {
                                if isSelected {
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .fill(SoraTheme.overSurface)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                                .strokeBorder(SoraTheme.strongHairline, lineWidth: 0.75)
                                        )
                                        .shadow(color: .black.opacity(0.08), radius: 2, y: 1)
                                }
                            }
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(2.5)
            .background(SoraTheme.subtleSurface, in: RoundedRectangle(cornerRadius: 8, style: .continuous))

            // Quick navigation strip to open the full Archive List or Monthly Calendar hub
            HStack(spacing: 6) {
                let archiveListActive = viewModel.isArchivePresented && viewModel.archiveViewMode == .list
                let archiveCalActive = viewModel.isArchivePresented && viewModel.archiveViewMode == .calendar

                Button {
                    viewModel.toggleArchive(mode: .list)
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "tray.full")
                            .font(.system(size: 11.5, weight: archiveListActive ? .semibold : .medium))
                        Text("전체 기록")
                            .font(.system(size: 12, weight: archiveListActive ? .semibold : .medium))
                        Spacer(minLength: 2)
                        Text("\(viewModel.meetings.count)")
                            .font(.system(size: 10.5, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(archiveListActive ? SoraTheme.accent : SoraTheme.inkTertiary)
                    }
                    .foregroundStyle(archiveListActive ? SoraTheme.accent : SoraTheme.inkBody)
                    .padding(.horizontal, 9)
                    .frame(height: 28)
                    .frame(maxWidth: .infinity)
                    .background(
                        archiveListActive ? SoraTheme.accentSoft : SoraTheme.subtleSurface.opacity(0.72),
                        in: RoundedRectangle(cornerRadius: 7, style: .continuous)
                    )
                }
                .buttonStyle(.plain)
                .help("날짜별 전체 회의 기록 모아보기 (⇧⌘A)")

                Button {
                    viewModel.toggleArchive(mode: .calendar)
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "calendar")
                            .font(.system(size: 11.5, weight: archiveCalActive ? .semibold : .medium))
                        Text("캘린더")
                            .font(.system(size: 12, weight: archiveCalActive ? .semibold : .medium))
                    }
                    .foregroundStyle(archiveCalActive ? SoraTheme.accent : SoraTheme.inkBody)
                    .padding(.horizontal, 10)
                    .frame(height: 28)
                    .background(
                        archiveCalActive ? SoraTheme.accentSoft : SoraTheme.subtleSurface.opacity(0.72),
                        in: RoundedRectangle(cornerRadius: 7, style: .continuous)
                    )
                }
                .buttonStyle(.plain)
                .help("월간 캘린더 크게 보기 (⇧⌘C)")
            }

            if viewModel.isCalendarVisible {
                SoraSidebarCalendarView(viewModel: viewModel)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }

            if let selectedDate = viewModel.selectedCalendarDate {
                HStack(spacing: 6) {
                    Image(systemName: "calendar")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(SoraTheme.accent)
                    Text(SoraViewModel.calendarChipLabel(for: selectedDate))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(SoraTheme.sidebarSelectedTitle)
                    Text("· \(viewModel.filteredMeetings.count)건")
                        .font(.system(size: 11.5))
                        .monospacedDigit()
                        .foregroundStyle(SoraTheme.sidebarSelectedMeta)
                    Spacer(minLength: 4)
                    Button {
                        viewModel.clearCalendarDate()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(SoraTheme.sidebarSelectedMeta)
                            .frame(width: 18, height: 18)
                    }
                    .buttonStyle(.plain)
                    .help("날짜 필터 해제")
                }
                .padding(.horizontal, 10)
                .frame(height: 28)
                .background(SoraTheme.sidebarSelectedCard, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            }
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 8)
    }

    // MARK: - Meeting Library List
    private var meetingList: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) {
                if viewModel.groupedMeetings.isEmpty {
                    VStack(spacing: 8) {
                        Text(emptyListLabel)
                            .font(SoraTheme.Typography.caption)
                            .foregroundStyle(SoraTheme.inkSecondary)
                            .multilineTextAlignment(.center)
                        if !viewModel.searchQuery.isEmpty || viewModel.sidebarFilter != .all || viewModel.selectedCalendarDate != nil {
                            Button(viewModel.selectedCalendarDate != nil ? "전체 날짜 보기" : "전체 보기") {
                                viewModel.searchQuery = ""
                                viewModel.sidebarFilter = .all
                                viewModel.clearCalendarDate()
                            }
                            .buttonStyle(.plain)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(SoraTheme.accent)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 48)
                } else {
                    ForEach(viewModel.groupedMeetings, id: \.title) { group in
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 5) {
                                if group.title == "고정됨" {
                                    Image(systemName: "pin")
                                        .font(.system(size: 10.5, weight: .medium))
                                        .foregroundStyle(SoraTheme.inkSecondary)
                                }
                                Text(group.title)
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .foregroundStyle(SoraTheme.inkSecondary)
                            }
                            .padding(.horizontal, 10)
                            .padding(.top, 4)
                            .padding(.bottom, 4)

                            ForEach(group.items) { meeting in
                                SidebarMeetingRow(
                                    meeting: meeting,
                                    snippet: viewModel.searchSnippet(for: meeting),
                                    isSelected: viewModel.selectedMeetingID == meeting.id,
                                    isRecording: viewModel.activeRecordingMeetingID == meeting.id
                                )
                                .onTapGesture {
                                    viewModel.openMeetingFromCalendar(meeting.id)
                                }
                                .contextMenu {
                                    Button("제목 변경...") {
                                        viewModel.isArchivePresented = false
                                        viewModel.requestTitleRename(for: meeting.id)
                                    }
                                    Button("날짜 변경...") {
                                        viewModel.requestDateEdit(for: meeting.id)
                                    }
                                    Button(meeting.isPinned ? "상단 고정 해제" : "상단에 고정") {
                                        viewModel.togglePinMeeting(meeting.id)
                                    }
                                    Divider()
                                    Button("Markdown으로 내보내기") {
                                        viewModel.exportMeeting(meeting, format: .markdown)
                                    }
                                    Button("SRT 자막으로 내보내기") {
                                        viewModel.exportMeeting(meeting, format: .srt)
                                    }
                                    Button("다시 전사") {
                                        viewModel.runTranscription(for: meeting.id)
                                    }
                                    Divider()
                                    Button("삭제", role: .destructive) {
                                        viewModel.deleteMeeting(meeting.id)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .padding(.leading, 10)
            .padding(.trailing, 14)
            .padding(.top, 4)
            .padding(.bottom, 16)
        }
        .scrollIndicators(.automatic)
    }

    private var emptyListLabel: String {
        if !viewModel.searchQuery.isEmpty { return "일치하는 녹음이 없습니다" }
        if let selectedDate = viewModel.selectedCalendarDate {
            return "\(SoraViewModel.calendarChipLabel(for: selectedDate))에 기록된 회의가 없습니다"
        }
        switch viewModel.sidebarFilter {
        case .all: return "아직 기록된 회의가 없습니다"
        case .pinned: return "고정된 회의가 없습니다"
        case .bookmarked: return "표시된 회의가 없습니다"
        }
    }

    // MARK: - Local-Processing Footer
    private var localPrivacyFooter: some View {
        HStack(spacing: 6) {
            Button {
                recorder.refreshInputDevices()
                showEngineSettings.toggle()
            } label: {
                HStack(spacing: 7) {
                    if viewModel.processingStage.isBusy {
                        Image(systemName: "waveform")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(SoraTheme.accent)
                    } else {
                        Image(systemName: "lock")
                            .font(.system(size: 12.5, weight: .regular))
                            .foregroundStyle(SoraTheme.inkSecondary)
                    }

                    Text(localizedFooterStatus)
                        .font(.system(size: 13, weight: viewModel.processingStage.isBusy ? .medium : .regular))
                        .monospacedDigit()
                        .foregroundStyle(viewModel.processingStage.isBusy ? SoraTheme.accent : SoraTheme.inkSecondary)
                        .lineLimit(1)
                }
                .padding(.horizontal, 6)
                .frame(height: 30)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .soraHoverBackground(cornerRadius: 7)
            .help("온디바이스 AI 엔진 및 마이크 설정")
            .popover(isPresented: $showEngineSettings, arrowEdge: .top) {
                EngineSettingsPopover(viewModel: viewModel, recorder: recorder)
            }

            Spacer(minLength: 4)

            Button {
                viewModel.showShortcutsHelp = true
            } label: {
                Image(systemName: "keyboard")
                    .font(.system(size: 13.5, weight: .regular))
                    .foregroundStyle(SoraTheme.inkSecondary)
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(.plain)
            .soraHoverBackground(cornerRadius: 7)
            .help("키보드 단축키 (⌘/)")

            Button {
                viewModel.showSettings = true
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 13.5, weight: .regular))
                    .foregroundStyle(SoraTheme.inkSecondary)
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(.plain)
            .soraHoverBackground(cornerRadius: 7)
            .help("설정 (⌘,)")
        }
        .padding(.horizontal, 12)
        .frame(height: 50)
    }

    private var localizedFooterStatus: String {
        switch viewModel.processingStage {
        case .loadingModels:
            return "모델 준비 중"
        case .transcribing(let progress):
            return "음성 전사 중 · \(Int((progress * 100).rounded()))%"
        case .diarizing:
            return "화자 분리 중"
        case .aligning:
            return "대화 정렬 중"
        default:
            return "이 Mac에서 처리"
        }
    }
}

private struct SidebarMeetingRow: View {
    let meeting: Meeting
    let snippet: String?
    let isSelected: Bool
    let isRecording: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHovered = false

    private var hasBookmarks: Bool {
        meeting.bookmarkedCount > 0 || !meeting.recordingMarkers.isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                if isRecording {
                    Circle()
                        .fill(SoraTheme.recordCrimson)
                        .frame(width: 7, height: 7)
                } else if meeting.status == .processing {
                    Image(systemName: "arrow.trianglehead.2.clockwise")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(isSelected ? SoraTheme.sidebarSelectedMeta : SoraTheme.accent)
                } else if meeting.status == .failed {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 10.5))
                        .foregroundStyle(SoraTheme.warningAmber)
                }

                Text(meeting.title)
                    .font(.system(size: 13.5, weight: isSelected ? .semibold : .medium))
                    .foregroundStyle(isSelected ? SoraTheme.sidebarSelectedTitle : SoraTheme.inkBody)
                    .lineLimit(1)

                Spacer(minLength: 6)

                if hasBookmarks && meeting.status == .completed {
                    Image(systemName: "bookmark.fill")
                        .font(.system(size: 10))
                        .foregroundStyle(isSelected ? SoraTheme.sidebarSelectedMeta : SoraTheme.inkSecondary)
                }
            }

            if let snippet, !snippet.isEmpty {
                Text(snippet)
                    .font(.system(size: 12.5))
                    .foregroundStyle(isSelected ? SoraTheme.sidebarSelectedMeta : SoraTheme.inkSecondary)
                    .lineLimit(1)
            }

            HStack(spacing: 6) {
                Text(shortTime(meeting.createdAt))
                    .font(.system(size: 12))
                    .foregroundStyle(isSelected ? SoraTheme.sidebarSelectedMeta : SoraTheme.inkSecondary)

                Spacer()

                if isRecording {
                    Text("녹음 중")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(SoraTheme.recordCrimson)
                } else if meeting.status == .processing {
                    Text("전사 중")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(isSelected ? SoraTheme.sidebarSelectedMeta : SoraTheme.accent)
                } else if meeting.status == .failed {
                    Text("전사 실패")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(SoraTheme.warningAmber)
                } else if meeting.duration > 0 {
                    HStack(spacing: 4) {
                        if isSelected {
                            Image(systemName: "waveform")
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(SoraTheme.sidebarSelectedMeta)
                        }
                        Text(TimeFormatter.mmss(meeting.duration))
                            .font(.system(size: 12))
                            .monospacedDigit()
                            .foregroundStyle(isSelected ? SoraTheme.sidebarSelectedMeta : SoraTheme.inkSecondary)
                    }
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            if isSelected {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(SoraTheme.sidebarSelectedCard)
            } else if isHovered {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(SoraTheme.sidebarSelection)
            }
        }
        .contentShape(Rectangle())
        .onHover { hovering in
            withAnimation(SoraTheme.animation(reduceMotion: reduceMotion)) {
                isHovered = hovering
            }
        }
    }

    private func shortTime(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ko_KR")
        f.dateFormat = Calendar.current.isDateInToday(date) ? "a h:mm" : "M월 d일"
        return f.string(from: date)
    }
}

private struct EngineSettingsPopover: View {
    @ObservedObject var viewModel: SoraViewModel
    @ObservedObject var recorder: AudioRecorder

    var body: some View {
        VStack(alignment: .leading, spacing: SoraTheme.Spacing.md) {
            HStack {
                Text("온디바이스 AI 엔진")
                    .font(SoraTheme.Typography.sectionTitle)
                    .foregroundStyle(SoraTheme.inkPrimary)
                Spacer()
                Text("Apple Silicon")
                    .font(SoraTheme.Typography.micro)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(SoraTheme.accentSoft, in: Capsule())
                    .foregroundStyle(SoraTheme.accentStrong)
            }

            Divider().overlay(SoraTheme.hairline)

            VStack(alignment: .leading, spacing: 6) {
                Text("음성 인식 모델")
                    .font(SoraTheme.Typography.micro)
                    .foregroundStyle(SoraTheme.inkSecondary)
                Picker("음성 인식 모델", selection: $viewModel.selectedModel) {
                    ForEach(SoraModelVariant.allCases) { variant in
                        Text(variant.shortLabel).tag(variant)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("회의 언어")
                    .font(SoraTheme.Typography.micro)
                    .foregroundStyle(SoraTheme.inkSecondary)
                Picker("회의 언어", selection: $viewModel.selectedLanguage) {
                    ForEach(SoraLanguage.allCases) { lang in
                        Text(lang.displayName).tag(lang)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            if !recorder.availableInputDevices.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("마이크 입력")
                        .font(SoraTheme.Typography.micro)
                        .foregroundStyle(SoraTheme.inkSecondary)
                    Picker("마이크 입력", selection: Binding(
                        get: { recorder.selectedInputDeviceUID ?? "" },
                        set: { recorder.selectedInputDeviceUID = $0.isEmpty ? nil : $0 }
                    )) {
                        Text("시스템 기본 마이크").tag("")
                        ForEach(recorder.availableInputDevices) { device in
                            Text(device.name).tag(device.uid)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }

            Toggle("화자 자동 분리 (FluidAudio)", isOn: $viewModel.enableDiarization)
                .font(SoraTheme.Typography.caption)
                .toggleStyle(.switch)
                .controlSize(.small)

            Toggle("녹음 중 미니 플로팅 바 표시", isOn: $viewModel.showFloatingHUD)
                .font(SoraTheme.Typography.caption)
                .toggleStyle(.switch)
                .controlSize(.small)

            Divider().overlay(SoraTheme.hairline)

            HStack {
                Button {
                    viewModel.showModelManager = true
                } label: {
                    Label("모델 관리 및 다운로드...", systemImage: "square.stack.3d.down.right")
                        .font(.system(size: 12.5, weight: .medium))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Spacer()

                if !viewModel.modelsReady && !viewModel.processingStage.isBusy {
                    Button("지금 준비") {
                        viewModel.preloadSelectedModels()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(SoraTheme.accent)
                    .controlSize(.small)
                }
            }
        }
        .padding(16)
        .frame(width: 286)
        .background(SoraTheme.canvas)
    }
}
