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

    func testOrderIncludesStandaloneGamesAndDefersProgress() {
        let keys = ["steps", "bingo", "random", "hangman", "qa", "album", "branch", "casebook", "mixer"]
        XCTAssertEqual(PlayAdvancedPackRules.ordered(keys, r5: true, albumDone: false),
                       ["branch", "qa", "hangman", "random", "mixer", "casebook", "album", "steps", "bingo"])
        XCTAssertEqual(PlayAdvancedPackRules.ordered(keys, r5: false, albumDone: false).first, "album")
        XCTAssertEqual(PlayAdvancedPackRules.ordered(keys, r5: false, albumDone: true).first, "qa")
        XCTAssertEqual(PlayAdvancedPackRules.ordered(["album", "bingo"], r5: false, albumDone: false), ["bingo"])
        XCTAssertEqual(PlayAdvancedPackRules.ordered(["jigsaw", "bingo"], r5: true, albumDone: false), ["bingo", "jigsaw"])
    }

    func testBallAttemptMustBelongToTheCurrentRun() throws {
        let segment = PlayWireValue.object(["attemptId": .integer(8)])
        func check(_ id: Int64, hits: Int64 = 3) throws {
            try PlayKitInputContract.validate(kind: "ballShake", action: "SUBMIT_BALL_SHAKE",
                payload: ["hits": .integer(hits), "attemptId": .integer(id)], segment: segment)
        }
        XCTAssertNoThrow(try check(8))
        XCTAssertThrowsError(try check(0))
        XCTAssertThrowsError(try check(7))
        XCTAssertThrowsError(try check(8, hits: 100_001))
    }

    func testStartDoesNotConfirmAnAnswer() {
        for action in PlayKitActionCatalog.actions.values.flatMap({ $0 }) where action.hasPrefix("SUBMIT_") {
            XCTAssertTrue(PlayAdvancedPackRules.needsConfirmation(action: action, alreadyConfirmed: false), action)
        }
        for action in ["DRAW", "CHOOSE", "ROLL_DICE", "FLIP_COIN", "CLAIM_DAILY_SIGN", "SKIP_SENSOR_STATION"] {
            XCTAssertTrue(PlayAdvancedPackRules.needsConfirmation(action: action, alreadyConfirmed: false), action)
        }
        XCTAssertFalse(PlayAdvancedPackRules.needsConfirmation(action: "START_CHALLENGE", alreadyConfirmed: false))
        XCTAssertFalse(PlayAdvancedPackRules.needsConfirmation(action: "SUBMIT_ACCUSATION", alreadyConfirmed: true))
        XCTAssertTrue(PlayAdvancedPackRules.needsConfirmation(action: "", alreadyConfirmed: false))
    }

    func testFeedbackWaitsForAnAuthoritativeOpenStep() throws {
        let prefix = #","status":"COMPLETED","config":{"outcomeRulesVersion":1},"readyForBase":true,"playKit":{"branch":{}},"branch":"#
        for (branch, choose, proceed) in [
            (#"{}"#, false, true),
            (#"{"currentStep":{"id":"one"}}"#, false, false),
            (#"{"currentStep":{"id":"one"},"writable":true}"#, true, false),
            (#"{"currentStep":{"id":"one","terminal":true},"writable":true}"#, false, true),
            (#"{"currentStep":{"id":"one"},"ended":true,"writable":false}"#, false, false)
        ] {
            let snapshot = try state(prefix + branch)
            XCTAssertEqual(PlayAdvancedPackRules.canChooseFeedback(snapshot), choose)
            XCTAssertEqual(PlayAdvancedPackRules.canContinue(snapshot), proceed)
        }
    }

    func testPreviewIsNeverEvidence() {
        let rows = PlayWireValue.array([.object(["url": .string("https://example.invalid/preview"), "line": .string("最后一件失物")])])
        let draft = PlayKitAlbumProjection(segment: .object(["images": rows]), outcomeRulesVersion: 1)
        XCTAssertEqual(draft.displayPhotos.first?.line, "最后一件失物")
        XCTAssertTrue(draft.photos.isEmpty)
        let done = PlayKitAlbumProjection(segment: .object(["images": rows, "done": .bool(true)]), outcomeRulesVersion: 1)
        XCTAssertTrue(done.authorPhotos.isEmpty)
        XCTAssertEqual(done.displayPhotos, done.photos)
    }

    func testNoVerdictFromUnsubmittedStopOrAttemptLimit() {
        let stop = PlayKitScreenProjection(kind: .stopwatch, segment: .object(["passed": .bool(false), "tries": .integer(3)]))
        XCTAssertNil(PlayGameOutcome.resolve(stop))
        for kind in [PlayKitScreenKind.countdown, .stopwatch, .reaction] {
            let skipped = PlayKitScreenProjection(kind: kind, segment: .object(["skipped": .bool(true)]))
            XCTAssertTrue(skipped.complete)
            XCTAssertEqual(PlayGameOutcome.resolve(skipped), .recorded)
        }
        XCTAssertFalse(PlayKitScreenProjection(kind: .predict, segment: .object(["myOptionKey": .string(" ")])).complete)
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
