import XCTest
import CheinRoute
import L12Passes
@testable import Questify

/// Review 12-24 (#940): outside the Apple sale, market-membership still shows a pass the player owns (bought in the
/// mini-program), with its dates, no plans and no buying; anything else is the failed state.
@MainActor final class L12OwnedPassReadTests: XCTestCase {
    private func overview(active: Bool, merchant: Bool = false) -> PlatformPassOverview {
        PlatformPassOverview(
            enabled: true, merchantBlocked: merchant, libraryCount: 12,
            plans: [PlatformPassPlan(code: "MONTH", title: "月卡", priceFen: 1990, validDays: 30)],
            holding: PlatformPassHolding(active: active, validTo: "2026-12-29 23:59:59", coverageEnd: nil,
                                         daysTotal: 30, daysRemaining: 18),
            jsapiAvailable: true, xpayAvailable: false)
    }

    func testOwnedPassOutsideTheUSShowsTheActivePage() {
        guard case .loaded(let page) = L12PassesLive.ownedOnly(overview(active: true)) else { return XCTFail("Expected loaded") }
        XCTAssertEqual(page.pageState, "active")
        XCTAssertTrue(page.active)
        XCTAssertNotNil(page.validTo)
        XCTAssertEqual(page.daysRemaining, 18)
        XCTAssertTrue(page.plans.isEmpty)
        XCTAssertFalse(page.purchasesEnabled)
    }

    func testNoPassOutsideTheUSIsTheFailedState() {
        guard case .failed = L12PassesLive.ownedOnly(overview(active: false)) else { return XCTFail("Expected failed") }
    }

    func testMerchantStaysTheMerchantPage() {
        guard case .loaded(let page) = L12PassesLive.ownedOnly(overview(active: true, merchant: true)) else { return XCTFail("Expected loaded") }
        XCTAssertEqual(page.pageState, "merchant")
    }

    // MARK: All-in 12-26 (market): no answer on redeem codes is never 兑换暂不可用

