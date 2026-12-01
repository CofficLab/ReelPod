#if os(iOS)
import XCTest

final class ReelPodIOSUITests: ReelPodUITestCase {
    func testRepositoryFixtureCanStartPlayback() {
        let repositoryTab = app.tabBars.buttons["Repository"]
        XCTAssertTrue(repositoryTab.waitForExistence(timeout: 15), app.debugDescription)
        XCTAssertTrue(element("reelpod.videoLibrary").waitForExistence(timeout: 15))

        let demoVideo = element("reelpod.video.Demo Reel.mp4")
        XCTAssertTrue(demoVideo.waitForExistence(timeout: 10))
        demoVideo.tap()

        let playbackTab = app.tabBars.buttons["Playback"]
        XCTAssertTrue(playbackTab.waitForExistence(timeout: 5), app.debugDescription)
        playbackTab.tap()

        let playback = element("reelpod.playback")
        XCTAssertTrue(playback.waitForExistence(timeout: 10), app.debugDescription)
        let selectedVideo = NSPredicate(
            format: "identifier == %@ AND value == %@",
            "reelpod.playback",
            "Demo Reel.mp4"
        )
        let selectedPlayback = app.descendants(matching: .any)
            .matching(selectedVideo)
            .firstMatch
        XCTAssertTrue(selectedPlayback.waitForExistence(timeout: 10), app.debugDescription)
    }

    func testSettingsListsRepositoryPlaybackAndLibrary() {
        let settingsTab = app.tabBars.buttons["Settings"]
        XCTAssertTrue(settingsTab.waitForExistence(timeout: 15), app.debugDescription)
        settingsTab.tap()

        XCTAssertTrue(element("reelpod.settingsList").waitForExistence(timeout: 10))
        XCTAssertTrue(element("reelpod.setting.repository.settings").exists)
        XCTAssertTrue(element("reelpod.setting.reelpod.playback").exists)
        XCTAssertTrue(element("reelpod.setting.reelpod.library").exists)
    }
}
#endif
