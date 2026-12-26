import Testing
import CheinDesign
import CheinRoute
@testable import L12Passes

// 12-26 all-in pass over the passes lane: session routing, toasts, live mapping, the owned pass without a sale,
// the scripted live states and refusals. The screens keep their state in SwiftUI `@State`; these tests drive the
// logic they call (`L12Session`, `L12Live`, `L12PassShopNotice`, `L12LiveSample`, `L12PassesFixtureData`).

private func allIn1226Record(state: String, kind: String = "activity", verified: Bool? = nil) -> L12LiveRecord {
    L12LiveRecord(id: "9001", sourceID: "42", isTopic: kind == "topic", name: "外滩夜行", state: state, kind: kind,
                  date: "12.27", address: "外滩源", verified: verified, voucher: false, cover: "https://x/c.jpg",
                  canCancel: false)
}

@MainActor @Suite(.serialized) struct L12AllIn1226Tests {
    /// Passes lane (every page): a row or button opens its page on the lane's stack with its state and params; back pops it.
    @Test func openPushesThePageWithStateAndParams() {
        let session = L12Session()
        session.open("participation-detail", params: ["id": "9001"])
        session.open("market-gift", state: "code", params: ["mode": "code"])
        #expect(session.path == [
            L12Destination(pageID: "participation-detail", state: "normal", params: ["id": "9001"]),
            L12Destination(pageID: "market-gift", state: "code", params: ["mode": "code"])
        ])
        #expect(session.lastLink == "market-gift")
        session.back()
        #expect(session.path.map(\.pageID) == ["participation-detail"])
        #expect(session.lastLink == "participation-detail")
    }

    /// market-library / market-pass: a theme opens topic-detail over the lane when a lane owns it, else on the stack.
    @Test func topicDetailOpensOutsideThePassesStackOnlyWhenOwned() {
        let session = L12Session()
        session.open("topic-detail", params: ["id": "t1"])
        let opened = L12Destination(pageID: "topic-detail", state: "normal", params: ["id": "t1"])
        if CheinRoute.canOpen("topic-detail") {
            #expect(session.topic == opened)
            #expect(session.path.isEmpty)
        } else {
            #expect(session.topic == nil)
            #expect(session.path == [opened])
        }
    }

    /// Pull to refresh on every page: a failed read says 刷新失败，请重试 in the page language, and each report counts once.
    @Test func reportShowsTheLineInThePageLanguage() {
        let session = L12Session()
        session.report(L12Copy.refreshFailed, lang: .en, haptic: .error)
        #expect(session.toast == L12Copy.refreshFailed.en)
        #expect(session.toastHaptic == .error)
        #expect(session.toastTick == 1)
        session.report(L12Copy.refreshFailed, lang: .zh, haptic: .error)
        #expect(session.toast == "刷新失败，请重试")
        #expect(session.toastTick == 2)
    }

    /// participation-detail 联系客服: where the phone cannot dial, the support number is copied and the page says so.
    @Test func supportCallThatCannotDialCopiesTheNumber() {
        let session = L12Session()
        session.supportCallFailed(lang: .zh)
        #expect(session.clipboard == L12Data.supportDial)
        #expect(session.toast == L12Copy.callUnavailable.zh)
        #expect(session.toastHaptic == .warning)
    }

    /// Share sheet: 复制链接 is offered only with a share base; without one it copies nothing and claims nothing.
    @Test func shareCopiesALinkOnlyWhenThereIsOne() throws {
        #expect(L12Data.shareActions.contains(where: { $0.copiesLink }) == CheinShareLink.isAvailable)
        let session = L12Session()
        let wechat = try #require(L12Data.shareActions.first(where: { $0.id == "wechat" }))
        session.share(wechat, lang: .zh)
        #expect(session.toast == L12Copy.sentWechat.zh)
        #expect(session.clipboard.isEmpty)
        if !CheinShareLink.isAvailable {
            let link = L12ShareAction(id: "link", title: L12Copy.copyLink, outcome: L12Copy.linkCopied, symbol: "link",
                                      copiesLink: true)
            let quiet = L12Session()
            quiet.share(link, lang: .zh)
            #expect(quiet.toast == nil)
            #expect(quiet.toastTick == 0)
            #expect(quiet.clipboard.isEmpty)
        }
    }

    /// participation-list / participation-detail: each server state gets its tab, its tone and its word; unknown stays neutral.
    @Test func liveRecordStateWordsTabsAndTones() {
        let upcoming = L12Live.record(allIn1226Record(state: "notStarted"))
        #expect(upcoming.tab == 1 && upcoming.tone == .accent && upcoming.status == L12Copy.notStarted)
        let ready = L12Live.record(allIn1226Record(state: "passReady"))
        #expect(ready.tab == 1 && ready.tone == .accent && ready.status.zh == "可使用")
        let ongoing = L12Live.record(allIn1226Record(state: "inProgress"))
        #expect(ongoing.tab == 2 && ongoing.tone == .success && ongoing.status == L12Copy.inProgress)
        let done = L12Live.record(allIn1226Record(state: "completed"))
        #expect(done.tab == 3 && done.tone == .neutral && done.status == L12Copy.completed)
        let refunded = L12Live.record(allIn1226Record(state: "refunded"))
        // u3-allin11: the order page's word for the same order (L13 退款成功), not a second one.
        #expect(refunded.tab == 0 && refunded.tone == .neutral && refunded.status.zh == "退款成功")
        let odd = L12Live.record(allIn1226Record(state: "somethingNew"))
        // u3-allin11: the order page's unknown word (L13 状态待确认), never a done word.
        #expect(odd.tab == 0 && odd.status.zh == "状态待确认" && !odd.status.en.isEmpty)
    }

    /// u3-allin11 orderwords: participation-list and participation-detail say the order page's word for every state
    /// (MP mycanyu and the order pages share `summarizeOrderState`); the finer words keep their tab.
    @Test func liveRecordWordsAreTheOrderWords() {
        let words: [(String, String, String, Int)] = [
            ("expired", "已过期", "Expired", 0),
            ("cancelled", "已取消", "Canceled", 0),
            ("activityCancelled", "活动已取消", "Event canceled", 0),
            ("refundReview", "退款审核中", "Under review", 0),
            ("refunding", "退款中", "Refunding", 0),
            ("manualRefund", "人工售后", "Human after-sales support", 0),
            ("nonRefundable", "不可退款", "Non-refundable", 0),
            ("passEnded", "已结束", "Ended", 3),
            ("playStarted", "进行中", "In progress", 2),
            ("pendingPayment", "待支付", "Awaiting payment", 0),
            ("unknown", "状态待确认", "Status pending", 0)
        ]
        for (code, zh, en, tab) in words {
            let row = L12Live.record(allIn1226Record(state: code))
            #expect(row.status.zh == zh)
            #expect(row.status.en == en)
            #expect(row.tab == tab)
        }
        let done: Set<String> = ["已完成", "退款成功", "已结束", "已取消", "已过期"]
        #expect(!done.contains(L12Live.record(allIn1226Record(state: "somethingNew")).status.zh))
    }

    /// participation-detail: the ticket line, the kind word and the opened source come from the live record, never a sample.
    @Test func liveRecordCarriesItsTicketKindAndSource() {
        #expect(L12Live.record(allIn1226Record(state: "notStarted", verified: true)).verify == L12Copy.redeemed)
        #expect(L12Live.record(allIn1226Record(state: "notStarted", verified: false)).verify == L12Copy.awaitingRedeem)
        #expect(L12Live.record(allIn1226Record(state: "notStarted", verified: nil)).verify == nil)
        #expect(L12Live.record(allIn1226Record(state: "notStarted", kind: "explore")).type == L12Copy.freeExplore)
        #expect(L12Live.record(allIn1226Record(state: "notStarted", kind: "topic")).type == L12Copy.orienteering)
        #expect(L12Live.record(allIn1226Record(state: "notStarted", kind: "activity")).type.zh == "活动")
        let mapped = L12Live.record(allIn1226Record(state: "inProgress"))
        #expect(mapped.activityID == "42")
        #expect(mapped.img == "https://x/c.jpg")
        #expect(mapped.name.en == "外滩夜行")
        #expect(mapped.stops.isEmpty)
    }

    /// participation-detail 定向成绩 (14th group): a record opens orient-score only when it names the theme and the
    /// activity of the score read; previews and tests register no score page, so no row is drawn there.
    @Test func scoreLinkNeedsBothIdsAndAScorePage() {
        #expect(allIn1226Record(state: "completed", kind: "topic").scoreParams == nil)
        let topicOnly = L12LiveRecord(id: "9003", sourceID: "93", isTopic: true, name: "街头寻味猎人", state: "completed",
                                      kind: "topic", date: "12.08", address: "", verified: nil, voucher: false, cover: "",
                                      canCancel: false, scoreTopicID: "93")
        #expect(topicOnly.scoreParams == nil)
        let both = L12LiveRecord(id: "9003", sourceID: "93", isTopic: true, name: "街头寻味猎人", state: "completed",
                                 kind: "topic", date: "12.08", address: "", verified: nil, voucher: false, cover: "",
                                 canCancel: false, scoreTopicID: "93", scoreActivityID: "0")
        #expect(both.scoreParams == ["topicId": "93", "activityId": "0"])
        if L12Live.data == nil {
            #expect(L12OrientScore.page(["topicId": "93", "activityId": "0"]) == nil)
        }
        #expect(L12OrientScore.page(["topicId": "93"]) == nil)
    }

    /// market-gift 查看 / 去玩 (14th group): the server's registration or theme id opens that page only as plain digits.
    @Test func claimIdsArePlainDigitsOnly() {
        #expect(L12Live.digits("4410") == "4410")
        #expect(L12Live.digits(" 42 ") == "42")
        #expect(L12Live.digits("0") == nil)
        #expect(L12Live.digits("-3") == nil)
        #expect(L12Live.digits("042") == nil)
        #expect(L12Live.digits("1.5") == nil)
        #expect(L12Live.digits("") == nil)
        #expect(L12Live.digits(nil) == nil)
        #expect(L12LiveClaim.claimedOpening(registrationID: "4410", topicID: nil) != .claimed)
    }

    /// market / market-pass: a live product without a cash price shows its points, with neither it shows no made-up price.
    @Test func liveProductPriceFallsBackToPointsThenNothing() {
        let pointsOnly = L12Live.product(L12LiveProduct(
            id: "p1", kind: "城市通票", city: "上海", name: "外滩", validity: "30 天", seats: "4 人", price: nil, points: 690,
            topics: ["A", "B"], topicIDs: ["t1", "t2"], canGift: false, giftOnly: false))
        #expect(pointsOnly.price == "690 积分")
        #expect(pointsOnly.pointsCopy?.en == "690 points")
        #expect(pointsOnly.seatsArePeople)
        #expect(pointsOnly.cover == 2)
        let bare = L12Live.product(L12LiveProduct(
            id: "p2", kind: "", city: "", name: "n", validity: "", seats: nil, price: nil, points: nil,
            topics: [], topicIDs: [], canGift: false, giftOnly: false))
        #expect(bare.price.isEmpty)
        #expect(bare.pointsCopy == nil)
        #expect(!bare.seatsArePeople)
        #expect(bare.cover == 1)
    }

    /// market-library: a live theme card opens topic-detail with its own id and its own cover.
    @Test func liveThemeOpensItsOwnTopic() {
        let theme = L12Live.theme(L12LiveTheme(id: "88", title: "苏州河", city: "上海", kind: 2, free: false, detail: "",
                                               tags: ["自由探索"], cover: "https://x/t.jpg"))
        #expect(theme.topicID == "88")
        #expect(theme.img == "https://x/t.jpg")
        #expect(theme.kind == 2 && !theme.free)
        #expect(theme.tags.map(\.zh) == ["自由探索"])
    }

    /// market-membership (Apple part): every refusal has its own title and one way on; open states show no notice.
    @Test func shopNoticeForEveryRefusal() {
        let purchase = L12PassShopNotice.of(.failed(.purchase))
        #expect(purchase?.title == L12PassShopCopy.purchaseFailed && purchase?.action == .retry)
        #expect(L12PassShopNotice.of(.failed(.otherAccount)) == L12PassShopNotice(title: L12PassShopCopy.otherAccount, action: .done))
        #expect(L12PassShopNotice.of(.failed(.nothingToRestore)) == L12PassShopNotice(title: L12PassShopCopy.nothingToRestore, action: .done))
        #expect(L12PassShopNotice.of(.failed(.restore)) == L12PassShopNotice(title: L12PassShopCopy.restoreFailed, action: .done))
        for phase: L12PassShop.Phase in [.closed, .ready, .buying, .owned] {
            #expect(L12PassShopNotice.of(phase) == nil)
        }
    }

    #if DEBUG
    /// 登录 on market / market-pass-order / participation pages: live asks the app's sign-in once and pushes no page.
    @Test func signInAsksTheAppOnceAndReadsNothing() {
        let fake = AllIn1226Fake()
        L12LiveSample.data = fake
        defer { L12LiveSample.data = nil }
        let session = L12Session()
        session.signIn()
        #expect(fake.calls == ["requestSignIn"])
        #expect(session.path.isEmpty)

        L12LiveSample.data = nil
        #expect(L12Live.data == nil)
        let preview = L12Session()
        preview.signIn()
        #expect(preview.path.map(\.pageID) == ["login"])
    }

    /// market-membership@owned: a pass bought elsewhere stays visible as active with no plans, no price, no sale.
    @Test func ownedPassIsShownButNotSold() async throws {
        L12LiveSample.use(pageID: "market-membership", state: "owned")
        defer { L12LiveSample.use(pageID: "market", state: "normal") }
        let data = try #require(L12Live.data)
        guard case .loaded(let owned) = await data.membership() else {
            Issue.record("the owned pass should load")
            return
        }
        #expect(owned.pageState == "active" && owned.active)
        #expect(owned.validTo == "2027.01.12")
        #expect(owned.plans.isEmpty)
        #expect(!owned.purchasesEnabled)
        #expect(!owned.soldThroughApple)
        #expect(data.passShop == nil)
        // The market's pass tile still leads the owner to it; nobody else gets a tile to buy one.
        #expect(L12PassTile.shows(live: true, owned: true, shop: data.passShop))
        #expect(!L12PassTile.shows(live: true, owned: false, shop: data.passShop))
        #expect(!L12PassTile.shows(live: true, owned: false, shop: L12PassShop.sample("apple-signed-out")))
        #expect(L12Live.passesSoldOnIOS == false)
    }

    /// participation-list@live / @live-empty / @live-error and participation-detail@live*: each picture gets its answer.
    @Test func scriptedParticipationStatesAnswerAsTheirPicture() async throws {
        defer { L12LiveSample.use(pageID: "market", state: "normal") }
        L12LiveSample.use(pageID: "participation-list", state: "live")
        var data = try #require(L12Live.data)
        #expect(data.isSignedIn)
        if case .loaded(let rows) = await data.participations() {
            #expect(rows.count == 4)
            #expect(Set(rows.map(\.tab)) == [0, 1, 2, 3])
        } else {
            Issue.record("live should list records")
        }
        L12LiveSample.use(pageID: "participation-list", state: "live-empty")
        data = try #require(L12Live.data)
        if case .empty = await data.participations() {} else { Issue.record("live-empty should be empty") }
        L12LiveSample.use(pageID: "participation-list", state: "live-error")
        data = try #require(L12Live.data)
        if case .failed = await data.participations() {} else { Issue.record("live-error should fail") }

        L12LiveSample.use(pageID: "participation-detail", state: "live")
        data = try #require(L12Live.data)
        if case .loaded(let upcoming) = await data.participation(id: L12LiveSample.recordID("live")) {
            #expect(upcoming.tab == 1 && upcoming.canCancel)
        } else {
            Issue.record("live detail should load 9001")
        }
        if case .loaded(let done) = await data.participation(id: L12LiveSample.recordID("live-completed")) {
            #expect(done.tab == 3 && !done.canCancel)
        } else {
            Issue.record("live-completed detail should load 9003")
        }
        if case .empty = await data.participation(id: "nope") {} else { Issue.record("an unknown id is a dead link") }

        L12LiveSample.use(pageID: "participation-list", state: "normal")
        #expect(L12LiveSample.data == nil)
    }

    /// market-gift (code and gift): a refusal keeps the server's Chinese sentence in both languages; without one, our own line.
    @Test func refusalKeepsTheServerSentence() async throws {
        let data = L12PassesFixtureData(try L12PassesFixtureDataTests.doc(.member))
        let code = await data.redeemCode("WRONG")
        #expect(code == .failed(reason: "测试数据：兑换码无效"))
        let gift = await data.claimGift(token: "WRONG")
        #expect(gift == .failed(reason: "测试数据：礼物链接无效"))
        // The page's rule (GiftScreen: L12Live.reason with the neutral lines): the Chinese sentence on the Chinese page only; English reads our own line.
        if case .failed(let reason?) = code {
            #expect(L12Live.reason(reason, fallback: L12Copy.codeRefused).text(.zh) == reason)
            #expect(L12Live.reason(reason, fallback: L12Copy.codeRefused).text(.en) == L12Copy.codeRefused.en)
        }
        if case .failed(let reason?) = gift {
            #expect(L12Live.reason(reason, fallback: L12Copy.giftRefused).text(.zh) == reason)
            #expect(L12Live.reason(reason, fallback: L12Copy.giftRefused).text(.en) == L12Copy.giftRefused.en)
        }
        // No reason: the page's own lines, one for a code and one for a gift.
        #expect(!L12Copy.codeInvalid.zh.isEmpty && !L12Copy.codeInvalid.en.isEmpty)
        #expect(!L12Copy.giftExpired.zh.isEmpty && !L12Copy.giftExpired.en.isEmpty)
        #expect(L12Copy.codeInvalid != L12Copy.giftExpired)
        // No sentence, or one the page may not show: a neutral line that names no cause (#1354).
        #expect(L12Live.reason(nil, fallback: L12Copy.codeRefused) == L12Copy.codeRefused)
        #expect(L12Live.reason("", fallback: L12Copy.giftRefused) == L12Copy.giftRefused)
        #expect(L12Live.reason("Invalid code", fallback: L12Copy.codeRefused).text(.zh) == L12Copy.codeRefused.zh)
        #expect(L12Live.reason("系统异常 error 500", fallback: L12Copy.giftRefused) == L12Copy.giftRefused)
    }
    #endif
}

