import Foundation
import Testing
import ReelPodDomain
@testable import ReelPodSession

@testable import ReelPodSession

struct FileSystemProviderTests {
    @Test
    func defaultProviderCreatesMovesAndRemovesItems() throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let provider = DefaultFileSystemProvider()
        let folderURL = root.appendingPathComponent("Folder", isDirectory: true)
        let sourceURL = root.appendingPathComponent("Source.mp4")
        let destinationURL = folderURL.appendingPathComponent("Destination.mp4")

        try provider.createDirectory(at: folderURL, withIntermediateDirectories: false)
        FileManager.default.createFile(atPath: sourceURL.path, contents: Data("video".utf8))
        try provider.moveItem(at: sourceURL, to: destinationURL)

        #expect(provider.fileExists(at: folderURL))
        #expect(!provider.fileExists(at: sourceURL))
        #expect(provider.fileExists(at: destinationURL))

        try provider.removeItem(at: destinationURL)

        #expect(!provider.fileExists(at: destinationURL))
    }

    @Test
    @MainActor
    func storageAndPlayerProvidersExposeProtocolBoundaries() {
        let storageProvider: any RepositoryStorageProviding = StorageProvider()
        let playerProvider: any PlayerStateProviding = PlayerProvider()

        #expect(storageProvider.health(for: nil) == .unavailable)
        #expect(playerProvider.duration == 0)
        #expect(!playerProvider.didFinishPlayback)
    }

    @Test
    func thumbnailCacheExposesProtocolBoundary() async {
        let thumbnailProvider: any VideoThumbnailProviding = VideoThumbnailCache.shared

        await thumbnailProvider.clear()
    }

    private func temporaryDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("ReelPodFileSystemProviderTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
}
