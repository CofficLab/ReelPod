import Testing
@testable import PluginRepository

@MainActor
struct PluginMetadataTests {
    @Test
    func pluginMetadata() {
        let plugin = RepositoryPlugin()

        #expect(plugin.id == "repository")
        #expect(plugin.order == 100)
        #expect(plugin.displayName == "Repository")
    }
}