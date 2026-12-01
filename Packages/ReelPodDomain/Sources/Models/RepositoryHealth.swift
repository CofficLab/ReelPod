import Foundation

public struct RepositoryHealth: Equatable, Sendable {
    public enum LocationKind: Equatable, Sendable {
        case ubiquityContainer
        case iCloudDriveFallback
        case unavailable
        case localOrUnknown

        public var title: String {
            switch self {
            case .ubiquityContainer:
                String(localized: "iCloud Container", bundle: .module)
            case .iCloudDriveFallback:
                String(localized: "iCloud Drive", bundle: .module)
            case .unavailable:
                String(localized: "Unavailable", bundle: .module)
            case .localOrUnknown:
                String(localized: "Local or Unknown", bundle: .module)
            }
        }
    }

    public enum Issue: Equatable, Sendable {
        case none
        case iCloudUnavailable
        case missingFolder
        case notDirectory
        case unreadable
        case readOnly
        case notRecognizedAsICloud

        public var title: String {
            switch self {
            case .none:
                String(localized: "Ready", bundle: .module)
            case .iCloudUnavailable:
                String(localized: "iCloud Unavailable", bundle: .module)
            case .missingFolder:
                String(localized: "Folder Missing", bundle: .module)
            case .notDirectory:
                String(localized: "Not a Folder", bundle: .module)
            case .unreadable:
                String(localized: "Unreadable", bundle: .module)
            case .readOnly:
                String(localized: "Read Only", bundle: .module)
            case .notRecognizedAsICloud:
                String(localized: "Not iCloud Drive", bundle: .module)
            }
        }
    }

    public let locationKind: LocationKind
    public let issue: Issue
    public let isReadable: Bool
    public let isWritable: Bool
    public let isDirectory: Bool
    public let message: String

    public init(
        locationKind: LocationKind,
        issue: Issue,
        isReadable: Bool,
        isWritable: Bool,
        isDirectory: Bool,
        message: String
    ) {
        self.locationKind = locationKind
        self.issue = issue
        self.isReadable = isReadable
        self.isWritable = isWritable
        self.isDirectory = isDirectory
        self.message = message
    }

    public var statusTitle: String {
        issue.title
    }

    public static let unavailable = RepositoryHealth(
        locationKind: .unavailable,
        issue: .iCloudUnavailable,
        isReadable: false,
        isWritable: false,
        isDirectory: false,
        message: "iCloud Drive is unavailable."
    )
}
