import OSLog
import ReelPodCoreKit
import SwiftUI

/// Discovers plugins and aggregates their context-based contributions.
///
/// In the new architecture, plugins are ``SuperPlugin`` implementations registered
/// through the kernel's built-in plugin manager. This service is kept as a facade for
/// UI-layer code that expects a plugin-driven contribution model; currently
/// it holds an empty plugin list until old ``ReelPodPlugin`` plugins are migrated.
@MainActor
public final class PluginService: ObservableObject {
    nonisolated public static let emoji = "🧩"

    /// All registered plugins (empty until old ReelPodPlugin plugins are migrated
    /// to the new SuperPlugin architecture).
    @Published public private(set) var plugins: [Any] = []

    public init() {}

    /// Detail content contributed by the active plugin.
    public func detailContent(context: ReelPodPluginContext) async -> AnyView? {
        nil
    }

    /// Player content contributed by the active plugin.
    public func playerContent(context: ReelPodPluginContext) async -> AnyView? {
        nil
    }

    /// Toolbar items contributed by all plugins.
    public func toolbarItems(context: ReelPodPluginContext) async -> [ReelPodToolbarItem] {
        []
    }

    /// Status bar items contributed by all plugins.
    public func statusBarItems(context: ReelPodPluginContext) async -> [ReelPodStatusBarItem] {
        []
    }

    /// Settings sections contributed by all plugins.
    public func settingsSections(context: ReelPodPluginContext) async -> [AnyView] {
        []
    }

    /// Settings sheet contributed by the active plugin.
    public func settingsSheet(
        context: ReelPodPluginContext,
        pluginSections: [AnyView]
    ) async -> AnyView? {
        nil
    }

    /// Wraps root content with plugin contributions (e.g. onboarding wrappers).
    public func wrapRoot(context: ReelPodPluginContext, content: AnyView) async -> AnyView {
        content
    }
}
