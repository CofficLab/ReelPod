import Foundation
import os
import ReelPodSuperLogKit

/// Persists repository browser UI state in the plugin data directory.
///
/// Storage location:
/// `<kernel.storage.pluginDataDirectory(for: "repository-browser")>/settings.plist`
final class RepositoryBrowserStateStore: SuperLog {
    nonisolated static let emoji = "📁"
    nonisolated static let author = "RepositoryBrowserStateStore"
    nonisolated static let verbose = false
    nonisolated static let logger = Logger(subsystem: "com.coffic.reelpod", category: "repository-browser.state")

    private let fileManager: FileManager
    private let pluginDirectory: URL
    private let settingsURL: URL
    private let corruptSettingsURL: URL

    init(pluginDirectory: URL, fileManager: FileManager = .default) {
        self.fileManager = fileManager
        self.pluginDirectory = pluginDirectory
        self.settingsURL = pluginDirectory.appendingPathComponent("settings.plist")
        self.corruptSettingsURL = pluginDirectory.appendingPathComponent("settings.corrupt.plist")

        do {
            try fileManager.createDirectory(at: pluginDirectory, withIntermediateDirectories: true)
        } catch {
            Self.logger.error("\(Self.t)Create state directory failed: \(error.localizedDescription)")
        }
    }

    func expandedPaths(for repositoryRoot: URL) -> Set<String> {
        let key = expandedPathsKey(for: repositoryRoot)
        guard let paths = readSettings()[key] as? [String] else { return [] }
        return Set(paths)
    }

    func setExpandedPaths(_ paths: Set<String>, for repositoryRoot: URL) {
        let key = expandedPathsKey(for: repositoryRoot)
        var settings = readSettings()
        settings[key] = paths.sorted()
        writeSettings(settings)
    }

    func setExpanded(_ isExpanded: Bool, path: String, for repositoryRoot: URL) {
        var paths = expandedPaths(for: repositoryRoot)
        if isExpanded {
            paths.insert(path)
        } else {
            paths.remove(path)
        }
        setExpandedPaths(paths, for: repositoryRoot)
    }

    private func expandedPathsKey(for repositoryRoot: URL) -> String {
        "expanded_paths.\(sanitize(repositoryRoot.standardizedFileURL.path))"
    }

    private func sanitize(_ key: String) -> String {
        key.data(using: .utf8).map { data in
            data.map { byte in String(format: "%02x", byte) }.joined()
        } ?? key
    }

    private func readSettings() -> [String: Any] {
        guard fileManager.fileExists(atPath: settingsURL.path) else { return [:] }

        do {
            let data = try Data(contentsOf: settingsURL)
            let plist = try PropertyListSerialization.propertyList(from: data, options: [], format: nil)
            guard let settings = plist as? [String: Any] else {
                Self.logger.error("\(Self.t)Read state failed: root plist is not a dictionary")
                quarantineCorruptSettings()
                return [:]
            }
            return settings
        } catch {
            Self.logger.error("\(Self.t)Read state failed: \(error.localizedDescription)")
            quarantineCorruptSettings()
            return [:]
        }
    }

    private func writeSettings(_ settings: [String: Any]) {
        let data: Data
        do {
            data = try PropertyListSerialization.data(
                fromPropertyList: settings,
                format: .binary,
                options: 0
            )
        } catch {
            Self.logger.error("\(Self.t)Encode state failed: \(error.localizedDescription)")
            return
        }

        let tmpURL = pluginDirectory.appendingPathComponent("settings.tmp")
        do {
            try fileManager.createDirectory(at: pluginDirectory, withIntermediateDirectories: true)
            try data.write(to: tmpURL, options: .atomic)
            if fileManager.fileExists(atPath: settingsURL.path) {
                _ = try fileManager.replaceItemAt(settingsURL, withItemAt: tmpURL)
            } else {
                try fileManager.moveItem(at: tmpURL, to: settingsURL)
            }
        } catch {
            Self.logger.error("\(Self.t)Persist state failed: \(error.localizedDescription)")
            try? fileManager.removeItem(at: tmpURL)
        }
    }

    private func quarantineCorruptSettings() {
        guard fileManager.fileExists(atPath: settingsURL.path) else { return }

        do {
            if fileManager.fileExists(atPath: corruptSettingsURL.path) {
                try fileManager.removeItem(at: corruptSettingsURL)
            }
            try fileManager.moveItem(at: settingsURL, to: corruptSettingsURL)
        } catch {
            Self.logger.error("\(Self.t)Quarantine corrupt state failed: \(error.localizedDescription)")
        }
    }
}
