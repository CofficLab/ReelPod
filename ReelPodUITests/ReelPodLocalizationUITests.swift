import XCTest

final class ReelPodLocalizationUITests: ReelPodUITestCase {
    #if os(macOS)
    func testMacSidebarFollowsEnglishAndChineseSystemLanguages() {
        let settingsButton = settingsButtonElement()
        XCTAssertTrue(settingsButton.waitForExistence(timeout: 15), app.debugDescription)
        settingsButton.click()
        XCTAssertTrue(app.buttons["Repository"].waitForExistence(timeout: 10))

        app.terminate()
        launchApp(language: "zh-Hans", locale: "zh_CN")

        let localizedSettingsButton = settingsButtonElement()
        XCTAssertTrue(localizedSettingsButton.waitForExistence(timeout: 15))
        localizedSettingsButton.click()
        XCTAssertTrue(app.buttons["仓库"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["Repository"].exists)
    }

    /// 工具栏齿轮按钮：实际 AX label 是系统图标名（随系统本地化变化）。
    private func settingsButtonElement() -> XCUIElement {
        app.buttons.matching(
            NSPredicate(format: "label IN %@", ["齿轮形状", "Gear Shape", "设置"])
        ).firstMatch
    }
    #else
    func testIOSSettingsFollowsEnglishAndChineseSystemLanguages() {
        let settingsTab = app.tabBars.buttons["Settings"]
        XCTAssertTrue(settingsTab.waitForExistence(timeout: 15), app.debugDescription)
        settingsTab.tap()
        XCTAssertTrue(text("Settings").waitForExistence(timeout: 10))

        app.terminate()
        launchApp(language: "zh-Hans", locale: "zh_CN")

        let localizedSettingsTab = app.tabBars.buttons["设置"]
        XCTAssertTrue(localizedSettingsTab.waitForExistence(timeout: 15), app.debugDescription)
        localizedSettingsTab.tap()
        XCTAssertTrue(text("设置").waitForExistence(timeout: 10))
        XCTAssertFalse(text("Settings").exists)
    }
    #endif
}
