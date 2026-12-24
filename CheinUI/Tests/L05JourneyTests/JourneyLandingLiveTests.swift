import Foundation
import Testing
import CheinDesign
import CheinRoute
@testable import L05Journey

// batch 28: journey-landing on live data. A scripted landing plays the server's answers; the page's own rules
// (which state it draws, one claim per tap, a re-read after an unclear answer, the hand-over slot) are pinned here.

@MainActor private final class ScriptedLanding: L05InviteLanding {
    var l05Live: L05LandingLive
    var l05SignInShown = false
    private(set) var loads = 0
    private(set) var claims = 0
    private(set) var signIns = 0
    private(set) var modes: [String] = []

    init(_ live: L05LandingLive) { l05Live = live }

    func l05Load() { loads += 1 }
    func l05SelectMode(_ key: String) { modes.append(key) }
    func l05Claim() { claims += 1 }
    func l05SignIn() { signIns += 1 }
}

@MainActor private final class ScriptedInvite: L05JourneyInviteData {
    private var slot = L05HandOver<ScriptedLanding>()
    var owner = "account.7"
    private(set) var l05HandOvers = 0

    func hand(_ landing: ScriptedLanding, owner: String? = nil) {
        slot.put(landing, owner: owner ?? self.owner)
        l05HandOvers += 1
    }

    func signOut() { slot.clear() }

    func l05TakeLanding() -> (any L05InviteLanding)? { slot.take(owner: owner) }
}

private func seat(_ edit: (inout L05LandingContent) -> Void = { _ in }) -> L05LandingLive {
    var content = L05LandingContent(kind: .seat, inviterName: "小周", title: "外滩夜行", primary: .claimSeat,
                                    activityID: "9", topicID: "4")
    edit(&content)
    return .ready(content)
}

private func gift(_ edit: (inout L05LandingContent) -> Void = { _ in }) -> L05LandingLive {
    var content = L05LandingContent(kind: .gift, title: "外滩夜行", facts: [.claimBy("12月24日 21:00")], primary: .claimGift)
    edit(&content)
    return .ready(content)
}

// MARK: Entry

@MainActor @Test func landingIsTheLivePageOnlyWithTheInviteProvider() {
    CheinData.reset()
    #expect(L05Entry.resolve("journey-landing", hosted: true) == .missing("missing-param"))
    CheinData.register(L05JourneyInviteData.self, ScriptedInvite())
    #expect(L05Entry.resolve("journey-landing", hosted: true) == .local)
    // Seats and settle keep their old behaviour in this batch.
    #expect(L05Entry.resolve("journey-seats", hosted: true) == .missing("missing-param"))
    #expect(L05Entry.resolve("journey-settle", hosted: true) == .missing("missing-param"))
    CheinData.reset()
}

// MARK: Every landing state

@Test func everyLiveLandingStateHasItsPlace() {
    let cases: [(L05LandingLive, String)] = [
        (.loading, "loading"),
        (.missing, "missing-param"),
        (.failed, "error"),
        (.expired, "expired"),
        (.giftClaimed, "gift-claimed"),
        (.closed("邀请已撤回"), "closed"),
        (seat(), "normal"),
        (seat { $0.signedIn = false }, "signed-out"),
        (gift(), "gift"),
        (gift { $0.signedIn = false }, "gift-signed-out"),
        (seat { $0.busy = true }, "normal"),
        (seat { $0.primary = .checkResult; $0.unconfirmed = true; $0.actionError = "结果还没确认，请稍后查询" }, "pending"),
        (seat { $0.primary = nil; $0.actionError = "不能领取自己的邀请" }, "claim-fail"),
        (seat { $0.primary = nil; $0.actionError = "席位已领完" }, "claim-fail"),
        (seat { $0.claimed = true; $0.seatNo = "2"; $0.facts = [.seat("2")]; $0.primary = .enterRun }, "claimed")
    ]
    for (live, state) in cases {
        #expect(JourneyLandingLivePage.htmlState(live) == state)
        // Every state the page draws is one the approved page declares.
        #expect(L05Journey.pages.first { $0.id == "journey-landing" }?.states.contains(state) == true)
    }
    // Signed out, a referral (去看看 only) still shows its content; a claim waits for sign-in.
    let referral = L05LandingLive.ready(L05LandingContent(kind: .referral, primary: .view,
                                                          target: L05LandingTarget(isActivity: true, id: "9"), signedIn: false))
    #expect(JourneyLandingLivePage.drawsContent(referral))
    #expect(!JourneyLandingLivePage.drawsContent(seat { $0.signedIn = false }))
    #expect(!JourneyLandingLivePage.drawsContent(.loading))
}

