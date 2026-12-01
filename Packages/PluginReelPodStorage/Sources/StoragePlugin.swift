import Foundation
import KernelCore
import ProviderStorage

/// 底层存储插件
///
/// 向 KernelCore 注册 StorageProviding 服务(应用数据根 + 插件子目录)。
///
/// 必须在所有需要 `kernel.storage` 的插件之前注册(Policy: .alwaysOn,
/// order 较小)。
@MainActor
public final class StoragePluginImpl: SuperPlugin {

    public nonisolated let id = "storage"
    public nonisolated let order = 10
    public nonisolated let displayName = "Storage"

    /// 存储是内核基础设施：始终启用，不可被禁用。
    public nonisolated var metadata: PluginMetadata {
        PluginMetadata(
            id: id,
            name: displayName,
            description: "应用数据根目录与插件子目录管理。",
            category: .system,
            policy: .alwaysOn
        )
    }

    /// 可选的数据根目录覆盖(用于测试或自定义部署)
    private let dataRootDirectory: URL?

    public init(dataRootDirectory: URL? = nil) {
        self.dataRootDirectory = dataRootDirectory
    }

    public func onBoot(kernel: KernelCoreContainer) throws {
        let service = try StorageService(dataRootDirectory: dataRootDirectory)
        try kernel.registerProvider(StorageProviding.self, service)
    }
}
