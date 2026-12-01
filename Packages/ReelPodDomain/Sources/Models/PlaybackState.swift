import Foundation

/// Represents the state of the playback player.
public enum PlaybackState: Equatable {
    /// No video is loaded.
    case idle
    /// A video is loading.
    case loading
    /// iCloud video is being downloaded.
    case downloading(progress: Double)
    /// Video is actively playing.
    case playing
    /// Video is paused.
    case paused
    /// Video finished playing.
    case finished
    /// Player encountered an error.
    case failed(message: String)
}
