import Foundation

public enum ReelPodEvent: Equatable, Sendable {
    case repositoryUpdated(URL)
    case scanCompleted(repositoryURL: URL, videoCount: Int)
    case videoSelected(URL)
    case playbackProgressUpdated(URL, VideoPlaybackProgress)
}
