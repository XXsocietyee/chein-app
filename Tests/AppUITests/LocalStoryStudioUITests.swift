import XCTest

/// Isolated simulator only. Uses the normal menus and real local saves. No test account,
/// storage injection, upload, server actions, or clearing anyone else's drafts.
@MainActor final class LocalStoryStudioUITests: XCTestCase {
    private let app = XCUIApplication()

    private func press(_ id: String, file: StaticString = #filePath, line: UInt = #line) {
        let button = app.buttons[id].firstMatch
        for _ in 0..<(id == "studio.freeze" ? 7 : 3) {
            if button.waitForExistence(timeout: 2), button.isHittable { break }
            app.swipeUp()
        }
        XCTAssertTrue(button.waitForExistence(timeout: 8), "Missing \(id)", file: file, line: line)
        button.tap()
    }

    private func openStudio() {
        app.launchArguments = ["-AppleLanguages", "(zh-Hans)"]
        app.launch()
        XCTAssertTrue(app.buttons["home.radio"].waitForExistence(timeout: 24))
        press("home.radio")
        press("radio.studio")
    }

    #if targetEnvironment(simulator)
    func testBundledStoryOpensAsEditableCopyThenPlaysLockedEdition() throws {
        continueAfterFailure = false
        openStudio()
        let sample = app.buttons["studio.example.0"].firstMatch
        XCTAssertTrue(sample.waitForExistence(timeout: 8))
        let title = sample.label
        press("studio.example.0")
        let editor = app.textFields["studio.title"].firstMatch
        XCTAssertTrue(editor.waitForExistence(timeout: 8))
        XCTAssertEqual(editor.value as? String, title)
        press("studio.freeze")
        press("studio.play.1")
        let playing = app.staticTexts["studio.play.title"].firstMatch
        XCTAssertTrue(playing.waitForExistence(timeout: 8))
        XCTAssertEqual(playing.label, title)
        let prompt = app.staticTexts["studio.play.prompt"].firstMatch
        XCTAssertTrue(prompt.waitForExistence(timeout: 8))
        XCTAssertFalse(prompt.label.isEmpty)
        let screen = XCTAttachment(screenshot: app.screenshot())
        screen.name = "Bundled studio edition"
        screen.lifetime = .keepAlways
        add(screen)
        press("studio.play.close")
    }
    #endif

    private func rename(_ suffix: String) throws -> String {
        let title = app.textFields["studio.title"].firstMatch
        XCTAssertTrue(title.waitForExistence(timeout: 8))
        title.coordinate(withNormalizedOffset: CGVector(dx: 0.96, dy: 0.5)).tap()
        title.typeText(suffix + "\n")
        let value = try XCTUnwrap(title.value as? String)
        XCTAssertTrue(value.contains(suffix))
        return value
    }

    func testCreateFreezePlayReviseRestoreAndReopen() throws {
        #if !targetEnvironment(simulator)
        throw XCTSkip("Use an isolated simulator for private local authoring.")
        #else
        continueAfterFailure = false
        openStudio()
        press("studio.ferry")
        let first = try rename(String(Int.random(in: 10000...99999)))
        press("studio.save")
        press("studio.edit")
        let title = app.textFields["studio.title"].firstMatch
        XCTAssertTrue(title.waitForExistence(timeout: 8))
        XCTAssertEqual(title.value as? String, first)
        press("studio.freeze")
        press("studio.play.1")
        let playing = app.staticTexts["studio.play.title"].firstMatch
        XCTAssertTrue(playing.waitForExistence(timeout: 8))
        XCTAssertEqual(playing.label, first)
        let prompt = app.staticTexts["studio.play.prompt"].firstMatch
        XCTAssertTrue(prompt.waitForExistence(timeout: 8))
        let opening = prompt.label
        press(app.buttons["studio.scratch.read"].waitForExistence(timeout: 1)
              ? "studio.scratch.read" : "playkit.scratchCard.revealDirect")
        press("studio.next")
        let changed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label != %@", opening), object: prompt)
        XCTAssertEqual(XCTWaiter.wait(for: [changed], timeout: 8), .completed)
        let secondScene = prompt.label
        press("studio.play.close")
        press("studio.edit")
        let second = try rename("82")
        XCTAssertNotEqual(first, second)
        press("studio.freeze")
        let revision = app.staticTexts["studio.edition.2"].firstMatch
        XCTAssertTrue(revision.waitForExistence(timeout: 8))
        XCTAssertTrue(revision.label.contains(second))
        press("studio.restore.1")
        press(app.buttons["studio.restore.confirm"].waitForExistence(timeout: 2)
              ? "studio.restore.confirm" : "恢复为当前版")
        let original = app.staticTexts["studio.edition.1"].firstMatch
        let current = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label CONTAINS %@", "当前"), object: original)
        XCTAssertEqual(XCTWaiter.wait(for: [current], timeout: 8), .completed)
        app.terminate()
        openStudio()
        press("studio.edit")
        XCTAssertTrue(title.waitForExistence(timeout: 8))
        XCTAssertEqual(title.value as? String, first)
        press("studio.save")
        press("studio.play.1")
        XCTAssertTrue(prompt.waitForExistence(timeout: 8))
        XCTAssertEqual(prompt.label, secondScene)
        press("studio.play.close")
        press("studio.play.2")
        XCTAssertTrue(playing.waitForExistence(timeout: 8))
        XCTAssertEqual(playing.label, second)
        press("studio.play.close")
        #endif
    }
}
