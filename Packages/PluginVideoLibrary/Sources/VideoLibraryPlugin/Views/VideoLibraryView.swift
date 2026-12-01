import Foundation
import os
import KernelCore
import ProviderReelPod
import ReelPodSuperLogKit
import SwiftUI

/// iOS-style video library view showing videos grouped by folder.
public struct VideoLibraryView: View, SuperLog {
    public nonisolated static let emoji = "🎬"
    public nonisolated static let author = "VideoLibraryView"
    public nonisolated static let verbose = true
    public nonisolated static let logger = Logger(subsystem: "com.coffic.reelpod", category: "video-library.view")

    let kernel: KernelCoreContainer
    @State private var nodes: [LibraryNode] = []
    @State private var expandedFolders: Set<URL> = []

    public init(kernel: KernelCoreContainer) {
        self.kernel = kernel
    }

    private var currentlyPlayingURL: URL? {
        kernel.playback?.currentItemURL
    }

    public var body: some View {
        Group {
            if !kernel.isRepositoryAvailable {
                iCloudRequiredView
            } else if nodes.isEmpty {
                emptyView
            } else {
                nodeList
            }
        }
        .task { reloadLibrary() }
    }

    @ViewBuilder
    private var iCloudRequiredView: some View {
        ContentUnavailableView {
            Label(String(localized: "iCloud Required", bundle: .module), systemImage: "icloud.slash")
        } description: {
            Text(String(localized: "Please sign in to iCloud to continue.", bundle: .module))
        }
    }

    @ViewBuilder
    private var emptyView: some View {
        ContentUnavailableView {
            Label(String(localized: "No Videos", bundle: .module), systemImage: "film")
        } description: {
            Text(String(localized: "This folder does not contain any videos yet.", bundle: .module))
        }
    }

    @ViewBuilder
    private var nodeList: some View {
        List {
            ForEach(nodes) { node in
                LibraryNodeRow(
                    node: node,
                    depth: 0,
                    kernel: kernel,
                    expandedFolders: $expandedFolders,
                    currentlyPlayingURL: currentlyPlayingURL
                )
            }
        }
        #if os(iOS)
        .listStyle(.insetGrouped)
        #else
        .listStyle(.inset)
        #endif
        .accessibilityIdentifier("reelpod.videoLibrary")
    }

    private func reloadLibrary() {
        guard let url = kernel.repositoryManager?.repositoryURL else {
            if Self.verbose {
                Self.logger.info("\(Self.t)仓库 URL 为空，正在清空节点")
            }
            nodes = []
            return
        }
        if Self.verbose {
            Self.logger.info("\(Self.t)正在加载视频库: \(url.path)")
        }
        nodes = LibraryLoader.loadNodes(from: url)
        if Self.verbose {
            Self.logger.info("\(Self.t)已加载 \(nodes.count) 个根节点")
        }
    }
}

// MARK: - Library Node

struct LibraryNode: Identifiable, Hashable {
    let url: URL
    let name: String
    let isDirectory: Bool
    var children: [LibraryNode]

    var id: String { url.standardizedFileURL.path }
}

// MARK: - Library Loader

enum LibraryLoader {
    private static let videoExtensions: Set<String> = [
        "3gp", "avi", "m4v", "mkv", "mov", "mp4", "mpeg", "mpg", "webm"
    ]

    static func loadNodes(from root: URL) -> [LibraryNode] {
        buildNodes(in: root)
    }

    private static func buildNodes(in directoryURL: URL) -> [LibraryNode] {
        let fm = FileManager.default
        let keys: [URLResourceKey] = [.isDirectoryKey, .isRegularFileKey]
        guard let urls = try? fm.contentsOfDirectory(
            at: directoryURL,
            includingPropertiesForKeys: keys,
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else {
            return []
        }

        var nodes: [LibraryNode] = []
        for url in urls {
            let values = try? url.resourceValues(forKeys: Set(keys))
            let isDir = values?.isDirectory == true
            let isFile = values?.isRegularFile == true
            guard isDir || isFile else { continue }

            if isDir {
                let children = buildNodes(in: url)
                nodes.append(LibraryNode(url: url, name: url.lastPathComponent, isDirectory: true, children: children))
            } else if isVideo(url) {
                nodes.append(LibraryNode(url: url, name: url.lastPathComponent, isDirectory: false, children: []))
            }
        }

        return nodes.sorted { lhs, rhs in
            if lhs.isDirectory != rhs.isDirectory { return lhs.isDirectory }
            return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
        }
    }

    private static func isVideo(_ url: URL) -> Bool {
        videoExtensions.contains(url.pathExtension.lowercased())
    }
}

// MARK: - Library Node Row

private struct LibraryNodeRow: View {
    let node: LibraryNode
    let depth: Int
    let kernel: KernelCoreContainer
    @Binding var expandedFolders: Set<URL>
    let currentlyPlayingURL: URL?

    var body: some View {
        if node.isDirectory {
            folderRow
        } else {
            videoRow
        }
    }

    private var folderRow: some View {
        let isExpanded = Binding(
            get: { expandedFolders.contains(node.url) },
            set: { newValue in
                if newValue { expandedFolders.insert(node.url) }
                else { expandedFolders.remove(node.url) }
            }
        )
        return DisclosureGroup(isExpanded: isExpanded) {
            ForEach(node.children) { child in
                LibraryNodeRow(
                    node: child,
                    depth: depth + 1,
                    kernel: kernel,
                    expandedFolders: $expandedFolders,
                    currentlyPlayingURL: currentlyPlayingURL
                )
            }
        } label: {
            Label(node.name, systemImage: "folder.fill")
                .font(.subheadline)
        }
    }

    private var videoRow: some View {
        let isPlaying = currentlyPlayingURL == node.url
        return Button {
            kernel.playback?.play(url: node.url)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "play.rectangle.fill")
                    .foregroundStyle(isPlaying ? Color.accentColor : Color.secondary)

                Text(node.name)
                    .font(.subheadline)
                    .foregroundStyle(isPlaying ? Color.accentColor : .primary)
                    .lineLimit(2)

                Spacer()

                if isPlaying {
                    Image(systemName: "speaker.wave.2.fill")
                        .foregroundStyle(Color.accentColor)
                        .symbolEffect(.variableColor.iterative)
                }
            }
            .padding(.vertical, 4)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("reelpod.video.\(node.name)")
    }
}
