import SwiftUI
import SoraCore

extension MeetingDetailView {
    // MARK: - Live Recording View
    func liveRecordingView(_ meeting: Meeting) -> some View {
        let entries = SoraViewModel.liveTimelineEntries(
            notesDraft: viewModel.liveNotesDraft,
            recordingMarkers: meeting.recordingMarkers
        )
        let lockedTime = viewModel.liveMemoTimestamp ?? recorder.elapsedTime
        let hasLiveMemo = !viewModel.liveMemoInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        return ScrollView {
            VStack(spacing: 0) {
                // Centered Live Meter
                VStack(spacing: 14) {
                    HStack(spacing: 7) {
                        if !recorder.isPaused {
                            Circle()
                                .fill(SoraTheme.recordCrimson)
                                .frame(width: 9, height: 9)
                        }
                        Text(recorder.isPaused ? "일시 정지" : "녹음 중")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(SoraTheme.inkBody)
                    }

                    Text(TimeFormatter.mmss(recorder.elapsedTime))
                        .font(.system(size: 58, weight: .medium))
                        .monospacedDigit()
                        .tracking(-1.8)
                        .foregroundStyle(SoraTheme.inkPrimary)

                    WaveformView(
                        samples: recorder.waveformSamples,
                        isActive: !recorder.isPaused,
                        accentColor: SoraTheme.accent
                    )
                    .frame(maxWidth: 540)
                    .frame(height: 70)
                    .padding(.vertical, 4)

                    HStack(spacing: 6) {
                        Image(systemName: "mic")
                            .font(.system(size: 13))
                        Text("\(recorder.activeInputDeviceName) · \(viewModel.selectedLanguage.displayName)")
                            .font(.system(size: 13))
                    }
                    .foregroundStyle(SoraTheme.inkSecondary)

                    HStack(spacing: 10) {
                        Button {
                            recorder.togglePause()
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: recorder.isPaused ? "play.fill" : "pause.fill")
                                    .font(.system(size: 12, weight: .semibold))
                                Text(recorder.isPaused ? "재개" : "일시 정지")
                                    .font(.system(size: 13.5, weight: .semibold))
                            }
                            .foregroundStyle(SoraTheme.inkBody)
                            .padding(.horizontal, 15)
                            .frame(height: 38)
                            .background(SoraTheme.subtleSurface, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .help(recorder.isPaused ? "녹음 재개" : "녹음 일시 정지")

                        Button {
                            viewModel.addRecordingBookmark()
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "bookmark")
                                    .font(.system(size: 13, weight: .medium))
                                Text("표시")
                                    .font(.system(size: 13.5, weight: .semibold))
                            }
                            .foregroundStyle(SoraTheme.inkBody)
                            .padding(.horizontal, 15)
                            .frame(height: 38)
                            .background(SoraTheme.subtleSurface, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .help("현재 시점 표시 (⌘M)")

                        Button {
                            viewModel.stopRecordingAndTranscribe()
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "stop.fill")
                                    .font(.system(size: 11))
                                Text("녹음 종료")
                                    .font(.system(size: 13.5, weight: .semibold))
                            }
                            .foregroundStyle(.white)
                            .padding(.horizontal, 16)
                            .frame(height: 38)
                            .background(SoraTheme.finishRed, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .help("녹음 종료 및 전사 시작 (⌘R)")
                    }
                    .padding(.top, 8)
                }
                .padding(.top, 36)
                .padding(.bottom, 28)

                Rectangle()
                    .fill(SoraTheme.hairline)
                    .frame(height: 1)

                // Live Notes & Markers Section
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 7) {
                        Text("표시와 메모")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(SoraTheme.inkPrimary)
                        Text("\(entries.count)")
                            .font(.system(size: 13, weight: .medium))
                            .monospacedDigit()
                            .foregroundStyle(SoraTheme.inkSecondary)
                    }
                    .padding(.top, 16)

                    // Live Note Composer with Locked First-Keystroke Timestamp
                    HStack(spacing: 10) {
                        Text(TimeFormatter.mmss(lockedTime))
                            .font(.system(size: 13, weight: .medium))
                            .monospacedDigit()
                            .foregroundStyle(SoraTheme.accent)
                            .help("입력을 시작한 시각")

                        TextField(
                            "이 순간에 메모 남기기",
                            text: Binding(
                                get: { viewModel.liveMemoInput },
                                set: { viewModel.updateLiveMemoInput($0) }
                            )
                        )
                        .textFieldStyle(.plain)
                        .font(.system(size: 14))
                        .foregroundStyle(SoraTheme.inkPrimary)
                        .focused($isLiveMemoFocused)
                        .onSubmit {
                            viewModel.submitLiveMemo()
                        }

                        Button {
                            viewModel.submitLiveMemo()
                        } label: {
                            Image(systemName: "arrow.up")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(hasLiveMemo ? SoraTheme.canvas : SoraTheme.inkSecondary)
                                .frame(width: 28, height: 28)
                                .background(
                                    hasLiveMemo ? SoraTheme.accent : SoraTheme.subtleSurface,
                                    in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                                )
                        }
                        .buttonStyle(.plain)
                        .disabled(!hasLiveMemo)
                        .help("메모 추가 (Return)")
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 44)
                    .background(SoraTheme.canvas, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(isLiveMemoFocused ? SoraTheme.accent : SoraTheme.hairline, lineWidth: isLiveMemoFocused ? 1.5 : 1)
                    )

                    if entries.isEmpty {
                        Text("메모를 쓰기 시작한 시각이 함께 남습니다.")
                            .font(.system(size: 13))
                            .foregroundStyle(SoraTheme.inkSecondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.vertical, 20)
                    } else {
                        VStack(spacing: 0) {
                            ForEach(entries) { entry in
                                HStack(alignment: .firstTextBaseline, spacing: 14) {
                                    Text(TimeFormatter.mmss(entry.timestamp))
                                        .font(.system(size: 13, weight: .medium))
                                        .monospacedDigit()
                                        .foregroundStyle(SoraTheme.accent)
                                        .frame(width: 48, alignment: .leading)

                                    if let text = entry.text {
                                        Text(text)
                                            .font(.system(size: 14.5))
                                            .foregroundStyle(SoraTheme.inkBody)
                                            .fixedSize(horizontal: false, vertical: true)
                                    } else {
                                        HStack(spacing: 6) {
                                            Image(systemName: "bookmark.fill")
                                                .font(.system(size: 12))
                                                .foregroundStyle(SoraTheme.accent)
                                            Text("중요 표시")
                                                .font(.system(size: 14.5, weight: .medium))
                                                .foregroundStyle(SoraTheme.inkBody)
                                        }
                                    }
                                    Spacer()
                                }
                                .padding(.vertical, 13)

                                Rectangle()
                                    .fill(SoraTheme.hairline)
                                    .frame(height: 1)
                            }
                        }
                    }
                }
                .padding(.bottom, 32)
            }
            .frame(maxWidth: 700)
            .padding(.horizontal, 28)
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: - Processing, Interrupted, Failed & Empty States
    func processingView(_ meeting: Meeting) -> some View {
        let progressValue: Double? = {
            if case .transcribing(let progress) = viewModel.processingStage {
                return min(1, max(0, progress))
            }
            return nil
        }()

        return VStack(spacing: 14) {
            Spacer()

            Image(systemName: "waveform")
                .font(.system(size: 36, weight: .light))
                .foregroundStyle(SoraTheme.accent)

            Text("대화를 글로 옮기고 있습니다")
                .font(.system(size: 22, weight: .bold))
                .tracking(-0.5)
                .foregroundStyle(SoraTheme.inkPrimary)

            Text("이 Mac에서 음성을 처리합니다. 중단해도 녹음은 남습니다.")
                .font(.system(size: 14.5))
                .foregroundStyle(SoraTheme.inkSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 400)

            if let progressValue {
                HStack(spacing: 10) {
                    GeometryReader { barGeo in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(SoraTheme.lowline)
                                .frame(height: 5)
                            Capsule()
                                .fill(SoraTheme.accent)
                                .frame(width: max(6, barGeo.size.width * CGFloat(progressValue)), height: 5)
                        }
                        .frame(maxHeight: .infinity, alignment: .center)
                    }
                    .frame(height: 12)
                    Text("\(Int((progressValue * 100).rounded()))%")
                        .font(.system(size: 13, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(SoraTheme.inkSecondary)
                }
                .frame(maxWidth: 300)
                .padding(.top, 4)
            } else {
                HStack(spacing: 8) {
                    ProgressView()
                        .controlSize(.small)
                        .tint(SoraTheme.accent)
                    Text(viewModel.processingStage.isBusy ? viewModel.processingStage.label : "준비 중...")
                        .font(.system(size: 13))
                        .foregroundStyle(SoraTheme.inkSecondary)
                }
                .padding(.top, 4)
            }

            Button("작업 중단") {
                viewModel.cancelProcessing()
            }
            .buttonStyle(.plain)
            .font(.system(size: 13.5, weight: .semibold))
            .foregroundStyle(SoraTheme.inkBody)
            .padding(.horizontal, 16)
            .frame(height: 36)
            .background(SoraTheme.subtleSurface, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .padding(.top, 8)

            Spacer()
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    func interruptedView(_ meeting: Meeting, isNarrow: Bool) -> some View {
        VStack(spacing: 0) {
            VStack(spacing: 14) {
                Spacer()

                Image(systemName: "headphones")
                    .font(.system(size: 36, weight: .light))
                    .foregroundStyle(SoraTheme.accent)

                Text("녹음은 남아 있습니다")
                    .font(.system(size: 22, weight: .bold))
                    .tracking(-0.5)
                    .foregroundStyle(SoraTheme.inkPrimary)

                Text("전사를 시작하거나 녹음된 음성을 바로 다시 들을 수 있습니다.")
                    .font(.system(size: 14.5))
                    .foregroundStyle(SoraTheme.inkSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 400)

                Button("전사 시작") {
                    viewModel.runTranscription(for: meeting.id)
                }
                .buttonStyle(.plain)
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundStyle(SoraTheme.primaryButtonInk)
                .padding(.horizontal, 18)
                .frame(height: 38)
                .background(SoraTheme.primaryButtonFill, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .padding(.top, 6)

                Spacer()
            }
            .padding(.horizontal, 24)
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            if player.duration > 0 || meeting.duration > 0 {
                Rectangle().fill(SoraTheme.hairline).frame(height: 1)
                bottomPlayerDeck(meeting, isNarrow: isNarrow)
            }
        }
    }

    func failedView(_ meeting: Meeting, isNarrow: Bool) -> some View {
        VStack(spacing: 0) {
            VStack(spacing: 14) {
                Spacer()

                Image(systemName: "exclamationmark.triangle")
                    .font(.system(size: 36, weight: .light))
                    .foregroundStyle(SoraTheme.warningAmber)

                Text("전사를 마치지 못했습니다")
                    .font(.system(size: 22, weight: .bold))
                    .tracking(-0.5)
                    .foregroundStyle(SoraTheme.inkPrimary)

                Text(meeting.errorMessage?.isEmpty == false
                     ? meeting.errorMessage!
                     : "음성 인식 모델을 받지 못했습니다. 네트워크 연결을 확인한 다음 다시 시도하세요.")
                    .font(.system(size: 14.5))
                    .foregroundStyle(SoraTheme.inkSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 420)

                HStack(spacing: 10) {
                    Button("다시 전사") {
                        viewModel.runTranscription(for: meeting.id)
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(SoraTheme.primaryButtonInk)
                    .padding(.horizontal, 18)
                    .frame(height: 38)
                    .background(SoraTheme.primaryButtonFill, in: RoundedRectangle(cornerRadius: 8, style: .continuous))

                    Button("모델 관리") {
                        viewModel.showModelManager = true
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(SoraTheme.inkBody)
                    .padding(.horizontal, 16)
                    .frame(height: 38)
                    .background(SoraTheme.subtleSurface, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .padding(.top, 6)

                Spacer()
            }
            .padding(.horizontal, 24)
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            if player.duration > 0 || meeting.duration > 0 {
                Rectangle().fill(SoraTheme.hairline).frame(height: 1)
                bottomPlayerDeck(meeting, isNarrow: isNarrow)
            }
        }
    }

    var emptyWorkspace: some View {
        VStack(spacing: 14) {
            Spacer()

            if recorder.permissionDenied {
                Image(systemName: "mic.slash")
                    .font(.system(size: 38, weight: .light))
                    .foregroundStyle(SoraTheme.accent)

                Text("마이크 사용이 꺼져 있습니다")
                    .font(.system(size: 23, weight: .bold))
                    .tracking(-0.5)
                    .foregroundStyle(SoraTheme.inkPrimary)

                Text("시스템 설정의 개인정보 보호 및 보안에서 Sora의 마이크 접근을 허용해 주세요.")
                    .font(.system(size: 14.5))
                    .foregroundStyle(SoraTheme.inkSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 400)

                HStack(spacing: 10) {
                    Button("시스템 설정 열기") {
                        recorder.openMicrophonePrivacySettings()
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(SoraTheme.primaryButtonInk)
                    .padding(.horizontal, 18)
                    .frame(height: 38)
                    .background(SoraTheme.primaryButtonFill, in: RoundedRectangle(cornerRadius: 8, style: .continuous))

                    Button("오디오 파일 불러오기") {
                        viewModel.importAudioFile()
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(SoraTheme.inkBody)
                    .padding(.horizontal, 16)
                    .frame(height: 38)
                    .background(SoraTheme.subtleSurface, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .padding(.top, 8)

                Text("또는 오디오 파일을 이 창으로 끌어다 놓으세요")
                    .font(.system(size: 12))
                    .foregroundStyle(SoraTheme.inkTertiary)
                    .padding(.top, 2)
            } else {
                SoraLogoMark(size: 64)

                Text("첫 회의를 기록해 보세요")
                    .font(.system(size: 23, weight: .bold))
                    .tracking(-0.5)
                    .foregroundStyle(SoraTheme.inkPrimary)

                Text("녹음을 마치면 이 Mac에서 대화를 글로 옮기고 화자를 구분합니다.")
                    .font(.system(size: 14.5))
                    .foregroundStyle(SoraTheme.inkSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 400)

                HStack(spacing: 6) {
                    Image(systemName: "mic")
                        .font(.system(size: 13))
                    Text("\(recorder.activeInputDeviceName) · \(viewModel.selectedLanguage.displayName)")
                        .font(.system(size: 13))
                }
                .foregroundStyle(SoraTheme.inkSecondary)
                .padding(.top, 12)
                .overlay(alignment: .top) {
                    Rectangle()
                        .fill(SoraTheme.hairline)
                        .frame(width: 220, height: 1)
                }

                HStack(spacing: 10) {
                    Button {
                        viewModel.startNewRecording()
                    } label: {
                        HStack(spacing: 7) {
                            Circle()
                                .fill(SoraTheme.recordCrimson)
                                .frame(width: 8.5, height: 8.5)
                            Text("새 녹음")
                                .font(.system(size: 13.5, weight: .semibold))
                        }
                        .foregroundStyle(SoraTheme.primaryButtonInk)
                        .padding(.horizontal, 18)
                        .frame(height: 38)
                        .background(SoraTheme.primaryButtonFill, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .buttonStyle(.plain)

                    Button {
                        viewModel.importAudioFile()
                    } label: {
                        Text("오디오 파일 불러오기")
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(SoraTheme.inkBody)
                            .padding(.horizontal, 16)
                            .frame(height: 38)
                            .background(SoraTheme.subtleSurface, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, 8)

                Text("또는 오디오 파일을 이 창으로 끌어다 놓으세요")
                    .font(.system(size: 12))
                    .foregroundStyle(SoraTheme.inkTertiary)
                    .padding(.top, 2)
            }

            Spacer()
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

}
