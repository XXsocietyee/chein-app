import XCTest

/// Uses the public menu, the shipped media and player actions. Run only in an isolated test simulator.
@MainActor final class RadioEpisodeUITests: XCTestCase {
    private let app = XCUIApplication()

    private func press(_ name: String, file: StaticString = #filePath, line: UInt = #line) {
        let button = app.buttons[name].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 20), "Missing \(name)", file: file, line: line)
        if !button.isHittable { app.swipeUp() }
        button.tap()
    }

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.lifetime = .keepAlways
        attachment.name = name
        add(attachment)
    }

    private func playTable() {
        press("radio.beacons.practice")
        let board = app.descendants(matching: .any)["radio.beacons.board"].firstMatch
        XCTAssertTrue(board.waitForExistence(timeout: 12))
        // Allow a new ball to settle. Its physical return deadline is three simulation seconds.
        for (i, offset) in [0.0, 58.0, -58.0].enumerated() {
            if i > 0 { Thread.sleep(forTimeInterval: 3.3) }
            let origin = board.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.78))
            origin.press(forDuration: 0.15, thenDragTo: origin.withOffset(CGVector(dx: offset, dy: -100)),
                         withVelocity: .slow, thenHoldForDuration: 0.15)
            if i < 2 {
                let feedback = app.staticTexts["radio.beacons.feedback"].firstMatch
                let hit = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label CONTAINS %@", "接回第\(i + 1)段"), object: feedback)
                XCTAssertEqual(XCTWaiter.wait(for: [hit], timeout: 10), .completed)
                capture("03-table-hit-\(i + 1)")
            }
        }
    }

    private func reset() {
        press("radio.reset")
        press(app.buttons["Clear and restart"].waitForExistence(timeout: 1) ? "Clear and restart" : "清除并重来")
    }

    func testTwoBroadcastsFromNormalHome() {
        continueAfterFailure = false
        app.launchArguments = ["-AppleLanguages", "(zh-Hans)"]
        app.launch()
        press("home.radio")
        if app.buttons["radio.reset"].waitForExistence(timeout: 3) { reset() }
        for second in [false, true] {
            if second {
                reset()
                press(app.buttons["Rain"].waitForExistence(timeout: 2) ? "Rain" : "雨天")
            }
            press("radio.start")
            press("radio.answer.0")
            XCTAssertTrue(app.staticTexts["radio.wrong"].waitForExistence(timeout: 4))
            capture("01-tape-\(second)")
            press("radio.answer.1")
            if !second {
                press("radio.close")
                app.terminate()
                app.launch()
                press("home.radio")
            }
            let question = app.textFields["radio.question"].firstMatch
            XCTAssertTrue(question.waitForExistence(timeout: 10))
            question.tap()
            question.typeText(second ? "Was the power supply broken?" : "Who was she talking to?")
            press("radio.next")
            XCTAssertTrue(app.buttons["radio.answer.0"].waitForExistence(timeout: 20))
            capture("02-branch-\(second)")
            let voice = app.buttons["radio.answer.0"].label == "阿禾"
            XCTAssertEqual(voice, !second)
            press(voice ? "radio.answer.0" : "radio.answer.1")
            press("radio.next")
            press(second ? "radio.walk.rain" : "radio.walk.wind")
            press("radio.next")
            if second {
                playTable()
            } else {
                press("radio.beacons.灯")
                press("radio.beacons.桥")
                press("radio.beacons.雨")
                capture("03-signals-\(second)")
                press("radio.beacons.灯")
            }
            press("radio.next")
            if second {
                press("radio.textDial")
                press("radio.answer.1")
            } else {
                let web = app.webViews.firstMatch
                XCTAssertTrue(web.buttons["接通监听"].waitForExistence(timeout: 15))
                web.buttons.element(boundBy: 0).tap()
                web.buttons.element(boundBy: 1).tap()
                web.buttons.element(boundBy: 1).tap()
                capture("04-web-game")
                web.buttons["接通监听"].tap()
            }
            press("radio.next")
            press("radio.tape")
            press("radio.paper")
            press("radio.answer.1")
            press("radio.next")
            press("radio.filter.manual")
            for _ in 1...3 { press("radio.filter.right") }
            capture("05-filter-\(second)")
            press("radio.filter.confirm")
            press("radio.next")
            press(second ? "radio.letter" : "radio.broadcast")
            let end = app.staticTexts["radio.ending"].firstMatch
            XCTAssertTrue(end.waitForExistence(timeout: 8))
            XCTAssertTrue(end.label.contains(second ? "私信" : "公播"))
            capture("06-end-\(second)")
        }
        press("radio.finish")
        XCTAssertTrue(app.buttons["home.radio"].waitForExistence(timeout: 8))
    }
}
