import Foundation
import KernelCore
import ProviderPlayback
import ProviderStorage
import ReelPodDomain
import SwiftUI
import Testing

@testable import ProviderReelPod

/// ReelPod 业务 Provider 访问器：解析与插件贡献聚合
@Suite("ProviderReelPod / ReelPod 业务 Provider", .serialized)
@MainActor
struct ProviderReelPodTests {
    private func makeContext() -> ToolbarContributionContext {
        ToolbarContributionContext(kernel: KernelCoreContainer())
    }

    // MARK: - Provider 解析

    @Test("工具栏上下文复用同一个内核")
    func toolbarContextUsesSharedKernel() {
        let kernel = KernelCoreContainer()
        let context = ToolbarContributionContext(kernel: kernel)

        #expect(context.kernel === kernel)
    }

    @Test("未注册 Provider 时访问器返回 nil")
    func accessorsReturnNilWithoutProviders() {
        let kernel = KernelCoreContainer()

        #expect(kernel.storage == nil)
        #expect(kernel.repositoryManager == nil)
        #expect(kernel.playback == nil)
    }

    @Test("未注册仓库管理器时仓库不可用")
    func repositoryIsUnavailableWithoutProvider() {
        let kernel = KernelCoreContainer()

        #expect(kernel.isRepositoryAvailable == false)
    }

    @Test("注册仓库管理器后按其可用状态返回")
    func repositoryAvailabilityFollowsProvider() throws {
        let kernel = KernelCoreContainer()
        let manager = RepositoryManagerStub(isAvailable: true)
        try kernel.registerProvider((any RepositoryManaging).self, manager)

        #expect(kernel.repositoryManager === manager)
        #expect(kernel.isRepositoryAvailable == true)
    }

    @Test("仓库管理器报告不可用时仓库仍不可用")
    func repositoryUnavailableWhenProviderSaysSo() throws {
        let kernel = KernelCoreContainer()
        try kernel.registerProvider((any RepositoryManaging).self, RepositoryManagerStub(isAvailable: false))

        #expect(kernel.isRepositoryAvailable == false)
    }

    @Test("注册存储与播放 Provider 后可解析")
    func storageAndPlaybackResolveAfterRegistration() throws {
        let kernel = KernelCoreContainer()
        let storage = StorageProviderStub()
        let playback = PlaybackProviderStub()
        try kernel.registerProvider((any StorageProviding).self, storage)
        try kernel.registerProvider((any PlaybackProviding).self, playback)

        #expect(kernel.storage === storage)
        #expect(kernel.playback === playback)
        #expect(kernel.storage?.dataRootDirectory.path == "/tmp/reelpod")
    }

    // MARK: - 插件贡献聚合

    @Test("没有插件时三类贡献均为空")
    func contributionsAreEmptyWithoutPlugins() {
        let kernel = KernelCoreContainer()

        #expect(kernel.contentContributions.isEmpty)
        #expect(kernel.sidebarContributions.isEmpty)
        #expect(kernel.toolbarContributions.isEmpty)
    }

    @Test("内容贡献只汇总已启用插件的 ContentProviding 实现")
    func contentContributionsAggregateEnabledPlugins() throws {
        let kernel = KernelCoreContainer()
        let enabled = ContentPluginStub(pluginID: "enabled.content", isEnabled: true)
        let disabled = ContentPluginStub(pluginID: "disabled.content", isEnabled: false)
        try kernel.start(plugins: [enabled, disabled])

        #expect(kernel.contentContributions.count == 1)
        #expect(kernel.contentContributions.first?.id == "content-enabled.content")
    }

