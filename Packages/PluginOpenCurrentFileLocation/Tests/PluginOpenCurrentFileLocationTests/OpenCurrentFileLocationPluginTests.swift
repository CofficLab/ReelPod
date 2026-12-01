import Foundation
import KernelCore
import ProviderReelPod
import SwiftUI
import Testing

@testable import PluginOpenCurrentFileLocation

/// 打开当前文件位置插件：向宿主工具栏贡献按钮
@Suite("OpenCurrentFileLocationPluginImpl / 打开当前文件位置插件", .serialized)
@MainActor
struct OpenCurrentFileLocationPluginTests {
    @Test("插件元信息稳定")
    func pluginMetadataIsStable() {
        let plugin = OpenCurrentFileLocationPluginImpl()

        #expect(plugin.id == "open-current-file-location")
        #expect(plugin.order == 900)
        #expect(plugin.displayName == "Open Current File Location")
        #expect(plugin.metadata.id == "open-current-file-location")
        #expect(plugin.metadata.category == .integration)
    }

    @Test("贡献唯一的工具栏项")
    func contributesSingleToolbarItem() {
        let plugin = OpenCurrentFileLocationPluginImpl()
        let context = ToolbarContributionContext(kernel: KernelCoreContainer())

        let contributions = plugin.toolbarContributions(context: context)

        #expect(contributions.count == 1)
        #expect(contributions.first?.id == "open-current-file-location.toolbar")
    }

    @Test("贡献的视图可以构建")
    func contributionViewCanBeBuilt() {
        let plugin = OpenCurrentFileLocationPluginImpl()
        let context = ToolbarContributionContext(kernel: KernelCoreContainer())

        let contributions = plugin.toolbarContributions(context: context)
        let view = contributions.first?.makeView()

        #expect(view != nil)
        #expect(type(of: view!) == AnyView.self)
    }
}
