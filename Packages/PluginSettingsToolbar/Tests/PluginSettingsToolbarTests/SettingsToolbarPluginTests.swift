import Foundation
import KernelCore
import ProviderReelPod
import SwiftUI
import Testing

@testable import PluginSettingsToolbar

/// 设置工具栏插件：向宿主工具栏贡献设置按钮
@Suite("SettingsToolbarPluginImpl / 设置工具栏插件", .serialized)
@MainActor
struct SettingsToolbarPluginTests {
    @Test("插件元信息稳定")
    func pluginMetadataIsStable() {
        let plugin = SettingsToolbarPluginImpl()

        #expect(plugin.id == "settings-toolbar")
        #expect(plugin.order == 950)
        #expect(plugin.displayName == "Settings Toolbar")
        #expect(plugin.metadata.id == "settings-toolbar")
        #expect(plugin.metadata.category == .system)
    }

    @Test("贡献唯一的工具栏项")
    func contributesSingleToolbarItem() {
        let plugin = SettingsToolbarPluginImpl()
        let context = ToolbarContributionContext(kernel: KernelCoreContainer())

        let contributions = plugin.toolbarContributions(context: context)

        #expect(contributions.count == 1)
        #expect(contributions.first?.id == "settings-toolbar.toolbar")
    }

    @Test("贡献的视图可以构建")
    func contributionViewCanBeBuilt() {
        let plugin = SettingsToolbarPluginImpl()
        let context = ToolbarContributionContext(kernel: KernelCoreContainer())

        let contributions = plugin.toolbarContributions(context: context)
        let view = contributions.first?.makeView()

        #expect(view != nil)
        #expect(type(of: view!) == AnyView.self)
    }
}
