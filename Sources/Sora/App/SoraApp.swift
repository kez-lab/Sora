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
            CommandGroup(replacing: .appSettings) {
                Button("설정...") {
                    viewModel.showSettings = true
                }
                .keyboardShortcut(",", modifiers: [.command])
            }

            CommandGroup(after: .newItem) {
                Button(viewModel.recorder.isRecording ? "녹음 종료 및 전사" : "새 회의 녹음") {
                    if viewModel.recorder.isRecording {
                        viewModel.stopRecordingAndTranscribe()
                    } else {
                        viewModel.startNewRecording()
                    }
                }
                .keyboardShortcut("r", modifiers: [.command])

                Button(viewModel.recorder.isRecording ? "녹음 중 중요 시점 표시" : "현재 발화 표시") {
                    if viewModel.recorder.isRecording {
                        viewModel.addRecordingBookmark()
                    } else if let meeting = viewModel.selectedMeeting {
                        viewModel.toggleBookmarkAtCurrentTime(for: meeting)
                    }
                }
                .keyboardShortcut("m", modifiers: [.command])
                .disabled(!viewModel.recorder.isRecording && viewModel.selectedMeeting == nil)

                Button("현재 시각에 메모 쓰기") {
                    viewModel.requestNoteComposerFocus()
                }
                .keyboardShortcut("j", modifiers: [.command])
                .disabled(viewModel.selectedMeeting == nil)

                Button("오디오 파일 불러오기...") {
                    viewModel.importAudioFile()
                }
                .keyboardShortcut("i", modifiers: [.command])

                Divider()

                Button("회의 제목 변경") {
                    viewModel.requestTitleRename()
                }
                .keyboardShortcut("r", modifiers: [.command, .shift])
                .disabled(viewModel.selectedMeeting == nil || viewModel.recorder.isRecording)

                Button("회의 날짜 변경...") {
                    viewModel.requestDateEdit()
                }
                .keyboardShortcut("d", modifiers: [.command, .option])
                .disabled(viewModel.selectedMeeting == nil || viewModel.recorder.isRecording)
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

                Divider()

                Button(viewModel.followPlayback ? "재생 위치 따라가기 끄기" : "재생 위치 따라가기 켜기") {
                    viewModel.followPlayback.toggle()
                }
                .keyboardShortcut("l", modifiers: [.command])
                .disabled(viewModel.selectedMeeting == nil)
            }

            CommandMenu("보기") {
                Button(viewModel.hideSpeakerLabels ? "화자 구분 표시" : "화자 구분 없이 보기") {
                    viewModel.toggleHideSpeakerLabels()
                }
                .keyboardShortcut("s", modifiers: [.command, .shift])

                Button(viewModel.isCalendarVisible ? "사이드바 캘린더 숨기기" : "사이드바 캘린더 보기") {
                    viewModel.isCalendarVisible.toggle()
                }
                .keyboardShortcut("c", modifiers: [.command, .option])

                Button(viewModel.isArchivePresented && viewModel.archiveViewMode == .list ? "전체 회의 기록 닫기" : "전체 회의 기록 모아보기") {
                    viewModel.toggleArchive(mode: .list)
                }
                .keyboardShortcut("a", modifiers: [.command, .shift])
                .disabled(viewModel.recorder.isRecording)

                Button(viewModel.isArchivePresented && viewModel.archiveViewMode == .calendar ? "월간 캘린더 닫기" : "월간 캘린더 보기") {
                    viewModel.toggleArchive(mode: .calendar)
                }
                .keyboardShortcut("c", modifiers: [.command, .shift])
                .disabled(viewModel.recorder.isRecording)

                Button(viewModel.isInspectorVisible ? "표시와 메모 패널 닫기" : "표시와 메모 패널 열기") {
                    viewModel.toggleInspector()
                }
                .keyboardShortcut("i", modifiers: [.command, .option])
                .disabled(viewModel.selectedMeeting == nil)

                Divider()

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
