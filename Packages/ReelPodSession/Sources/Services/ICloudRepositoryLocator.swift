import ReelPodDomain
import Foundation
import os
import ReelPodSuperLogKit

struct ICloudRepositoryLocator: SuperLog {
    static let logger = Logger(subsystem: "com.coffic.reelpod", category: "locator")
    static let emoji = "📁"
    static let verbose = false

    static let defaultFolderName = "ReelPod"
    static let defaultUbiquityContainerIdentifier = "iCloud.com.coffic.reelpod"
    private static let containerLookupRetryIntervals: [UInt32] = [200_000, 500_000, 1_000_000]

    var ubiquityContainerIdentifier: String? = Self.defaultUbiquityContainerIdentifier
    var repositoryFolderName: String = Self.defaultFolderName
    var repositoryOverrideURL: URL?

    func repositoryURL() -> URL? {
        if let repositoryOverrideURL {
            if Self.verbose {
                Self.logger.info("\(Self.t)使用覆盖 URL: \(repositoryOverrideURL.path)")
            }
            return repositoryOverrideURL
        }

        let containerURL = resolveUbiquityContainerURL()
        let result = Self.repositoryURL(
            containerURL: containerURL,
            repositoryFolderName: repositoryFolderName
        )
        if Self.verbose {
            if let result {
                Self.logger.info("\(Self.t)iCloud 容器找到: \(containerURL?.path ?? "nil"), 资料库 URL: \(result.path)")
            } else {
                Self.logger.warning("\(Self.t)iCloud 容器查找失败: \(containerURL?.path ?? "nil")")
            }
        }
        return result
    }

    func prepareRepository() throws -> URL {
        if Self.verbose {
            Self.logger.info("\(Self.t)开始准备资料库...")
        }
        guard let url = repositoryURL() else {
            Self.logger.error("\(Self.t)资料库 URL 为 nil,抛出 iCloudUnavailable 错误")
            throw RepositoryLocationError.iCloudUnavailable
        }

        do {
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
            if Self.verbose {
                Self.logger.info("\(Self.t)资料库目录准备成功: \(url.path)")
            }
            return url
        } catch {
            Self.logger.error("\(Self.t)创建资料库目录失败: \(error.localizedDescription)")
            throw error
        }
    }

    static func repositoryURL(
        containerURL: URL?,
        repositoryFolderName: String = Self.defaultFolderName
    ) -> URL? {
        if let containerURL {
            return containerURL
                .appendingPathComponent("Documents", isDirectory: true)
                .appendingPathComponent(repositoryFolderName, isDirectory: true)
        }

        return nil
    }

    private func resolveUbiquityContainerURL() -> URL? {
        let fileManager = FileManager.default
        if let containerURL = fileManager.url(forUbiquityContainerIdentifier: ubiquityContainerIdentifier) {
            return containerURL
        }

        // iCloud container resolution can be temporarily unavailable right after launch.
        // Retry briefly to smooth out transient failures without falling back to local paths.
        for interval in Self.containerLookupRetryIntervals {
            usleep(interval)
            if let containerURL = fileManager.url(forUbiquityContainerIdentifier: ubiquityContainerIdentifier) {
                return containerURL
            }
        }

        return nil
    }
}

enum RepositoryLocationError: LocalizedError {
    case iCloudUnavailable

    var errorDescription: String? {
        switch self {
        case .iCloudUnavailable:
            String(localized: "iCloud Drive is unavailable. Sign in to iCloud and enable iCloud Drive for this app.", bundle: .module)
        }
    }
}
