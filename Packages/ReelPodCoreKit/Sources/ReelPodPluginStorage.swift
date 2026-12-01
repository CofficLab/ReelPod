import Foundation

/// 插件数据存储目录管理器（与 Lumi AppConfig 规范保持一致）
///
/// 存储路径：
/// `~/Library/Application Support/com.coffic.reelpod/{PluginName}/`
public enum ReelPodPluginStorage {
    public static func getPluginFolderURL(pluginName: String) -> URL {
        let bundleID = Bundle.main.bundleIdentifier ?? "com.coffic.reelpod"
        let appSupportURL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)

        let root = appSupportURL.appendingPathComponent(bundleID, isDirectory: true)
        let sanitized = sanitizePluginDirectoryName(pluginName)
        let pluginURL = root.appendingPathComponent(sanitized, isDirectory: true)

        try? FileManager.default.createDirectory(at: pluginURL, withIntermediateDirectories: true)
        return pluginURL
    }

    private static func sanitizePluginDirectoryName(_ name: String) -> String {
        let sanitized = name.trimmingCharacters(in: .whitespacesAndNewlines)
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .joined(separator: "_")
        return sanitized.isEmpty ? "Plugin" : sanitized
    }
}
