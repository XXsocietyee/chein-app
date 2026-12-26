import CheinDesign
import CheinRoute
import Foundation
import SwiftUI
import Testing
@testable import L17Topics

/// 我的项目 · 取消主题并退款 (12-26c): the server's count first, a red confirmation that names the theme and the count, a
/// kept intent used again, an honest result. And the place's time on a row that carries its zone.
@MainActor @Suite struct ProjectCancelTests {
    @Test func picksNameTheirStepAndLane() {
        #expect(L17ProjCancel.step("live-topic-cancel-live-topic-301")?.step == .ask)
        #expect(L17ProjCancel.step("live-topic-cancel-live-topic-301")?.laneID == "live-topic-301")
        #expect(L17ProjCancel.step("confirm-topic-cancel-live-topic-301")?.step == .send)
        #expect(L17ProjCancel.step("lookup-topic-cancel-live-topic-301")?.step == .send)
        #expect(L17ProjCancel.step("confirm-cancel-live-topic-301") == nil)
    }

    @Test func theConfirmationNamesTheThemeAndTheCountAndIsRed() {
        let dialog: L17Dialog = L17ProjCancelWords.confirmation(title: L17Copy("老城厢年份线索", "Old Town Years"), count: 3, resumed: false,
                                                              laneID: "live-topic-301")
        #expect(dialog.title.zh == "取消「老城厢年份线索」并退款？")
        #expect(dialog.message.zh.contains("将给 3 位已付款玩家全额退款，不可撤销"))
        #expect(dialog.message.en.hasPrefix("3 paid players will be fully refunded. This can't be undone."))
        #expect(dialog.destructive)
        #expect(dialog.confirmID == "confirm-topic-cancel-live-topic-301")
    }

    @Test func aKeptIntentSaysTheEarlierCancellationIsLookedUp() {
        let dialog: L17Dialog = L17ProjCancelWords.confirmation(title: L17Copy("A", "A"), count: 2, resumed: true, laneID: "live-topic-1")
        #expect(dialog.message.zh.hasPrefix("将查回上次取消结果，不取消新一轮。"))
        #expect(dialog.message.en.hasPrefix("The earlier cancellation will be looked up"))
    }

    @Test func aRefusalShowsTheServersShortChineseSentenceOnlyOnTheChinesePage() {
        let ours: CheinCopy = L17Copy("主题未取消", "The theme wasn't canceled")
        let short: CheinCopy = L17ProjCancelWords.refusal("主题已有核销记录", ours: ours)
        #expect(short.zh == "主题已有核销记录" && short.en == ours.en)
        let eighty: String = String(repeating: "退", count: 80)
        #expect(L17ProjCancelWords.refusal(eighty, ours: ours).zh == eighty)
        #expect(L17ProjCancelWords.refusal(eighty + "款", ours: ours) == ours)
        #expect(L17ProjCancelWords.refusal("Topic not found", ours: ours) == ours)
        #expect(L17ProjCancelWords.refusal("NullPointerException 取消", ours: ours) == ours)
        #expect(L17ProjCancelWords.refusal(nil, ours: ours) == ours)
    }

    @Test func aDoneAnswerSaysHonestlyWhenOrdersNeedAManualRefund() {
        #expect(L17ProjCancelWords.result(.done(refunded: 4, manual: 0, closedPending: 1))?.zh == "主题已取消，已退款 4 笔")
        let manual: CheinCopy? = L17ProjCancelWords.result(.done(refunded: 4, manual: 2, closedPending: 0))
        #expect(manual?.zh == "主题已取消，已退款 4 笔，2 笔需人工退款")
        #expect(manual?.en == "Theme canceled. 4 orders refunded, 2 need a manual refund")
        #expect(L17ProjCancelWords.result(.unconfirmed) == nil)
        #expect(L17ProjCancelWords.result(.dropped) == nil)
    }

