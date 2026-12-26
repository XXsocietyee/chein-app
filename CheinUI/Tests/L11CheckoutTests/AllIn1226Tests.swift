import SwiftUI
import Testing
import CheinDesign
import CheinRoute
@testable import L11Checkout

// 12-26: missing tests for existing behaviour of the L11 pages (activity-detail, official-detail, checkout,
// checkout-success, participant-pick, official-inbox / -mine / -organizer). Payment stays closed in 1.0.

/// A provider with only the required reads; it records every read it answers.
@MainActor private final class AllIn1226Data: L11CheckoutData {
    var isSignedIn = true
    var activityAnswer: L11LiveRead<L11LiveActivity> = .notFound
    private(set) var activityIDs: [String] = []

    func activity(id: String) async -> L11LiveRead<L11LiveActivity> { activityIDs.append(id); return activityAnswer }
    func officialEvent(id: String) async -> L11LiveRead<L11LiveOfficialEvent> { .notFound }
    func registration(activityID: String) -> AnyView? { nil }
}

private func allIn1226Activity(action: L11LiveAction = .signUp) -> L11LiveActivity {
    L11LiveActivity(id: "992031", name: "外滩夜行", coverURL: nil, stage: .open, statusText: nil, dateText: nil, category: nil,
                    place: nil, joined: nil, rating: nil, reviewCount: nil, about: nil, host: nil, hostIsShop: false,
                    tickets: [L11LiveTicket(id: "1", name: "单人票", price: 68, left: 3, when: nil, closed: false)],
                    action: action)
}

/// activity-detail / official-detail: a failed pull keeps what is shown; every real answer (gone, cancelled, gate) replaces it.
@MainActor @Test func allIn1226PullKeepsThePageOnlyWhenTheReadFailed() async {
    let data = AllIn1226Data()
    data.activityAnswer = .failed
    let failed = await data.activity(id: "992031")
    #expect(L11LiveDetailPage.pulled(failed) == nil)
    data.activityAnswer = .cancelled
    let cancelled = await data.activity(id: "992031")
    #expect(L11LiveDetailPage.pulled(cancelled)?.stateWord == "cancelled")
    data.activityAnswer = .clubOnly(message: "仅限俱乐部成员查看")
    let gate = await data.activity(id: "992031")
    #expect(L11LiveDetailPage.pulled(gate) == L11LivePhase<L11LiveActivity>.read(.clubOnly(message: "仅限俱乐部成员查看")))
    data.activityAnswer = .loaded(allIn1226Activity())
    let loaded = await data.activity(id: "992031")
    #expect(L11LiveDetailPage.pulled(loaded)?.stateWord == "normal")
    #expect(data.activityIDs == ["992031", "992031", "992031", "992031"])
    #expect(L11LiveDetailPage.pulled(L11LiveRead<L11LiveOfficialEvent>.notFound)?.stateWord == "empty")
    #expect(L11LiveDetailPage.pulled(L11LiveRead<L11LiveOfficialEvent>.failed) == nil)
}

/// activity-detail: 查看报名 opens ticket-wallet on this event's ticket; an unusable id opens it on its first card.
@Test func allIn1226ViewMyTicketFocusesThisEventInTheWallet() {
    #expect(L11LiveIDs.walletParams(event: "992031") == ["focusId": "activity-992031"])
    #expect(L11LiveIDs.walletParams(event: " 992031 ") == ["focusId": "activity-992031"])
    for bad in [nil, "", "0", "a1"] as [String?] {
        #expect(L11LiveIDs.walletParams(event: bad).isEmpty)
    }
}

/// activity-detail · host cancel: a Chinese server refusal is kept on the Chinese page; no reason, or English, shows our line.
@Test func allIn1226HostCancelRefusalKeepsTheServerSentence() {
    let server = "已有玩家完成核销，暂不能取消"
    let ours = (zh: "现在不能取消这场活动", en: "This event can’t be canceled now")
    #expect(L11LiveHostCancelWords.reason(server, .zh, zh: ours.zh, en: ours.en) == server)
    #expect(L11LiveHostCancelWords.reason("  \(server) \n", .zh, zh: ours.zh, en: ours.en) == server)
    #expect(L11LiveHostCancelWords.reason(nil, .zh, zh: ours.zh, en: ours.en) == ours.zh)
    #expect(L11LiveHostCancelWords.reason("   ", .zh, zh: ours.zh, en: ours.en) == ours.zh)
    #expect(L11LiveHostCancelWords.reason(server, .en, zh: ours.zh, en: ours.en) == ours.en)
}

