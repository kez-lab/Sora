import SwiftUI
import SoraCore

/// Local on-device model storage & download manager sheet.
struct ModelManagerSheet: View {
    @ObservedObject var viewModel: SoraViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var confirmDeleteEntry: CachedModelEntry?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header
            HStack(spacing: 10) {
                SoraLogoMark(size: 24)
                VStack(alignment: .leading, spacing: 2) {
                    Text("온디바이스 모델 매니저")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(SoraTheme.inkPrimary)
                    Text("모든 STT·화자 분리 모델은 Apple Silicon 로컬 캐시에 저장됩니다.")
                        .font(SoraTheme.Typography.caption)
                        .foregroundStyle(SoraTheme.inkSecondary)
                }
                Spacer()
                Button {
                    viewModel.refreshModelCacheStatus()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(SoraTheme.inkSecondary)
                        .frame(width: 28, height: 28)
                        .background(SoraTheme.subtleSurface, in: RoundedRectangle(cornerRadius: SoraTheme.Radius.sm))
                }
                .buttonStyle(.plain)
                .help("캐시 상태 새로고침")

                Button("닫기") { dismiss() }
                    .keyboardShortcut(.cancelAction)
            }
            .padding(20)

            Divider().overlay(SoraTheme.hairline)

            // Busy progress banner
            if viewModel.processingStage.isBusy {
                HStack(spacing: 10) {
                    ProgressView().controlSize(.small)
                    Text(viewModel.processingStage.label)
                        .font(SoraTheme.Typography.caption)
                        .foregroundStyle(SoraTheme.inkPrimary)
                    Spacer()
                    Button("취소") {
                        viewModel.cancelProcessing()
                    }
                    .buttonStyle(.plain)
                    .font(SoraTheme.Typography.micro)
                    .foregroundStyle(SoraTheme.inkSecondary)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
                .background(SoraTheme.accent.opacity(0.08))
                Divider().overlay(SoraTheme.hairline)
            }

            // Model cards
            ScrollView {
                VStack(spacing: 12) {
                    ForEach(viewModel.cachedModels) { entry in
                        modelRow(entry)
                    }
                }
                .padding(20)
            }

            Divider().overlay(SoraTheme.hairline)

            // Footer summary
            HStack {
                let totalBytes = ModelCacheService.totalInstalledBytes(viewModel.cachedModels)
                let formattedTotal = totalBytes > 0
                    ? ByteCountFormatter.string(fromByteCount: totalBytes, countStyle: .file)
                    : "0 KB"
                Label("로컬 모델 사용 공간: \(formattedTotal)", systemImage: "internaldrive")
                    .font(SoraTheme.Typography.caption)
                    .foregroundStyle(SoraTheme.inkSecondary)
                Spacer()
                Text("외부 클라우드 전송 0%")
                    .font(SoraTheme.Typography.micro)
                    .foregroundStyle(SoraTheme.successEmerald)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(SoraTheme.subtleSurface.opacity(0.5))
        }
        .frame(width: 540, height: 420)
        .background(SoraTheme.canvas)
        .onAppear {
            viewModel.refreshModelCacheStatus()
        }
        .alert("모델 캐시 삭제", isPresented: Binding(
            get: { confirmDeleteEntry != nil },
            set: { if !$0 { confirmDeleteEntry = nil } }
        )) {
            Button("취소", role: .cancel) { confirmDeleteEntry = nil }
            Button("삭제", role: .destructive) {
                if let entry = confirmDeleteEntry {
                    viewModel.deleteCachedModel(entry)
                }
                confirmDeleteEntry = nil
            }
        } message: {
            if let entry = confirmDeleteEntry {
                Text("'\(entry.title)' 로컬 캐시(\(entry.formattedSize))를 삭제하시겠습니까? 필요 시 다시 다운로드할 수 있습니다.")
            }
        }
    }

    private func modelRow(_ entry: CachedModelEntry) -> some View {
        let isActiveVariant = entry.variant != nil && entry.variant == viewModel.selectedModel

        return HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(entry.title)
                        .font(SoraTheme.Typography.bodyMedium)
                        .foregroundStyle(SoraTheme.inkPrimary)

                    Text(entry.category)
                        .font(.system(size: 10, weight: .medium))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(SoraTheme.subtleSurface, in: Capsule())
                        .foregroundStyle(SoraTheme.inkSecondary)

                    if isActiveVariant {
                        Text("선택됨")
                            .font(.system(size: 10, weight: .semibold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(SoraTheme.accent.opacity(0.14), in: Capsule())
                            .foregroundStyle(SoraTheme.accent)
                    }
                }

                Text(entry.subtitle)
                    .font(SoraTheme.Typography.caption)
                    .foregroundStyle(SoraTheme.inkSecondary)

                HStack(spacing: 8) {
                    Circle()
                        .fill(entry.isInstalled ? SoraTheme.successEmerald : SoraTheme.inkTertiary.opacity(0.5))
                        .frame(width: 6, height: 6)
                    Text(entry.isInstalled ? "설치됨 · \(entry.formattedSize)" : entry.formattedSize)
                        .font(SoraTheme.Typography.micro)
                        .foregroundStyle(entry.isInstalled ? SoraTheme.successEmerald : SoraTheme.inkTertiary)
                }
                .padding(.top, 2)
            }

            Spacer()

            HStack(spacing: 8) {
                if let variant = entry.variant, !isActiveVariant {
                    Button("사용") {
                        viewModel.selectedModel = variant
                        viewModel.refreshModelCacheStatus()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }

                if !entry.isInstalled {
                    Button("다운로드") {
                        viewModel.preloadSelectedModels(variantOverride: entry.variant)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(SoraTheme.accent)
                    .controlSize(.small)
                    .disabled(viewModel.processingStage.isBusy)
                } else {
                    Button(role: .destructive) {
                        confirmDeleteEntry = entry
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 12))
                            .foregroundStyle(SoraTheme.inkSecondary)
                            .frame(width: 28, height: 28)
                            .background(SoraTheme.subtleSurface, in: RoundedRectangle(cornerRadius: SoraTheme.Radius.sm))
                    }
                    .buttonStyle(.plain)
                    .help("로컬 캐시 삭제")
                }
            }
        }
        .padding(14)
        .background(SoraTheme.elevatedSurface, in: RoundedRectangle(cornerRadius: SoraTheme.Radius.md))
        .overlay(
            RoundedRectangle(cornerRadius: SoraTheme.Radius.md)
                .strokeBorder(isActiveVariant ? SoraTheme.accent.opacity(0.4) : SoraTheme.hairline, lineWidth: 1)
        )
    }
}
