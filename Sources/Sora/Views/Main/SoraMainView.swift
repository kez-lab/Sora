import SwiftUI
import UniformTypeIdentifiers
import SoraCore

struct SoraMainView: View {
    @ObservedObject var viewModel: SoraViewModel
    @State private var columnVisibility: NavigationSplitViewVisibility = .all
    @State private var isDropTargeted = false

    private var isLiveRecordingActive: Bool {
        guard let activeID = viewModel.activeRecordingMeetingID,
              let selected = viewModel.selectedMeeting else { return false }
        return selected.id == activeID && selected.status == .recording
    }

    var body: some View {
        ZStack {
            NavigationSplitView(columnVisibility: $columnVisibility) {
                SidebarView(viewModel: viewModel, recorder: viewModel.recorder)
                    .navigationSplitViewColumnWidth(min: 224, ideal: 252, max: 300)
            } detail: {
                VStack(spacing: 0) {
                    if let error = viewModel.bannerError {
                        errorBanner(message: error)
                    }

                    if viewModel.isArchivePresented && !isLiveRecordingActive {
                        SoraMeetingsArchiveView(viewModel: viewModel, recorder: viewModel.recorder)
                    } else {
                        MeetingDetailView(
                            viewModel: viewModel,
                            recorder: viewModel.recorder,
                            player: viewModel.player
                        )
                    }
                }
            }
            .navigationSplitViewStyle(.balanced)
            .toolbarBackground(.hidden, for: .windowToolbar)

            if isDropTargeted && !isLiveRecordingActive {
                audioDropOverlay
                    .transition(.opacity)
            }
        }
        .frame(minWidth: 780, minHeight: 560)
        .animation(.easeOut(duration: 0.14), value: isDropTargeted)
        .onDrop(
            of: [.fileURL],
            delegate: AudioFileDropDelegate(
                isLiveRecordingActive: isLiveRecordingActive,
                isTargeted: $isDropTargeted,
                onDropURLs: { urls in
                    viewModel.importAudioFiles(from: urls)
                }
            )
        )
        .onOpenURL { url in
            viewModel.importAudioFiles(from: [url])
        }
        .onAppear {
            if isLiveRecordingActive {
                columnVisibility = .detailOnly
            }
        }
        .onChange(of: isLiveRecordingActive) { _, isLive in
            columnVisibility = isLive ? .detailOnly : .all
            if isLive {
                isDropTargeted = false
            }
        }
        .sheet(isPresented: $viewModel.showSettings) {
            SoraSettingsSheet(viewModel: viewModel, recorder: viewModel.recorder)
        }
        .sheet(isPresented: $viewModel.showModelManager) {
            ModelManagerSheet(viewModel: viewModel)
        }
        .sheet(isPresented: $viewModel.showShortcutsHelp) {
            KeyboardShortcutsSheet()
        }
        .sheet(item: editingDateMeetingBinding) { meeting in
            MeetingDateEditorSheet(meeting: meeting) { newDate in
                viewModel.updateMeetingDate(meeting.id, to: newDate)
            }
        }
    }

    private var editingDateMeetingBinding: Binding<Meeting?> {
        Binding(
            get: {
                guard let id = viewModel.editingDateMeetingID else { return nil }
                return viewModel.meetings.first(where: { $0.id == id })
            },
            set: { newValue in
                if newValue == nil {
                    viewModel.editingDateMeetingID = nil
                }
            }
        )
    }