#if DEBUG
/// Records every call the lane makes; answers nothing useful (`signIn` must not read).
@MainActor private final class AllIn1226Fake: L12PassesData {
    var calls: [String] = []
    let isSignedIn = false

    func requestSignIn() { calls.append("requestSignIn") }
    func market() async -> CheinLoad<L12LiveMarket> { calls.append("market"); return .empty }
    func passDetail(productID: String) async -> CheinLoad<L12LivePassDetail> { calls.append("passDetail"); return .empty }
    func passOrder(orderNo: String) async -> CheinLoad<L12LivePassOrder> { calls.append("passOrder"); return .empty }
    func membership() async -> CheinLoad<L12LiveMembership> { calls.append("membership"); return .empty }
    func library(kind: String) async -> CheinLoad<[L12LiveTheme]> { calls.append("library"); return .empty }
    func claimGift(token: String) async -> L12LiveClaim { calls.append("claimGift"); return .unknown }
    func redeemEnabled() async -> Bool { calls.append("redeemEnabled"); return false }
    func redeemCode(_ code: String) async -> L12LiveClaim { calls.append("redeemCode"); return .unknown }
    func participations() async -> CheinLoad<[L12LiveRecord]> { calls.append("participations"); return .empty }
    func participation(id: String) async -> CheinLoad<L12LiveRecord> { calls.append("participation"); return .empty }
}
#endif
