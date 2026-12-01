#if os(macOS)
import LumiFactory
import ProviderStorage
import SwiftUI

/// macOS 主窗口根视图：引导器三态 → 加载 / 失败 / 主视图。
///
/// ReelPod 保留自有窗口壳（`.automatic` 标题栏 + NavigationSplitView +
/// SwiftData 容器生命周期），不走 HostRootWindowView 的隐藏标题栏包装；
/// 内核装配仍由 LumiFactory 解释 HostManifest 完成。
struct ReelPodMacRootView: View {
    @ObservedObject var bootstrapper: KernelBootstrapper

    var body: some View {
        switch bootstrapper.state {
        case .idle, .booting:
            MainLoadingView()
        case .failed(let report):
            HostBootstrapFailureView(
                failure: report,
                appName: bootstrapper.manifest.identity.appName,
                dataDirectory: DefaultStorageProvider.makeDefaultDataRootDirectory(),
                onRetry: { await bootstrapper.retry() }
            )
        case .ready(let kernel):
            AppToastPresentation.overlay(WindowMain(kernel: kernel), kernel: kernel)
                .id(ObjectIdentifier(kernel))
        }
    }
}
#endif