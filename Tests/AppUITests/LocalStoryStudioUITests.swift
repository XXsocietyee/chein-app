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
    func testStudioCanReopenWithoutFinishingOrErasingABroadcast() {
        continueAfterFailure = false
        app.launchArguments = ["-AppleLanguages", "(zh-Hans)"]
        app.launch()
        XCTAssertTrue(app.buttons["home.radio"].waitForExistence(timeout: 24))
        press("home.radio")
        if app.buttons["radio.start"].waitForExistence(timeout: 5) { press("radio.start") }
        if app.buttons["radio.answer.1"].waitForExistence(timeout: 3) { press("radio.answer.1") }
        XCTAssertTrue(app.textFields["radio.question"].waitForExistence(timeout: 8))
        press("radio.close")
        app.terminate()
        openStudio()
        XCTAssertTrue(app.buttons["studio.close"].waitForExistence(timeout: 8))
        press("studio.close")
        XCTAssertTrue(app.textFields["radio.question"].waitForExistence(timeout: 8))
        XCTAssertFalse(app.buttons["radio.start"].exists)
        press("radio.close")
    }

    func testStationLessonBothEndingsFromHome() {
        continueAfterFailure = false
        for leave in [true, false] {
            openStudio()
            press("studio.example.0")
            let editor = app.textFields["studio.title"].firstMatch
            XCTAssertTrue(editor.waitForExistence(timeout: 8))
            XCTAssertEqual(editor.value as? String, "半张票的早晨 · 公开教学（室内虚构档案）")
            press("studio.freeze")
            press("studio.play.1")
            press(app.buttons["studio.scratch.read"].waitForExistence(timeout: 1)
                  ? "studio.scratch.read" : "playkit.scratchCard.revealDirect")
            press("studio.next")
            press("studio.director.ask")
            press("studio.field.continue")
            press("studio.next")
            // The underlying radio episode also has a replay control behind the full-screen sheet.
            let sound = app.buttons.matching(identifier: "radio.sound.replay")
            let visible = sound.allElementsBoundByIndex.last(where: { $0.isHittable })
            XCTAssertNotNil(visible)
            visible?.tap()
            let take = app.buttons["studio.field.continue"].firstMatch
            XCTAssertTrue(take.isHittable)
            take.tap()
            press("studio.next")
            readBothCards()
            press("studio.next")
            for _ in 1...2 {
                press("studio.site.archive")
                XCTAssertFalse(app.buttons["studio.site.field"].exists)
                XCTAssertFalse(app.staticTexts["studio.site.evidence"].firstMatch.label.contains("答案："))
                let answer = app.textFields["studio.site.answer"].firstMatch
                answer.tap()
                // Finish editing before the solved scene removes its text field.
                answer.typeText("2\n")
                XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5))
                press("studio.site.submit")
                press("studio.next")
            }
            for name in ["桥", "雨", "灯"] { press("radio.beacons." + name) }
            press("studio.next")
            press("radio.filter.manual")
            for _ in 1...3 { press("radio.filter.right") }
            press("radio.filter.confirm")
            press("studio.next")
            press("左")
            press("studio.next")
            press(leave ? "下车" : "留下")
            press("studio.next")
            if leave {
                press("星")
                press("studio.next")
                readBothCards()
            } else {
                for card in ["甲", "乙", "丙", "丁"] { press(card) }
                press("studio.next")
                press("日")
            }
            XCTAssertTrue(app.staticTexts[leave ? "月台亮起" : "列车启程"].waitForExistence(timeout: 8))
            let picture = XCTAttachment(screenshot: app.screenshot())
            picture.name = leave ? "Station platform" : "Station departure"
            picture.lifetime = .keepAlways
            add(picture)
            press("studio.next")
            XCTAssertTrue(app.staticTexts["studio.finished"].waitForExistence(timeout: 8))
            press("完成")
            press("studio.close")
            app.terminate()
        }
    }

    private func readBothCards() {
        for clue in ["甲的线索", "乙的线索"] {
            press(clue)
            press("收起并交给搭档")
        }
        press("红")
    }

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
