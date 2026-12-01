import KernelCore
import Testing

@testable import PluginPlayback

/// 播放插件的注册元信息契约。
///
/// 说明：原先该文件 import 了并不存在的模块 `PlaybackPlugin`（target 名是
/// `PluginPlayback`），并断言了 `PluginMetadata` 上不存在的 `order` /
/// `shouldRegister` 字段，导致整个测试目标无法编译。此处按真实 API 改写。
@MainActor
struct PluginMetadataTests {
    @Test
    func metadataMatchesRegistryContract() {
        let plugin = PlaybackPluginImpl()
        let metadata = plugin.metadata

        #expect(metadata.id == "playback")
        #expect(metadata.name == "Playback")
        #expect(metadata.category == .core)
        #expect(metadata.policy == .required)
        #expect(plugin.order == 400)
    }
}
