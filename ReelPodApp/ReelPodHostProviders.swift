import KernelCore
import ProviderContentView
import ProviderPlugin
import ProviderRootView
import ProviderScene

/// App 域 Provider 注册与启动后接线（`HostManifest` 钩子）。
@MainActor
enum ReelPodHostProviders {
    static func register(in kernel: KernelCoreContainer) throws {
        // 同一实例按两个协议类型分别注册：宿主经 PluginProviding 查询聚合结果，
        // 插件经 PluginContributionProviding 在 onBoot 登记贡献。
        let pluginService = PluginContributionService(kernel: kernel)
        try kernel.registerProvider((any PluginProviding).self, pluginService)
        try kernel.registerProvider((any PluginContributionProviding).self, pluginService)

        // macOS 基线已注册 ContentViewProviding；iOS 基线没有，这里补上。
        if !kernel.isProviderRegistered((any ContentViewProviding).self) {
            try kernel.registerProvider((any ContentViewProviding).self, DefaultContentViewProviding())
        }

        // ReelPod 只有视频库一个场景；视频库插件据此决定是否登记资料库页。
        try kernel.registerProvider((any SceneProviding).self, ReelPodSceneProvider())
    }

    static func wire(_ kernel: KernelCoreContainer) {
        guard let root = kernel.resolveProvider((any RootViewProviding).self),
              let content = kernel.resolveProvider((any ContentViewProviding).self),
              let contributions = kernel.resolveProvider((any PluginProviding).self)
        else { return }

        func refreshTabs() {
            let tabs = contributions.getTabViews(reason: "ReelPodHost", demoMode: false)
            content.setTabs(
                tabs.enumerated().map { index, tab in
                    ContentTabItem(
                        id: "reelpod.tab.\(index)",
                        title: tab.label,
                        order: index,
                        content: tab.view
                    )
                }
            )
        }

        refreshTabs()
        root.setContentView(content.makeContentView())
        contributions.addObserver { _ in refreshTabs() }
    }
}

/// 固定为视频库场景的轻量场景 Provider。
@MainActor
final class ReelPodSceneProvider: SceneProviding {
    let scenes: [AppScene] = [.videos]
    private(set) var currentScene: AppScene? = .videos

    func setCurrentScene(_ scene: AppScene) {
        currentScene = scene
    }

    func restoreCurrentScene() {
        currentScene = .videos
    }
}
