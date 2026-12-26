import Foundation
import Testing
import CheinDesign
import CheinRoute
@testable import L05Journey

// batch 28: journey-seats on live data. The page's own rules (which state it draws, one write per tap, which link
// params it reads, the hand-over form's checks, when a success line may show) are pinned here without a view.

private func lobby(_ edit: (inout L05SeatsContent) -> Void = { _ in }) -> L05SeatsLive {
    var content = L05SeatsContent(
        title: "外滩夜行", meName: "小周", showsParty: true, occupied: 2, seatCount: 4,
        circles: [L05SeatCircle(no: 1, kind: .me), L05SeatCircle(no: 2, kind: .open, tappable: true)],
        canInvite: true, openCount: 1,
        invited: [L05SeatInvited(id: "3003", no: 3, kind: .invited, expires: "12月25日 21:00", canCancel: true)],
        transferable: [4], canGoToStart: true
    )
    edit(&content)
    return .ready(content)
}

// MARK: The server's sentence

/// The Chinese page keeps the server's sentence, the English page shows its own line for a Chinese one.
@MainActor @Test func englishPagesNeverShowTheServersChinese() {
    let own = CheinCopy(zh: "转赠失败", en: "Couldn't transfer")
    let chinese = L05ServerLine.copy(" 该席位已被转赠 ", or: own)
    #expect(chinese.zh == "该席位已被转赠")
    #expect(chinese.en == "Couldn't transfer")
    let english = L05ServerLine.copy("Seat taken", or: own)
    #expect(english.zh == "Seat taken")
    #expect(english.en == "Seat taken")
    for empty in [nil, "", "  "] {
        #expect(L05ServerLine.copy(empty, or: own).zh == "转赠失败")
        #expect(L05ServerLine.copy(empty, or: own).en == "Couldn't transfer")
    }
    #expect(JourneySeatsLivePage.refusal("席位已满").zh == "席位已满")
    #expect(JourneySeatsLivePage.refusal("席位已满").en == "Not accepted")
}

// MARK: Params

@MainActor @Test func seatsReadOnlyAPlainRegistrationID() {
    #expect(L05SeatsAsk.params(["registrationId": "31", "token": "abc", "k": "s"]) == ["registrationId": "31"])
    #expect(L05SeatsAsk.params(["registrationId": "031"]).isEmpty)
    #expect(L05SeatsAsk.params(["registrationId": "3 1"]).isEmpty)
    #expect(L05SeatsAsk.params(["registrationId": "-4"]).isEmpty)
    #expect(L05SeatsAsk.registration(["registrationId": "31"]) == "31")
    #expect(L05SeatsAsk.registration([:]) == nil)
    #expect(L05SeatsAsk.registration(["registrationId": "0"]) == nil)
    #expect(L05SeatsAsk.page(registrationID: "31") == "journey-seats?registrationId=31")
    #expect(L05SeatsAsk.page(registrationID: "x31") == nil)
}

// MARK: States

@MainActor @Test func seatsDrawTheApprovedState() {
    #expect(JourneySeatsLivePage.htmlState(.loading) == "loading")
    #expect(JourneySeatsLivePage.htmlState(.missing) == "missing-param")
    #expect(JourneySeatsLivePage.htmlState(.signedOut) == "signed-out")
    #expect(JourneySeatsLivePage.htmlState(.denied(nil)) == "no-permission")
    #expect(JourneySeatsLivePage.htmlState(.failed) == "error")
    #expect(JourneySeatsLivePage.htmlState(.unavailable) == "error")
    #expect(JourneySeatsLivePage.closesInvite(.unavailable))
    #expect(!JourneySeatsLivePage.keepsContent(.unavailable))
    #expect(JourneySeatsLivePage.htmlState(lobby()) == "normal")
    #expect(JourneySeatsLivePage.htmlState(lobby { $0.showsParty = false }) == "solo")
    #expect(JourneySeatsLivePage.htmlState(lobby { $0.unconfirmed = true }) == "invite-unknown")
    #expect(JourneySeatsLivePage.htmlState(lobby { $0.actionError = "邀请失败" }) == "invite-fail")
}

@MainActor @Test func anUnclearInvitationSaysSoAndNeverClaimsSuccess() {
    let unclear = lobby { $0.unconfirmed = true }
    guard case .ready(let content) = unclear else { Issue.record("not ready"); return }
    #expect(JourneySeatsLivePage.note(content)?.zh == "结果还没确认，请稍后查询")
    // No link yet: nothing is shareable and no success haptic fires.
    #expect(!content.hasInviteLink)
    #expect(!JourneySeatsLivePage.inviteIssued(lobby { $0.writing = true }, unclear))
    #expect(JourneySeatsLivePage.actionRefused(lobby { $0.writing = true }, unclear))
}

