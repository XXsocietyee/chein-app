import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pin for `api/monthly-recap` (receipt `docs/release/receipts/k60-contracts-c-r3.md`).
/// Drives the real `RoamPassportToolsService` through a recording transport. MP page `subpackageTools/monthly-recap`
/// (list fields `title`, `dateText`; weekly bars from the per-kind count).
@MainActor final class K60MonthlyRecapContractTests: XCTestCase {
    private final class Recorder: HTTPTransport {
        var requests: [URLRequest] = []
        var reply = Data()
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, 200) }
    }

    /// 2026-11-29 12:00 UTC, so "2026-10" is a past month.
    private func service(_ t: Recorder) throws -> RoamPassportToolsService {
        RoamPassportToolsService(configuration: try APIConfiguration(baseURL: URL(string: "https://recap.test/")!), transport: t,
                                 now: { Date(timeIntervalSince1970: 1_795_953_600) })
    }

    private func envelope(_ data: String) -> Data {
        Data(("{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}").utf8)
    }

    private func queryNames(_ request: URLRequest) -> Set<String> {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [] }
        return Set((parts.queryItems ?? []).map(\.name))
    }

    func testMonthlyRecapIsGetWithMonthKindLimitAndDecodesCountsAndItems() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"month":"2026-10","kind":"routes","timeZone":"Asia/Shanghai","counts":{"routes":3,"places":11,"stamps":4},"items":[{"id":"9031","objectId":"77","title":"西湖环线","occurredAt":"2026-10-28 18:20:00"},{"id":9012,"objectId":81,"title":"运河夜跑","occurredAt":"2026-10-14 20:05:00"},{"id":"9003","title":null,"occurredAt":"2026-10-02 08:00:00"}],"hasMore":false,"nextBeforeId":null}"#)
        let page = try await service(t).monthlyRecap(RoamMonthlyRecapQuery(month: "2026-10"), token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/monthly-recap")
        XCTAssertEqual(queryNames(request), ["month", "kind", "limit"])
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(page.month, "2026-10")
        XCTAssertEqual(page.kind, .routes)
        XCTAssertEqual(page.counts, RoamRecapCounts(routes: 3, places: 11, stamps: 4))
        XCTAssertEqual(page.items.count, 3)
        XCTAssertEqual(page.items[0].id, "9031")
        XCTAssertEqual(page.items[0].objectID, "77")
        XCTAssertEqual(page.items[0].title, "西湖环线")
        XCTAssertEqual(page.items[0].dateText, "10/28")
        XCTAssertEqual(page.items[1].id, "9012")
        XCTAssertEqual(page.items[1].objectID, "81")
        XCTAssertNil(page.items[2].objectID)
        XCTAssertEqual(page.items[2].title, "")
        XCTAssertFalse(page.hasMore)
        XCTAssertNil(page.nextBeforeID)
        XCTAssertEqual(page.weeks.map(\.count), [1, 1, 0, 1, 0])
    }

    func testMonthlyRecapContinuationSendsBeforeIDAndDecodesNextCursor() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"month":"2026-10","kind":"places","timeZone":"Asia/Shanghai","counts":{"routes":3,"places":11,"stamps":4},"items":[{"id":"8800","objectId":"5501","title":"南山路书店","occurredAt":"2026-10-20 15:00:00"}],"hasMore":true,"nextBeforeId":"8800"}"#)
        let query = RoamMonthlyRecapQuery(month: "2026-10", kind: .places, beforeID: "8900")
        let page = try await service(t).monthlyRecap(query, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(queryNames(request), ["month", "kind", "limit", "beforeId"])
        XCTAssertEqual(page.kind, .places)
        XCTAssertTrue(page.hasMore)
        XCTAssertEqual(page.nextBeforeID, "8800")
        XCTAssertEqual(page.sourceBeforeID, "8900")
        XCTAssertTrue(page.weeks.isEmpty)
    }

    func testFutureMonthIsNotSent() async throws {
        let t = Recorder()
        do {
            _ = try await service(t).monthlyRecap(RoamMonthlyRecapQuery(month: "2027-01"), token: "test-token")
            XCTFail("a future month must be refused")
        } catch {
            XCTAssertEqual(error as? APIError, .invalidRequest)
        }
        XCTAssertTrue(t.requests.isEmpty)
    }
}
