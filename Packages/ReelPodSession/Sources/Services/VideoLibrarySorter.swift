import ReelPodDomain
import Foundation

public enum VideoLibrarySorter {
    public static func videos(
        in folder: VideoFolderSummary?,
        from items: [VideoItem],
        repositoryURL: URL?
    ) -> [VideoItem] {
        guard let folder else { return items }

        let targetFolderURL = folder.url.standardizedFileURL
        return items.filter { item in
            folderURL(for: item, repositoryURL: repositoryURL).standardizedFileURL == targetFolderURL
        }
    }

    public static func folderSummaries(_ items: [VideoItem], repositoryURL: URL?) -> [VideoFolderSummary] {
        let grouped = Dictionary(grouping: items) { item in
            folderURL(for: item, repositoryURL: repositoryURL)
        }

        return grouped
            .map { folderURL, videos in
                VideoFolderSummary(
                    url: folderURL,
                    title: folderTitle(for: folderURL, repositoryURL: repositoryURL),
                    videoCount: videos.count,
                    totalSize: videos.reduce(Int64(0)) { $0 + $1.size }
                )
            }
            .sorted { lhs, rhs in
                lhs.title.localizedStandardCompare(rhs.title) == .orderedAscending
            }
    }

    public static func recentItems(_ items: [VideoItem], limit: Int = 5) -> [VideoItem] {
        guard limit > 0 else { return [] }

        return sort(
            items.filter { $0.progress.lastPlayedAt != nil },
            order: .recentlyPlayed
        )
        .prefix(limit)
        .map(\.self)
    }

    public static func sort(_ items: [VideoItem], order: VideoSortOrder) -> [VideoItem] {
        items.sorted { lhs, rhs in
            isOrderedBefore(lhs, rhs, order: order)
        }
    }

    public static func isOrderedBefore(_ lhs: VideoItem, _ rhs: VideoItem, order: VideoSortOrder) -> Bool {
        switch order {
        case .title:
            compareTitle(lhs, rhs)
        case .modifiedNewest:
            compareDates(
                lhs.modifiedAt,
                rhs.modifiedAt,
                nilDate: .distantPast,
                newestFirst: true
            ) ?? compareTitle(lhs, rhs)
        case .modifiedOldest:
            compareDates(
                lhs.modifiedAt,
                rhs.modifiedAt,
                nilDate: .distantFuture,
                newestFirst: false
            ) ?? compareTitle(lhs, rhs)
        case .sizeLargest:
            lhs.size == rhs.size ? compareTitle(lhs, rhs) : lhs.size > rhs.size
        case .recentlyPlayed:
            compareDates(
                lhs.progress.lastPlayedAt,
                rhs.progress.lastPlayedAt,
                nilDate: .distantPast,
                newestFirst: true
            ) ?? compareTitle(lhs, rhs)
        }
    }

    private static func compareDates(
        _ lhs: Date?,
        _ rhs: Date?,
        nilDate: Date,
        newestFirst: Bool
    ) -> Bool? {
        let lhsDate = lhs ?? nilDate
        let rhsDate = rhs ?? nilDate

        guard lhsDate != rhsDate else { return nil }
        return newestFirst ? lhsDate > rhsDate : lhsDate < rhsDate
    }

    private static func compareTitle(_ lhs: VideoItem, _ rhs: VideoItem) -> Bool {
        let titleComparison = lhs.title.localizedStandardCompare(rhs.title)
        if titleComparison != .orderedSame {
            return titleComparison == .orderedAscending
        }

        return lhs.url.path.localizedStandardCompare(rhs.url.path) == .orderedAscending
    }

    private static func folderURL(for item: VideoItem, repositoryURL: URL?) -> URL {
        guard let repositoryURL else {
            return item.url.deletingLastPathComponent()
        }

        let root = repositoryURL.standardizedFileURL
        let parent = item.url.deletingLastPathComponent().standardizedFileURL
        let rootComponents = root.pathComponents
        let parentComponents = parent.pathComponents

        guard parentComponents.starts(with: rootComponents),
              parentComponents.count > rootComponents.count else {
            return root
        }

        return root.appendingPathComponent(parentComponents[rootComponents.count], isDirectory: true)
    }

    private static func folderTitle(for folderURL: URL, repositoryURL: URL?) -> String {
        guard let repositoryURL else {
            return folderURL.lastPathComponent
        }

        if folderURL.standardizedFileURL == repositoryURL.standardizedFileURL {
            return String(localized: "Repository Root", bundle: .module)
        }

        return folderURL.lastPathComponent
    }
}