@Test func headlineShowsOnlyWhatTheServerSent() {
    #expect(JourneyLandingLivePage.headline(L05LandingContent(kind: .referral)).zh == "朋友邀请你同行")
    #expect(JourneyLandingLivePage.headline(L05LandingContent(kind: .seat, inviterName: "小周")).zh == "小周邀请你同行")
    #expect(JourneyLandingLivePage.headline(L05LandingContent(kind: .seat, inviterName: "  ")).zh == "朋友邀请你同行")
    #expect(JourneyLandingLivePage.headline(L05LandingContent(kind: .gift)).zh == "朋友送你一张票")
    #expect(JourneyLandingLivePage.headline(L05LandingContent(kind: .seat, claimed: true)).zh == "已领取同行席位")
    #expect(JourneyLandingLivePage.headline(L05LandingContent(kind: .gift, claimed: true)).zh == "礼物已领取")
    // No sample name or seat count of the picture page reaches the live copy.
    for kind in [L05LandingKind.referral, .gift, .seat] {
        #expect(!JourneyLandingLivePage.headline(L05LandingContent(kind: kind)).zh.contains("阿柚"))
    }
    #expect(JourneyLandingLivePage.factValue(.seat("3")).zh == "第 3 席 · 已领取")
}

// MARK: Buttons that open a page

@Test func navigatingButtonsOpenOnlyWithRealIds() {
    let content = L05LandingContent(kind: .seat, target: L05LandingTarget(isActivity: false, id: "4"), activityID: "9", topicID: "4")
    #expect(JourneyLandingLivePage.destination(.enterRun, content) == "play-session?activityId=9&topicId=4")
    #expect(JourneyLandingLivePage.destination(.view, content) == "topic-detail?id=4")
    #expect(JourneyLandingLivePage.destination(.buyOwn, content) == "activity-detail?id=9")
    // No id, or an id that is not plain digits: no page at all.
    let bare = L05LandingContent(kind: .seat, target: L05LandingTarget(isActivity: true, id: "09"), activityID: nil, topicID: "4 OR 1")
    #expect(JourneyLandingLivePage.destination(.enterRun, bare) == nil)
    #expect(JourneyLandingLivePage.destination(.view, bare) == nil)
    #expect(JourneyLandingLivePage.destination(.buyOwn, bare) == nil)
    // Claims never navigate.
    #expect(JourneyLandingLivePage.destination(.claimSeat, content) == nil)
}

// MARK: Claim: the player's tap, once

@MainActor @Test func aSecondTapClaimsNothingTwice() {
    let landing = ScriptedLanding(seat())
    var gate = L05ClaimGate()
    #expect(L05LandingTap.claim(&gate, landing))
    // The second tap comes before the adapter marked the claim busy: nothing new is sent.
    #expect(!L05LandingTap.claim(&gate, landing))
    #expect(landing.claims == 1)
    // While the claim is on its way the button takes no tap.
    landing.l05Live = seat { $0.busy = true }
    gate.observe(landing.l05Live)
    #expect(!L05LandingTap.claim(&gate, landing))
    // Confirmed: no further claim.
    landing.l05Live = seat { $0.claimed = true; $0.seatNo = "2"; $0.primary = .enterRun }
    gate.observe(landing.l05Live)
    #expect(!L05LandingTap.claim(&gate, landing))
    #expect(landing.claims == 1)
    #expect(JourneyLandingLivePage.claimLanded(seat { $0.busy = true }, landing.l05Live))
}

@MainActor @Test func anUnknownAnswerIsReadAgainBeforeANewTry() {
    let landing = ScriptedLanding(seat())
    var gate = L05ClaimGate()
    #expect(L05LandingTap.claim(&gate, landing))
    landing.l05Live = seat { $0.busy = true }
    gate.observe(landing.l05Live)
    // No clear answer: the button becomes 查询领取结果, no success is shown.
    let unclear = seat { $0.primary = .checkResult; $0.unconfirmed = true; $0.actionError = "结果还没确认，请稍后查询" }
    landing.l05Live = unclear
    gate.observe(unclear)
    #expect(JourneyLandingLivePage.htmlState(unclear) == "pending")
    #expect(!JourneyLandingLivePage.claimLanded(seat { $0.busy = true }, unclear))
    // The tap reads the same claim again (the adapter resends the kept request), once.
    #expect(L05LandingTap.claim(&gate, landing))
    #expect(!L05LandingTap.claim(&gate, landing))
    #expect(landing.claims == 2)
    // The same unclear answer twice in a row still offers the re-read.
    landing.l05Live = seat { $0.primary = .checkResult; $0.unconfirmed = true; $0.busy = true }
    gate.observe(landing.l05Live)
    landing.l05Live = unclear
    gate.observe(unclear)
    #expect(L05LandingTap.claim(&gate, landing))
    #expect(landing.claims == 3)
}

@MainActor @Test func noClaimWithoutAClaimButton() {
    var gate = L05ClaimGate()
    for live in [L05LandingLive.loading, .missing, .failed, .expired, .giftClaimed, .closed("x"),
                 .ready(L05LandingContent(kind: .referral, primary: .view)),
                 seat { $0.primary = nil; $0.actionError = "领取失败" }] {
        let landing = ScriptedLanding(live)
        #expect(!L05LandingTap.claim(&gate, landing))
        #expect(landing.claims == 0)
    }
    #expect(!L05LandingTap.claim(&gate, nil))
}

