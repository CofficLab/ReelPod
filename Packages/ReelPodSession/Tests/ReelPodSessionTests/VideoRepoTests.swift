import Foundation
import SwiftData
import Testing
import ReelPodDomain
@testable import ReelPodSession

@MainActor
struct VideoRepoTests {
    @Test
    func incrementalScanReusesCachedMetadata() async throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let videoURL = root.appendingPathComponent("Intro.mp4")
        let modifiedAt = Date(timeIntervalSince1970: 1_750_000_000)

        FileManager.default.createFile(atPath: videoURL.path, contents: Data("video".utf8))
        try FileManager.default.setAttributes([.modificationDate: modifiedAt], ofItemAtPath: videoURL.path)

        let context = try makeContext()
        let entry = makeEntry(
            relativePath: "Intro.mp4",
            root: root,
            size: 5,
            modifiedAt: modifiedAt,
            duration: 123,
            mediaInfo: VideoMediaInfo(width: 1920, height: 1080, codec: "avc1")
        )
        context.insert(entry)
        try context.save()

        let snapshot = try await VideoRepo(context: context).scan(
            root: root,
            forceFullScan: false,
            metadata: VideoScanMetadata()
        )

        #expect(snapshot.items.map(\.title) == ["Intro"])
        #expect(snapshot.items.first?.duration == 123)
        #expect(snapshot.items.first?.mediaInfo == VideoMediaInfo(width: 1920, height: 1080, codec: "avc1"))
        #expect(snapshot.entries.map(\.relativePath) == ["Intro.mp4"])
    }

    @Test
    func forceFullScanIgnoresCachedMetadata() async throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let videoURL = root.appendingPathComponent("Broken.mp4")
        let modifiedAt = Date(timeIntervalSince1970: 1_750_000_100)

        FileManager.default.createFile(atPath: videoURL.path, contents: Data("bad".utf8))
        try FileManager.default.setAttributes([.modificationDate: modifiedAt], ofItemAtPath: videoURL.path)

        let context = try makeContext()
        let entry = makeEntry(
            relativePath: "Broken.mp4",
            root: root,
            size: 3,
            modifiedAt: modifiedAt,
            duration: 999,
            mediaInfo: VideoMediaInfo(width: 3840, height: 2160, codec: "hevc")
        )
        context.insert(entry)
        try context.save()

        let snapshot = try await VideoRepo(context: context).scan(
            root: root,
            forceFullScan: true,
            metadata: VideoScanMetadata()
        )

        #expect(snapshot.items.map(\.title) == ["Broken"])
        #expect(snapshot.items.first?.duration == nil)
        #expect(snapshot.items.first?.mediaInfo == nil)
        #expect(snapshot.entries.map(\.relativePath) == ["Broken.mp4"])
    }

    private func makeContext() throws -> ModelContext {
        let container = try ModelContainer(
            for: VideoEntry.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        return ModelContext(container)
    }

    private func makeEntry(
        relativePath: String,
        root: URL,
        size: Int64,
        modifiedAt: Date,
        duration: TimeInterval?,
        mediaInfo: VideoMediaInfo?
    ) -> VideoEntry {
        let title = URL(fileURLWithPath: relativePath).deletingPathExtension().lastPathComponent
        return VideoEntry(
            stableID: VideoModel.stableID(for: relativePath, size: size, modifiedAt: modifiedAt),
            repositoryPath: root.path,
            relativePath: relativePath,
            title: title,
            size: size,
            modifiedAt: modifiedAt,
            createdAt: nil,
            contentTypeIdentifier: nil,
            duration: duration,
            mediaWidth: mediaInfo?.width,
            mediaHeight: mediaInfo?.height,
            mediaCodec: mediaInfo?.codec,
            subtitlesData: nil,
            tags: [],
            ratingValue: nil,
            indexedAt: Date(),
            isFavorite: false,
            progress: 0
        )
    }

    private func temporaryDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("ReelPodVideoRepoTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
}
