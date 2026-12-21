import Foundation
import SoraCore

extension SoraViewModel {
    // MARK: - Playback & Keyboard Navigation
    func togglePlayback() {
        guard player.duration > 0 else { return }
        player.togglePlayPause()
    }

    func jumpToRelativeSegment(delta: Int) {
        guard let meeting = selectedMeeting else { return }
        let segs = visibleSegments(for: meeting)
        guard !segs.isEmpty else { return }

        let currentTime = player.currentTime
        let currentIdx = segs.firstIndex(where: { currentTime >= $0.startTime && currentTime <= max($0.endTime, $0.startTime + 0.4) })
            ?? segs.lastIndex(where: { $0.startTime <= currentTime })
            ?? 0

        let targetIdx = max(0, min(segs.count - 1, currentIdx + delta))
        player.seek(to: segs[targetIdx].startTime, autoPlay: player.isPlaying)
    }

    func adjustFontScale(delta: Double) {
        transcriptFontScale = max(0.85, min(1.4, (transcriptFontScale + delta * 100).rounded() / 100))
    }

    func resetFontScale() {
        transcriptFontScale = 1.0
    }

    // MARK: - Recording Flow
    func startNewRecording() {
        guard !recorder.isRecording else { return }
        bannerError = nil
        player.stop()

        let meetingID = UUID()
        let (fileName, url) = repository.makeNewRecordingURL(id: meetingID)
        let title = defaultMeetingTitle(for: Date())
        let meeting = Meeting(
            id: meetingID,
            title: title,
            createdAt: Date(),
            duration: 0,
            audioFileName: fileName,
            languageCode: selectedLanguage.rawValue,
            modelIdentifier: selectedModel.repoID,
            status: .recording
        )

        Task {
            do {
                try await recorder.startRecording(to: url)
                meetings.insert(meeting, at: 0)
                activeRecordingMeetingID = meetingID
                selectedMeetingID = meetingID
                liveNotesDraft = ""
                liveMemoInput = ""
                liveMemoTimestamp = nil
                persist()
                if showFloatingHUD {
                    floatingHUD.show(viewModel: self)
                }
            } catch {
                bannerError = error.localizedDescription
            }
        }
    }

    func addRecordingBookmark() {
        guard recorder.isRecording, let meetingID = activeRecordingMeetingID else { return }
        let stamp = recorder.elapsedTime
        updateMeeting(id: meetingID) { meeting in
            meeting.recordingMarkers.append(stamp)
        }
        showToast("중요 시점 표시됨 (\(TimeFormatter.mmss(stamp)))")
    }

    func stopRecordingAndTranscribe() {
        guard let meetingID = activeRecordingMeetingID else { return }
        let notesSnapshot = liveNotesDraft

        Task {
            guard let result = await recorder.stopRecording() else { return }
            floatingHUD.close()
            activeRecordingMeetingID = nil
            updateMeeting(id: meetingID) { meeting in
                meeting.duration = result.duration
                meeting.notes = notesSnapshot
                meeting.status = .processing
            }
            player.load(url: result.url)
            runTranscription(for: meetingID)
        }
    }

    func cancelRecording() {
        guard let meetingID = activeRecordingMeetingID else { return }
        Task {
            _ = await recorder.stopRecording()
            floatingHUD.close()
            activeRecordingMeetingID = nil
            liveNotesDraft = ""
            liveMemoInput = ""
            liveMemoTimestamp = nil
            deleteMeeting(meetingID)
            showToast("녹음이 취소되었습니다")
        }
    }

    func toggleBookmarkAtCurrentTime(for meeting: Meeting) {
        if let idx = Self.closestSegmentIndex(in: meeting.segments, to: player.currentTime) {
            let seg = meeting.segments[idx]
            toggleSegmentBookmark(meetingID: meeting.id, segmentID: seg.id)
            let isNowMarked = !seg.isBookmarked
            showToast(isNowMarked
                      ? "\(TimeFormatter.mmss(seg.startTime)) 발화를 표시했습니다"
                      : "\(TimeFormatter.mmss(seg.startTime)) 표시를 해제했습니다")
        } else {
            let stamp = player.currentTime
            updateMeeting(id: meeting.id) { m in
                m.recordingMarkers.append(stamp)
            }
            showToast("\(TimeFormatter.mmss(stamp)) 시점을 표시했습니다")
        }
    }

    func appendStampedNote(meetingID: UUID, timestamp: TimeInterval, text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let line = "[\(TimeFormatter.mmss(timestamp))] \(trimmed)"
        updateMeeting(id: meetingID) { m in
            if m.notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                m.notes = line
            } else if m.notes.hasSuffix("\n") {
                m.notes += line
            } else {
                m.notes += "\n\(line)"
            }
        }
        showToast("\(TimeFormatter.mmss(timestamp))에 메모를 남겼습니다")
    }

}
