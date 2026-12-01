import XCTest

class ReelPodUITestCase: XCTestCase {
    var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        launchApp(language: "en", locale: "en_US")
    }

    func launchApp(language: String, locale: String) {
        app = XCUIApplication()
        app.launchArguments += [
            "-ReelPodUITesting",
            "-AppleLanguages", "(\(language))",
            "-AppleLocale", locale
        ]
        app.launchEnvironment["REELPOD_UI_TEST_REPOSITORY"] = "ReelPodUITesting"
        app.launch()
        #if os(macOS)
        app.activate()
        openMainWindowIfNeeded()
        #endif
    }

    #if os(macOS)
    private func openMainWindowIfNeeded() {
        let windowMenu = app.menuBars.menuBarItems["Window"]
        let localizedWindowMenu = app.menuBars.menuBarItems["窗口"]
        let menu = windowMenu.exists ? windowMenu : localizedWindowMenu
        guard menu.exists else { return }

        menu.click()
        let mainWindowItem = menu.menus.firstMatch.menuItems
            .matching(identifier: "makeKeyAndOrderFront:")
            .firstMatch
        if mainWindowItem.exists {
            mainWindowItem.click()
        }
    }
    #endif

    func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(identifier: identifier)
            .firstMatch
    }

    func text(_ value: String) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "label == %@ OR value == %@", value, value))
            .firstMatch
    }
}
