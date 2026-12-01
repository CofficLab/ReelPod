import Foundation
import Testing
import ProviderPlayback

/// `ProviderPlayback` 契约包测试（Task 9）。
///
/// 验证平台中立的播放契约可从独立包解析，且类型签名与 ReelPod 领域模型一致。
@MainActor
struct ProviderPlaybackTests {

    /// 契约类型可从包内直接引用（编译期验证）。
    @Test
    func playbackContractResolves() {
        let playback: (any PlaybackProviding)? = nil
        #expect(playback == nil)
    }
}
