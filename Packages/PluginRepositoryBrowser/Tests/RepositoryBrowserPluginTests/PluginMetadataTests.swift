import Testing
@testable import PluginRepositoryBrowser

@MainActor
struct PluginMetadataTests {

    @Test
    func pluginMetadata() {
        let plugin = RepositoryBrowserPluginImpl()

        #expect(plugin.id == "repository-browser")
        #expect(plugin.order == 250)
        #expect(plugin.displayName == "Files")
    }
}
