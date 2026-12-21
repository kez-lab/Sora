import Foundation
import AppKit
import UniformTypeIdentifiers
import SoraCore

extension SoraViewModel {
    // MARK: - Editing, Diarization Correction & Management
    func updateMeetingTitle(_ id: UUID, title: String) {
        updateMeeting(id: id) { $0.title = title }
    }

    func commitMeetingTitle(_ id: UUID, draft: String) {
        let trimmed = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        updateMeetingTitle(id, title: trimmed)
    }

    func updateMeetingDate(_ id: UUID, to newDate: Date, calendar: Calendar = .current) {
        guard let idx = meetings.firstIndex(where: { $0.id == id }) else { return }
        meetings[idx].createdAt = newDate
        meetings.sort { $0.createdAt > $1.createdAt }
        if selectedCalendarDate != nil, selectedMeetingID == id {
            selectedCalendarDate = calendar.startOfDay(for: newDate)
        }
        persist()
        showToast("회의 날짜를 \(Self.calendarChipLabel(for: newDate, calendar: calendar))로 변경했습니다")
    }

    func updateMeetingNotes(_ id: UUID, notes: String) {
        updateMeeting(id: id) { $0.notes = notes }
    }

    func appendTimestampToNotes(meetingID: UUID, timestamp: TimeInterval) {
        let prefix = "[\(TimeFormatter.mmss(timestamp))] "
        updateMeeting(id: meetingID) { m in
            if m.notes.isEmpty {
                m.notes = prefix
            } else if m.notes.hasSuffix("\n") {
                m.notes += prefix
            } else {
                m.notes += "\n\(prefix)"
            }
        }
    }

    func togglePinMeeting(_ id: UUID) {
        updateMeeting(id: id) { $0.isPinned.toggle() }
    }

    func renameSpeaker(meetingID: UUID, speakerID: String, newName: String) {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        updateMeeting(id: meetingID) { meeting in
            if let idx = meeting.speakers.firstIndex(where: { $0.id == speakerID }) {
                meeting.speakers[idx].displayName = trimmed
            }
        }
    }

    func recolorSpeaker(meetingID: UUID, speakerID: String, colorIndex: Int) {
        updateMeeting(id: meetingID) { meeting in
            if let idx = meeting.speakers.firstIndex(where: { $0.id == speakerID }) {
                meeting.speakers[idx].colorIndex = colorIndex
            }
        }
    }

    func reassignSegmentSpeaker(meetingID: UUID, segmentID: UUID, toSpeakerID: String) {
        updateMeeting(id: meetingID) { meeting in
            if let idx = meeting.segments.firstIndex(where: { $0.id == segmentID }) {
                meeting.segments[idx].speakerID = toSpeakerID
            }
        }
    }

    func createSpeakerAndAssign(meetingID: UUID, segmentID: UUID, name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        updateMeeting(id: meetingID) { meeting in
            let nextColor = meeting.speakers.count % SoraTheme.speakerPalette.count
            let newID = "SPK_CUSTOM_\(UUID().uuidString.prefix(6))"
            meeting.speakers.append(SpeakerProfile(id: newID, displayName: trimmed, colorIndex: nextColor))
            if let idx = meeting.segments.firstIndex(where: { $0.id == segmentID }) {
                meeting.segments[idx].speakerID = newID
            }
        }
    }

    func toggleSegmentBookmark(meetingID: UUID, segmentID: UUID) {
        updateMeeting(id: meetingID) { meeting in
            if let idx = meeting.segments.firstIndex(where: { $0.id == segmentID }) {
                meeting.segments[idx].isBookmarked.toggle()
                if !meeting.segments[idx].isBookmarked {
                    // Remove any live recording markers attached to this segment so pins stay in sync.
                    let segments = meeting.segments
                    meeting.recordingMarkers.removeAll { marker in
                        Self.closestSegmentIndex(in: segments, to: marker) == idx
                    }
                }
            }
        }
    }

    func mergeSegmentWithPrevious(meetingID: UUID, segmentID: UUID) {
        updateMeeting(id: meetingID) { meeting in
            guard let idx = meeting.segments.firstIndex(where: { $0.id == segmentID }), idx > 0 else { return }
            let current = meeting.segments[idx]
            meeting.segments[idx - 1].text += " " + current.text
            meeting.segments[idx - 1].endTime = max(meeting.segments[idx - 1].endTime, current.endTime)
            meeting.segments[idx - 1].isBookmarked = meeting.segments[idx - 1].isBookmarked || current.isBookmarked
            meeting.segments.remove(at: idx)
        }
        showToast("이전 발화와 병합되었습니다")
    }

    func updateSegmentText(meetingID: UUID, segmentID: UUID, newText: String) {
        updateMeeting(id: meetingID) { meeting in
            if let idx = meeting.segments.firstIndex(where: { $0.id == segmentID }) {
                meeting.segments[idx].text = newText
            }
        }
    }

    func copySegmentToClipboard(meeting: Meeting, segment: TranscriptSegment) {
        let text: String
        if hideSpeakerLabels {
            text = "[\(TimeFormatter.mmss(segment.startTime))] \(segment.text)"
        } else {
            let speakerName = meeting.speaker(for: segment.speakerID).displayName
            text = "[\(TimeFormatter.mmss(segment.startTime))] \(speakerName): \(segment.text)"
        }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        showToast("발화 내용이 복사되었습니다")
    }

    func deleteMeeting(_ id: UUID) {
        guard let idx = meetings.firstIndex(where: { $0.id == id }) else { return }
        pendingTranscriptionIDs.removeAll { $0 == id }
        let wasProcessingDeleted = processingMeetingID == id
        if wasProcessingDeleted {
            activeTask?.cancel()
            activeTask = nil
            processingMeetingID = nil
            processingStage = .idle
        }
        let removed = meetings.remove(at: idx)
        repository.deleteAudio(for: removed)
        if selectedMeetingID == id {
            selectedMeetingID = meetings.first?.id
            if let next = selectedMeeting {
                player.load(url: repository.audioURL(for: next.audioFileName))
            } else {
                player.stop()
            }
        }
        persist()
        if wasProcessingDeleted {
            processNextPendingTranscription()
        }
    }

    func exportMeeting(_ meeting: Meeting, format: TranscriptExportFormat) {
        let content = TranscriptExporter.export(meeting, format: format)
        let panel = NSSavePanel()
        panel.title = "회의록 내보내기"
        let safeTitle = meeting.title.replacingOccurrences(of: "/", with: "-")
        panel.nameFieldStringValue = "\(safeTitle).\(format.rawValue)"

        if panel.runModal() == .OK, let url = panel.url {
            do {
                try content.write(to: url, atomically: true, encoding: .utf8)
                showToast("\(format.label) 내보내기 완료")
            } catch {
                bannerError = "파일 저장에 실패했습니다: \(error.localizedDescription)"
            }
        }
    }

    func copyTranscriptToClipboard(_ meeting: Meeting) {
        let content = TranscriptExporter.export(meeting, format: .markdown)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(content, forType: .string)
        showToast("Markdown 회의록이 클립보드에 복사되었습니다")
    }

    func showToast(_ message: String) {
        toastDismissWorkItem?.cancel()
        toastMessage = message
        let work = DispatchWorkItem { [weak self] in
            Task { @MainActor in
                self?.toastMessage = nil
            }
        }
        toastDismissWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2, execute: work)
    }

}
