#if DEBUG
import Foundation
import CheinRoute
import CheinDesign

/// F11 fixture world: `L13OrdersData` from `handoff/fixtures/fixture-orders-1224.json` (Debug only).
/// Reads come from the file; writes change only the in-memory rows (cancel → 已取消, refund → 退款中) and never
/// reach a server. The `merchant` role reads `access = noPermission` (merchants have no 我的订单).
@MainActor
public final class L13OrdersFixtureData: L13OrdersData {
    public let access: L13Access
    /// The fixture world carries an invoice wallet (L14), so a signed-in fixture player may apply.
    public var invoicesOpen: Bool { access == .allowed }
    private var orderRows: [L13Order]
    private var ticketRows: [L13Ticket]
    private let couponRows: [L13Coupon]

    public init(_ doc: CheinFixtureNode) {
        switch doc.str("access", "allowed") {
        case "noPermission": access = .noPermission
        case "signedOut": access = .signedOut
        default: access = .allowed
        }
        orderRows = doc.list("orders").map { L13OrdersFixtureData.order($0) }
        ticketRows = doc.list("tickets").map { L13OrdersFixtureData.ticket($0) }
        couponRows = doc.list("coupons").map { L13OrdersFixtureData.coupon($0) }
    }

    // MARK: Reads

    public func orders() async -> CheinLoad<[L13Order]> {
        orderRows.isEmpty ? .empty : .loaded(orderRows)
    }

    public func order(id: String) async -> CheinLoad<L13Order> {
        guard let row = orderRows.first(where: { $0.id == id }) else { return .failed(message: Self.missing) }
        return .loaded(row)
    }

    public func tickets() async -> CheinLoad<[L13Ticket]> {
        ticketRows.isEmpty ? .empty : .loaded(ticketRows)
    }

    public func coupons() async -> CheinLoad<[L13Coupon]> {
        couponRows.isEmpty ? .empty : .loaded(couponRows)
    }

    public func coupon(id: String) async -> CheinLoad<L13Coupon> {
        guard let row = couponRows.first(where: { $0.id == id }) else { return .failed(message: Self.missing) }
        return .loaded(row)
    }

    // MARK: Writes (in memory only)

    public func cancelOrder(id: String) async -> L13WriteResult {
        guard let index = orderRows.firstIndex(where: { $0.id == id }) else { return .refused(message: Self.missing) }
        orderRows[index].status = .cancelled
        orderRows[index].canRefund = false
        ticketRows.removeAll { $0.orderID == id }
        return .done
    }

    public func refundOrder(id: String) async -> L13WriteResult {
        guard let index = orderRows.firstIndex(where: { $0.id == id }) else { return .refused(message: Self.missing) }
        orderRows[index].status = .refunding
        orderRows[index].canRefund = false
        if orderRows[index].reason == nil {
            orderRows[index].reason = CheinCopy(zh: "测试数据：退款申请", en: "Test data: refund request")
        }
        for t in ticketRows.indices where ticketRows[t].orderID == id {
            ticketRows[t].locked = true
            ticketRows[t].tag = CheinCopy(zh: "退款中", en: "Refunding")
        }
        return .done
    }

    public func entryCode(ticketID: String) async -> L13EntryCode {
        guard let ticket = ticketRows.first(where: { $0.id == ticketID }) else { return .failed(message: Self.missing) }
        if let order = orderRows.first(where: { $0.id == ticket.orderID }), order.qty > 1, order.team {
            return .chooseSeat(count: order.qty)
        }
        return .code(value: "FIXTURE-\(ticketID)", seconds: 30)
    }

    // MARK: Mapping

    static let missing = "测试数据：找不到这条记录"

    static func tone(_ raw: String) -> L13Tone {
        switch raw {
        case "ok": return .ok
        case "warn": return .warn
        case "info": return .info
        case "err": return .err
        default: return .mute
        }
    }

    static func order(_ n: CheinFixtureNode) -> L13Order {
        var facts: L13OrderFacts?
        if let f = n["facts"], case .fields = f {
            facts = L13OrderFacts(paidAt: f.optStr("paidAt"), registrant: f.optStr("registrant"), phone: f.optStr("phone"),
                                  signupDate: f.optStr("signupDate"), redeemedAt: f.optStr("redeemedAt"),
                                  validUntil: f.optStr("validUntil"), refundDeadline: f.optStr("refundDeadline"))
        }
        var play: [String: String] = [:]
        if let p = n["play"] {
            for key in p.keys { if let value = p[key]?.stringValue { play[key] = value } }
        }
        return L13Order(
            id: n.str("id"),
            title: n.copy("title"),
            mode: n.copy("mode"),
            modeTone: tone(n.str("modeTone")),
            when: n.copy("when"),
            address: n.optCopy("address"),
            status: L13OrderStatus(rawValue: n.str("status")) ?? .inProgress,
            price: n.double("price"),
            qty: n.int("qty", 1),
            points: n.int("points"),
            pointYuan: n.double("pointYuan"),
            number: n.str("number"),
            ticket: n.copy("ticket"),
            org: n.copy("org"),
            team: n.bool("team"),
            free: n.bool("free"),
            reason: n.optCopy("reason"),
            transactionID: n.optStr("transactionID"),
            canRefund: n["canRefund"]?.boolValue,
            facts: facts,
            paymentLabel: n.optStr("paymentLabel"),
            coverURL: n.optStr("coverURL"),
            play: play
        )
    }

    static func ticket(_ n: CheinFixtureNode) -> L13Ticket {
        var team: L13TeamRef?
        if let t = n["team"], case .fields = t {
            team = L13TeamRef(title: t.copy("title"), count: t.str("count"))
        }
        var play: [String: String] = [:]
        if let p = n["play"] {
            for key in p.keys { if let value = p[key]?.stringValue { play[key] = value } }
        }
        return L13Ticket(
            id: n.str("id"),
            title: n.copy("title"),
            subtitle: n.copy("subtitle"),
            tag: n.optCopy("tag"),
            expiry: n.optCopy("expiry"),
            tone: tone(n.str("tone")),
            team: team,
            orderID: n.str("orderID"),
            locked: n.bool("locked"),
            completed: n.bool("completed"),
            noGame: n.bool("noGame"),
            play: play
        )
    }

    static func coupon(_ n: CheinFixtureNode) -> L13Coupon {
        L13Coupon(
            id: n.str("id"),
            name: n.copy("name"),
            status: L13CouponState(rawValue: n.int("status")) ?? .voided,
            notStarted: n.bool("notStarted"),
            detail: n.copy("detail"),
            shop: n.optCopy("shop"),
            date: n.copy("date"),
            merchant: n.copy("merchant"),
            used: n.optCopy("used"),
            number: n.optStr("number")
        )
    }
}
#endif
