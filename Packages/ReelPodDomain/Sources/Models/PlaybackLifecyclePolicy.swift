import Foundation

public enum PlaybackLifecycleEvent: Sendable {
    case active
    case inactive
    case background
}

public enum PlaybackLifecycleAction: Equatable, Sendable {
    case keepPlaying
    case pauseAndPersist
}

public struct PlaybackLifecyclePolicy: Sendable {
    public static let shared = PlaybackLifecyclePolicy()

    public func action(for event: PlaybackLifecycleEvent) -> PlaybackLifecycleAction {
        #if os(iOS)
        switch event {
        case .active:
            return .keepPlaying
        case .inactive, .background:
            return .pauseAndPersist
        }
        #else
        return .keepPlaying
        #endif
    }
}