@MainActor @Test func aSuccessOnlyFollowsTheServersLink() {
    let before = lobby { $0.writing = true }
    let after = lobby { $0.hasInviteLink = true }
    #expect(JourneySeatsLivePage.inviteIssued(before, after))
    #expect(!JourneySeatsLivePage.inviteIssued(after, after))
    #expect(!JourneySeatsLivePage.inviteIssued(.loading, after))
}

@MainActor @Test func aRefusalShowsTheServersWords() {
    guard case .ready(let content) = lobby({ $0.actionError = "席位已满" }) else { return }
    #expect(JourneySeatsLivePage.note(content)?.zh == "席位已满")
    #expect(JourneySeatsLivePage.note(L05SeatsContent()) == nil)
}

@MainActor @Test func aRefusalDoesNotStopTheNextInvitation() {
    func asks(_ edit: (inout L05SeatsContent) -> Void) -> Bool {
        guard case .ready(let content) = lobby(edit) else { return false }
        return JourneySeatsLivePage.asksForLink(content)
    }
    #expect(asks { _ in })
    // 撤销失败 or 邀请失败 on the page: + asks again.
    #expect(asks { $0.actionError = "撤销失败" })
    // A held link is shared, an unclear invitation only looked up (查询结果).
    #expect(!asks { $0.hasInviteLink = true })
    #expect(!asks { $0.unconfirmed = true })
}

@MainActor @Test func theInviteSheetNeverWaitsForNothing() {
    typealias Page = JourneySeatsLivePage
    // The friend took the seat: the link is used and no new one was asked for.
    #expect(Page.closesInvite(lobby()))
    #expect(Page.closesInvite(.signedOut))
    #expect(Page.closesInvite(.denied(nil)))
    #expect(Page.closesInvite(.missing))
    // A link on its way or held, a line to read, a read that failed: the sheet stays.
    #expect(!Page.closesInvite(lobby { $0.writing = true }))
    #expect(!Page.closesInvite(lobby { $0.hasInviteLink = true }))
    #expect(!Page.closesInvite(lobby { $0.unconfirmed = true }))
    #expect(!Page.closesInvite(lobby { $0.actionError = "邀请失败" }))
    #expect(!Page.closesInvite(.failed))
    #expect(!Page.closesInvite(.loading))
}

@MainActor @Test func aFailedRefreshKeepsTheLobby() {
    #expect(JourneySeatsLivePage.keepsContent(.failed))
    // A read on its way keeps it too (the next pull after a failed one).
    #expect(JourneySeatsLivePage.keepsContent(.loading))
    #expect(!JourneySeatsLivePage.keepsContent(.signedOut))
    #expect(!JourneySeatsLivePage.keepsContent(.missing))
    #expect(!JourneySeatsLivePage.keepsContent(.denied(nil)))
}

// MARK: One write per tap

@MainActor private final class ScriptedLobby: L05SeatsLobby {
    var l05Live: L05SeatsLive
    let l05SignInShown = false
    var l05InviteLink: String?
    let l05PlayPage: String? = nil
    private(set) var invites = 0
    private(set) var cancels: [String] = []

    init(_ live: L05SeatsLive) { l05Live = live }

    var l05Reads = 0
    func l05Load() {}
    func l05Refresh() async {}
    func l05ReloadOnShow() {}
    func l05Invite() { invites += 1 }
    func l05InviteShared() {}
    func l05Cancel(_ invitationID: String) { cancels.append(invitationID) }
    func l05Transfer(seat: Int, name: String, phone: String) async -> L05SeatTransferResult { .sent }
    func l05SignIn() {}
}

@MainActor @Test func aQuickSecondTapSendsNothing() {
    let scripted = ScriptedLobby(lobby())
    var gate = L05SeatWriteGate()
    let sent1 = L05SeatsTap.write(&gate, scripted) { $0.l05Invite() }
    #expect(sent1)
    let sent2 = L05SeatsTap.write(&gate, scripted) { $0.l05Invite() }
    #expect(!sent2)
    #expect(scripted.invites == 1)
    // On its way: no tap passes, whatever it is.
    scripted.l05Live = lobby { $0.writing = true }
    gate.observe(scripted.l05Live)
    let sent3 = L05SeatsTap.write(&gate, scripted) { $0.l05Cancel("3003") }
    #expect(!sent3)
    #expect(scripted.cancels.isEmpty)
    // The answer came (unclear): 查询结果 may ask again, once.
    scripted.l05Live = lobby { $0.unconfirmed = true }
    gate.observe(scripted.l05Live)
    let sent4 = L05SeatsTap.write(&gate, scripted) { $0.l05Invite() }
    #expect(sent4)
    let sent5 = L05SeatsTap.write(&gate, scripted) { $0.l05Invite() }
    #expect(!sent5)
    #expect(scripted.invites == 2)
}

