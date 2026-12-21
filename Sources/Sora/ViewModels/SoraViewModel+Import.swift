import Foundation
import AppKit
import AVFoundation
import UniformTypeIdentifiers
import SoraCore

extension SoraViewModel {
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

}
