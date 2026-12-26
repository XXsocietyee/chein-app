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

@Test func eachBlockerLeadsToItsOwnPage() {
    let settlement = L08DissolveBlocker(id: "s-1", title: "分润", detail: "", settlement: true)
    let deposit = L08DissolveBlocker(id: "d-1", title: "保证金", detail: "", settlement: false, refundInviteID: "42")
    #expect(settlement.handlePage(settlementOpens: true) == "club-settlement")
    #expect(settlement.handlePage(settlementOpens: false) == "club-workbench")
    #expect(deposit.handlePage(settlementOpens: true) == "club-workbench")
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
