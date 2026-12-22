#if DEBUG
import Testing
import Foundation
import CheinRoute
@testable import L13Orders

@MainActor
@Suite struct L13OrdersFixtureDataTests {
    static func doc(_ role: CheinFixtureRole) throws -> CheinFixtureNode {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("handoff/fixtures/fixture-orders-1224.json")
        return try CheinFixtureWorld.document(json: try Data(contentsOf: url), role: role)
    }

    static func value<T: Sendable>(_ load: CheinLoad<T>) -> T? {
        if case .loaded(let v) = load { return v }
        return nil
    }

    @Test func ordersCoverEveryStatus() async throws {
        let data = L13OrdersFixtureData(try Self.doc(.member))
        #expect(data.access == .allowed)
        let rows = try #require(Self.value(await data.orders()))
        #expect(rows.count == 11)
        let statuses = Set(rows.map(\.status.rawValue))
        let all: [L13OrderStatus] = [.pendingPayment, .notStarted, .inProgress, .completed, .refunding, .refunded,
                                     .cancelled, .nonRefundable, .manualRefund]
        for status in all { #expect(statuses.contains(status.rawValue)) }
        #expect(rows.contains { $0.qty > 1 && $0.team })
        #expect(rows.contains { $0.free })
        let one = try #require(Self.value(await data.order(id: "8102")))
        #expect(one.facts?.phone == "138****0000")
        if case .failed = await data.order(id: "nope") {} else { Issue.record("missing id should fail") }
    }

    @Test func ticketsAndCoupons() async throws {
        let data = L13OrdersFixtureData(try Self.doc(.member))
        let tickets = try #require(Self.value(await data.tickets()))
        #expect(tickets.count == 7)
        #expect(tickets.contains { $0.completed })
        #expect(tickets.contains { $0.tone == .err })
        #expect(tickets.contains { $0.team != nil })
        let coupons = try #require(Self.value(await data.coupons()))
        #expect(coupons.count == 5)
        #expect(Set(coupons.map(\.screenState)) == ["normal", "not-started", "used", "expired", "unavailable"])
        let coupon = try #require(Self.value(await data.coupon(id: "8301")))
        #expect(coupon.number == "FXC-0001")
        #expect(data.couponCode(id: "8301") == nil)
    }

    @Test func entryCodes() async throws {
        let data = L13OrdersFixtureData(try Self.doc(.member))
        if case .code(let value, let seconds) = await data.entryCode(ticketID: "8203") {
            #expect(value == "FIXTURE-8203")
            #expect(seconds == 30)
        } else {
            Issue.record("single ticket should give a code")
        }
        if case .chooseSeat(let count) = await data.entryCode(ticketID: "8202") {
            #expect(count == 3)
        } else {
            Issue.record("multi-seat ticket should choose a seat")
        }
    }

    @Test func writesChangeTheOrder() async throws {
        let data = L13OrdersFixtureData(try Self.doc(.member))
        guard case .done = await data.cancelOrder(id: "8101") else { Issue.record("cancel"); return }
        #expect(Self.value(await data.order(id: "8101"))?.status == .cancelled)
        guard case .done = await data.refundOrder(id: "8103") else { Issue.record("refund"); return }
        #expect(Self.value(await data.order(id: "8103"))?.status == .refunding)
        let ticket = Self.value(await data.tickets())?.first { $0.orderID == "8103" }
        #expect(ticket?.locked == true)
        if case .refused = await data.cancelOrder(id: "nope") {} else { Issue.record("missing id should refuse") }
    }

    @Test func merchantHasNoOrders() async throws {
        let merchant = L13OrdersFixtureData(try Self.doc(.merchant))
        #expect(merchant.access == .noPermission)
        for role in [CheinFixtureRole.member, .leader, .director] {
            let data = L13OrdersFixtureData(try Self.doc(role))
            #expect(data.access == .allowed)
        }
    }
}
#endif
