#if DEBUG
import CheinDesign
import CheinRoute
import Foundation
import Testing
@testable import L14Wallet

/// Live data shows only the record that was opened: not read yet is loading, gone is gone. No first record and no
/// sample stands in (the L14 counterpart of #919 for orders, tickets and coupons).
@MainActor
@Suite struct L14NoStandInTests {
    static func data(_ role: CheinFixtureRole) throws -> L14WalletFixtureData {
        L14WalletFixtureData(try L14WalletFixtureDataTests.doc(role))
    }

    static func invoice(_ id: String, reason: CheinCopy? = nil) -> L14Invoice {
        L14Invoice(id: id, status: "REJECTED", key: "rejected", titleID: "t", created: CheinCopy(zh: "1", en: "1"),
                   issuer: CheinCopy(zh: "", en: ""), orders: [], total: 1, invoiceNo: nil, issued: nil, reason: reason)
    }

    @Test func invoiceDetailLiveShowsOnlyItsOwnRead() throws {
        let session = L14Session(pageID: "invoice-detail", state: "normal", lang: .zh, params: ["id": "fx-inv-4"], data: try Self.data(.member))
        #expect(session.route.state == "loading")
        session.invoices = [Self.invoice("fx-inv-1"), Self.invoice("fx-inv-4")]
        #expect(session.detailInvoice() == nil)
        session.liveDetail = Self.invoice("fx-inv-1")
        #expect(session.detailInvoice() == nil)
        session.liveDetail = Self.invoice("fx-inv-4")
        #expect(session.detailInvoice()?.id == "fx-inv-4")
    }

    @Test func invoiceDetailLiveReadIsTheOpenedApplication() async throws {
        let session = L14Session(pageID: "invoice-detail", state: "normal", lang: .zh, params: ["id": "fx-inv-3"], data: try Self.data(.member))
        await session.liveLoad()
        #expect(session.route.state == "normal")
        #expect(session.detailInvoice()?.id == "fx-inv-3")
    }

    /// orders2 (1226): English says "1 order", never "1 orders"; Chinese keeps 笔订单.
    @Test func englishOrderCountsAgreeWithTheNumber() {
        let en = L14Session(pageID: "invoice-apply", state: "normal", lang: .en, params: [:], data: nil)
        #expect(en.ordersLong(1) == "1 order")
        #expect(en.ordersLong(3) == "3 orders")
        #expect(en.ordersPhrase(1) == "1 order")
        let zh = L14Session(pageID: "invoice-apply", state: "normal", lang: .zh, params: [:], data: nil)
        #expect(zh.ordersLong(1) == "1 笔订单")
    }

    @Test func invoiceDetailSamplesKeepTheirPicture() {
        let session = L14Session(pageID: "invoice-detail", state: "normal", lang: .zh, params: ["id": "nope"], data: nil)
        #expect(session.detailInvoice() != nil)
    }

    @Test func rejectReasonIsNeverInventedLive() throws {
        let live = L14Session(pageID: "invoice-detail", state: "normal", lang: .zh, params: ["id": "a"], data: try Self.data(.member))
        #expect(live.rejectReason(Self.invoice("a")) == nil)
        let reason = CheinCopy(zh: "抬头有误", en: "Wrong title")
        #expect(live.rejectReason(Self.invoice("a", reason: reason)) == reason)
        let samples = L14Session(pageID: "invoice-detail", state: "normal", lang: .zh, params: ["id": "a"], data: nil)
        #expect(samples.rejectReason(Self.invoice("a")) == L14Copy.fallbackReason)
    }

    @Test func withdrawalDetailLiveShowsOnlyTheTappedRow() throws {
        let session = L14Session(pageID: "withdraw-history", state: "normal", lang: .zh, params: [:], data: try Self.data(.director))
        session.liveWithdrawals = [L14Withdrawal(id: "w1", time: "t", amount: 1, status: 1)]
        session.pickedWithdrawID = "w2"
        #expect(session.pickedWithdrawal() == nil)
        session.pickedWithdrawID = "w1"
        #expect(session.pickedWithdrawal()?.id == "w1")
        let samples = L14Session(pageID: "withdraw-history", state: "normal", lang: .zh, params: [:], data: nil)
        samples.pickedWithdrawID = "nope"
        #expect(samples.pickedWithdrawal() != nil)
    }

