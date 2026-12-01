#if os(macOS)
import LumiFactory
import SwiftUI

/// macOS 场景壳：保留迁移前的窗口拓扑与外观。
/// - 主窗口 WindowGroup + `.automatic` 标题栏（NavigationSplitView 自带标题）；
/// - 设置用普通 Window 场景（而非 Settings 场景），避免系统额外注入边距；
/// - ⌘, 与插件命令（含主题顶层菜单）由共享 HostCommands 提供。
/// delegate adaptor 与启动器注入在 @main 根 App（ReelPodApp）上完成。
struct ReelPodMacApp: App {
    var body: some Scene {
        WindowGroup("ReelPod", id: ReelPodManifest.mainWindowID) {
            ReelPodMacRootView(bootstrapper: ReelPodAssembly.bootstrapper)
        }
        .windowStyle(.automatic)
        .defaultSize(width: 1180, height: 760)
        .commands {
            CommandGroup(replacing: .newItem) {}
            HostCommands(bootstrapper: ReelPodAssembly.bootstrapper)
        }

        Window("设置", id: ReelPodManifest.settingsWindowID) {
            ReelPodSettingsRootView(bootstrapper: ReelPodAssembly.bootstrapper)
        }
        .windowStyle(.hiddenTitleBar)
        .windowToolbarStyle(.unified(showsTitle: false))
        .defaultSize(width: 960, height: 520)
    }
}
#endif