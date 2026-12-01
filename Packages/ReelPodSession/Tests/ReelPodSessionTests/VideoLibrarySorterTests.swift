import Foundation
import Testing
import ReelPodDomain
@testable import ReelPodSession

@testable import ReelPodSession

struct VideoLibrarySorterTests {
    @Test
    func titleSortUsesLocalizedTitleThenPath() {
        let items = [
            makeItem(path: "/repo/B/Clip.mp4", title: "Clip"),
            makeItem(path: "/repo/A/Clip.mp4", title: "Clip"),
            makeItem(path: "/repo/C/Alpha.mp4", title: "Alpha")
        ]

        let sorted = VideoLibrarySorter.sort(items, order: .title)

        #expect(sorted.map(\.url.path) == [
            "/repo/C/Alpha.mp4",
            "/repo/A/Clip.mp4",
            "/repo/B/Clip.mp4"
        ])
    }

    @Test
    func modifiedNewestFallsBackToTitleForEqualDates() {
        let date = Date(timeIntervalSince1970: 100)
        let items = [
            makeItem(path: "/repo/Beta.mp4", title: "Beta", modifiedAt: date),
            makeItem(path: "/repo/Recent.mp4", title: "Recent", modifiedAt: Date(timeIntervalSince1970: 200)),
            makeItem(path: "/repo/Alpha.mp4", title: "Alpha", modifiedAt: date)
        ]

        let sorted = VideoLibrarySorter.sort(items, order: .modifiedNewest)

        #expect(sorted.map(\.title) == ["Recent", "Alpha", "Beta"])
    }

    @Test
    func sizeLargestFallsBackToTitleForEqualSizes() {
        let items = [
            makeItem(path: "/repo/Beta.mp4", title: "Beta", size: 10),
            makeItem(path: "/repo/Large.mp4", title: "Large", size: 20),
            makeItem(path: "/repo/Alpha.mp4", title: "Alpha", size: 10)
        ]

        let sorted = VideoLibrarySorter.sort(items, order: .sizeLargest)

        #expect(sorted.map(\.title) == ["Large", "Alpha", "Beta"])
    }

    @Test
    func recentlyPlayedPutsUnplayedLastThenFallsBackToTitle() {
        let items = [
            makeItem(path: "/repo/UnplayedA.mp4", title: "Unplayed A"),
            makeItem(
                path: "/repo/Recent.mp4",
                title: "Recent",
                progress: progress(lastPlayedAt: Date(timeIntervalSince1970: 200))
            ),
            makeItem(path: "/repo/UnplayedB.mp4", title: "Unplayed B"),
            makeItem(
                path: "/repo/Older.mp4",
                title: "Older",
                progress: progress(lastPlayedAt: Date(timeIntervalSince1970: 100))
            )
        ]

        let sorted = VideoLibrarySorter.sort(items, order: .recentlyPlayed)

        #expect(sorted.map(\.title) == ["Recent", "Older", "Unplayed A", "Unplayed B"])
    }

    @Test
    func recentItemsOnlyReturnsPlayedVideosWithinLimit() {
        let items = [
            makeItem(path: "/repo/Unplayed.mp4", title: "Unplayed"),
            makeItem(
                path: "/repo/Third.mp4",
                title: "Third",
                progress: progress(lastPlayedAt: Date(timeIntervalSince1970: 100))
            ),
            makeItem(
                path: "/repo/First.mp4",
                title: "First",
                progress: progress(lastPlayedAt: Date(timeIntervalSince1970: 300))
            ),
            makeItem(
                path: "/repo/Second.mp4",
                title: "Second",
                progress: progress(lastPlayedAt: Date(timeIntervalSince1970: 200))
            )
        ]

        let recent = VideoLibrarySorter.recentItems(items, limit: 2)

        #expect(recent.map(\.title) == ["First", "Second"])
    }

    @Test
    func recentItemsReturnsEmptyForZeroLimit() {
        let items = [
            makeItem(
                path: "/repo/Played.mp4",
                title: "Played",
                progress: progress(lastPlayedAt: Date(timeIntervalSince1970: 100))
            )
        ]

        #expect(VideoLibrarySorter.recentItems(items, limit: 0).isEmpty)
    }

    @Test
    func folderSummariesGroupRootAndTopLevelFolders() {
        let items = [
            makeItem(path: "/repo/Root.mp4", title: "Root", size: 10),
            makeItem(path: "/repo/Course/Intro.mp4", title: "Intro", size: 20),
            makeItem(path: "/repo/Course/Week1/Lesson.mov", title: "Lesson", size: 30),
            makeItem(path: "/repo/Clips/Trailer.mp4", title: "Trailer", size: 40)
        ]

        let summaries = VideoLibrarySorter.folderSummaries(items, repositoryURL: URL(filePath: "/repo"))

        #expect(summaries.map(\.title) == ["Clips", "Course", "Repository Root"])
        #expect(summaries.map(\.videoCount) == [1, 2, 1])
        #expect(summaries.map(\.totalSize) == [40, 50, 10])
    }

    @Test
    func videosInFolderUsesTopLevelFolderScope() {
        let items = [
            makeItem(path: "/repo/Root.mp4", title: "Root", size: 10),
            makeItem(path: "/repo/Course/Intro.mp4", title: "Intro", size: 20),
            makeItem(path: "/repo/Course/Week1/Lesson.mov", title: "Lesson", size: 30),
            makeItem(path: "/repo/Clips/Trailer.mp4", title: "Trailer", size: 40)
        ]
        let folder = VideoFolderSummary(
            url: URL(filePath: "/repo/Course", directoryHint: .isDirectory),
            title: "Course",
            videoCount: 2,
            totalSize: 50
        )

        let scoped = VideoLibrarySorter.videos(
            in: folder,
            from: items,
            repositoryURL: URL(filePath: "/repo", directoryHint: .isDirectory)
        )

        #expect(scoped.map(\.title) == ["Intro", "Lesson"])
    }

    private func makeItem(
        path: String,
        title: String,
        size: Int64 = 1,
        modifiedAt: Date? = nil,
        progress: VideoPlaybackProgress = .empty
    ) -> VideoItem {
        VideoItem(
            url: URL(filePath: path),
            title: title,
            size: size,
            modifiedAt: modifiedAt,
            duration: nil,
            mediaInfo: nil,
            subtitles: [],
            tags: [],
            rating: nil,
            availability: .available,
            progress: progress,
            isFavorite: false
        )
    }

    private func progress(lastPlayedAt: Date) -> VideoPlaybackProgress {
        VideoPlaybackProgress(
            position: 10,
            duration: 100,
            playCount: 1,
            lastPlayedAt: lastPlayedAt,
            completedAt: nil
        )
    }
}
