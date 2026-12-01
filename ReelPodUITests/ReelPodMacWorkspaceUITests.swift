#if os(macOS)
import XCTest

final class ReelPodMacWorkspaceUITests: ReelPodUITestCase {
    /// 侧边栏中的视频文件行（按 label 匹配，实际 AX 无稳定 id）。
    private func videoRow(_ name: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label == %@", name)).firstMatch
    }

    func testRepositoryTreeCanStartPlayback() {
        // 点击侧边栏视频后应进入播放器视图（窗口标题变为视频名）。
        let demoVideo = videoRow("Demo Reel.mp4")
        XCTAssertTrue(demoVideo.waitForExistence(timeout: 15), app.debugDescription)
        demoVideo.click()

        let playerWindow = app.windows.matching(
            NSPredicate(format: "title CONTAINS %@", "Demo Reel")
        ).firstMatch
        XCTAssertTrue(playerWindow.waitForExistence(timeout: 10), "点击视频后未进入播放器窗口")
        // 播放器视图应暴露基本控制（标签随系统本地化变化，中英文双候选）。
        let controlLabels = [
            "Skip Back 15 Seconds", "Skip Forward 15 Seconds", "Retry", "playback speed", "More Controls",
            "快退15秒钟", "向前跳15秒钟", "重试", "播放速度", "更多控制",
        ]
        let hasControl = controlLabels.contains { label in
            app.descendants(matching: .any)
                .matching(NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", label, label))
                .firstMatch.exists
        }
        XCTAssertTrue(hasControl, "播放器视图缺少基本控制")
    }

    func testSettingsToolbarOpensSettingsWindow() {
        let settingsButton = settingsButtonElement()
        XCTAssertTrue(settingsButton.waitForExistence(timeout: 15), app.debugDescription)
        settingsButton.click()

        let repositoryTab = app.buttons["Repository"]
        XCTAssertTrue(repositoryTab.waitForExistence(timeout: 10), "设置窗口缺少 Repository 标签")
        repositoryTab.click()
        XCTAssertTrue(text("Current Repository").waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertTrue(text("Default Repository").exists)
        XCTAssertTrue(text("Repository History").exists)
    }

    /// 工具栏齿轮按钮：实际 AX label 是系统图标名（随系统本地化变化）。
    func settingsButtonElement() -> XCUIElement {
        app.buttons.matching(
            NSPredicate(format: "label IN %@", ["齿轮形状", "Gear Shape", "设置"])
        ).firstMatch
    }
}
#endif
