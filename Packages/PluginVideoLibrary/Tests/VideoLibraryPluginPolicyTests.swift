import Testing
@testable import PluginVideoLibrary

/// 视频库是 ReelPod 唯一的内容页面，必须始终启用。
struct VideoLibraryPluginPolicyTests {
    @Test("视频库插件是宿主必需能力，用户不可启停")
    @MainActor
    func pluginIsRequired() {
        #expect(VideoLibraryPlugin.shared.metadata.policy == .required)
    }
}