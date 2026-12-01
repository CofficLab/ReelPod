#if os(iOS)
import Foundation

/// Tab item for the iOS bottom tab bar.
enum AppTab: Hashable, CaseIterable {
    case repository
    case playback
    case settings

    var title: String {
        switch self {
        case .repository: return String(localized: "Repository", bundle: .main)
        case .playback: return String(localized: "Playback", bundle: .main)
        case .settings: return String(localized: "Settings", bundle: .main)
        }
    }

    var systemImage: String {
        switch self {
        case .repository: return "folder"
        case .playback: return "play.rectangle"
        case .settings: return "gear"
        }
    }
}

/// Root navigation target for the iOS app.
enum AppNavigationTarget: Hashable {
    case playback
}
#endif