@MainActor @Test func noWriteWithoutALobby() {
    var gate = L05SeatWriteGate()
    let sent6 = L05SeatsTap.write(&gate, nil) { $0.l05Invite() }
    #expect(!sent6)
    let failed = ScriptedLobby(.failed)
    let sent7 = L05SeatsTap.write(&gate, failed) { $0.l05Invite() }
    #expect(!sent7)
    #expect(failed.invites == 0)
}

// MARK: Hand-over form

@MainActor @Test func theHandOverFormChecksAsTheOldSheet() {
    #expect(L05SeatTransferForm.phone("13800001111") == "13800001111")
    #expect(L05SeatTransferForm.phone("+86 138-0000-1111") == "13800001111")
    #expect(L05SeatTransferForm.phone("0086 13800001111") == "13800001111")
    // What the field leaves of a pasted number: digits only, up to 0086 and eleven more.
    #expect(L05SeatTransferForm.phone("8613800001111") == "13800001111")
    #expect(L05SeatTransferForm.phone("008613800001111") == "13800001111")
    #expect(L05SeatTransferForm.phone("12800001111") == nil)
    #expect(L05SeatTransferForm.phone("1380000111") == nil)
    #expect(L05SeatTransferForm.nameOK("小北"))
    #expect(!L05SeatTransferForm.nameOK("   "))
    #expect(!L05SeatTransferForm.nameOK(String(repeating: "北", count: 21)))
}

// MARK: Labels

@MainActor @Test func seatLabelsAreTheOldScreensWords() {
    #expect(JourneySeatsLivePage.kindLabel(.invited).zh == "等待领取")
    #expect(JourneySeatsLivePage.kindLabel(.claimed).zh == "已领取")
    #expect(JourneySeatsLivePage.kindLabel(.verified).zh == "已核销")
    #expect(JourneySeatsLivePage.kindLabel(.open).zh == "空位")
}

// MARK: Ways in

@MainActor private final class ScriptedSeats: L05JourneySeatsData {
    let l05SeatsAccount: String? = "account.7"
    private(set) var opened: [String] = []

    func l05Lobby(registrationID: String) -> (any L05SeatsLobby)? {
        opened.append(registrationID)
        return ScriptedLobby(.loading)
    }
}

@MainActor @Test func seatsAreTheLivePageOnlyWithTheSeatsProvider() {
    CheinData.reset()
    #expect(L05Entry.resolve("journey-seats", hosted: true) == .missing("missing-param"))
    CheinData.register(L05JourneySeatsData.self, ScriptedSeats())
    #expect(L05Entry.resolve("journey-seats", hosted: true) == .local)
    // Settle keeps its own behaviour.
    #expect(L05Entry.resolve("journey-settle", hosted: true) == .missing("missing-param"))
    CheinData.reset()
}

@MainActor @Test func theRootPassesOnlyThePagesOwnKeys() {
    #expect(L05JourneyFlow.rootParams("journey-seats", ["registrationId": "31", "k": "s", "t": "x"]) == ["registrationId": "31"])
    #expect(L05JourneyFlow.rootParams("journey-seats", ["registrationId": "31x"]).isEmpty)
    #expect(L05JourneyFlow.rootParams("journey-landing", ["registrationId": "31"]).isEmpty)
    #expect(L05JourneyFlow.rootParams("journey-report", ["activityId": "9", "registrationId": "31"]) == ["activityId": "9", "registrationId": "31"])
}

@MainActor @Test func theReportOpensSeatsOnlyForARealRegistration() {
    #expect(JourneyReportLiveMapping.seatsPage(["activityId": "9", "registrationId": "31"], open: true) == "journey-seats?registrationId=31")
    #expect(JourneyReportLiveMapping.seatsPage(["activityId": "9", "registrationId": "31"], open: false) == nil)
    #expect(JourneyReportLiveMapping.seatsPage(["activityId": "9"], open: true) == nil)
    #expect(JourneyReportLiveMapping.seatsPage(["registrationId": "0"], open: true) == nil)
    // The registration never selects the run.
    #expect(JourneyReportAsk.from(["activityId": "9", "registrationId": "31"]) == JourneyReportAsk(activityID: "9"))
    #expect(JourneyReportAsk.from(["activityId": "9", "registrationId": "bad"]) == JourneyReportAsk(activityID: "9"))
}
