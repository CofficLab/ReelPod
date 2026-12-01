import SwiftUI

// MARK: - ReelPodPlugin Protocol

/// The base protocol every ReelPod plugin conforms to.
///
/// Plugins contribute UI and behavior through `ReelPodPluginContext`.
/// The app shell (`AppLayoutView`) composes those contributions.
public protocol ReelPodPlugin: Actor {
    static var shared: Self { get }
    static var metadata: PluginMetadata { get }

    nonisolated var id: String { get }
    nonisolated var label: String { get }
    nonisolated var title: String { get }
    nonisolated var description: String { get }
    nonisolated var iconName: String { get }

    static var order: Int { get }
    static var shouldRegister: Bool { get }

    // MARK: – UI Contribution Points

    @MainActor func sidebarContent(context: ReelPodPluginContext) -> AnyView?
    @MainActor func detailContent(context: ReelPodPluginContext) -> AnyView?
    @MainActor func playerContent(context: ReelPodPluginContext) -> AnyView?
    @MainActor func homeContent(context: ReelPodPluginContext) -> AnyView?
    @MainActor func toolbarItems(context: ReelPodPluginContext) -> [ReelPodToolbarItem]
    @MainActor func statusBarItems(context: ReelPodPluginContext) -> [ReelPodStatusBarItem]
    @MainActor func settingsSections(context: ReelPodPluginContext) -> [AnyView]
    @MainActor func settingsSheet(context: ReelPodPluginContext, pluginSections: [AnyView]) -> AnyView?
    @MainActor func wrapRoot(context: ReelPodPluginContext, content: AnyView) -> AnyView

    // MARK: – Lifecycle

    nonisolated func onRegister()
    nonisolated func onEnable()
    nonisolated func onDisable()
}

// MARK: – Default Implementations

public extension ReelPodPlugin {
    nonisolated var id: String { Self.metadata.id }
    nonisolated var label: String { Self.metadata.id }
    nonisolated var title: String { Self.metadata.displayName }
    nonisolated var description: String { Self.metadata.description }
    nonisolated var iconName: String { Self.metadata.iconName }
    static var order: Int { metadata.order }
    static var shouldRegister: Bool { metadata.shouldRegister }

    @MainActor func sidebarContent(context: ReelPodPluginContext) -> AnyView? { nil }
    @MainActor func detailContent(context: ReelPodPluginContext) -> AnyView? { nil }
    @MainActor func playerContent(context: ReelPodPluginContext) -> AnyView? { nil }
    @MainActor func homeContent(context: ReelPodPluginContext) -> AnyView? { nil }
    @MainActor func toolbarItems(context: ReelPodPluginContext) -> [ReelPodToolbarItem] { [] }
    @MainActor func statusBarItems(context: ReelPodPluginContext) -> [ReelPodStatusBarItem] { [] }
    @MainActor func settingsSections(context: ReelPodPluginContext) -> [AnyView] { [] }
    @MainActor func settingsSheet(context: ReelPodPluginContext, pluginSections: [AnyView]) -> AnyView? { nil }
    @MainActor func wrapRoot(context: ReelPodPluginContext, content: AnyView) -> AnyView { content }

    nonisolated func onRegister() {}
    nonisolated func onEnable() {}
    nonisolated func onDisable() {}
}
