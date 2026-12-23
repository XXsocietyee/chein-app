import XCTest
@testable import QuestifyCore

/// QA-412 review: presentations must not collide (alert closing → next card / second question).
@MainActor private final class PromptRecorder: PhotoModelConsentRecording {
    var accountID: Int? = 7
    var agreed = false
    var onSave: (@MainActor () -> Void)?
    func hasAgreement() async throws -> Bool { agreed }
    func recordAgreement() async throws { onSave?(); agreed = true }
}

@MainActor private final class PromptClock {
    var time: Double = 0
    var events: [String] = []
    var duringSleep: (@MainActor () -> Void)?
    func sleep(_ seconds: Double) async {
        events.append("sleep \(String(format: "%.1f", seconds))")
        duringSleep?()
        time += seconds
    }
}

@MainActor private final class PageFlag { var current = true }

@MainActor final class PhotoConsentPromptTests: XCTestCase {
    private func make() -> (PhotoConsentPrompt, PhotoModelConsentGate, PromptRecorder, PromptClock) {
        let clock = PromptClock(), recorder = PromptRecorder()
        let gate = PhotoModelConsentGate(market: { .china }, recorder: { recorder }, modelCheckEnabled: true)
        let prompt = PhotoConsentPrompt(now: { clock.time }, sleep: { await clock.sleep($0) })
        return (prompt, gate, recorder, clock)
    }

    func testProceedNeverRunsBeforeTheGap() async {
        let (prompt, gate, _, clock) = make()
        await prompt.request(gate: gate, stillCurrent: { true }, proceed: { clock.events.append("proceed") })?.value
        XCTAssertTrue(prompt.asking)
        await prompt.answer(.agree)?.value
        XCTAssertEqual(clock.events, ["sleep 0.6", "proceed"], "the upload card opens only after the alert had time to close")
        XCTAssertFalse(prompt.working)
    }

    func testASlowSaveNeedsNoExtraWait() async {
        let (prompt, gate, recorder, clock) = make()
        recorder.onSave = { clock.time += 1.0 }
        await prompt.request(gate: gate, stillCurrent: { true }, proceed: { clock.events.append("proceed") })?.value
        await prompt.answer(.agree)?.value
        XCTAssertEqual(clock.events, ["proceed"])
    }

    func testANewTapReplacesAnOpenTicket() async throws {
        let (prompt, gate, _, _) = make()
        await prompt.request(gate: gate, stillCurrent: { true }, proceed: {})?.value
        let first = try XCTUnwrap(prompt.ticket)
        // The alert was dropped by iOS: the next tap is not swallowed.
        let again = prompt.request(gate: gate, stillCurrent: { true }, proceed: {})
        XCTAssertNotNil(again)
        await again?.value
        let second = try XCTUnwrap(prompt.ticket)
        XCTAssertNotEqual(first, second)
        let stale = await gate.finish(first, answer: .agree, pageStillCurrent: { true })
        XCTAssertEqual(stale, .reconfirm, "the old ticket records nothing")
    }

    func testAPageChangeDuringTheGapOpensNothing() async {
        let (prompt, gate, _, clock) = make()
        let page = PageFlag()
        clock.duringSleep = { page.current = false }
        await prompt.request(gate: gate, askAgain: true, stillCurrent: { page.current }, proceed: {})?.value
        XCTAssertEqual(clock.events, ["sleep 0.6"], "the second question waits for the submit card to close")
        XCTAssertNil(prompt.ticket); XCTAssertFalse(prompt.working)
    }

    func testAPageChangeDuringTheGapAfterAgreeSendsNothing() async {
        let (prompt, gate, _, clock) = make()
        let page = PageFlag()
        await prompt.request(gate: gate, stillCurrent: { page.current }, proceed: { clock.events.append("proceed") })?.value
        clock.duringSleep = { page.current = false }
        await prompt.answer(.agree)?.value
        XCTAssertEqual(clock.events, ["sleep 0.6"]); XCTAssertEqual(prompt.notice, .changed)
    }

    func testLeavingThePageDuringTheGapBeforeTheSecondQuestionOpensNothing() async {
        let (prompt, gate, _, clock) = make()
        clock.duringSleep = { prompt.reset() }
        await prompt.request(gate: gate, askAgain: true, stillCurrent: { true }, proceed: {})?.value
        XCTAssertNil(prompt.ticket); XCTAssertFalse(prompt.working)
        // Back on the page, the next tap opens the question again.
        clock.duringSleep = nil
        await prompt.request(gate: gate, askAgain: true, stillCurrent: { true }, proceed: {})?.value
        XCTAssertNotNil(prompt.ticket)
    }

    func testLeavingThePageDuringTheGapAfterAgreeOpensNoCardAndUploadsNothing() async {
        let (prompt, gate, recorder, clock) = make()
        await prompt.request(gate: gate, stillCurrent: { true }, proceed: { clock.events.append("upload card") })?.value
        clock.duringSleep = { prompt.reset() }
        await prompt.answer(.agree)?.value
        XCTAssertEqual(clock.events, ["sleep 0.6"], "no card, so no upload")
        XCTAssertTrue(recorder.agreed, "the agreement the server confirmed stays saved")
        XCTAssertFalse(prompt.working, "the button is usable again")
    }

    func testLeavingThePageWhileTheAgreementIsReadOpensNothing() async {
        let (prompt, gate, _, _) = make()
        let task = prompt.request(gate: gate, stillCurrent: { true }, proceed: {})
        prompt.reset()
        await task?.value
        XCTAssertNil(prompt.ticket); XCTAssertFalse(prompt.working)
    }

    func testWorkingWhileTheAgreementIsRead() async {
        let (prompt, gate, _, _) = make()
        let task = prompt.request(gate: gate, stillCurrent: { true }, proceed: {})
        XCTAssertTrue(prompt.working, "提交这张 is disabled and the progress row shows")
        await task?.value
        XCTAssertFalse(prompt.working)
    }
}
