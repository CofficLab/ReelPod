import Foundation
import SwiftData
import UniformTypeIdentifiers

@Model
public final class VideoEntry {
    public var stableID: String = ""
    public var repositoryPath: String = ""
    public var relativePath: String = ""
    public var title: String = ""
    public var size: Int64 = 0
    public var modifiedAt: Date?
    public var createdAt: Date?
    public var contentTypeIdentifier: String?
    public var duration: TimeInterval?
    
    // VideoMediaInfo 扁平化
    public var mediaWidth: Int?
    public var mediaHeight: Int?
    public var mediaCodec: String?
    
    // VideoSubtitleFile 数组存为 JSON Data
    public var subtitlesData: Data?
    
    public var tags: [String] = []
    public var ratingValue: Int?
    
    public var indexedAt: Date = Date()
    public var isFavorite: Bool = false
    public var progress: Double = 0.0
    
    public var id: String { stableID }
    
    public init(
        stableID: String,
        repositoryPath: String,
        relativePath: String,
        title: String,
        size: Int64,
        modifiedAt: Date?,
        createdAt: Date?,
        contentTypeIdentifier: String?,
        duration: TimeInterval?,
        mediaWidth: Int?,
        mediaHeight: Int?,
        mediaCodec: String?,
        subtitlesData: Data?,
        tags: [String],
        ratingValue: Int?,
        indexedAt: Date,
        isFavorite: Bool,
        progress: Double
    ) {
        self.stableID = stableID
        self.repositoryPath = repositoryPath
        self.relativePath = relativePath
        self.title = title
        self.size = size
        self.modifiedAt = modifiedAt
        self.createdAt = createdAt
        self.contentTypeIdentifier = contentTypeIdentifier
        self.duration = duration
        self.mediaWidth = mediaWidth
        self.mediaHeight = mediaHeight
        self.mediaCodec = mediaCodec
        self.subtitlesData = subtitlesData
        self.tags = tags
        self.ratingValue = ratingValue
        self.indexedAt = indexedAt
        self.isFavorite = isFavorite
        self.progress = progress
    }
    
    // 计算属性：URL
    public var url: URL {
        let repositoryURL = URL(fileURLWithPath: repositoryPath, isDirectory: true)
        return repositoryURL.appendingPathComponent(relativePath)
    }
    
    // 计算属性：VideoMediaInfo
    public var mediaInfo: VideoMediaInfo? {
        guard mediaWidth != nil || mediaHeight != nil || mediaCodec != nil else {
            return nil
        }
        return VideoMediaInfo(width: mediaWidth, height: mediaHeight, codec: mediaCodec)
    }
    
    // 计算属性：subtitles
    public var subtitles: [VideoSubtitleFile] {
        guard let data = subtitlesData else { return [] }
        return (try? JSONDecoder().decode([VideoSubtitleFile].self, from: data)) ?? []
    }
    
    // 计算属性：rating
    public var rating: VideoRating? {
        guard let value = ratingValue else { return nil }
        return VideoRating(value)
    }
    
    // 从 VideoItem 创建 VideoEntry（便利初始化方法）
    public convenience init(item: VideoItem, repositoryURL: URL) {
        let relativePath = VideoModel.relativePath(for: item.url, repositoryURL: repositoryURL)
        let stableID = VideoModel.stableID(for: relativePath, size: item.size, modifiedAt: item.modifiedAt)
        
        let subtitlesData = try? JSONEncoder().encode(item.subtitles)
        
        self.init(
            stableID: stableID,
            repositoryPath: repositoryURL.path,
            relativePath: relativePath,
            title: item.title,
            size: item.size,
            modifiedAt: item.modifiedAt,
            createdAt: nil,
            contentTypeIdentifier: UTType(filenameExtension: item.url.pathExtension)?.identifier,
            duration: item.duration,
            mediaWidth: item.mediaInfo?.width,
            mediaHeight: item.mediaInfo?.height,
            mediaCodec: item.mediaInfo?.codec,
            subtitlesData: subtitlesData,
            tags: item.tags,
            ratingValue: item.rating?.value,
            indexedAt: Date(),
            isFavorite: item.isFavorite,
            progress: item.progress.fraction
        )
    }
    
    // 从 VideoItem 创建 VideoEntry（静态方法，保留兼容性）
    public static func from(
        item: VideoItem,
        repositoryURL: URL,
        createdAt: Date? = nil
    ) -> VideoEntry {
        let entry = VideoEntry(item: item, repositoryURL: repositoryURL)
        entry.createdAt = createdAt
        return entry
    }
    
    // 转换为 VideoItem（UI 模型）
    public func toVideoItem(
        availability: VideoAvailability,
        progress: VideoPlaybackProgress
    ) -> VideoItem {
        VideoItem(
            model: stableID,
            url: url,
            title: title,
            size: size,
            mediaInfo: mediaInfo,
            subtitles: subtitles,
            tags: tags,
            rating: rating,
            availability: availability,
            progress: progress,
            isFavorite: isFavorite
        )
    }
}

// 保留 VideoModel 作为辅助工具（用于生成 stableID 和 relativePath）
public enum VideoModel {
    public static func stableID(for relativePath: String, size: Int64, modifiedAt: Date?) -> String {
        let modifiedPart = modifiedAt.map { "\(Int($0.timeIntervalSince1970.rounded()))" } ?? "unknown"
        return "video:path:\(relativePath)|size:\(size)|modified:\(modifiedPart)"
    }
    
    public static func relativePath(for url: URL, repositoryURL: URL) -> String {
        let standardizedURL = url.standardizedFileURL
        let standardizedRoot = repositoryURL.standardizedFileURL
        let rootPath = standardizedRoot.path.hasSuffix("/") ? standardizedRoot.path : "\(standardizedRoot.path)/"
        let path = standardizedURL.path
        
        guard path.hasPrefix(rootPath) else {
            return standardizedURL.lastPathComponent
        }
        
        return String(path.dropFirst(rootPath.count))
    }
}
