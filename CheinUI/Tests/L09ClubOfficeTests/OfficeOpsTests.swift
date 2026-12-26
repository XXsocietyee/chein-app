import Foundation
import Testing
@testable import L09ClubOffice

// office-ops (本场管理, 导演台): a director write's answer is never dropped by a pull, and the rules that keep a second
// cancel, mark or command from leaving while the first has no answer.

@Test func directorPullWaitsWhileAWriteIsSending() {
    #expect(L09DirLivePlan.pullReads(.sending) == false)
    #expect(L09DirLivePlan.pullReads(.idle))
    #expect(L09DirLivePlan.pullReads(.applied))
    #expect(L09DirLivePlan.pullReads(.rejected))
    // A lost answer may be read again: the read keeps it unknown until 查看结果.
    #expect(L09DirLivePlan.pullReads(.unknown(resend: false)))
}

@Test func directorSendAnswerWinsWhenNoPullTookANewerTicket() {
    var sequencer: L09BoardSequencer = L09BoardSequencer()
    let send: Int = sequencer.next()
    let took: Bool = sequencer.accept(send)
    #expect(took)
    // A pull that did read after the send: the older send's answer is dropped. That is why the pull waits.
    var other: L09BoardSequencer = L09BoardSequencer()
    let first: Int = other.next()
    let pull: Int = other.next()
    let tookPull: Bool = other.accept(pull)
    let tookFirst: Bool = other.accept(first)
    #expect(tookPull)
    #expect(tookFirst == false)
}

@Test func directorLocksEveryControlWhileSendingOrUnknown() {
    #expect(L09DirLivePlan.locked(.sending))
    #expect(L09DirLivePlan.locked(.unknown(resend: true)))
    #expect(L09DirLivePlan.locked(.idle) == false)
    #expect(L09DirLivePlan.locked(.conflict) == false)
}

@Test func eventOpsDoubleTapSendsOneRequest() {
    var flow: L09EventOpsSubmit = L09EventOpsSubmit(makeID: { "r" })
    let sent: String? = flow.begin()
    let second: String? = flow.begin()
    #expect(sent == "r")
    #expect(second == nil)
    flow.finish(.notConfirmed)
    // 未确认: nothing leaves again from the form until 查看结果.
    let third: String? = flow.begin()
    #expect(third == nil)
    #expect(flow.offersCancel == false)
}

@Test func eventOpsCancelStaysOfferedOnlyWhenNothingLeft() {
    #expect(L09EventOpsSubmit.cancelStillOffered(after: .network))
    #expect(L09EventOpsSubmit.cancelStillOffered(after: .refused(message: "")))
    #expect(L09EventOpsSubmit.cancelStillOffered(after: .pending(message: "")) == false)
    #expect(L09EventOpsSubmit.cancelStillOffered(after: .notConfirmed) == false)
    #expect(L09EventOpsSubmit.cancelStillOffered(after: .done(id: nil)) == false)
}

@Test func eventOpsHeldCancelShowsReadbackUntilCancelled() {
    #expect(L09EventOpsSubmit.cancelPendingShown(cancelled: false, lockHeld: true, sentHere: false))
    #expect(L09EventOpsSubmit.cancelPendingShown(cancelled: false, lockHeld: false, sentHere: true))
    #expect(L09EventOpsSubmit.cancelPendingShown(cancelled: true, lockHeld: true, sentHere: true) == false)
    #expect(L09EventOpsSubmit.cancelPendingShown(cancelled: false, lockHeld: false, sentHere: false) == false)
}

@Test func eventOpsSessionRowNeverReopensTheOpenSession() {
    #expect(L09EventOpsSession.target(activityID: 88, open: 88) == nil)
    #expect(L09EventOpsSession.target(activityID: 0, open: nil) == nil)
    #expect(L09EventOpsSession.target(activityID: 89, open: 88) == 89)
}
