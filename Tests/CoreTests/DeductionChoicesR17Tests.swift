import XCTest
@testable import QuestifyCore

/// r17 L11: #12 multi-slot accusation + closeHint, #13 branch remember. Mirrors the mini program
/// (tests/unit/r17-l11-deduction-choices.test.js) and the server (DeductionFinaleR17Test / StoryChoiceEchoR17Test).
final class DeductionChoicesR17Tests: XCTestCase {
    private func wire(_ text: String) throws -> PlayWireValue { try JSONDecoder().decode(PlayWireValue.self, from: Data(text.utf8)) }

    private func state(_ extra: String) throws -> PlayAdvancedState {
        try PlayAdvancedState(wire(#"{"sessionId":1,"nodeId":2,"version":3,"activityId":0,"topicId":4,"status":"RUNNING""# + extra + "}"))
    }

    func testAccusationReadsStatementSlotsAndCloseHintOnlyAfterAWrongAccusation() throws {
        let wrong = try state(#"""
        ,"playKit":{"qa":{"mode":"PICK","attempts":1,"finished":false,"options":[{"id":"o1","label":"甲"},{"id":"o2","label":"乙"}]}},
        "accusation":{"enabled":true,"suspects":[{"id":"o1"},{"id":"o2"}],"closeHint":2,
        "slots":[{"id":"how","label":"怎么做到的","options":[{"id":"h1","label":"换药"},{"id":"h2","label":"翻窗"}]},{"id":"empty","label":"x","options":[]}]}
        """#)
        let accusation = try XCTUnwrap(PlayKitAccusationProjection.project(state: wrong))
        XCTAssertEqual(accusation.slots.map(\.id), ["how"], "a slot without options is dropped")
        XCTAssertEqual(accusation.slots[0].options.map(\.label), ["换药", "翻窗"])
        XCTAssertEqual(accusation.closeHint, 2)
        XCTAssertFalse(accusation.statementsComplete([:]))
        XCTAssertFalse(accusation.statementsComplete(["how": "nope"]), "a pick must be one of the slot's own options")
        XCTAssertTrue(accusation.statementsComplete(["how": "h1"]))

        let fresh = try state(#","playKit":{"qa":{"mode":"PICK","options":[{"id":"o1","label":"甲"}]}},"accusation":{"enabled":true,"closeHint":2}"#)
        let unanswered = try XCTUnwrap(PlayKitAccusationProjection.project(state: fresh))
        XCTAssertNil(unanswered.closeHint, "no hint before a wrong accusation")
        XCTAssertTrue(unanswered.slots.isEmpty)
        XCTAssertTrue(unanswered.statementsComplete([:]), "a plain accusation needs no statements")
    }

    func testActionCatalogKeepsEstimateNextToTheAccusationEntry() {
        // Self-check: an inline comment once swallowed the "estimate" entry on the same line as qa.
        XCTAssertEqual(PlayKitActionCatalog.actions["estimate"], Set(["SUBMIT_ESTIMATE"]))
        XCTAssertEqual(PlayKitActionCatalog.actions["branch"], Set(["CHOOSE"]))
        XCTAssertEqual(PlayKitActionCatalog.actions["qa"], Set(["SUBMIT_QA", "SUBMIT_ACCUSATION"]))
    }

    func testAccusationWriteChoosesTheActionByWhetherSlotsExist() throws {
        let plain = PlayKitPublishedWrites.accusation(suspectID: "o2", slots: [:])
        XCTAssertEqual(plain.action, "SUBMIT_QA")
        XCTAssertEqual(plain.detail, ["optionId": .string("o2")])
        let multi = PlayKitPublishedWrites.accusation(suspectID: "o2", slots: ["how": "h1", "why": "w2"])
        XCTAssertEqual(multi.action, "SUBMIT_ACCUSATION")
        XCTAssertEqual(multi.detail, ["suspectId": .string("o2"), "slots": .object(["how": .string("h1"), "why": .string("w2")])])
        XCTAssertTrue(PlayKitActionCatalog.actions["qa"]?.contains("SUBMIT_ACCUSATION") == true)

        let segment = try wire(#"{"mode":"PICK","options":[{"id":"o1","label":"甲"},{"id":"o2","label":"乙"}]}"#)
        XCTAssertNoThrow(try PlayKitInputContract.validate(kind: "qa", action: "SUBMIT_ACCUSATION", payload: multi.detail, segment: segment))
        XCTAssertThrowsError(try PlayKitInputContract.validate(kind: "qa", action: "SUBMIT_ACCUSATION",
            payload: PlayKitPublishedWrites.accusationSlotsDetail(suspectID: "zz", slots: ["how": "h1"]), segment: segment), "unknown suspect")
        XCTAssertThrowsError(try PlayKitInputContract.validate(kind: "qa", action: "SUBMIT_ACCUSATION",
            payload: ["suspectId": .string("o1"), "slots": .object([:])], segment: segment), "no statements")
        XCTAssertThrowsError(try PlayKitInputContract.validate(kind: "qa", action: "SUBMIT_ACCUSATION",
            payload: ["suspectId": .string("o1"), "slots": .object(["how": .string("h1")]), "correct": .bool(true)], segment: segment), "extra keys")
    }

    func testCloseHintIsACountOnlyForTheFourKitsAndVanishesOncePassed() throws {
        XCTAssertEqual(PlayKitCloseHint.read(.int(3)), 3)
        XCTAssertNil(PlayKitCloseHint.read(.int(0)))
        XCTAssertNil(PlayKitCloseHint.read(.int(4)))
        XCTAssertNil(PlayKitCloseHint.read(.string("2")))
        let sort = PlayKitScreenProjection(kind: .sort, segment: try wire(#"{"attempts":1,"passed":false,"closeHint":2}"#))
        XCTAssertEqual(sort.closeHint, 2)
        let passed = PlayKitScreenProjection(kind: .classify, segment: try wire(#"{"passed":true,"closeHint":2}"#))
        XCTAssertNil(passed.closeHint)
        let other = PlayKitScreenProjection(kind: .compare, segment: try wire(#"{"closeHint":2}"#))
        XCTAssertNil(other.closeHint, "compare never had a close hint")
    }

    func testBranchRememberIsTheServerNameAfterAChoice() throws {
        XCTAssertEqual(PlayKitBranchRemember.name(try wire(#"{"remember":" 老周 ","currentStepId":"s2"}"#)), "老周")
        XCTAssertNil(PlayKitBranchRemember.name(try wire(#"{"remember":"  "}"#)))
        XCTAssertNil(PlayKitBranchRemember.name(try wire(#"{"currentStepId":"s1"}"#)))
    }
}