    @Test("侧边栏贡献只汇总已启用插件的 SidebarProviding 实现")
    func sidebarContributionsAggregateEnabledPlugins() throws {
        let kernel = KernelCoreContainer()
        let enabled = SidebarPluginStub(pluginID: "enabled.sidebar", isEnabled: true)
        let disabled = SidebarPluginStub(pluginID: "disabled.sidebar", isEnabled: false)
        try kernel.start(plugins: [enabled, disabled])

        #expect(kernel.sidebarContributions.count == 1)
        #expect(kernel.sidebarContributions.first?.id == "sidebar-enabled.sidebar")
    }

    @Test("工具栏贡献只汇总已启用插件的 ToolbarContributing 实现")
    func toolbarContributionsAggregateEnabledPlugins() throws {
        let kernel = KernelCoreContainer()
        let enabled = ToolbarPluginStub(pluginID: "enabled.toolbar", isEnabled: true)
        let disabled = ToolbarPluginStub(pluginID: "disabled.toolbar", isEnabled: false)
        try kernel.start(plugins: [enabled, disabled])

        #expect(kernel.toolbarContributions.count == 1)
        #expect(kernel.toolbarContributions.first?.id == "toolbar-enabled.toolbar")
    }

    @Test("未实现贡献协议的插件不参与聚合")
    func pluginsWithoutContributionProtocolsAreIgnored() throws {
        let kernel = KernelCoreContainer()
        try kernel.start(plugins: [PlainPlugin()])

        #expect(kernel.contentContributions.isEmpty)
        #expect(kernel.sidebarContributions.isEmpty)
        #expect(kernel.toolbarContributions.isEmpty)
    }

    // MARK: - 数据结构

    @Test("仓库历史条目以 URL 作为稳定 ID")
    func repositoryHistoryEntryUsesURLAsStableID() {
        let url = URL(fileURLWithPath: "/tmp/reelpod")
        let entry = RepositoryHistoryEntry(url: url, lastUsedAt: .now)

        #expect(entry.id == url)
        #expect(entry.url == url)
    }

    @Test("仓库历史条目可比较")
    func repositoryHistoryEntryIsEquatable() {
        let url = URL(fileURLWithPath: "/tmp/reelpod")
        let date = Date(timeIntervalSince1970: 0)

        let a = RepositoryHistoryEntry(url: url, lastUsedAt: date)
        let b = RepositoryHistoryEntry(url: url, lastUsedAt: date)

        #expect(a == b)
    }

    @Test("内容贡献保存 id 与标题")
    func contentContributionKeepsIdentity() {
        let contribution = ContentContribution(id: "c1", title: "标题", view: Text("内容"))

        #expect(contribution.id == "c1")
        #expect(contribution.title == "标题")
        #expect(type(of: contribution.view) == AnyView.self)
    }

    @Test("侧边栏贡献保存 id、标题与图标")
    func sidebarContributionKeepsIdentity() {
        let contribution = SidebarContribution(
            id: "s1",
            title: "标题",
            iconName: "film",
            view: AnyView(Text("内容"))
        )

        #expect(contribution.id == "s1")
        #expect(contribution.title == "标题")
        #expect(contribution.iconName == "film")
    }

    @Test("工具栏贡献可构造视图")
    func toolbarContributionBuildsView() {
        let contribution = ToolbarContribution(id: "t1") {
            Text("按钮")
        }

        #expect(contribution.id == "t1")
        #expect(type(of: contribution.makeView()) == AnyView.self)
    }
}

// MARK: - 测试替身

/// 仓库管理器替身。
@MainActor
private final class RepositoryManagerStub: RepositoryManaging {
    var repositoryURL: URL?
    var defaultRepositoryURL: URL?
    let isAvailable: Bool
    var recentRepositories: [RepositoryHistoryEntry] = []

    init(isAvailable: Bool) {
        self.isAvailable = isAvailable
    }

    func selectRepository(at url: URL) throws {
        repositoryURL = url
    }

    func removeFromHistory(url: URL) {
        recentRepositories.removeAll { $0.url == url }
    }

    func prepareRepository() throws {}

    func validateRepository() throws {}

    func useDefaultRepository() throws {
        repositoryURL = defaultRepositoryURL
    }

