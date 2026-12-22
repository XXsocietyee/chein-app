import XCTest
@testable import QuestifyCore

/// r17 #18 deduction kits: same contract as the mini program and `DeductionKits.java`. Sample content is fictional.
final class DeductionKitsTests: XCTestCase {
    private func wire(_ json: String) throws -> PlayWireValue { try JSONDecoder().decode(PlayWireValue.self, from: Data(json.utf8)) }

    private let casebookJSON = #"""
    {"title":"账本去哪了","attempts":0,"finished":false,"passed":false,"lastCorrect":false,"confirmInSets":0,"maxTries":0,"mistakeCooldownSec":5,
     "chips":[{"id":"p1","label":"王掌柜","kind":"person","owned":true},{"id":"l1","label":"老井","kind":"place","owned":true},
              {"id":"o1","kind":"object","owned":false,"rumor":"听说桥头有人捡到过"},{"id":"o2","label":"油灯","kind":"object","owned":true}],
     "panels":[{"id":"s1","text":"{b1}在{b2}用{b3}拿走了账本","blanks":[{"id":"b1","accepts":["person"]},{"id":"b2","accepts":["place"]},{"id":"b3","accepts":["object"]}],"locked":false},
               {"id":"s2","text":"那晚{c1}在打更","blanks":[{"id":"c1","accepts":["person"]}],"locked":true,"fill":{"c1":"p1"}}]}
    """#

    func testCatalogAndCapabilitiesDeclareTheThreeKits() {
        XCTAssertEqual(PlayKitActionCatalog.actions["casebook"], ["SUBMIT_CASEBOOK"])
        XCTAssertEqual(PlayKitActionCatalog.actions["testimony"], ["PRESS_TESTIMONY", "SUBMIT_TESTIMONY"])
        XCTAssertEqual(PlayKitActionCatalog.actions["streetSeq"], ["SUBMIT_STREET_SEQ"])
        for key in ["game.casebook", "game.testimony", "game.streetseq"] { XCTAssertTrue(PlayClientCapabilities.keys.contains(key), key) }
    }

    func testCasebookReadsRumourCardsWithoutLabelsAndSplitsSentences() throws {
        let book = DeductionCasebook(segment: try wire(casebookJSON))
        XCTAssertEqual(book.chips.first { $0.id == "o1" }?.label, nil)
        XCTAssertEqual(book.chips.first { $0.id == "o1" }?.rumor, "听说桥头有人捡到过")
        XCTAssertEqual(book.panels[0].pieces, [.blank("b1"), .text("在"), .blank("b2"), .text("用"), .blank("b3"), .text("拿走了账本")])
        XCTAssertEqual(book.panels[1].fill, ["c1": "p1"])
        XCTAssertEqual(book.verdict.cooldownSeconds, 5)
        XCTAssertTrue(book.canPlace("p1", in: "b1", panel: book.panels[0]))
        XCTAssertFalse(book.canPlace("l1", in: "b1", panel: book.panels[0]), "kind must fit")
        XCTAssertFalse(book.canPlace("o1", in: "b3", panel: book.panels[0]), "a ? card cannot be placed")
        XCTAssertFalse(book.canPlace("p1", in: "c1", panel: book.panels[1]), "locked sentences stay in ink")
    }

    func testCasebookPayloadAndRequestValidation() throws {
        let segment = try wire(casebookJSON)
        let book = DeductionCasebook(segment: segment)
        let fill = ["b1": "p1", "b2": "l1", "b3": "o2"]
        let payload = book.payload(current: book.panels[0], fills: ["s1": fill])
        XCTAssertEqual(payload["panelId"], .string("s1"))
        XCTAssertNoThrow(try PlayKitInputContract.validate(kind: "casebook", action: "SUBMIT_CASEBOOK", payload: payload, segment: segment))
        let bad = book.payload(current: book.panels[0], fills: ["s1": ["b1": "p1", "b2": "l1", "b3": "o1"]])
        XCTAssertThrowsError(try PlayKitInputContract.validate(kind: "casebook", action: "SUBMIT_CASEBOOK", payload: bad, segment: segment))
        let partial = book.payload(current: book.panels[0], fills: ["s1": ["b1": "p1"]])
        XCTAssertThrowsError(try PlayKitInputContract.validate(kind: "casebook", action: "SUBMIT_CASEBOOK", payload: partial, segment: segment))
        let sets = DeductionCasebook(segment: try wire(casebookJSON.replacingOccurrences(of: #""confirmInSets":0"#, with: #""confirmInSets":2"#)))
        XCTAssertEqual(sets.payload(current: sets.panels[0], fills: ["s1": fill, "s2": ["c1": "p1"]]).keys.sorted(), ["fills"])
        XCTAssertEqual(sets.payload(current: sets.panels[0], fills: ["s1": fill])["fills"]?.object?.keys.sorted(), ["s1"], "locked sentences are not resent")
        let finished = try wire(casebookJSON.replacingOccurrences(of: #""finished":false"#, with: #""finished":true"#))
        XCTAssertThrowsError(try PlayKitInputContract.validate(kind: "casebook", action: "SUBMIT_CASEBOOK", payload: payload, segment: finished))
    }

    func testTestimonyPressPresentAndNeverFailsTheRoute() throws {
        let segment = try wire(#"""
        {"speaker":{"name":"更夫老李"},"statements":[{"id":"t1","text":"我一直在桥头。","pressed":true,"press":"那晚雾大。"},{"id":"t2","text":"我没见过钥匙。","pressed":false}],
         "evidence":[{"id":"e1","label":"雾","owned":true},{"id":"e2","kind":"object","owned":false,"rumor":"老井边上"}],
         "credibility":1,"credibilityMax":3,"restarts":1,"lastRestart":true,"attempts":3,"finished":false,"passed":false,"lastFeedback":"他摇了摇头"}
        """#)
        let t = DeductionTestimony(segment: segment)
        XCTAssertEqual(t.statements.map(\.id), ["t1", "t2"])
        XCTAssertEqual(t.statements[0].press, "那晚雾大。")
        XCTAssertNil(t.evidence[1].label)
        XCTAssertTrue(t.lastRestart)
        XCTAssertFalse(t.verdict.done(.testimony), "a wrong answer never ends a testimony")
        XCTAssertNoThrow(try PlayKitInputContract.validate(kind: "testimony", action: "PRESS_TESTIMONY", payload: ["statementId": .string("t2")], segment: segment))
        XCTAssertNoThrow(try PlayKitInputContract.validate(kind: "testimony", action: "SUBMIT_TESTIMONY", payload: ["statementId": .string("t2"), "evidenceId": .string("e1")], segment: segment))
        XCTAssertThrowsError(try PlayKitInputContract.validate(kind: "testimony", action: "SUBMIT_TESTIMONY", payload: ["statementId": .string("t2"), "evidenceId": .string("e2")], segment: segment), "unowned evidence")
        XCTAssertThrowsError(try PlayKitInputContract.validate(kind: "testimony", action: "PRESS_TESTIMONY", payload: ["statementId": .string("t9")], segment: segment))
        XCTAssertThrowsError(try PlayKitActionCatalog.payload(kind: "testimony", action: "SUBMIT_CASEBOOK", detail: [:]))
        // round-2: the server closes an unsolvable testimony (witness withdrew) as finished-not-passed; no more submits
        let withdrawn = try wire(#"{"speaker":{"name":"老李"},"statements":[{"id":"t1","text":"a"}],"evidence":[],"finished":true,"passed":false,"withdrawn":true,"attempts":4}"#)
        XCTAssertTrue(DeductionVerdict(withdrawn).done(.testimony))
        XCTAssertThrowsError(try PlayKitInputContract.validate(kind: "testimony", action: "PRESS_TESTIMONY", payload: ["statementId": .string("t1")], segment: withdrawn))
    }

    func testStreetSequenceHeadingTapAndFallback() throws {
        let heading = try wire(#"{"mode":"heading","directions":4,"holdSeconds":1,"sensorFallback":"tap","pictogram":"https://example.invalid/a.jpg","length":3,"attempts":0,"finished":false,"passed":false}"#)
        let st = DeductionStreet(segment: heading)
        XCTAssertEqual(st.rose, ["N", "E", "S", "W"])
        XCTAssertEqual(DeductionStreet.direction(for: 350, ways: 4), "N")
        XCTAssertEqual(DeductionStreet.direction(for: 130, ways: 8), "SE")
        XCTAssertEqual(DeductionStreet.direction(for: -95, ways: 4), "W")
        XCTAssertEqual(DeductionStreet.payload(bearings: [12.4, 91, 180.6]), ["bearings": .array([.integer(12), .integer(91), .integer(181)])])
        XCTAssertNoThrow(try PlayKitInputContract.validate(kind: "streetSeq", action: "SUBMIT_STREET_SEQ", payload: DeductionStreet.payload(bearings: [0, 90, 90]), segment: heading))
        XCTAssertNoThrow(try PlayKitInputContract.validate(kind: "streetSeq", action: "SUBMIT_STREET_SEQ", payload: DeductionStreet.payload(sequence: ["N", "E", "E"]), segment: heading))
        XCTAssertThrowsError(try PlayKitInputContract.validate(kind: "streetSeq", action: "SUBMIT_STREET_SEQ", payload: DeductionStreet.payload(bearings: [0, 90]), segment: heading))
        let noFallback = try wire(#"{"mode":"heading","directions":4,"sensorFallback":"none","length":2,"attempts":0}"#)
        XCTAssertThrowsError(try PlayKitInputContract.validate(kind: "streetSeq", action: "SUBMIT_STREET_SEQ", payload: DeductionStreet.payload(sequence: ["N", "E"]), segment: noFallback))
        let tap = try wire(#"{"mode":"tap","icons":[{"id":"i1","label":"石狮"},{"id":"i2","label":"牌坊"}],"length":2,"attempts":0}"#)
        XCTAssertNoThrow(try PlayKitInputContract.validate(kind: "streetSeq", action: "SUBMIT_STREET_SEQ", payload: DeductionStreet.payload(sequence: ["i2", "i1"]), segment: tap))
        XCTAssertThrowsError(try PlayKitInputContract.validate(kind: "streetSeq", action: "SUBMIT_STREET_SEQ", payload: DeductionStreet.payload(sequence: ["i2", "i9"]), segment: tap))
        XCTAssertThrowsError(try PlayKitInputContract.validate(kind: "streetSeq", action: "SUBMIT_STREET_SEQ", payload: DeductionStreet.payload(bearings: [0, 90]), segment: tap))
    }

    func testNoAnswerFieldIsEverRead() throws {
        let source = try String(contentsOf: URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("../../Core/DeductionKits.swift").standardized, encoding: .utf8)
        for secret in ["\"answer\"", "\"accept\"", "\"variants\"", "specialReplies", "wrongReply"] {
            XCTAssertFalse(source.contains(secret), secret)
        }
    }
}
