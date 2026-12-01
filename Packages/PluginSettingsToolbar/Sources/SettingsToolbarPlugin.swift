#if os(macOS)
import KernelCore
import LumiUI
import ProviderReelPod
import SwiftUI

/// Plugin that adds a Settings button to the toolbar.
@MainActor
public final class SettingsToolbarPluginImpl: SuperPlugin, ToolbarContributing {
    public nonisolated let id = "settings-toolbar"
    public nonisolated let order = 950
    public nonisolated let displayName = "Settings Toolbar"
    public nonisolated var metadata: PluginMetadata {
        PluginMetadata(id: id, name: displayName, category: .system)
    }

    public init() {}

    public func toolbarContributions(context: ToolbarContributionContext) -> [ToolbarContribution] {
        [
            ToolbarContribution(id: "\(id).toolbar") {
                SettingsToolbarButton()
            }
        ]
    }
}

private struct SettingsToolbarButton: View {
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        AppIconButton(systemImage: "gearshape") {
            openWindow(id: "reelpod.settings")
        }
        .accessibilityIdentifier("reelpod.settings")
        .help("Settings")
    }
}
#endif
