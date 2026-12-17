import Foundation

public struct CachedModelEntry: Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let subtitle: String
    public let category: String
    public let estimatedLabel: String
    public let isInstalled: Bool
    public let sizeBytes: Int64
    public let cacheDirectories: [URL]
    public let variant: SoraModelVariant?

    public init(
        id: String,
        title: String,
        subtitle: String,
        category: String,
        estimatedLabel: String,
        isInstalled: Bool,
        sizeBytes: Int64,
        cacheDirectories: [URL],
        variant: SoraModelVariant?
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.category = category
        self.estimatedLabel = estimatedLabel
        self.isInstalled = isInstalled
        self.sizeBytes = sizeBytes
        self.cacheDirectories = cacheDirectories
        self.variant = variant
    }

    public var formattedSize: String {
        guard isInstalled, sizeBytes > 0 else { return "미설치 (\(estimatedLabel))" }
        return ByteCountFormatter.string(fromByteCount: sizeBytes, countStyle: .file)
    }
}

/// Inspects and manages local on-device AI model caches (Hugging Face Hub & FluidAudio CoreML).
public enum ModelCacheService {
    public static func scanAll() -> [CachedModelEntry] {
        var entries: [CachedModelEntry] = []

        for variant in SoraModelVariant.allCases {
            let dirs = huggingFaceCacheDirectories(for: variant.repoID)
            let bytes = dirs.reduce(Int64(0)) { $0 + directorySize(at: $1) }
            entries.append(
                CachedModelEntry(
                    id: variant.id,
                    title: variant.displayName,
                    subtitle: variant.description,
                    category: "STT · MLX (GPU)",
                    estimatedLabel: variant.estimatedDownloadLabel,
                    isInstalled: bytes > 1_000_000,
                    sizeBytes: bytes,
                    cacheDirectories: dirs,
                    variant: variant
                )
            )
        }

        let diarizerDirs = fluidAudioCacheDirectories()
        let diarizerBytes = diarizerDirs.reduce(Int64(0)) { $0 + directorySize(at: $1) }
        entries.append(
            CachedModelEntry(
                id: "fluidaudio-diarizer",
                title: "FluidAudio Pyannote 화자 분리",
                subtitle: "CoreML · Apple Neural Engine 다중 화자 분리 모델",
                category: "Diarization · ANE",
                estimatedLabel: "약 80 MB",
                isInstalled: diarizerBytes > 500_000,
                sizeBytes: diarizerBytes,
                cacheDirectories: diarizerDirs,
                variant: nil
            )
        )

        return entries
    }

    public static func deleteCache(for entry: CachedModelEntry) throws {
        let fm = FileManager.default
        for dir in entry.cacheDirectories where fm.fileExists(atPath: dir.path) {
            try fm.removeItem(at: dir)
        }
    }

    public static func totalInstalledBytes(_ entries: [CachedModelEntry]) -> Int64 {
        entries.filter(\.isInstalled).reduce(0) { $0 + $1.sizeBytes }
    }

    private static func huggingFaceCacheDirectories(for repoID: String) -> [URL] {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser
        let slug = "models--\(repoID.replacingOccurrences(of: "/", with: "--"))"

        var candidates: [URL] = [
            home.appendingPathComponent(".cache/huggingface/hub/\(slug)"),
            home.appendingPathComponent("Library/Caches/huggingface/hub/\(slug)"),
            home.appendingPathComponent("Library/Caches/models/\(repoID)"),
            home.appendingPathComponent("Documents/huggingface/models/\(repoID)")
        ]

        if let cachesDir = fm.urls(for: .cachesDirectory, in: .userDomainMask).first {
            candidates.append(cachesDir.appendingPathComponent("huggingface/hub/\(slug)"))
            candidates.append(cachesDir.appendingPathComponent("models/\(repoID)"))
        }

        var unique: [URL] = []
        var seen = Set<String>()
        for url in candidates {
            let path = url.standardizedFileURL.path
            if !seen.contains(path), fm.fileExists(atPath: path) {
                seen.insert(path)
                unique.append(url)
            }
        }
        return unique
    }

    private static func fluidAudioCacheDirectories() -> [URL] {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser
        let appSupport = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        let caches = fm.urls(for: .cachesDirectory, in: .userDomainMask).first

        var candidates: [URL] = [
            home.appendingPathComponent("Library/Application Support/FluidAudio"),
            home.appendingPathComponent("Library/Caches/FluidAudio")
        ]
        if let appSupport {
            candidates.append(appSupport.appendingPathComponent("FluidAudio"))
        }
        if let caches {
            candidates.append(caches.appendingPathComponent("FluidAudio"))
        }

        var unique: [URL] = []
        var seen = Set<String>()
        for url in candidates {
            let path = url.standardizedFileURL.path
            if !seen.contains(path), fm.fileExists(atPath: path) {
                seen.insert(path)
                unique.append(url)
            }
        }
        return unique
    }

    private static func directorySize(at url: URL) -> Int64 {
        let fm = FileManager.default
        guard let enumerator = fm.enumerator(
            at: url,
            includingPropertiesForKeys: [.fileSizeKey, .isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else {
            return 0
        }

        var total: Int64 = 0
        for case let fileURL as URL in enumerator {
            guard let values = try? fileURL.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey]),
                  values.isRegularFile == true,
                  let size = values.fileSize else {
                continue
            }
            total += Int64(size)
        }
        return total
    }
}
