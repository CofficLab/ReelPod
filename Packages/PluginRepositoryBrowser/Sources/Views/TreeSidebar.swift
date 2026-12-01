import Foundation
import os
import ReelPodDomain
import KernelCore
import LumiUI
import ProviderReelPod
import ReelPodSuperLogKit
import SwiftUI

public struct TreeSidebar: View, SuperLog {
    public nonisolated static let emoji = "📁"
    public nonisolated static let author = "TreeSidebar"
    public nonisolated static let verbose = false
    public nonisolated static let logger = Logger(subsystem: "com.coffic.reelpod", category: "sidebar.tree")

    let kernel: KernelCoreContainer
    @State private var nodes: [RepositoryFileNode] = []
    @State private var expandedPaths: Set<String> = []

    private let stateStore: RepositoryBrowserStateStore?

    init(kernel: KernelCoreContainer, stateStore: RepositoryBrowserStateStore? = nil) {
        self.kernel = kernel
        self.stateStore = stateStore
    }

    private var currentlyPlayingURL: URL? {
        kernel.playback?.currentItemURL
    }

    public var body: some View {
        rootView
            .task { reloadTree() }
            .onChange(of: currentlyPlayingURL) { _, newURL in
                logPlaybackChanged(newURL: newURL)
            }
    }

    @ViewBuilder
    private var rootView: some View {
        if !kernel.isRepositoryAvailable {
            iCloudRequiredView
        } else if let url = kernel.repositoryManager?.repositoryURL {
            repositoryView(url: url)
        } else {
            noRepositoryView
        }
    }

    @ViewBuilder
    private var iCloudRequiredView: some View {
        ContentUnavailableView {
            Label(String(localized: "iCloud Required", bundle: .module), systemImage: "icloud.slash")
        } description: {
            Text(String(localized: "Please sign in to iCloud to continue.", bundle: .module))
        } actions: {
            AppButton(String(localized: "Open Settings", bundle: .module), style: .primary, size: .small) {
                OpenSystemSettings.iCloud()
            }
        }
        .onAppear { logStorageUnavailable() }
    }

    @ViewBuilder
    private func repositoryView(url: URL) -> some View {
        List {
            Section {
                Label(url.lastPathComponent, systemImage: "externaldrive")
                    .font(.headline)
                    .foregroundStyle(.primary)
                    .padding(.vertical, 2)
            }

            if nodes.isEmpty {
                ContentUnavailableView(
                    String(localized: "Empty Repository", bundle: .module),
                    systemImage: "folder",
                    description: Text(String(localized: "This folder does not contain any files yet.", bundle: .module))
                )
            } else {
                ForEach(nodes) { node in
                    TreeRowRecursive(
                        node: node,
                        depth: 0,
                        kernel: kernel,
                        currentlyPlayingURL: currentlyPlayingURL,
                        repositoryRootURL: url,
                        expandedPaths: $expandedPaths,
                        onExpansionChanged: { path, isExpanded in
                            stateStore?.setExpanded(isExpanded, path: path, for: url)
                        }
                    )
                }
            }
        }
        .listStyle(.sidebar)
        .accessibilityIdentifier("reelpod.repositoryFileTree")
        .onAppear { logRepositoryAvailable(url: url, nodeCount: nodes.count) }
    }

    @ViewBuilder
    private var noRepositoryView: some View {
        ContentUnavailableView {
            Label(String(localized: "No Repository", bundle: .module), systemImage: "folder.badge.questionmark")
        } description: {
            Text(String(localized: "Choose or create a repository to browse its files.", bundle: .module))
        }
        .onAppear { logNoRepository() }
    }

    // MARK: - Tree Loading

    private func reloadTree() {
        logReloadBegin()
        guard let url = kernel.repositoryManager?.repositoryURL else {
            if Self.verbose {
                Self.logger.info("\(Self.t)reloadTree: repositoryURL is nil, clearing nodes")
            }
            nodes = []
            return
        }
        if Self.verbose {
            Self.logger.info("\(Self.t)reloadTree: calling RepositoryFileTreeLoader.loadTree(at: \(url.path))")
        }
        expandedPaths = stateStore?.expandedPaths(for: url) ?? []
        let loaded = RepositoryFileTreeLoader.loadTree(at: url)
        if Self.verbose {
            Self.logger.info("\(Self.t)reloadTree: loadTree returned \(loaded.count) nodes")
            for (i, node) in loaded.enumerated() {
                Self.logger.info("\(Self.t)reloadTree: node[\(i)] = \(node.name) (dir: \(node.isDirectory), url: \(node.url.path))")
            }
        }
        nodes = loaded
        logReloadEnd(nodeCount: nodes.count)
    }

    // MARK: - Logging

    private func logStorageUnavailable() {
        guard Self.verbose else { return }
        Self.logger.info("\(Self.t)iCloud not available, showing iCloud Required view")
    }

    private func logRepositoryAvailable(url: URL, nodeCount: Int) {
        guard Self.verbose else { return }
        Self.logger.info("\(Self.t)Repository available: \(url.lastPathComponent), nodes: \(nodeCount)")
        if nodeCount == 0 {
            Self.logger.info("\(Self.t)Repository is empty")
        } else {
            Self.logger.info("\(Self.t)Rendering \(nodeCount) root node(s)")
        }
    }

    private func logNoRepository() {
        guard Self.verbose else { return }
        Self.logger.info("\(Self.t)Repository URL nil, showing No Repository view")
    }

    private func logReloadBegin() {
        guard Self.verbose else { return }
        Self.logger.info("\(Self.t)reloadTree called, isStorageAvailable: \(kernel.isRepositoryAvailable)")
    }

    private func logReloadEnd(nodeCount: Int) {
        guard Self.verbose else { return }
        Self.logger.info("\(Self.t)Tree loaded, root node count: \(nodeCount)")
    }

    private func logPlaybackChanged(newURL: URL?) {
        guard Self.verbose else { return }
        Self.logger.info("\(Self.t)Currently playing URL changed: \(newURL?.lastPathComponent ?? "nil")")
    }
}
