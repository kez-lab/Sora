import Foundation
import SwiftUI
import AppKit
import AVFoundation
import UniformTypeIdentifiers
import SoraCore

@MainActor
final class SoraViewModel: ObservableObject {
    // MARK: - Published State
    @Published var meetings: [Meeting] = []
    @Published var selectedMeetingID: UUID?
    @Published var searchQuery: String = ""
    @Published var sidebarFilter: SidebarMeetingFilter = .all
    @Published var isCalendarVisible: Bool = false
    @Published var isArchivePresented: Bool = false
    @Published var archiveViewMode: SoraArchiveViewMode = .list
    @Published var selectedCalendarDate: Date? = nil
    @Published var selectedSpeakerFilterID: String?
    @Published var showBookmarkedOnly: Bool = false

    // Document UX State
    @Published var layoutMode: SoraLayoutMode = .unified
    @Published var isInspectorVisible: Bool = true
    @Published var isNarrowInspectorPresented: Bool = false
    @Published var followPlayback: Bool = true
    @Published var hideSpeakerLabels: Bool = false {
        didSet {
            UserDefaults.standard.set(hideSpeakerLabels, forKey: "sora.hideSpeakerLabels")
            if hideSpeakerLabels {
                selectedSpeakerFilterID = nil
            }
        }
    }
    @Published var isDocumentSearchVisible: Bool = false
    @Published var inDocumentSearchQuery: String = ""
    @Published var currentSearchMatchIndex: Int = 0
    @Published var noteDraft: String = ""
    @Published var noteDraftTimestamp: TimeInterval?
    @Published var focusNoteComposerRequestID: Int = 0
    @Published var renameTitleRequestID: Int = 0
    @Published var editingDateMeetingID: UUID? = nil
    @Published var transcriptFontScale: Double = 1.0 {
        didSet {
            UserDefaults.standard.set(transcriptFontScale, forKey: "sora.transcriptFontScale")
        }
    }

    // Engine & System State
    @Published var selectedModel: SoraModelVariant = .transcribe2_8bit {
        didSet {
            UserDefaults.standard.set(selectedModel.rawValue, forKey: "sora.selectedModel")
        }
    }
    @Published var selectedLanguage: SoraLanguage = .korean {
        didSet {
            UserDefaults.standard.set(selectedLanguage.rawValue, forKey: "sora.selectedLanguage")
        }
    }
    @Published var enableDiarization: Bool = true {
        didSet {
            UserDefaults.standard.set(enableDiarization, forKey: "sora.enableDiarization")
        }
    }
    @Published var showFloatingHUD: Bool = true {
        didSet {
            UserDefaults.standard.set(showFloatingHUD, forKey: "sora.showFloatingHUD")
            if !showFloatingHUD {
                floatingHUD.close()
            } else if recorder.isRecording {
                floatingHUD.show(viewModel: self)
            }
        }
    }

    @Published var showSettings: Bool = false
    @Published var showModelManager: Bool = false
    @Published var showShortcutsHelp: Bool = false
    @Published var cachedModels: [CachedModelEntry] = []

    @Published var processingStage: ProcessingStage = .idle
    @Published var processingMeetingID: UUID?
    @Published var modelsReady: Bool = false
    @Published var bannerError: String?
    @Published var toastMessage: String?

    // Recording draft state
    @Published var activeRecordingMeetingID: UUID?
    @Published var liveNotesDraft: String = ""
    @Published var liveMemoInput: String = ""
    @Published var liveMemoTimestamp: TimeInterval?

    // Sub-controllers
    let recorder: AudioRecorder
    let player = AudioPlayer()
    let floatingHUD = FloatingRecorderPanelController()

    let repository: any MeetingRepositoryProtocol
    let pipeline: any MeetingPipelineProtocol
    var activeTask: Task<Void, Never>?
    var pendingTranscriptionIDs: [UUID] = []
    var toastDismissWorkItem: DispatchWorkItem?