    private var audioDropOverlay: some View {
        ZStack {
            Rectangle()
                .fill(.ultraThinMaterial)
                .overlay(SoraTheme.canvas.opacity(0.68))

            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(
                    SoraTheme.accent,
                    style: StrokeStyle(lineWidth: 2, dash: [8, 6])
                )
                .padding(16)

            VStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(SoraTheme.accentSoft)
                        .frame(width: 56, height: 56)
                    Image(systemName: "waveform.badge.plus")
                        .font(.system(size: 24, weight: .medium))
                        .foregroundStyle(SoraTheme.accent)
                }

                Text("여기에 오디오 파일을 놓으세요")
                    .font(.system(size: 18, weight: .bold))
                    .tracking(-0.3)
                    .foregroundStyle(SoraTheme.inkPrimary)

                Text("WAV · M4A · MP3 · AIFF · FLAC · 여러 파일도 순서대로 전사합니다")
                    .font(.system(size: 13))
                    .foregroundStyle(SoraTheme.inkSecondary)
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 24)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(SoraTheme.overSurface)
                    .shadow(color: Color.black.opacity(0.08), radius: 20, y: 8)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(SoraTheme.hairline, lineWidth: 1)
            )
        }
        .allowsHitTesting(false)
    }

    private func errorBanner(message: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.circle.fill")
                .foregroundStyle(SoraTheme.warningAmber)
            Text(message)
                .font(SoraTheme.Typography.caption)
                .foregroundStyle(SoraTheme.inkPrimary)
                .lineLimit(2)
            Spacer()
            if viewModel.recorder.permissionDenied {
                Button("시스템 설정 열기") {
                    viewModel.recorder.openMicrophonePrivacySettings()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
            Button {
                viewModel.bannerError = nil
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(SoraTheme.inkSecondary)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(SoraTheme.warningAmber.opacity(0.12))
        .overlay(alignment: .bottom) {
            Divider().overlay(SoraTheme.warningAmber.opacity(0.3))
        }
    }
}

private struct AudioFileDropDelegate: DropDelegate {
    let isLiveRecordingActive: Bool
    @Binding var isTargeted: Bool
    let onDropURLs: @MainActor ([URL]) -> Void

    func validateDrop(info: DropInfo) -> Bool {
        !isLiveRecordingActive && info.hasItemsConforming(to: [.fileURL])
    }

    func dropEntered(info: DropInfo) {
        if validateDrop(info: info) {
            isTargeted = true
        }
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        if isLiveRecordingActive {
            return DropProposal(operation: .forbidden)
        }
        return DropProposal(operation: info.hasItemsConforming(to: [.fileURL]) ? .copy : .cancel)
    }

    func dropExited(info: DropInfo) {
        isTargeted = false
    }

    func performDrop(info: DropInfo) -> Bool {
        isTargeted = false
        guard !isLiveRecordingActive else { return false }

        let providers = info.itemProviders(for: [.fileURL])
        guard !providers.isEmpty else { return false }

        let collector = DroppedURLCollector(expectedCount: providers.count, onComplete: onDropURLs)
        for (index, provider) in providers.enumerated() {
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                let resolvedURL = Self.extractFileURL(from: item)
                Task { @MainActor in
                    collector.receive(url: resolvedURL, at: index)
                }
            }
        }
        return true
    }

    private nonisolated static func extractFileURL(from item: (any NSSecureCoding)?) -> URL? {
        if let data = item as? Data {
            return URL(dataRepresentation: data, relativeTo: nil)
        }
        if let url = item as? URL {
            return url
        }
        if let nsURL = item as? NSURL {
            return nsURL as URL
        }
        if let string = item as? String {
            return URL(string: string)
        }
        return nil
    }
}

@MainActor
private final class DroppedURLCollector {
    private let expectedCount: Int
    private let onComplete: @MainActor ([URL]) -> Void
    private var slots: [URL?]
    private var receivedCount = 0

    init(expectedCount: Int, onComplete: @escaping @MainActor ([URL]) -> Void) {
        self.expectedCount = expectedCount
        self.onComplete = onComplete
        self.slots = Array(repeating: nil, count: expectedCount)
    }

    func receive(url: URL?, at index: Int) {
        if index < slots.count {
            slots[index] = url
        }
        receivedCount += 1
        if receivedCount == expectedCount {
            let urls = slots.compactMap { $0 }
            onComplete(urls)
        }
    }
}
