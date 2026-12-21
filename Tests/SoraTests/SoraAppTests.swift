import AppKit
import AVFoundation
import SoraCore
import SwiftUI
import XCTest
@testable import Sora

/// Unit tests for Sora app ViewModel behaviors and opt-in headless SwiftUI snapshot renderer.
final class SoraAppTests: XCTestCase {
    @MainActor
    func testNoteDraftLocksTimestampOnFirstKeystroke() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("SoraNoteLock-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }

        let repo = LocalMeetingRepository(baseDirectory: root)
        try Self.writeSilence(to: repo.audioURL(for: "example.wav"), seconds: 90)
        let vm = SoraViewModel(repository: repo, captureService: MockAudioCaptureService())
        let meeting = Meeting(title: "테스트 회의", duration: 90, audioFileName: "example.wav", status: .completed)
        vm.meetings = [meeting]
        vm.selectMeeting(meeting.id)

        // Move playback to 00:29, start typing a note
        vm.player.seek(to: 29)
        vm.updateNoteDraft("김녕항")
        XCTAssertEqual(vm.noteDraftTimestamp ?? -1, 29, accuracy: 0.2)

        // Advance playback to 00:47 while still composing — locked timestamp must NOT drift!
        vm.player.seek(to: 47)
        vm.updateNoteDraft("김녕항에서 새벽 다섯 시")
        XCTAssertEqual(vm.noteDraftTimestamp ?? -1, 29, accuracy: 0.2)

        // Submit note -> saved with locked 00:29 timestamp, draft cleared
        vm.submitNoteDraft(for: meeting.id)
        XCTAssertEqual(vm.noteDraft, "")
        XCTAssertNil(vm.noteDraftTimestamp)
        XCTAssertEqual(vm.meetings[0].notes, "[00:29] 김녕항에서 새벽 다섯 시")

        // Clearing draft resets locked timestamp
        vm.player.seek(to: 55)
        vm.updateNoteDraft("임시")
        XCTAssertEqual(vm.noteDraftTimestamp ?? -1, 55, accuracy: 0.2)
        vm.updateNoteDraft("   ")
        XCTAssertNil(vm.noteDraftTimestamp)
    }

    @MainActor
    func testResolvedBookmarksDeduplicatesRecordingMarkerWithinSegmentAndPreservesExactTime() {
        let speakers = [
            SpeakerProfile(id: "a", displayName: "윤지호", colorIndex: 0),
            SpeakerProfile(id: "c", displayName: "김지현", colorIndex: 2)
        ]
        let seg1 = TranscriptSegment(speakerID: "a", startTime: 29, endTime: 35, text: "김녕항으로 할게요.", isBookmarked: true)
        let seg2 = TranscriptSegment(speakerID: "c", startTime: 51, endTime: 59, text: "같은 자리에서 두 번 녹음해요.", isBookmarked: true)
        let seg3 = TranscriptSegment(speakerID: "a", startTime: 60, endTime: 65, text: "현장 사진도 찍을게요.", isBookmarked: true)
        let meeting = Meeting(
            title: "제주 소리 지도",
            duration: 81,
            audioFileName: "example.wav",
            speakers: speakers,
            segments: [seg1, seg2, seg3],
            status: .completed,
            recordingMarkers: [31, 52]
        )

        let resolved = SoraViewModel.resolvedBookmarks(for: meeting)
        // Must produce 3 pins (31, 52, 60) — NOT 5 pins (no double pin at 29 & 31 or 51 & 52)!
        XCTAssertEqual(resolved.count, 3)
        XCTAssertEqual(resolved[0].timestamp, 31, accuracy: 0.01)
        XCTAssertEqual(resolved[0].segmentID, seg1.id)
        XCTAssertEqual(resolved[0].speakerName, "윤지호")
        XCTAssertEqual(resolved[1].timestamp, 52, accuracy: 0.01)
        XCTAssertEqual(resolved[1].segmentID, seg2.id)
        XCTAssertEqual(resolved[2].timestamp, 60, accuracy: 0.01)
        XCTAssertEqual(resolved[2].segmentID, seg3.id)
    }

