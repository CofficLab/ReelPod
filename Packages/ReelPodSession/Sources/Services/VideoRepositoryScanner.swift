import ReelPodDomain
import AVFoundation
import CoreMedia
import Foundation

/// 轻量级可发送的缓存元数据，用于增量扫描时传递文件信息（避免跨隔离域传递 @Model 对象）
struct CachedFileMetadata: Sendable {
    let relativePath: String
    let size: Int64
    let modifiedAt: Date?
    let duration: TimeInterval?
    let mediaInfo: VideoMediaInfo?

    static func from(_ entry: VideoEntry) -> CachedFileMetadata {
        CachedFileMetadata(
            relativePath: entry.relativePath,
            size: entry.size,
            modifiedAt: entry.modifiedAt,
            duration: entry.duration,
            mediaInfo: entry.mediaInfo
        )
    }
}

struct VideoScanMetadata: Sendable {
    var progressByKey: [String: Double] = [:]
    var progressByIdentityKey: [String: Double] = [:]
    var favoriteKeys: Set<String> = []
    var tagsByKey: [String: [String]] = [:]
    var ratingsByKey: [String: VideoRating] = [:]
}

struct VideoRepositoryScanner {
    func scan(
        root: URL,
        metadata: VideoScanMetadata = VideoScanMetadata()
    ) async throws -> [VideoItem] {
        try await scan(
            root: root,
            cachedFiles: [],
            metadata: metadata
        )
    }

    func scanIncremental(
        root: URL,
        cachedFiles: [CachedFileMetadata],
        metadata: VideoScanMetadata = VideoScanMetadata()
    ) async throws -> [VideoItem] {
        try await scan(
            root: root,
            cachedFiles: cachedFiles,
            metadata: metadata
        )
    }

    private func scan(
        root: URL,
        cachedFiles: [CachedFileMetadata],
        metadata scanMetadata: VideoScanMetadata
    ) async throws -> [VideoItem] {
        return try await Task.detached(priority: .utility) { () async throws -> [VideoItem] in
            let keys: [URLResourceKey] = [
                .contentModificationDateKey,
                .fileSizeKey,
                .isDirectoryKey,
                .isRegularFileKey,
                .isUbiquitousItemKey,
                .ubiquitousItemDownloadingErrorKey,
                .ubiquitousItemDownloadingStatusKey
            ]

            guard let enumerator = FileManager.default.enumerator(
                at: root,
                includingPropertiesForKeys: keys,
                options: [.skipsHiddenFiles, .skipsPackageDescendants]
            ) else {
                return []
            }

            let availabilityResolver = VideoAvailabilityResolver()
            let previousByRelativePath = Dictionary(uniqueKeysWithValues: cachedFiles.map { ($0.relativePath, $0) })
            var regularFiles: [(url: URL, values: URLResourceValues?)] = []
            var subtitleURLsByDirectory: [URL: [URL]] = [:]
            while let url = enumerator.nextObject() as? URL {
                try Task.checkCancellation()

                let values = try? url.resourceValues(forKeys: Set(keys))
                guard values?.isRegularFile == true else { continue }

                if VideoSubtitleFileSupport.isSupported(url) {
                    subtitleURLsByDirectory[url.deletingLastPathComponent(), default: []].append(url)
                    continue
                }

                regularFiles.append((url: url, values: values))
            }

            var items: [VideoItem] = []
            for (url, values) in regularFiles {
                try Task.checkCancellation()

                guard VideoFileSupport.isSupported(url) else { continue }
                let itemKey = VideoProgressRepo.key(for: url)
                let availability = availabilityResolver.availability(for: url, values: values)
                let size = Int64(values?.fileSize ?? 0)
                let relativePath = VideoModel.relativePath(for: url, repositoryURL: root)
                let subtitles = Self.subtitleFiles(
                    for: url,
                    subtitleURLs: subtitleURLsByDirectory[url.deletingLastPathComponent()] ?? []
                )
                let assetMetadata = await Self.loadMetadata(
                    for: url,
                    availability: availability,
                    size: size,
                    modifiedAt: values?.contentModificationDate,
                    previousCache: previousByRelativePath[relativePath]
                )
                let identityKey = VideoProgressRepo.identityKey(
                    size: size,
                    duration: assetMetadata.duration,
                    modifiedAt: values?.contentModificationDate
                )
                let progressValue = scanMetadata.progressByKey[itemKey] ?? scanMetadata.progressByIdentityKey[identityKey] ?? 0.0
                let progress = VideoPlaybackProgress(
                    position: progressValue * (assetMetadata.duration ?? 0),
                    duration: assetMetadata.duration ?? 0,
                    playCount: progressValue > 0 ? 1 : 0,
                    lastPlayedAt: progressValue > 0 ? Date() : nil,
                    completedAt: progressValue >= 0.9 ? Date() : nil
                )

                items.append(
                    VideoItem(
                        url: url,
                        title: url.deletingPathExtension().lastPathComponent,
                        size: size,
                        modifiedAt: values?.contentModificationDate,
                        duration: assetMetadata.duration,
                        mediaInfo: assetMetadata.mediaInfo,
                        subtitles: subtitles,
                        tags: scanMetadata.tagsByKey[itemKey] ?? [],
                        rating: scanMetadata.ratingsByKey[itemKey],
                        availability: availability,
                        progress: progress,
                        isFavorite: scanMetadata.favoriteKeys.contains(itemKey)
                    )
                )
            }

            return items.sorted {
                $0.title.localizedStandardCompare($1.title) == .orderedAscending
            }
        }.value
    }

