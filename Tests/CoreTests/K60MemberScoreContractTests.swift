import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the member score reads (receipt `docs/release/receipts/k60-contracts-c-r3.md`):
/// `api/member/reputation`, `api/orient/scoring/mine`, `api/orient/scoring/session/{id}`.
/// Drives the real `MemberScoreAppealListClient` through a recording transport. MP page `subpackageMember/appeal-mine`.
@MainActor final class K60MemberScoreContractTests: XCTestCase {
    private final class Recorder: HTTPTransport {
        var requests: [URLRequest] = []
        var replies: [String: Data] = [:]
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            return (replies[request.url?.lastPathComponent ?? ""] ?? Data(), 200)
        }
    }

    private struct Fixture {
        let context: RuntimeDependencyContext
        let approval: MemberScoreListApproval
        let client: MemberScoreAppealListClient
    }

    private func fixture(_ t: Recorder) throws -> Fixture {
        let context = RuntimeDependencyContext(market: .china, baseURL: URL(string: "https://score.test/")!, role: "player",
            session: try .init(accountID: 7, epoch: 1, namespace: "k60-score", token: "test-token", role: "player"))
        let approval = try MemberScoreListApproval(context: context, expiresAt: Date().addingTimeInterval(600),
                                                   capabilities: [.list, .sessionDetail, .reputation])
        let client = MemberScoreAppealListClient(approval: approval, transport: t, current: { context }, selected: { _ in approval })
        return Fixture(context: context, approval: approval, client: client)
    }

    private func envelope(_ data: String) -> Data {
        Data(("{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}").utf8)
    }

    private func queryNames(_ request: URLRequest) -> [String] {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [] }
        return (parts.queryItems ?? []).map(\.name)
    }

    func testReputationIsGetWithoutQueryAndDecodesStatus() async throws {
        let t = Recorder()
        t.replies["reputation"] = envelope(#"{"status":"restricted"}"#)
        let f = try fixture(t)
        let value = try await f.client.reputation()
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/member/reputation")
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "test-token")
        XCTAssertEqual(value, .restricted)
    }

    func testScoringMineIsGetWithPageNumPageSizeStatusAndDecodesRows() async throws {
        let t = Recorder()
        t.replies["mine"] = envelope(#"{"rows":[{"id":31,"sessionId":402,"topicId":12,"kind":"dispute","status":"open","topicName":"西溪湿地定向","nodeId":5,"createTime":"2026-11-27 10:15:00"}],"total":1}"#)
        let f = try fixture(t)
        let page = try await f.client.list(page: 1, filter: .active)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/orient/scoring/mine")
        XCTAssertEqual(queryNames(request), ["pageNum", "pageSize", "status"])
        let values = URLComponents(url: try XCTUnwrap(request.url), resolvingAgainstBaseURL: false)?.queryItems?.map(\.value)
        XCTAssertEqual(values, ["1", "50", "open"])
        XCTAssertEqual(page.total, 1)
        let row = try XCTUnwrap(page.rows.first)
        XCTAssertEqual(row.recordID, 31)
        XCTAssertEqual(row.sessionID, 402)
        XCTAssertEqual(row.topicID, 12)
        XCTAssertEqual(row.kind, .dispute)
        XCTAssertEqual(row.status, .open)
        XCTAssertEqual(row.title, "西溪湿地定向")
        XCTAssertEqual(row.nodeID, 5)
        XCTAssertEqual(row.createTime, "2026-11-27 10:15:00")
        XCTAssertTrue(row.canReadSession)
    }

    func testScoringMineAllFilterSendsNoStatus() async throws {
        let t = Recorder()
        t.replies["mine"] = envelope(#"{"rows":[],"total":0}"#)
        let f = try fixture(t)
        let page = try await f.client.list()
        XCTAssertEqual(queryNames(try XCTUnwrap(t.requests.first)), ["pageNum", "pageSize"])
        XCTAssertEqual(page.total, 0)
        XCTAssertTrue(page.rows.isEmpty)
    }

    func testScoringSessionIsGetByIDAndDecodesOwnRecordAndExactTotal() async throws {
        let t = Recorder()
        t.replies["mine"] = envelope(#"{"rows":[{"id":31,"sessionId":402,"topicId":12,"kind":"appeal","status":"accepted","topicName":"西溪湿地定向"}],"total":1}"#)
        t.replies["402"] = envelope(#"{"sessionId":"402","topicId":"12","totalCenti":"128550","appeals":[{"id":"31","memberId":"7","sessionId":"402","status":1,"resolutionNote":"打卡点已补录"}],"disputes":[]}"#)
        let f = try fixture(t)
        let page = try await f.client.list(filter: .decided)
        let row = try XCTUnwrap(page.rows.first)
        let detail = try await f.client.detail(row)
        XCTAssertEqual(t.requests.count, 2)
        let request = try XCTUnwrap(t.requests.last)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/orient/scoring/session/402")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(detail.status, .accepted)
        XCTAssertEqual(detail.resolutionNote, "打卡点已补录")
        XCTAssertEqual(detail.totalCenti, 128550)
    }
}
