import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// routes-remap-1219 (lead rows): the v1-blocker apply remap and the three STALE flips.
final class LeadV1BlockerRemapTests: XCTestCase {
    private final class Recorder: HTTPTransport, @unchecked Sendable {
        var requests: [URLRequest] = []
        var reply = Data()
        var status = 200
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, status) }
    }

    private let base = URL(string: "https://8120.example.test/prod-api/")!

    private func applyCall() throws -> ClubGapCall {
        try XCTUnwrap(ClubGapSurface.all.first { $0.path == ClubGapPaths.apply }).call()
    }

    // MARK: /api/club/join-requests/apply -> POST /api/club/join

    func testApplyPointsAtServedClubJoin() throws {
        XCTAssertEqual(ClubGapPaths.apply, "api/club/join")
        XCTAssertFalse(ClubGapPaths.catalog.contains("api/club/join-requests/apply"))
        XCTAssertNil(ChinaReviewedRouteCapability.mark(for: "/api/club/join-requests/apply"))
        XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/club/join-requests/apply"))
        XCTAssertEqual(ChinaReviewedRouteCapability.mark(for: "/api/club/join"), .liveInProduction)
        XCTAssertTrue(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/club/join"))
    }

    /// ApiClubController.join takes `@RequestBody Club` and reads `id` and `joinMessage` only.
    func testApplyRequestMatchesClubJoinBody() async throws {
        let recorder = Recorder()
        recorder.reply = Data(#"{"code":200,"msg":"申请已提交，等待主理人审核","data":{"state":"pending"}}"#.utf8)
        let client = ClubGapClient(baseURL: base, transport: recorder)
        _ = await client.perform(try applyCall(), token: "remap-1219-token", allowsPayout: false, allowsMerchantWrite: false)
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/club/join")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let object = try XCTUnwrap(try JSONSerialization.jsonObject(with: try XCTUnwrap(request.httpBody)) as? [String: Any])
        XCTAssertEqual(Set(object.keys), ["id", "joinMessage"])
    }

    /// Success shape from ApiClubController.joinCore: AjaxResult.success(msg, {state: "pending"|"joined"}).
    func testApplyDecodesClubJoinPendingReply() async throws {
        let recorder = Recorder()
        recorder.reply = Data(#"{"code":200,"msg":"申请已提交，等待主理人审核","data":{"state":"pending"}}"#.utf8)
        let reply = await ClubGapClient(baseURL: base, transport: recorder)
            .perform(try applyCall(), token: "remap-1219-token", allowsPayout: false, allowsMerchantWrite: false)
        XCTAssertTrue(reply.sent)
        XCTAssertTrue(reply.succeeded)
        XCTAssertEqual(reply.code, 200)
        XCTAssertEqual(reply.message, "申请已提交，等待主理人审核")
    }

    /// Refusal shape from joinCore for an approval club with an empty message: AjaxResult.error(msg), code 500.
    func testApplyDecodesClubJoinRefusal() async throws {
        let recorder = Recorder()
        recorder.reply = Data(#"{"code":500,"msg":"请先给主理人写一句申请留言"}"#.utf8)
        let reply = await ClubGapClient(baseURL: base, transport: recorder)
            .perform(try applyCall(), token: "remap-1219-token", allowsPayout: false, allowsMerchantWrite: false)
        XCTAssertTrue(reply.sent)
        XCTAssertFalse(reply.succeeded)
        XCTAssertEqual(reply.code, 500)
        XCTAssertEqual(reply.message, "请先给主理人写一句申请留言")
    }

    // MARK: STALE rows: on chengyin master, not on production yet

    func testStaleReceiptRowsAreNewBackendOnlyAndStayClosed() {
        for path in ["/api/club/admission/receipt", "/api/club/roles/assign-receipt", "/api/club/roles/revoke-receipt"] {
            XCTAssertEqual(ChinaReviewedRouteCapability.mark(for: path), .newBackendOnly, path)
            XCTAssertFalse(ChinaReviewedRouteCapability.isBackendMissing(path), path)
            // Not production-live: the China production gate still refuses it until the deploy flips it.
            XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall(path), path)
        }
    }
}
