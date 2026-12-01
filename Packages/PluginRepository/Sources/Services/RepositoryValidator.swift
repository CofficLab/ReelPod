import Foundation
import ProviderReelPod
import ReelPodSuperLogKit
import os

/// 负责验证和准备仓库目录。
@MainActor
final class RepositoryValidator: SuperLog {
    nonisolated static let emoji = "✅"
    nonisolated static let author = "RepositoryValidator"
    nonisolated static let verbose = false
    nonisolated static let logger = Logger(subsystem: "com.coffic.reelpod", category: "plugin.repository.validator")

    /// 验证仓库路径：检查存在、可读、可写。
    ///
    /// 使用 `FileSystemProbe` 而非裸的 `FileManager.fileExists`，
    /// 因为 iCloud Drive 这类 File Provider URL 必须经过系统协调
    /// 才会真正可见；裸 stat 会把它们误判为不存在。
    func validate(url: URL?) throws {
        if Self.verbose {
            Self.logger.info("\(Self.t)validateRepository called")
        }
        guard let url else {
            if Self.verbose {
                Self.logger.warning("\(Self.t)No repository URL to validate")
            }
            return
        }

        switch FileSystemProbe.probeDirectory(at: url) {
        case .directory:
            break
        case .notADirectory:
            if Self.verbose {
                Self.logger.error("\(Self.t)Validation failed: not a directory: \(url.path)")
            }
            throw RepositoryError.notDirectory(url.path)
        case .missing:
            if Self.verbose {
                Self.logger.error("\(Self.t)Validation failed: path not exists: \(url.path)")
            }
            throw RepositoryError.pathNotExists(url.path)
        case .inaccessible(let domain, let code):
            if Self.verbose {
                Self.logger.error("\(Self.t)Validation failed: not accessible: \(url.path) (\(domain)/\(code))")
            }
            throw NSError(domain: domain, code: code)
        }

        // 可读可写判断：File Provider 的可写性测试需要一次"协调读"。
        // 用 `URL.resourceValues(forKeys: [.isReadableKey, .isWritableKey])`
        // 在协调读回调里取值，避免误判。
        let errorBox = ErrorBox()
        let stateBox = ReadWriteStateBox()

        let coordinator = NSFileCoordinator()
        coordinator.coordinate(
            readingItemAt: url,
            options: [],
            error: &errorBox.storage
        ) { readURL in
            do {
                let values = try readURL.resourceValues(forKeys: [.isReadableKey, .isWritableKey])
                stateBox.readable = values.isReadable ?? false
                stateBox.writable = values.isWritable ?? false
            } catch {
                errorBox.storage = error as NSError
            }
        }

        if let error = errorBox.storage {
            throw error
        }

        guard stateBox.readable else {
            if Self.verbose {
                Self.logger.error("\(Self.t)Validation failed: not readable: \(url.path)")
            }
            throw RepositoryError.notReadable(url.path)
        }
        guard stateBox.writable else {
            if Self.verbose {
                Self.logger.error("\(Self.t)Validation failed: not writable: \(url.path)")
            }
            throw RepositoryError.notWritable(url.path)
        }

        if Self.verbose {
            Self.logger.info("\(Self.t)Validation passed: \(url.path)")
        }
    }

    /// 确保仓库目录存在，必要时创建。
    ///
    /// 经过 `FileSystemProbe.ensureDirectory`，iCloud Drive 路径在
    /// 容器挂载好之后也会被正确地协调创建。
    func prepare(url: URL?) throws {
        if Self.verbose {
            Self.logger.info("\(Self.t)prepareRepository called, current: \(url?.path ?? "nil")")
        }
        guard let url else {
            if Self.verbose {
                Self.logger.error("\(Self.t)No repository selected")
            }
            throw RepositoryError.noRepositorySelected
        }

        _ = try FileSystemProbe.ensureDirectory(at: url)
    }
}

/// Mutable holder for the readable / writable flags. We write to it
/// from inside the coordinator closure so the `var coordinationError`
/// inout binding is not touched (avoiding Swift 6 "overlapping
/// accesses" complaints).
private final class ReadWriteStateBox {
    var readable: Bool = false
    var writable: Bool = false
}

/// Box for the optional `NSError` written by `NSFileCoordinator`.
/// Used so the closure can write to it on a nested `throw` without
/// colliding with the coordinator's inout `error:` binding under
/// Swift 6 strict concurrency.
private final class ErrorBox {
    var storage: NSError?
}
