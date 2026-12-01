import Foundation
#if canImport(AppKit)
import AppKit
#endif
import os
import KernelCore
import LumiUI
import ProviderSettingView
import ProviderReelPod
import ReelPodSuperLogKit
import SwiftUI

/// Plugin that contributes a repository file-tree browser in the sidebar.
@MainActor
public final class RepositoryBrowserPluginImpl: SuperPlugin, SidebarProviding, SuperLog {
    public nonisolated static let emoji = "📁"
    public nonisolated static let author = "RepositoryBrowserPluginImpl"
    public nonisolated static let verbose = false
    public nonisolated static let logger = Logger(subsystem: "com.coffic.reelpod", category: "plugin.repository-browser")

    public nonisolated let id = "repository-browser"
    public nonisolated let order = 250
    public nonisolated let displayName = String(localized: "Files", bundle: .module)
    public nonisolated let dependencies = ["storage", "repository", "settings"]
    public nonisolated var metadata: PluginMetadata {
        PluginMetadata(id: id, name: displayName, category: .project)
    }

    private var _contributions: [SidebarContribution] = []

    public init() {}

    public func onBoot(kernel: KernelCoreContainer) throws {
        if Self.verbose {
            Self.logger.info("\(Self.t)Registering repository browser plugin")
        }

        let stateStore = kernel.storage.map { storage in
            RepositoryBrowserStateStore(pluginDirectory: storage.pluginDataDirectory(for: id))
        }
        let sidebar = TreeSidebar(kernel: kernel, stateStore: stateStore)
        _contributions = [SidebarContribution(
            id: id,
            title: displayName,
            iconName: "folder",
            view: AnyView(sidebar)
        )]

        if Self.verbose {
            Self.logger.info("\(Self.t)Sidebar contribution registered")
        }

        if let settings = kernel.resolveProvider((any SettingViewProviding).self) {
            let item = SettingEntryItem(
                id: "repository-browser.settings",
                title: String(localized: "File Browser", bundle: .module),
                systemImage: "folder",
                order: 20
            ) {
                RepositoryBrowserSettingsView(kernel: kernel, pluginID: self.id)
            }
            settings.addEntries([item])
            try kernel.trackContribution {
                settings.removeEntries(ids: [item.id])
            }
        }
    }

    public func onShutdown(kernel: KernelCoreContainer) throws {
        _contributions.removeAll()
    }

    // MARK: SidebarProviding

    public var contributions: [SidebarContribution] {
        _contributions
    }

}

private struct RepositoryBrowserSettingsView: View {
    let kernel: KernelCoreContainer
    let pluginID: String

    private var dataDirectory: URL? {
        kernel.storage?.pluginDataDirectory(for: pluginID)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            VStack(alignment: .leading, spacing: 12) {
                Text(String(localized: "File Browser", bundle: .module))
                    .font(.title2)
                    .fontWeight(.semibold)

                Text(String(localized: "Manage local state saved by the file browser plugin.", bundle: .module))
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 12) {
                Text(String(localized: "Plugin Data Directory", bundle: .module))
                    .font(.title3)
                    .fontWeight(.semibold)

                HStack(spacing: 12) {
                    Image(systemName: "internaldrive")
                        .foregroundStyle(Color.accentColor)

                    Text(dataDirectory?.path ?? String(localized: "Storage is unavailable.", bundle: .module))
                        .font(.system(.body, design: .monospaced))
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .foregroundStyle(dataDirectory == nil ? .secondary : .primary)

                    Spacer()

                    AppButton(
                        String(localized: "Open", bundle: .module),
                        systemImage: "folder",
                        style: .secondary,
                        size: .small
                    ) {
                        openDataDirectory()
                    }
                    .disabled(dataDirectory == nil)
                }
                .padding(12)
                .background(controlBackgroundColor)
                .cornerRadius(8)
            }

            Spacer()
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    /// 与主题无关的控件背景色（macOS 用 NSColor 控制背景，iOS 用系统次级背景）。
    private var controlBackgroundColor: Color {
        #if os(macOS)
        Color(nsColor: .controlBackgroundColor)
        #else
        Color(.secondarySystemBackground)
        #endif
    }

    private func openDataDirectory() {
        guard let dataDirectory else { return }
        #if os(macOS)
        NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: dataDirectory.path)
        #endif
    }
}
