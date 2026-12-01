import LumiFactory

/// 宿主级装配单例：App.init 可能被 SwiftUI 多次求值，启动器必须经单例创建。
@MainActor
enum ReelPodAssembly {
    static let bootstrapper = KernelBootstrapper(manifest: ReelPodManifest.manifest)
}