    @Test func reReadWithoutTheTappedRowClosesItsDetail() async throws {
        let session = L14Session(pageID: "withdraw-history", state: "normal", lang: .zh, params: [:], data: try Self.data(.director))
        await session.liveLoad()
        #expect(session.route.state == "normal")
        session.pickedWithdrawID = "gone"
        session.present(.withdrawal)
        await session.liveLoad()
        #expect(session.pickedWithdrawID == "gone")
        #expect(session.sheet == nil)
    }
}

/// withdraw-apply / withdraw-history: the WeChat glyph uses the text colour, not the near-card grey `strong`.
@MainActor @Test func weChatTileGlyphIsTheTextColour() {
    #expect(L14Lead.weChat.tint == CheinColor.textPrimary)
    #expect(L14Lead.weChat.tint != CheinPaper.discGreen)
}
/// 抬头 / 类型 are never invented: live without a title both rows go (ui-3, 12-24).
@MainActor @Test func invoiceTitleIsNeverInventedLive() throws {
    let live = L14Session(pageID: "invoice-detail", state: "normal", lang: .zh, params: ["id": "a"],
                          data: L14WalletFixtureData(try L14WalletFixtureDataTests.doc(.member)))
    #expect(live.titleName(nil) == nil)
    #expect(live.titleKindWord(nil) == nil)
    let company = L14Title(id: "t", kind: .company, nameZH: "上海城瘾文化科技有限公司", nameEN: "Shanghai Chengyin Culture", masked: nil, isDefault: false)
    #expect(live.titleName(company) == "上海城瘾文化科技有限公司")
    #expect(live.titleKindWord(company) == L14Copy.company.zh)
    let samples = L14Session(pageID: "invoice-detail", state: "normal", lang: .zh, params: ["id": "a"], data: nil)
    #expect(samples.titleName(nil) == L14Copy.personalTitle.zh)
    #expect(samples.titleKindWord(nil) == L14Copy.personal.zh)
}

/// invoice-detail: an order row opens its own order; live without an id it opens nothing (no chevron).
@MainActor @Test func invoiceOrderRowOpensOnlyItsOwnOrder() throws {
    let live = L14Session(pageID: "invoice-detail", state: "normal", lang: .zh, params: ["id": "a"],
                          data: L14WalletFixtureData(try L14WalletFixtureDataTests.doc(.member)))
    #expect(live.orderTarget(L14InvoiceOrder(name: CheinCopy(zh: "外滩夜行 · 成人票", en: "Bund Night Walk · Adult"), amount: 126)) == nil)
    #expect(live.orderTarget(L14InvoiceOrder(name: CheinCopy(zh: "外滩夜行 · 成人票", en: "Bund Night Walk · Adult"), amount: 126, orderID: "1024")) == "1024")
    let samples = L14Session(pageID: "invoice-detail", state: "normal", lang: .zh, params: ["id": "a"], data: nil)
    #expect(samples.orderTarget(L14InvoiceOrder(name: CheinCopy(zh: "外滩夜行 · 成人票", en: "Bund Night Walk · Adult"), amount: 126)) == "o1")
}

/// invoice-list (ui-3, 12-24): a row without a 抬头 is named after its first order, never a dash.
@MainActor @Test func invoiceListRowWithoutATitleUsesItsFirstOrder() throws {
    let live = L14Session(pageID: "invoice-list", state: "normal", lang: .zh, params: [:],
                          data: L14WalletFixtureData(try L14WalletFixtureDataTests.doc(.member)))
    var invoice = L14NoStandInTests.invoice("a")
    invoice.titleID = "none"
    invoice.orders = [L14InvoiceOrder(name: CheinCopy(zh: "外滩夜行 · 成人票", en: "Bund Night Walk · Adult"), amount: 126)]
    #expect(live.listTitle(invoice) == "外滩夜行 · 成人票")
    invoice.orders = []
    invoice.issuer = CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club")
    #expect(live.listTitle(invoice) == "外滩夜行俱乐部")
    invoice.issuer = CheinCopy(zh: "", en: "")
    #expect(live.listTitle(invoice) == L14Copy.invoiceRequest.zh)
}
#endif
