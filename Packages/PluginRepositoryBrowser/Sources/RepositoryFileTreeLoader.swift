import Foundation
import os
import ReelPodSuperLogKit

struct RepositoryFileNode: Identifiable, Hashable {
    let url: URL
    let name: String
    let isDirectory: Bool
    var children: [RepositoryFileNode]?
    var isExpanded: Bool

    var id: String { url.standardizedFileURL.path }

    var childNodes: [RepositoryFileNode]? {
        isDirectory ? (children ?? []) : nil
    }
}

enum RepositoryFileTreeLoader: SuperLog {
    public nonisolated static let emoji = "📁"
    public nonisolated static let author = "RepositoryFileTreeLoader"
    public nonisolated static let verbose = false
    public nonisolated static let logger = Logger(subsystem: "com.coffic.reelpod", category: "tree.loader")

    private static let resourceKeys: Set<URLResourceKey> = [.isDirectoryKey, .isRegularFileKey]

    private static let videoExtensions: Set<String> = [
        "3gp", "avi", "m4v", "mkv", "mov", "mp4", "mpeg", "mpg", "webm"
    ]

    static func loadTree(at root: URL) -> [RepositoryFileNode] {
        if Self.verbose {
            Self.logger.info("\(Self.t)loadTree root: \(root.path)")
        }
        let nodes = buildNodes(in: root)
        if Self.verbose {
            Self.logger.info("\(Self.t)loadTree result: \(nodes.count) root nodes")
        }
        return nodes
    }

    private static func buildNodes(in directoryURL: URL) -> [RepositoryFileNode] {
        let fileManager = FileManager.default
        guard let urls = try? fileManager.contentsOfDirectory(
            at: directoryURL,
            includingPropertiesForKeys: Array(resourceKeys),
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else {
            Self.logger.warning("\(Self.t)Failed to read directory: \(directoryURL.path)")
            return []
        }

        if Self.verbose {
            Self.logger.info("\(Self.t)[\(directoryURL.lastPathComponent)] reading \(urls.count) entries")
        }

        var nodes: [RepositoryFileNode] = []
        var dirCount = 0
        var fileCount = 0
        var videoCount = 0

        for url in urls {
            let values = try? url.resourceValues(forKeys: resourceKeys)
            let isDirectory = values?.isDirectory == true
            let isRegularFile = values?.isRegularFile == true
            guard isDirectory || isRegularFile else {
                if Self.verbose {
                    Self.logger.info("\(Self.t)  [skip] \(url.lastPathComponent): not a regular file or directory")
                }
                continue
            }

            if isDirectory {
                if Self.verbose {
                    Self.logger.info("\(Self.t)  [dir]  \(url.lastPathComponent)/")
                }
                let childNodes = buildNodes(in: url)
                nodes.append(RepositoryFileNode(
                    url: url,
                    name: url.lastPathComponent,
                    isDirectory: true,
                    children: childNodes,
                    isExpanded: false
                ))
                dirCount += 1
            } else {
                let ext = url.pathExtension.lowercased()
                let isVideo = videoExtensions.contains(ext)
                if isVideo {
                    videoCount += 1
                    if Self.verbose {
                        Self.logger.info("\(Self.t)  [video] \(url.lastPathComponent)")
                    }
                } else {
                    if Self.verbose {
                        Self.logger.info("\(Self.t)  [file]  \(url.lastPathComponent) (.\(ext))")
                    }
                }
                nodes.append(RepositoryFileNode(
                    url: url,
                    name: url.lastPathComponent,
                    isDirectory: false,
                    children: nil,
                    isExpanded: false
                ))
                fileCount += 1
            }
        }

        let sorted = sortNodes(nodes)
        if Self.verbose {
            Self.logger.info("\(Self.t)[\(directoryURL.lastPathComponent)] -> dirs: \(dirCount), files: \(fileCount), videos: \(videoCount), total: \(sorted.count)")
        }
        return sorted
    }

    private static func sortNodes(_ nodes: [RepositoryFileNode]) -> [RepositoryFileNode] {
        nodes.sorted { lhs, rhs in
            if lhs.isDirectory != rhs.isDirectory {
                return lhs.isDirectory
            }
            return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
        }
    }
}
