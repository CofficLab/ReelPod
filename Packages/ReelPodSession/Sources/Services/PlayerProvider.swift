import ReelPodDomain
import Foundation

@MainActor
public final class PlayerProvider: ObservableObject {
    public init() {}

    @Published public private(set) var latestProgress = VideoPlaybackProgress.empty
    @Published public private(set) var duration: TimeInterval = 0
    @Published public private(set) var sessionPlayCount = 0
    @Published public private(set) var didFinishPlayback = false

    public func prepareSession(for item: VideoItem) {
        latestProgress = item.progress
        sessionPlayCount = item.progress.playCount + 1
        duration = 0
        didFinishPlayback = false
    }

    public func setDuration(_ duration: TimeInterval) {
        self.duration = duration.isFinite ? duration : 0
    }

    public func resumePosition(for progress: VideoPlaybackProgress) -> TimeInterval? {
        guard progress.position > 5, !progress.isCompleted else {
            return nil
        }

        return progress.position
    }

    public func markReplayStarted() {
        didFinishPlayback = false
    }

    public func markPlaybackFinished() {
        didFinishPlayback = true
    }

    public func progressSnapshot(position: TimeInterval, force: Bool, now: Date = Date()) -> VideoPlaybackProgress? {
        guard position.isFinite, duration.isFinite else { return nil }
        guard force || abs(position - latestProgress.position) >= 2 else { return nil }

        let completed = duration > 0 && duration - position <= 8
        let progress = VideoPlaybackProgress(
            position: completed ? duration : max(position, 0),
            duration: max(duration, latestProgress.duration),
            playCount: max(sessionPlayCount, latestProgress.playCount),
            lastPlayedAt: now,
            completedAt: completed ? now : latestProgress.completedAt
        )

        latestProgress = progress
        return progress
    }
}