    @Test func aLostAnswerOffersALookUpNeverANewRound() {
        let dialog: L17Dialog = L17ProjCancelWords.unconfirmed(laneID: "live-topic-301")
        #expect(dialog.title.zh == "取消结果未确认")
        #expect(dialog.confirmTitle.zh == "查回结果")
        #expect(dialog.confirmID == "lookup-topic-cancel-live-topic-301")
        #expect(!dialog.destructive)
        #expect(L17ProjCancelWords.ask(.dropped) == nil)
        #expect(L17ProjCancelWords.ask(.noCount)?.zh == "暂时算不出退款人数，请稍后重试")
    }

    @Test func aLiveThemeCardAsksTheServerOnlyWhereTheCancelMayBeSent() throws {
        let box = CancelSessionBox()
        let session: Binding<L17Session> = Binding(get: { box.page }, set: { box.page = $0 })
        let cancel = L17ProjAction(id: "cancel-live-topic-301", title: L17Copy("取消主题并退款", "Cancel theme and refund"),
                                   symbol: "xmark.circle", destructive: true) {}
        let closed: [L17ProjAction] = L17ProjOps.live([cancel], kind: "topic", serverID: 301, sold: true, writes: true, cancel: true,
                                                      topicCancel: false, session: session)
        #expect(closed.isEmpty)
        let open: [L17ProjAction] = L17ProjOps.live([cancel], kind: "topic", serverID: 301, sold: true, writes: true, cancel: false,
                                                    topicCancel: true, session: session)
        try #require(open.count == 1)
        open[0].run()
        #expect(box.page.dialogPick == "live-topic-cancel-live-topic-301")
        #expect(box.page.dialog == nil)
    }

    @Test func aRowWithItsZoneShowsThePlacesTime() {
        let phone: TimeZone = L17LiveWhen.china
        let place = L17LivePlace(timezone: "America/Los_Angeles", startAtUtc: "2026-12-12T03:30:00Z", endAtUtc: "2026-12-12T05:30:00Z")
        let event: (zh: String, en: String) = L17LiveWhen.label(start: "2026-12-12 11:30:00", end: "2026-12-12 13:30:00",
                                                                kind: "activity", zone: phone, place: place)
        #expect(event.zh == "12月11日 19:30—21:30 PST")
        #expect(event.en == "Dec 11, 19:30—21:30 PST")
        let route: (zh: String, en: String) = L17LiveWhen.label(start: "2026-12-13", end: "2027-01-31", kind: "topic", zone: phone,
                                                                place: place)
        #expect(route.zh == "12月13日 – 1月31日")
    }

    @Test func aRowWithoutAKnownZoneKeepsTodaysText() {
        let phone: TimeZone = L17LiveWhen.china
        let today: (zh: String, en: String) = L17LiveWhen.label(start: "2026-12-12 19:30:00", end: "2026-12-12 21:30:00",
                                                                kind: "activity", zone: phone)
        for place in [nil, L17LivePlace(timezone: nil, startAtUtc: "2026-12-12T03:30:00Z", endAtUtc: nil),
                      L17LivePlace(timezone: "+08:00", startAtUtc: nil, endAtUtc: nil)] as [L17LivePlace?] {
            let shown: (zh: String, en: String) = L17LiveWhen.label(start: "2026-12-12 19:30:00", end: "2026-12-12 21:30:00",
                                                                    kind: "activity", zone: phone, place: place)
            #expect(shown == today)
        }
        let china = L17LivePlace(timezone: "Asia/Shanghai", startAtUtc: nil, endAtUtc: nil)
        let same: (zh: String, en: String) = L17LiveWhen.label(start: "2026-12-12 19:30:00", end: "2026-12-12 21:30:00",
                                                               kind: "activity", zone: phone, place: china)
        #expect(same.zh == "12月12日 19:30—21:30")
    }
}

@MainActor private final class CancelSessionBox {
    var page = L17Session(pageState: "normal")
}
