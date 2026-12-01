import KernelCore
import PluginToast
import ProviderToast
import SwiftUI

/// 主窗口上的共享 Lumi Toast 浮层；内核未安装 ToastCenter 时原样透传。
/// 迁移自 AppFactoryCore（该包随 Factory 层一并退役）。
@MainActor
enum AppToastPresentation {
    static func overlay<Content: View>(
        _ content: Content,
        kernel: KernelCoreContainer
    ) -> AnyView {
        let center = kernel.resolveProvider((any ToastProviding).self) as? ToastCenter

        guard let center else {
            return AnyView(content)
        }

        return AnyView(
            ToastOverlay(content: content, center: center)
                .environment(\.toastProviding, center)
        )
    }
}