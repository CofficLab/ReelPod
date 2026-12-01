#if os(iOS)
import KernelCore
import LumiFactory
import SwiftUI

/// iOS 主窗口根视图：引导器三态 → 加载 / 失败 / Tab 壳。
/// 保留迁移前的三标签布局（Repository / Playback / Settings）与 Toast 浮层。
struct ReelPodIOSRootView: View {
    @ObservedObject var bootstrapper: KernelBootstrapper

    var body: some View {
        switch bootstrapper.state {
        case .idle, .booting:
            MainLoadingView()
        case .failed(let report):
            MainErrorView(error: BootstrapFailureError(detail: report.technicalDetail))
        case .ready(let kernel):
            ReelPodIOSMainView(kernel: kernel)
                .id(ObjectIdentifier(kernel))
        }
    }
}

private struct BootstrapFailureError: LocalizedError {
    let detail: String
    var errorDescription: String? { detail }
}

/// 内核就绪后的业务容器初始化（SwiftData/CloudKit），与迁移前 WindowMain 一致。
private struct ReelPodIOSMainView: View {
    let kernel: KernelCoreContainer
    @State private var container: ReelPodAppContainer?
    @State private var initializationError: Error?
    @State private var isInitializing = true

    var body: some View {
        Group {
            if isInitializing {
                MainLoadingView()
            } else if let error = initializationError {
                MainErrorView(error: error)
            } else if let container {
                AppToastPresentation.overlay(AppLayoutView(container: container), kernel: kernel)
            }
        }
        .task { await initializeContainer() }
    }

    private func initializeContainer() async {
        do {
            container = try ReelPodAssembly.sharedAppContainer(kernel: kernel)
        } catch {
            initializationError = error
        }
        isInitializing = false
    }
}
#endif