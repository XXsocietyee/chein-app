import CheinDesign
import Testing
@testable import L08Clubs

// club settings (12-26b): club-edit open settings and welcome note, dissolve blockers, club-apply photos.

@Test func openSwitchesShowOnlyWhatTheServerSent() {
    let both = L08OpenSettings(publicVisible: true, memberPost: false, switchesWritable: true)
    #expect(both.shownSwitches == [.publicVisible, .memberPost])
    // A value the server did not send is left out, never drawn as off.
    let one = L08OpenSettings(publicVisible: nil, memberPost: false, switchesWritable: true)
    #expect(one.shownSwitches == [.memberPost])
}

@Test func openSwitchesAreHiddenWhereTheOwnerCannotChangeThem() {
    // An admin, the US build or writes not approved: nothing is shown, not a dead switch.
    let locked = L08OpenSettings(publicVisible: true, memberPost: true, switchesWritable: false)
    #expect(locked.shownSwitches.isEmpty)
    #expect(L08OpenSettings().shownSwitches.isEmpty)
    #expect(!L08OpenSettings().showsNote)
}

@Test func aConfirmedSwitchChangesOnlyThatSwitch() {
    let read = L08OpenSettings(publicVisible: false, memberPost: true, switchesWritable: true, welcomeNote: "hi", noteWritable: true)
    let next = read.setting(.publicVisible, to: true)
    #expect(next.publicVisible == true)
    #expect(next.memberPost == true)
    #expect(next.welcomeNote == "hi")
    #expect(next.switchesWritable && next.noteWritable)
}

@Test func welcomeNoteCountsCodePointsAfterTrimming() {
    #expect(L08OpenSettings.noteFits(String(repeating: "欢", count: 200)))
    #expect(!L08OpenSettings.noteFits(String(repeating: "欢", count: 201)))
    #expect(L08OpenSettings.noteFits("  " + String(repeating: "a", count: 200) + "\n"))
}

@Test func clearingAWelcomeNoteIsTold() {
    let set = L08OpenSettings(welcomeNote: "欢迎", noteWritable: true)
    #expect(set.clears("   "))
    #expect(!set.clears("欢迎！"))
    // Nothing to clear when the club has no note.
    #expect(!L08OpenSettings(welcomeNote: nil, noteWritable: true).clears(""))
    #expect(!L08OpenSettings(welcomeNote: nil, noteWritable: true).noteChanged(""))
    #expect(set.noteChanged(""))
    #expect(!set.noteChanged(" 欢迎 "))
}

@Test func aSavedNoteEndsTheUnconfirmedState() {
    let pending = L08OpenSettings(welcomeNote: "旧", noteWritable: false, notePending: true)
    #expect(pending.showsNote)
    let saved = pending.note("")
    #expect(saved.welcomeNote == "")
    #expect(saved.shownNote == nil)
    #expect(!saved.notePending)
}

@Test func blockersLeadToTheWorkbench() {
    let settlement = L08DissolveBlocker.openSettlement(id: 1, amount: 120)
    // The server's row: {"id":42,"topicId":7,"depositStatus":2,"amount":50.00,"retryable":true}
    let deposit = L08DissolveBlocker.deposit(id: 42, status: 2, amount: 50, retryable: true, refunds: true)
    #expect(L08DissolveBlocker.handlePage == "club-workbench")
    #expect(deposit.refundInviteID == "42")
    #expect(settlement.refundInviteID == nil)
}

@Test func certPhotosStopAtNine() {
    #expect(L08CertRules.remaining(0) == 9)
    #expect(L08CertRules.remaining(7) == 2)
    #expect(L08CertRules.remaining(9) == 0)
    #expect(L08CertRules.remaining(12) == 0)
}

@Test func onlyUploadedCertPhotosAreSent() {
    // Photos still uploading or failed have no address and are left out; order is kept.
    #expect(L08CertRules.joined(["https://a/1.jpg", nil, " https://a/2.jpg ", ""]) == "https://a/1.jpg,https://a/2.jpg")
    #expect(L08CertRules.joined([]) == "")
    let many: [String?] = (1...12).map { (index: Int) -> String? in "u\(index)" }
    #expect(L08CertRules.joined(many).split(separator: ",").count == 9)
}

@Test func aDepositRowSaysWhatItIs() {
    let held = L08DissolveBlocker.deposit(id: 42, status: 2, amount: 50, retryable: true, refunds: true)
    #expect(held.title == CheinCopy(zh: "保证金 #42", en: "Deposit #42"))
    #expect(held.detail == CheinCopy(zh: "冻结中 · ¥50.00", en: "Held · ¥50.00"))
    #expect(held.refundTitle.zh == "重试退款")
    // Not retryable, or refunds closed in this build: no button.
    #expect(L08DissolveBlocker.deposit(id: 42, status: 2, amount: 50, retryable: false, refunds: true).refundInviteID == nil)
    #expect(L08DissolveBlocker.deposit(id: 42, status: 2, amount: 50, retryable: true, refunds: false).refundInviteID == nil)
    // An older refund without proof is only checked.
    let old = L08DissolveBlocker.deposit(id: 8, status: 4, amount: nil, retryable: true, refunds: true)
    #expect(old.refundTitle.zh == "核对退款结果")
    #expect(old.detail.zh == "退款结果待核对")
    #expect(L08DissolveBlocker.deposit(id: 8, status: 4, amount: nil, retryable: false, refunds: true).detail.zh == "联系平台核验")
    #expect(L08DissolveBlocker.deposit(id: 9, status: nil, amount: nil, retryable: false, refunds: true).detail.zh.isEmpty)
}

@Test func anAnswerIsNotARefund() {
    #expect(!L08DepositRefundState.paymentPending.isProgress)
    #expect(!L08DepositRefundState.deducted.isProgress)
    for state in L08DepositRefundState.allCases where state != .refunded {
        #expect(!state.words.zh.contains("成功"))
    }
}
