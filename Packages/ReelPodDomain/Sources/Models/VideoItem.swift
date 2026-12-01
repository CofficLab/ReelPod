import Foundation

public struct VideoItem: Identifiable, Hashable, Sendable {
    public let url: URL
    public let title: String
    public let size: Int64
    public let modifiedAt: Date?
    public let duration: TimeInterval?
    public let mediaInfo: VideoMediaInfo?
    public let subtitles: [VideoSubtitleFile]
    public let tags: [String]
    public let rating: VideoRating?
    public let availability: VideoAvailability
    public let progress: VideoPlaybackProgress
    public let isFavorite: Bool

    public var id: URL { url }

    public var subtitle: String {
        var parts = [Self.formatBytes(size)]
        if let duration {
            parts.append(Self.formatDuration(duration))
        }
        if let modifiedAt {
            parts.append(modifiedAt.formatted(date: .abbreviated, time: .shortened))
        }
        if !tags.isEmpty {
            parts.append(tags.prefix(3).joined(separator: ", "))
        }
        if let rating {
            parts.append(rating.title)
        }
        if availability != .available {
            parts.append(availability.title)
        } else if let statusTitle = progress.statusTitle {
            parts.append(statusTitle)
        }
        return parts.joined(separator: " • ")
    }

    public var isPlayable: Bool {
        availability.isPlayable
    }

    public var relativePathTitle: String {
        url.deletingLastPathComponent().lastPathComponent
    }

    public var fileExtension: String {
        url.pathExtension.uppercased()
    }

    public var formattedSize: String {
        Self.formatBytes(size)
    }

    public var formattedDuration: String {
        guard let duration else { return String(localized: "Unknown", bundle: .module) }
        return Self.formatDuration(duration)
    }

    public init(
        url: URL,
        title: String,
        size: Int64,
        modifiedAt: Date?,
        duration: TimeInterval?,
        mediaInfo: VideoMediaInfo?,
        subtitles: [VideoSubtitleFile],
        tags: [String],
        rating: VideoRating?,
        availability: VideoAvailability,
        progress: VideoPlaybackProgress,
        isFavorite: Bool
    ) {
        self.url = url
        self.title = title
        self.size = size
        self.modifiedAt = modifiedAt
        self.duration = duration
        self.mediaInfo = mediaInfo
        self.subtitles = subtitles
        self.tags = tags
        self.rating = rating
        self.availability = availability
        self.progress = progress
        self.isFavorite = isFavorite
    }
    
    // 从 VideoEntry 构建 VideoItem（用于数据库查询结果）
    public init(
        model stableID: String,
        url: URL,
        title: String,
        size: Int64,
        mediaInfo: VideoMediaInfo?,
        subtitles: [VideoSubtitleFile],
        tags: [String],
        rating: VideoRating?,
        availability: VideoAvailability,
        progress: VideoPlaybackProgress,
        isFavorite: Bool
    ) {
        self.url = url
        self.title = title
        self.size = size
        self.modifiedAt = nil
        self.duration = nil
        self.mediaInfo = mediaInfo
        self.subtitles = subtitles
        self.tags = tags
        self.rating = rating
        self.availability = availability
        self.progress = progress
        self.isFavorite = isFavorite
    }

    public func replacingAvailability(_ availability: VideoAvailability) -> VideoItem {
        VideoItem(
            url: url,
            title: title,
            size: size,
            modifiedAt: modifiedAt,
            duration: duration,
            mediaInfo: mediaInfo,
            subtitles: subtitles,
            tags: tags,
            rating: rating,
            availability: availability,
            progress: progress,
            isFavorite: isFavorite
        )
    }

    public func replacingProgress(_ progress: VideoPlaybackProgress) -> VideoItem {
        VideoItem(
            url: url,
            title: title,
            size: size,
            modifiedAt: modifiedAt,
            duration: duration,
            mediaInfo: mediaInfo,
            subtitles: subtitles,
            tags: tags,
            rating: rating,
            availability: availability,
            progress: progress,
            isFavorite: isFavorite
        )
    }

    public func replacingFavorite(_ isFavorite: Bool) -> VideoItem {
        VideoItem(
            url: url,
            title: title,
            size: size,
            modifiedAt: modifiedAt,
            duration: duration,
            mediaInfo: mediaInfo,
            subtitles: subtitles,
            tags: tags,
            rating: rating,
            availability: availability,
            progress: progress,
            isFavorite: isFavorite
        )
    }

    public func replacingTags(_ tags: [String]) -> VideoItem {
        VideoItem(
            url: url,
            title: title,
            size: size,
            modifiedAt: modifiedAt,
            duration: duration,
            mediaInfo: mediaInfo,
            subtitles: subtitles,
            tags: tags,
            rating: rating,
            availability: availability,
            progress: progress,
            isFavorite: isFavorite
        )
    }

    public func replacingRating(_ rating: VideoRating?) -> VideoItem {
        VideoItem(
            url: url,
            title: title,
            size: size,
            modifiedAt: modifiedAt,
            duration: duration,
            mediaInfo: mediaInfo,
            subtitles: subtitles,
            tags: tags,
            rating: rating,
            availability: availability,
            progress: progress,
            isFavorite: isFavorite
        )
    }

    private static func formatBytes(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }

    private static func formatDuration(_ seconds: TimeInterval) -> String {
        guard seconds.isFinite else { return String(localized: "Unknown", bundle: .module) }
        let total = max(Int(seconds), 0)
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let remainingSeconds = total % 60

        if hours > 0 {
            return "\(hours):\(String(format: "%02d", minutes)):\(String(format: "%02d", remainingSeconds))"
        }

        return "\(minutes):\(String(format: "%02d", remainingSeconds))"
    }
}

public struct VideoFolderSummary: Identifiable, Hashable, Sendable {
    public let url: URL
    public let title: String
    public let videoCount: Int
    public let totalSize: Int64

    public var id: URL { url }

    public var subtitle: String {
        let videoLabel = videoCount == 1
            ? String(localized: "1 video", bundle: .module)
            : String(format: String(localized: "%d videos", bundle: .module), videoCount)
        return "\(videoLabel) • \(formattedTotalSize)"
    }

    public var formattedTotalSize: String {
        ByteCountFormatter.string(fromByteCount: totalSize, countStyle: .file)
    }

    public init(url: URL, title: String, videoCount: Int, totalSize: Int64) {
        self.url = url
        self.title = title
        self.videoCount = videoCount
        self.totalSize = totalSize
    }
}
