import XCTest
@testable import QuestifyCore

/// r17-L22: the app produces the same event names, payloads and request bodies as the mini program
/// (chengyin `tests/unit/r17-l22-feedback-loop.test.js` asserts the same values on the JS side).
final class PlayFeedbackLoopTests: XCTestCase {
    private let ctx = PlayFeedbackContext(topicID: "42", chapterID: "5", nodeID: "7", runID: "123456789012345678")

    func testChoicesMapToIssueKindsAndFeedbackCategories() {
        XCTAssertEqual(PlayReportChoice.allCases.map(\.rawValue), ["STUCK", "NOT_FOUND", "ALT_MATERIAL", "LOGIC_ERROR", "OTHER"])
        XCTAssertEqual(PlayReportChoice.allCases.map(\.category), [.other, .place, .place, .question, .other])
        XCTAssertNil(PlayReportChoice.other.issueKind)
        XCTAssertEqual(PlayReportChoice.stuck.label, "卡住了，点了没反应")
    }

    func testIssueEventIsPerStopOrPerChapterAndNeverCarriesTheRunID() throws {
        let event = try XCTUnwrap(PlayFeedbackLoop.issueEvent(ctx, choice: .notFound))
        XCTAssertEqual(event.name, "stage_issue_report")
        XCTAssertEqual(event.bizType, "topic_node")
        XCTAssertEqual(event.bizID, 7)
        XCTAssertEqual(event.properties, ["issueKind": .string("NOT_FOUND"), "surface": .string("menu"),
                                          "topicId": .string("42"), "chapterId": .string("5")])
        let chapter = try XCTUnwrap(PlayFeedbackLoop.issueEvent(PlayFeedbackContext(topicID: "42", chapterID: "5"), choice: .logicError))
        XCTAssertEqual(chapter.bizType, "topic_chapter")
        XCTAssertEqual(chapter.bizID, 5)
        XCTAssertNil(PlayFeedbackLoop.issueEvent(ctx, choice: .other))
        XCTAssertNil(PlayFeedbackLoop.issueEvent(ctx, choice: .stuck), "the server in production does not know STUCK yet")
    }

    func testFeedbackDraftNeedsARunAndDefaultsToTheLabel() throws {
        let draft = try XCTUnwrap(PlayFeedbackLoop.feedbackDraft(ctx, choice: .stuck, note: "  "))
        XCTAssertEqual(draft.runID, "123456789012345678")
        XCTAssertEqual(draft.nodeID, "7")
        XCTAssertEqual(draft.category, .other)
        XCTAssertEqual(draft.content, "卡住了，点了没反应")
        XCTAssertNil(draft.problem)
        XCTAssertNil(PlayFeedbackLoop.feedbackDraft(PlayFeedbackContext(topicID: "42"), choice: .stuck, note: "x"))
    }

    func testVerdictWaitHideErrorAndLeave() {
        let wait = PlayFeedbackLoop.verdictWait(ctx, kind: "answer", waitedMs: 30_000, attempt: "a1")
        XCTAssertEqual(wait.idempotencyKey, "vw:123456789012345678:7:answer:a1:30000")
        XCTAssertEqual(wait.properties["waitedMs"], .integer(30_000))
        XCTAssertEqual(PlayFeedbackLoop.playHide(ctx, msOnScreen: -5).properties["msOnScreen"], .integer(0))
        XCTAssertEqual(PlayFeedbackLoop.clientError(ctx, kind: "net_fail").properties["kind"], .string("net_fail"))
        XCTAssertEqual(PlayFeedbackLoop.leave(ctx)?.properties["via"], .string("leave"))
        XCTAssertNil(PlayFeedbackLoop.leave(PlayFeedbackContext(topicID: nil)))
    }

    func testEveryOccurrenceHasItsOwnKey() {
        XCTAssertNotEqual(PlayFeedbackLoop.verdictWait(ctx, kind: "answer", waitedMs: 30_000).idempotencyKey,
                          PlayFeedbackLoop.verdictWait(ctx, kind: "answer", waitedMs: 30_000).idempotencyKey)
        XCTAssertEqual(PlayFeedbackLoop.occurrence(now: Date(timeIntervalSince1970: 0), rand: 35), "0z")
    }

    /// The moment keeps the event's own key, so a queued retry stays one event on the server.
    @MainActor func testMomentsCarryTheEventUnchangedAndUnknownNamesAreHeldBack() throws {
        let events = [PlayFeedbackLoop.issueEvent(ctx, choice: .notFound), PlayFeedbackLoop.playHide(ctx, msOnScreen: 1),
                      PlayFeedbackLoop.verdictWait(ctx, kind: "answer", waitedMs: 120_000, attempt: "a1"),
                      PlayFeedbackLoop.clientError(ctx, kind: "net_fail"), PlayFeedbackLoop.leave(ctx)].compactMap { $0 }
        XCTAssertEqual(events.count, 5)
        for event in events {
            let usage = try XCTUnwrap(UsageMoment.playFeedback(event).events.first)
            XCTAssertEqual(usage.name, event.name)
            XCTAssertEqual(usage.bizType, event.bizType)
            XCTAssertEqual(usage.bizID, event.bizID)
            XCTAssertEqual(usage.properties, event.properties)
            XCTAssertEqual(usage.key, event.idempotencyKey)
            XCTAssertEqual(AnalyticsEventClient.sanitize(usage.properties), event.properties, "no property is dropped as sensitive")
            XCTAssertNotEqual(AnalyticsEventClient.allowedEvents.contains(event.name), PlayFeedbackLoop.awaitingServer.contains(event.name), event.name)
        }
        XCTAssertTrue(PlayFeedbackLoop.awaitingServer.isDisjoint(with: AnalyticsEventClient.allowedEvents))
    }

    func testContextDropsNonIDs() {
        let bad = PlayFeedbackContext(topicID: "13800138000abc", chapterID: "0", nodeID: "-1", runID: "")
        XCTAssertNil(bad.topicID); XCTAssertNil(bad.chapterID); XCTAssertNil(bad.nodeID); XCTAssertNil(bad.runID)
    }
}
