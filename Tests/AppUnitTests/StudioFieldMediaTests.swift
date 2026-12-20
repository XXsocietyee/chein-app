import XCTest
@testable import Questify

final class StudioFieldMediaTests: XCTestCase {
    func testEmbeddedResourcesAreIntactAndDoNotDependOnRadioFolder() throws {
        for asset in StudioFieldAsset.allCases {
            let file = try XCTUnwrap(asset.verifiedURL())
            XCTAssertTrue(file.path.hasSuffix("/" + asset.path))
            XCTAssertNil(asset.verifiedURL(in: nil))
            XCTAssertNil(asset.verifiedURL(in: file.deletingLastPathComponent()))
        }
        let file = try XCTUnwrap(StudioFieldAsset.dial.verifiedURL())
        let html = try String(contentsOf: file, encoding: .utf8)
        XCTAssertTrue(html.contains(ExternalGameSandboxPolicy.bridgeName))
        XCTAssertTrue(ExternalGameSandboxPolicy.allowsNavigation(to: file,
            packageRoot: file.deletingLastPathComponent(), manifest: StudioDialRound.manifest))
    }

    func testTextBoardAndWebViewUseSameMovesAndRejectTrailingOrInvalidMoves() {
        var board = StudioDialRound()
        XCTAssertFalse(board.turn(-1))
        XCTAssertTrue(board.turn(0))
        XCTAssertEqual(board.angles, [1, 2, 2])
        board.turn(0)
        XCTAssertFalse(board.solved)
        board.turn(2)
        XCTAssertTrue(board.solved)
        XCTAssertFalse(board.turn(0))
        XCTAssertTrue(StudioDialRound.validates("002"))
        XCTAssertTrue(StudioDialRound.validates("200"))
        for invalid in ["", "001", "0020", "02a", "００２", "3", String(repeating: "0", count: 24) + "002"] {
            XCTAssertFalse(StudioDialRound.validates(invalid))
        }
        XCTAssertFalse(StudioDialRound.validates(nil))
    }

    func testBridgeRequiresUnscoredSolvedTranscript() throws {
        var solved = 0
        func send(_ payload: [String: String]) throws {
            let data = try JSONSerialization.data(withJSONObject: [
                "apiVersion": "1.0", "action": "submitResult", "payload": payload
            ] as [String: Any])
            _ = StudioDialRound.receive(data) { solved += 1 }
        }
        try send(["passed": "true", "digest": "231"])
        try send(["passed": "false", "digest": "002"])
        try send(["passed": "true", "digest": "002", "score": "100"])
        try send(["passed": "true"])
        XCTAssertEqual(solved, 0)
        try send(["passed": "true", "digest": "002"])
        XCTAssertEqual(solved, 1)
    }

    func testTranscriptUsesRightLeftCenterAndHasOneAnswerPerMoment() {
        var moments = Set<Int>()
        for index in 0..<48 {
            let observation = StudioTapeObservation(prompt: "片段 \(index)")
            moments.insert(observation.moment)
            XCTAssertEqual((0..<3).filter(observation.accepts), [[2], [0], [1]][observation.moment])
        }
        XCTAssertEqual(moments, [0, 1, 2])
    }

    func testBeaconNewOrderUsesPublicQuestionAndOriginalKeepsItsOrder() {
        XCTAssertEqual(RadioBeaconPuzzle().target, [.bridge, .rain, .lamp])
        let lesson = "按纸模型里那段回忆发生的先后点亮信标。脚印经过的地方、后来落下的东西和最后亮起的东西，分别对应一个标记。请坐稳在桌边操作。"
        XCTAssertEqual(RadioBeaconPuzzle(studioPrompt: lesson).target, [.bridge, .rain, .lamp])
        var first = Set<String>()
        for index in 0..<48 {
            var puzzle = RadioBeaconPuzzle(studioPrompt: "展品 \(index)")
            let target = puzzle.target
            first.insert(target[0].rawValue)
            XCTAssertEqual(puzzle.tap(target[1]), .wrong)
            XCTAssertEqual(puzzle.tap(target[0]), .lit)
            XCTAssertEqual(puzzle.tap(target[0]), .repeated)
            XCTAssertEqual(puzzle.tap(target[1]), .lit)
            XCTAssertEqual(puzzle.tap(target[2]), .restored)
            XCTAssertTrue(puzzle.solved)
        }
        XCTAssertEqual(first.count, 3)
    }

    func testStudioPairingExcludesOtherQuestionsAndOriginalEpisode() {
        let question = StudioDuetChallenge(prompt: "找回行李单")
        let other = StudioDuetChallenge(prompt: "打开橱窗")
        let room = UUID()
        let invitation = RadioDuetPairing.invitation(room: room, code: "32145678", challenge: question)
        XCTAssertTrue(RadioDuetPairing.accepts(invitation, room: room, code: "32145678", challenge: question))
        XCTAssertFalse(RadioDuetPairing.accepts(invitation, room: room, code: "32145678", challenge: other))
        XCTAssertFalse(RadioDuetPairing.accepts(invitation, room: room, code: "32145678"))
        XCTAssertFalse(RadioDuetPairing.accepts(invitation, room: UUID(), code: "32145678", challenge: question))
        XCTAssertFalse(question.accepts(question.combined, sawTop: true, sawBottom: false))
        XCTAssertFalse(question.accepts("2317", sawTop: true, sawBottom: true))
        XCTAssertTrue(question.accepts(question.combined, sawTop: true, sawBottom: true))
    }

    func testStudioRequiresBothPeerActionsAndRejectsLegacyPackets() throws {
        let question = StudioDuetChallenge(prompt: "车票的两半")
        let room = UUID()
        var a = RadioDuetRound(room: room, role: .tape, challenge: question)
        var b = RadioDuetRound(room: room, role: .schedule, challenge: question)
        var legacy = RadioDuetRound(room: room, role: .schedule)
        XCTAssertThrowsError(try a.receive(legacy.packet()))
        a.share()
        let evidence = try a.packet()
        XCTAssertThrowsError(try legacy.receive(evidence))
        XCTAssertFalse(try b.receive(evidence))
        XCTAssertThrowsError(try b.receive(evidence))
        XCTAssertFalse(b.tune(String(question.top)))
        b.share()
        XCTAssertFalse(try a.receive(b.packet()))
        XCTAssertFalse(a.tune("17"))
        XCTAssertTrue(a.tune(String(question.bottom)))
        XCTAssertFalse(try b.receive(a.packet()))
        XCTAssertFalse(a.solved || b.solved)
        XCTAssertTrue(b.tune(String(question.top)))
        XCTAssertTrue(try a.receive(b.packet()))
        XCTAssertFalse(try b.receive(a.packet()))
        XCTAssertTrue(a.solved && b.solved)
    }

    func testAmbientPreviewContainsAudioWithoutEpisodeEnding() {
        for sound in RadioSound.Ambience.allCases {
            let preview = RadioSound.ambience(sound)
            let samples = preview.render()
            XCTAssertEqual(samples.count, RadioSound.rate * RadioSound.seconds)
            XCTAssertTrue(samples.contains { abs($0) > 0.001 })
            XCTAssertFalse(preview.caption.isEmpty)
            XCTAssertNotEqual(preview.caption, RadioSound.ending(sound, .paper, .letter).caption)
        }
    }
}