/// activity-detail · host cancel: a free event names the sign-ups it cancels and no refund; a paid one names the refund.
@Test func allIn1226HostCancelConsequenceFollowsFreeOrPaid() {
    let free = L11LiveHostCancelWords.consequence(3, free: true, .zh)
    #expect(free.contains("3 人的报名"))
    #expect(!free.contains("退款"))
    let paid = L11LiveHostCancelWords.consequence(3, free: false, .zh)
    #expect(paid.contains("3 位已付款玩家"))
    #expect(paid.contains("退款"))
    let nobody = L11LiveHostCancelWords.consequence(0, free: false, .zh)
    #expect(nobody == L11LiveHostCancelWords.consequence(0, free: true, .zh))
    #expect(!nobody.contains("退款"))
}

/// activity-detail: a provider without the cancel service or a waitlist refuses (never "done") and offers no waitlist.
@MainActor @Test func allIn1226ProviderWithoutServicesRefusesHostCancel() async {
    let data = AllIn1226Data()
    let preview = await data.hostCancelPreview(activityID: "992031")
    #expect(preview == .refused(nil))
    let result = await data.cancelHostedActivity(activityID: "992031", reason: "场地临时封闭")
    #expect(result == .refused(nil))
    let place = await data.waitlist(for: allIn1226Activity())
    #expect(place == nil)
}

/// official-inbox / official-mine / official-organizer: never the live detail read, and the nav title is the catalog title.
@Test func allIn1226OfficialOpsPagesKeepTheirOwnTitle() {
    let ops = L11Checkout.pages.filter { L11Official.ids.contains($0.id) }
    #expect(ops.map(\.id) == ["official-inbox", "official-mine", "official-organizer"])
    for page in ops {
        #expect(!L11LiveDetailRoute.isLive(page.id))
        #expect(L11Official.title(page.id).zh == page.title)
    }
}

/// checkout: payment stays closed in 1.0. With a live provider registered no pay sheet opens, also after 不可退款 is confirmed.
@MainActor @Test func allIn1226CheckoutOpensNoPaySheetInTheLiveApp() {
    CheinData.reset()
    let preview = L11Store()
    preview.applyCheckout("normal")
    preview.consent = true
    preview.beginPay(lang: .zh)
    #expect(preview.sheet == .pay)

    CheinData.register(L11CheckoutData.self, AllIn1226Data())
    defer { CheinData.reset() }
    let live = L11Store()
    live.applyCheckout("normal")
    live.consent = true
    live.beginPay(lang: .zh)
    #expect(live.sheet == nil)
    #expect(!live.payBusy)
    live.applyCheckout("nonrefundable")
    live.consent = true
    live.beginPay(lang: .zh)
    #expect(live.dialog?.id == "nonrefundable")
    live.confirmNonrefundable()
    #expect(live.dialog == nil)
    #expect(live.sheet == nil)
    #expect(!live.payBusy)
}

/// activity-detail / checkout: a link with an unknown event, ticket, count or a topic opens missing-param; 支付 then does nothing.
@MainActor @Test func allIn1226BadLinksOpenMissingParam() {
    let detail = L11Store()
    detail.bootstrap(pageID: "activity-detail", state: "normal", params: ["id": "a9"])
    #expect(detail.activityState == "missing-param")
    let bad: [[String: String]] = [["topic": "5"], ["aid": "a9"], ["tid": "vip"], ["qty": "0"], ["qty": "6"], ["qty": "x"]]
    for params in bad {
        let store = L11Store()
        store.bootstrap(pageID: "checkout", state: "normal", params: params)
        #expect(store.checkoutState == "missing-param")
        let ticks = store.hapticTick
        store.beginPay(lang: .zh)
        #expect(store.sheet == nil)
        #expect(store.toastText == nil)
        #expect(store.hapticTick == ticks)
    }
    let good = L11Store()
    good.bootstrap(pageID: "checkout", state: "normal", params: ["aid": "a1", "tid": "duo", "qty": "2"])
    #expect(good.checkoutState == "normal")
    #expect(good.tid == "duo")
    #expect(good.qty == 2)
}

/// checkout · free: a second tap on 报名 while the sign-up runs starts nothing; 取消 stops it and says so.
@MainActor @Test func allIn1226FreeSignUpIgnoresASecondTap() {
    let store = L11Store()
    store.bootstrap(pageID: "checkout", state: "free")
    store.consent = true
    store.beginPay(lang: .zh)
    #expect(store.payBusy)
    #expect(store.sheet == .result)
    #expect(store.payPhase == .loading)
    // The run has moved on; a restarted run would put the result back to loading.
    store.payPhase = .ok
    store.beginPay(lang: .zh)
    #expect(store.payPhase == .ok)
    #expect(store.sheet == .result)
    store.cancelPayment(lang: .zh)
    #expect(!store.payBusy)
    #expect(store.sheet == nil)
    #expect(store.toastText == "您已取消支付")
    #expect(store.path.isEmpty)
}

