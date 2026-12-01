import Foundation
import Testing
import ReelPodDomain
@testable import ReelPodSession

@testable import ReelPodSession

struct RepositoryHealthCheckerTests {
    @Test
    func issueClassifiesUnavailableICloud() {
        let issue = RepositoryHealthChecker.issue(
            exists: false,
            isDirectory: false,
            readable: false,
            writable: false,
            locationKind: .unavailable
        )

        #expect(issue == .iCloudUnavailable)
    }

    @Test
    func issueClassifiesFilesystemProblemsBeforeLocationWarning() {
        #expect(RepositoryHealthChecker.issue(
            exists: false,
            isDirectory: false,
            readable: false,
            writable: false,
            locationKind: .iCloudDriveFallback
        ) == .missingFolder)

        #expect(RepositoryHealthChecker.issue(
            exists: true,
            isDirectory: false,
            readable: true,
            writable: true,
            locationKind: .iCloudDriveFallback
        ) == .notDirectory)

        #expect(RepositoryHealthChecker.issue(
            exists: true,
            isDirectory: true,
            readable: false,
            writable: true,
            locationKind: .iCloudDriveFallback
        ) == .unreadable)

        #expect(RepositoryHealthChecker.issue(
            exists: true,
            isDirectory: true,
            readable: true,
            writable: false,
            locationKind: .iCloudDriveFallback
        ) == .readOnly)
    }

    @Test
    func issueClassifiesUnknownLocationAfterUsability() {
        let issue = RepositoryHealthChecker.issue(
            exists: true,
            isDirectory: true,
            readable: true,
            writable: true,
            locationKind: .localOrUnknown
        )

        #expect(issue == .notRecognizedAsICloud)
    }
}
