import Foundation

public enum VideoAvailability: Hashable, Sendable {
    case available
    case iCloudNotDownloaded
    case iCloudDownloading
    case unavailable(String)

    public var isPlayable: Bool {
        switch self {
        case .available:
            true
        case .iCloudNotDownloaded, .iCloudDownloading, .unavailable:
            false
        }
    }

    public var title: String {
        switch self {
        case .available:
            String(localized: "Ready", bundle: .module)
        case .iCloudNotDownloaded:
            String(localized: "Not Downloaded", bundle: .module)
        case .iCloudDownloading:
            String(localized: "Downloading", bundle: .module)
        case .unavailable:
            String(localized: "Unavailable", bundle: .module)
        }
    }

    public var detail: String {
        switch self {
        case .available:
            String(localized: "This video is available on this device.", bundle: .module)
        case .iCloudNotDownloaded:
            String(localized: "This video is in iCloud Drive but has not been downloaded to this device.", bundle: .module)
        case .iCloudDownloading:
            String(localized: "iCloud Drive is downloading this video. Download cancellation is managed by the system outside ReelPod.", bundle: .module)
        case .unavailable(let reason):
            reason
        }
    }

    public var systemImage: String {
        switch self {
        case .available:
            "play.rectangle"
        case .iCloudNotDownloaded:
            "icloud.and.arrow.down"
        case .iCloudDownloading:
            "icloud"
        case .unavailable:
            "exclamationmark.triangle"
        }
    }
}
