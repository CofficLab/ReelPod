import LumiFactory
import SwiftUI

/// 应用入口：macOS 使用共享窗口场景，iOS 使用单一主窗口。
@main
struct ReelPodApp: App {
    #if os(macOS)
    @NSApplicationDelegateAdaptor private var appDelegate: HostAppDelegate
    #endif

    init() {
        #if os(macOS)
        // 禁用窗口状态恢复必须在根 App.init 写入（恢复发生在 delegate 回调之前）。
        HostAppDelegate.prepareForLaunch()
        appDelegate.bootstrapper = ReelPodAssembly.bootstrapper
        #endif
    }

    var body: some Scene {
        #if os(macOS)
        HostMacScenes(bootstrapper: ReelPodAssembly.bootstrapper).body
        #else
        WindowGroup("ReelPod", id: ReelPodManifest.mainWindowID) {
            HostRootWindowView(bootstrapper: ReelPodAssembly.bootstrapper)
        }
        #endif
    }
}
