#if DEBUG
import CheinRoute
import Foundation

/// The live order, ticket and coupon pages with scripted answers: state `live` in CheinHost and previews, beside the
/// approved pages' sample states. They draw what Release draws (the live read, a server-shaped entry and coupon code,
/// no sample-only controls). The app itself never shows them.
@MainActor
final class L13LiveSample: L13OrdersData {
    /// `ticket-wallet@live` (the samples' tickets), `@live-seat` (one own ticket and one companion seat, the seat in
    /// front) and `@live-seat-only` (a guest who holds only a claimed seat).
    enum Variant: Sendable {
        case tickets, seat, seatOnly

        init?(state: String) {
            switch state {
            case "live": self = .tickets
            case "live-seat": self = .seat
            case "live-seat-only": self = .seatOnly
            default: return nil
            }
        }
    }

    let variant: Variant

    init(variant: Variant = .tickets) {
        self.variant = variant
    }

    var access: L13Access { .allowed }
    var invoicesOpen: Bool { true }

    /// A claimed seat as the server sends it (no giver's name), usable for three more Beijing days.
    static var sampleSeat: L13Ticket? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        let day = calendar.date(byAdding: .day, value: 3, to: Date()) ?? Date()
        let parts = calendar.dateComponents([.year, .month, .day], from: day)
        let until = String(format: "%04d-%02d-%02d 23:59:59", parts.year ?? 2026, parts.month ?? 12, parts.day ?? 27)
        return L13CompanionSeat.ticket(invitationID: "9005", ownerID: "31", ownerType: 1, title: "城市相机漫步",
                                       coverURL: "", usableUntil: until, zone: calendar.timeZone)
    }

    /// The page's own record for `live` when the picture opens it without an id; `live-seat` opens the wallet on
    /// the seat (`focusId`, the wallet's own way to open on one card).
    static func params(for pageID: String, _ params: [String: String], variant: Variant = .tickets) -> [String: String] {
        if pageID == "ticket-wallet", variant == .seat, params["focusId"] == nil, let seat = sampleSeat {
            var opened = params
            opened["focusId"] = seat.id
            return opened
        }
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

    func tickets() async -> CheinLoad<[L13Ticket]> {
        let own = await walletOwn()
        return L13WalletMerge.merge(usable: own.usable, upcoming: own.upcoming, ownFailure: nil, seats: await walletSeats()).load
    }

    func walletOwn() async -> L13WalletOwn {
        switch variant {
        case .tickets: return L13WalletOwn(usable: L13Fixtures.tickets, upcoming: [])
        case .seat: return L13WalletOwn(usable: L13Fixtures.tickets.filter { $0.id == "w2" }, upcoming: [])
        case .seatOnly: return L13WalletOwn(usable: [], upcoming: [])
        }
    }

    func walletSeats() async -> [L13Ticket] {
        guard variant != .tickets, let seat = Self.sampleSeat else { return [] }
        return [seat]
    }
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
