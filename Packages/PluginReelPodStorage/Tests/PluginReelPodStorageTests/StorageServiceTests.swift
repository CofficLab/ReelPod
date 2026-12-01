import Foundation
import KernelCore
import ProviderStorage
import Testing

@testable import PluginReelPodStorage

/// 存储服务：数据根目录与插件子目录
@Suite("StorageService / 存储服务", .serialized)
@MainActor
struct StorageServiceTests {
    private func makeTempRoot() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("PluginReelPodStorageTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    @Test("使用传入的数据根目录")
    func usesProvidedDataRoot() throws {
        let root = try makeTempRoot()
        defer { try? FileManager.default.removeItem(at: root) }

        let service = try StorageService(dataRootDirectory: root)

        #expect(service.dataRootDirectory == root.standardizedFileURL)
    }

    @Test("插件子目录按插件 ID 隔离并被创建")
    func pluginDataDirectoriesAreIsolatedAndCreated() throws {
        let root = try makeTempRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let service = try StorageService(dataRootDirectory: root)

        let first = service.pluginDataDirectory(for: "plugin-a")
        let second = service.pluginDataDirectory(for: "plugin-b")

        #expect(first != second)
        #expect(first.lastPathComponent == "plugin-a")
        #expect(second.lastPathComponent == "plugin-b")
        #expect(FileManager.default.fileExists(atPath: first.path))
        #expect(FileManager.default.fileExists(atPath: second.path))
    }

    @Test("同一插件重复取目录返回同一路径")
    func pluginDataDirectoryIsStable() throws {
        let root = try makeTempRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let service = try StorageService(dataRootDirectory: root)

        let first = service.pluginDataDirectory(for: "plugin-a")
        let second = service.pluginDataDirectory(for: "plugin-a")

        #expect(first == second)
    }

    @Test("默认数据根目录遵循 db_<mode>_v<major> 约定")
    func defaultDataRootFollowsConvention() throws {
        // 不删除该目录：它位于真实 Application Support 下，可能已被宿主使用。
        let service = try StorageService()

        let root = service.dataRootDirectory
        #expect(root.lastPathComponent.hasPrefix("db_"), "默认根目录名异常：\(root.lastPathComponent)")
        #expect(root.deletingLastPathComponent().lastPathComponent.isEmpty == false)
        #expect(FileManager.default.fileExists(atPath: root.path))
    }

    @Test("核心数据目录固定为 Core 子目录并被创建")
    func coreDataDirectoryIsFixed() throws {
        let root = try makeTempRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let service = try StorageService(dataRootDirectory: root)

        let core = service.coreDataDirectory()

        #expect(core.lastPathComponent == "Core")
        #expect(FileManager.default.fileExists(atPath: core.path))
    }

    @Test("核心目录与插件目录互不重叠")
    func coreAndPluginDirectoriesDoNotCollide() throws {
        let root = try makeTempRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let service = try StorageService(dataRootDirectory: root)

        #expect(service.coreDataDirectory() != service.pluginDataDirectory(for: "Core-Plugin"))
    }
}

/// 存储插件：向内核注册 StorageProviding
@Suite("StoragePluginImpl / 存储插件", .serialized)
@MainActor
struct StoragePluginTests {
    @Test("插件元信息标记为始终启用的系统能力")
    func pluginMetadataIsStable() {
        let plugin = StoragePluginImpl()

        #expect(plugin.id == "storage")
        #expect(plugin.order == 10)
        #expect(plugin.displayName == "Storage")
        #expect(plugin.metadata.id == "storage")
        #expect(plugin.metadata.category == .system)
        #expect(plugin.metadata.policy == .alwaysOn)
    }

    @Test("onBoot 向内核注册存储服务")
    func bootRegistersStorageProvider() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("StoragePluginTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let kernel = KernelCoreContainer()
        try StoragePluginImpl(dataRootDirectory: root).onBoot(kernel: kernel)

        let provider = kernel.resolveProvider(StorageProviding.self)
        #expect(provider != nil)
        #expect(provider?.dataRootDirectory == root.standardizedFileURL)
    }

    @Test("重复注册存储服务会被内核拒绝")
    func duplicateStorageRegistrationFails() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("StoragePluginTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let kernel = KernelCoreContainer()
        try StoragePluginImpl(dataRootDirectory: root).onBoot(kernel: kernel)

        let error = #expect(throws: KernelCoreError.self) {
            try StoragePluginImpl(dataRootDirectory: root).onBoot(kernel: kernel)
        }
        guard case .providerAlreadyRegistered = error else {
            Issue.record("期望 providerAlreadyRegistered，实际：\(String(describing: error))")
            return
        }
    }
}
