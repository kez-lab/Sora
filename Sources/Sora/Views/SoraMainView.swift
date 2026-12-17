import SwiftUI

struct SoraMainView: View {
    @ObservedObject var viewModel: SoraViewModel

    var body: some View {
        NavigationSplitView {
            SidebarView(viewModel: viewModel, recorder: viewModel.recorder)
                .navigationSplitViewColumnWidth(min: 232, ideal: 260, max: 310)
        } detail: {
            VStack(spacing: 0) {
                if let error = viewModel.bannerError {
                    errorBanner(message: error)
                }

                MeetingDetailView(
                    viewModel: viewModel,
                    recorder: viewModel.recorder,
                    player: viewModel.player
                )
            }
        }
        .navigationSplitViewStyle(.balanced)
        .toolbarBackground(.hidden, for: .windowToolbar)
        .frame(minWidth: 900, minHeight: 600)
        .sheet(isPresented: $viewModel.showModelManager) {
            ModelManagerSheet(viewModel: viewModel)
        }
        .sheet(isPresented: $viewModel.showShortcutsHelp) {
            KeyboardShortcutsSheet()
        }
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
