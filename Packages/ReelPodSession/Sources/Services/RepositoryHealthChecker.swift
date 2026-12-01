import ReelPodDomain
import Foundation
import os
import ReelPodSuperLogKit

struct RepositoryHealthChecker: SuperLog {
    static let logger = Logger(subsystem: "com.coffic.reelpod", category: "health")
    static let emoji = "🔍"
    static let verbose = false

    func check(url: URL?, locator: ICloudRepositoryLocator = ICloudRepositoryLocator()) -> RepositoryHealth {
        guard let url else {
            if Self.verbose {
                Self.logger.warning("\(Self.t) url is nil")
            }
            return .unavailable
        }

        var isDirectory: ObjCBool = false
        let exists = FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory)
        let readable = FileManager.default.isReadableFile(atPath: url.path)
        let writable = FileManager.default.isWritableFile(atPath: url.path)
        let locationKind = locationKind(for: url, locator: locator)
        let issue = Self.issue(
            exists: exists,
            isDirectory: isDirectory.boolValue,
            readable: readable,
            writable: writable,
            locationKind: locationKind
        )

        if Self.verbose {
            Self.logger.info("\(Self.t) url=\(url.path), exists=\(exists), readable=\(readable), writable=\(writable), locationKind=\(String(describing: locationKind)), issue=\(String(describing: issue))")
        }

        return RepositoryHealth(
            locationKind: locationKind,
            issue: issue,
            isReadable: exists && readable,
            isWritable: exists && writable,
            isDirectory: exists && isDirectory.boolValue,
            message: message(
                issue: issue,
                locationKind: locationKind
            )
        )
    }

    static func issue(
        exists: Bool,
        isDirectory: Bool,
        readable: Bool,
        writable: Bool,
        locationKind: RepositoryHealth.LocationKind
    ) -> RepositoryHealth.Issue {
        if locationKind == .unavailable {
            return .iCloudUnavailable
        }

        guard exists else {
            return .missingFolder
        }

        guard isDirectory else {
            return .notDirectory
        }

        guard readable else {
            return .unreadable
        }

        guard writable else {
            return .readOnly
        }

        if locationKind == .localOrUnknown {
            return .notRecognizedAsICloud
        }

        return .none
    }

    private func locationKind(for url: URL, locator: ICloudRepositoryLocator) -> RepositoryHealth.LocationKind {
        if FileManager.default.url(forUbiquityContainerIdentifier: locator.ubiquityContainerIdentifier) != nil {
            return .ubiquityContainer
        }

        #if os(macOS)
        if url.path.contains("/Library/Mobile Documents/com~apple~CloudDocs/") {
            return .iCloudDriveFallback
        }
        #endif

        return .localOrUnknown
    }

    private func message(
        issue: RepositoryHealth.Issue,
        locationKind: RepositoryHealth.LocationKind
    ) -> String {
        switch issue {
        case .iCloudUnavailable:
            return String(localized: "iCloud Drive is unavailable. Sign in to iCloud and enable iCloud Drive for this app, then refresh.", bundle: .module)
        case .missingFolder:
            return String(localized: "The repository folder does not exist yet.", bundle: .module)
        case .notDirectory:
            return String(localized: "The repository path exists, but it is not a folder.", bundle: .module)
        case .unreadable:
            return String(localized: "ReelPod cannot read this repository folder.", bundle: .module)
        case .readOnly:
            return String(localized: "ReelPod can read this repository folder, but cannot write to it.", bundle: .module)
        case .notRecognizedAsICloud:
            return String(localized: "The folder is usable, but it is not recognized as iCloud Drive.", bundle: .module)
        case .none:
            switch locationKind {
            case .ubiquityContainer:
                return String(localized: "Using the configured iCloud container.", bundle: .module)
            case .iCloudDriveFallback:
                return String(localized: "Using the iCloud Drive folder fallback.", bundle: .module)
            case .localOrUnknown:
                return String(localized: "The folder is usable, but it is not recognized as iCloud Drive.", bundle: .module)
            case .unavailable:
                return String(localized: "iCloud Drive is unavailable.", bundle: .module)
            }
        }
    }
}