    private static func subtitleFiles(for videoURL: URL, subtitleURLs: [URL]) -> [VideoSubtitleFile] {
        subtitleURLs
            .filter { VideoSubtitleFileSupport.matches(videoURL: videoURL, subtitleURL: $0) }
            .compactMap { VideoSubtitleFileSupport.subtitleFile(for: $0, videoURL: videoURL) }
            .sorted {
                $0.url.lastPathComponent.localizedStandardCompare($1.url.lastPathComponent) == .orderedAscending
            }
    }

    private static func loadMetadata(
        for url: URL,
        availability: VideoAvailability,
        size: Int64,
        modifiedAt: Date?,
        previousCache: CachedFileMetadata?
    ) async -> (duration: TimeInterval?, mediaInfo: VideoMediaInfo?) {
        guard availability.isPlayable else { return (nil, nil) }

        if let previousCache,
           previousCache.size == size,
           previousCache.modifiedAt == modifiedAt {
            return (previousCache.duration, previousCache.mediaInfo)
        }

        do {
            let asset = AVURLAsset(url: url)
            let duration = try await asset.load(.duration).seconds
            let mediaInfo = try await loadMediaInfo(from: asset)
            return (duration.isFinite ? duration : nil, mediaInfo)
        } catch {
            return (nil, nil)
        }
    }

    private static func loadMediaInfo(from asset: AVURLAsset) async throws -> VideoMediaInfo? {
        guard let track = try await asset.loadTracks(withMediaType: .video).first else {
            return nil
        }

        let naturalSize = try await track.load(.naturalSize)
        let preferredTransform = try await track.load(.preferredTransform)
        let displayedSize = naturalSize.applying(preferredTransform)
        let width = Int(abs(displayedSize.width).rounded())
        let height = Int(abs(displayedSize.height).rounded())
        let codec = try await track.load(.formatDescriptions)
            .first
            .map { CMFormatDescriptionGetMediaSubType($0).fourCharacterCodeString }

        return VideoMediaInfo(
            width: width > 0 ? width : nil,
            height: height > 0 ? height : nil,
            codec: codec
        )
    }
}

private extension FourCharCode {
    var fourCharacterCodeString: String {
        let bytes = [
            UInt8((self >> 24) & 0xff),
            UInt8((self >> 16) & 0xff),
            UInt8((self >> 8) & 0xff),
            UInt8(self & 0xff)
        ]

        let scalars = bytes.map { byte -> UnicodeScalar in
            guard byte >= 32 && byte <= 126 else { return "." }
            return UnicodeScalar(byte)
        }

        return String(String.UnicodeScalarView(scalars)).trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