/// activity-detail: a ticket tap in a closed state keeps the choice and says why; a full event asks for the waitlist.
@MainActor @Test func allIn1226ClosedEventRefusesATicketWithItsReason() throws {
    let refusals = [("joined", "您已报名该活动"), ("ended", "活动已结束"), ("cancelled", "活动已取消")]
    for (state, line) in refusals {
        let store = L11Store()
        store.applyActivity(state)
        let duo = try #require(store.activity.tickets.first { $0.id == "duo" })
        store.pickActivityTicket(duo, lang: .zh)
        #expect(store.selectedTicket == "std")
        #expect(store.toastText == line)
    }
    let store = L11Store()
    store.applyActivity("normal")
    let early = try #require(store.activity.tickets.first { $0.id == "early" })
    store.pickActivityTicket(early, lang: .zh)
    #expect(store.toastText == "该场次已过")
    #expect(store.selectedTicket == "std")
    let duo = try #require(store.activity.tickets.first { $0.id == "duo" })
    store.pickActivityTicket(duo, lang: .zh)
    #expect(store.selectedTicket == "duo")

    let full = L11Store()
    full.applyActivity("sold-out")
    let std = try #require(full.activity.tickets.first { $0.id == "std" })
    full.pickActivityTicket(std, lang: .zh)
    #expect(full.dialog?.id == "ticketFull")
    #expect(full.pendingTicket == "std")
    #expect(full.path.isEmpty)
}

/// activity-detail: 报名 opens checkout on the chosen ticket; without a ticket it opens nothing; 加入候补 opens checkout · sold-out.
@MainActor @Test func allIn1226SignUpOpensCheckoutOnTheChosenTicket() throws {
    let none = L11Store()
    none.applyActivity("normal")
    none.selectedTicket = ""
    none.openCheckoutFromActivity(lang: .zh)
    #expect(none.path.isEmpty)
    #expect(none.ticketAttention)
    #expect(none.toastText == "请先选择票种")

    let chosen = L11Store()
    chosen.bootstrap(pageID: "activity-detail", state: "normal", params: ["id": "a3"])
    chosen.openCheckoutFromActivity(lang: .zh)
    #expect(chosen.path == [L11Dest("checkout")])
    #expect(chosen.aid == "a3")
    #expect(chosen.tid == "std")
    #expect(chosen.checkoutState == "normal")

    let full = L11Store()
    full.applyActivity("sold-out")
    let duo = try #require(full.activity.tickets.first { $0.id == "duo" })
    full.pickActivityTicket(duo, lang: .zh)
    full.joinWaitlistFromActivity()
    #expect(full.dialog == nil)
    #expect(full.path == [L11Dest("checkout", state: "sold-out")])
    #expect(full.tid == "duo")
    #expect(full.checkoutState == "sold-out")
}

/// participant-pick: 确认 with too few people stays and names the gap; a pick over the need is refused; enough goes back.
@MainActor @Test func allIn1226ParticipantPickConfirmsOnlyAFullChoice() {
    let store = L11Store()
    store.applyCheckout("normal")
    store.tid = "duo"
    #expect(store.need == 2)
    store.go("participant-pick")
    store.confirmParticipantPage(lang: .zh)
    #expect(store.toastText == "还差 1 位参与人")
    #expect(store.path == [L11Dest("participant-pick")])
    store.toggleParticipant("p2", lang: .zh)
    #expect(store.picked == ["p1", "p2"])
    store.toggleParticipant("p3", lang: .zh)
    #expect(store.picked == ["p1", "p2"])
    #expect(store.toastText == "本单最多选择 2 位参与人")
    store.confirmParticipantPage(lang: .zh)
    #expect(store.path.isEmpty)
}

/// activity-detail · owner: 确认取消 without a reason asks for one; with a reason it asks to confirm; 知道了 shows cancelled.
@MainActor @Test func allIn1226OwnerCancelNeedsAReasonAndAConfirm() {
    let store = L11Store()
    store.applyActivity("owner")
    store.cancelReason = "   "
    store.submitOwnerCancel(lang: .zh)
    #expect(store.dialog == nil)
    #expect(store.toastText == "请填写取消原因")
    store.cancelReason = "场地临时封闭"
    store.submitOwnerCancel(lang: .zh)
    #expect(store.dialog?.id == "ownerConfirm")
    store.finishOwnerCancel()
    #expect(store.dialog == nil)
    #expect(store.activityState == "cancelled")
}

