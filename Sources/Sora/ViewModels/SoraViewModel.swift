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
    @Published var selectedCalendarDate: Date? = nil
    @Published var selectedSpeakerFilterID: String?
    @Published var showBookmarkedOnly: Bool = false

    // Document UX State (Option A Studio)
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
    @Published var transcriptFontScale: Double = 1.0 {
        didSet {
            UserDefaults.standard.set(transcriptFontScale, forKey: "sora.transcriptFontScale")
        }
    }

    // Engine & System State (Phase 3 & 4)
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

    private let repository: any MeetingRepositoryProtocol
    private let pipeline: any MeetingPipelineProtocol
    private var activeTask: Task<Void, Never>?
    private var pendingTranscriptionIDs: [UUID] = []
    private var toastDismissWorkItem: DispatchWorkItem?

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
        var today: [Meeting] = []
        var earlier: [Meeting] = []

        for meeting in filteredMeetings {
            if meeting.isPinned && sidebarFilter == .all {
                pinned.append(meeting)
                continue
            }
            if calendar.isDateInToday(meeting.createdAt) {
                today.append(meeting)
            } else {
                earlier.append(meeting)
            }
        }

        var groups: [(String, [Meeting])] = []
        if !pinned.isEmpty { groups.append(("고정됨", pinned)) }
        if !today.isEmpty { groups.append(("오늘", today)) }
        if !earlier.isEmpty { groups.append(("이전 녹음", earlier)) }
        return groups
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

    // MARK: - Audio Import Flow
    private nonisolated static let fallbackAudioExtensions: Set<String> = [
        "wav", "m4a", "mp3", "aiff", "aif", "caf", "aac", "flac"
    ]

    nonisolated static func isSupportedAudioFile(_ url: URL) -> Bool {
        guard url.isFileURL, !url.hasDirectoryPath else { return false }
        if let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .contentTypeKey]) {
            if values.isDirectory == true {
                return false
            }
            if let contentType = values.contentType, contentType.conforms(to: .audio) {
                return true
            }
        }
        let ext = url.pathExtension.lowercased()
        guard !ext.isEmpty else { return false }
        if let type = UTType(filenameExtension: ext), type.conforms(to: .audio) {
            return true
        }
        return fallbackAudioExtensions.contains(ext)
    }

    func importAudioFile() {
        let panel = NSOpenPanel()
        panel.title = "회의 오디오 파일 불러오기"
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.allowedContentTypes = [.wav, .mpeg4Audio, .mp3, .aiff, .audio]

        guard panel.runModal() == .OK, !panel.urls.isEmpty else { return }
        importAudioFiles(from: panel.urls)
    }

    func importAudioFile(from sourceURL: URL) {
        importAudioFiles(from: [sourceURL])
    }

    @discardableResult
    func importAudioFiles(from sourceURLs: [URL]) -> Int {
        guard !sourceURLs.isEmpty else { return 0 }
        guard !recorder.isRecording else {
            bannerError = "녹음 중에는 오디오 파일을 불러올 수 없습니다. 녹음을 먼저 종료해 주세요."
            return 0
        }

        let validURLs = sourceURLs.filter { Self.isSupportedAudioFile($0) }
        let skippedCount = sourceURLs.count - validURLs.count
        guard !validURLs.isEmpty else {
            bannerError = "지원하는 오디오 파일(WAV, M4A, MP3, AIFF, FLAC 등)만 불러올 수 있습니다."
            return 0
        }

        bannerError = nil
        var importedEntries: [(meeting: Meeting, destURL: URL)] = []
        var lastError: Error?

        for sourceURL in validURLs {
            let accessing = sourceURL.startAccessingSecurityScopedResource()
            defer {
                if accessing {
                    sourceURL.stopAccessingSecurityScopedResource()
                }
            }

            do {
                let (fileName, destURL) = try repository.importAudioFile(from: sourceURL)
                let audioFile = try? AVAudioFile(forReading: destURL)
                let duration: TimeInterval = {
                    guard let af = audioFile, af.processingFormat.sampleRate > 0 else { return 0 }
                    return Double(af.length) / af.processingFormat.sampleRate
                }()

                let title = sourceURL.deletingPathExtension().lastPathComponent
                let meeting = Meeting(
                    title: title.isEmpty ? defaultMeetingTitle(for: Date()) : title,
                    createdAt: Date(),
                    duration: duration,
                    audioFileName: fileName,
                    languageCode: selectedLanguage.rawValue,
                    modelIdentifier: selectedModel.repoID,
                    status: .processing
                )
                importedEntries.append((meeting, destURL))
            } catch {
                lastError = error
            }
        }

        guard !importedEntries.isEmpty else {
            if let lastError {
                bannerError = "오디오 파일을 불러오지 못했습니다: \(lastError.localizedDescription)"
            }
            return 0
        }

        for entry in importedEntries.reversed() {
            meetings.insert(entry.meeting, at: 0)
        }

        if let first = importedEntries.first {
            selectedMeetingID = first.meeting.id
            player.load(url: first.destURL)
        }
        persist()

        let importedIDs = importedEntries.map(\.meeting.id)
        let wasAlreadyProcessing = processingMeetingID != nil
        if wasAlreadyProcessing {
            pendingTranscriptionIDs.append(contentsOf: importedIDs)
        } else if let firstID = importedIDs.first {
            if importedIDs.count > 1 {
                pendingTranscriptionIDs.append(contentsOf: importedIDs.dropFirst())
            }
            runTranscription(for: firstID)
        }

        if let lastError {
            bannerError = "일부 파일을 불러오지 못했습니다: \(lastError.localizedDescription)"
        } else if skippedCount > 0 {
            showToast("오디오 \(importedEntries.count)개 불러옴 (지원하지 않는 파일 \(skippedCount)개 제외)")
        } else if importedEntries.count > 1 {
            showToast("오디오 파일 \(importedEntries.count)개를 불러왔습니다. 순서대로 전사합니다")
        } else if wasAlreadyProcessing {
            showToast("전사 대기열에 추가했습니다")
        }

        return importedEntries.count
    }

    // MARK: - Model Cache & Transcription Pipeline
    func refreshModelCacheStatus() {
        let scanned = ModelCacheService.scanAll()
        cachedModels = scanned
        let sttInstalled = scanned.first(where: { $0.variant == selectedModel })?.isInstalled ?? false
        let diarInstalled = scanned.first(where: { $0.id == "fluidaudio-diarizer" })?.isInstalled ?? false
        if sttInstalled && (!enableDiarization || diarInstalled) {
            modelsReady = true
        }
    }

    func deleteCachedModel(_ entry: CachedModelEntry) {
        do {
            try ModelCacheService.deleteCache(for: entry)
            refreshModelCacheStatus()
            if entry.variant == selectedModel {
                modelsReady = false
            }
            showToast("\(entry.title) 캐시가 삭제되었습니다")
        } catch {
            bannerError = "모델 캐시 삭제 실패: \(error.localizedDescription)"
        }
    }

    func preloadSelectedModels(variantOverride: SoraModelVariant? = nil) {
        guard !processingStage.isBusy else { return }
        bannerError = nil
        let model = variantOverride ?? selectedModel
        let diarization = enableDiarization

        activeTask = Task {
            do {
                try await pipeline.preloadModels(modelVariant: model, enableDiarization: diarization) { stage in
                    Task { @MainActor [weak self] in
                        self?.processingStage = stage
                    }
                }
                modelsReady = true
                processingStage = .idle
                refreshModelCacheStatus()
                showToast("온디바이스 모델 준비가 완료되었습니다")
            } catch {
                processingStage = .failed(error.localizedDescription)
                bannerError = error.localizedDescription
            }
        }
    }

    func runTranscription(for meetingID: UUID) {
        guard let meeting = meetings.first(where: { $0.id == meetingID }) else { return }
        let audioURL = repository.audioURL(for: meeting.audioFileName)
        guard FileManager.default.fileExists(atPath: audioURL.path) else {
            bannerError = "오디오 파일을 찾을 수 없습니다."
            return
        }

        activeTask?.cancel()
        pendingTranscriptionIDs.removeAll { $0 == meetingID }
        bannerError = nil
        processingMeetingID = meetingID
        let model = selectedModel
        let language = selectedLanguage
        let diarization = enableDiarization

        updateMeeting(id: meetingID) { m in
            m.status = .processing
            m.errorMessage = nil
            m.modelIdentifier = model.repoID
            m.languageCode = language.rawValue
        }

        activeTask = Task {
            do {
                let result = try await pipeline.transcribeAndDiarize(
                    audioURL: audioURL,
                    modelVariant: model,
                    language: language,
                    enableDiarization: diarization
                ) { stage in
                    Task { @MainActor [weak self] in
                        self?.processingStage = stage
                    }
                }

                guard !Task.isCancelled else { return }

                modelsReady = true
                updateMeeting(id: meetingID) { m in
                    var finalSegments = result.segments
                    // Auto-bookmark segments closest to live recording markers (⌘M)
                    for marker in m.recordingMarkers {
                        if let targetIdx = Self.closestSegmentIndex(in: finalSegments, to: marker) {
                            finalSegments[targetIdx].isBookmarked = true
                        }
                    }
                    m.speakers = result.speakers
                    m.segments = finalSegments
                    if result.detectedDuration > 0 {
                        m.duration = result.detectedDuration
                    }
                    m.status = .completed
                    m.errorMessage = nil
                }
                processingStage = .completed
                processingMeetingID = nil
                refreshModelCacheStatus()
                processNextPendingTranscription()
            } catch {
                guard !Task.isCancelled else { return }
                updateMeeting(id: meetingID) { m in
                    m.status = .failed
                    m.errorMessage = error.localizedDescription
                }
                processingStage = .failed(error.localizedDescription)
                processingMeetingID = nil
                bannerError = error.localizedDescription
                processNextPendingTranscription()
            }
        }
    }

    private func processNextPendingTranscription() {
        while !pendingTranscriptionIDs.isEmpty {
            let nextID = pendingTranscriptionIDs.removeFirst()
            if let meeting = meetings.first(where: { $0.id == nextID }), meeting.status == .processing {
                runTranscription(for: nextID)
                return
            }
        }
    }

    func cancelProcessing() {
        activeTask?.cancel()
        activeTask = nil
        if let id = processingMeetingID {
            updateMeeting(id: id) { m in
                if m.status == .processing {
                    m.status = m.segments.isEmpty ? .recorded : .completed
                }
            }
        }
        processingMeetingID = nil
        processingStage = .idle
        processNextPendingTranscription()
    }

    // MARK: - Editing, Diarization Correction & Management
    func updateMeetingTitle(_ id: UUID, title: String) {
        updateMeeting(id: id) { $0.title = title }
    }

    func commitMeetingTitle(_ id: UUID, draft: String) {
        let trimmed = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        updateMeetingTitle(id, title: trimmed)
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

    // MARK: - Helpers
    private func updateMeeting(id: UUID, mutate: (inout Meeting) -> Void) {
        guard let idx = meetings.firstIndex(where: { $0.id == id }) else { return }
        mutate(&meetings[idx])
        persist()
    }

    private func persist() {
        try? repository.saveMeetings(meetings)
    }

    private func defaultMeetingTitle(for date: Date) -> String {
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
