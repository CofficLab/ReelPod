import Foundation
import Testing
import ReelPodDomain
@testable import ReelPodSession

@testable import ReelPodSession

struct VideoDuplicateDetectorTests {
    @Test
    func groupsItemsWithMatchingContentIdentity() {
        let duplicateDate = Date(timeIntervalSince1970: 1000)
        let items = [
            makeItem(path: "/repo/A/Clip.mp4", title: "Clip", size: 10, modifiedAt: duplicateDate, duration: 12),
            makeItem(path: "/repo/B/Copy.mp4", title: "Copy", size: 10, modifiedAt: duplicateDate, duration: 12),
            makeItem(path: "/repo/C/Other.mp4", title: "Other", size: 20, modifiedAt: duplicateDate, duration: 12)
        ]

        let groups = VideoDuplicateDetector.groups(in: items)

        #expect(groups.count == 1)
        #expect(groups.first?.items.map(\.url.path) == ["/repo/A/Clip.mp4", "/repo/B/Copy.mp4"])
    }

    @Test
    func ignoresUniqueItems() {
        let items = [
            makeItem(path: "/repo/A.mp4", title: "A", size: 10, duration: 12),
            makeItem(path: "/repo/B.mp4", title: "B", size: 11, duration: 12)
        ]

        #expect(VideoDuplicateDetector.groups(in: items).isEmpty)
    }

    @Test
    func sortsLargestDuplicateSetsFirst() {
        let date = Date(timeIntervalSince1970: 1000)
        let items = [
            makeItem(path: "/repo/large-1.mp4", title: "Large 1", size: 100, modifiedAt: date, duration: 20),
            makeItem(path: "/repo/small-1.mp4", title: "Small 1", size: 10, modifiedAt: date, duration: 10),
            makeItem(path: "/repo/small-2.mp4", title: "Small 2", size: 10, modifiedAt: date, duration: 10),
            makeItem(path: "/repo/small-3.mp4", title: "Small 3", size: 10, modifiedAt: date, duration: 10),
            makeItem(path: "/repo/large-2.mp4", title: "Large 2", size: 100, modifiedAt: date, duration: 20)
        ]

        let groups = VideoDuplicateDetector.groups(in: items)

        #expect(groups.map(\.items.count) == [3, 2])
        #expect(groups.first?.totalSize == 30)
        #expect(groups.last?.totalSize == 200)
    }

    private func makeItem(
        path: String,
        title: String,
        size: Int64,
        modifiedAt: Date? = nil,
        duration: TimeInterval? = nil
    ) -> VideoItem {
        VideoItem(
            url: URL(filePath: path),
            title: title,
            size: size,
            modifiedAt: modifiedAt,
            duration: duration,
            mediaInfo: nil,
            subtitles: [],
            tags: [],
            rating: nil,
            availability: .available,
            progress: .empty,
            isFavorite: false
        )
    }
}
