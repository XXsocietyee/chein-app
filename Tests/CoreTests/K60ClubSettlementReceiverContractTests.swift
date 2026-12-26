import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

private final class K60ClubSettlementReceiverRecorder: HTTPTransport, @unchecked Sendable {
    var requests: [URLRequest] = []
    var replies: [String: String] = [:]
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        let path = request.url?.path ?? ""
        let reply = replies.first(where: { path.hasSuffix("/" + $0.key) })?.value ?? #"{"code":200,"msg":"操作成功","data":{}}"#
        return (Data(reply.utf8), 200)
    }
}

/// K60-B API contract pins for MP `pages/club/payout-receiver` and `pages/club/settlement` (owner club list).
/// Drives the real `PayoutReceiverService` through `PayoutReceiverTransport`. Money routes: request shape only.
/// The payout gate is opened only by this test's own `payoutEnabled` closure; `ReleaseMoneyWriteSwitch` is never changed.
/// `settlement/summary` and `settlements/export` are pinned in `K60CoopFlowReadContractTests` / `K60ClubGapContractTests`.
final class K60ClubSettlementReceiverContractTests: XCTestCase {
    private let base = URL(string: "https://8120.example.test/prod-api/")!
    private let token = "k60-test-token"

    private func service(_ wire: K60ClubSettlementReceiverRecorder, payout: Bool) throws -> PayoutReceiverService {
        PayoutReceiverService(configuration: try APIConfiguration(baseURL: base),
                              transport: PayoutReceiverTransport(underlying: wire, payoutEnabled: { payout }))
    }

    /// Typed so it compares the same on Apple and Linux; see `ContractWireJSON`.
    private func json(_ request: URLRequest) -> [String: ContractWireJSON]? {
        ContractWireJSON.object(request)
    }

    // MARK: POST /api/club/settlement/mine

