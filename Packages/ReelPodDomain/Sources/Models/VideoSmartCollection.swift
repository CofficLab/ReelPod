import Foundation

public enum VideoSmartCollectionKind: Hashable, Sendable {
    case recentlyModified
    case recentlyPlayed
    case rated
    case tag(String)

    public var id: String {
        switch self {
        case .recentlyModified:
            "recentlyModified"
        case .recentlyPlayed:
            "recentlyPlayed"
        case .rated:
            "rated"
        case .tag(let tag):
            "tag:\(tag.lowercased())"
        }
    }

    public var systemImage: String {
        switch self {
        case .recentlyModified:
            "clock.arrow.circlepath"
        case .recentlyPlayed:
            "play.rectangle.on.rectangle"
        case .rated:
            "star.leadinghalf.filled"
        case .tag:
            "tag"
        }
    }
}

public struct VideoSmartCollection: Identifiable, Hashable, Sendable {
    public let kind: VideoSmartCollectionKind
    public let title: String
    public let subtitle: String
    public let items: [VideoItem]

    public var id: String { kind.id }
    public var systemImage: String { kind.systemImage }

    public init(kind: VideoSmartCollectionKind, title: String, subtitle: String, items: [VideoItem]) {
        self.kind = kind
        self.title = title
        self.subtitle = subtitle
        self.items = items
    }
}
