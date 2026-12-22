#if DEBUG
import Testing
import Foundation
import CheinRoute
@testable import L12Passes

@MainActor
@Suite struct L12PassesFixtureDataTests {
    static func doc(_ role: CheinFixtureRole) throws -> CheinFixtureNode {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("handoff/fixtures/fixture-events-1224.json")
        return try CheinFixtureWorld.document(json: try Data(contentsOf: url), role: role)
    }

    static func value<T: Sendable>(_ load: CheinLoad<T>) -> T? {
        if case .loaded(let v) = load { return v }
        return nil
    }

    @Test func participationsCoverEveryState() async throws {
        let data = L12PassesFixtureData(try Self.doc(.member))
        #expect(data.isSignedIn)
        let rows = try #require(Self.value(await data.participations()))
        #expect(rows.count == 11)
        let states = Set(rows.map(\.state))
        #expect(states == ["notStarted", "inProgress", "completed", "pendingPayment", "cancelled", "expired",
                           "refunding", "refunded", "manualRefund", "nonRefundable", "unknown"])
        let one = try #require(Self.value(await data.participation(id: "9402")))
        #expect(one.verified == true)
        if case .failed = await data.participation(id: "nope") {} else { Issue.record("missing id should fail") }
    }

    @Test func marketPassesAndOrders() async throws {
        let data = L12PassesFixtureData(try Self.doc(.member))
        let market = try #require(Self.value(await data.market()))
        #expect(market.products.count == 4)
        #expect(market.orders.count == 6)
        #expect(market.purchasesEnabled)
        #expect(market.redeemEnabled)
        #expect(market.points == 1280)
        #expect(market.memberActive == false)
        let detail = try #require(Self.value(await data.passDetail(productID: "9002")))
        #expect(detail.buy == .unavailable(reason: "测试数据：本商品已售罄"))
        var pageStates: Set<String> = []
        for row in market.orders where row.opensPassOrder {
            let order = try #require(Self.value(await data.passOrder(orderNo: row.orderNo)))
            pageStates.insert(order.pageState)
        }
        #expect(pageStates == ["normal", "pending", "refunding", "refunded", "refund-rejected"])
        if case .failed = await data.passOrder(orderNo: "nope") {} else { Issue.record("missing order should fail") }
    }

    @Test func libraryKinds() async throws {
        let data = L12PassesFixtureData(try Self.doc(.member))
        #expect(Self.value(await data.library(kind: "all"))?.count == 5)
        #expect(Self.value(await data.library(kind: "city"))?.count == 2)
        #expect(Self.value(await data.library(kind: "free"))?.count == 2)
    }

    @Test func codes() async throws {
        let data = L12PassesFixtureData(try Self.doc(.member))
        #expect(await data.redeemEnabled())
        #expect(await data.redeemCode("FIXTURE-OK") == .claimed)
        #expect(await data.redeemCode("WRONG") != .claimed)
        #expect(await data.claimGift(token: "FIXTURE-OK") == .claimed)
        #expect(await data.claimGift(token: "") == .missing)
        data.requestSignIn()
    }

    @Test func rolesDiffer() async throws {
        let member = try #require(Self.value(await L12PassesFixtureData(try Self.doc(.member)).membership()))
        #expect(member.pageState == "normal")
        let leader = try #require(Self.value(await L12PassesFixtureData(try Self.doc(.leader)).membership()))
        #expect(leader.pageState == "active")
        #expect(leader.daysRemaining == 18)
        let merchantData = L12PassesFixtureData(try Self.doc(.merchant))
        let merchant = try #require(Self.value(await merchantData.membership()))
        #expect(merchant.pageState == "merchant")
        let market = try #require(Self.value(await merchantData.market()))
        #expect(market.points == nil)
        if case .empty = await merchantData.participations() {} else { Issue.record("merchant has no participations") }
    }
}
#endif