    init(
        repository: any MeetingRepositoryProtocol = LocalMeetingRepository(),
        pipeline: any MeetingPipelineProtocol = OnDeviceMeetingPipeline(),
        captureService: any AudioCaptureServiceProtocol = AVAudioCaptureService()
    ) {
        self.repository = repository
        self.pipeline = pipeline
        self.recorder = AudioRecorder(captureService: captureService)
        self.meetings = repository.loadMeetings()
        self.selectedMeetingID = meetings.first?.id

        if let savedScale = UserDefaults.standard.object(forKey: "sora.transcriptFontScale") as? Double {
            self.transcriptFontScale = max(0.85, min(1.4, savedScale))
        }
        if UserDefaults.standard.object(forKey: "sora.showFloatingHUD") != nil {
            self.showFloatingHUD = UserDefaults.standard.bool(forKey: "sora.showFloatingHUD")
        }
        if UserDefaults.standard.object(forKey: "sora.hideSpeakerLabels") != nil {
            self.hideSpeakerLabels = UserDefaults.standard.bool(forKey: "sora.hideSpeakerLabels")
        }
        if let rawModel = UserDefaults.standard.string(forKey: "sora.selectedModel"),
           let savedModel = SoraModelVariant(rawValue: rawModel) {
            self.selectedModel = savedModel
        }
        if let rawLang = UserDefaults.standard.string(forKey: "sora.selectedLanguage"),
           let savedLang = SoraLanguage(rawValue: rawLang) {
            self.selectedLanguage = savedLang
        }
        if UserDefaults.standard.object(forKey: "sora.enableDiarization") != nil {
            self.enableDiarization = UserDefaults.standard.bool(forKey: "sora.enableDiarization")
        }

        refreshModelCacheStatus()
        if let first = selectedMeeting {
            player.load(url: repository.audioURL(for: first.audioFileName))
        }
    }

    // MARK: - Derived Properties
    var selectedMeeting: Meeting? {
        guard let id = selectedMeetingID else { return nil }
        return meetings.first(where: { $0.id == id })
    }

    var filteredMeetings: [Meeting] {
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let calendar = Calendar.current
        return meetings.filter { meeting in
            if let selectedDate = selectedCalendarDate,
               !calendar.isDate(meeting.createdAt, inSameDayAs: selectedDate) {
                return false
            }

            switch sidebarFilter {
            case .all: break
            case .pinned:
                if !meeting.isPinned { return false }
            case .bookmarked:
                if meeting.bookmarkedCount == 0 { return false }
            }

            guard !query.isEmpty else { return true }
            if meeting.title.lowercased().contains(query) { return true }
            if meeting.notes.lowercased().contains(query) { return true }
            if meeting.speakers.contains(where: { $0.displayName.lowercased().contains(query) }) { return true }
            if meeting.segments.contains(where: { $0.text.lowercased().contains(query) }) { return true }
            return false
        }
    }

    var groupedMeetings: [(title: String, items: [Meeting])] {
        let calendar = Calendar.current
        if let selectedDate = selectedCalendarDate {
            guard !filteredMeetings.isEmpty else { return [] }
            return [(Self.calendarSectionTitle(for: selectedDate, calendar: calendar), filteredMeetings)]
        }

        var pinned: [Meeting] = []
        var byDay: [Date: [Meeting]] = [:]

        for meeting in filteredMeetings {
            if meeting.isPinned && sidebarFilter == .all {
                pinned.append(meeting)
                continue
            }
            let day = calendar.startOfDay(for: meeting.createdAt)
            byDay[day, default: []].append(meeting)
        }

        var groups: [(String, [Meeting])] = []
        if !pinned.isEmpty {
            groups.append(("고정됨", pinned))
        }
        for day in byDay.keys.sorted(by: >) {
            if let items = byDay[day], !items.isEmpty {
                let sortedItems = items.sorted { $0.createdAt > $1.createdAt }
                groups.append((Self.dateCategoryTitle(for: day, calendar: calendar), sortedItems))
            }
        }
        return groups
    }