    private final class RedeemStatusTransport: HTTPTransport {
        let reply: String?
        let http: Int
        var sent = 0
        init(reply: String?, http: Int = 200) {
            self.reply = reply
            self.http = http
        }
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            sent += 1
            guard let reply else { throw URLError(.timedOut) }
            return (Data(reply.utf8), http)
        }
    }

    private func redeemOpen(_ transport: RedeemStatusTransport) async throws -> Bool? {
        let configuration = try APIConfiguration(baseURL: URL(string: "https://redeem.example.test/")!)
        let source = ChannelRedeemSource(configuration: configuration, transport: transport)
        return await L12PassesLive.redeemOpen(source, token: nil)
    }

    func testRedeemStatusOnIsOpen() async throws {
        let transport = RedeemStatusTransport(reply: "{\"code\":200,\"data\":{\"platformCodeEnabled\":true}}")
        let open = try await redeemOpen(transport)
        XCTAssertEqual(open, true)
        XCTAssertEqual(transport.sent, 1)
    }

    func testRedeemStatusOffIsClosed() async throws {
        let open = try await redeemOpen(RedeemStatusTransport(reply: "{\"code\":200,\"data\":{\"platformCodeEnabled\":false}}"))
        XCTAssertEqual(open, false)
    }

    func testRedeemStatusWithoutAnAnswerIsUnknownNotClosed() async throws {
        let transport = RedeemStatusTransport(reply: nil)
        let open = try await redeemOpen(transport)
        XCTAssertNil(open)
        XCTAssertEqual(transport.sent, 1)
    }

    func testRedeemStatusAfterAServerErrorIsUnknownNotClosed() async throws {
        let transport = RedeemStatusTransport(reply: "{\"code\":500}", http: 502)
        let open = try await redeemOpen(transport)
        XCTAssertNil(open)
        let gateway = try await redeemOpen(RedeemStatusTransport(reply: "<html>bad gateway</html>"))
        XCTAssertNil(gateway)
    }

    // MARK: waysin-1226, 我的角色卡

    private func registration(member: Int?, owner: Int = 77, topic: Int = 77) throws -> ParticipationDetail {
        var object: [String: Any] = ["id": 11, "ownerType": 1, "ownerId": owner, "registrationStatus": 2, "paymentStatus": 2,
                                     "cmsTopic": ["id": topic, "name": "Synthetic topic"]]
        if let member { object["memberId"] = member }
        return try JSONDecoder().decode(ParticipationDetail.self, from: JSONSerialization.data(withJSONObject: object))
    }

    func testRoleCardThemeIsTheViewersOwnRecordOnly() throws {
        XCTAssertEqual(L12PassesLive.characterTopic(try registration(member: 5), viewerID: 5), 77)
        XCTAssertEqual(L12PassesLive.characterTopic(try registration(member: 5), viewerID: nil), 77)
        // MP: another member's record, or one without a member, has no role-card entry.
        XCTAssertNil(L12PassesLive.characterTopic(try registration(member: 6), viewerID: 5))
        XCTAssertNil(L12PassesLive.characterTopic(try registration(member: nil), viewerID: 5))
        // A theme that does not match the owner is no theme id.
        XCTAssertNil(L12PassesLive.characterTopic(try registration(member: 5, owner: 77, topic: 78), viewerID: 5))
    }

    /// u3-allin11 orderwords: participation-list carries the order page's finer word (`historyTagKey`), so an expired
    /// unpaid order reads 已过期, a host-cancelled event 活动已取消 and a refund under review 退款审核中, as on order-list.
    func testParticipationStateCodeIsTheOrderWord() throws {
        func code(_ json: String) throws -> String {
            let record = try JSONDecoder().decode(ParticipationRecord.self, from: Data(json.utf8))
            let now = Date(timeIntervalSince1970: 1_797_084_000)
            return L12PassesLive.recordStateCode(record, code: record.listState(now: now), now: now)
        }
        XCTAssertEqual(try code(#"{"id":71,"ownerType":2,"ownerId":7,"registrationStatus":4,"paymentStatus":0,"cmsActivity":{"id":7,"name":"A"}}"#), "expired")
        XCTAssertEqual(try code(#"{"id":72,"ownerType":2,"ownerId":7,"registrationStatus":3,"paymentStatus":0,"cmsActivity":{"id":7,"name":"A"}}"#), "cancelled")
        XCTAssertEqual(try code(#"{"id":73,"ownerType":2,"ownerId":7,"registrationStatus":2,"paymentStatus":2,"cmsActivity":{"id":7,"name":"A","cancelTime":"2026-12-10 10:00:00"}}"#), "activityCancelled")
        XCTAssertEqual(try code(#"{"id":74,"ownerType":2,"ownerId":7,"registrationStatus":2,"paymentStatus":2,"refundApplication":{"status":0,"payoutStatus":5,"refundAmount":20},"cmsActivity":{"id":7,"name":"A"}}"#), "refundReview")
        XCTAssertEqual(try code(#"{"id":75,"ownerType":2,"ownerId":7,"registrationStatus":99,"cmsActivity":{"id":7,"name":"A"}}"#), "unknown")
    }

    /// QA-584: a pass started with one tap is `playStarted` (进行中, tab 进行中); its order state stays 未开始.
    func testPlayStartedPassIsItsOwnStateCode() throws {
        let now = Date(timeIntervalSince1970: 1_797_084_000)
        let open = #"{"id":76,"ownerType":1,"ownerId":77,"registrationStatus":2,"paymentStatus":2,"purchaseKind":2,"cmsTopic":{"id":77,"name":"T","startDate":"2026-12-01","endDate":"2027-01-31"}"#
        func code(_ json: String) throws -> String {
            let record = try JSONDecoder().decode(ParticipationRecord.self, from: Data(json.utf8))
            return L12PassesLive.recordStateCode(record, code: record.listState(now: now), now: now)
        }
        XCTAssertEqual(try code(open + "}"), "passReady")
        XCTAssertEqual(try code(open + #","playStartedAt":"2026-12-12 08:00:00"}"#), "playStarted")
        XCTAssertEqual(try code(open + #","firstSuccessfulScanAt":"2026-12-12 08:00:00"}"#), "inProgress")
        XCTAssertEqual(try code(open + #","firstSuccessfulScanAt":"2026-12-12 08:00:00","playStartedAt":"2026-12-12 09:00:00"}"#), "inProgress")
    }

    /// market-gift 去玩 (14th group): only a redeem answer with exactly one `topicIds` entry names a theme.
    func testRedeemAnswerNamesATopicOnlyForOneTopic() {
        XCTAssertEqual(L12PassesLive.singleTopic(Data(#"{"topicIds":[42]}"#.utf8)), "42")
        XCTAssertEqual(L12PassesLive.singleTopic(Data(#"{"topicIds":["42"]}"#.utf8)), "42")
        XCTAssertNil(L12PassesLive.singleTopic(Data(#"{"topicIds":[42,43]}"#.utf8)))
        XCTAssertNil(L12PassesLive.singleTopic(Data(#"{"topicIds":[]}"#.utf8)))
        XCTAssertNil(L12PassesLive.singleTopic(Data(#"{"topicIds":[true]}"#.utf8)))
        XCTAssertNil(L12PassesLive.singleTopic(Data(#"{"replayed":true}"#.utf8)))
        XCTAssertNil(L12PassesLive.singleTopic(nil))
    }
}
