import Foundation
import Testing
import ReelPodDomain
@testable import ReelPodSession

@testable import ReelPodSession

@MainActor
struct PlayerProviderTests {
    @Test
    func prepareSessionResetsPlaybackStateAndIncrementsPlayCount() {
        let provider = PlayerProvider()
        let item = makeItem(progress: progress(position: 42, duration: 120, playCount: 3))

        provider.setDuration(120)
        provider.markPlaybackFinished()
        provider.prepareSession(for: item)

        #expect(provider.latestProgress == item.progress)
        #expect(provider.sessionPlayCount == 4)
        #expect(provider.duration == 0)
        #expect(!provider.didFinishPlayback)
    }

    @Test
    func resumePositionRequiresMeaningfulUnfinishedProgress() {
        let provider = PlayerProvider()

        #expect(provider.resumePosition(for: progress(position: 4, duration: 100)) == nil)
        #expect(provider.resumePosition(for: watchedProgress()) == nil)
        #expect(provider.resumePosition(for: progress(position: 12, duration: 100)) == 12)
    }

    @Test
    func progressSnapshotThrottlesSmallUnforcedChanges() {
        let provider = PlayerProvider()
        let item = makeItem(progress: progress(position: 10, duration: 100, playCount: 1))
        provider.prepareSession(for: item)
        provider.setDuration(100)

        let skipped = provider.progressSnapshot(
            position: 11,
            force: false,
            now: Date(timeIntervalSince1970: 100)
        )
        let saved = provider.progressSnapshot(
            position: 12,
            force: false,
            now: Date(timeIntervalSince1970: 101)
        )

        #expect(skipped == nil)
        #expect(saved?.position == 12)
        #expect(saved?.duration == 100)
        #expect(saved?.playCount == 2)
        #expect(saved?.lastPlayedAt == Date(timeIntervalSince1970: 101))
    }

    @Test
    func forcedProgressNearEndMarksCompleted() {
        let provider = PlayerProvider()
        provider.prepareSession(for: makeItem())
        provider.setDuration(100)

        let saved = provider.progressSnapshot(
            position: 93,
            force: true,
            now: Date(timeIntervalSince1970: 200)
        )

        #expect(saved?.position == 100)
        #expect(saved?.completedAt == Date(timeIntervalSince1970: 200))
    }

    @Test
    func replayClearsFinishedState() {
        let provider = PlayerProvider()

        provider.markPlaybackFinished()
        provider.markReplayStarted()

        #expect(!provider.didFinishPlayback)
    }

    private func makeItem(progress: VideoPlaybackProgress = .empty) -> VideoItem {
        VideoItem(
            url: URL(filePath: "/repo/Intro.mp4"),
            title: "Intro",
            size: 1,
            modifiedAt: nil,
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

    private func progress(
        position: TimeInterval,
        duration: TimeInterval,
        playCount: Int = 0
    ) -> VideoPlaybackProgress {
        VideoPlaybackProgress(
            position: position,
            duration: duration,
            playCount: playCount,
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
