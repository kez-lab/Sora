import SwiftUI
import SoraCore

struct SidebarView: View {
    @ObservedObject var viewModel: SoraViewModel
    @ObservedObject var recorder: AudioRecorder
    @State private var showEngineSettings = false

    var body: some View {
        VStack(spacing: 0) {
            headerSection
            searchAndFilterSection
            meetingList
            Divider().overlay(SoraTheme.hairline)
            engineStatusFooter
        }
        .background(SoraTheme.sidebarSurface.ignoresSafeArea())
    }

    // MARK: - Type A Clean Brand Header (No duplicate record CTA)
    private var headerSection: some View {
        HStack(spacing: 8) {
            SoraLogoMark(size: 22)
            Text("Sora")
                .font(.system(size: 19, weight: .bold))
                .tracking(-0.7)
                .foregroundStyle(SoraTheme.inkPrimary)

            Spacer()

            Button {
                viewModel.importAudioFile()
            } label: {
                Image(systemName: "square.and.arrow.down")
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(SoraTheme.inkSecondary)
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(.plain)
            .soraHoverBackground(cornerRadius: 7)
            .help("오디오 파일 불러오기 (⌘I)")

            Button {
                viewModel.showShortcutsHelp = true
            } label: {
                Image(systemName: "keyboard")
                    .font(.system(size: 12.5, weight: .regular))
                    .foregroundStyle(SoraTheme.inkSecondary)
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(.plain)
            .soraHoverBackground(cornerRadius: 7)
            .help("키보드 단축키 (⌘/)")
        }
        .padding(.horizontal, 16)
        .padding(.top, 14)
        .padding(.bottom, 12)
    }

    // MARK: - Recessed Search & Subtle Filter Row
    private var searchAndFilterSection: some View {
        VStack(spacing: 10) {
            HStack(spacing: 7) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(SoraTheme.inkSecondary)
                TextField("녹음 검색", text: $viewModel.searchQuery)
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
                }
            }
            .padding(.horizontal, 10)
            .frame(height: 32)
            .background(SoraTheme.subtleSurface, in: RoundedRectangle(cornerRadius: 8, style: .continuous))

            if !viewModel.meetings.isEmpty {
                HStack(spacing: 4) {
                    ForEach(SidebarMeetingFilter.allCases) { filter in
                        let isSelected = viewModel.sidebarFilter == filter
                        Button {
                            viewModel.sidebarFilter = filter
                        } label: {
                            Text(filter == .bookmarked ? "표시됨" : filter.label)
                                .font(.system(size: 11.5, weight: isSelected ? .semibold : .regular))
                                .foregroundStyle(isSelected ? SoraTheme.inkPrimary : SoraTheme.inkSecondary)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3.5)
                                .background(
                                    isSelected ? SoraTheme.sidebarSelection : Color.clear,
                                    in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                    Spacer()
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 10)
    }

    // MARK: - Type A Library List (Elevated Selected Card + Clean Unselected Rows)
    private var meetingList: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 18) {
                if viewModel.groupedMeetings.isEmpty {
                    VStack(spacing: 6) {
                        Text(emptyListLabel)
                            .font(SoraTheme.Typography.caption)
                            .foregroundStyle(SoraTheme.inkSecondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 48)
                } else {
                    ForEach(viewModel.groupedMeetings, id: \.title) { group in
                        VStack(alignment: .leading, spacing: 3) {
                            Text(group.title)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(SoraTheme.inkSecondary)
                                .padding(.horizontal, 10)
                                .padding(.bottom, 4)

                            ForEach(group.items) { meeting in
                                SidebarMeetingRow(
                                    meeting: meeting,
                                    isSelected: viewModel.selectedMeetingID == meeting.id,
                                    isRecording: viewModel.activeRecordingMeetingID == meeting.id,
                                    isPlaying: viewModel.selectedMeetingID == meeting.id && viewModel.player.isPlaying
                                )
                                .onTapGesture {
                                    viewModel.selectMeeting(meeting.id)
                                }
                                .contextMenu {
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
            .padding(.horizontal, 10)
            .padding(.top, 8)
            .padding(.bottom, 16)
        }
    }

    private var emptyListLabel: String {
        if !viewModel.searchQuery.isEmpty { return "검색 결과가 없습니다" }
        switch viewModel.sidebarFilter {
        case .all: return "아직 기록된 회의가 없습니다"
        case .pinned: return "고정된 회의가 없습니다"
        case .bookmarked: return "표시된 회의가 없습니다"
        }
    }

    // MARK: - Quiet Single-Line On-Device Engine Footer
    private var engineStatusFooter: some View {
        Button {
            recorder.refreshInputDevices()
            showEngineSettings.toggle()
        } label: {
            HStack(spacing: 8) {
                Circle()
                    .fill(statusDotColor)
                    .frame(width: 6.5, height: 6.5)

                VStack(alignment: .leading, spacing: 1) {
                    Text(viewModel.selectedModel.shortLabel)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(SoraTheme.inkPrimary)
                    Text(footerSubtitle)
                        .font(.system(size: 10.5))
                        .foregroundStyle(SoraTheme.inkSecondary)
                        .lineLimit(1)
                }

                Spacer()

                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 11.5))
                    .foregroundStyle(SoraTheme.inkSecondary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .popover(isPresented: $showEngineSettings, arrowEdge: .top) {
            EngineSettingsPopover(viewModel: viewModel, recorder: recorder)
        }
    }

    private var statusDotColor: Color {
        if viewModel.processingStage.isBusy { return SoraTheme.accent }
        if viewModel.modelsReady { return SoraTheme.successEmerald }
        return SoraTheme.warningAmber
    }

    private var footerSubtitle: String {
        if viewModel.processingStage.isBusy {
            return viewModel.processingStage.label
        }
        let diar = viewModel.enableDiarization ? "화자 분리" : "단일 전사"
        return "\(viewModel.selectedLanguage.displayName) · \(diar)"
    }
}

private struct SidebarMeetingRow: View {
    let meeting: Meeting
    let isSelected: Bool
    let isRecording: Bool
    let isPlaying: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @State private var isHovered = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                if isRecording {
                    Circle()
                        .fill(SoraTheme.recordCrimson)
                        .frame(width: 6.5, height: 6.5)
                } else if meeting.status == .processing {
                    ProgressView()
                        .controlSize(.mini)
                        .scaleEffect(0.65)
                } else if meeting.isPinned {
                    Image(systemName: "pin.fill")
                        .font(.system(size: 9))
                        .foregroundStyle(SoraTheme.accent)
                }

                Text(meeting.title)
                    .font(.system(size: 13.5, weight: isSelected ? .semibold : .medium))
                    .foregroundStyle(isSelected ? SoraTheme.inkPrimary : SoraTheme.inkBody)
                    .lineLimit(1)

                Spacer(minLength: 4)

                if meeting.bookmarkedCount > 0 {
                    Image(systemName: "bookmark.fill")
                        .font(.system(size: 9))
                        .foregroundStyle(SoraTheme.accentStrong)
                }
            }

            HStack(spacing: 6) {
                Text(shortTime(meeting.createdAt))
                    .font(.system(size: 12))
                    .foregroundStyle(SoraTheme.inkSecondary)

                Spacer()

                if isRecording {
                    Text("녹음 중")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(SoraTheme.accentStrong)
                } else if meeting.duration > 0 {
                    HStack(spacing: 5) {
                        if isSelected {
                            Circle()
                                .fill(isPlaying ? SoraTheme.accent : SoraTheme.accent.opacity(0.75))
                                .frame(width: 5.5, height: 5.5)
                        }
                        Text(TimeFormatter.mmss(meeting.duration))
                            .font(.system(size: 12))
                            .monospacedDigit()
                            .foregroundStyle(isSelected ? SoraTheme.inkBody : SoraTheme.inkSecondary)
                    }
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            if isSelected {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(SoraTheme.sidebarSelectedCard)
                    .overlay(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .strokeBorder(
                                colorScheme == .dark ? SoraTheme.hairline.opacity(0.65) : SoraTheme.sidebarSelection,
                                lineWidth: 1
                            )
                    )
                    .shadow(
                        color: colorScheme == .dark ? .clear : Color(red: 0.125, green: 0.161, blue: 0.212).opacity(0.065),
                        radius: 3,
                        y: 1
                    )
            } else if isHovered {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(SoraTheme.sidebarSelection.opacity(0.7))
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

            VStack(alignment: .leading, spacing: 6) {
                Text("STT 모델 (Cohere Transcribe 2 · MLX)")
                    .font(SoraTheme.Typography.micro)
                    .foregroundStyle(SoraTheme.inkSecondary)
                ForEach(SoraModelVariant.allCases) { variant in
                    Button {
                        viewModel.selectedModel = variant
                        viewModel.refreshModelCacheStatus()
                    } label: {
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: viewModel.selectedModel == variant ? "largecircle.fill.circle" : "circle")
                                .foregroundStyle(viewModel.selectedModel == variant ? SoraTheme.accent : SoraTheme.inkTertiary)
                                .padding(.top, 2)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(variant.displayName)
                                    .font(SoraTheme.Typography.bodyMedium)
                                    .foregroundStyle(SoraTheme.inkPrimary)
                                Text(variant.description)
                                    .font(SoraTheme.Typography.micro)
                                    .foregroundStyle(SoraTheme.inkSecondary)
                            }
                            Spacer()
                        }
                        .padding(8)
                        .background(
                            RoundedRectangle(cornerRadius: SoraTheme.Radius.sm)
                                .fill(viewModel.selectedModel == variant ? SoraTheme.accentSoft : SoraTheme.subtleSurface)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text("마이크 입력 장치")
                        .font(SoraTheme.Typography.caption)
                        .foregroundStyle(SoraTheme.inkSecondary)
                    Spacer()
                    Button {
                        recorder.refreshInputDevices()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 10))
                            .foregroundStyle(SoraTheme.inkTertiary)
                    }
                    .buttonStyle(.plain)
                    .help("장치 목록 새로고침")
                }

                Picker("", selection: Binding(
                    get: { recorder.selectedInputDeviceUID ?? "__default__" },
                    set: { recorder.selectedInputDeviceUID = ($0 == "__default__") ? nil : $0 }
                )) {
                    Text("시스템 기본 마이크").tag("__default__")
                    ForEach(recorder.availableInputDevices) { device in
                        Text(device.name).tag(device.uid)
                    }
                }
                .labelsHidden()
                .frame(maxWidth: .infinity)
            }

            HStack {
                Text("기본 언어")
                    .font(SoraTheme.Typography.caption)
                    .foregroundStyle(SoraTheme.inkSecondary)
                Spacer()
                Picker("", selection: $viewModel.selectedLanguage) {
                    ForEach(SoraLanguage.allCases) { lang in
                        Text(lang.displayName).tag(lang)
                    }
                }
                .labelsHidden()
                .frame(width: 120)
            }

            Toggle(isOn: $viewModel.enableDiarization) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("화자 분리 (FluidAudio · Neural Engine)")
                        .font(SoraTheme.Typography.caption)
                    Text("회의실 다중 화자를 자동으로 구분합니다")
                        .font(.system(size: 10.5))
                        .foregroundStyle(SoraTheme.inkTertiary)
                }
            }
            .toggleStyle(.switch)

            Toggle(isOn: $viewModel.showFloatingHUD) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("녹음 중 미니 플로팅 바 표시")
                        .font(SoraTheme.Typography.caption)
                    Text("다른 앱 위에서도 일시정지·표시·종료를 제어합니다")
                        .font(.system(size: 10.5))
                        .foregroundStyle(SoraTheme.inkTertiary)
                }
            }
            .toggleStyle(.switch)

            Divider()

            HStack(spacing: 8) {
                Button {
                    viewModel.showModelManager = true
                } label: {
                    Label("모델 관리", systemImage: "internaldrive")
                        .font(SoraTheme.Typography.caption)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.bordered)

                Button {
                    viewModel.preloadSelectedModels()
                } label: {
                    HStack(spacing: 5) {
                        if viewModel.processingStage.isBusy {
                            ProgressView().controlSize(.mini)
                        } else {
                            Image(systemName: viewModel.modelsReady ? "checkmark.circle.fill" : "arrow.down.circle")
                        }
                        Text(viewModel.modelsReady ? "준비 완료" : "미리 받기")
                            .font(SoraTheme.Typography.caption)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .tint(SoraTheme.accent)
                .disabled(viewModel.processingStage.isBusy)
            }
        }
        .padding(SoraTheme.Spacing.lg)
        .frame(width: 340)
    }
}