    /// Date-categorized list of all filtered meetings (including pinned items on their actual dates)
    /// for the dedicated Meetings Archive overview.
    var archiveGroupedMeetings: [(day: Date, title: String, items: [Meeting])] {
        let calendar = Calendar.current
        var byDay: [Date: [Meeting]] = [:]
        for meeting in filteredMeetings {
            let day = calendar.startOfDay(for: meeting.createdAt)
            byDay[day, default: []].append(meeting)
        }
        return byDay.keys.sorted(by: >).compactMap { day in
            guard let items = byDay[day], !items.isEmpty else { return nil }
            let sortedItems = items.sorted { $0.createdAt > $1.createdAt }
            return (day: day, title: Self.dateCategoryTitle(for: day, calendar: calendar), items: sortedItems)
        }
    }

    static func dateCategoryTitle(for date: Date, calendar: Calendar = .current) -> String {
        if calendar.isDateInToday(date) {
            return "오늘"
        }
        if calendar.isDateInYesterday(date) {
            return "어제"
        }
        let f = DateFormatter()
        f.locale = Locale(identifier: "ko_KR")
        let sameYear = calendar.component(.year, from: date) == calendar.component(.year, from: Date())
        f.dateFormat = sameYear ? "M월 d일 (E)" : "yyyy년 M월 d일 (E)"
        return f.string(from: date)
    }

    func toggleCalendarDate(_ date: Date, calendar: Calendar = .current) {
        let day = calendar.startOfDay(for: date)
        if let current = selectedCalendarDate, calendar.isDate(current, inSameDayAs: day) {
            selectedCalendarDate = nil
            return
        }
        selectedCalendarDate = day
        if let firstOnDay = filteredMeetings.first,
           selectedMeetingID == nil || !filteredMeetings.contains(where: { $0.id == selectedMeetingID }) {
            selectMeeting(firstOnDay.id)
        }
    }

    func clearCalendarDate() {
        selectedCalendarDate = nil
    }

    func meetingCountsByDay(calendar: Calendar = .current) -> [Date: Int] {
        var counts: [Date: Int] = [:]
        for meeting in meetings {
            let day = calendar.startOfDay(for: meeting.createdAt)
            counts[day, default: 0] += 1
        }
        return counts
    }

    func meetingsByDay(calendar: Calendar = .current) -> [Date: [Meeting]] {
        var grouped: [Date: [Meeting]] = [:]
        for meeting in meetings {
            let day = calendar.startOfDay(for: meeting.createdAt)
            grouped[day, default: []].append(meeting)
        }
        for key in grouped.keys {
            grouped[key]?.sort { $0.createdAt < $1.createdAt }
        }
        return grouped
    }

    func monthsWithMeetings(calendar: Calendar = .current) -> [(monthStart: Date, count: Int)] {
        var counts: [Date: Int] = [:]
        for meeting in meetings {
            let comps = calendar.dateComponents([.year, .month], from: meeting.createdAt)
            if let start = calendar.date(from: comps) {
                counts[start, default: 0] += 1
            }
        }
        return counts
            .map { (monthStart: $0.key, count: $0.value) }
            .sorted { $0.monthStart > $1.monthStart }
    }

    func meetings(inMonth month: Date, calendar: Calendar = .current) -> [Meeting] {
        meetings
            .filter { calendar.isDate($0.createdAt, equalTo: month, toGranularity: .month) }
            .sorted { $0.createdAt > $1.createdAt }
    }

    func openArchive(mode: SoraArchiveViewMode) {
        archiveViewMode = mode
        isArchivePresented = true
    }

    func toggleArchive(mode: SoraArchiveViewMode) {
        if isArchivePresented && archiveViewMode == mode {
            isArchivePresented = false
        } else {
            archiveViewMode = mode
            isArchivePresented = true
        }
    }

    func openMeetingFromCalendar(_ meetingID: UUID) {
        selectMeeting(meetingID)
        isArchivePresented = false
    }

    func requestDateEdit(for meetingID: UUID? = nil) {
        let targetID = meetingID ?? selectedMeetingID
        guard let targetID, meetings.contains(where: { $0.id == targetID }) else { return }
        editingDateMeetingID = targetID
    }

