import XCTest
@testable import QuestifyCore

/// r17-L22: the iOS mirror must produce the same event names, payloads and request bodies as the mini program
/// (chengyin feat/r17-L22 `tests/unit/r17-l22-feedback-loop.test.js` asserts the same values on the JS side).
final class PlayFeedbackLoopTests: XCTestCase {
    private let ctx = PlayFeedbackContext(topicID: "42", chapterID: "5", nodeID: "7", runID: "123456789012345678", surface: .chapterEnd)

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
        XCTAssertEqual(event.properties, ["issueKind": .string("NOT_FOUND"), "surface": .string("chapter_end"),
                                          "topicId": .string("42"), "chapterId": .string("5")])
        let chapter = try XCTUnwrap(PlayFeedbackLoop.issueEvent(PlayFeedbackContext(topicID: "42", chapterID: "5", surface: .finale), choice: .stuck))
        XCTAssertEqual(chapter.bizType, "topic_chapter")
        XCTAssertEqual(chapter.bizID, 5)
        XCTAssertNil(PlayFeedbackLoop.issueEvent(ctx, choice: .other))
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

    func testTicketContentMatchesTheMiniProgram() {
        let finale = PlayFeedbackContext(topicID: "42", chapterID: "5", nodeID: "7", runID: "9", surface: .finale)
        XCTAssertEqual(PlayFeedbackLoop.ticketContent(finale, choice: .stuck, note: "点继续没反应"),
                       "[路线 42 · 章 5 · 站 7 · 局 9 · 结局] 卡住了，点了没反应：点继续没反应")
        XCTAssertEqual(PlayFeedbackLoop.ticketContent(PlayFeedbackContext(topicID: "x"), choice: nil, note: ""), "[路线 ? · 菜单] 想联系客服")
        XCTAssertEqual(PlayFeedbackLoop.ticketForm(finale, choice: nil, note: "")["type"], "consult")
    }

    func testRunSurveyAndLoopEvents() throws {
        XCTAssertEqual(PlayFeedbackLoop.runStart(ctx, occurrence: "a1")?.idempotencyKey, "123456789012345678:start:a1")
        XCTAssertEqual(PlayFeedbackLoop.runFinish(ctx)?.name, "route_finish")
        XCTAssertNil(PlayFeedbackLoop.runStart(PlayFeedbackContext(topicID: "42")))

        let survey = try XCTUnwrap(PlayFeedbackLoop.surveyEvent(ctx, score: 1, occurrence: "a1"))
        XCTAssertEqual(survey.properties, ["score": .integer(1), "topicId": .string("42"), "chapterId": .string("5")])
        XCTAssertEqual(survey.idempotencyKey, "survey:123456789012345678:a1")
        XCTAssertNil(PlayFeedbackLoop.surveyEvent(ctx, score: 4))

        let dead = PlayFeedbackLoop.flowDeadEnd(ctx, lastKind: "para", occurrence: "a1")
        XCTAssertEqual(dead.properties["lastKind"], .string("para"))
        XCTAssertEqual(dead.idempotencyKey, "dead:123456789012345678:5:7:a1")

        let wait = PlayFeedbackLoop.verdictWait(ctx, kind: PlayFeedbackLoop.verdictKind(path: "/api/play/photo"), waitedMs: 30_000, attempt: "a1")
        XCTAssertEqual(wait.idempotencyKey, "vw:123456789012345678:7:photo:a1:30000")
        XCTAssertEqual(PlayFeedbackLoop.verdictKind(path: "/api/play/sensor-result"), "sensor_result")

        XCTAssertEqual(PlayFeedbackLoop.playHide(ctx, msOnScreen: -5).properties["msOnScreen"], .integer(0))
        XCTAssertEqual(PlayFeedbackLoop.clientError(ctx, kind: "net_fail").properties["kind"], .string("net_fail"))
        XCTAssertEqual(PlayFeedbackLoop.leave(ctx)?.properties["via"], .string("leave"))
    }

