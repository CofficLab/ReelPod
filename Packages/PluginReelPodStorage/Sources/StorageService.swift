import Combine
import Foundation
import ProviderStorage
import ReelPodProviderStorage

/// 存储服务实现
///
/// 管理应用数据根目录，并提供按插件 ID 隔离的子目录访问。
///
/// 默认数据根目录:
/// `<Application Support>/<bundleID>/db_<debug|production>_v<majorVersion>/`
///
/// 同时实现共享宿主协议与 ReelPod 本地存储协议：ReelPod 只使用本地数据根，
/// 视频仓库直接落在 `<dataRoot>/videos`。
@MainActor
public final class StorageService: ObservableObject, ProviderStorage.StorageProviding,
    ReelPodProviderStorage.StorageProviding
{
    public let dataRootDirectory: URL

    public init(dataRootDirectory: URL? = nil) throws {
        if let dataRootDirectory {
            self.dataRootDirectory = dataRootDirectory.standardizedFileURL
        } else {
            self.dataRootDirectory = try Self.makeDefaultDataRootDirectory()
        }
    }

    public func pluginDataDirectory(for pluginID: String) -> URL {
        let pluginDir = pluginDataDirectoryPath(for: pluginID)
        try? FileManager.default.createDirectory(
            at: pluginDir,
            withIntermediateDirectories: true
        )
        return pluginDir
    }

    public func coreDataDirectory() -> URL {
        let coreDir = dataRootDirectory
            .appendingPathComponent("Core", isDirectory: true)

        try? FileManager.default.createDirectory(
            at: coreDir,
            withIntermediateDirectories: true
        )

        return coreDir
    }

    // MARK: - ReelPodProviderStorage

    /// ReelPod 只在设备本地保存数据，存储位置恒为本地数据根。
    public var currentStorageLocation: ReelPodProviderStorage.StorageLocation? { .local }

    public var storageRoot: URL? { dataRootDirectory }

    public func storageRoot(for location: ReelPodProviderStorage.StorageLocation) -> URL? {
        location == .local ? dataRootDirectory : nil
    }

    public var hasUsableStorageLocation: Bool { true }

    public var isICloudStorageAvailable: Bool { false }

    public var databaseRoot: URL { dataRootDirectory }

    public func databaseFile(name: String) throws -> URL {
        let directory = dataRootDirectory.appendingPathComponent(name, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory.appendingPathComponent("\(name).db")
    }

    public func pluginDataDirectoryPath(for pluginID: String) -> URL {
        dataRootDirectory.appendingPathComponent(pluginID, isDirectory: true)
    }

    public func setStorageLocation(_ location: ReelPodProviderStorage.StorageLocation?) {}

    public func resetStorageLocation() {}

    public func addObserver(
        _ callback: @escaping (ReelPodProviderStorage.StorageProvidingEvent) -> Void
    ) -> any ReelPodProviderStorage.StorageProvidingObserverHandle {
        ReelPodProviderStorage.NoopStorageProvidingObserverHandle()
    }

    // MARK: - Default Root

    /// 创建默认数据根目录
    /// 路径格式：<Application Support>/<bundleID>/db_<debug|production>_v<majorVersion>
    private static func makeDefaultDataRootDirectory() throws -> URL {
        let appSupport = try FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )

        let bundleID = Bundle.main.bundleIdentifier ?? "com.coffic.reelpod"
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1"
        let majorVersion = version.split(separator: ".").first.flatMap { Int($0) } ?? 1

        #if DEBUG
        let dbDirectoryName = "db_debug_v\(majorVersion)"
        #else
        let dbDirectoryName = "db_production_v\(majorVersion)"
        #endif

        let dataRoot = appSupport
            .appendingPathComponent(bundleID, isDirectory: true)
            .appendingPathComponent(dbDirectoryName, isDirectory: true)

        try FileManager.default.createDirectory(at: dataRoot, withIntermediateDirectories: true)
        return dataRoot
    }
}
