import Foundation
import Testing
import ReelPodDomain
@testable import ReelPodSession

@testable import ReelPodSession

struct ICloudRepositoryLocatorTests {
    @Test
    func defaultContainerIdentifierIsFormalReelPodContainer() {
        #expect(ICloudRepositoryLocator.defaultUbiquityContainerIdentifier == "iCloud.com.coffic.reelpod")
        #expect(ICloudRepositoryLocator().ubiquityContainerIdentifier == "iCloud.com.coffic.reelpod")
    }

    @Test
    func containerRepositoryURLUsesDocumentsFolder() {
        let containerURL = URL(filePath: "/iCloud/com.coffic.reelpod", directoryHint: .isDirectory)

        let url = ICloudRepositoryLocator.repositoryURL(containerURL: containerURL)

        #expect(url?.path == "/iCloud/com.coffic.reelpod/Documents/ReelPod")
    }

    @Test
    func customRepositoryFolderNameIsApplied() {
        let containerURL = URL(filePath: "/iCloud/com.coffic.reelpod", directoryHint: .isDirectory)

        let url = ICloudRepositoryLocator.repositoryURL(
            containerURL: containerURL,
            repositoryFolderName: "Videos"
        )

        #expect(url?.path == "/iCloud/com.coffic.reelpod/Documents/Videos")
    }

    @Test
    func repositoryURLIsNilWithoutContainer() {
        let url = ICloudRepositoryLocator.repositoryURL(containerURL: nil)

        #expect(url == nil)
    }

    @Test
    func repositoryOverrideURLWinsForUITesting() {
        let overrideURL = URL(filePath: "/tmp/ReelPodUITesting", directoryHint: .isDirectory)
        let locator = ICloudRepositoryLocator(
            ubiquityContainerIdentifier: nil,
            repositoryFolderName: "Ignored",
            repositoryOverrideURL: overrideURL
        )

        #expect(locator.repositoryURL() == overrideURL)
    }
}