    func testRound2KeysUniquePerOccurrenceAndGpsStopsAreReachable() {
        XCTAssertNotEqual(PlayFeedbackLoop.runStart(ctx)?.idempotencyKey, PlayFeedbackLoop.runStart(ctx)?.idempotencyKey)
        XCTAssertNotEqual(PlayFeedbackLoop.flowDeadEnd(ctx, lastKind: nil).idempotencyKey, PlayFeedbackLoop.flowDeadEnd(ctx, lastKind: nil).idempotencyKey)
        XCTAssertNotEqual(PlayFeedbackLoop.surveyEvent(ctx, score: 2)?.idempotencyKey, PlayFeedbackLoop.surveyEvent(ctx, score: 2)?.idempotencyKey)
        XCTAssertEqual(PlayFeedbackLoop.occurrence(now: Date(timeIntervalSince1970: 0), rand: 35), "0z")
        XCTAssertTrue(PlayFeedbackLoop.deadEndReachable(hasCoordinates: true, carol: false, entryOpen: false))
        XCTAssertFalse(PlayFeedbackLoop.deadEndReachable(hasCoordinates: true, carol: true, entryOpen: false))
        XCTAssertTrue(PlayFeedbackLoop.deadEndReachable(hasCoordinates: false, carol: false, entryOpen: true))
        XCTAssertFalse(PlayFeedbackLoop.deadEndReachable(hasCoordinates: false, carol: false, entryOpen: false))
    }

    func testEveryLoopEventIsAllowListed() {
        let events = [PlayFeedbackLoop.issueEvent(ctx, choice: .stuck), PlayFeedbackLoop.surveyEvent(ctx, score: 2),
                      PlayFeedbackLoop.runStart(ctx), PlayFeedbackLoop.runFinish(ctx), PlayFeedbackLoop.flowDeadEnd(ctx, lastKind: nil),
                      PlayFeedbackLoop.playHide(ctx, msOnScreen: 1), PlayFeedbackLoop.verdictWait(ctx, kind: "answer", waitedMs: 120_000),
                      PlayFeedbackLoop.clientError(ctx, kind: "error"), PlayFeedbackLoop.leave(ctx)].compactMap { $0 }
        XCTAssertEqual(events.count, 9)
        // Port note (r17 on the preview line): #614 sends only names the server list takes; the others wait for it.
        for event in events {
            let allowed = AnalyticsEventClient.allowedEvents.contains(event.name)
            let waiting = AnalyticsEventClient.awaitingServerEvents.contains(event.name)
            XCTAssertTrue(allowed != waiting, event.name)
        }
    }

    /// Owner 12-22: the master / r16-z25 servers take four issueKinds; STUCK (r17 only) would refuse the whole batch.
    @MainActor func testStuckIssueReportIsHeldUntilTheServerListTakesIt() throws {
        final class Memory: AnalyticsQueueStoring {
            var queue: [AnalyticsQueuedEvent] = []
            func load(accountID: Int) -> [AnalyticsQueuedEvent]? { queue }
            func save(_ queue: [AnalyticsQueuedEvent], accountID: Int) -> Bool { self.queue = queue; return true }
        }
        let memory = Memory()
        let client = AnalyticsEventClient(accountID: 7, store: memory, isCurrent: { true }, post: { _ in false })
        let recorder = UsageMomentRecorder(consented: { true }, client: { client })
        let stuck = try XCTUnwrap(PlayFeedbackLoop.issueEvent(ctx, choice: .stuck))
        XCTAssertFalse(recorder.record(.playFeedback(stuck)))
        XCTAssertTrue(memory.queue.isEmpty)
        for choice in [PlayReportChoice.notFound, .altMaterial, .logicError] {
            let event = try XCTUnwrap(PlayFeedbackLoop.issueEvent(ctx, choice: choice))
            XCTAssertTrue(recorder.record(.playFeedback(event)), choice.rawValue)
        }
        XCTAssertEqual(memory.queue.count, 3)
        XCTAssertEqual(AnalyticsEventClient.awaitingServerValues, ["stage_issue_report": ["issueKind": ["STUCK"]]])
    }

    func testContextDropsNonIDs() {
        let bad = PlayFeedbackContext(topicID: "13800138000abc", chapterID: "0", nodeID: "-1", runID: "")
        XCTAssertNil(bad.topicID); XCTAssertNil(bad.chapterID); XCTAssertNil(bad.nodeID); XCTAssertNil(bad.runID)
    }
}
