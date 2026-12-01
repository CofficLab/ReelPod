import ReelPodDomain
import Foundation

public struct VideoDuplicateGroup: Identifiable, Hashable, Sendable {
    public let identityKey: String
    public let items: [VideoItem]

    public var id: String { identityKey }

    public var title: String {
        items.first?.title ?? String(localized: "Possible Duplicate", bundle: .module)
    }

    public var subtitle: String {
        let count = items.count
        return "\(count) files • \(formattedTotalSize)"
    }

    public var totalSize: Int64 {
        items.reduce(0) { $0 + $1.size }
    }

    var formattedTotalSize: String {
        ByteCountFormatter.string(fromByteCount: totalSize, countStyle: .file)
    }
}

public enum VideoDuplicateDetector {
    public static func groups(in items: [VideoItem]) -> [VideoDuplicateGroup] {
        let grouped = Dictionary(grouping: items) { item in
            VideoProgressRepo.identityKey(for: item)
        }

        return grouped
            .filter { _, items in items.count > 1 }
            .map { key, items in
                VideoDuplicateGroup(
                    identityKey: key,
                    items: items.sorted { lhs, rhs in
                        lhs.url.path.localizedStandardCompare(rhs.url.path) == .orderedAscending
                    }
                )
            }
            .sorted { lhs, rhs in
                if lhs.items.count != rhs.items.count {
                    return lhs.items.count > rhs.items.count
                }

                if lhs.totalSize != rhs.totalSize {
                    return lhs.totalSize > rhs.totalSize
                }

                return lhs.title.localizedStandardCompare(rhs.title) == .orderedAscending
            }
    }
}
