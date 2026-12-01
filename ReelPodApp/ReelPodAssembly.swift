import Foundation
import KernelCore
import LumiFactory
import ReelPodDomain
import SwiftData

/// 宿主级装配单例：主窗口与设置窗口共享同一内核引导器与业务容器。
/// App.init 可能被 SwiftUI 多次求值——启动器必须经单例创建，保证视图持有的
/// 与注入 AppDelegate 的是同一个。
@MainActor
enum ReelPodAssembly {
    static let bootstrapper = KernelBootstrapper(manifest: ReelPodManifest.manifest)

    private(set) static var sharedContainer: ReelPodAppContainer?

    static func sharedAppContainer(kernel: KernelCoreContainer) throws -> ReelPodAppContainer {
        if let existing = sharedContainer { return existing }
        let container = ReelPodAppContainer(modelContainer: try makeModelContainer(), kernel: kernel)
        sharedContainer = container
        return container
    }

    private static func makeModelContainer() throws -> ModelContainer {
        let schema = Schema([VideoEntry.self])
        if ProcessInfo.processInfo.arguments.contains("-ReelPodUITesting") {
            let configuration = ModelConfiguration(
                schema: schema,
                isStoredInMemoryOnly: true
            )
            return try ModelContainer(for: schema, configurations: [configuration])
        }

        let config = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: false,
            cloudKitDatabase: .private("iCloud.com.coffic.reelpod")
        )
        return try ModelContainer(for: schema, configurations: [config])
    }
}