    #if os(macOS)
    func chooseRepository() throws {}
    #endif

    #if os(iOS)
    func chooseRepository(completion: @escaping (Result<URL, Error>) -> Void) {}
    #endif
}

/// 存储 Provider 替身。
@MainActor
private final class StorageProviderStub: StorageProviding {
    var dataRootDirectory: URL { URL(fileURLWithPath: "/tmp/reelpod") }

    func pluginDataDirectory(for pluginID: String) -> URL {
        dataRootDirectory.appendingPathComponent(pluginID, isDirectory: true)
    }

    func coreDataDirectory() -> URL {
        dataRootDirectory.appendingPathComponent("core", isDirectory: true)
    }
}

/// 播放 Provider 替身。
@MainActor
private final class PlaybackProviderStub: PlaybackProviding {
    var currentItem: VideoItem?
    var currentItemURL: URL?
    var playerState: PlaybackState = .idle
    var playerError: String?
    var downloadProgress: Double = 0
    var isPlaying: Bool = false
    var currentTime: TimeInterval = 0
    var duration: TimeInterval = 0
    var playbackRate: PlaybackRate = .normal
    var didFinishPlayback: Bool = false

    func play(url: URL) {
        currentItemURL = url
    }

    func playQueue(urls: [URL], title: String?, startingAt index: Int) {}

    func stop() {
        currentItem = nil
        currentItemURL = nil
    }

    func pause() {
        isPlaying = false
    }

    func resume() {
        isPlaying = true
    }

    func seek(to time: TimeInterval) {
        currentTime = time
    }

    func saveProgress(_ progress: VideoPlaybackProgress, for item: VideoItem) {}

    func selectNext() -> Bool { false }

    func selectPrevious() {}
}

/// 贡献内容区的插件替身。
@MainActor
private final class ContentPluginStub: SuperPlugin, ContentProviding {
    let id: String
    let order = 100
    let metadata: PluginMetadata

    init(pluginID: String, isEnabled: Bool) {
        id = pluginID
        metadata = PluginMetadata(
            id: pluginID,
            name: pluginID,
            category: .general,
            policy: isEnabled ? .alwaysOn : .disabled
        )
    }

    var contributions: [ContentContribution] {
        [ContentContribution(id: "content-\(id)", title: id, view: Text(id))]
    }
}

/// 贡献侧边栏的插件替身。
@MainActor
private final class SidebarPluginStub: SuperPlugin, SidebarProviding {
    let id: String
    let order = 101
    let metadata: PluginMetadata

    init(pluginID: String, isEnabled: Bool) {
        id = pluginID
        metadata = PluginMetadata(
            id: pluginID,
            name: pluginID,
            category: .general,
            policy: isEnabled ? .alwaysOn : .disabled
        )
    }

    var contributions: [SidebarContribution] {
        [SidebarContribution(id: "sidebar-\(id)", title: id, iconName: "film", view: AnyView(Text(id)))]
    }
}

/// 贡献工具栏的插件替身。
@MainActor
private final class ToolbarPluginStub: SuperPlugin, ToolbarContributing {
    let id: String
    let order = 102
    let metadata: PluginMetadata

    init(pluginID: String, isEnabled: Bool) {
        id = pluginID
        metadata = PluginMetadata(
            id: pluginID,
            name: pluginID,
            category: .general,
            policy: isEnabled ? .alwaysOn : .disabled
        )
    }

    func toolbarContributions(context: ToolbarContributionContext) -> [ToolbarContribution] {
        [ToolbarContribution(id: "toolbar-\(id)") { Text(self.id) }]
    }
}

/// 不实现任何贡献协议的插件替身。
@MainActor
private final class PlainPlugin: SuperPlugin {
    let id = "plain.plugin"
    let order = 200
    let metadata = PluginMetadata(id: "plain.plugin", name: "Plain", category: .general)
}
