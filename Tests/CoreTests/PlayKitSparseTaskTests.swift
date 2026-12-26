import XCTest
@testable import QuestifyCore

/// QA-520: the smallest task of a kind (no optional text) is open, takes its answer, and takes none once it is finished.
final class PlayKitSparseTaskTests: XCTestCase {
    func testSmallestTaskTakesItsAnswerUntilItIsFinished() throws {
        let cases: [(kind: String, action: String, task: String, answer: String, done: String)] = [
            ("branch", "CHOOSE", #"{"currentStep":{"options":[{"id":"a"}]}}"#, #"{"optionId":"a"}"#, #"{"ended":true}"#),
            ("pricePair", "SUBMIT_PRICE_PAIR", #"{"items":[{"id":"a"},{"id":"b"}]}"#, #"{"pickId":"a"}"#, #"{"finished":true}"#),
            ("scan", "SUBMIT_SCAN", "{}", #"{"code":"a"}"#, #"{"scanned":true}"#),
            ("coinFlip", "FLIP_COIN", "{}", "{}", #"{"flipped":true}"#),
            ("diceRoll", "ROLL_DICE", "{}", "{}", #"{"rolled":true}"#),
            ("random", "DRAW", "{}", "{}", #"{"drawCount":1,"drawn":[{}]}"#),
            ("dailySign", "CLAIM_DAILY_SIGN", "{}", "{}", #"{"claimedDate":"2026-12-26"}"#),
            ("photoCheck", "SUBMIT_PHOTO_CHECK", "{}", #"{"imageUrl":"https://example.test/a.jpg"}"#, #"{"passed":true}"#)
        ]
        for item in cases {
            let kind = try XCTUnwrap(PlayKitScreenKind(rawValue: item.kind))
            let task = try wire(item.task), answer = try XCTUnwrap(try wire(item.answer).object)
            XCTAssertFalse(PlayKitScreenProjection(kind: kind, segment: task).complete, item.kind)
            XCTAssertNoThrow(try PlayKitInputContract.validate(kind: item.kind, action: item.action, payload: answer, segment: task), item.kind)
            let done = PlayWireValue.object((task.object ?? [:]).merging(try wire(item.done).object ?? [:]) { _, new in new })
            XCTAssertTrue(PlayKitScreenProjection(kind: kind, segment: done).complete, item.kind)
            XCTAssertThrowsError(try PlayKitInputContract.validate(kind: item.kind, action: item.action, payload: answer, segment: done), item.kind)
        }
    }
    private func wire(_ json: String) throws -> PlayWireValue { try PlayExperienceSyntheticFixtures.wire(json) }
}
