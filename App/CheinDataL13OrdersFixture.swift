import Foundation
import CheinRoute
import L13Orders
import L19Games

#if DEBUG
/// QA-290 (R16), Debug only: the live L13 provider with 票夹 replaced by the gameplay fixture's tickets (k1–k3), so
/// `--fixture-world` testers reach ticket-detail and 开始游戏 → play-session. Orders, coupons and writes stay live; a
/// fixture ticket never asks the server for an entry code.
@MainActor final class L13FixtureOrders: L13OrdersData {
    private let base: L13OrdersData

    init(base: L13OrdersData) {
        self.base = base
    }

    var access: L13Access { base.access }
    /// QA-290: the fixture wallet reads no server, so a guest sees k1–k3 too. Only 票夹 uses this; orders, coupons and
    /// every write keep `access` (the real sign-in), and a fixture ticket's entry code is made locally (no request).
    var ticketAccess: L13Access { .allowed }
    var invoicesOpen: Bool { base.invoicesOpen }

    func orders() async -> CheinLoad<[L13Order]> { await base.orders() }
    func order(id: String) async -> CheinLoad<L13Order> { await base.order(id: id) }

    func tickets() async -> CheinLoad<[L13Ticket]> {
        let rows = L13FixtureTickets.tickets(
            records: L19FixtureWorld.tickets, orders: L19FixtureWorld.orders, themes: L19FixtureWorld.themeIDs
        )
        return rows.isEmpty ? .empty : .loaded(rows)
    }

    func coupons() async -> CheinLoad<[L13Coupon]> { await base.coupons() }
    func coupon(id: String) async -> CheinLoad<L13Coupon> { await base.coupon(id: id) }
    func cancelOrder(id: String) async -> L13WriteResult { await base.cancelOrder(id: id) }
    func refundOrder(id: String) async -> L13WriteResult { await base.refundOrder(id: id) }

    func entryCode(ticketID: String) async -> L13EntryCode {
        if L13FixtureTickets.isFixtureID(ticketID) { return .code(value: "FIXTURE-\(ticketID)", seconds: 60) }
        return await base.entryCode(ticketID: ticketID)
    }

    func couponCode(id: String) -> L13CouponCodeSession? { base.couponCode(id: id) }
}
#endif
