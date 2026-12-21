import SwiftUI
import SoraCore

struct MenuBarRecorderView: View {
    @ObservedObject var viewModel: SoraViewModel
    @ObservedObject var recorder: AudioRecorder
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: SoraTheme.Spacing.md) {
            HStack(spacing: 8) {
                SoraLogoMark(size: 18)
                Text("Sora")
                    .font(.system(size: 14, weight: .semibold))
                Spacer()
                if recorder.isRecording {
                    Text(TimeFormatter.mmss(recorder.elapsedTime))
                        .font(SoraTheme.Typography.monoTimer)
                        .monospacedDigit()
                        .foregroundStyle(SoraTheme.recordCrimson)
                } else {
                    Text("온디바이스")
                        .font(SoraTheme.Typography.micro)
                        .foregroundStyle(SoraTheme.inkTertiary)
                }
            }

            if recorder.isRecording {
                GeometryReader { geo in
                    let level = recorder.isPaused ? 0.05 : CGFloat(max(0.06, min(1.0, recorder.currentLevel)))
                    ZStack(alignment: .leading) {
                        Capsule().fill(SoraTheme.lowline)
                        Capsule()
                            .fill(recorder.isPaused ? SoraTheme.inkTertiary : SoraTheme.accent)
                            .frame(width: max(6, geo.size.width * level))
                    }
                }
                .frame(height: 5)

                HStack(spacing: 6) {
                    Button {
                        viewModel.addRecordingBookmark()
                    } label: {
                        Image(systemName: "bookmark.fill")
                            .foregroundStyle(SoraTheme.accentStrong)
                    }
                    .buttonStyle(.bordered)
                    .help("중요 시점 표시 (⌘M)")

                    Button {
                        recorder.togglePause()
                    } label: {
                        Label(recorder.isPaused ? "재개" : "일시정지",
                              systemImage: recorder.isPaused ? "play.fill" : "pause.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)

                    Button {
                        viewModel.stopRecordingAndTranscribe()
                    } label: {
                        Label("종료", systemImage: "stop.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(SoraTheme.recordCrimson)
                }

                Button("플로팅 녹음 바 표시") {
                    viewModel.floatingHUD.show(viewModel: viewModel)
                }
                .buttonStyle(.plain)
                .font(SoraTheme.Typography.micro)
                .foregroundStyle(SoraTheme.accent)
            } else {
                Button {
                    viewModel.startNewRecording()
                } label: {
                    Label("새 회의 녹음 시작", systemImage: "record.circle")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(SoraTheme.accent)

                if !viewModel.meetings.isEmpty {
                    Divider()
                    VStack(alignment: .leading, spacing: 4) {
                        Text("최근 회의")
                            .font(SoraTheme.Typography.micro)
                            .foregroundStyle(SoraTheme.inkTertiary)
                        ForEach(viewModel.meetings.prefix(2)) { meeting in
                            Button {
                                viewModel.selectMeeting(meeting.id)
                                NSApp.activate(ignoringOtherApps: true)
                                openWindow(id: "main")
                            } label: {
                                HStack {
                                    Text(meeting.title)
                                        .font(SoraTheme.Typography.caption)
                                        .foregroundStyle(SoraTheme.inkPrimary)
                                        .lineLimit(1)
                                    Spacer()
                                    if meeting.duration > 0 {
                                        Text(TimeFormatter.mmss(meeting.duration))
                                            .font(SoraTheme.Typography.monoTimestamp)
                                            .foregroundStyle(SoraTheme.inkTertiary)
                                    }
                                }
                                .padding(.vertical, 3)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            Divider()

            HStack {
                Button("Sora 창 열기") {
                    NSApp.activate(ignoringOtherApps: true)
                    openWindow(id: "main")
                }
                .buttonStyle(.plain)
                .font(SoraTheme.Typography.caption)
                .foregroundStyle(SoraTheme.inkPrimary)

                Spacer()

                Button("종료") {
                    NSApp.terminate(nil)
                }
                .buttonStyle(.plain)
                .font(SoraTheme.Typography.caption)
                .foregroundStyle(SoraTheme.inkSecondary)
            }
        }
        .padding(14)
        .frame(width: 276)
    }
}
