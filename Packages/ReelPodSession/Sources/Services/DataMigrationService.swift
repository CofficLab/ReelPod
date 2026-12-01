import Foundation
import SwiftData
import ReelPodDomain

/// 旧版 VideoModel 结构（用于解码旧数据）
private struct LegacyVideoModel: Codable {
    let stableID: String
    let relativePath: String
    let title: String
    let size: Int64
    let modifiedAt: Date?
    let createdAt: Date?
    let contentTypeIdentifier: String?
    let duration: TimeInterval?
    let mediaInfo: LegacyMediaInfo?
    let tags: [String]
    let ratingValue: Int?
}

private struct LegacyMediaInfo: Codable {
    let width: Int?
    let height: Int?
    let codec: String?
}

/// 数据迁移服务：从 UserDefaults 迁移到 SwiftData
@MainActor
public final class DataMigrationService {
    private let context: ModelContext
    private let userDefaults: UserDefaults
    
    private static let migrationVersionKey = "ReelPod.DataMigration.Version"
    private static let currentMigrationVersion = 1
    
    public init(context: ModelContext, userDefaults: UserDefaults = .standard) {
        self.context = context
        self.userDefaults = userDefaults
    }
    
    /// 执行数据迁移（如果尚未迁移）
    public func performMigrationIfNeeded() throws {
        let lastMigrationVersion = userDefaults.integer(forKey: Self.migrationVersionKey)
        
        guard lastMigrationVersion < Self.currentMigrationVersion else {
            return // 已经迁移到最新版本
        }
        
        // 执行迁移
        try migrateVideoIndexCache()
        
        // 标记迁移完成
        userDefaults.set(Self.currentMigrationVersion, forKey: Self.migrationVersionKey)
    }
    
    /// 迁移视频索引缓存
    private func migrateVideoIndexCache() throws {
        let storageKey = "ReelPod.VideoIndexCache.v1"
        
        guard let data = userDefaults.data(forKey: storageKey),
              !data.isEmpty else {
            return // 没有旧数据需要迁移
        }
        
        let decoder = JSONDecoder()
        guard let oldModels = try? decoder.decode([LegacyVideoModel].self, from: data) else {
            return // 解码失败，跳过
        }
        
        // 将旧的 VideoModel 转换为新的 VideoEntry
        for oldModel in oldModels {
            // 创建新的 VideoEntry
            let entry = VideoEntry(
                stableID: oldModel.stableID,
                repositoryPath: "", // 旧数据中没有存储 repositoryPath
                relativePath: oldModel.relativePath,
                title: oldModel.title,
                size: oldModel.size,
                modifiedAt: oldModel.modifiedAt,
                createdAt: oldModel.createdAt,
                contentTypeIdentifier: oldModel.contentTypeIdentifier,
                duration: oldModel.duration,
                mediaWidth: oldModel.mediaInfo?.width,
                mediaHeight: oldModel.mediaInfo?.height,
                mediaCodec: oldModel.mediaInfo?.codec,
                subtitlesData: nil, // 旧数据中没有存储字幕
                tags: oldModel.tags,
                ratingValue: oldModel.ratingValue,
                indexedAt: Date(),
                isFavorite: false, // 旧数据中没有存储收藏状态
                progress: 0.0 // 旧数据中没有存储播放进度
            )
            
            context.insert(entry)
        }
        
        try context.save()
        
        // 清除旧的缓存数据
        userDefaults.removeObject(forKey: storageKey)
    }
}
