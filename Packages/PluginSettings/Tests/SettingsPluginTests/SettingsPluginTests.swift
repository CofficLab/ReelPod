import KernelCore
import ProviderSettingView
import SwiftUI
import Testing

@testable import PluginSettings

/// 设置插件：元信息、设置入口注册与生命周期
@Suite("PluginSettings / 设置插件", .serialized)
@MainActor
struct SettingsPluginTests {
    @Test("插件元信息稳定")
    func pluginMetadataIsStable() {
        let plugin = SettingsPluginImpl()
        let metadata = plugin.metadata

        #expect(metadata.id == "settings")
        #expect(metadata.name == "Settings")
        #expect(metadata.description == "ReelPod 专属设置入口。")
        #expect(metadata.category == .system)
        #expect(metadata.policy == .required)
        #expect(plugin.id == "settings")
        #expect(plugin.order == 100)
        #expect(plugin.displayName == "Settings")
        #expect(SettingsPluginImpl.emoji == "⚙️")
        #expect(SettingsPluginImpl.author == "PluginSettings")
    }

    @Test("启动后向设置提供方注入三个 ReelPod 入口")
    func bootInjectsReelPodEntries() throws {
        let kernel = KernelCoreContainer()
        let settings = RecordingSettingViewProvider()
        try kernel.registerProvider((any SettingViewProviding).self, settings)

        try kernel.start(plugins: [SettingsPluginImpl()])

        let entries = settings.entries
        #expect(entries.count == 3)
        #expect(entries.map(\.id) == [
            "reelpod.repository-status",
            "reelpod.playback",
            "reelpod.library",
        ])
        #expect(entries.map(\.order) == [30, 40, 50])
        #expect(entries.map(\.systemImage) == [
            "externaldrive.fill",
            "play.circle",
            "books.vertical",
        ])
        // 入口标题走本地化，未找到对应词条时回退为 key。
        #expect(entries.allSatisfy { !$0.title.isEmpty })
        for entry in entries {
            #expect(entry.makeDetailView() is AnyView)
        }
    }

    @Test("停止内核时撤回自己贡献的设置入口")
    func shutdownRemovesOwnEntries() throws {
        let kernel = KernelCoreContainer()
        let settings = RecordingSettingViewProvider()
        try kernel.registerProvider((any SettingViewProviding).self, settings)

        try kernel.start(plugins: [SettingsPluginImpl()])
        #expect(settings.entries.count == 3)

        try kernel.stop()

        #expect(settings.entries.isEmpty)
    }

    @Test("未注册设置提供方时启动不会崩溃")
    func bootWithoutSettingProviderIsSafe() throws {
        let kernel = KernelCoreContainer()

        try kernel.start(plugins: [SettingsPluginImpl()])

        #expect(kernel.isPluginRegistered(id: "settings"))
    }

    @Test("同一个设置提供方上重复启动会追加重复入口")
    func repeatedBootAppendsDuplicateEntries() throws {
        let settings = RecordingSettingViewProvider()

        let firstKernel = KernelCoreContainer()
        try firstKernel.registerProvider((any SettingViewProviding).self, settings)
        try firstKernel.start(plugins: [SettingsPluginImpl()])
        #expect(settings.entries.count == 3)

        // 第二个内核再启动一次同一插件：addEntries 是追加语义，
        // 插件自身不去重，因此同一个提供方上会出现重复的入口 id。
        let secondKernel = KernelCoreContainer()
        try secondKernel.registerProvider((any SettingViewProviding).self, settings)
        try secondKernel.start(plugins: [SettingsPluginImpl()])

        #expect(settings.entries.count == 6)
        #expect(Set(settings.entries.map(\.id)).count == 3)
    }
}

/// 记录设置入口写入的替身。
@MainActor
final class RecordingSettingViewProvider: SettingViewProviding {
    private(set) var entries: [SettingEntryItem] = []
    private(set) var projectDetailSections: [ProjectDetailSectionItem] = []
    private(set) var selectedEntryID: String?

    func selectEntry(id: String?) {
        selectedEntryID = id
    }

    func registerEntries(_ entries: [SettingEntryItem]) {
        self.entries = entries
    }

    func addEntries(_ entries: [SettingEntryItem]) {
        self.entries.append(contentsOf: entries)
    }

    func addProjectDetailSections(_ sections: [ProjectDetailSectionItem]) {
        projectDetailSections.append(contentsOf: sections)
    }

    func removeProjectDetailSections(ids: Set<String>) {
        projectDetailSections.removeAll { ids.contains($0.id) }
    }

    func removeEntries(ids: Set<String>) {
        entries.removeAll { ids.contains($0.id) }
    }

    func makeSettingView() -> AnyView {
        AnyView(EmptyView())
    }
}
