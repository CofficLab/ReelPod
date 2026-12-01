import Foundation

/// 轻量级播放列表存储，使用 UserDefaults（播放列表数据量小，不需要 SwiftData）
struct VideoPlaylistRepo {
    private static let storageKey = "ReelPod.Playlist.Default.v1"

    private let userDefaults: UserDefaults

    init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
    }

    func loadKeys() -> [String] {
        userDefaults.stringArray(forKey: Self.storageKey) ?? []
    }

    func contains(_ url: URL) -> Bool {
        loadKeys().contains(url.standardizedFileURL.path)
    }

    func add(_ url: URL) {
        let key = url.standardizedFileURL.path
        var keys = loadKeys()
        guard !keys.contains(key) else { return }
        keys.append(key)
        userDefaults.set(keys, forKey: Self.storageKey)
    }

    func remove(_ url: URL) {
        let key = url.standardizedFileURL.path
        userDefaults.set(loadKeys().filter { $0 != key }, forKey: Self.storageKey)
    }

    func move(from sourceURL: URL, to destinationURL: URL) {
        let sourceKey = sourceURL.standardizedFileURL.path
        let destinationKey = destinationURL.standardizedFileURL.path
        let keys = loadKeys().map { $0 == sourceKey ? destinationKey : $0 }
        userDefaults.set(deduplicated(keys), forKey: Self.storageKey)
    }

    func clearAll() {
        userDefaults.removeObject(forKey: Self.storageKey)
    }

    private func deduplicated(_ keys: [String]) -> [String] {
        keys.reduce(into: [String]()) { result, key in
            guard !result.contains(key) else { return }
            result.append(key)
        }
    }
}
