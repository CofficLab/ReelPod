import Foundation
import Testing
import ReelPodDomain
@testable import ReelPodSession

@testable import ReelPodSession

struct LibraryProviderTests {
    @Test
    func displayedVideosAppliesFolderScopeWatchFilterSearchAndSort() {
        let provider = LibraryProvider()
        let root = URL(filePath: "/repo", directoryHint: .isDirectory)
        let selectedFolder = VideoFolderSummary(
            url: root.appendingPathComponent("Course", isDirectory: true),
            title: "Course",
            videoCount: 2,
            totalSize: 30
        )
        let items = [
            makeItem(path: "/repo/Course/Beta.mp4", title: "Beta", progress: progress(position: 20)),
            makeItem(path: "/repo/Course/Alpha.mov", title: "Alpha", progress: progress(position: 20)),
            makeItem(path: "/repo/Course/Watched.mov", title: "Watched", progress: watchedProgress()),
            makeItem(path: "/repo/Other/Alpha.mp4", title: "Alpha", progress: progress(position: 20))
        ]

        let displayed = provider.displayedVideos(
            for: LibraryDisplayRequest(
                videos: items,
                repositoryURL: root,
                searchText: "MOV",
                sortOrder: .title,
                watchFilter: .inProgress,
                libraryScope: .folders,
                selectedFolder: selectedFolder,
                selectedSmartCollection: nil
            )
        )

        #expect(displayed.map(\.title) == ["Alpha"])
        #expect(displayed.map(\.url.path) == ["/repo/Course/Alpha.mov"])
    }

    @Test
    func preferredFolderRetainsCurrentFolderWhenStillPresent() {
        let provider = LibraryProvider()
        let current = folder(path: "/repo/Course", title: "Course")
        let folders = [
            folder(path: "/repo/Other", title: "Other"),
            folder(path: "/repo/Course", title: "Course")
        ]

        let preferred = provider.preferredFolder(current: current, in: folders, scope: .folders)

        #expect(preferred?.url.path == "/repo/Course")
    }

    @Test
    func preferredFolderClearsWhenScopeIsAll() {
        let provider = LibraryProvider()

        let preferred = provider.preferredFolder(
            current: folder(path: "/repo/Course", title: "Course"),
            in: [folder(path: "/repo/Course", title: "Course")],
            scope: .all
        )

        #expect(preferred == nil)
    }

    @Test
    func playableNavigationSkipsUnavailableVideos() {
        let provider = LibraryProvider()
        let intro = makeItem(path: "/repo/Intro.mp4", title: "Intro")
        let missing = makeItem(path: "/repo/Missing.mp4", title: "Missing", availability: .iCloudNotDownloaded)
        let outro = makeItem(path: "/repo/Outro.mp4", title: "Outro")
        let items = [intro, missing, outro]

        #expect(provider.nextPlayableVideo(after: intro, in: items)?.title == "Outro")
        #expect(provider.previousPlayableVideo(before: outro, in: items)?.title == "Intro")
    }

    @Test
    func searchMatchesTags() {
        let provider = LibraryProvider()
        let tagged = makeItem(path: "/repo/Lesson.mp4", title: "Lesson", tags: ["Course", "Important"])
        let untagged = makeItem(path: "/repo/Family.mp4", title: "Family")

        let displayed = provider.displayedVideos(
            for: LibraryDisplayRequest(
                videos: [untagged, tagged],
                repositoryURL: URL(filePath: "/repo", directoryHint: .isDirectory),
                searchText: "important",
                sortOrder: .title,
                watchFilter: .all,
                libraryScope: .all,
                selectedFolder: nil,
                selectedSmartCollection: nil
            )
        )

        #expect(displayed.map(\.title) == ["Lesson"])
    }

    @Test
    func displayedVideosAppliesSmartCollectionScope() {
        let provider = LibraryProvider()
        let course = makeItem(path: "/repo/Course.mp4", title: "Course", tags: ["Study"])
        let family = makeItem(path: "/repo/Family.mp4", title: "Family")
        let collection = VideoSmartCollection(
            kind: .tag("Study"),
            title: "Tag: Study",
            subtitle: "1 video",
            items: [course]
        )

        let displayed = provider.displayedVideos(
            for: LibraryDisplayRequest(
                videos: [course, family],
                repositoryURL: URL(filePath: "/repo", directoryHint: .isDirectory),
                searchText: "",
                sortOrder: .title,
                watchFilter: .all,
                libraryScope: .smartCollections,
                selectedFolder: nil,
                selectedSmartCollection: collection
            )
        )

        #expect(displayed.map(\.title) == ["Course"])
    }

    @Test
    func smartCollectionsDeriveTimeRatingAndTagGroups() {
        let provider = LibraryProvider()
        let played = makeItem(
            path: "/repo/Played.mp4",
            title: "Played",
            progress: VideoPlaybackProgress(
                position: 10,
                duration: 100,
                playCount: 1,
                lastPlayedAt: Date(timeIntervalSince1970: 1_000),
                completedAt: nil
            ),
            tags: ["Course"]
        )
        let modified = makeItem(
            path: "/repo/Modified.mp4",
            title: "Modified",
            modifiedAt: Date(timeIntervalSince1970: 2_000)
        )
        let rated = makeItem(
            path: "/repo/Rated.mp4",
            title: "Rated",
            rating: VideoRating(5)
        )

        let collections = provider.smartCollections(from: [played, modified, rated])

        #expect(collections.contains { $0.kind == .recentlyModified && $0.items.map(\.title) == ["Modified"] })
        #expect(collections.contains { $0.kind == .recentlyPlayed && $0.items.map(\.title) == ["Played"] })
        #expect(collections.contains { $0.kind == .rated && $0.items.map(\.title) == ["Rated"] })
        #expect(collections.contains { $0.kind == .tag("Course") && $0.items.map(\.title) == ["Played"] })
    }

    private func folder(path: String, title: String) -> VideoFolderSummary {
        VideoFolderSummary(
            url: URL(filePath: path, directoryHint: .isDirectory),
            title: title,
            videoCount: 1,
            totalSize: 1
        )
    }

    private func makeItem(
        path: String,
        title: String,
        progress: VideoPlaybackProgress = .empty,
        modifiedAt: Date? = nil,
        availability: VideoAvailability = .available,
        isFavorite: Bool = false,
        tags: [String] = [],
        rating: VideoRating? = nil
    ) -> VideoItem {
        VideoItem(
            url: URL(filePath: path),
            title: title,
            size: 10,
            modifiedAt: modifiedAt,
            duration: nil,
            mediaInfo: nil,
            subtitles: [],
            tags: tags,
            rating: rating,
            availability: availability,
            progress: progress,
            isFavorite: isFavorite
        )
    }

    private func progress(position: TimeInterval) -> VideoPlaybackProgress {
        VideoPlaybackProgress(
            position: position,
            duration: 100,
            playCount: 1,
            lastPlayedAt: nil,
            completedAt: nil
        )
    }

    private func watchedProgress() -> VideoPlaybackProgress {
        VideoPlaybackProgress(
            position: 100,
            duration: 100,
            playCount: 1,
            lastPlayedAt: nil,
            completedAt: Date(timeIntervalSince1970: 100)
        )
    }
}
