import SwiftUI
import SoraCore

extension MeetingDetailView {
    // MARK: - Bottom Anchored Waveform Transport Deck
    func bottomPlayerDeck(_ meeting: Meeting, isNarrow: Bool) -> some View {
        let totalDuration = max(player.duration, meeting.duration)
        let resolvedBookmarks = SoraViewModel.resolvedBookmarks(for: meeting)
        let padH: CGFloat = isNarrow ? 16 : 26
        let currentMarked = isCurrentMomentBookmarked(meeting)

        return HStack(spacing: isNarrow ? 10 : 14) {
            // Transport Controls (-10s · Play/Pause · +10s)
            HStack(spacing: 5) {
                Button {
                    player.skip(by: -10)
                } label: {
                    Image(systemName: "gobackward.10")
                        .font(.system(size: 17, weight: .regular))
                        .foregroundStyle(SoraTheme.inkBody)
                        .frame(width: 32, height: 32)
                }
                .buttonStyle(.plain)
                .soraHoverBackground(cornerRadius: 7)
                .help("10초 뒤로 (⌥←)")

                Button {
                    player.togglePlayPause()
                } label: {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(SoraTheme.primaryButtonInk)
                        .offset(x: player.isPlaying ? 0 : 1.5)
                        .frame(width: 40, height: 40)
                        .background(SoraTheme.primaryButtonFill, in: Circle())
                }
                .buttonStyle(.plain)
                .help(player.isPlaying ? "일시 정지" : "재생")

                Button {
                    player.skip(by: 10)
                } label: {
                    Image(systemName: "goforward.10")
                        .font(.system(size: 17, weight: .regular))
                        .foregroundStyle(SoraTheme.inkBody)
                        .frame(width: 32, height: 32)
                }
                .buttonStyle(.plain)
                .soraHoverBackground(cornerRadius: 7)
                .help("10초 앞으로 (⌥→)")
            }

            // Elapsed Time
            Text(TimeFormatter.mmss(player.currentTime))
                .font(.system(size: 14, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(SoraTheme.inkPrimary)
                .fixedSize()

            // Acoustic Waveform Scrubber + Deduplicated Bookmark Pins
            SpeakerTimelineScrubber(
                duration: totalDuration,
                currentTime: player.currentTime,
                segments: meeting.segments,
                speakers: meeting.speakers,
                bookmarks: resolvedBookmarks,
                waveformPeaks: player.waveformPeaks,
                onSeek: { target in
                    player.seek(to: target)
                }
            )
            .frame(maxWidth: .infinity)

            // Total Duration
            Text(TimeFormatter.mmss(totalDuration))
                .font(.system(size: 14, weight: .regular))
                .monospacedDigit()
                .foregroundStyle(SoraTheme.inkSecondary)
                .fixedSize()

            // Speed Cycle Button
            Button {
                cyclePlaybackSpeed()
            } label: {
                Text(formattedSpeed(player.playbackRate))
                    .font(.system(size: 13.5, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(SoraTheme.inkBody)
                    .frame(minWidth: 38, minHeight: 32)
            }
            .buttonStyle(.plain)
            .soraHoverBackground(cornerRadius: 7)
            .help("재생 속도 변경")

            // Current-Moment Bookmark Toggle
            Button {
                viewModel.toggleBookmarkAtCurrentTime(for: meeting)
            } label: {
                Image(systemName: currentMarked ? "bookmark.fill" : "bookmark")
                    .font(.system(size: 14.5, weight: .medium))
                    .foregroundStyle(currentMarked ? SoraTheme.accent : SoraTheme.inkBody)
                    .frame(width: 32, height: 32)
            }
            .buttonStyle(.plain)
            .soraHoverBackground(cornerRadius: 7)
            .help(currentMarked ? "현재 발화 표시 해제 (⌘M)" : "현재 발화 표시 (⌘M)")

            // Quick Memo Focus Button
            Button {
                withAnimation(SoraTheme.animation(reduceMotion: reduceMotion)) {
                    viewModel.requestNoteComposerFocus(isNarrow: isNarrow)
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "square.and.pencil")
                        .font(.system(size: 13.5, weight: .medium))
                    if !isNarrow {
                        Text("메모")
                            .font(.system(size: 13, weight: .medium))
                    }
                }
                .foregroundStyle(SoraTheme.inkBody)
                .padding(.horizontal, isNarrow ? 0 : 10)
                .frame(minWidth: 34, minHeight: 32)
                .background(SoraTheme.subtleSurface, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            }
            .buttonStyle(.plain)
            .help("현재 시각에 메모 쓰기 (⌘J)")
        }
        .padding(.horizontal, padH)
        .padding(.vertical, 12)
        .frame(minHeight: 84)
        .background(SoraTheme.canvas)
    }

}
