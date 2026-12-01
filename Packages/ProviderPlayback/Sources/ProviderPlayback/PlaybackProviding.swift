import Foundation
import ReelPodDomain

/// Protocol for playback service — owns video playback, player state, and queue navigation.
@MainActor
public protocol PlaybackProviding: AnyObject, ObservableObject {
    // MARK: - Observable State

    /// Currently playing video item, or nil if nothing is playing.
    var currentItem: VideoItem? { get }

    /// URL of the currently playing video, for observation by other components.
    var currentItemURL: URL? { get }

    /// Current state of the player.
    var playerState: PlaybackState { get }

    /// Error message from the last failed playback attempt, if any.
    var playerError: String? { get }

    /// Download progress (0.0–1.0) when downloading from iCloud.
    var downloadProgress: Double { get }

    /// Whether a video is currently playing.
    var isPlaying: Bool { get }

    /// Current playback position in seconds.
    var currentTime: TimeInterval { get }

    /// Duration of the current video in seconds.
    var duration: TimeInterval { get }

    /// Playback rate multiplier.
    var playbackRate: PlaybackRate { get set }

    /// Whether the current video finished playing this session.
    var didFinishPlayback: Bool { get }

    // MARK: - Controls

    /// Play a single video URL (clears any existing queue).
    func play(url: URL)

    /// Play a queue of videos starting at the given index.
    func playQueue(urls: [URL], title: String?, startingAt index: Int)

    /// Stop playback and clear the queue.
    func stop()

    /// Pause playback.
    func pause()

    /// Resume playback after a pause.
    func resume()

    /// Seek to a specific position in seconds.
    func seek(to time: TimeInterval)

    // MARK: - Progress

    /// Save playback progress for a video item.
    func saveProgress(_ progress: VideoPlaybackProgress, for item: VideoItem)

    // MARK: - Queue Navigation

    /// Advance to the next playable video in the queue.
    /// Returns true if successful, false if there is no next video.
    func selectNext() -> Bool

    /// Go back to the previous playable video.
    func selectPrevious()
}
