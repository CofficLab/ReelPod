import ReelPodDomain
import Foundation
import os
import ReelPodSuperLogKit

struct RepositoryStorageSnapshot: Equatable {
    let url: URL
    let health: RepositoryHealth
}

@MainActor
final class StorageProvider: SuperLog {
    nonisolated static let logger = Logger(subsystem: "com.coffic.reelpod", category: "storage")
    static let verbose = false
    static let emoji = "💾"

    private let locator: ICloudRepositoryLocator
    private let healthChecker: RepositoryHealthChecker
    private let changeMonitor: RepositoryChangeMonitor

    init(
        locator: ICloudRepositoryLocator = ICloudRepositoryLocator(),
        healthChecker: RepositoryHealthChecker = RepositoryHealthChecker(),
        changeMonitor: RepositoryChangeMonitor = RepositoryChangeMonitor()
    ) {
        self.locator = locator
        self.healthChecker = healthChecker
        self.changeMonitor = changeMonitor
    }

    deinit {
        changeMonitor.stop()
    }

    func prepareRepository() throws -> RepositoryStorageSnapshot {
        if Self.verbose {
            Self.logger.info("\(Self.t) 开始调用 locator.prepareRepository()")
        }
        do {
            let url = try locator.prepareRepository()
            let health = health(for: url)
            if Self.verbose {
                Self.logger.info("\(Self.t) 资料库准备成功: \(url.path), health: \(String(describing: health.locationKind))")
            }
            return RepositoryStorageSnapshot(
                url: url,
                health: health
            )
        } catch {
            Self.logger.error("\(Self.t) 资料库准备失败: \(error.localizedDescription)")
            throw error
        }
    }

    func health(for url: URL?) -> RepositoryHealth {
        let result = healthChecker.check(url: url, locator: locator)
        if Self.verbose {
            Self.logger.info("\(Self.t) health check: url=\(url?.path ?? "nil"), result=\(String(describing: result.locationKind))")
        }
        return result
    }

    func startMonitoringRepository(at url: URL, onChange: @escaping @MainActor () -> Void) {
        changeMonitor.startMonitoring(url: url) {
            Task { @MainActor in
                onChange()
            }
        }
    }

    func stopMonitoringRepository() {
        changeMonitor.stop()
    }
}

extension StorageProvider {
    static func uiTestingProvider(processInfo: ProcessInfo = .processInfo) -> StorageProvider? {
        guard processInfo.arguments.contains("-ReelPodUITesting"),
              let repositoryPath = processInfo.environment["REELPOD_UI_TEST_REPOSITORY"],
              !repositoryPath.isEmpty else {
            return nil
        }

        let repositoryURL: URL
        if repositoryPath.hasPrefix("/") {
            repositoryURL = URL(filePath: repositoryPath, directoryHint: .isDirectory)
        } else {
            repositoryURL = FileManager.default.temporaryDirectory
                .appendingPathComponent(repositoryPath, isDirectory: true)
        }
        prepareUITestRepository(at: repositoryURL)
        let locator = ICloudRepositoryLocator(repositoryOverrideURL: repositoryURL)
        return StorageProvider(locator: locator)
    }

    private static func prepareUITestRepository(at url: URL) {
        let fileManager = FileManager.default
        try? fileManager.createDirectory(at: url, withIntermediateDirectories: true)

        for sample in ["Demo Reel.mp4", "Second Clip.mp4"] {
            let fileURL = url.appendingPathComponent(sample)
            guard !fileManager.fileExists(atPath: fileURL.path) else { continue }
            try? Data("ReelPod UI test fixture".utf8).write(to: fileURL, options: .atomic)
        }

        let nestedDirectory = url.appendingPathComponent("Clips", isDirectory: true)
        try? fileManager.createDirectory(at: nestedDirectory, withIntermediateDirectories: true)
        let nestedSample = nestedDirectory.appendingPathComponent("Nested Clip.mp4")
        if !fileManager.fileExists(atPath: nestedSample.path) {
            try? Data("ReelPod UI test fixture".utf8).write(to: nestedSample, options: .atomic)
        }
    }
}
