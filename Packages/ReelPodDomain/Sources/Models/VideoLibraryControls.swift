import Foundation

public enum VideoSortOrder: String, CaseIterable, Identifiable, Sendable {
    case title
    case modifiedNewest
    case modifiedOldest
    case sizeLargest
    case recentlyPlayed

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .title:
            String(localized: "Name", bundle: .module)
        case .modifiedNewest:
            String(localized: "Newest", bundle: .module)
        case .modifiedOldest:
            String(localized: "Oldest", bundle: .module)
        case .sizeLargest:
            String(localized: "Size", bundle: .module)
        case .recentlyPlayed:
            String(localized: "Recent", bundle: .module)
        }
    }
}

public enum VideoWatchFilter: String, CaseIterable, Identifiable, Sendable {
    case all
    case unwatched
    case inProgress
    case watched

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .all:
            String(localized: "All", bundle: .module)
        case .unwatched:
            String(localized: "Unwatched", bundle: .module)
        case .inProgress:
            String(localized: "Watching", bundle: .module)
        case .watched:
            String(localized: "Watched", bundle: .module)
        }
    }
}

public enum VideoLibraryViewMode: String, CaseIterable, Identifiable, Sendable {
    case list
    case grid

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .list:
            String(localized: "List", bundle: .module)
        case .grid:
            String(localized: "Grid", bundle: .module)
        }
    }

    public var systemImage: String {
        switch self {
        case .list:
            "list.bullet"
        case .grid:
            "square.grid.2x2"
        }
    }
}

public enum VideoLibraryScope: String, CaseIterable, Identifiable, Sendable {
    case all
    case folders
    case smartCollections

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .all:
            String(localized: "All", bundle: .module)
        case .folders:
            String(localized: "Folders", bundle: .module)
        case .smartCollections:
            String(localized: "Smart", bundle: .module)
        }
    }
}
