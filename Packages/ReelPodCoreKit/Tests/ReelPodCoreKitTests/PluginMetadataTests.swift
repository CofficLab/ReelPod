import Testing
@testable import ReelPodCoreKit

struct PluginMetadataTests {
    @Test
    func alwaysOnPolicyRegistersByDefault() {
        let metadata = PluginMetadata(
            id: "demo",
            displayName: "Demo",
            description: "Demo plugin"
        )

        #expect(metadata.shouldRegister)
        #expect(metadata.policy == .alwaysOn)
    }

    @Test
    func disabledPolicySkipsRegistration() {
        let metadata = PluginMetadata(
            id: "hidden",
            displayName: "Hidden",
            description: "Hidden plugin",
            policy: .disabled
        )

        #expect(!metadata.shouldRegister)
    }
}
