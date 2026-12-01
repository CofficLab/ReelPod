import Foundation
import KernelCore
import ProviderSettingView
import ProviderReelPod
import ReelPodSuperLogKit
import os

/// 仓库插件入口。
///
/// 负责注册服务，实际逻辑委托给 Managers/RepositoryManager。
@MainActor
public final class RepositoryPlugin: SuperPlugin, SuperLog {
    public nonisolated static let emoji = "📁"
    public nonisolated static let author = "PluginRepository"
    public nonisolated static let verbose = true
    public nonisolated static let logger = Logger(subsystem: "com.coffic.reelpod", category: "plugin.repository")

    public nonisolated let id = "repository"
    public nonisolated let displayName = String(localized: "Repository", bundle: .module)
    public nonisolated let order: Int = 100

    public nonisolated var dependencies: [String] { ["storage", "settings"] }

    /// 仓库是核心服务：必需，不可被禁用。
    public nonisolated var metadata: PluginMetadata {
        PluginMetadata(
            id: id,
            name: String(localized: "Repository", bundle: .module),
            description: "视频仓库管理与索引服务。",
            category: .project,
            policy: .required
        )
    }

    private let manager: RepositoryManager

    public init() {
        self.manager = RepositoryManager()
    }

    public func onBoot(kernel: KernelCoreContainer) throws {
        if Self.verbose {
            Self.logger.info("\(Self.t)正在注册仓库插件")
        }

        // 配置 Manager（可能抛出错误）
        try manager.configure(
            kernel: kernel,
            repositoryOverrideURL: Self.uiTestingRepositoryURL()
        )

        // 注册服务
        try kernel.registerProvider(RepositoryManaging.self, manager)

        guard let settings = kernel.resolveProvider((any SettingViewProviding).self) else { return }
        let item = SettingEntryItem(
            id: "repository.settings",
            title: String(localized: "Repository", bundle: .module),
            systemImage: "externaldrive",
            order: 10
        ) {
            RepositorySettingsView(kernel: kernel)
        }
        settings.addEntries([item])
        try kernel.trackContribution {
            settings.removeEntries(ids: [item.id])
        }
    }

    private static func uiTestingRepositoryURL() -> URL? {
        let processInfo = ProcessInfo.processInfo
        guard processInfo.arguments.contains("-ReelPodUITesting"),
              let path = processInfo.environment["REELPOD_UI_TEST_REPOSITORY"],
              !path.isEmpty else {
            return nil
        }

        if path.hasPrefix("/") {
            return URL(filePath: path, directoryHint: .isDirectory)
        }
        return FileManager.default.temporaryDirectory
            .appendingPathComponent(path, isDirectory: true)
    }
}
