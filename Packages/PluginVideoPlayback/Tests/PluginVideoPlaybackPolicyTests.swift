import XCTest
@testable import PluginVideoPlayback

/// 播放是视频库场景的核心能力，必须始终启用。
final class PluginVideoPlaybackPolicyTests: XCTestCase {
    @MainActor
    func testPlaybackPluginIsRequired() {
        XCTAssertEqual(PluginVideoPlayback.shared.metadata.policy, .required)
    }
}