    @MainActor
    func testUnbookmarkingSegmentAlsoClearsAttachedRecordingMarker() {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("SoraUnmark-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let repo = LocalMeetingRepository(baseDirectory: root)
        let vm = SoraViewModel(repository: repo, captureService: MockAudioCaptureService())
        let seg = TranscriptSegment(speakerID: "a", startTime: 29, endTime: 35, text: "김녕항", isBookmarked: true)
        let meeting = Meeting(
            title: "테스트",
            duration: 60,
            audioFileName: "a.wav",
            speakers: [SpeakerProfile(id: "a", displayName: "윤지호", colorIndex: 0)],
            segments: [seg],
            status: .completed,
            recordingMarkers: [31]
        )
        vm.meetings = [meeting]
        vm.toggleSegmentBookmark(meetingID: meeting.id, segmentID: seg.id)
        XCTAssertFalse(vm.meetings[0].segments[0].isBookmarked)
        XCTAssertTrue(vm.meetings[0].recordingMarkers.isEmpty)
        XCTAssertTrue(SoraViewModel.resolvedBookmarks(for: vm.meetings[0]).isEmpty)
    }

    func testParsedNotesPreservesTimestampedAndPlainLines() {
        let seg = TranscriptSegment(speakerID: "a", startTime: 29, endTime: 35, text: "김녕항에서 녹음")
        let meeting = Meeting(
            title: "테스트",
            duration: 81,
            audioFileName: "a.wav",
            speakers: [SpeakerProfile(id: "a", displayName: "윤지호", colorIndex: 0)],
            segments: [seg],
            notes: "[00:29] 김녕항 새벽 다섯 시\n현장 사진도 함께 남기기",
            status: .completed
        )

        let notes = SoraViewModel.parsedNotes(for: meeting)
        XCTAssertEqual(notes.count, 2)
        XCTAssertEqual(notes[0].timestamp, 29)
        XCTAssertEqual(notes[0].text, "김녕항 새벽 다섯 시")
        XCTAssertEqual(notes[0].speakerName, "윤지호")
        XCTAssertNil(notes[1].timestamp)
        XCTAssertEqual(notes[1].text, "현장 사진도 함께 남기기")
    }

    func testLiveTimelineEntriesSortsNewestFirst() {
        let entries = SoraViewModel.liveTimelineEntries(
            notesDraft: "[00:06] 새벽 항구 소리\n[00:29] 김녕항 다섯 시",
            recordingMarkers: [20]
        )
        XCTAssertEqual(entries.map(\.timestamp), [29, 20, 6])
        XCTAssertEqual(entries[0].text, "김녕항 다섯 시")
        XCTAssertNil(entries[1].text)
        XCTAssertEqual(entries[2].text, "새벽 항구 소리")
    }

    func testSupportedAudioFileFilterAcceptsAudioAndRejectsNonAudio() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("SoraDropFilter-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        XCTAssertTrue(SoraViewModel.isSupportedAudioFile(dir.appendingPathComponent("meeting.wav")))
        XCTAssertTrue(SoraViewModel.isSupportedAudioFile(dir.appendingPathComponent("voice.m4a")))
        XCTAssertTrue(SoraViewModel.isSupportedAudioFile(dir.appendingPathComponent("sample.mp3")))
        XCTAssertTrue(SoraViewModel.isSupportedAudioFile(dir.appendingPathComponent("clip.aiff")))
        XCTAssertTrue(SoraViewModel.isSupportedAudioFile(dir.appendingPathComponent("lossless.flac")))

        XCTAssertFalse(SoraViewModel.isSupportedAudioFile(dir.appendingPathComponent("notes.txt")))
        XCTAssertFalse(SoraViewModel.isSupportedAudioFile(dir.appendingPathComponent("slides.pdf")))
        XCTAssertFalse(SoraViewModel.isSupportedAudioFile(dir))
        XCTAssertFalse(SoraViewModel.isSupportedAudioFile(URL(string: "https://example.com/audio.mp3")!))
    }

    @MainActor
    func testImportAudioFilesQueuesMultipleAndIgnoresUnsupported() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("SoraDropImport-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)

        let audio1 = root.appendingPathComponent("첫번째회의.wav")
        let audio2 = root.appendingPathComponent("두번째회의.wav")
        let textFile = root.appendingPathComponent("메모.txt")
        try Self.writeSilence(to: audio1, seconds: 2)
        try Self.writeSilence(to: audio2, seconds: 2)
        try "not audio".write(to: textFile, atomically: true, encoding: .utf8)

        let repo = LocalMeetingRepository(baseDirectory: root.appendingPathComponent("store"))
        let vm = SoraViewModel(
            repository: repo,
            pipeline: MockMeetingPipeline(),
            captureService: MockAudioCaptureService()
        )

        // Unsupported only -> error banner, 0 imported
        let invalidCount = vm.importAudioFiles(from: [textFile])
        XCTAssertEqual(invalidCount, 0)
        XCTAssertNotNil(vm.bannerError)
        XCTAssertTrue(vm.meetings.isEmpty)

        // Mixed valid + unsupported -> imports both audio files in order and transcribes sequentially
        let importedCount = vm.importAudioFiles(from: [audio1, textFile, audio2])
        XCTAssertEqual(importedCount, 2)
        XCTAssertNil(vm.bannerError)
        XCTAssertEqual(vm.meetings.map(\.title), ["첫번째회의", "두번째회의"])
        XCTAssertEqual(vm.selectedMeetingID, vm.meetings[0].id)

        // Wait briefly for mock pipeline to finish both queued transcriptions
        for _ in 0..<40 {
            if vm.meetings.allSatisfy({ $0.status == .completed }) { break }
            try await Task.sleep(for: .milliseconds(25))
        }
        XCTAssertTrue(vm.meetings.allSatisfy { $0.status == .completed })
        XCTAssertNil(vm.processingMeetingID)
    }

    @MainActor
    func testCalendarDateFilteringAndMeetingCountsByDay() {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("SoraCal-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let repo = LocalMeetingRepository(baseDirectory: root)
        let vm = SoraViewModel(repository: repo, captureService: MockAudioCaptureService())

        let cal = Calendar.current
        let today = cal.startOfDay(for: Date()).addingTimeInterval(10 * 3600)
        let twoDaysAgo = cal.date(byAdding: .day, value: -2, to: today)!
        let m1 = Meeting(title: "오늘 회의 1", createdAt: today, audioFileName: "1.wav", status: .completed)
        let m2 = Meeting(title: "오늘 회의 2", createdAt: today.addingTimeInterval(3600), audioFileName: "2.wav", status: .completed)
        let m3 = Meeting(title: "이틀 전 회의", createdAt: twoDaysAgo, audioFileName: "3.wav", status: .completed)
        vm.meetings = [m1, m2, m3]

        let counts = vm.meetingCountsByDay(calendar: cal)
        XCTAssertEqual(counts[cal.startOfDay(for: today)], 2)
        XCTAssertEqual(counts[cal.startOfDay(for: twoDaysAgo)], 1)

        // Filter to twoDaysAgo
        vm.toggleCalendarDate(twoDaysAgo, calendar: cal)
        XCTAssertEqual(vm.filteredMeetings.map(\.title), ["이틀 전 회의"])
        XCTAssertEqual(vm.selectedMeetingID, m3.id)
        XCTAssertEqual(vm.groupedMeetings.count, 1)

        // Toggle same date again clears filter
        vm.toggleCalendarDate(twoDaysAgo, calendar: cal)
        XCTAssertNil(vm.selectedCalendarDate)
        XCTAssertEqual(vm.filteredMeetings.count, 3)
    }

    @MainActor
    func testSpeakerlessModeClearsSpeakerFilterAndTitleCommitTrimsWhitespace() {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("SoraSpeakerless-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let repo = LocalMeetingRepository(baseDirectory: root)
        let vm = SoraViewModel(repository: repo, captureService: MockAudioCaptureService())
        defer {
            vm.hideSpeakerLabels = false
        }

        let spk = SpeakerProfile(id: "a", displayName: "윤지호", colorIndex: 0)
        let seg = TranscriptSegment(speakerID: "a", startTime: 10, endTime: 15, text: "김녕항 녹음 일정 확인")
        let meeting = Meeting(title: "기존 제목", audioFileName: "a.wav", speakers: [spk], segments: [seg], status: .completed)
        vm.meetings = [meeting]
        vm.selectedMeetingID = meeting.id

        // Commit title trims whitespace and ignores empty drafts
        vm.commitMeetingTitle(meeting.id, draft: "   ")
        XCTAssertEqual(vm.meetings[0].title, "기존 제목")
        vm.commitMeetingTitle(meeting.id, draft: "  제주 녹음 기획  ")
        XCTAssertEqual(vm.meetings[0].title, "제주 녹음 기획")

        // Speakerless mode clears speaker filter and excludes hidden speaker name from search
        vm.selectedSpeakerFilterID = "a"
        vm.inDocumentSearchQuery = "윤지호"
        XCTAssertEqual(vm.searchMatchingSegmentIDs(for: vm.meetings[0]).count, 1)

        vm.hideSpeakerLabels = true
        XCTAssertNil(vm.selectedSpeakerFilterID)
        XCTAssertTrue(vm.searchMatchingSegmentIDs(for: vm.meetings[0]).isEmpty)

        vm.inDocumentSearchQuery = "김녕항"
        XCTAssertEqual(vm.searchMatchingSegmentIDs(for: vm.meetings[0]).count, 1)
    }

    @MainActor
    func testUpdateMeetingDatePersistsResortsAndSyncsCalendar() {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("SoraDateEdit-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        let repo = LocalMeetingRepository(baseDirectory: dir)
        let vm = SoraViewModel(repository: repo, captureService: MockAudioCaptureService())

        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = .current
        let dec20 = cal.date(from: DateComponents(year: 2026, month: 12, day: 20, hour: 14, minute: 0))!
        let dec12 = cal.date(from: DateComponents(year: 2026, month: 12, day: 12, hour: 10, minute: 0))!
        let nov28 = cal.date(from: DateComponents(year: 2026, month: 11, day: 28, hour: 9, minute: 30))!

        let mRecent = Meeting(title: "최근 회의", createdAt: dec20, duration: 60, audioFileName: "a.wav", status: .completed)
        let mEarlier = Meeting(title: "이전 녹음", createdAt: dec12, duration: 60, audioFileName: "b.wav", status: .completed)
        vm.meetings = [mRecent, mEarlier]
        vm.selectedMeetingID = mRecent.id
        vm.selectedCalendarDate = cal.startOfDay(for: dec20)

        // Move recent meeting back to Nov 28 -> should re-sort behind dec12, persist, and keep calendar date synced
        vm.updateMeetingDate(mRecent.id, to: nov28, calendar: cal)

        XCTAssertEqual(vm.meetings.first?.id, mEarlier.id)
        XCTAssertEqual(vm.meetings.last?.id, mRecent.id)
        XCTAssertEqual(vm.meetings.last?.createdAt, nov28)
        XCTAssertEqual(vm.selectedCalendarDate, cal.startOfDay(for: nov28))

        // Verify persisted on disk
        let reloaded = repo.loadMeetings()
        XCTAssertEqual(reloaded.first(where: { $0.id == mRecent.id })?.createdAt, nov28)

        // Verify calendar grouping surfaces previous recordings across multiple months
        let byDay = vm.meetingsByDay(calendar: cal)
        XCTAssertEqual(byDay[cal.startOfDay(for: dec12)]?.map(\.title), ["이전 녹음"])
        XCTAssertEqual(byDay[cal.startOfDay(for: nov28)]?.map(\.title), ["최근 회의"])

        let months = vm.monthsWithMeetings(calendar: cal)
        XCTAssertEqual(months.count, 2)
        XCTAssertEqual(months[0].count, 1)
        XCTAssertEqual(months[1].count, 1)

        // Verify sidebar and archive group by explicit date categories (never a generic "이전 녹음" bucket)
        vm.clearCalendarDate()
        let sidebarGroupTitles = vm.groupedMeetings.map(\.title)
        XCTAssertFalse(sidebarGroupTitles.contains("이전 녹음"))
        XCTAssertEqual(sidebarGroupTitles.count, 2)
        XCTAssertEqual(vm.archiveGroupedMeetings.count, 2)
        XCTAssertEqual(vm.archiveGroupedMeetings[0].items.map(\.title), ["이전 녹음"])
        XCTAssertEqual(vm.archiveGroupedMeetings[1].items.map(\.title), ["최근 회의"])
    }

    @MainActor
    func testWorkspaceSnapshots() async throws {
        guard let path = ProcessInfo.processInfo.environment["SORA_SNAPSHOTS"], !path.isEmpty else {
            throw XCTSkip("Set SORA_SNAPSHOTS to an output directory to render headless Sora workspace snapshots.")
        }
        let output = URL(fileURLWithPath: path, isDirectory: true)
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)

        let root = FileManager.default.temporaryDirectory.appendingPathComponent("SoraSnap-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let repository = LocalMeetingRepository(baseDirectory: root)
        try Self.writeToneWave(to: repository.audioURL(for: "example.wav"), seconds: 81)

        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)

        let model = SoraViewModel(repository: repository, captureService: MockAudioCaptureService())
        let initial = Self.exampleMeetings()

        // 1. Empty state
        try await render(model, name: "empty", output: output)

        // 2. Main transcript + side-by-side inspector (1160x760 light)
        model.meetings = initial
        model.selectMeeting(initial[0].id)
        model.player.seek(to: 32)
        try await Task.sleep(for: .milliseconds(250))
        try await render(model, name: "transcript", output: output)

        // 3. Dark mode wide (1440x900)
        try await render(model, name: "dark", output: output, width: 1440, height: 900, dark: true)

        // 4. Compact 900x600 with long speaker name + long title + active document search
        model.isDocumentSearchVisible = true
        model.inDocumentSearchQuery = "소리"
        model.selectedSpeakerFilterID = "a"
        model.meetings[0].speakers[0].displayName = "콘텐츠기획팀 김지현 매니저"
        model.meetings[0].title = "제주 소리 지도 기획 회의 · 지역별 현장 녹음 일정과 시범 서비스 공개 전 점검할 내용 정리"
        try await render(model, name: "small-search", output: output, width: 900, height: 600)

        // 5. Compact 900x600 with slide-over inspector drawer open
        model.isNarrowInspectorPresented = true
        try await render(model, name: "small-drawer", output: output, width: 900, height: 600)

        // 6. Live recording state (1160x760) — fresh recording without stale completed bookmarks
        model.isNarrowInspectorPresented = false
        model.closeDocumentSearch()
        model.selectMeeting(nil)
        let liveMeeting = Meeting(
            title: "12월 20일 14:30 회의",
            createdAt: Date(),
            duration: 0,
            audioFileName: "mock.wav",
            status: .recording,
            recordingMarkers: [20]
        )
        model.meetings = [liveMeeting] + initial
        model.selectedMeetingID = liveMeeting.id
        model.activeRecordingMeetingID = liveMeeting.id
        model.player.stop()
        try await model.recorder.startRecording(to: root.appendingPathComponent("mock.wav"))
        model.liveNotesDraft = "[00:06] 새벽 항구에서 배가 들어오는 소리\n[00:29] 김녕항에서 다섯 시에 만나기"
        try await render(model, name: "recording", output: output)

        // 7. Processing state (900x600)
        _ = await model.recorder.stopRecording()
        model.activeRecordingMeetingID = nil
        model.meetings = initial
        model.selectedMeetingID = initial[0].id
        model.meetings[0].status = .processing
        model.processingMeetingID = initial[0].id
        model.processingStage = .transcribing(progress: 0.38)
        try await render(model, name: "processing", output: output, width: 900, height: 600)

        // 8. Failure state (900x600)
        model.meetings[0].status = .failed
        model.meetings[0].errorMessage = "모델을 다운로드하지 못했습니다. 인터넷 연결을 확인해 주세요."
        model.processingMeetingID = nil
        model.processingStage = .failed("다운로드 실패")
        model.player.load(url: repository.audioURL(for: "example.wav"))
        try await render(model, name: "failure", output: output, width: 900, height: 600)

        // 9. Calendar open + date selected + Speakerless transcript mode (1160x760 light)
        model.meetings = initial
        model.selectMeeting(initial[0].id)
        model.player.seek(to: 32)
        model.isCalendarVisible = true
        model.selectedCalendarDate = Calendar.current.startOfDay(for: initial[0].createdAt)
        model.hideSpeakerLabels = true
        try await Task.sleep(for: .milliseconds(200))
        try await render(model, name: "calendar-speakerless", output: output)

        // 10. Calendar open in Dark mode (1160x760 dark)
        model.hideSpeakerLabels = false
        try await render(model, name: "calendar-dark", output: output, dark: true)
        model.isCalendarVisible = false
        model.clearCalendarDate()

        // 11. Full Archive List & Monthly Calendar views showing date-categorized meetings (1200x760)
        model.openArchive(mode: .list)
        try await render(model, name: "archive-list", output: output, width: 1200, height: 760, dark: false)
        try await render(model, name: "archive-list-dark", output: output, width: 1200, height: 760, dark: true)

        model.openArchive(mode: .calendar)
        model.isCalendarVisible = true
        try await render(model, name: "full-calendar", output: output, width: 1200, height: 760, dark: false)
        try await render(model, name: "full-calendar-dark", output: output, width: 1200, height: 760, dark: true)
        model.isArchivePresented = false
        model.isCalendarVisible = false

        // 12. Settings sheet standalone render (540x556 light)
        try await renderView(
            SoraSettingsSheet(viewModel: model, recorder: model.recorder),
            name: "settings",
            output: output,
            width: 540,
            height: 556,
            dark: false
        )
    }

    @MainActor
    private func render(
        _ model: SoraViewModel,
        name: String,
        output: URL,
        width: CGFloat = 1160,
        height: CGFloat = 760,
        dark: Bool = false
    ) async throws {
        try await renderView(
            SoraMainView(viewModel: model),
            name: name,
            output: output,
            width: width,
            height: height,
            dark: dark
        )
    }

    @MainActor
    private func renderView<V: View>(
        _ content: V,
        name: String,
        output: URL,
        width: CGFloat,
        height: CGFloat,
        dark: Bool
    ) async throws {
        let rect = NSRect(x: 0, y: 0, width: width, height: height)
        let panel = NSPanel(
            contentRect: rect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isReleasedWhenClosed = false
        panel.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        defer { panel.close() }

        let view = NSHostingView(
            rootView: content
                .environment(\.locale, Locale(identifier: "ko_KR"))
                .environment(\.colorScheme, dark ? .dark : .light)
                .frame(width: width, height: height)
        )
        view.frame = rect
        panel.contentView = view
        view.layoutSubtreeIfNeeded()
        try await Task.sleep(for: .milliseconds(320))
        view.layoutSubtreeIfNeeded()
        view.displayIfNeeded()
        XCTAssertFalse(panel.isVisible)
        XCTAssertEqual(view.bounds.size, rect.size)

        let bitmap = try XCTUnwrap(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.cacheDisplay(in: view.bounds, to: bitmap)
        let data = try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
        try data.write(to: output.appendingPathComponent("\(name).png"))
    }

    private static func writeSilence(to url: URL, seconds: Int) throws {
        let format = try XCTUnwrap(AVAudioFormat(standardFormatWithSampleRate: 8000, channels: 1))
        let file = try AVAudioFile(forWriting: url, settings: format.settings)
        let buffer = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 8000))
        buffer.frameLength = buffer.frameCapacity
        buffer.floatChannelData?[0].initialize(repeating: 0, count: 8000)
        for _ in 0..<seconds { try file.write(from: buffer) }
    }

    private static func writeToneWave(to url: URL, seconds: Int) throws {
        let format = try XCTUnwrap(AVAudioFormat(standardFormatWithSampleRate: 8000, channels: 1))
        let file = try AVAudioFile(forWriting: url, settings: format.settings)
        let buffer = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 8000))
        buffer.frameLength = buffer.frameCapacity
        let ptr = try XCTUnwrap(buffer.floatChannelData?[0])
        for sec in 0..<seconds {
            // Natural speech bursts interspersed with quiet turn pauses
            let isPause = (sec % 6 == 0) || (sec % 11 == 5)
            for i in 0..<8000 {
                let t = Double(sec) + Double(i) / 8000.0
                let syllable = abs(sin(t * 5.2 + Double(sec % 4))) * abs(cos(t * 2.7))
                let env = isPause ? 0.03 : (0.14 + 0.82 * syllable)
                ptr[i] = Float(env * sin(2 * .pi * 220 * t))
            }
            try file.write(from: buffer)
        }
    }

    private static func exampleMeetings() -> [Meeting] {
        let turns: [(String, Double, Double, String)] = [
            ("a", 1, 5, "이번 주에는 제주 소리 지도에 들어갈 장소를 정해 볼게요."),
            ("b", 6, 13, "저는 새벽에 항구로 갔을 때가 제일 기억에 남아요. 해가 뜨기 전에 배들이 하나씩 들어오거든요."),
            ("a", 14, 19, "파도 소리만 담는 것보다 훨씬 재밌겠네요. 그때 녹음한 게 있어요?"),
            ("b", 20, 28, "네. 배를 묶는 밧줄이 팽팽해지면서 나무에 쓸리는 소리가 나요. 바로 뒤에 시장 문 여는 소리도 들리고요."),
            ("a", 29, 35, "그럼 첫 장소는 김녕항으로 할게요. 새벽 다섯 시부터 삼십 분 정도 녹음하는 걸로 하죠."),
            ("c", 36, 42, "좋아요. 두 번째는 어디로 갈까요? 저는 해안길보다 마을 안쪽 돌담길이 궁금해요."),
            ("b", 43, 50, "돌담 사이로 바람이 지날 때 소리가 다르다면서요. 바람이 센 날이랑 잔잔한 날을 비교해 볼까요?"),
            ("c", 51, 59, "같은 자리에서 두 번 녹음하면 되겠네요. 지도에서 두 소리를 번갈아 들을 수 있게요."),
            ("a", 60, 65, "현장 사진은 제가 찍어 올게요. 마이크 위치도 같이 기록해 둘게요."),
            ("b", 66, 73, "그럼 금요일까지 녹음한 소리를 정리해서 공유하겠습니다."),
            ("c", 74, 80, "다음 회의에서는 이어폰으로 같이 들어 보고 순서를 정해요.")
        ]
        let segments = turns.map { s, t, e, text in
            TranscriptSegment(speakerID: s, startTime: t, endTime: e, text: text, isBookmarked: t == 29 || t == 51)
        }
        let speakers = [
            SpeakerProfile(id: "a", displayName: "윤지호", colorIndex: 0),
            SpeakerProfile(id: "b", displayName: "박연우", colorIndex: 1),
            SpeakerProfile(id: "c", displayName: "김지현", colorIndex: 2)
        ]
        let today = Calendar.current.startOfDay(for: Date()).addingTimeInterval(14.5 * 3600)
        let main = Meeting(
            title: "제주 소리 지도 기획 회의",
            createdAt: today,
            duration: 81,
            audioFileName: "example.wav",
            speakers: speakers,
            segments: segments,
            notes: "[00:29] 김녕항에서 새벽 다섯 시부터 녹음\n[00:51] 돌담길 두 가지 바람 소리 비교\n[01:00] 현장 사진과 마이크 위치도 기록하기",
            status: .completed,
            recordingMarkers: [31, 52]
        )
        let rest = ["도서관 인터뷰", "오프닝 음악 피드백", "전시 공간 사전 답사", "한강의 밤, 편집 메모", "겨울 산책 코스", "녹음 장비 점검"]
        return [main] + rest.enumerated().map { i, title in
            Meeting(
                title: title,
                createdAt: today.addingTimeInterval(-Double([4, 23, 50, 98, 199, 260][i]) * 3600),
                duration: Double([329, 1473, 3611, 801, 2134, 462][i]),
                audioFileName: "other\(i).wav",
                status: .completed,
                isPinned: i == 2
            )
        }
    }
}

private struct MockAudioCaptureService: AudioCaptureServiceProtocol {
    func permissionStatus() -> AudioPermissionStatus { .authorized }
    func requestPermission() async -> Bool { true }
    func availableInputDevices() -> [AudioInputDevice] {
        [AudioInputDevice(deviceID: 1, uid: "sample", name: "MacBook Pro 마이크")]
    }
    func startCapture(
        to url: URL,
        configuration: AudioCaptureConfiguration,
        onEvent: @escaping @Sendable (AudioCaptureEvent) -> Void
    ) async throws {
        onEvent(.stateChanged(.recording))
        for i in 0..<64 {
            let level: Float
            if i < 4 || i > 60 {
                level = 0.06
            } else if i >= 24 && i <= 36 {
                level = 0.06
            } else {
                let envelope = sin(Double(i % 24) / 24.0 * .pi)
                level = Float(0.18 + 0.78 * envelope * abs(cos(Double(i) * 0.61)))
            }
            onEvent(.level(level))
        }
        onEvent(.elapsed(32.0))
    }
    func pauseCapture() async {}
    func resumeCapture() async throws {}
    func stopCapture() async -> AudioCaptureResult? { nil }
}

private struct MockMeetingPipeline: MeetingPipelineProtocol {
    func preloadModels(
        modelVariant: SoraModelVariant,
        enableDiarization: Bool,
        onStageChange: @escaping @Sendable (ProcessingStage) -> Void
    ) async throws {
        onStageChange(.completed)
    }

    func transcribeAndDiarize(
        audioURL: URL,
        modelVariant: SoraModelVariant,
        language: SoraLanguage,
        enableDiarization: Bool,
        onStageChange: @escaping @Sendable (ProcessingStage) -> Void
    ) async throws -> TranscriptionResult {
        onStageChange(.transcribing(progress: 0.5))
        try await Task.sleep(for: .milliseconds(20))
        onStageChange(.completed)
        let speaker = SpeakerProfile(id: "s1", displayName: "화자 1", colorIndex: 0)
        let segment = TranscriptSegment(speakerID: "s1", startTime: 0, endTime: 2, text: "테스트 발화")
        return TranscriptionResult(speakers: [speaker], segments: [segment], detectedDuration: 2)
    }
}
