import Foundation

public struct VideoPlaybackProgress: Codable, Hashable, Sendable {
    public var position: TimeInterval
    public var duration: TimeInterval
    public var playCount: Int
    public var lastPlayedAt: Date?
    public var completedAt: Date?

    public init(
        position: TimeInterval,
        duration: TimeInterval,
        playCount: Int,
        lastPlayedAt: Date?,
        completedAt: Date?
    ) {
        self.position = position
        self.duration = duration
        self.playCount = playCount
        self.lastPlayedAt = lastPlayedAt
        self.completedAt = completedAt
    }

    public var fraction: Double {
        guard duration > 0 else { return 0 }
        return min(max(position / duration, 0), 1)
    }

    public var isCompleted: Bool {
        completedAt != nil
    }

    public var statusTitle: String? {
        if isCompleted {
            return String(localized: "Watched", bundle: .module)
        }

        if position > 5 {
            return "\(Int(fraction * 100))%"
        }

        return nil
    }

    public static let empty = VideoPlaybackProgress(
        position: 0,
        duration: 0,
        playCount: 0,
        lastPlayedAt: nil,
        completedAt: nil
    )
}