// MARK: ui-3 all-in 5 officialplayer

/// QA-508: after the cancel of a free event the host reads how many sign-ups were cancelled, never the server's refund
/// line; a paid event keeps the server's line.
@Test func allIn5HostCancelDoneLineFollowsFreeOrPaid() {
    let serverFree = "活动已取消(无可自动退款的已付款报名)"
    #expect(L11LiveHostCancelWords.done(serverFree, free: true, count: 1, .zh) == "活动已取消，1 人的报名已取消")
    #expect(L11LiveHostCancelWords.done(serverFree, free: true, count: 4, .zh) == "活动已取消，4 人的报名已取消")
    #expect(!L11LiveHostCancelWords.done(serverFree, free: true, count: 0, .zh).contains("退款"))
    let serverPaid = "活动已取消,已为 2 笔订单全额退款(原路退回,预计1-3个工作日)"
    #expect(L11LiveHostCancelWords.done(serverPaid, free: false, count: 2, .zh) == serverPaid)
    #expect(L11LiveHostCancelWords.done(serverPaid, free: false, count: 2, .en).hasPrefix("Refunds go back"))
}

/// official-detail: each task says what its tap does, as the approved page words it.
@Test func allIn5OfficialTaskWords() {
    func word(_ kind: L11LiveMission.Kind, done: Bool? = nil) -> String? {
        L11LiveOfficialBody.taskWord(L11LiveMission(id: "m", title: "任务", detail: nil, done: done, kind: kind))?.zh
    }
    #expect(word(.arrival(code: "m1")) == "去验证")
    #expect(word(.theme(topicID: "7")) == "自动同步")
    #expect(word(.automatic) == "自动同步")
    #expect(word(.unsupported) == "暂不支持")
    #expect(word(.plain) == nil)
    #expect(word(.arrival(code: "m1"), done: true) == "已验证")
}

/// official-detail: the dock words of a signed-up player's next step.
@Test func allIn5OfficialNextTitles() {
    #expect(L11LiveDetailPage.nextTitle(.roam(light: false)).zh == "去漫游 · 验证到达")
    #expect(L11LiveDetailPage.nextTitle(.roam(light: true)).zh == "去点亮 · 点亮城市")
    #expect(L11LiveDetailPage.nextTitle(.theme(topicID: "7")).zh == "完成绑定主题后自动同步")
}

/// A provider without the official services sends nothing and claims nothing: no attendance, writes not confirmed.
@MainActor @Test func allIn5ProviderWithoutOfficialServicesClaimsNothing() async {
    let data = AllIn1226Data()
    #expect(await data.officialAttendance(eventID: "81") == .absent)
    #expect(await data.claimCheckInCode(eventID: "81") == .unconfirmed)
    #expect(await data.rotateCheckInCode(eventID: "81") == .unconfirmed)
}

// allin13 eventops: the server's publish-check lines on the English page.

@Test func allin13PublishCheckLinesReadInEnglish() {
    #expect(L11OrganizerCheckWords.english("参与型活动至少需要一项任务") == "A participation event needs at least one task")
    #expect(L11OrganizerCheckWords.english("任务 M1 缺少绑定") == "Task M1 has no binding")
    #expect(L11OrganizerCheckWords.english("引用主题不可用：42") == "Referenced theme unavailable: 42")
    #expect(L11OrganizerCheckWords.english("关键履约缺口：GUIDE / NODE#7") == "Key fulfillment gap: GUIDE / NODE#7")
}

@Test func allin13UnknownCheckLineNeverStaysChinese() {
    let shown = L11OrganizerCheckWords.english("一条新的检查项")
    #expect(!L11OrganizerCheckWords.hasChinese(shown))
    // A code or id with Chinese inside is not passed through as English.
    #expect(!L11OrganizerCheckWords.hasChinese(L11OrganizerCheckWords.english("任务 一号 缺少绑定")))
}

@Test func allin13CheckLinesJoinPerLanguage() {
    let lines = ["存在空绑定", "未知承接策略"]
    #expect(L11OrganizerCheckWords.joined(lines, english: false) == "存在空绑定、未知承接策略")
    #expect(L11OrganizerCheckWords.joined(lines, english: true) == "There is an empty binding; Unknown fulfillment policy")
}
