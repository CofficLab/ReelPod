import XCTest
@testable import PluginiOSPlayback

@MainActor
final class iOSPlaybackPluginMetadataTests: XCTestCase {
    func testPluginMetadata() throws {
        let impl = iOSPlaybackPluginImpl()
        XCTAssertEqual(impl.id, "ios-playback")
        XCTAssertEqual(impl.order, 400)
    }
}
