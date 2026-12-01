#if os(iOS)
import XCTest

final class ReelPodIOSUITests: ReelPodUITestCase {
    func testVideoLibraryIsShownAtLaunch() {
        XCTAssertTrue(element("reelpod.video.title").waitForExistence(timeout: 20), app.debugDescription)
        XCTAssertTrue(element("reelpod.video.import").exists)
    }

    func testSettingsEntryOpensSettings() {
        let settingsButton = element("reelpod.navigation-bar.settings")
        XCTAssertTrue(settingsButton.waitForExistence(timeout: 15), app.debugDescription)
        settingsButton.tap()
        XCTAssertTrue(element("reelpod.settings.ready").waitForExistence(timeout: 15), app.debugDescription)
    }
}
#endif
