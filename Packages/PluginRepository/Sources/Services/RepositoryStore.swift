import Foundation
import ProviderStorage
import ProviderReelPod

/// Persists repository history as JSON.
///
/// Storage location: `<storage.pluginDataDirectory(for: "Repository")>/settings/history.json`
@MainActor
final class RepositoryStore {
    private static let historyFileName = "history.json"
    private static let maxHistoryEntries = 20
    
    private let historyFileURL: URL
    
    init(storage: any StorageProviding) {
        let pluginDir = storage.pluginDataDirectory(for: "Repository")
        let settingsDir = pluginDir.appendingPathComponent("settings", isDirectory: true)
        try? FileManager.default.createDirectory(at: settingsDir, withIntermediateDirectories: true)
        self.historyFileURL = settingsDir.appendingPathComponent(Self.historyFileName)
    }
    
    func loadHistory() -> [RepositoryHistoryEntry] {
        guard let data = try? Data(contentsOf: historyFileURL),
              let entries = try? JSONDecoder().decode([RepositoryHistoryEntry].self, from: data)
        else {
            return []
        }
        return entries
    }
    
    func saveHistory(_ entries: [RepositoryHistoryEntry]) {
        guard let data = try? JSONEncoder().encode(entries) else { return }
        try? data.write(to: historyFileURL, options: .atomic)
    }
    
    func addOrUpdate(_ url: URL, in entries: [RepositoryHistoryEntry]) -> [RepositoryHistoryEntry] {
        let normalized = url.standardizedFileURL
        var updated = entries.filter { $0.url != normalized }
        updated.insert(RepositoryHistoryEntry(url: normalized, lastUsedAt: .now), at: 0)
        return Array(updated.prefix(Self.maxHistoryEntries))
    }
    
    func remove(_ url: URL, from entries: [RepositoryHistoryEntry]) -> [RepositoryHistoryEntry] {
        let normalized = url.standardizedFileURL
        return entries.filter { $0.url != normalized }
    }
}
