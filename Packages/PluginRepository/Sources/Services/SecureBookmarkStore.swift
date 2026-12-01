import Foundation
import Security
import ProviderReelPod
import ReelPodSuperLogKit
import os

/// iOS-only persistent store for Security-Scoped Bookmark data.
///
/// Uses `kSecClassGenericPassword` so the bookmark data survives app
/// restarts without leaking into backups (when the access group is set
/// appropriately) and without piggybacking on `UserDefaults` (which is
/// intended for preferences, not sensitive credentials).
///
/// A single instance keys items by a stable string identifier. Pass
/// `RepositoryBookmarkKeys.currentRepository` from `RepositoryManager`.
///
/// All operations are `@MainActor` to keep them observable / testable
/// from the same context as the rest of the plugin. Errors are surfaced
/// via `StoreError`; callers should treat them as recoverable —
/// a stale or unreadable bookmark should not crash the app.
@MainActor
final class SecureBookmarkStore: SuperLog {
    nonisolated static let emoji = "🔐"
    nonisolated static let author = "SecureBookmarkStore"
    nonisolated static let verbose = false
    nonisolated static let logger = Logger(
        subsystem: "com.coffic.reelpod",
        category: "plugin.repository.securebookmark"
    )

    /// Identifiers for the bookmarks this plugin keeps in the keychain.
    ///
    /// Only one is used at the moment (the currently selected repository
    /// root). Centralising the keys here keeps the key namespace
    /// self-documenting and lets future features (e.g. per-plugin
    /// bookmarks) extend without a string-typing pass.
    enum Key: String {
        case currentRepository = "reelpod.repository.currentBookmark"
    }

    enum StoreError: Error, LocalizedError, Equatable {
        case unexpectedStatus(OSStatus)
        case unexpectedItemData

        var errorDescription: String? {
            switch self {
            case .unexpectedStatus(let status):
                let message = SecCopyErrorMessageString(status, nil) as String? ?? "OSStatus \(status)"
                return "Keychain error: \(message)"
            case .unexpectedItemData:
                return "Keychain returned unexpected data for the requested bookmark."
            }
        }
    }

    private let service: String

    /// - Parameter service: The `kSecAttrService` value to group this
    ///   plugin's keychain items under. Defaults to a stable value tied
    ///   to the plugin id.
    init(service: String = "com.coffic.reelpod.repository") {
        self.service = service
    }

    // MARK: - Save

    /// Persist a Security-Scoped Bookmark data blob under `key`.
    ///
    /// Existing items for the same `(service, key)` are replaced
    /// atomically. The item is marked non-synchronizable so iCloud
    /// backups of the device do not carry the bookmark to a different
    /// machine where the underlying folder URL would no longer resolve.
    func save(_ data: Data, for key: Key) throws {
        let baseQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key.rawValue
        ]

        // Replace any existing item first; SecItemUpdate would also
        // work, but a delete + add keeps the keychain entry atomic
        // from the caller's point of view when migrating data shapes.
        SecItemDelete(baseQuery as CFDictionary)

        var attributes = baseQuery
        attributes[kSecValueData as String] = data
        // Prevent iCloud Keychain sync: the bookmark is meaningless
        // on another device and we do not want it backed up.
        attributes[kSecAttrSynchronizable as String] = kCFBooleanFalse
        // Store on-device only when the entitlement / device allow it.
        attributes[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly

        let status = SecItemAdd(attributes as CFDictionary, nil)
        guard status == errSecSuccess else {
            if Self.verbose {
                Self.logger.error("\(Self.t)save failed key=\(key.rawValue) status=\(status)")
            }
            throw StoreError.unexpectedStatus(status)
        }
    }

    // MARK: - Load

    /// Read a previously stored bookmark data blob, or `nil` when no
    /// item exists. Returns `StoreError` only when the keychain signals
    /// a real failure; an empty result is reported as `nil` so the
    /// caller can fall back to history reconstruction.
    func load(_ key: Key) throws -> Data? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key.rawValue,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
            kSecUseAuthenticationUI as String: kSecUseAuthenticationUIFail
        ]

        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)

        switch status {
        case errSecSuccess:
            guard let data = result as? Data else {
                throw StoreError.unexpectedItemData
            }
            return data
        case errSecItemNotFound:
            return nil
        default:
            if Self.verbose {
                Self.logger.error("\(Self.t)load failed key=\(key.rawValue) status=\(status)")
            }
            throw StoreError.unexpectedStatus(status)
        }
    }

    // MARK: - Remove

    /// Delete the bookmark for `key`. No-op when the item does not
    /// exist (consistent with delete-by-attribute behaviour).
    func remove(_ key: Key) throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key.rawValue
        ]
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            if Self.verbose {
                Self.logger.error("\(Self.t)remove failed key=\(key.rawValue) status=\(status)")
            }
            throw StoreError.unexpectedStatus(status)
        }
    }

    /// Resolve a bookmark data blob back into a URL, preserving the
    /// `isStale` flag so the caller can decide whether to mint a new
    /// bookmark.
    ///
    /// - Parameter options: Pass `.withSecurityScope` on iOS so the
    ///   returned URL points to the security-scoped resource.
    func resolveURL(
        from data: Data,
        options: NSURL.BookmarkResolutionOptions = []
    ) throws -> (url: URL, isStale: Bool) {
        var stale = false
        let url = try URL(
            resolvingBookmarkData: data,
            options: options,
            relativeTo: nil,
            bookmarkDataIsStale: &stale
        )
        return (url, stale)
    }
}
