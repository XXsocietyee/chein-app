#if DEBUG
import CheinRoute
import Foundation

/// The live order, ticket and coupon pages with scripted answers: state `live` in CheinHost and previews, beside the
/// approved pages' sample states. They draw what Release draws (the live read, a server-shaped entry and coupon code,
/// no sample-only controls). The app itself never shows them.
@MainActor
final class L13LiveSample: L13OrdersData {
    var access: L13Access { .allowed }
    var invoicesOpen: Bool { true }

    /// The page's own record for `live` when the picture opens it without an id.
    static func params(for pageID: String, _ params: [String: String]) -> [String: String] {
        guard params["id"] == nil else { return params }
        var opened = params
        switch pageID {
        case "order-detail", "refund": opened["id"] = "o1"
        case "ticket-detail": opened["id"] = "w1"
        case "coupon-detail": opened["id"] = "q1"
        default: break
        }
        return opened
    }

    func orders() async -> CheinLoad<[L13Order]> { .loaded(L13Fixtures.orders) }

    func order(id: String) async -> CheinLoad<L13Order> {
        guard let row = L13Fixtures.orders.first(where: { $0.id == id }) else { return .empty }
        return .loaded(row)
    }

    func tickets() async -> CheinLoad<[L13Ticket]> { .loaded(L13Fixtures.tickets) }
    func coupons() async -> CheinLoad<[L13Coupon]> { .loaded(L13Fixtures.coupons) }

    func coupon(id: String) async -> CheinLoad<L13Coupon> {
        guard let row = L13Fixtures.coupons.first(where: { $0.id == id }) else { return .empty }
        return .loaded(row)
    }

    func cancelOrder(id: String) async -> L13WriteResult { .unknown }
    func refundOrder(id: String) async -> L13WriteResult { .unknown }

    func entryCode(ticketID: String) async -> L13EntryCode {
        .code(value: "CY-ENTRY-\(ticketID.uppercased())-20261212-7Q4M", seconds: 60)
    }

    func couponCode(id: String) -> L13CouponCodeSession? { L13LiveSampleCode(id: id) }
}

/// A coupon code session that is ready at once with a server-shaped token, counting down from 60 s.
@MainActor
private final class L13LiveSampleCode: L13CouponCodeSession {
    private let id: String
    private var left = 60

    init(id: String) {
        self.id = id
    }

    var snapshot: L13CouponCodeSnapshot {
        L13CouponCodeSnapshot(phase: .ready, token: "CQ-REDEEM-\(id.uppercased())-0921-K8", seconds: left)
    }

    func start() async {}
    func tick() async { left = left > 1 ? left - 1 : 60 }
    func retry() async { left = 60 }
    func pause() {}
    func resume() async {}
    func end() {}
}
#endif
