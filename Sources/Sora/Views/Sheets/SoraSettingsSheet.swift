import SwiftUI
import SoraCore

enum SoraSettingsTab: String, CaseIterable, Identifiable {
    case general
    case audioAI
    case shortcuts

    var id: String { rawValue }

    var label: String {
        switch self {
        case .general: return "일반 · 보기"
        case .audioAI: return "음성 · AI"
        case .shortcuts: return "단축키 · 정보"
        }
    }

    var systemImage: String {
        switch self {
        case .general: return "slider.horizontal.3"
        case .audioAI: return "waveform.badge.mic"
        case .shortcuts: return "keyboard"
        }
    }
}

/// First-class macOS settings sheet for Sora (opened via `⌘,` or sidebar gear button).
struct SoraSettingsSheet: View {
    @ObservedObject var viewModel: SoraViewModel
    @ObservedObject var recorder: AudioRecorder
    @Environment(\.dismiss) private var dismiss

    @State private var activeTab: SoraSettingsTab = .general

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header
            HStack(spacing: 10) {
                SoraLogoMark(size: 24)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Sora 설정")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(SoraTheme.inkPrimary)
                    Text("보기 방식, 온디바이스 음성 인식, 마이크 및 저장 경로")
                        .font(.system(size: 12))
                        .foregroundStyle(SoraTheme.inkSecondary)
                }
                Spacer()
                Button("닫기") { dismiss() }
                    .keyboardShortcut(.cancelAction)
            }
            .padding(.horizontal, 20)
            .padding(.top, 18)
            .padding(.bottom, 14)

            // Segmented Tab Strip
            HStack(spacing: 4) {
                ForEach(SoraSettingsTab.allCases) { tab in
                    let isSelected = activeTab == tab
                    Button {
                        activeTab = tab
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: tab.systemImage)
                                .font(.system(size: 12, weight: .medium))
                            Text(tab.label)
                                .font(.system(size: 12.5, weight: isSelected ? .semibold : .medium))
                        }
                        .foregroundStyle(isSelected ? SoraTheme.inkPrimary : SoraTheme.inkSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 30)
                        .background(
                            isSelected ? SoraTheme.overSurface : Color.clear,
                            in: RoundedRectangle(cornerRadius: 7, style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .strokeBorder(isSelected ? SoraTheme.hairline : Color.clear, lineWidth: 1)
                        )
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(3)
            .background(SoraTheme.subtleSurface, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            .padding(.horizontal, 20)
            .padding(.bottom, 14)

            Divider().overlay(SoraTheme.hairline)

            // Tab Body
            ScrollView {
                Group {
                    switch activeTab {
                    case .general:
                        generalTab
                    case .audioAI:
                        audioAITab
                    case .shortcuts:
                        shortcutsTab
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(width: 540, height: 556)
        .background(SoraTheme.canvas)
        .onAppear {
            recorder.refreshInputDevices()
            viewModel.refreshModelCacheStatus()
        }
    }

    // MARK: - Tab 1: General & Transcript Display
    private var generalTab: some View {
        VStack(alignment: .leading, spacing: 14) {
            settingsSection("전사문 보기") {
                settingsToggleRow(
                    title: "화자 구분 없이 보기",
                    subtitle: "화자 이름과 색상을 숨기고 시간과 발화 내용만 깔끔하게 읽습니다.",
                    isOn: $viewModel.hideSpeakerLabels
                )

                Divider().overlay(SoraTheme.lowline)

                settingsToggleRow(
                    title: "재생 위치 따라가기",
                    subtitle: "오디오 재생 시 현재 발화 위치로 전사문을 자동 스크롤합니다.",
                    isOn: $viewModel.followPlayback
                )

                Divider().overlay(SoraTheme.lowline)

                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("전사문 글자 크기")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(SoraTheme.inkPrimary)
                        Text("현재 \(Int((viewModel.transcriptFontScale * 100).rounded()))% · 단축키 ⌘+ / ⌘- / ⌘0")
                            .font(.system(size: 11.5))
                            .monospacedDigit()
                            .foregroundStyle(SoraTheme.inkSecondary)
                    }
                    Spacer()
                    HStack(spacing: 4) {
                        Button {
                            viewModel.adjustFontScale(delta: -0.08)
                        } label: {
                            Image(systemName: "minus")
                                .font(.system(size: 11, weight: .semibold))
                                .frame(width: 26, height: 24)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)

                        Button("기본") {
                            viewModel.resetFontScale()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)

                        Button {
                            viewModel.adjustFontScale(delta: 0.08)
                        } label: {
                            Image(systemName: "plus")
                                .font(.system(size: 11, weight: .semibold))
                                .frame(width: 26, height: 24)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }
            }

            settingsSection("녹음 및 창") {
                settingsToggleRow(
                    title: "녹음 중 미니 플로팅 바 표시",
                    subtitle: "다른 앱을 볼 때도 녹음 경과와 중요 시점 표시(⌘M)를 띄웁니다.",
                    isOn: $viewModel.showFloatingHUD
                )

                Divider().overlay(SoraTheme.lowline)

                settingsToggleRow(
                    title: "사이드바 캘린더 표시",
                    subtitle: "월별 달력에서 날짜별로 회의 녹음을 모아 봅니다.",
                    isOn: $viewModel.isCalendarVisible
                )
            }

            settingsSection("로컬 저장소") {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("회의 및 오디오 저장 위치")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(SoraTheme.inkPrimary)
                        Text(viewModel.storageDirectoryURL.path)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(SoraTheme.inkSecondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    Spacer()
                    Button("Finder에서 열기") {
                        viewModel.revealStorageInFinder()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }
        }
    }

    // MARK: - Tab 2: Transcription & Audio
    private var audioAITab: some View {
        VStack(alignment: .leading, spacing: 18) {
            settingsSection("온디바이스 음성 인식") {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("음성 인식 모델")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(SoraTheme.inkPrimary)
                        Text(viewModel.selectedModel.description)
                            .font(.system(size: 11.5))
                            .foregroundStyle(SoraTheme.inkSecondary)
                    }
                    Spacer()
                    Picker("음성 인식 모델", selection: $viewModel.selectedModel) {
                        ForEach(SoraModelVariant.allCases) { variant in
                            Text(variant.shortLabel).tag(variant)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .frame(width: 175)
                }

                Divider().overlay(SoraTheme.lowline)

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("기본 회의 언어")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(SoraTheme.inkPrimary)
                        Text("새 녹음과 오디오 파일 가져오기에 적용됩니다.")
                            .font(.system(size: 11.5))
                            .foregroundStyle(SoraTheme.inkSecondary)
                    }
                    Spacer()
                    Picker("기본 회의 언어", selection: $viewModel.selectedLanguage) {
                        ForEach(SoraLanguage.allCases) { lang in
                            Text(lang.displayName).tag(lang)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .frame(width: 140)
                }

                Divider().overlay(SoraTheme.lowline)

                settingsToggleRow(
                    title: "화자 자동 분리 (FluidAudio)",
                    subtitle: "전사 시 여러 화자를 자동으로 구분합니다. 끄면 단일 화자로 빠르게 전사합니다.",
                    isOn: $viewModel.enableDiarization
                )
            }

            settingsSection("마이크 입력") {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("입력 장치")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(SoraTheme.inkPrimary)
                        Text(recorder.permissionDenied ? "마이크 접근 권한이 꺼져 있습니다." : "현재: \(recorder.activeInputDeviceName)")
                            .font(.system(size: 11.5))
                            .foregroundStyle(recorder.permissionDenied ? SoraTheme.warningAmber : SoraTheme.inkSecondary)
                    }
                    Spacer()
                    if recorder.permissionDenied {
                        Button("시스템 설정 열기") {
                            recorder.openMicrophonePrivacySettings()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    } else {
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
                        .frame(width: 175)

                        Button {
                            recorder.refreshInputDevices()
                        } label: {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 11.5, weight: .medium))
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .help("오디오 장치 목록 새로고침")
                    }
                }
            }

            settingsSection("모델 캐시") {
                let installedCount = viewModel.cachedModels.filter(\.isInstalled).count
                let totalBytes = ModelCacheService.totalInstalledBytes(viewModel.cachedModels)
                let sizeText = totalBytes > 0
                    ? ByteCountFormatter.string(fromByteCount: totalBytes, countStyle: .file)
                    : "설치된 모델 없음"

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("설치된 로컬 모델 \(installedCount)개 · \(sizeText)")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(SoraTheme.inkPrimary)
                        Text("Apple Silicon MLX 로컬 캐시 (외부 서버 전송 없음)")
                            .font(.system(size: 11.5))
                            .foregroundStyle(SoraTheme.inkSecondary)
                    }
                    Spacer()
                    if !viewModel.modelsReady && !viewModel.processingStage.isBusy {
                        Button("지금 준비") {
                            viewModel.preloadSelectedModels()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                    Button("모델 관리...") {
                        dismiss()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                            viewModel.showModelManager = true
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(SoraTheme.accent)
                    .controlSize(.small)
                }
            }
        }
    }

    // MARK: - Tab 3: Shortcuts & Info
    private var shortcutsTab: some View {
        let items: [(String, String)] = [
            ("새 회의 녹음 / 종료 및 전사", "⌘ R"),
            ("오디오 파일 불러오기 (또는 창으로 드래그)", "⌘ I"),
            ("회의 제목 변경", "⇧ ⌘ R"),
            ("화자 구분 없이 보기 전환", "⇧ ⌘ S"),
            ("녹음 중 시점 표시 / 현재 발화 표시", "⌘ M"),
            ("현재 시각에 메모 남기기", "⌘ J"),
            ("전사문 검색", "⌘ F"),
            ("재생 위치 따라가기", "⌘ L"),
            ("표시와 메모 패널 열기 / 닫기", "⌥ ⌘ I"),
            ("설정 열기", "⌘ ,"),
            ("온디바이스 모델 매니저", "⇧ ⌘ M")
        ]

        return VStack(alignment: .leading, spacing: 16) {
            settingsSection("주요 키보드 단축키") {
                VStack(spacing: 8) {
                    ForEach(items, id: \.0) { desc, keys in
                        HStack {
                            Text(desc)
                                .font(.system(size: 12.5))
                                .foregroundStyle(SoraTheme.inkPrimary)
                            Spacer()
                            Text(keys)
                                .font(.system(size: 11, weight: .medium, design: .monospaced))
                                .foregroundStyle(SoraTheme.inkSecondary)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2.5)
                                .background(SoraTheme.subtleSurface, in: RoundedRectangle(cornerRadius: 5))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 5)
                                        .strokeBorder(SoraTheme.hairline, lineWidth: 1)
                                )
                        }
                    }
                }
            }

            HStack(spacing: 8) {
                Image(systemName: "lock.shield")
                    .font(.system(size: 13))
                    .foregroundStyle(SoraTheme.accent)
                Text("Sora · 모든 음성과 회의록은 이 Mac에서만 처리되고 저장됩니다.")
                    .font(.system(size: 12))
                    .foregroundStyle(SoraTheme.inkSecondary)
            }
            .padding(.horizontal, 4)
        }
    }

    // MARK: - Section & Row Helpers
    private func settingsSection<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(SoraTheme.inkSecondary)
                .padding(.horizontal, 2)

            VStack(alignment: .leading, spacing: 10) {
                content()
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(SoraTheme.elevatedSurface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(SoraTheme.hairline, lineWidth: 1)
            )
        }
    }

    private func settingsToggleRow(title: String, subtitle: String, isOn: Binding<Bool>) -> some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(SoraTheme.inkPrimary)
                Text(subtitle)
                    .font(.system(size: 11.5))
                    .foregroundStyle(SoraTheme.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            Toggle("", isOn: isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .tint(SoraTheme.accent)
                .controlSize(.small)
        }
    }
}
