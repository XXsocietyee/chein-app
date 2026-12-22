import XCTest

/// Isolated simulator only. Uses the normal menus and real local saves. No test account,
/// storage injection, upload, server actions, or clearing anyone else's drafts.
@MainActor final class LocalStoryStudioUITests: XCTestCase {
    private let app = XCUIApplication()

    private func press(_ id: String, file: StaticString = #filePath, line: UInt = #line) {
        tap(app.buttons[id].firstMatch, id, file: file, line: line)
    }

    private func tap(_ button: XCUIElement, _ id: String, file: StaticString = #filePath, line: UInt = #line) {
        let attempts = id == "studio.freeze" ? 7 : 3
        for turn in 0...attempts {
            if (button.exists || button.waitForExistence(timeout: 1)), button.isHittable {
                button.tap()
                return
            }
            if turn == attempts { break }
            app.swipeUp()
        }
        XCTFail("Missing or obstructed \(id)", file: file, line: line)
    }

    private var editorTitle: XCUIElement {
        app.textFields.matching(NSPredicate(format: "identifier BEGINSWITH %@", "studio.title.")).firstMatch
    }

    private func editedProject() throws -> String {
        let field = editorTitle
        XCTAssertTrue(field.waitForExistence(timeout: 8))
        let key = String(field.identifier.dropFirst("studio.title.".count))
        return try XCTUnwrap(UUID(uuidString: key)).uuidString
    }

    private func save(_ action: String) {
        press(action)
        XCTAssertTrue(editorTitle.waitForNonExistence(timeout: 8), "Editor must close after saving")
    }

    private func revealClue() {
        let ids = ["studio.scratch.read", "playkit.scratchCard.revealDirect"]
        tap(app.buttons.matching(NSPredicate(format: "identifier IN %@", ids)).firstMatch, "scratch reveal")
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
        let start = app.buttons["radio.start"]
        let question = app.textFields["radio.question"]
        let ending = app.staticTexts["radio.ending"]
        let finish = app.buttons["radio.finish"]
        // RadioEpisodeUITests can leave a completed broadcast on this simulator.
        // Preserve that exact ending instead of erasing an existing save to replay the opening.
        let savedEnding: String?
        if ending.waitForExistence(timeout: 5) {
            savedEnding = ending.label
            XCTAssertFalse(ending.label.isEmpty)
            XCTAssertTrue(finish.exists)
            XCTAssertFalse(question.exists)
        } else {
            savedEnding = nil
            if start.waitForExistence(timeout: 5) { press("radio.start") }
            if app.buttons["radio.answer.1"].waitForExistence(timeout: 3) { press("radio.answer.1") }
            XCTAssertTrue(question.waitForExistence(timeout: 8))
            XCTAssertFalse(ending.exists)
        }
        press("radio.close")
        app.terminate()
        openStudio()
        XCTAssertTrue(app.buttons["studio.close"].waitForExistence(timeout: 8))
        press("studio.close")
        if let savedEnding {
            XCTAssertTrue(ending.waitForExistence(timeout: 8))
            XCTAssertEqual(ending.label, savedEnding)
            XCTAssertTrue(finish.exists)
            XCTAssertFalse(question.exists)
        } else {
            XCTAssertTrue(question.waitForExistence(timeout: 8))
            XCTAssertFalse(ending.exists)
            XCTAssertFalse(finish.exists)
        }
        XCTAssertFalse(start.exists)
        press("radio.close")
    }

    private let stationTitle = "半张票的早晨 · 公开教学（室内虚构档案）"

