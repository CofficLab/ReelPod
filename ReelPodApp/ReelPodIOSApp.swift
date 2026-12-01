#if !os(macOS)
import SwiftUI

/// iOS 应用入口：只做场景声明；装配由 LumiFactory 解释 HostManifest 完成，
/// 主视图是 ReelPod 自有的三标签壳（设置已是其中一个标签页）。
struct ReelPodIOSApp: App {
    var body: some Scene {
        WindowGroup {
            ReelPodIOSRootView(bootstrapper: ReelPodAssembly.bootstrapper)
        }
    }
}
#endif