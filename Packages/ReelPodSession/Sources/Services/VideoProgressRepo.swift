import ReelPodDomain
import Foundation
import SwiftData

/// VideoProgressRepo - 使用 SwiftData 存储视频播放进度、收藏、标签、评分等数据
@MainActor
struct VideoProgressRepo {
    private let context: ModelContext
    
    public init(context: ModelContext) {
        self.context = context
    }
    
    // MARK: - Static key generation methods (used by scanner)
    
    nonisolated static func key(for url: URL) -> String {
        url.standardizedFileURL.path
    }
    
    public nonisolated static func identityKey(for item: VideoItem) -> String {
        identityKey(size: item.size, duration: item.duration, modifiedAt: item.modifiedAt)
    }
    
    public nonisolated static func identityKey(size: Int64, duration: TimeInterval?, modifiedAt: Date?) -> String {
        let durationPart: String
        if let duration, duration.isFinite {
            durationPart = "duration:\(Int((duration * 1000).rounded()))"
        } else if let modifiedAt {
            durationPart = "modified:\(Int(modifiedAt.timeIntervalSince1970.rounded()))"
        } else {
            durationPart = "unknown"
        }
        
        return "size:\(size)|\(durationPart)"
    }
    
    // MARK: - Entry lookup
    
    /// 条目以 `repositoryPath` + `relativePath` 存储，而调用方用绝对 URL 查询。
    /// SwiftData 的 #Predicate 无法在数据库里拼接这两个字段，所以取出后在内存中比对。
    private func entry(for url: URL) throws -> VideoEntry? {
        let targetPath = url.standardizedFileURL.path
        let entries = try context.fetch(FetchDescriptor<VideoEntry>())
        return entries.first { $0.url.standardizedFileURL.path == targetPath }
    }
    
    // MARK: - Progress operations (stored in VideoEntry)
    
    func progress(for url: URL) throws -> Double {
        guard let entry = try entry(for: url) else {
            return 0.0
        }
        
        return entry.progress
    }
    
    func setProgress(_ progress: Double, for url: URL) throws {
        guard let entry = try entry(for: url) else {
            return
        }
        
        entry.progress = progress
        try context.save()
    }
    
    // MARK: - Favorite operations (stored in VideoEntry)
    
    func isFavorite(_ url: URL) throws -> Bool {
        guard let entry = try entry(for: url) else {
            return false
        }
        
        return entry.isFavorite
    }
    
    func setFavorite(_ isFavorite: Bool, for url: URL) throws {
        guard let entry = try entry(for: url) else {
            return
        }
        
        entry.isFavorite = isFavorite
        try context.save()
    }
    
    // MARK: - Rating operations (stored in VideoEntry)
    
    func rating(for url: URL) throws -> Int? {
        guard let entry = try entry(for: url) else {
            return nil
        }
        
        return entry.ratingValue
    }
    
    func setRating(_ ratingValue: Int?, for url: URL) throws {
        guard let entry = try entry(for: url) else {
            return
        }
        
        entry.ratingValue = ratingValue
        try context.save()
    }
    
    // MARK: - Tags operations (stored in VideoEntry)
    
    func tags(for url: URL) throws -> [String] {
        guard let entry = try entry(for: url) else {
            return []
        }
        
        return entry.tags
    }
    
    func setTags(_ tags: [String], for url: URL) throws {
        guard let entry = try entry(for: url) else {
            return
        }
        
        entry.tags = tags
        try context.save()
    }
    
    // MARK: - Bulk operations for scanner metadata
    
    func loadProgressMetadata() throws -> [String: Double] {
        let entries = try context.fetch(FetchDescriptor<VideoEntry>())
        
        var progressByKey: [String: Double] = [:]
        for entry in entries {
            if entry.progress > 0 {
                progressByKey[Self.key(for: entry.url)] = entry.progress
            }
        }
        
        return progressByKey
    }
    
    func loadFavoriteKeys() throws -> Set<String> {
        let descriptor = FetchDescriptor<VideoEntry>(
            predicate: #Predicate<VideoEntry> { entry in
                entry.isFavorite == true
            }
        )
        
        let entries = try context.fetch(descriptor)
        return Set(entries.map { Self.key(for: $0.url) })
    }
    
    func loadTagsMetadata() throws -> [String: [String]] {
        let entries = try context.fetch(FetchDescriptor<VideoEntry>())
        
        var tagsByKey: [String: [String]] = [:]
        for entry in entries {
            if !entry.tags.isEmpty {
                tagsByKey[Self.key(for: entry.url)] = entry.tags
            }
        }
        
        return tagsByKey
    }
    
    func loadRatingsMetadata() throws -> [String: VideoRating] {
        let entries = try context.fetch(FetchDescriptor<VideoEntry>())
        
        var ratingsByKey: [String: VideoRating] = [:]
        for entry in entries {
            if let ratingValue = entry.ratingValue,
               let rating = VideoRating(ratingValue) {
                ratingsByKey[Self.key(for: entry.url)] = rating
            }
        }
        
        return ratingsByKey
    }
}

/// VideoSubtitleSelectionRepo - 仍然使用 UserDefaults 存储字幕选择（轻量级数据）
public struct VideoSubtitleSelectionRepo {
    private static let storageKey = "ReelPod.SubtitleSelections.v1"

    private let userDefaults: UserDefaults
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    public init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
    }

    public func loadAll() -> [String: String] {
        guard let data = userDefaults.data(forKey: Self.storageKey) else {
            return [:]
        }

        return (try? decoder.decode([String: String].self, from: data)) ?? [:]
    }

    public func selectedSubtitleURL(for videoURL: URL) -> URL? {
        guard let value = loadAll()[VideoProgressRepo.key(for: videoURL)] else {
            return nil
        }

        return URL(fileURLWithPath: value)
    }

    public func setSelectedSubtitleURL(_ subtitleURL: URL?, for videoURL: URL) {
        var selections = loadAll()
        let key = VideoProgressRepo.key(for: videoURL)

        if let subtitleURL {
            selections[key] = subtitleURL.standardizedFileURL.path
        } else {
            selections.removeValue(forKey: key)
        }

        saveAll(selections)
    }

    public func clearAll() {
        userDefaults.removeObject(forKey: Self.storageKey)
    }

    private func saveAll(_ selections: [String: String]) {
        guard let data = try? encoder.encode(selections) else { return }
        userDefaults.set(data, forKey: Self.storageKey)
    }
}
