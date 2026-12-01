import Foundation
import Testing
import SwiftData
import ReelPodDomain
@testable import ReelPodSession

@MainActor
struct VideoProgressRepoTests {
    @Test
    func keyUsesStandardizedFilePath() {
        let url = URL(filePath: "/tmp/ReelPod/Folder/../Clip.mp4")
        
        #expect(VideoProgressRepo.key(for: url) == "/tmp/ReelPod/Clip.mp4")
    }
    
    @Test
    func setAndGetProgress() throws {
        let container = try ModelContainer(for: VideoEntry.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = ModelContext(container)
        let repo = VideoProgressRepo(context: context)
        
        // 创建一个 VideoEntry
        let entry = VideoEntry(
            stableID: "test-id",
            repositoryPath: "/tmp/ReelPod",
            relativePath: "Clip.mp4",
            title: "Test Clip",
            size: 1024,
            modifiedAt: Date(),
            createdAt: nil,
            contentTypeIdentifier: "public.mpeg-4",
            duration: 120,
            mediaWidth: nil,
            mediaHeight: nil,
            mediaCodec: nil,
            subtitlesData: nil,
            tags: [],
            ratingValue: nil,
            indexedAt: Date(),
            isFavorite: false,
            progress: 0.0
        )
        context.insert(entry)
        try context.save()
        
        // 设置进度
        try repo.setProgress(0.5, for: URL(filePath: "/tmp/ReelPod/Clip.mp4"))
        
        // 获取进度
        let progress = try repo.progress(for: URL(filePath: "/tmp/ReelPod/Clip.mp4"))
        #expect(progress == 0.5)
    }
    
    @Test
    func setAndGetFavorite() throws {
        let container = try ModelContainer(for: VideoEntry.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = ModelContext(container)
        let repo = VideoProgressRepo(context: context)
        
        // 创建一个 VideoEntry
        let entry = VideoEntry(
            stableID: "test-id",
            repositoryPath: "/tmp/ReelPod",
            relativePath: "Clip.mp4",
            title: "Test Clip",
            size: 1024,
            modifiedAt: Date(),
            createdAt: nil,
            contentTypeIdentifier: "public.mpeg-4",
            duration: 120,
            mediaWidth: nil,
            mediaHeight: nil,
            mediaCodec: nil,
            subtitlesData: nil,
            tags: [],
            ratingValue: nil,
            indexedAt: Date(),
            isFavorite: false,
            progress: 0.0
        )
        context.insert(entry)
        try context.save()
        
        // 设置收藏状态
        try repo.setFavorite(true, for: URL(filePath: "/tmp/ReelPod/Clip.mp4"))
        
        // 获取收藏状态
        let isFavorite = try repo.isFavorite(URL(filePath: "/tmp/ReelPod/Clip.mp4"))
        #expect(isFavorite == true)
    }
    
    @Test
    func setAndGetTags() throws {
        let container = try ModelContainer(for: VideoEntry.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = ModelContext(container)
        let repo = VideoProgressRepo(context: context)
        
        // 创建一个 VideoEntry
        let entry = VideoEntry(
            stableID: "test-id",
            repositoryPath: "/tmp/ReelPod",
            relativePath: "Clip.mp4",
            title: "Test Clip",
            size: 1024,
            modifiedAt: Date(),
            createdAt: nil,
            contentTypeIdentifier: "public.mpeg-4",
            duration: 120,
            mediaWidth: nil,
            mediaHeight: nil,
            mediaCodec: nil,
            subtitlesData: nil,
            tags: [],
            ratingValue: nil,
            indexedAt: Date(),
            isFavorite: false,
            progress: 0.0
        )
        context.insert(entry)
        try context.save()
        
        // 设置标签
        try repo.setTags(["Course", "Important"], for: URL(filePath: "/tmp/ReelPod/Clip.mp4"))
        
        // 获取标签
        let tags = try repo.tags(for: URL(filePath: "/tmp/ReelPod/Clip.mp4"))
        #expect(tags == ["Course", "Important"])
    }
    
    @Test
    func setAndGetRating() throws {
        let container = try ModelContainer(for: VideoEntry.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = ModelContext(container)
        let repo = VideoProgressRepo(context: context)
        
        // 创建一个 VideoEntry
        let entry = VideoEntry(
            stableID: "test-id",
            repositoryPath: "/tmp/ReelPod",
            relativePath: "Clip.mp4",
            title: "Test Clip",
            size: 1024,
            modifiedAt: Date(),
            createdAt: nil,
            contentTypeIdentifier: "public.mpeg-4",
            duration: 120,
            mediaWidth: nil,
            mediaHeight: nil,
            mediaCodec: nil,
            subtitlesData: nil,
            tags: [],
            ratingValue: nil,
            indexedAt: Date(),
            isFavorite: false,
            progress: 0.0
        )
        context.insert(entry)
        try context.save()
        
        // 设置评分
        try repo.setRating(4, for: URL(filePath: "/tmp/ReelPod/Clip.mp4"))
        
        // 获取评分
        let rating = try repo.rating(for: URL(filePath: "/tmp/ReelPod/Clip.mp4"))
        #expect(rating == 4)
    }
    
    @Test
    func loadProgressMetadata() throws {
        let container = try ModelContainer(for: VideoEntry.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = ModelContext(container)
        let repo = VideoProgressRepo(context: context)
        
        // 创建多个 VideoEntry
        let entry1 = VideoEntry(
            stableID: "test-id-1",
            repositoryPath: "/tmp/ReelPod",
            relativePath: "Clip1.mp4",
            title: "Test Clip 1",
            size: 1024,
            modifiedAt: Date(),
            createdAt: nil,
            contentTypeIdentifier: "public.mpeg-4",
            duration: 120,
            mediaWidth: nil,
            mediaHeight: nil,
            mediaCodec: nil,
            subtitlesData: nil,
            tags: [],
            ratingValue: nil,
            indexedAt: Date(),
            isFavorite: false,
            progress: 0.5
        )
        context.insert(entry1)
        
        let entry2 = VideoEntry(
            stableID: "test-id-2",
            repositoryPath: "/tmp/ReelPod",
            relativePath: "Clip2.mp4",
            title: "Test Clip 2",
            size: 2048,
            modifiedAt: Date(),
            createdAt: nil,
            contentTypeIdentifier: "public.mpeg-4",
            duration: 240,
            mediaWidth: nil,
            mediaHeight: nil,
            mediaCodec: nil,
            subtitlesData: nil,
            tags: [],
            ratingValue: nil,
            indexedAt: Date(),
            isFavorite: false,
            progress: 0.75
        )
        context.insert(entry2)
        
        try context.save()
        
        // 加载所有进度元数据
        let progressMetadata = try repo.loadProgressMetadata()
        
        #expect(progressMetadata.count == 2)
        #expect(progressMetadata[VideoProgressRepo.key(for: entry1.url)] == 0.5)
        #expect(progressMetadata[VideoProgressRepo.key(for: entry2.url)] == 0.75)
    }
    
    @Test
    func loadFavoriteKeys() throws {
        let container = try ModelContainer(for: VideoEntry.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = ModelContext(container)
        let repo = VideoProgressRepo(context: context)
        
        // 创建多个 VideoEntry
        let entry1 = VideoEntry(
            stableID: "test-id-1",
            repositoryPath: "/tmp/ReelPod",
            relativePath: "Clip1.mp4",
            title: "Test Clip 1",
            size: 1024,
            modifiedAt: Date(),
            createdAt: nil,
            contentTypeIdentifier: "public.mpeg-4",
            duration: 120,
            mediaWidth: nil,
            mediaHeight: nil,
            mediaCodec: nil,
            subtitlesData: nil,
            tags: [],
            ratingValue: nil,
            indexedAt: Date(),
            isFavorite: true,
            progress: 0.0
        )
        context.insert(entry1)
        
        let entry2 = VideoEntry(
            stableID: "test-id-2",
            repositoryPath: "/tmp/ReelPod",
            relativePath: "Clip2.mp4",
            title: "Test Clip 2",
            size: 2048,
            modifiedAt: Date(),
            createdAt: nil,
            contentTypeIdentifier: "public.mpeg-4",
            duration: 240,
            mediaWidth: nil,
            mediaHeight: nil,
            mediaCodec: nil,
            subtitlesData: nil,
            tags: [],
            ratingValue: nil,
            indexedAt: Date(),
            isFavorite: false,
            progress: 0.0
        )
        context.insert(entry2)
        
        try context.save()
        
        // 加载所有收藏键
        let favoriteKeys = try repo.loadFavoriteKeys()
        
        #expect(favoriteKeys.count == 1)
        #expect(favoriteKeys.contains(VideoProgressRepo.key(for: entry1.url)))
    }
    
    @Test
    func tagNormalizationSplitsTrimsAndDeduplicatesTags() {
        let tags = VideoTagSupport.normalizedTags(from: " Course, Important，course\nFamily ;  ")
        
        #expect(tags == ["Course", "Important", "Family"])
    }
    
    @Test
    func videoRatingRejectsValuesOutsideAllowedRange() {
        #expect(VideoRating(0) == nil)
        #expect(VideoRating(6) == nil)
        #expect(VideoRating(5)?.title == "5 stars")
    }
}
