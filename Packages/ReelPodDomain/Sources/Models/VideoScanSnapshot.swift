import Foundation

public struct VideoScanSnapshot: Equatable, Sendable {
    public let items: [VideoItem]

    public init(items: [VideoItem]) {
        self.items = items.sorted {
            $0.url.path.localizedStandardCompare($1.url.path) == .orderedAscending
        }
    }

    public func changes(to next: VideoScanSnapshot) -> VideoScanChanges {
        VideoScanChanges(previous: self, next: next)
    }
}

public struct VideoScanChanges: Equatable, Sendable {
    public let added: [VideoItem]
    public let removed: [VideoItem]
    public let moved: [VideoMove]
    public let renamed: [VideoMove]
    public let modified: [VideoModification]

    public var isEmpty: Bool {
        added.isEmpty && removed.isEmpty && moved.isEmpty && renamed.isEmpty && modified.isEmpty
    }

    fileprivate init(previous: VideoScanSnapshot, next: VideoScanSnapshot) {
        let previousByPath = Dictionary(uniqueKeysWithValues: previous.items.map { ($0.url.path, $0) })
        let nextByPath = Dictionary(uniqueKeysWithValues: next.items.map { ($0.url.path, $0) })

        var additions = next.items.filter { previousByPath[$0.url.path] == nil }
        var removals = previous.items.filter { nextByPath[$0.url.path] == nil }
        let modifications = next.items.compactMap { nextItem -> VideoModification? in
            guard let previousItem = previousByPath[nextItem.url.path],
                  previousItem.size != nextItem.size || previousItem.modifiedAt != nextItem.modifiedAt else {
                return nil
            }

            return VideoModification(previous: previousItem, current: nextItem)
        }

        var moves: [VideoMove] = []
        var renames: [VideoMove] = []

        for previousItem in removals {
            guard let nextItem = additions.first(where: { $0.size == previousItem.size && $0.modifiedAt == previousItem.modifiedAt }) else {
                continue
            }

            let move = VideoMove(previous: previousItem, current: nextItem)
            if move.isRenameOnly {
                renames.append(move)
            } else {
                moves.append(move)
            }

            additions.removeAll { $0.url.path == nextItem.url.path }
            removals.removeAll { $0.url.path == previousItem.url.path }
        }

        self.added = additions.sortedByPath()
        self.removed = removals.sortedByPath()
        self.moved = moves.sortedByCurrentPath()
        self.renamed = renames.sortedByCurrentPath()
        self.modified = modifications.sorted {
            $0.current.url.path.localizedStandardCompare($1.current.url.path) == .orderedAscending
        }
    }
}

public struct VideoMove: Equatable, Sendable {
    public let previous: VideoItem
    public let current: VideoItem

    public var isRenameOnly: Bool {
        previous.url.deletingLastPathComponent().path == current.url.deletingLastPathComponent().path
            && previous.title != current.title
    }
}

public struct VideoModification: Equatable, Sendable {
    public let previous: VideoItem
    public let current: VideoItem
}

private extension Array where Element == VideoItem {
    func sortedByPath() -> [VideoItem] {
        sorted {
            $0.url.path.localizedStandardCompare($1.url.path) == .orderedAscending
        }
    }
}

private extension Array where Element == VideoMove {
    func sortedByCurrentPath() -> [VideoMove] {
        sorted {
            $0.current.url.path.localizedStandardCompare($1.current.url.path) == .orderedAscending
        }
    }
}
