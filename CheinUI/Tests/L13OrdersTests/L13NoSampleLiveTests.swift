import CheinDesign
import CheinRoute
import Testing
@testable import L13Orders

/// QA-384 / QA-385: a live provider with the rows a test gives it; counts the single-order reads.
@MainActor private final class LiveRows: L13OrdersData {
    var orderRows: [L13Order]
    var ticketRows: [L13Ticket]
    var couponRows: [L13Coupon]
    var orderReads: [String] = []

    init(orders: [L13Order] = [], tickets: [L13Ticket] = [], coupons: [L13Coupon] = []) {
        orderRows = orders
        ticketRows = tickets
        couponRows = coupons
    }

    var access: L13Access { .allowed }
    func orders() async -> CheinLoad<[L13Order]> { orderRows.isEmpty ? .empty : .loaded(orderRows) }
    func order(id: String) async -> CheinLoad<L13Order> {
        orderReads.append(id)
        guard let row = orderRows.first(where: { $0.id == id }) else { return .empty }
        return .loaded(row)
    }
    func tickets() async -> CheinLoad<[L13Ticket]> { ticketRows.isEmpty ? .empty : .loaded(ticketRows) }
    func coupons() async -> CheinLoad<[L13Coupon]> { couponRows.isEmpty ? .empty : .loaded(couponRows) }
    func coupon(id: String) async -> CheinLoad<L13Coupon> {
        guard let row = couponRows.first(where: { $0.id == id }) else { return .empty }
        return .loaded(row)
    }
    func cancelOrder(id: String) async -> L13WriteResult { .unknown }
    func refundOrder(id: String) async -> L13WriteResult { .unknown }
    func entryCode(ticketID: String) async -> L13EntryCode { .needsSignIn }
}

private func liveOrder(_ id: String, status: L13OrderStatus, play: [String: String] = [:]) -> L13Order {
    L13Order(id: id, title: CheinCopy(zh: "城市定向 \(id)", en: "Orienteering \(id)"), mode: CheinCopy(zh: "自由探索", en: "Free Explore"),
             modeTone: .ok, when: CheinCopy(zh: "—", en: "—"), address: nil, status: status, price: 39, qty: 1, points: 0,
             pointYuan: 0, number: "R\(id)", ticket: CheinCopy(zh: "单人票", en: "Single ticket"), org: CheinCopy(zh: "", en: ""),
             team: false, free: false, reason: nil, play: play)
}

private func liveTicket(_ id: String, completed: Bool, play: [String: String] = [:]) -> L13Ticket {
    L13Ticket(id: id, title: CheinCopy(zh: "票 \(id)", en: "Ticket \(id)"), subtitle: CheinCopy(zh: "自由探索", en: "Free Explore"),
              tag: nil, expiry: nil, tone: .ok, team: nil, orderID: id, locked: false, completed: completed, noGame: false, play: play)
}

private func liveCoupon(_ id: String) -> L13Coupon {
    L13Coupon(id: id, name: CheinCopy(zh: "券 \(id)", en: "Coupon \(id)"), status: .ready, notStarted: false,
              detail: CheinCopy(zh: "—", en: "—"), shop: nil, date: CheinCopy(zh: "—", en: "—"),
              merchant: CheinCopy(zh: "店", en: "Shop"), used: nil)
}

// MARK: No fallback with live data

@MainActor @Test func liveEmptyListGivesNoOrder() {
    let session = L13Session(data: LiveRows())
    #expect(session.orders.isEmpty)
    #expect(session.orderID.isEmpty)
    #expect(session.order() == nil)
    #expect(session.order(id: "o1") == nil)
    #expect(session.order(id: "8102") == nil)
}

@MainActor @Test func liveUnknownOrderIDGivesNothingNotTheFirst() async {
    let data = LiveRows(orders: [liveOrder("8101", status: .notStarted)])
    let session = L13Session(data: data)
    #expect(await session.l13LoadOrders(data) == "normal")
    #expect(session.order(id: "8101")?.id == "8101")
    #expect(session.order(id: "9999") == nil)
    session.orderID = "9999"
    #expect(session.order() == nil)
}

@MainActor @Test func samplesKeepTheirFallbackForThePictures() {
    let session = L13Session(data: nil)
    #expect(session.order()?.id == "o1")
    #expect(session.order(id: "nope")?.id == L13Fixtures.orders[0].id)
    #expect(session.currentTicket?.id == "w1")
    #expect(session.currentCoupon?.id == "q1")
}

