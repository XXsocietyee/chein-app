import XCTest
@testable import QuestifyCore

final class PlayAdvancedPackRulesTests: XCTestCase {
    private func state(_ extra: String) throws -> PlayAdvancedState {
        let text = #"{"sessionId":1,"nodeId":2,"version":3,"activityId":0,"topicId":4"# + extra + "}"
        return try PlayAdvancedState(JSONDecoder().decode(PlayWireValue.self, from: Data(text.utf8)))
    }

    private func screens(_ state: PlayAdvancedState) -> [PlayKitScreenKind] {
        PlayKitScreenKind.present(in: state).filter { PlayAdvancedPackRules.lists($0, in: state) }
    }

    func testResultBranchIsListedOnlyOnceItsStepIsOpen() throws {
        let kit = #","status":"RUNNING","playKit":{"qa":{},"branch":{}}"#
        let rules = #","config":{"outcomeRulesVersion":1,"branch":{"enabled":true}}"#
        XCTAssertEqual(screens(try state(kit + rules)), [.qa])
        XCTAssertEqual(screens(try state(kit + rules + #","branch":{"writable":false}"#)), [.qa])
        XCTAssertEqual(screens(try state(kit + rules + #","branch":{"currentStep":{"id":"a"}}"#)), [.qa, .branch])
    }

    func testBranchWithoutResultRulesIsAlwaysListed() throws {
        let plain = try state(#","status":"RUNNING","config":{"branch":{"enabled":true}}"#)
        XCTAssertEqual(screens(plain), [.branch])
    }

    func testRetryWordsNameTheChallengeAndTheLeader() throws {
        func key(_ extra: String) throws -> String {
            PlayAdvancedPackRules.retryKey(try XCTUnwrap(PlayKitTerminalProjection(state: try state(#","status":"EXPIRED","canRetry":true"# + extra))))
        }
        XCTAssertEqual(try key(""), "playkit.terminal.restart")
        XCTAssertEqual(try key(#","ownerType":2"#), "playkit.terminal.restartLeader")
        XCTAssertEqual(try key(#","challenge":{}"#), "playkit.terminal.rechallenge")
        XCTAssertEqual(try key(#","challenge":{},"ownerType":2"#), "playkit.terminal.rechallengeLeader")
    }

    func testAnAnswerIsJudgedWhenItComesBackWithANewerVersion() {
        var answer = PlayKitSentAnswer()
        XCTAssertEqual(answer.settle(version: 4, answering: false, refused: false), .none)
        answer.send(version: 4)
        XCTAssertTrue(answer.isWaiting)
        XCTAssertEqual(answer.settle(version: 4, answering: true, refused: false), .waiting)
        XCTAssertEqual(answer.settle(version: 5, answering: false, refused: false), .judged)
        XCTAssertFalse(answer.isWaiting)
        XCTAssertEqual(answer.settle(version: 6, answering: false, refused: false), .none, "a hint later is not a second verdict")
    }

    func testARefusedAnswerIsNotAMistake() {
        var answer = PlayKitSentAnswer()
        answer.send(version: 4)
        XCTAssertEqual(answer.settle(version: 4, answering: true, refused: true), .waiting, "the refusal before this answer")
        XCTAssertEqual(answer.settle(version: 5, answering: false, refused: true), .released, "a teammate moved the game on")
        answer.send(version: 5)
        XCTAssertEqual(answer.settle(version: 5, answering: true, refused: false), .waiting)
        XCTAssertEqual(answer.settle(version: 5, answering: false, refused: true), .released)
        XCTAssertFalse(answer.isWaiting)
    }

    func testAnUnknownResultWaitsForItsAnswer() {
        var answer = PlayKitSentAnswer()
        answer.send(version: 4)
        XCTAssertEqual(answer.settle(version: 4, answering: true, refused: false), .waiting)
        XCTAssertEqual(answer.settle(version: 5, answering: true, refused: false), .waiting, "read back, result still open")
        XCTAssertEqual(answer.settle(version: 5, answering: false, refused: false), .judged)
    }

    func testAnAnswerThatNeverLeftIsReleasedByTheNextState() {
        var answer = PlayKitSentAnswer()
        answer.send(version: 4)
        XCTAssertEqual(answer.settle(version: 4, answering: false, refused: true), .waiting)
        XCTAssertEqual(answer.settle(version: 5, answering: false, refused: false), .released)
    }
}