@Test func aRefusalWarnsOnce() {
    let refused = seat { $0.primary = nil; $0.actionError = "领取失败" }
    #expect(JourneyLandingLivePage.claimRefused(seat { $0.busy = true }, refused))
    #expect(!JourneyLandingLivePage.claimRefused(refused, refused))
    #expect(!JourneyLandingLivePage.claimRefused(.loading, refused))
}

// MARK: Hand-over slot

@Test func handOverIsEmptyAfterUse() {
    var slot = L05HandOver<String>()
    #expect(slot.isEmpty)
    slot.put("v1", owner: "account.7")
    #expect(slot.holds(owner: "account.7"))
    #expect(slot.take(owner: "account.7") == "v1")
    #expect(slot.isEmpty)
    #expect(slot.take(owner: "account.7") == nil)
}

@Test func handOverIsEmptyAfterSignOut() {
    var slot = L05HandOver<String>()
    slot.put("v1", owner: "account.7")
    slot.clear()
    #expect(slot.isEmpty)
    #expect(slot.take(owner: "account.7") == nil)
    // Signed out the owner is the guest key: what an account left behind is not handed to the guest.
    slot.put("v2", owner: "account.7")
    #expect(slot.take(owner: "guest") == nil)
    #expect(slot.isEmpty)
}

@Test func handOverIsNotGivenToAnotherAccount() {
    var slot = L05HandOver<String>()
    slot.put("v1", owner: "account.7")
    #expect(!slot.holds(owner: "account.8"))
    #expect(slot.take(owner: "account.8") == nil)
    // The other account's attempt empties it: the first account does not get it back later.
    #expect(slot.take(owner: "account.7") == nil)
    // A newer link replaces an older one.
    slot.put("old", owner: "account.7")
    slot.put("new", owner: "account.7")
    #expect(slot.take(owner: "account.7") == "new")
}

@Test func handOverPassesFromAGuestOnlyToTheAccountThatSignsIn() {
    var slot = L05HandOver<String>()
    slot.put("v1", owner: "guest")
    slot.pass(from: "guest", to: "account.7")
    #expect(slot.take(owner: "account.7") == "v1")
    // Held for an account: passing from the guest key drops it instead.
    slot.put("v2", owner: "account.7")
    slot.pass(from: "guest", to: "account.8")
    #expect(slot.isEmpty)
    #expect(slot.take(owner: "account.8") == nil)
}

@MainActor @Test func scriptedProviderHandsEachLinkOverOnce() {
    let invite = ScriptedInvite()
    #expect(invite.l05TakeLanding() == nil)
    invite.hand(ScriptedLanding(seat()))
    #expect(invite.l05HandOvers == 1)
    #expect(invite.l05TakeLanding() != nil)
    #expect(invite.l05TakeLanding() == nil)
    invite.hand(ScriptedLanding(gift()))
    invite.signOut()
    #expect(invite.l05TakeLanding() == nil)
    invite.hand(ScriptedLanding(gift()), owner: "account.8")
    #expect(invite.l05TakeLanding() == nil)
}

// MARK: Picture state

#if DEBUG
@MainActor @Test func liveLandingPictureStateIsListed() {
    #expect(L05LiveSample.pages.contains("journey-landing"))
    #expect(L05Journey.pages.first { $0.id == "journey-landing" }?.states.contains("live") == true)
    CheinData.reset()
    #expect(L05LiveSample.start(pageID: "journey-landing", state: "live") == "normal")
    let invite = CheinData.resolve(L05JourneyInviteData.self)
    #expect(invite != nil)
    // The scripted link is handed over once, like a real one.
    #expect(invite?.l05TakeLanding() != nil)
    #expect(invite?.l05TakeLanding() == nil)
    CheinData.reset()
}
#endif

// MARK: journey-ways-in-1224: after a seat claim

// The claimed guest holds a companion seat; the lobby (journey-seats) is the buyer's (席位管理仅购票人可看) and the
// claim answer names only the seat number. So the main button after the claim keeps the old screen's way: 进入本局
// opens the play of the link's activity or topic, never the lobby, and carries no code.
@Test func claimedSeatLeadsToThePlayNotTheLobby() {
    let claimed = L05LandingContent(kind: .seat, primary: .enterRun, claimed: true, seatNo: "2", activityID: "9", topicID: nil)
    let page = JourneyLandingLivePage.destination(.enterRun, claimed)
    #expect(page == "play-session?activityId=9")
    #expect(page?.contains("journey-seats") == false)
    #expect(page?.contains("registrationId") == false)
    #expect(page?.contains("inviteCode") == false)
    #expect(JourneyLandingLivePage.primaryTitle(.enterRun, kind: .seat).zh == "进入本局")
    // Letters in an id: no page.
    let lettered = L05LandingContent(kind: .seat, primary: .enterRun, claimed: true, activityID: "9a", topicID: "x4")
    #expect(JourneyLandingLivePage.destination(.enterRun, lettered) == nil)
}
