import Foundation
import ProviderReelPod
import ReelPodSuperLogKit
import os

/// 负责管理和恢复仓库历史记录。
@MainActor
final class RepositoryHistoryManager: SuperLog {
    nonisolated static let emoji = "📜"
    nonisolated static let author = "RepositoryHistoryManager"
    nonisolated static let verbose = false
    nonisolated static let logger = Logger(subsystem: "com.coffic.reelpod", category: "plugin.repository.history")
    
    private let store: RepositoryStore?
    private let locator: RepositoryLocator
    
    init(store: RepositoryStore?, locator: RepositoryLocator) {
        self.store = store
        self.locator = locator
    }
    
    /// 恢复历史记录，返回 (recentRepositories, repositoryURL)。
    func restore() -> (recentRepositories: [RepositoryHistoryEntry], repositoryURL: URL?) {
        if Self.verbose {
            Self.logger.info("\(Self.t)Restoring repository history")
        }
        
        guard let store else {
            if Self.verbose {
                Self.logger.warning("\(Self.t)Store not available, skipping history restore")
            }
            return ([], nil)
        }
        
        let defaultURL = locator.defaultRepositoryURL
        let loadedHistory = store.loadHistory()
        
        if Self.verbose {
            Self.logger.info("\(Self.t)Loaded \(loadedHistory.count) history entries")
        }
        
        let history = loadedHistory.map { entry in
            RepositoryHistoryEntry(
                url: RepositoryLocator.normalizedRepositoryURL(entry.url, defaultURL: defaultURL),
                lastUsedAt: entry.lastUsedAt
            )
        }

        // 过滤掉不可访问的路径——必须用 FileSystemProbe 才能照顾到
        // iCloud Drive / Files 这类 File Provider URL；裸 fileExists
        // 会把它们误判为不存在，导致启动后历史被清空。
        let validHistory = Self.deduplicatedHistory(history).filter { entry in
            FileSystemProbe.isReachable(entry.url)
        }
        
        if Self.verbose {
            Self.logger.info("\(Self.t)Valid history entries: \(validHistory.count)/\(history.count)")
        }
        
        var recentRepositories: [RepositoryHistoryEntry] = []
        var repositoryURL: URL? = nil
        
        // 如果历史为空，使用默认路径
        if validHistory.isEmpty {
            if Self.verbose {
                Self.logger.info("\(Self.t)History empty, using default URL: \(defaultURL?.path ?? "nil")")
            }
            if let defaultURL {
                let updatedHistory = store.addOrUpdate(defaultURL, in: [])
                store.saveHistory(updatedHistory)
                recentRepositories = updatedHistory
                repositoryURL = defaultURL
            }
        } else {
            if Self.verbose {
                Self.logger.info("\(Self.t)Using existing history, current: \(validHistory.first?.url.path ?? "nil")")
            }
            recentRepositories = validHistory
            repositoryURL = validHistory.first?.url
            
            if history != loadedHistory {
                store.saveHistory(validHistory)
            }
        }
        
        if Self.verbose {
            Self.logger.info("\(Self.t)restoreHistory complete: repositoryURL=\(repositoryURL?.path ?? "nil")")
        }
        
        return (recentRepositories, repositoryURL)
    }
    
    /// 更新历史记录。
    func updateHistory(currentURL: URL, recentRepositories: [RepositoryHistoryEntry]) -> [RepositoryHistoryEntry] {
        guard let store else { return recentRepositories }
        
        let updatedHistory = store.addOrUpdate(currentURL, in: recentRepositories)
        store.saveHistory(updatedHistory)
        
        if Self.verbose {
            Self.logger.info("\(Self.t)Updated history: \(updatedHistory.count) entries")
        }
        
        return updatedHistory
    }
    
    /// 从历史中移除指定 URL。
    func removeFromHistory(url: URL, recentRepositories: [RepositoryHistoryEntry]) -> [RepositoryHistoryEntry] {
        guard let store else { return recentRepositories }
        
        let updatedHistory = store.remove(url, from: recentRepositories)
        store.saveHistory(updatedHistory)
        
        return updatedHistory
    }
    
    /// 去重历史记录。
    static func deduplicatedHistory(_ entries: [RepositoryHistoryEntry]) -> [RepositoryHistoryEntry] {
        var seen = Set<URL>()
        var result: [RepositoryHistoryEntry] = []
        
        for entry in entries {
            let normalizedURL = entry.url.standardizedFileURL
            guard !seen.contains(normalizedURL) else { continue }
            seen.insert(normalizedURL)
            result.append(RepositoryHistoryEntry(url: normalizedURL, lastUsedAt: entry.lastUsedAt))
        }
        
        return result
    }
}
