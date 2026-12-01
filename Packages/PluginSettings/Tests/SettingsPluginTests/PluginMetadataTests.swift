import Testing
@testable import PluginSettings

@MainActor
struct PluginMetadataTests {
    @Test
    func metadataMatchesRegistryContract() {
        let plugin = SettingsPluginImpl()
        let metadata = plugin.metadata

        #expect(metadata.id == "settings")
        #expect(plugin.order == 100)
        #expect(metadata.policy == .required)
    }
}
