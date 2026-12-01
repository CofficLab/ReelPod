import Foundation

public enum RepositoryState: Equatable {
    case idle
    case locating
    case scanning(URL)
    case ready(URL, Int)
    case unavailable(String)

    public var title: String {
        switch self {
        case .idle:
            String(localized: "Ready", bundle: .module)
        case .locating:
            String(localized: "Locating iCloud Drive", bundle: .module)
        case .scanning:
            String(localized: "Scanning Videos", bundle: .module)
        case .ready:
            String(localized: "Library Ready", bundle: .module)
        case .unavailable:
            String(localized: "Library Unavailable", bundle: .module)
        }
    }

    public var detail: String {
        switch self {
        case .idle:
            String(localized: "Waiting for the repository to load.", bundle: .module)
        case .locating:
            String(localized: "Checking the configured iCloud container.", bundle: .module)
        case .scanning(let url):
            Self.friendlyPath(for: url)
        case .ready(let url, let count):
            "\(count) video files in \(Self.friendlyPath(for: url))."
        case .unavailable(let message):
            message
        }
    }

    /// Returns a user-friendly display string for a repository URL.
    /// For iCloud Drive URLs, extracts the folder name to produce
    /// something like "iCloud Drive/ReelPod" instead of a raw path.
    public static func friendlyPath(for url: URL) -> String {
        let path = url.path
        // iCloud Drive structure: .../Mobile Documents/iCloud~<container>/Documents/<app-folder>
        if let range = path.range(of: "Mobile Documents/") {
            let remainder = path[range.upperBound...]
            let components = remainder.split(separator: "/", omittingEmptySubsequences: true)
            // Skip container (1st) and Documents (2nd) to get the user-facing folder name
            let userPath = components.dropFirst().dropFirst().joined(separator: "/")
            if !userPath.isEmpty {
                return String(localized: "iCloud Drive", bundle: .module) + "/" + userPath
            }
            return String(localized: "iCloud Drive", bundle: .module)
        }
        return url.lastPathComponent
    }

    public var isWorking: Bool {
        switch self {
        case .locating, .scanning:
            true
        case .idle, .ready, .unavailable:
            false
        }
    }

    public var canRetry: Bool {
        switch self {
        case .unavailable:
            true
        case .idle, .locating, .scanning, .ready:
            false
        }
    }

    /// True when the repository failed specifically because iCloud is
    /// not signed in or not enabled.  In this state the UI should offer
    /// a shortcut to open system Settings so the user can fix it.
    public var isUnavailableICloud: Bool {
        guard case .unavailable(let message) = self else { return false }
        return message.localizedCaseInsensitiveContains("iCloud")
    }
}
