import ReelPodDomain
import Foundation

struct LibraryDisplayRequest {
    let videos: [VideoItem]
    let repositoryURL: URL?
    let searchText: String
    let sortOrder: VideoSortOrder
    let watchFilter: VideoWatchFilter
    let libraryScope: VideoLibraryScope
    let selectedFolder: VideoFolderSummary?
    let selectedSmartCollection: VideoSmartCollection?
}

struct LibraryProvider {
    func displayedVideos(for request: LibraryDisplayRequest) -> [VideoItem] {
        let query = request.searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let scopedVideos = VideoLibrarySorter.videos(
            in: request.libraryScope == .folders ? request.selectedFolder : nil,
            from: request.videos,
            repositoryURL: request.repositoryURL
        )
        let collectionVideos = request.libraryScope == .smartCollections
            ? request.selectedSmartCollection?.items ?? []
            : scopedVideos
        let filtered = collectionVideos.filter { item in
            matchesWatchFilter(item, filter: request.watchFilter) && matchesSearch(item, query: query)
        }

        return VideoLibrarySorter.sort(filtered, order: request.sortOrder)
    }

    func recentlyPlayedVideos(from videos: [VideoItem]) -> [VideoItem] {
        VideoLibrarySorter.recentItems(videos)
    }

    func favoriteVideos(from videos: [VideoItem]) -> [VideoItem] {
        VideoLibrarySorter.sort(videos.filter(\.isFavorite), order: .title)
    }

    func folderSummaries(from videos: [VideoItem], repositoryURL: URL?) -> [VideoFolderSummary] {
        VideoLibrarySorter.folderSummaries(videos, repositoryURL: repositoryURL)
    }

    func smartCollections(from videos: [VideoItem]) -> [VideoSmartCollection] {
        var collections: [VideoSmartCollection] = []
        let recentlyModified = VideoLibrarySorter.sort(
            videos.filter { $0.modifiedAt != nil },
            order: .modifiedNewest
        )
        if !recentlyModified.isEmpty {
            collections.append(
                VideoSmartCollection(
                    kind: .recentlyModified,
                    title: String(localized: "Recently Modified", bundle: .module),
                    subtitle: subtitle(for: recentlyModified),
                    items: recentlyModified
                )
            )
        }

        let recentlyPlayed = VideoLibrarySorter.sort(
            videos.filter { $0.progress.lastPlayedAt != nil },
            order: .recentlyPlayed
        )
        if !recentlyPlayed.isEmpty {
            collections.append(
                VideoSmartCollection(
                    kind: .recentlyPlayed,
                    title: String(localized: "Recently Played", bundle: .module),
                    subtitle: subtitle(for: recentlyPlayed),
                    items: recentlyPlayed
                )
            )
        }

        let rated = videos
            .filter { $0.rating != nil }
            .sorted { lhs, rhs in
                let lhsRating = lhs.rating?.value ?? 0
                let rhsRating = rhs.rating?.value ?? 0
                return lhsRating == rhsRating
                    ? lhs.title.localizedStandardCompare(rhs.title) == .orderedAscending
                    : lhsRating > rhsRating
            }
        if !rated.isEmpty {
            collections.append(
                VideoSmartCollection(
                    kind: .rated,
                    title: String(localized: "Rated", bundle: .module),
                    subtitle: subtitle(for: rated),
                    items: rated
                )
            )
        }

        collections.append(contentsOf: tagCollections(from: videos))
        return collections
    }

    func duplicateGroups(in videos: [VideoItem]) -> [VideoDuplicateGroup] {
        VideoDuplicateDetector.groups(in: videos)
    }

    func preferredFolder(
        current: VideoFolderSummary?,
        in folders: [VideoFolderSummary],
        scope: VideoLibraryScope
    ) -> VideoFolderSummary? {
        guard scope == .folders else { return nil }

        if let current,
           let retainedFolder = folders.first(where: { $0.url == current.url }) {
            return retainedFolder
        }

        return folders.first
    }

    func preferredSmartCollection(
        current: VideoSmartCollection?,
        in collections: [VideoSmartCollection],
        scope: VideoLibraryScope
    ) -> VideoSmartCollection? {
        guard scope == .smartCollections else { return nil }

        if let current,
           let retainedCollection = collections.first(where: { $0.id == current.id }) {
            return retainedCollection
        }

        return collections.first
    }

    func previousPlayableVideo(before item: VideoItem, in candidates: [VideoItem]) -> VideoItem? {
        guard let currentIndex = candidates.firstIndex(where: { $0.url == item.url }) else {
            return nil
        }

        return candidates[..<currentIndex].last(where: \.isPlayable)
    }

    func nextPlayableVideo(after item: VideoItem, in candidates: [VideoItem]) -> VideoItem? {
        guard let currentIndex = candidates.firstIndex(where: { $0.url == item.url }) else {
            return nil
        }

        return candidates.dropFirst(currentIndex + 1).first(where: \.isPlayable)
    }

    func matchesWatchFilter(_ item: VideoItem, filter: VideoWatchFilter) -> Bool {
        switch filter {
        case .all:
            true
        case .unwatched:
            !item.progress.isCompleted && item.progress.position <= 5
        case .inProgress:
            !item.progress.isCompleted && item.progress.position > 5
        case .watched:
            item.progress.isCompleted
        }
    }

    func matchesSearch(_ item: VideoItem, query: String) -> Bool {
        guard !query.isEmpty else { return true }
        return item.title.localizedCaseInsensitiveContains(query)
            || item.url.path.localizedCaseInsensitiveContains(query)
            || item.url.pathExtension.localizedCaseInsensitiveContains(query)
            || item.tags.contains { $0.localizedCaseInsensitiveContains(query) }
    }

    private func tagCollections(from videos: [VideoItem]) -> [VideoSmartCollection] {
        let pairs = videos.flatMap { item in item.tags.map { (tag: $0, item: item) } }
        let grouped = Dictionary(grouping: pairs, by: { $0.tag.lowercased() })

        return grouped
            .compactMap { _, pairs -> VideoSmartCollection? in
                guard let displayTag = pairs.first?.tag else { return nil }
                let items = VideoLibrarySorter.sort(pairs.map(\.item), order: .title)
                return VideoSmartCollection(
                    kind: .tag(displayTag),
                    title: "Tag: \(displayTag)",
                    subtitle: subtitle(for: items),
                    items: items
                )
            }
            .sorted { lhs, rhs in
                lhs.title.localizedStandardCompare(rhs.title) == .orderedAscending
            }
    }

    private func subtitle(for items: [VideoItem]) -> String {
        items.count == 1 ? "1 video" : "\(items.count) videos"
    }
}
