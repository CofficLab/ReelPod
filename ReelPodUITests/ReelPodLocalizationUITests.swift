import XCTest

final class ReelPodLocalizationUITests: ReelPodUITestCase {
    func testVideoLibraryFollowsEnglishAndChineseSystemLanguages() {
        XCTAssertTrue(element("reelpod.video.title").waitForExistence(timeout: 20), app.debugDescription)
        XCTAssertTrue(text("All Videos").waitForExistence(timeout: 10), app.debugDescription)

        app.terminate()
        launchApp(language: "zh-Hans", locale: "zh_CN")

        XCTAssertTrue(element("reelpod.video.title").waitForExistence(timeout: 20), app.debugDescription)
        XCTAssertTrue(text("全部视频").waitForExistence(timeout: 10), app.debugDescription)
    }
}
