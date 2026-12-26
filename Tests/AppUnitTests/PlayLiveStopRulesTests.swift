import XCTest
@testable import Questify

/// The stop sheet's own decisions (games wave 6): open hints, the wait after a wrong answer, 换个方式开局.
final class PlayLiveStopRulesTests: XCTestCase {
    func testOnlyOpenHintsWithWordsAreShown() {
        XCTAssertEqual(PlayLiveStopRules.openHints(first: "Look up", second: nil, locked: false, scored: false), ["Look up"])
        XCTAssertEqual(PlayLiveStopRules.openHints(first: "  ", second: " Left door ", locked: false, scored: false), ["Left door"])
        XCTAssertEqual(PlayLiveStopRules.openHints(first: nil, second: nil, locked: false, scored: false), [])
    }

    func testAHintThatCostsSomethingIsNeverShownHere() {
        XCTAssertEqual(PlayLiveStopRules.openHints(first: "Look up", second: nil, locked: true, scored: false), [])
        XCTAssertEqual(PlayLiveStopRules.openHints(first: "Look up", second: nil, locked: false, scored: true), [])
    }

    func testTheWaitCountsWholeSecondsAndEnds() {
        let now = Date(timeIntervalSince1970: 100)
        XCTAssertEqual(PlayLiveStopRules.wait(until: nil, now: now), 0)
        XCTAssertEqual(PlayLiveStopRules.wait(until: now.addingTimeInterval(1.2), now: now), 2)
        XCTAssertEqual(PlayLiveStopRules.wait(until: now.addingTimeInterval(-3), now: now), 0)
    }

    func testAnotherStartOnlyAfterARefusalOrWithoutThePosition() {
        XCTAssertFalse(PlayLiveStopRules.offersAnotherStart(choices: true, refused: false, locationDenied: false))
        XCTAssertTrue(PlayLiveStopRules.offersAnotherStart(choices: true, refused: true, locationDenied: false))
        XCTAssertTrue(PlayLiveStopRules.offersAnotherStart(choices: true, refused: false, locationDenied: true))
        // The run has begun, or the server recorded a way of starting: the service offers nothing.
        XCTAssertFalse(PlayLiveStopRules.offersAnotherStart(choices: false, refused: true, locationDenied: true))
    }
}
