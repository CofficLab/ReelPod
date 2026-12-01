import ReelPodDomain
import Foundation
import SwiftData

struct VideoLibrarySnapshot: Equatable {
    let items: [VideoItem]
    let entries: [VideoEntry]
}

@MainActor
struct VideoRepo {
    private let scanner: VideoRepositoryScanner
    private let context: ModelContext

    init(
        scanner: VideoRepositoryScanner = VideoRepositoryScanner(),
        context: ModelContext
    ) {
        self.scanner = scanner
        self.context = context
    }

    func scan(
        root: URL,
        forceFullScan: Bool,
        metadata: VideoScanMetadata
    ) async throws -> VideoLibrarySnapshot {
        // 从数据库加载之前的 VideoEntry，转换为轻量级 Sendable 结构体
        let previousEntries: [VideoEntry] = forceFullScan ? [] : try loadEntries()
        let cachedFiles = previousEntries.map { CachedFileMetadata.from($0) }

        let items: [VideoItem]

        if cachedFiles.isEmpty {
            items = try await scanner.scan(
                root: root,
                metadata: metadata
            )
        } else {
            items = try await scanner.scanIncremental(
                root: root,
                cachedFiles: cachedFiles,
                metadata: metadata
            )
        }

        // 将 VideoItem 转换为 VideoEntry 并保存到数据库
        let entries = try saveEntries(items: items, repositoryURL: root)
        
        return VideoLibrarySnapshot(items: items, entries: entries)
    }

    func loadEntries() throws -> [VideoEntry] {
        let descriptor = FetchDescriptor<VideoEntry>(
            sortBy: [SortDescriptor(\.title)]
        )
        return try context.fetch(descriptor)
    }

    func saveEntries(items: [VideoItem], repositoryURL: URL) throws -> [VideoEntry] {
        // 先删除所有旧条目
        try context.delete(model: VideoEntry.self)
        
        // 创建新条目
        let entries = items.map { VideoEntry(item: $0, repositoryURL: repositoryURL) }
        for entry in entries {
            context.insert(entry)
        }
        
        try context.save()
        return entries
    }

    func clearEntries() throws {
        try context.delete(model: VideoEntry.self)
        try context.save()
    }
}
