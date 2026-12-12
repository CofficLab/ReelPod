import XCTest
@testable import PluginVideoRepository

/// 视频仓库是 ReelPod 的唯一数据来源，必须始终启用。
final class PluginVideoRepositoryPolicyTests: XCTestCase {
    @MainActor
    func testRepositoryPluginIsRequired() {
        XCTAssertEqual(PluginVideoRepository.shared.metadata.policy, .required)
    }
}