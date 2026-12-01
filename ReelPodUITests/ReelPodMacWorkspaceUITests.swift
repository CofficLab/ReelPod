#if os(macOS)
import XCTest

final class ReelPodMacWorkspaceUITests: ReelPodUITestCase {
    func testVideoLibraryIsShownAtLaunch() {
        XCTAssertTrue(element("reelpod.video.title").waitForExistence(timeout: 20), app.debugDescription)
        XCTAssertTrue(element("reelpod.video.sidebar").exists)
    }

    func testSettingsToolbarOpensSettingsWindow() {
        let settingsButton = element("reelpod.toolbar.settings")
        XCTAssertTrue(settingsButton.waitForExistence(timeout: 15), app.debugDescription)
        settingsButton.click()
        XCTAssertTrue(element("reelpod.settings.ready").waitForExistence(timeout: 15), app.debugDescription)
    }
}
#endif
