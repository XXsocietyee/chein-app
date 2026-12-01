import XCTest

/// mylike 已加载全部主题 after the last page (w2-03), synthetic favorites fixture.
final class FavoritesEndOfListFlowTests: XCTestCase {
    private var app: XCUIApplication!
    override func setUpWithError() throws { continueAfterFailure = false; app = XCUIApplication() }
    override func tearDownWithError() throws { attachFailureScreenshot(self, app: app); app.terminate(); app = nil }
    func testTopicsShowEndTextOnlyAfterTheLastPage() {
        app.launchArguments = ["--uitesting-member-parity", "--member-parity-page", "favorites", "--member-parity-scenario", "dormant",
                               "--uitesting-reset-language", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
        app.launch()
        let tabs = app.segmentedControls["accountCollection.favorites.tabs"]
        XCTAssertTrue(tabs.waitForExistence(timeout: 10)); tabs.buttons.element(boundBy: 1).tap()
        // The 加载更多 row loads each next page as it scrolls in (`CYLoadMoreRow`); the end text shows only once no page is left.
        let end = app.staticTexts["已加载全部主题"]
        XCTAssertFalse(end.exists)
        for _ in 0..<12 where !end.exists { app.swipeUp() }
        XCTAssertTrue(end.waitForExistence(timeout: 5))
    }
}
