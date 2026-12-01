import ReelPodDomain
import Foundation

struct VideoAvailabilityResolver {
    private let fileManager: FileManager

    init(fileManager: FileManager = .default) {
        self.fileManager = fileManager
    }

    func availability(for url: URL, values: URLResourceValues? = nil) -> VideoAvailability {
        if let values, values.isUbiquitousItem == true {
            return iCloudAvailability(for: url, values: values)
        }

        guard fileManager.fileExists(atPath: url.path) else {
            return .unavailable(String(localized: "The file no longer exists at this path.", bundle: .module))
        }

        guard fileManager.isReadableFile(atPath: url.path) else {
            return .unavailable(String(localized: "ReelPod does not have permission to read this file.", bundle: .module))
        }

        return .available
    }

    private func iCloudAvailability(for url: URL, values: URLResourceValues) -> VideoAvailability {
        switch values.ubiquitousItemDownloadingStatus {
        case .current, .downloaded:
            guard fileManager.isReadableFile(atPath: url.path) else {
                return .unavailable(String(localized: "This iCloud file is present but not readable.", bundle: .module))
            }
            return .available
        case .notDownloaded:
            return .iCloudNotDownloaded
        default:
            if values.ubiquitousItemDownloadingError != nil {
                return .unavailable(String(localized: "iCloud Drive could not download this file.", bundle: .module))
            }
            return .iCloudDownloading
        }
    }
}
