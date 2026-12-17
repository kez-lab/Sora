import SwiftUI
import AppKit
import SoraCore

/// Non-activating compact graphite floating recording bar (`342×50`, `NSPanel`).
/// Stays visible over Zoom, Keynote, or docs while recording without stealing keyboard focus.
@MainActor
final class FloatingRecorderPanelController {
    private var panel: NSPanel?
    private let originXKey = "sora.hud.originX"
    private let originYKey = "sora.hud.originY"

    func show(viewModel: SoraViewModel) {
        if let existing = panel {
            existing.orderFrontRegardless()
            return
        }

        let contentView = FloatingRecorderHUDView(
            viewModel: viewModel,
            recorder: viewModel.recorder,
            onDismiss: { [weak self] in
                self?.close()
            }
        )

        let hosting = NSHostingController(rootView: contentView)
        let panelWidth: CGFloat = 342
        let panelHeight: CGFloat = 50

        let frame = initialFrame(width: panelWidth, height: panelHeight)
        let newPanel = NSPanel(
            contentRect: frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        newPanel.isFloatingPanel = true
        newPanel.level = .floating
        newPanel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        newPanel.isOpaque = false
        newPanel.backgroundColor = .clear
        newPanel.hasShadow = true
        newPanel.isMovableByWindowBackground = true
        newPanel.hidesOnDeactivate = false
        newPanel.contentViewController = hosting

        NotificationCenter.default.addObserver(
            forName: NSWindow.didMoveNotification,
            object: newPanel,
            queue: .main
        ) { [weak self, weak newPanel] _ in
            Task { @MainActor in
                guard let self, let origin = newPanel?.frame.origin else { return }
                UserDefaults.standard.set(Double(origin.x), forKey: self.originXKey)
                UserDefaults.standard.set(Double(origin.y), forKey: self.originYKey)
            }
        }

        newPanel.orderFrontRegardless()
        self.panel = newPanel
    }

    func close() {
        panel?.orderOut(nil)
        panel = nil
    }

    private func initialFrame(width: CGFloat, height: CGFloat) -> NSRect {
        let screen = NSScreen.main ?? NSScreen.screens.first
        let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)

        if UserDefaults.standard.object(forKey: originXKey) != nil,
           UserDefaults.standard.object(forKey: originYKey) != nil {
            let savedX = CGFloat(UserDefaults.standard.double(forKey: originXKey))
            let savedY = CGFloat(UserDefaults.standard.double(forKey: originYKey))
            let candidate = NSRect(x: savedX, y: savedY, width: width, height: height)
            if visible.intersects(candidate) {
                return candidate
            }
        }

        let x = visible.midX - width / 2
        let y = visible.minY + 42
        return NSRect(x: x, y: y, width: width, height: height)
    }
}

private struct FloatingRecorderHUDView: View {
    @ObservedObject var viewModel: SoraViewModel
    @ObservedObject var recorder: AudioRecorder
    let onDismiss: () -> Void

    @State private var markerFlash = false

    var body: some View {
        HStack(spacing: 10) {
            // Status + modern slim level indicator (no tall waveform)
            HStack(spacing: 7) {
                Circle()
                    .fill(recorder.isPaused ? SoraTheme.warningAmber : SoraTheme.recordCrimson)
                    .frame(width: 8, height: 8)

                Text(recorder.isPaused ? "일시정지" : "녹음 중")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.white.opacity(0.75))

                Text(TimeFormatter.mmss(recorder.elapsedTime))
                    .font(.system(size: 13.5, weight: .semibold, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                    .frame(minWidth: 44, alignment: .leading)
            }

            // Minimal horizontal live level capsule
            GeometryReader { geo in
                let level = recorder.isPaused ? 0.06 : CGFloat(max(0.08, min(1.0, recorder.currentLevel)))
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.14))
                    Capsule()
                        .fill(SoraTheme.recordCrimson)
                        .frame(width: max(4, geo.size.width * level))
                }
            }
            .frame(width: 44, height: 4)

            Spacer(minLength: 0)

            Button {
                recorder.togglePause()
            } label: {
                Image(systemName: recorder.isPaused ? "play.fill" : "pause.fill")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 28, height: 28)
                    .background(.white.opacity(0.11), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            }
            .buttonStyle(.plain)
            .help(recorder.isPaused ? "녹음 재개" : "일시정지")

            Button {
                viewModel.addRecordingBookmark()
                markerFlash = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
                    markerFlash = false
                }
            } label: {
                Image(systemName: markerFlash ? "bookmark.fill" : "bookmark")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(markerFlash ? SoraTheme.recordCrimson : .white.opacity(0.88))
                    .frame(width: 28, height: 28)
                    .background(.white.opacity(0.11), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            }
            .buttonStyle(.plain)
            .help("중요 시점 표시 (⌘M)")

            Button {
                viewModel.stopRecordingAndTranscribe()
            } label: {
                Image(systemName: "stop.fill")
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 28, height: 28)
                    .background(SoraTheme.finishRed, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            }
            .buttonStyle(.plain)
            .help("녹음 종료 및 전사 시작 (⌘R)")

            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.5))
                    .frame(width: 18, height: 18)
            }
            .buttonStyle(.plain)
            .help("플로팅 바 숨기기")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(SoraTheme.darkPillSurface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(SoraTheme.darkPillBorder, lineWidth: 0.75)
        )
        .shadow(color: .black.opacity(0.28), radius: 16, y: 6)
        .frame(width: 342, height: 50)
    }
}
