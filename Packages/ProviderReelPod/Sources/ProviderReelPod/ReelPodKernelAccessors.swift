import KernelCore
import ProviderPlayback
import ProviderStorage

/// ReelPod 的业务 Provider 访问器。
///
/// Provider 仍然通过 KernelCore 的类型注册表管理；这些只提供可读的
/// 领域语义入口，避免 UI 层重复书写类型解析逻辑。
@MainActor
public extension KernelCoreContainer {
    var storage: (any StorageProviding)? {
        resolveProvider((any StorageProviding).self)
    }

    var repositoryManager: (any RepositoryManaging)? {
        resolveProvider((any RepositoryManaging).self)
    }

    var isRepositoryAvailable: Bool {
        repositoryManager?.isAvailable == true
    }

    var playback: (any PlaybackProviding)? {
        resolveProvider((any PlaybackProviding).self)
    }

    var contentContributions: [ContentContribution] {
        allPlugins
            .filter { isPluginEnabled(id: $0.id) }
            .compactMap { $0 as? any ContentProviding }
            .flatMap(\.contributions)
    }

    var sidebarContributions: [SidebarContribution] {
        allPlugins
            .filter { isPluginEnabled(id: $0.id) }
            .compactMap { $0 as? any SidebarProviding }
            .flatMap(\.contributions)
    }

    var toolbarContributions: [ToolbarContribution] {
        let context = ToolbarContributionContext(kernel: self)
        return allPlugins
            .filter { isPluginEnabled(id: $0.id) }
            .compactMap { $0 as? any ToolbarContributing }
            .flatMap { $0.toolbarContributions(context: context) }
    }
}
