import Testing
@testable import PluginRepositoryBrowser

struct SidebarContributionTests {

    /// Verifies the plugin conforms to SuperPlugin and has the correct identity.
    @Test
    @MainActor
    func conformsToSuperPlugin() {
        let plugin = RepositoryBrowserPluginImpl()

        // The plugin contributes UI only (no kernel services), so register is a no-op.
        // UI contributions will be wired once the new architecture's
        // UI contribution protocol is defined.
        #expect(plugin.id == "repository-browser")
        #expect(plugin.order == 250)
    }
}
