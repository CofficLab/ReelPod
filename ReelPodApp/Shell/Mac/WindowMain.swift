#if os(macOS)
import ReelPodCoreKit
import KernelCore
import ReelPodSession
import ReelPodSuperLogKit
import SwiftUI

/// Main window view — renders the app layout with an externally supplied kernel.
public struct WindowMain: View, SuperLog {
    nonisolated public static let emoji = "🪟"

    private let kernel: KernelCoreContainer

    @State private var container: ReelPodAppContainer?
    @State private var initializationError: Error?
    @State private var isInitializing = true

    public init(kernel: KernelCoreContainer) {
        self.kernel = kernel
    }

    public var body: some View {
        Group {
            if isInitializing {
                MainLoadingView()
            } else if let error = initializationError {
                MainErrorView(error: error)
            } else if let container {
                // 主题体系向 BookletMaker 看齐：主窗口由主题感知包装包裹，
                // 首帧即应用选中主题，切换主题时实时刷新 LumiUI 桥接。
                ReelPodThemeBridging.themed(AnyView(AppLayoutView(container: container)), kernel: kernel)
            }
        }
        .task { await initializeContainer() }
    }

    private func initializeContainer() async {
        do {
            let c = try ReelPodAssembly.sharedAppContainer(kernel: kernel)
            self.container = c
        } catch {
            self.initializationError = error
        }
        self.isInitializing = false
    }
}
#endif
