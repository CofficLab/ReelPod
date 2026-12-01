import Foundation
import Testing
import ReelPodDomain
@testable import ReelPodSession

@testable import ReelPodSession

@MainActor
struct StorageProviderTests {
    @Test
    func prepareRepositoryCreatesFolderAndReturnsHealth() throws {
        let overrideURL = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: overrideURL) }
        let locator = ICloudRepositoryLocator(
            repositoryFolderName: "ReelPodTestRepository",
            repositoryOverrideURL: overrideURL
        )
        let provider = StorageProvider(locator: locator)

        let snapshot = try provider.prepareRepository()

        #expect(snapshot.url.path == overrideURL.path)
        #expect(FileManager.default.fileExists(atPath: snapshot.url.path))
        #expect(snapshot.health.isReadable)
        #expect(snapshot.health.isWritable)
        #expect(snapshot.health.isDirectory)
    }

    @Test
    func healthReturnsUnavailableWithoutRepositoryURL() {
        let provider = StorageProvider()

        #expect(provider.health(for: nil) == .unavailable)
    }

    @Test
    func stopMonitoringCanBeCalledWithoutActiveMonitor() {
        let provider = StorageProvider()

        provider.stopMonitoringRepository()
        provider.stopMonitoringRepository()
    }

    private func temporaryDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("ReelPodStorageProviderTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
}
