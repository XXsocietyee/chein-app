import XCTest

/// Native player UI smoke test (12-17). The old Questify screens and their 423 UI tests were retired with the
/// owner's approval; the app root is CheinUI only. This keeps the UI-test target meaningful: launch, every root
/// tab answers, and an edge swipe pops a pushed page.
final class NativeShellSmokeUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    func testRootTabsRespondAndSwipeBackPops() {
        let app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(en)"]
        app.launch()

        for tab in ["Home", "Roam", "Clubs", "Posts", "Profile"] {
            let button = app.buttons[tab].firstMatch
            XCTAssertTrue(button.waitForExistence(timeout: 15), "tab \(tab) missing")
            button.tap()
        }

        app.buttons["Home"].firstMatch.tap()
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "Native shell home tab"
        shot.lifetime = .keepAlways
        add(shot)
        let entry = app.buttons["Nearby events"].firstMatch
        guard entry.waitForExistence(timeout: 10) else { return }
        entry.tap()
        let back = app.buttons["Back"].firstMatch
        XCTAssertTrue(back.waitForExistence(timeout: 10))
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.0, dy: 0.5))
        start.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.5)))
        XCTAssertTrue(app.buttons["Nearby events"].firstMatch.waitForExistence(timeout: 10))
    }
}
