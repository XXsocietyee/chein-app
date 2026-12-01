import XCTest

final class PublicTemplateDetailFlowTests: XCTestCase {
    override func setUp() { super.setUp(); continueAfterFailure = false }
    private func launch(_ options: [String] = [], language: String = "en") -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["--uitesting-reset-language", "--uitesting-module", "publicTemplateDetail", "-AppleLanguages", "(\(language))", "-AppleLocale", language] + options
        app.launch(); return app
    }
    func testPublicContentHasNoAdoptionOrRecruitmentForGuest() {
        let app = launch()
        XCTAssertTrue(app.staticTexts["A neighborhood in three chapters"].waitForExistence(timeout: 5))
        // parity/g1-template: MP topic-detail stats are 章节 / 节点 / 总时长; there is no separate route-total row.
        XCTAssertFalse(app.staticTexts["discovery.publicTotalStops"].exists)
        XCTAssertFalse(app.buttons["templateAuthor.adopt"].exists)
        XCTAssertFalse(app.descendants(matching: .any)["discovery.publicRecruitment"].exists)
        XCTAssertTrue(revealFixtureElement(app.staticTexts["The first corner"], in: app))
        XCTAssertTrue(app.staticTexts["The first corner"].exists)
    }
    func testMerchantProjectionClearsImmediatelyOnContextChange() {
        let app = launch(["--public-template-merchant"])
        XCTAssertTrue(app.staticTexts["A neighborhood in three chapters"].waitForExistence(timeout: 5))
        // parity/g1-template: MP topic-detail chapter cards carry no recruitment block, merchant viewer or not.
        let recruitment = app.descendants(matching: .any)["discovery.publicRecruitment"].firstMatch
        XCTAssertFalse(recruitment.exists)
        app.buttons["discovery.publicFixture.invalidate"].tap()
        XCTAssertTrue(app.staticTexts["Your account context changed"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["A neighborhood in three chapters"].exists)
        XCTAssertFalse(recruitment.exists)
    }
    func testEmptyProjectionAndChineseContent() {
        let app = launch(["--public-template-empty"], language: "zh-Hans")
        // parity/g1-template: MP has no 详情 empty sentence; 能力 shows 暂无玩法安排.
        let tabs = app.segmentedControls["template.xb.tabs"]
        XCTAssertTrue(tabs.waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["暂无公开章节或玩法。"].exists)
        tabs.buttons.element(boundBy: 1).tap()
        XCTAssertTrue(app.staticTexts["暂无玩法安排"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["templateAuthor.adopt"].exists)
    }
    func testLoadingCanBeInvalidatedBeforeCompletion() {
        let app = launch(["--public-template-loading"])
        XCTAssertTrue(app.buttons["discovery.publicFixture.invalidate"].waitForExistence(timeout: 5))
        app.buttons["discovery.publicFixture.invalidate"].tap()
        XCTAssertTrue(app.staticTexts["Your account context changed"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["A neighborhood in three chapters"].exists)
    }
    func testReadFailureDoesNotLeaveShelfContentInDetail() {
        let app = launch(["--public-template-error"])
        XCTAssertTrue(app.buttons["discovery.retry"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["A neighborhood in three chapters"].exists)
    }
}
