import Foundation
import Testing
@testable import ReelPodDomain

@testable import ReelPodDomain

struct VideoScanSnapshotTests {
    @Test
    func reportsNoChangesForEquivalentSnapshots() {
        let model = makeModel("Course/Intro.mp4", size: 10, modifiedAt: 1000)

        let changes = VideoScanSnapshot(items: [model])
            .changes(to: VideoScanSnapshot(items: [model]))

        #expect(changes.isEmpty)
    }

    @Test
    func reportsAddedAndRemovedFiles() {
        let previous = [
            makeModel("Removed.mp4", size: 10, modifiedAt: 1000),
            makeModel("Kept.mp4", size: 20, modifiedAt: 2000)
        ]
        let next = [
            makeModel("Kept.mp4", size: 20, modifiedAt: 2000),
            makeModel("Added.mp4", size: 30, modifiedAt: 3000)
        ]

        let changes = VideoScanSnapshot(items: previous)
            .changes(to: VideoScanSnapshot(items: next))

        #expect(changes.added.map { relativePath(of: $0) } == ["Added.mp4"])
        #expect(changes.removed.map { relativePath(of: $0) } == ["Removed.mp4"])
        #expect(changes.moved.isEmpty)
        #expect(changes.renamed.isEmpty)
    }

    @Test
    func reportsRenameWhenContentSignatureMovesWithinSameFolder() {
        let previous = [makeModel("Course/Intro.mp4", size: 10, modifiedAt: 1000)]
        let next = [makeModel("Course/Introduction.mp4", size: 10, modifiedAt: 1000)]

        let changes = VideoScanSnapshot(items: previous)
            .changes(to: VideoScanSnapshot(items: next))

        #expect(changes.renamed.map { relativePath(of: $0.previous) } == ["Course/Intro.mp4"])
        #expect(changes.renamed.map { relativePath(of: $0.current) } == ["Course/Introduction.mp4"])
        #expect(changes.added.isEmpty)
        #expect(changes.removed.isEmpty)
        #expect(changes.moved.isEmpty)
    }

    @Test
    func reportsMoveWhenContentSignatureChangesFolder() {
        let previous = [makeModel("Downloads/Intro.mp4", size: 10, modifiedAt: 1000)]
        let next = [makeModel("Course/Intro.mp4", size: 10, modifiedAt: 1000)]

        let changes = VideoScanSnapshot(items: previous)
            .changes(to: VideoScanSnapshot(items: next))

        #expect(changes.moved.map { relativePath(of: $0.previous) } == ["Downloads/Intro.mp4"])
        #expect(changes.moved.map { relativePath(of: $0.current) } == ["Course/Intro.mp4"])
        #expect(changes.added.isEmpty)
        #expect(changes.removed.isEmpty)
        #expect(changes.renamed.isEmpty)
    }

    @Test
    func reportsModificationWhenPathIsSameButMetadataChanges() {
        let previous = [makeModel("Course/Intro.mp4", size: 10, modifiedAt: 1000)]
        let next = [makeModel("Course/Intro.mp4", size: 12, modifiedAt: 1200)]

        let changes = VideoScanSnapshot(items: previous)
            .changes(to: VideoScanSnapshot(items: next))

        #expect(changes.modified.map(\.previous.size) == [10])
        #expect(changes.modified.map(\.current.size) == [12])
        #expect(changes.added.isEmpty)
        #expect(changes.removed.isEmpty)
        #expect(changes.moved.isEmpty)
        #expect(changes.renamed.isEmpty)
    }

    private func relativePath(of item: VideoItem) -> String {
        VideoModel.relativePath(for: item.url, repositoryURL: URL(filePath: "/repo"))
    }

    private func makeModel(
        _ relativePath: String,
        size: Int64,
        modifiedAt: TimeInterval
    ) -> VideoItem {
        let root = URL(filePath: "/repo")
        let url = root.appending(path: relativePath)
        return VideoItem(
            url: url,
            title: url.deletingPathExtension().lastPathComponent,
            size: size,
            modifiedAt: Date(timeIntervalSince1970: modifiedAt),
            duration: nil,
            mediaInfo: nil,
            subtitles: [],
            tags: [],
            rating: nil,
            availability: .available,
            progress: VideoPlaybackProgress(
                position: 0,
                duration: 0,
                playCount: 0,
                lastPlayedAt: nil,
                completedAt: nil
            ),
            isFavorite: false
        )
    }
}