    static func calendarSectionTitle(for date: Date, calendar: Calendar = .current) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ko_KR")
        if calendar.isDateInToday(date) {
            f.dateFormat = "M월 d일"
            return "오늘 · \(f.string(from: date))"
        }
        f.dateFormat = "yyyy년 M월 d일 (E)"
        return f.string(from: date)
    }

    static func calendarChipLabel(for date: Date, calendar: Calendar = .current) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ko_KR")
        if calendar.isDateInToday(date) {
            f.dateFormat = "M월 d일"
            return "오늘 (\(f.string(from: date)))"
        }
        f.dateFormat = "M월 d일 (E)"
        return f.string(from: date)
    }

    func toggleHideSpeakerLabels() {
        hideSpeakerLabels.toggle()
    }

    func requestTitleRename(for meetingID: UUID? = nil) {
        if let targetID = meetingID, targetID != selectedMeetingID {
            selectMeeting(targetID)
        }
        guard selectedMeeting != nil else { return }
        renameTitleRequestID += 1
    }

    var storageDirectoryURL: URL {
        if let localRepo = repository as? LocalMeetingRepository {
            return localRepo.baseDirectory
        }
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return appSupport.appendingPathComponent("Sora", isDirectory: true)
    }

    func revealStorageInFinder() {
        let url = storageDirectoryURL
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        NSWorkspace.shared.open(url)
    }

    func searchSnippet(for meeting: Meeting) -> String? {
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return nil }
        if let seg = meeting.segments.first(where: { $0.text.lowercased().contains(q) }) {
            return seg.text
        }
        let noteLine = meeting.notes
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first(where: { !$0.isEmpty && $0.lowercased().contains(q) })
        return noteLine
    }

    /// Segments visible in the active document respecting speaker, bookmark, and search filters.
    func visibleSegments(for meeting: Meeting) -> [TranscriptSegment] {
        meeting.segments.filter { seg in
            if let filterID = selectedSpeakerFilterID, seg.speakerID != filterID {
                return false
            }
            if showBookmarkedOnly && !seg.isBookmarked {
                return false
            }
            return true
        }
    }

    /// Segment IDs matching `inDocumentSearchQuery` in current meeting.
    func searchMatchingSegmentIDs(for meeting: Meeting) -> [UUID] {
        let q = inDocumentSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return [] }
        return visibleSegments(for: meeting)
            .filter { seg in
                if seg.text.lowercased().contains(q) { return true }
                if !hideSpeakerLabels && meeting.speaker(for: seg.speakerID).displayName.lowercased().contains(q) {
                    return true
                }
                return false
            }
            .map(\.id)
    }

    func activeSearchMatchSegmentID(for meeting: Meeting) -> UUID? {
        let matches = searchMatchingSegmentIDs(for: meeting)
        guard !matches.isEmpty else { return nil }
        let safeIdx = ((currentSearchMatchIndex % matches.count) + matches.count) % matches.count
        return matches[safeIdx]
    }

    func stepDocumentSearch(delta: Int) {
        guard let meeting = selectedMeeting else { return }
        let matches = searchMatchingSegmentIDs(for: meeting)
        guard !matches.isEmpty else { return }
        currentSearchMatchIndex = ((currentSearchMatchIndex + delta) % matches.count + matches.count) % matches.count
    }

    func openDocumentSearch() {
        isDocumentSearchVisible = true
        currentSearchMatchIndex = 0
    }

    func closeDocumentSearch() {
        isDocumentSearchVisible = false
        inDocumentSearchQuery = ""
        currentSearchMatchIndex = 0
    }

    func selectMeeting(_ id: UUID?) {
        selectedMeetingID = id
        selectedSpeakerFilterID = nil
        showBookmarkedOnly = false
        isDocumentSearchVisible = false
        inDocumentSearchQuery = ""
        currentSearchMatchIndex = 0
        followPlayback = true
        noteDraft = ""
        noteDraftTimestamp = nil
        isNarrowInspectorPresented = false
        if let meeting = selectedMeeting {
            let url = repository.audioURL(for: meeting.audioFileName)
            player.load(url: url)
        } else {
            player.stop()
        }
    }

    func toggleInspector(isNarrow: Bool = false) {
        if isNarrow {
            isNarrowInspectorPresented.toggle()
        } else {
            isInspectorVisible.toggle()
        }
    }

    func requestNoteComposerFocus(isNarrow: Bool = false) {
        if isNarrow {
            isNarrowInspectorPresented = true
        } else {
            isInspectorVisible = true
        }
        focusNoteComposerRequestID += 1
    }

    func updateNoteDraft(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            noteDraftTimestamp = nil
        } else if noteDraftTimestamp == nil {
            noteDraftTimestamp = player.currentTime
        }
        noteDraft = text
    }

    func submitNoteDraft(for meetingID: UUID) {
        let trimmed = noteDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let stamp = noteDraftTimestamp ?? player.currentTime
        appendStampedNote(meetingID: meetingID, timestamp: stamp, text: trimmed)
        noteDraft = ""
        noteDraftTimestamp = nil
    }

    func updateLiveMemoInput(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            liveMemoTimestamp = nil
        } else if liveMemoTimestamp == nil {
            liveMemoTimestamp = recorder.elapsedTime
        }
        liveMemoInput = text
    }

    func submitLiveMemo() {
        let trimmed = liveMemoInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let stampTime = liveMemoTimestamp ?? recorder.elapsedTime
        let stamp = TimeFormatter.mmss(stampTime)
        let entry = "[\(stamp)] \(trimmed)"
        if liveNotesDraft.isEmpty {
            liveNotesDraft = entry
        } else {
            liveNotesDraft += "\n\(entry)"
        }
        liveMemoInput = ""
        liveMemoTimestamp = nil
        showToast("\(stamp)에 메모를 남겼습니다")
    }


    // MARK: - Helpers
    func updateMeeting(id: UUID, mutate: (inout Meeting) -> Void) {
        guard let idx = meetings.firstIndex(where: { $0.id == id }) else { return }
        mutate(&meetings[idx])
        persist()
    }

    func persist() {
        try? repository.saveMeetings(meetings)
    }

    func defaultMeetingTitle(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ko_KR")
        formatter.dateFormat = "M월 d일 HH:mm 회의"
        return formatter.string(from: date)
    }

    nonisolated static func closestSegmentIndex(in segments: [TranscriptSegment], to timestamp: TimeInterval) -> Int? {
        guard !segments.isEmpty else { return nil }
        if let containing = segments.firstIndex(where: { timestamp >= $0.startTime && timestamp <= $0.endTime }) {
            return containing
        }
        return segments.enumerated().min { a, b in
            let distA = min(abs(a.element.startTime - timestamp), abs(a.element.endTime - timestamp))
            let distB = min(abs(b.element.startTime - timestamp), abs(b.element.endTime - timestamp))
            return distA < distB
        }?.offset
    }

    nonisolated static func parseSingleNoteLine(_ line: String) -> (TimeInterval, String)? {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.hasPrefix("["), let closeIdx = trimmed.firstIndex(of: "]") else { return nil }
        let stampStr = String(trimmed[trimmed.index(after: trimmed.startIndex)..<closeIdx])
        let parts = stampStr.split(separator: ":").compactMap { Int($0) }
        let seconds: TimeInterval
        if parts.count == 2 {
            seconds = TimeInterval(parts[0] * 60 + parts[1])
        } else if parts.count == 3 {
            seconds = TimeInterval(parts[0] * 3600 + parts[1] * 60 + parts[2])
        } else {
            return nil
        }
        let remainder = trimmed[trimmed.index(after: closeIdx)...].trimmingCharacters(in: .whitespaces)
        guard !remainder.isEmpty else { return nil }
        return (seconds, remainder)
    }

    /// Parses all non-empty lines from `meeting.notes`, preserving both timestamped `[MM:SS]` notes and freeform lines.
    nonisolated static func parsedNotes(for meeting: Meeting) -> [ParsedMeetingNote] {
        let lines = meeting.notes.components(separatedBy: .newlines)
        var results: [ParsedMeetingNote] = []
        for (idx, raw) in lines.enumerated() {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            if let (ts, text) = parseSingleNoteLine(trimmed) {
                var quote: String?
                var speakerName: String?
                if let segIdx = closestSegmentIndex(in: meeting.segments, to: ts) {
                    let seg = meeting.segments[segIdx]
                    quote = seg.text
                    speakerName = meeting.speaker(for: seg.speakerID).displayName
                }
                results.append(ParsedMeetingNote(
                    id: "note-\(idx)-\(Int(ts))",
                    timestamp: ts,
                    text: text,
                    speakerName: speakerName,
                    matchingQuote: quote
                ))
            } else {
                results.append(ParsedMeetingNote(
                    id: "note-plain-\(idx)",
                    timestamp: nil,
                    text: trimmed,
                    speakerName: nil,
                    matchingQuote: nil
                ))
            }
        }
        return results
    }

    /// Resolves bookmarks & live recording markers into a single deduplicated list.
    /// Live markers attach to their utterance without producing a second pin at the utterance start,
    /// while preserving the exact pressed timestamp for playback and export.
    nonisolated static func resolvedBookmarks(for meeting: Meeting) -> [ResolvedBookmark] {
        if meeting.segments.isEmpty {
            let sorted = meeting.recordingMarkers.sorted()
            var deduped: [TimeInterval] = []
            for t in sorted {
                if let last = deduped.last, abs(t - last) < 0.5 { continue }
                deduped.append(t)
            }
            return deduped.enumerated().map { idx, stamp in
                ResolvedBookmark(
                    id: "marker-\(idx)-\(Int(stamp * 10))",
                    timestamp: stamp,
                    segmentID: nil,
                    speakerName: nil,
                    excerpt: nil
                )
            }
        }

        var markersBySegmentIndex: [Int: [TimeInterval]] = [:]
        for marker in meeting.recordingMarkers.sorted() {
            if let segIdx = closestSegmentIndex(in: meeting.segments, to: marker) {
                if let last = markersBySegmentIndex[segIdx]?.last, abs(marker - last) < 0.5 {
                    continue
                }
                markersBySegmentIndex[segIdx, default: []].append(marker)
            }
        }

        var entries: [ResolvedBookmark] = []
        for (idx, seg) in meeting.segments.enumerated() where seg.isBookmarked {
            let speakerName = meeting.speaker(for: seg.speakerID).displayName
            if let attachedMarkers = markersBySegmentIndex[idx], !attachedMarkers.isEmpty {
                for (mIdx, markerTime) in attachedMarkers.enumerated() {
                    entries.append(ResolvedBookmark(
                        id: "seg-\(seg.id.uuidString)-m\(mIdx)",
                        timestamp: markerTime,
                        segmentID: seg.id,
                        speakerName: speakerName,
                        excerpt: seg.text
                    ))
                }
            } else {
                entries.append(ResolvedBookmark(
                    id: "seg-\(seg.id.uuidString)",
                    timestamp: seg.startTime,
                    segmentID: seg.id,
                    speakerName: speakerName,
                    excerpt: seg.text
                ))
            }
        }

        return entries.sorted { lhs, rhs in
            if lhs.timestamp != rhs.timestamp { return lhs.timestamp < rhs.timestamp }
            return lhs.id < rhs.id
        }
    }

    /// Merges live recording notes and recording bookmarks in reverse chronological order (newest first).
    nonisolated static func liveTimelineEntries(notesDraft: String, recordingMarkers: [TimeInterval]) -> [LiveTimelineEntry] {
        var items: [LiveTimelineEntry] = []
        let lines = notesDraft.components(separatedBy: .newlines)
        for (idx, raw) in lines.enumerated() {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            if let (ts, text) = parseSingleNoteLine(trimmed) {
                items.append(LiveTimelineEntry(id: "live-note-\(idx)-\(Int(ts))", timestamp: ts, text: text))
            } else {
                items.append(LiveTimelineEntry(id: "live-plain-\(idx)", timestamp: 0, text: trimmed))
            }
        }
        for (idx, stamp) in recordingMarkers.enumerated() {
            items.append(LiveTimelineEntry(id: "live-mark-\(idx)-\(Int(stamp * 10))", timestamp: stamp, text: nil))
        }
        return items.sorted { lhs, rhs in
            if lhs.timestamp != rhs.timestamp { return lhs.timestamp > rhs.timestamp }
            return lhs.id > rhs.id
        }
    }
}
