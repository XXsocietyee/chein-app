import XCTest
@testable import Questify

/// G8-kits answer group: the shell's 通过 line for qa / estimate (MP `stage.win`) and the pricepair poster order.
@MainActor final class NativeGameAnswerKitTests: XCTestCase {
    func testQAVerdictLineIsTheServerReplyOnlyOncePassed() {
        let passed: PlayWireValue = .object(["passed": .bool(true), "lastFeedback": .string("  就是这扇门  ")])
        XCTAssertEqual(NativeGameVerdictLine.text(kind: .qa, segment: passed), "就是这扇门")
        let open: PlayWireValue = .object(["passed": .bool(false), "lastFeedback": .string("还不对")])
        XCTAssertNil(NativeGameVerdictLine.text(kind: .qa, segment: open))
        let silent: PlayWireValue = .object(["passed": .bool(true), "lastFeedback": .string("   ")])
        XCTAssertNil(NativeGameVerdictLine.text(kind: .qa, segment: silent))
    }

    func testEstimateVerdictLineOnlyForAServerHit() {
        let miss: PlayWireValue = .object(["submitted": .bool(true), "tier": .string("CLOSE"), "guess": .integer(8), "answer": .integer(10)])
        XCTAssertNil(NativeGameVerdictLine.text(kind: .estimate, segment: miss))
        let open: PlayWireValue = .object(["submitted": .bool(false), "tier": .string("HIT")])
        XCTAssertNil(NativeGameVerdictLine.text(kind: .estimate, segment: open))
        let exact: PlayWireValue = .object(["submitted": .bool(true), "tier": .string("HIT"), "guess": .integer(10), "answer": .integer(10)])
        XCTAssertNotNil(NativeGameVerdictLine.text(kind: .estimate, segment: exact))
        let bare: PlayWireValue = .object(["submitted": .bool(true), "tier": .string("HIT")])
        XCTAssertNotNil(NativeGameVerdictLine.text(kind: .estimate, segment: bare))
    }

    func testPricePairPosterTintsFollowThePrototypeOrder() {
        XCTAssertEqual(CYAnswerKitPalette.pricePairTints, [0xF0402F, 0x3563E9, 0x2A2A28, 0x8A6BF2, 0x0F7A55, 0xB7791F])
        XCTAssertEqual(CYAnswerKitPalette.pricePairPoster(2).ink, CYRGB(hex: 0xE4DDD2).swiftUIColor)
        XCTAssertEqual(CYAnswerKitPalette.pricePairPoster(6).fill, CYRGB(hex: 0xF0402F).swiftUIColor)
    }
}
