import Foundation

/// On-device persistence for Sora meetings and recorded audio files.
/// Stores everything privately under `~/Library/Application Support/Sora/`.
public final class LocalMeetingRepository: MeetingRepositoryProtocol, @unchecked Sendable {
    public let baseDirectory: URL
    public let audioDirectory: URL
    public let metadataURL: URL

    private let fileManager = FileManager.default
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    public init(baseDirectory: URL? = nil) {
        let root: URL
        if let custom = baseDirectory {
            root = custom
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            root = appSupport.appendingPathComponent("Sora", isDirectory: true)
        }
        self.baseDirectory = root
        self.audioDirectory = root.appendingPathComponent("Audio", isDirectory: true)
        self.metadataURL = root.appendingPathComponent("meetings.json")

        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        enc.dateEncodingStrategy = .iso8601
        self.encoder = enc

        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        self.decoder = dec

        ensureDirectories()
    }

    private func ensureDirectories() {
        try? fileManager.createDirectory(at: baseDirectory, withIntermediateDirectories: true)
        try? fileManager.createDirectory(at: audioDirectory, withIntermediateDirectories: true)
    }

    public func audioURL(for fileName: String) -> URL {
        audioDirectory.appendingPathComponent(fileName)
    }

    public func makeNewRecordingURL(id: UUID = UUID()) -> (fileName: String, url: URL) {
        ensureDirectories()
        let fileName = "meeting-\(id.uuidString.lowercased()).wav"
        return (fileName, audioURL(for: fileName))
    }

    public func importAudioFile(from sourceURL: URL) throws -> (fileName: String, url: URL) {
        ensureDirectories()
        let ext = sourceURL.pathExtension.isEmpty ? "m4a" : sourceURL.pathExtension.lowercased()
        let fileName = "import-\(UUID().uuidString.lowercased()).\(ext)"
        let destination = audioURL(for: fileName)
        if fileManager.fileExists(atPath: destination.path) {
            try fileManager.removeItem(at: destination)
        }
        try fileManager.copyItem(at: sourceURL, to: destination)
        return (fileName, destination)
    }

    public func loadMeetings() -> [Meeting] {
        guard fileManager.fileExists(atPath: metadataURL.path),
              let data = try? Data(contentsOf: metadataURL),
              let decoded = try? decoder.decode([Meeting].self, from: data) else {
            return []
        }
        return decoded.sorted { $0.createdAt > $1.createdAt }
    }

    public func saveMeetings(_ meetings: [Meeting]) throws {
        ensureDirectories()
        let data = try encoder.encode(meetings)
        try data.write(to: metadataURL, options: [.atomic])
    }

    public func deleteAudio(for meeting: Meeting) {
        let url = audioURL(for: meeting.audioFileName)
        try? fileManager.removeItem(at: url)
    }
}

public typealias MeetingStore = LocalMeetingRepository
