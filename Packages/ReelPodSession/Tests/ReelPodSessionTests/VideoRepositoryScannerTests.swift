import Foundation
import Testing
import ReelPodDomain
@testable import ReelPodSession

struct VideoRepositoryScannerTests {
    @Test
    func scanFiltersUnsupportedHiddenAndPackageFiles() async throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }

        let videoURL = root.appendingPathComponent("Lesson.MP4")
        let textURL = root.appendingPathComponent("Notes.txt")
        let hiddenURL = root.appendingPathComponent(".Hidden.mov")
        let packageURL = root.appendingPathComponent("Bundle.app", isDirectory: true)
        let packageVideoURL = packageURL.appendingPathComponent("Nested.mp4")

        try FileManager.default.createDirectory(at: packageURL, withIntermediateDirectories: true)
        FileManager.default.createFile(atPath: videoURL.path, contents: Data("video".utf8))
        FileManager.default.createFile(atPath: textURL.path, contents: Data("notes".utf8))
        FileManager.default.createFile(atPath: hiddenURL.path, contents: Data("hidden".utf8))
        FileManager.default.createFile(atPath: packageVideoURL.path, contents: Data("nested".utf8))

        let items = try await VideoRepositoryScanner().scan(root: root)

        #expect(items.map(\.url.lastPathComponent) == ["Lesson.MP4"])
        #expect(items.first?.title == "Lesson")
        #expect(items.first?.size == 5)
    }

    @Test
    func scanAttachesSavedProgressByStableURLKey() async throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }

        let videoURL = root.appendingPathComponent("Course.mp4")
        FileManager.default.createFile(atPath: videoURL.path, contents: Data("video".utf8))

        let progress = VideoPlaybackProgress(
            position: 12,
            duration: 60,
            playCount: 2,
            lastPlayedAt: Date(timeIntervalSince1970: 2000),
            completedAt: nil
        )

        let items = try await VideoRepositoryScanner().scan(
            root: root,
            metadata: VideoScanMetadata(progressByKey: [VideoProgressRepo.key(for: videoURL): progress.fraction])
        )

        // The fake file has no metadata, so the scanner can only persist the
        // fact that progress exists (play count bumped, last-played recorded).
        #expect(items.first?.progress.playCount == 1)
        #expect(items.first?.progress.lastPlayedAt != nil)
    }

    @Test
    func scanFallsBackToContentIdentityProgressForMovedOrRenamedFiles() async throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }

        let folderURL = root.appendingPathComponent("Moved", isDirectory: true)
        let movedURL = folderURL.appendingPathComponent("Renamed.mp4")
        let modifiedAt = Date(timeIntervalSince1970: 3000)
        try FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true)
        FileManager.default.createFile(atPath: movedURL.path, contents: Data("video".utf8))
        try FileManager.default.setAttributes([.modificationDate: modifiedAt], ofItemAtPath: movedURL.path)

        let progress = VideoPlaybackProgress(
            position: 15,
            duration: 50,
            playCount: 1,
            lastPlayedAt: Date(timeIntervalSince1970: 4000),
            completedAt: nil
        )
        let identityKey = VideoProgressRepo.identityKey(
            size: 5,
            duration: nil,
            modifiedAt: modifiedAt
        )

        let items = try await VideoRepositoryScanner().scan(
            root: root,
            metadata: VideoScanMetadata(progressByIdentityKey: [identityKey: progress.fraction])
        )

        #expect(items.first.map { VideoProgressRepo.key(for: $0.url) } == VideoProgressRepo.key(for: movedURL))
        #expect(items.first?.progress.playCount == 1)
        #expect(items.first?.progress.lastPlayedAt != nil)
    }

    @Test
    func scanAttachesFavoriteStateByStableURLKey() async throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }

        let favoriteURL = root.appendingPathComponent("Favorite.mp4")
        let regularURL = root.appendingPathComponent("Regular.mov")
        FileManager.default.createFile(atPath: favoriteURL.path, contents: Data("favorite".utf8))
        FileManager.default.createFile(atPath: regularURL.path, contents: Data("regular".utf8))

        let items = try await VideoRepositoryScanner().scan(
            root: root,
            metadata: VideoScanMetadata(favoriteKeys: [VideoProgressRepo.key(for: favoriteURL)])
        )

        #expect(items.first { VideoProgressRepo.key(for: $0.url) == VideoProgressRepo.key(for: favoriteURL) }?.isFavorite == true)
        #expect(items.first { VideoProgressRepo.key(for: $0.url) == VideoProgressRepo.key(for: regularURL) }?.isFavorite == false)
    }

    @Test
    func scanAttachesTagsByStableURLKey() async throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }

        let videoURL = root.appendingPathComponent("Tagged.mp4")
        FileManager.default.createFile(atPath: videoURL.path, contents: Data("tagged".utf8))

        let items = try await VideoRepositoryScanner().scan(
            root: root,
            metadata: VideoScanMetadata(tagsByKey: [VideoProgressRepo.key(for: videoURL): ["Course", "Important"]])
        )

        #expect(items.first?.tags == ["Course", "Important"])
    }

    @Test
    func scanAttachesRatingByStableURLKey() async throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }

        let videoURL = root.appendingPathComponent("Rated.mp4")
        let rating = try #require(VideoRating(5))
        FileManager.default.createFile(atPath: videoURL.path, contents: Data("rated".utf8))

        let items = try await VideoRepositoryScanner().scan(
            root: root,
            metadata: VideoScanMetadata(ratingsByKey: [VideoProgressRepo.key(for: videoURL): rating])
        )

        #expect(items.first?.rating == rating)
    }

    @Test
    func incrementalScanReusesCachedMetadataForUnchangedFiles() async throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }

        let videoURL = root.appendingPathComponent("Cached.mp4")
        let modifiedAt = Date(timeIntervalSince1970: 5000)
        FileManager.default.createFile(atPath: videoURL.path, contents: Data("video".utf8))
        try FileManager.default.setAttributes([.modificationDate: modifiedAt], ofItemAtPath: videoURL.path)

        let cachedFile = CachedFileMetadata(
            relativePath: "Cached.mp4",
            size: 5,
            modifiedAt: modifiedAt,
            duration: 123,
            mediaInfo: VideoMediaInfo(width: 1920, height: 1080, codec: "avc1")
        )

        let items = try await VideoRepositoryScanner().scanIncremental(
            root: root,
            cachedFiles: [cachedFile]
        )

        #expect(items.first?.duration == 123)
        #expect(items.first?.mediaInfo == VideoMediaInfo(width: 1920, height: 1080, codec: "avc1"))
    }

    @Test
    func incrementalScanReloadsMetadataWhenFileChanges() async throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }

        let videoURL = root.appendingPathComponent("Changed.mp4")
        let oldModifiedAt = Date(timeIntervalSince1970: 5000)
        let newModifiedAt = Date(timeIntervalSince1970: 6000)
        FileManager.default.createFile(atPath: videoURL.path, contents: Data("changed video".utf8))
        try FileManager.default.setAttributes([.modificationDate: newModifiedAt], ofItemAtPath: videoURL.path)

        let cachedFile = CachedFileMetadata(
            relativePath: "Changed.mp4",
            size: 13,
            modifiedAt: oldModifiedAt,
            duration: 123,
            mediaInfo: VideoMediaInfo(width: 1920, height: 1080, codec: "avc1")
        )

        let items = try await VideoRepositoryScanner().scanIncremental(
            root: root,
            cachedFiles: [cachedFile]
        )

        #expect(items.first?.duration == nil)
        #expect(items.first?.mediaInfo == nil)
    }

    @Test
    func scanIncludesVideosFromRegularSubfolders() async throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }

        let folderURL = root.appendingPathComponent("Course", isDirectory: true)
        let nestedVideoURL = folderURL.appendingPathComponent("Intro.mov")

        try FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true)
        FileManager.default.createFile(atPath: nestedVideoURL.path, contents: Data("intro".utf8))

        let items = try await VideoRepositoryScanner().scan(root: root)

        #expect(items.map(\.url.lastPathComponent) == ["Intro.mov"])
        #expect(items.first?.title == "Intro")
    }

    @Test
    func scanAttachesSidecarSubtitleFilesToMatchingVideo() async throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }

        let videoURL = root.appendingPathComponent("Course.mp4")
        let defaultSubtitleURL = root.appendingPathComponent("Course.srt")
        let englishSubtitleURL = root.appendingPathComponent("Course.en.vtt")
        let unrelatedSubtitleURL = root.appendingPathComponent("Other.srt")

        FileManager.default.createFile(atPath: videoURL.path, contents: Data("video".utf8))
        FileManager.default.createFile(atPath: defaultSubtitleURL.path, contents: Data("sub".utf8))
        FileManager.default.createFile(atPath: englishSubtitleURL.path, contents: Data("webvtt".utf8))
        FileManager.default.createFile(atPath: unrelatedSubtitleURL.path, contents: Data("other".utf8))

        let items = try await VideoRepositoryScanner().scan(root: root)
        let subtitles = try #require(items.first?.subtitles)

        #expect(subtitles.map(\.url.lastPathComponent) == ["Course.en.vtt", "Course.srt"])
        #expect(subtitles.map(\.title) == ["en · VTT", "SRT"])
    }

    @Test
    func scanDoesNotThrowWhenSupportedFileCannotLoadMetadata() async throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }

        let unreadableMetadataURL = root.appendingPathComponent("Broken.mp4")
        FileManager.default.createFile(
            atPath: unreadableMetadataURL.path,
            contents: Data("not a playable video".utf8)
        )

        let items = try await VideoRepositoryScanner().scan(root: root)

        #expect(items.map(\.url.lastPathComponent) == ["Broken.mp4"])
        #expect(items.first?.title == "Broken")
        #expect(items.first?.duration == nil)
        #expect(items.first?.mediaInfo == nil)
    }

    @Test
    func scanHandlesZeroByteVideoWithoutCrashing() async throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }

        let emptyURL = root.appendingPathComponent("Empty.mp4")
        FileManager.default.createFile(atPath: emptyURL.path, contents: Data())

        let items = try await VideoRepositoryScanner().scan(root: root)

        #expect(items.map(\.url.lastPathComponent) == ["Empty.mp4"])
        #expect(items.first?.size == 0)
        #expect(items.first?.duration == nil)
        #expect(items.first?.mediaInfo == nil)
    }

    @Test
    func scanHandlesLongAndSpecialCharacterFileNames() async throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }

        let longName = String(repeating: "Course-", count: 24) + "第一课 #1 (final).mp4"
        let specialName = "Family & Travel [東京] 2026.mov"
        let longURL = root.appendingPathComponent(longName)
        let specialURL = root.appendingPathComponent(specialName)

        FileManager.default.createFile(atPath: longURL.path, contents: Data("long".utf8))
        FileManager.default.createFile(atPath: specialURL.path, contents: Data("special".utf8))

        let items = try await VideoRepositoryScanner().scan(root: root)
        let names = items.map(\.url.lastPathComponent).sorted()

        #expect(names == [longName, specialName].sorted())
        #expect(items.allSatisfy { $0.duration == nil })
        #expect(items.allSatisfy { $0.mediaInfo == nil })
    }

    private func temporaryDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("ReelPodTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url.standardizedFileURL
    }
}
