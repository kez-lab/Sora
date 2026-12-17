import SwiftUI
import SoraCore

@main
struct SoraApp: App {
    @StateObject private var viewModel = SoraViewModel()

    var body: some Scene {
        WindowGroup("Sora", id: "main") {
            SoraMainView(viewModel: viewModel)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1160, height: 760)
        .commands {
            CommandGroup(after: .newItem) {
                Button(viewModel.recorder.isRecording ? "녹음 종료 및 전사" : "새 회의 녹음") {
                    if viewModel.recorder.isRecording {
                        viewModel.stopRecordingAndTranscribe()
                    } else {
                        viewModel.startNewRecording()
                    }
                }
                .keyboardShortcut("r", modifiers: [.command])

                Button("녹음 중 중요 시점 북마크") {
                    viewModel.addRecordingBookmark()
                }
                .keyboardShortcut("m", modifiers: [.command])
                .disabled(!viewModel.recorder.isRecording)

                Button("오디오 파일 불러오기...") {
                    viewModel.importAudioFile()
                }
                .keyboardShortcut("i", modifiers: [.command])
            }

            CommandGroup(after: .textEditing) {
                Button("회의록 내 검색") {
                    viewModel.openDocumentSearch()
                }
                .keyboardShortcut("f", modifiers: [.command])
                .disabled(viewModel.selectedMeeting == nil)
            }

            CommandMenu("재생") {
                Button("10초 뒤로") {
                    viewModel.player.skip(by: -10)
                }
                .keyboardShortcut(.leftArrow, modifiers: [.option])
                .disabled(viewModel.player.duration <= 0)

                Button("10초 앞으로") {
                    viewModel.player.skip(by: 10)
                }
                .keyboardShortcut(.rightArrow, modifiers: [.option])
                .disabled(viewModel.player.duration <= 0)

                Divider()

                Button("이전 발화로 이동") {
                    viewModel.jumpToRelativeSegment(delta: -1)
                }
                .keyboardShortcut(.upArrow, modifiers: [.option])
                .disabled(viewModel.selectedMeeting == nil)

                Button("다음 발화로 이동") {
                    viewModel.jumpToRelativeSegment(delta: 1)
                }
                .keyboardShortcut(.downArrow, modifiers: [.option])
                .disabled(viewModel.selectedMeeting == nil)
            }

            CommandMenu("보기") {
                Button("글자 크게") {
                    viewModel.adjustFontScale(delta: 0.08)
                }
                .keyboardShortcut("+", modifiers: [.command])

                Button("글자 작게") {
                    viewModel.adjustFontScale(delta: -0.08)
                }
                .keyboardShortcut("-", modifiers: [.command])

                Button("글자 크기 기본값") {
                    viewModel.resetFontScale()
                }
                .keyboardShortcut("0", modifiers: [.command])

                Divider()

                Button("온디바이스 모델 매니저...") {
                    viewModel.showModelManager = true
                }
                .keyboardShortcut("m", modifiers: [.command, .shift])

                Button("키보드 단축키...") {
                    viewModel.showShortcutsHelp = true
                }
                .keyboardShortcut("/", modifiers: [.command])
            }
        }

        MenuBarExtra {
            MenuBarRecorderView(viewModel: viewModel, recorder: viewModel.recorder)
        } label: {
            Image(systemName: viewModel.recorder.isRecording ? "record.circle.fill" : "waveform")
                .symbolRenderingMode(.palette)
                .foregroundStyle(viewModel.recorder.isRecording ? SoraTheme.recordCrimson : .primary)
        }
        .menuBarExtraStyle(.window)
    }
}
