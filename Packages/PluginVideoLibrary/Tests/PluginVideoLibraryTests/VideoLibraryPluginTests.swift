import Foundation
import KernelCore
import ProviderReelPod
import Testing

@testable import PluginVideoLibrary

/// 视频库插件：侧边栏贡献与元信息
@Suite("VideoLibraryPluginImpl / 视频库插件", .serialized)
@MainActor
struct VideoLibraryPluginTests {
    @Test("插件元信息稳定")
    func metadataIsStable() {
        let plugin = VideoLibraryPluginImpl()

        #expect(plugin.id == "video-library")
        #expect(plugin.order == 250)
        #expect(plugin.displayName == "Videos")
        #expect(plugin.metadata.id == "video-library")
        #expect(plugin.metadata.name == "Videos")
        #expect(plugin.metadata.category == .general)
    }

    @Test("日志元信息稳定")
    func superLogMetadataIsStable() {
        #expect(VideoLibraryPluginImpl.emoji == "🎬")
        #expect(VideoLibraryPluginImpl.author == "VideoLibraryPluginImpl")
        #expect(VideoLibraryPluginImpl.verbose == false)
    }

    @Test("未启动时没有侧边栏贡献")
    func contributionsAreEmptyBeforeBoot() {
        let plugin = VideoLibraryPluginImpl()

        #expect(plugin.contributions.isEmpty)
    }

    @Test("启动后贡献唯一的视频库侧边栏项")
    func bootContributesSingleSidebarItem() throws {
        let kernel = KernelCoreContainer()
        let plugin = VideoLibraryPluginImpl()

        try kernel.start(plugins: [plugin])

        #expect(plugin.contributions.count == 1)
        let contribution = plugin.contributions.first
        #expect(contribution?.id == "video-library")
        #expect(contribution?.title == "Videos")
        #expect(contribution?.iconName == "film")
    }

    @Test("关闭后撤回侧边栏贡献")
    func shutdownClearsContributions() throws {
        let kernel = KernelCoreContainer()
        let plugin = VideoLibraryPluginImpl()

        try kernel.start(plugins: [plugin])
        #expect(plugin.contributions.count == 1)

        try kernel.stop()

        #expect(plugin.contributions.isEmpty)
    }
}