    // Shelf ordering changes when an author adds a file. Match a real example button, not a saved draft.
    private func example(named title: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@ AND label == %@",
                                         "studio.example.", title)).firstMatch
    }

    private func firstUnfinishedPrompt() -> XCUIElement {
        let next = app.descendants(matching: .any)["studio.nextUnfinished"].firstMatch
        XCTAssertTrue(next.waitForExistence(timeout: 8))
        let heading = "继续填写第 1 场"
        XCTAssertTrue(next.label.contains(heading) || next.staticTexts[heading].exists)
        tap(next, "studio.nextUnfinished")
        // SwiftUI exposes a vertical TextField as a text view on some simulator versions.
        let field = app.descendants(matching: .any)["studio.prompt"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 8))
        return field
    }

    private func backToManuscript(_ project: String) throws {
        let back = app.navigationBars["编辑场景"].buttons.firstMatch
        tap(back, "编辑场景 · 返回")
        XCTAssertEqual(try editedProject(), project)
    }

    func testDawnAdaptationSavesFirstPromptWithoutChangingFrozenSource() throws {
        continueAfterFailure = false
        openStudio()
        let title = "把早晨倒着送"
        tap(example(named: title), title)
        let source = try editedProject()
        XCTAssertEqual(editorTitle.value as? String, title)
        save("studio.freeze")
        // The title may already be offscreen at the foot of a long manuscript.
        XCTAssertTrue(app.buttons["studio.save"].waitForNonExistence(timeout: 8))

        press("studio.play.1." + source)
        let opening = app.staticTexts["studio.play.prompt"].firstMatch
        XCTAssertTrue(opening.waitForExistence(timeout: 8))
        let original = opening.label
        XCTAssertFalse(original.isEmpty)
        press("studio.play.close")
        XCTAssertTrue(opening.waitForNonExistence(timeout: 8))

        press("studio.adapt.1." + source)
        let copy = try editedProject()
        XCTAssertNotEqual(copy, source)
        let field = firstUnfinishedPrompt()
        let initial = field.value as? String ?? ""
        XCTAssertTrue(initial.isEmpty || initial == field.placeholderValue)
        let line = "Read card 17"
        field.tap()
        field.typeText(line)
        let entered = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", line), object: field)
        XCTAssertEqual(XCTWaiter.wait(for: [entered], timeout: 5), .completed)
        try backToManuscript(copy)
        save("studio.save")
        app.terminate()

        openStudio()
        press("studio.edit." + copy)
        XCTAssertEqual(try editedProject(), copy)
        // No payoff has been written, so the same scene must still be the first incomplete one.
        XCTAssertEqual(firstUnfinishedPrompt().value as? String, line)
        try backToManuscript(copy)
        save("studio.save")
        press("studio.play.1." + source)
        XCTAssertTrue(opening.waitForExistence(timeout: 8))
        XCTAssertEqual(opening.label, original)
        XCTAssertNotEqual(opening.label, line)
        press("studio.play.close")
    }

    func testStationLessonBothEndingsFromHome() throws {
        continueAfterFailure = false
        for leave in [true, false] {
            openStudio()
            let title = stationTitle
            tap(example(named: title), title)
            let project = try editedProject()
            XCTAssertEqual(editorTitle.value as? String, title)
            save("studio.freeze")
            press("studio.play.1." + project)
            let opened = app.staticTexts["studio.play.title"].firstMatch
            XCTAssertTrue(opened.waitForExistence(timeout: 8))
            XCTAssertEqual(opened.label, title)
            revealClue()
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
                answer.typeText("2")
                XCTAssertEqual(answer.value as? String, "2")
                answer.typeText("\n")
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
        let sample = example(named: stationTitle)
        XCTAssertTrue(sample.waitForExistence(timeout: 8))
        let title = sample.label
        tap(sample, title)
        let project = try editedProject()
        XCTAssertEqual(editorTitle.value as? String, title)
        save("studio.freeze")
        press("studio.play.1." + project)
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
        let title = editorTitle
        XCTAssertTrue(title.waitForExistence(timeout: 8))
        let prior = try XCTUnwrap(title.value as? String)
        title.tap()
        title.typeText(suffix)
        let committed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", prior + suffix), object: title)
        XCTAssertEqual(XCTWaiter.wait(for: [committed], timeout: 4), .completed)
        title.typeText("\n")
        let value = try XCTUnwrap(title.value as? String)
        XCTAssertEqual(value, prior + suffix)
        return value
    }

    func testCreateFreezePlayReviseRestoreAndReopen() throws {
        #if !targetEnvironment(simulator)
        throw XCTSkip("Use an isolated simulator for private local authoring.")
        #else
        continueAfterFailure = false
        openStudio()
        press("studio.ferry")
        let project = try editedProject()
        let first = try rename(String(Int.random(in: 10000...99999)))
        save("studio.save")
        press("studio.edit." + project)
        let title = editorTitle
        XCTAssertTrue(title.waitForExistence(timeout: 8))
        XCTAssertEqual(title.value as? String, first)
        save("studio.freeze")
        press("studio.play.1." + project)
        let playing = app.staticTexts["studio.play.title"].firstMatch
        XCTAssertTrue(playing.waitForExistence(timeout: 8))
        XCTAssertEqual(playing.label, first)
        let prompt = app.staticTexts["studio.play.prompt"].firstMatch
        XCTAssertTrue(prompt.waitForExistence(timeout: 8))
        let opening = prompt.label
        revealClue()
        press("studio.next")
        let changed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label != %@", opening), object: prompt)
        XCTAssertEqual(XCTWaiter.wait(for: [changed], timeout: 8), .completed)
        let secondScene = prompt.label
        press("studio.play.close")
        press("studio.edit." + project)
        let second = try rename("82")
        XCTAssertNotEqual(first, second)
        save("studio.freeze")
        let revision = app.staticTexts["studio.edition.2." + project].firstMatch
        XCTAssertTrue(revision.waitForExistence(timeout: 8))
        XCTAssertTrue(revision.label.contains(second))
        press("studio.restore.1." + project)
        press(app.buttons["studio.restore.confirm"].waitForExistence(timeout: 2)
              ? "studio.restore.confirm" : "恢复为当前版")
        let original = app.staticTexts["studio.edition.1." + project].firstMatch
        let current = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label CONTAINS %@", "当前"), object: original)
        XCTAssertEqual(XCTWaiter.wait(for: [current], timeout: 8), .completed)
        app.terminate()
        openStudio()
        press("studio.edit." + project)
        XCTAssertTrue(title.waitForExistence(timeout: 8))
        XCTAssertEqual(title.value as? String, first)
        save("studio.save")
        press("studio.play.1." + project)
        XCTAssertTrue(prompt.waitForExistence(timeout: 8))
        XCTAssertEqual(prompt.label, secondScene)
        press("studio.play.close")
        press("studio.play.2." + project)
        XCTAssertTrue(playing.waitForExistence(timeout: 8))
        XCTAssertEqual(playing.label, second)
        press("studio.play.close")
        #endif
    }
}
