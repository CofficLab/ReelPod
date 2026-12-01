import Foundation
import Testing
@testable import PluginRepositoryBrowser

struct RepositoryBrowserStateStoreTests {

    @Test
    func expandedPathsRoundTrip() throws {
        let directory = try makeTemporaryDirectory()
        let store = RepositoryBrowserStateStore(pluginDirectory: directory)
        let repositoryRoot = URL(fileURLWithPath: "/repo")

        store.setExpandedPaths(["Shows", "Shows/Season 1"], for: repositoryRoot)

        let reloadedStore = RepositoryBrowserStateStore(pluginDirectory: directory)
        #expect(reloadedStore.expandedPaths(for: repositoryRoot) == ["Shows", "Shows/Season 1"])
    }

    @Test
    func expandedPathsAreIsolatedByRepositoryRoot() throws {
        let directory = try makeTemporaryDirectory()
        let store = RepositoryBrowserStateStore(pluginDirectory: directory)

        store.setExpandedPaths(["A"], for: URL(fileURLWithPath: "/repo/a"))
        store.setExpandedPaths(["B"], for: URL(fileURLWithPath: "/repo/b"))

        #expect(store.expandedPaths(for: URL(fileURLWithPath: "/repo/a")) == ["A"])
        #expect(store.expandedPaths(for: URL(fileURLWithPath: "/repo/b")) == ["B"])
    }

    @Test
    func setExpandedAddsAndRemovesPath() throws {
        let directory = try makeTemporaryDirectory()
        let store = RepositoryBrowserStateStore(pluginDirectory: directory)
        let repositoryRoot = URL(fileURLWithPath: "/repo")

        store.setExpanded(true, path: "Shows", for: repositoryRoot)
        #expect(store.expandedPaths(for: repositoryRoot) == ["Shows"])

        store.setExpanded(false, path: "Shows", for: repositoryRoot)
        #expect(store.expandedPaths(for: repositoryRoot).isEmpty)
    }

    private func makeTemporaryDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }
}
