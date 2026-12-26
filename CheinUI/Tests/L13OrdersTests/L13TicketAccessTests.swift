#if DEBUG
import CheinRoute
import Testing
@testable import L13Orders

/// QA-290: a provider whose 票夹 is readable for a guest (the Debug fixture wallet) while orders, coupons and writes
/// stay signed out. Counts every read so the test can prove no order or coupon request was made.
@MainActor private final class GuestTicketsOnly: L13OrdersData {
    var orderReads = 0
    var couponReads = 0
    var access: L13Access { .signedOut }
    var ticketAccess: L13Access { .allowed }
    func orders() async -> CheinLoad<[L13Order]> { orderReads += 1; return .empty }
    func order(id: String) async -> CheinLoad<L13Order> { orderReads += 1; return .empty }
    func tickets() async -> CheinLoad<[L13Ticket]> {
        .loaded(L13FixtureTickets.tickets(records: [["id": "k1", "title": "外滩夜行", "status": "待使用"]]))
    }
    func coupons() async -> CheinLoad<[L13Coupon]> { couponReads += 1; return .empty }
    func coupon(id: String) async -> CheinLoad<L13Coupon> { couponReads += 1; return .empty }
    func cancelOrder(id: String) async -> L13WriteResult { .needsSignIn }
    func refundOrder(id: String) async -> L13WriteResult { .needsSignIn }
    func entryCode(ticketID: String) async -> L13EntryCode { .needsSignIn }
}

/// Any other provider: 票夹 follows `access` (the protocol default).
@MainActor private final class SignedOut: L13OrdersData {
    var ticketReads = 0
    var access: L13Access { .signedOut }
    func orders() async -> CheinLoad<[L13Order]> { .empty }
    func order(id: String) async -> CheinLoad<L13Order> { .empty }
    func tickets() async -> CheinLoad<[L13Ticket]> { ticketReads += 1; return .empty }
    func coupons() async -> CheinLoad<[L13Coupon]> { .empty }
    func coupon(id: String) async -> CheinLoad<L13Coupon> { .empty }
    func cancelOrder(id: String) async -> L13WriteResult { .needsSignIn }
    func refundOrder(id: String) async -> L13WriteResult { .needsSignIn }
    func entryCode(ticketID: String) async -> L13EntryCode { .needsSignIn }
}

@MainActor @Test func guestFixtureWalletLoadsTicketsButOrdersAndCouponsStaySignedOut() async {
    let data = GuestTicketsOnly()
    let session = L13Session()
    #expect(await session.l13LoadTickets(data) == "normal")
    #expect(session.liveTickets?.map(\.id) == ["k1"])
    #expect(await session.l13LoadOrders(data) == "signed-out")
    #expect(await session.l13LoadOrder(data, id: "o1") == "signed-out")
    #expect(await session.l13LoadCoupons(data) == "signed-out")
    #expect(await session.l13LoadCoupon(data, id: "c1") == "error")
    #expect(data.orderReads == 0)
    #expect(data.couponReads == 0)
}

@MainActor @Test func ticketAccessDefaultsToAccessForEveryOtherProvider() async {
    let data = SignedOut()
    #expect(data.ticketAccess == .signedOut)
    #expect(await L13Session().l13LoadTickets(data) == "signed-out")
    #expect(data.ticketReads == 0)
}

/// QA-379: a ticket without a code leads to the wallet, and back to it when the wallet is the page below.
@MainActor @Test func aTicketWithoutACodeLeadsToTheWallet() {
    let link = L13Session()
    link.rootPage = "ticket-detail"
    link.goTickets(focus: "t2")
    #expect(link.path.map(\.id) == ["ticket-wallet"])
    #expect(link.path.last?.params["focusId"] == "t2")

    let wallet = L13Session()
    wallet.rootPage = "ticket-wallet"
    wallet.go("ticket-detail", params: ["id": "gone"])
    wallet.goTickets()
    #expect(wallet.path.isEmpty)

    let order = L13Session()
    order.rootPage = "order-list"
    order.go("order-detail", params: ["id": "o1"])
    order.go("ticket-detail", params: ["id": "gone"])
    order.goTickets()
    #expect(order.path.map(\.id) == ["order-detail", "ticket-detail", "ticket-wallet"])
    #expect(order.codeBlockReason(for: "gone") == L13Copy.focusMissing)
}
#endif
