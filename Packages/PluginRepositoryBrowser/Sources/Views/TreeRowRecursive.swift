#if canImport(AppKit)
import AppKit
#endif
import Foundation
import os
import KernelCore
import ReelPodSuperLogKit
import SwiftUI

struct TreeRowRecursive: View, SuperLog {
    public nonisolated static let emoji = "📁"
    public nonisolated static let author = "TreeRowRecursive"
    public nonisolated static let verbose = false
    public nonisolated static let logger = Logger(subsystem: "com.coffic.reelpod", category: "sidebar.tree.row")

    let node: RepositoryFileNode
    let depth: Int
    let kernel: KernelCoreContainer
    let currentlyPlayingURL: URL?
    let repositoryRootURL: URL
    @Binding var expandedPaths: Set<String>
    let onExpansionChanged: (String, Bool) -> Void

    @State private var isHovered: Bool = false

    private var isPlaying: Bool {
        currentlyPlayingURL == node.url
    }

    private var expansionPath: String {
        Self.relativePath(for: node.url, root: repositoryRootURL)
    }

    private var isExpanded: Bool {
        expandedPaths.contains(expansionPath)
    }

    private var isVideo: Bool {
        Self.isVideoFile(node.url)
    }

    private var fileBackground: Color {
        if isPlaying {
            return Color.accentColor.opacity(isHovered ? 0.2 : 0.15)
        }
        if isHovered {
            return Color.primary.opacity(0.06)
        }
        return Color.clear
    }

    var body: some View {
        if node.isDirectory {
            directoryView
        } else {
            fileView
        }
    }

    // MARK: - Directory Row

    private var directoryView: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Button {
                    toggleExpansion()
                } label: {
                    Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                        .font(.caption.weight(.medium))
                        .frame(width: 18, height: 18)
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)

                Label(node.name, systemImage: "folder.fill")
                    .font(.body)
                    .foregroundStyle(.primary)
            }
            .padding(.vertical, 5)
            .padding(.leading, CGFloat(depth) * 20 + 8)
            .padding(.trailing, 8)
            .background(
                RoundedRectangle(cornerRadius: 5)
                    .fill(isHovered ? Color.primary.opacity(0.06) : Color.clear)
            )
            .onHover { isHovered = $0 }
            .contentShape(RoundedRectangle(cornerRadius: 5))
            .onTapGesture(count: 2) {
                toggleExpansion()
            }
            .contextMenu {
                #if os(macOS)
                Button {
                    NSWorkspace.shared.activateFileViewerSelecting([node.url])
                } label: {
                    Label(String(localized: "Show in Finder", bundle: .module), systemImage: "folder")
                }
                #endif
            }

            if isExpanded, let children = node.childNodes {
                ForEach(children) { child in
                    TreeRowRecursive(
                        node: child,
                        depth: depth + 1,
                        kernel: kernel,
                        currentlyPlayingURL: currentlyPlayingURL,
                        repositoryRootURL: repositoryRootURL,
                        expandedPaths: $expandedPaths,
                        onExpansionChanged: onExpansionChanged
                    )
                }
            }
        }
        .onAppear { logAppear(isDirectory: true) }
    }

    // MARK: - File Row

    private var fileView: some View {
        Button {
            if isVideo {
                logTap(isVideo: true)
                kernel.playback?.play(url: node.url)
            } else {
                logTap(isVideo: false)
            }
        } label: {
            HStack(spacing: 6) {
                // Spacer to align with directory chevron
                Color.clear
                    .frame(width: 18, height: 18)

                Label {
                    Text(node.name)
                        .font(.body)
                        .lineLimit(1)
                        .truncationMode(.middle)
                } icon: {
                    Image(systemName: isVideo ? "play.rectangle" : "doc")
                        .foregroundStyle(isVideo ? .blue : .secondary)
                        .font(.body)
                }
                .foregroundStyle(isPlaying ? Color.accentColor : Color.primary)
            }
            .padding(.vertical, 5)
            .padding(.leading, CGFloat(depth) * 20 + 8)
            .padding(.trailing, 8)
            .background(
                RoundedRectangle(cornerRadius: 5)
                    .fill(fileBackground)
            )
            .overlay(alignment: .leading) {
                if isPlaying {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color.accentColor)
                        .frame(width: 3)
                        .padding(.vertical, 4)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 5))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("reelpod.file.\(node.name)")
        .onHover { isHovered = $0 }
        .contextMenu {
            #if os(macOS)
            Button {
                NSWorkspace.shared.activateFileViewerSelecting([node.url])
            } label: {
                Label(String(localized: "Show in Finder", bundle: .module), systemImage: "folder")
            }
            #endif
        }
        .onAppear { logAppear(isDirectory: false) }
    }

    // MARK: - Logging

    private func logAppear(isDirectory: Bool) {
        guard Self.verbose else { return }
        if isDirectory {
            Self.logger.info("\(Self.t)[\(node.name)] directory, depth: \(depth), childCount: \(node.children?.count ?? 0), isExpanded: \(isExpanded)")
        } else {
            Self.logger.info("\(Self.t)[\(node.name)] file, isVideo: \(isVideo), isPlaying: \(isPlaying), depth: \(depth)")
        }
    }

    private func logToggle() {
        guard Self.verbose else { return }
        Self.logger.info("\(Self.t)[\(node.name)] toggle expand: \(!isExpanded)")
    }

    private func toggleExpansion() {
        let nextValue = !isExpanded
        withAnimation(.easeInOut(duration: 0.15)) {
            updateExpansion(nextValue)
        }
        logToggle()
    }

    private func updateExpansion(_ isExpanded: Bool) {
        if isExpanded {
            expandedPaths.insert(expansionPath)
        } else {
            expandedPaths.remove(expansionPath)
        }
        onExpansionChanged(expansionPath, isExpanded)
    }

    private func logTap(isVideo: Bool) {
        guard Self.verbose else { return }
        Self.logger.info("\(Self.t)[\(node.name)] \(isVideo ? "video tapped" : "non-video tapped"), isPlaying: \(isPlaying)")
    }

    private static let videoExtensions: Set<String> = [
        "3gp", "avi", "m4v", "mkv", "mov", "mp4", "mpeg", "mpg", "webm"
    ]

    private static func isVideoFile(_ url: URL) -> Bool {
        let ext = url.pathExtension.lowercased()
        let result = videoExtensions.contains(ext)
        if Self.verbose {
            Self.logger.info("\(Self.t)[\(url.lastPathComponent)] isVideo(\(ext)): \(result)")
        }
        return result
    }

    private static func relativePath(for url: URL, root: URL) -> String {
        let rootPath = root.standardizedFileURL.path
        let path = url.standardizedFileURL.path
        let prefix = rootPath.hasSuffix("/") ? rootPath : "\(rootPath)/"

        if path.hasPrefix(prefix) {
            return String(path.dropFirst(prefix.count))
        }
        return path
    }
}
