import ReelPodDomain
import Foundation

@MainActor
protocol RepositoryStorageProviding: AnyObject {
    func prepareRepository() throws -> RepositoryStorageSnapshot
    func health(for url: URL?) -> RepositoryHealth
    func startMonitoringRepository(at url: URL, onChange: @escaping @MainActor () -> Void)
    func stopMonitoringRepository()
}

protocol VideoThumbnailProviding: Sendable {
    func thumbnailData(for url: URL) async -> Data?
    func clear() async
}

@MainActor
protocol PlayerStateProviding: ObservableObject {
    var latestProgress: VideoPlaybackProgress { get }
    var duration: TimeInterval { get }
    var sessionPlayCount: Int { get }
    var didFinishPlayback: Bool { get }

    func prepareSession(for item: VideoItem)
    func setDuration(_ duration: TimeInterval)
    func resumePosition(for progress: VideoPlaybackProgress) -> TimeInterval?
    func markReplayStarted()
    func markPlaybackFinished()
    func progressSnapshot(position: TimeInterval, force: Bool, now: Date) -> VideoPlaybackProgress?
}

extension StorageProvider: RepositoryStorageProviding {}
extension VideoThumbnailCache: VideoThumbnailProviding {}
extension PlayerProvider: PlayerStateProviding {}