@MainActor @Test func liveCurrentTicketIsOnlyTheAskedOne() async {
    let data = LiveRows(tickets: [liveTicket("7001", completed: false)])
    let session = L13Session(data: data)
    #expect(session.currentTicket == nil)
    #expect(await session.l13LoadTickets(data) == "normal")
    #expect(session.currentTicket == nil)
    session.ticketID = "9999"
    #expect(session.currentTicket == nil)
    session.ticketID = "7001"
    #expect(session.currentTicket?.id == "7001")
}

@MainActor @Test func liveCurrentCouponIsOnlyTheAskedOne() async {
    let data = LiveRows(coupons: [liveCoupon("5001")])
    let session = L13Session(data: data)
    #expect(session.currentCoupon == nil)
    #expect(await session.l13LoadCoupons(data) == "normal")
    #expect(session.currentCoupon == nil)
    session.couponID = "9999"
    #expect(session.currentCoupon == nil)
    #expect(session.coupon("9999") == nil)
    session.couponID = "5001"
    #expect(session.currentCoupon?.id == "5001")
}

@MainActor @Test func liveDetailLinksCarryNoSampleID() {
    let session = L13Session(data: LiveRows())
    session.go("order-detail")
    session.go("refund")
    session.go("coupon-detail")
    #expect(session.path.allSatisfy { $0.params["id"] == nil })
}

// MARK: Every state reads with live data

@MainActor @Test func orderOpenedDoneOrRefundingIsReadLive() {
    for picture in ["done", "refunding", "normal", "paying", "wallet-expired"] {
        #expect(L13OrderDetailView.pageState(picture, live: true, read: false) == "loading")
        #expect(L13OrderDetailView.pageState(picture, live: true, read: true) == "normal")
        #expect(L13OrderDetailView.pageState(picture, live: false, read: false) == picture)
    }
}

@MainActor @Test func liveStatusIsTheServersNotThePictureState() async throws {
    let data = LiveRows(orders: [liveOrder("8103", status: .refunding), liveOrder("8104", status: .completed)])
    let session = L13Session(data: data)
    #expect(await session.l13LoadOrder(data, id: "8103") == "normal")
    #expect(await session.l13LoadOrder(data, id: "8104") == "normal")
    #expect(data.orderReads == ["8103", "8104"])
    let refunding = try #require(session.order(id: "8103"))
    let completed = try #require(session.order(id: "8104"))
    #expect(L13OrderDetailPage.shownStatus("done", order: refunding, hasData: true) == .refunding)
    #expect(L13OrderDetailPage.shownStatus("done", order: refunding, hasData: false) == .completed)
    #expect(L13OrderDetailPage.shownStatus("refunding", order: completed, hasData: true) == .completed)
    #expect(L13OrderDetailPage.shownStatus("refunding", order: completed, hasData: false) == .refunding)
}

@MainActor @Test func liveUnknownOrderReadIsMissing() async {
    let data = LiveRows()
    let session = L13Session(data: data)
    #expect(await session.l13LoadOrder(data, id: "9999") == "missing-param")
    #expect(session.order(id: "9999") == nil)
    #expect(session.orders.isEmpty)
}

// MARK: 查看记录 opens the play

@MainActor @Test func ticketRecordOpensItsPlay() {
    let session = L13Session(data: LiveRows())
    let ticket = liveTicket("7002", completed: true, play: ["topicId": "31"])
    #expect(session.opensRecord(ticket))
    session.openPlay(ticket)
    let hop = session.path.last
    #expect(hop?.id == "play-session")
    #expect(hop?.params == ["topicId": "31", "id": "7002", "title": "票 7002"])
    #expect(session.ticketID == "7002")
}

@MainActor @Test func ticketWithoutPlayHasNoRecordLive() {
    let live = L13Session(data: LiveRows())
    #expect(live.opensRecord(liveTicket("7003", completed: true)) == false)
    // Samples keep the picture's button.
    #expect(L13Session(data: nil).opensRecord(liveTicket("7003", completed: true)))
}

@MainActor @Test func orderRecordOpensTheSamePlay() {
    let session = L13Session(data: LiveRows())
    let order = liveOrder("8105", status: .completed, play: ["activityId": "12"])
    let params = session.recordParams(for: order, walletExpired: true)
    #expect(params == ["activityId": "12", "id": "8105", "title": "城市定向 8105"])
}

@MainActor @Test func orderWithoutScopeHasNoRecordButton() {
    let live = L13Session(data: LiveRows())
    #expect(live.recordParams(for: liveOrder("8106", status: .completed), walletExpired: false) == nil)
    // Samples: the pictures keep 查看记录, except once the pass has left the wallet.
    let samples = L13Session(data: nil)
    #expect(samples.recordParams(for: L13Fixtures.orders[4], walletExpired: false) != nil)
    #expect(samples.recordParams(for: L13Fixtures.orders[4], walletExpired: true) == nil)
}