    func testSettlementMineContract() async throws {
        let wire = K60ClubSettlementReceiverRecorder()
        wire.replies = ["api/club/settlement/mine": #"{"code":200,"msg":"操作成功","data":[{"clubId":7001,"name":"城隐俱乐部","role":"OWNER"},{"clubId":"7002","name":"外滩夜跑团"}]}"#]
        let clubs: [PayoutSettlementClub] = try await service(wire, payout: false).settlementClubs(token: token)
        XCTAssertEqual(clubs, [PayoutSettlementClub(id: 7001, name: "城隐俱乐部"), PayoutSettlementClub(id: 7002, name: "外滩夜跑团")])

        XCTAssertEqual(wire.requests.count, 1)
        let request = wire.requests[0]
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/club/settlement/mine")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(json(request), [:])
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), token)
        XCTAssertNil(ReleaseMoneyWriteSwitch.kind(for: "/api/club/settlement/mine"))
    }

    func testSettlementMineRowWithoutNameFailsClosed() async throws {
        let wire = K60ClubSettlementReceiverRecorder()
        wire.replies = ["api/club/settlement/mine": #"{"code":200,"data":[{"clubId":7001}]}"#]
        let svc = try service(wire, payout: false)
        do { _ = try await svc.settlementClubs(token: token); XCTFail("decoded a row without a name") }
        catch { XCTAssertEqual(error as? PayoutReceiverIssue, .malformed) }
    }

    // MARK: GET /api/club/personal-receiver/status?clubId=

    func testReceiverStatusContract() async throws {
        let wire = K60ClubSettlementReceiverRecorder()
        wire.replies = ["api/club/personal-receiver/status": #"{"msg":"操作成功","code":200,"data":{"available":true,"receiverType":"PERSONAL_OPENID","receiverState":"VERIFIED","payoutEnabled":true,"paused":false,"pauseReason":null,"canUnbind":true}}"#]
        let status: ClubPayoutReceiverStatus = try await service(wire, payout: false).receiverStatus(clubID: 7001, token: token)
        XCTAssertEqual(status.pageState, .bound)
        XCTAssertFalse(status.payoutPending)
        XCTAssertFalse(status.paused)
        XCTAssertTrue(status.canUnbind)
        XCTAssertNil(status.bindKey)
        XCTAssertEqual(status.stateKey, "payoutReceiver.state.bound")
        XCTAssertEqual(status.tone, "success")

        XCTAssertEqual(wire.requests.count, 1)
        let request = wire.requests[0]
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/prod-api/api/club/personal-receiver/status")
        XCTAssertEqual(request.url?.query, "clubId=7001")
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), token)
        XCTAssertNil(ReleaseMoneyWriteSwitch.kind(for: "/api/club/personal-receiver/status"))
    }

    func testReceiverStatusPausedShowsRebind() async throws {
        let wire = K60ClubSettlementReceiverRecorder()
        wire.replies = ["api/club/personal-receiver/status": #"{"code":200,"data":{"available":true,"receiverState":"CONSENTED","payoutEnabled":false,"paused":true,"pauseReason":"PERSONAL_BINDING_REQUIRED","canUnbind":true}}"#]
        let status: ClubPayoutReceiverStatus = try await service(wire, payout: false).receiverStatus(clubID: 7001, token: token)
        XCTAssertEqual(status.pageState, .paused)
        XCTAssertTrue(status.payoutPending)
        XCTAssertEqual(status.bindKey, "payoutReceiver.rebind")
        XCTAssertEqual(status.tone, "warning")
    }

    // MARK: POST /api/club/personal-receiver/bind (payout; gate opened only by this test's closure)

    func testReceiverBindContract() async throws {
        let wire = K60ClubSettlementReceiverRecorder()
        try await service(wire, payout: true).bind(clubID: 7001, jsCode: "  wx-one-time-code  ", token: token)

        XCTAssertEqual(wire.requests.count, 1)
        let request = wire.requests[0]
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/club/personal-receiver/bind")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(json(request), ["clubId": 7001, "jsCode": "wx-one-time-code", "consent": true])
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), token)
        XCTAssertEqual(ReleaseMoneyWriteSwitch.kind(for: "/api/club/personal-receiver/bind"), .payout)
    }

    // MARK: POST /api/club/personal-receiver/unbind (payout; gate opened only by this test's closure)

    func testReceiverUnbindContract() async throws {
        let wire = K60ClubSettlementReceiverRecorder()
        try await service(wire, payout: true).unbind(clubID: 7001, token: token)

        XCTAssertEqual(wire.requests.count, 1)
        let request = wire.requests[0]
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/club/personal-receiver/unbind")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(json(request), ["clubId": 7001])
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), token)
        XCTAssertEqual(ReleaseMoneyWriteSwitch.kind(for: "/api/club/personal-receiver/unbind"), .payout)
    }

    func testBindAndUnbindSendNothingWhileGateClosed() async throws {
        let wire = K60ClubSettlementReceiverRecorder()
        let closed = try service(wire, payout: false)
        do { try await closed.bind(clubID: 7001, jsCode: "wx-one-time-code", token: token); XCTFail("bind sent while closed") }
        catch { XCTAssertEqual(error as? PayoutReceiverIssue, .closed) }
        do { try await closed.unbind(clubID: 7001, token: token); XCTFail("unbind sent while closed") }
        catch { XCTAssertEqual(error as? PayoutReceiverIssue, .closed) }
        XCTAssertTrue(wire.requests.isEmpty)
    }

    // MARK: /api/club/settlement/withdraw: no Core sender, MP settlement page does not call it

    func testSettlementWithdrawIsNeverSent() async throws {
        let wire = K60ClubSettlementReceiverRecorder()
        let transport = PayoutReceiverTransport(underlying: wire, payoutEnabled: { true })
        var withdraw = URLRequest(url: base.appendingPathComponent("api/club/settlement/withdraw"))
        withdraw.httpMethod = "POST"
        withdraw.httpBody = Data(#"{"clubId":7001}"#.utf8)
        do { _ = try await transport.send(withdraw); XCTFail("withdraw forwarded") }
        catch { XCTAssertEqual(error as? APIError, .notConfigured) }
        XCTAssertTrue(wire.requests.isEmpty)
        XCTAssertNil(PayoutReceiverRoute(request: withdraw))
        XCTAssertEqual(ReleaseMoneyWriteSwitch.kind(for: "/api/club/settlement/withdraw"), .payout)
        XCTAssertEqual(ChinaReviewedRouteCapability.forcedOff("/api/club/settlement/withdraw"), "bank-withdrawal")
        XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/club/settlement/withdraw"))
    }
}
