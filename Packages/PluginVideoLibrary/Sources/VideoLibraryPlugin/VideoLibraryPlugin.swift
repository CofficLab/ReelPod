import Foundation
import os
import KernelCore
import ProviderReelPod
import ReelPodSuperLogKit
import SwiftUI

/// iOS plugin that provides a video library browser in the sidebar.
@MainActor
public final class VideoLibraryPluginImpl: SuperPlugin, SidebarProviding, SuperLog {
    public nonisolated static let emoji = "🎬"
    public nonisolated static let author = "VideoLibraryPluginImpl"
    public nonisolated static let verbose = false
    public nonisolated static let logger = Logger(subsystem: "com.coffic.reelpod", category: "plugin.video-library")

    public nonisolated let id = "video-library"
    public nonisolated let order = 250
    public nonisolated let displayName = "Videos"
    public nonisolated var metadata: PluginMetadata {
        PluginMetadata(id: id, name: displayName, category: .general)
    }

    private var _contributions: [SidebarContribution] = []

    public init() {}

    public func onBoot(kernel: KernelCoreContainer) throws {
        if Self.verbose {
            Self.logger.info("\(Self.t)Registering video library plugin")
        }

        let sidebar = VideoLibraryView(kernel: kernel)
        _contributions = [SidebarContribution(
            id: id,
            title: displayName,
            iconName: "film",
            view: AnyView(sidebar)
        )]

        if Self.verbose {
            Self.logger.info("\(Self.t)Sidebar contribution registered")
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
