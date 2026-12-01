import Foundation

public enum RepositoryError: Error, LocalizedError {
    case pathNotExists(String)
    case notDirectory(String)
    case noRepositorySelected
    case notReadable(String)
    case notWritable(String)
    case defaultRepositoryUnavailable
    case unsupportedPlatform
    case storageRequired

    public var errorDescription: String? {
        switch self {
        case .pathNotExists(let path):
            return String(format: String(localized: "Path does not exist: %@", bundle: .module), path)
        case .notDirectory(let path):
            return String(format: String(localized: "Path is not a directory: %@", bundle: .module), path)
        case .noRepositorySelected:
            return String(localized: "No repository selected", bundle: .module)
        case .notReadable(let path):
            return String(format: String(localized: "Path is not readable: %@", bundle: .module), path)
        case .notWritable(let path):
            return String(format: String(localized: "Path is not writable: %@", bundle: .module), path)
        case .defaultRepositoryUnavailable:
            return String(localized: "Default repository is unavailable. Please make sure you are signed in to iCloud and iCloud Drive is enabled.", bundle: .module)
        case .unsupportedPlatform:
            return String(localized: "Unsupported platform", bundle: .module)
        case .storageRequired:
            return String(localized: "Repository plugin requires Storage service but it is not registered in the kernel.", bundle: .module)
        }
    }
}
