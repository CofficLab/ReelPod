import Foundation
import ProviderReelPod
import ReelPodSuperLogKit
import os

/// 负责定位默认仓库位置，主要基于 iCloud 容器。
@MainActor
final class RepositoryLocator: SuperLog {
    nonisolated static let emoji = "📁"
    nonisolated static let author = "RepositoryLocator"
    nonisolated static let verbose = false
    nonisolated static let logger = Logger(subsystem: "com.coffic.reelpod", category: "plugin.repository.locator")
    
    static let defaultFolderName = "ReelPod"
    static let documentsFolderName = "Documents"
    static let defaultUbiquityContainerIdentifier = "iCloud.com.coffic.reelpod"

    private let repositoryOverrideURL: URL?

    init(repositoryOverrideURL: URL? = nil) {
        self.repositoryOverrideURL = repositoryOverrideURL
    }
    
    /// 返回 iCloud 容器内的 Documents 子目录（标准仓库位置）。
    /// 若 iCloud 容器不存在或路径计算失败，返回 nil。
    var defaultRepositoryURL: URL? {
        if let repositoryOverrideURL {
            _ = try? FileSystemProbe.ensureDirectory(at: repositoryOverrideURL)
            Self.prepareUITestRepository(at: repositoryOverrideURL)
            return repositoryOverrideURL
        }

        let containerID = Self.defaultUbiquityContainerIdentifier
        if Self.verbose {
            Self.logger.info("\(Self.t)Looking up iCloud container: \(containerID)")
        }
        
        guard let iCloudURL = FileManager.default.url(
            forUbiquityContainerIdentifier: containerID
        ) else {
            if Self.verbose {
                Self.logger.warning("\(Self.t)iCloud container NOT found: \(containerID)")
            }
            return nil
        }
        
        if Self.verbose {
            Self.logger.info("\(Self.t)iCloud container found: \(iCloudURL.path)")
        }
        
        guard let repositoryURL = Self.computeRepositoryURL(from: iCloudURL) else {
            if Self.verbose {
                Self.logger.warning("\(Self.t)Could not compute repository URL from iCloud container")
            }
            return nil
        }
        
        if Self.verbose {
            Self.logger.info("\(Self.t)Repository URL: \(repositoryURL.path)")
        }
        
        // 确保目录存在：用 FileSystemProbe 探测 + 协调创建，
        // iCloud Ubiquity Container 路径需要系统 File Provider 协调。
        _ = try? FileSystemProbe.ensureDirectory(at: repositoryURL)

        return repositoryURL
    }
    
    /// 从容器 URL 计算仓库路径。
    static func computeRepositoryURL(from containerURL: URL?) -> URL? {
        guard let containerURL else { return nil }
        return containerURL
            .appendingPathComponent(documentsFolderName, isDirectory: true)
            .standardizedFileURL
    }
    
    /// 规范化 URL 并处理遗留默认子文件夹兼容。
    static func normalizedRepositoryURL(_ url: URL, defaultURL: URL?) -> URL {
        let normalized = url.standardizedFileURL
        guard let defaultURL = defaultURL?.standardizedFileURL else {
            return normalized
        }
        
        let pathComponents = normalized.pathComponents
        let defaultPathComponents = defaultURL.pathComponents
        let hasLegacyDefaultSubfolder = pathComponents.count > defaultPathComponents.count
            && Array(pathComponents.prefix(defaultPathComponents.count)) == defaultPathComponents
            && pathComponents.dropFirst(defaultPathComponents.count).allSatisfy { $0 == defaultFolderName }
        
        return hasLegacyDefaultSubfolder ? defaultURL : normalized
    }

    private static func prepareUITestRepository(at url: URL) {
        guard ProcessInfo.processInfo.arguments.contains("-ReelPodUITesting") else { return }

        let fileManager = FileManager.default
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
