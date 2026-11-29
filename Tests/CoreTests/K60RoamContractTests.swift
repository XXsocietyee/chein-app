import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for `api/roam/*` and `api/personal-exploration-export/*`
/// (receipt `docs/release/receipts/k60-contracts-d-r3.md`).
@MainActor final class K60RoamContractTests: XCTestCase {
    private final class RoamRecorder: HTTPTransport {
        var requests: [URLRequest] = []
        var replies: [Data] = []
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            return (replies.isEmpty ? Data() : replies.removeFirst(), 200)
        }
    }

    private let roamBase = URL(string: "https://roam.test/")!

    private func roamQueryNames(_ request: URLRequest) -> Set<String> {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [] }
        return Set((parts.queryItems ?? []).map(\.name))
    }

    private func roamBodyKeys(_ request: URLRequest) throws -> Set<String> {
        let body = try XCTUnwrap(request.httpBody)
        let object = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        return Set(object.keys)
    }

    // MARK: RoamExperienceService

    func testShopStreakBadgeIsGetWithoutQueryAndDecodesBadge() async throws {
        let t = RoamRecorder()
        t.replies = [Data(#"{"code":200,"msg":"ok","data":{"code":"SHOP_STREAK_3","name":"三店连游","statement":"Visited 3 partner shops in a row","iconUrl":"https://cdn.roam.test/badge/shop3.png","threshold":3}}"#.utf8)]
        let service = RoamExperienceService(configuration: try APIConfiguration(baseURL: roamBase), transport: t)
        let result = try await service.shopBadge(token: "test-token")
        let badge = try XCTUnwrap(result)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/roam/badge/shop-streak")
        XCTAssertEqual(roamQueryNames(request), [])
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(badge.code, "SHOP_STREAK_3")
        XCTAssertEqual(badge.name, "三店连游")
        XCTAssertEqual(badge.statement, "Visited 3 partner shops in a row")
        XCTAssertEqual(badge.iconUrl, "https://cdn.roam.test/badge/shop3.png")
        XCTAssertEqual(badge.threshold, 3)
    }

    // MARK: RoamPrivateToolsService (personal exploration export)

    private let exportSnapshotID = String(repeating: "a", count: 64)
    private let exportCursor0 = "c" + String(repeating: "0", count: 47)
    private let exportCursor1 = "c" + String(repeating: "1", count: 47)

    private func exportSnapshotFields() -> String {
        #""format":"chengyin-exploration-export-v1","timeZone":"Asia/Shanghai","snapshotId":"\#(exportSnapshotID)","startDate":"2026-09-20","endDateExclusive":"2026-10-20","asOfMs":1792382400000,"expiresAtMs":1792468800000,"upperRecordId":"903","expectedRows":3,"pageSize":2"#
    }

    private func exportRow(_ id: String, _ at: String, title: String) -> String {
        #"{"recordId":"\#(id)","completedAt":"\#(at)","routeVersion":"4","elapsedSeconds":60,"routeAvailability":"AVAILABLE","routeTitle":"\#(title)"}"#
    }

    func testExportPrepareIsJSONPostWithRangeAndPageSizeAndDecodesSnapshot() async throws {
        let t = RoamRecorder()
        t.replies = [Data(#"{"code":200,"data":{\#(exportSnapshotFields()),"cursor":"\#(exportCursor0)"}}"#.utf8)]
        let tools = RoamPrivateToolsService(configuration: try APIConfiguration(baseURL: roamBase), transport: t)
        let start = try await tools.prepareExport(.init(startDate: "2026-09-20", endDateExclusive: "2026-10-20", pageSize: 2), token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/personal-exploration-export/prepare")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(try roamBodyKeys(request), ["startDate", "endDateExclusive", "pageSize"])
        XCTAssertEqual(start.snapshot.snapshotID, exportSnapshotID)
        XCTAssertEqual(start.snapshot.startDate, "2026-09-20")
        XCTAssertEqual(start.snapshot.endDateExclusive, "2026-10-20")
        XCTAssertEqual(start.snapshot.asOfMs, 1792382400000)
        XCTAssertEqual(start.snapshot.expiresAtMs, 1792468800000)
        XCTAssertEqual(start.snapshot.upperRecordID, "903")
        XCTAssertEqual(start.snapshot.expectedRows, 3)
        XCTAssertEqual(start.snapshot.pageSize, 2)
        XCTAssertEqual(start.cursor, exportCursor0)
        XCTAssertEqual(start.offset, 0)
        XCTAssertFalse(start.complete)
    }

    func testExportPageIsJSONPostWithCursorAndDecodesRecords() async throws {
        let t = RoamRecorder()
        t.replies = [
            Data(#"{"code":200,"data":{\#(exportSnapshotFields()),"cursor":"\#(exportCursor0)"}}"#.utf8),
            Data(#"{"code":200,"data":{\#(exportSnapshotFields()),"cursor":"\#(exportCursor0)","offset":0,"items":[\#(exportRow("903", "2026-10-18T19:42:10.120+08:00", title: "老城墙夜行")),\#(exportRow("877", "2026-10-09T09:05:00.000+08:00", title: "River loop"))],"complete":false,"state":"MORE","nextCursor":"\#(exportCursor1)","emittedRows":2}}"#.utf8)
        ]
        let tools = RoamPrivateToolsService(configuration: try APIConfiguration(baseURL: roamBase), transport: t)
        let start = try await tools.prepareExport(.init(startDate: "2026-09-20", endDateExclusive: "2026-10-20", pageSize: 2), token: "test-token")
        let chunk = try await tools.exportPage(start, token: "test-token")
        XCTAssertEqual(t.requests.count, 2)
        let request = t.requests[1]
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/personal-exploration-export/page")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(try roamBodyKeys(request), ["cursor"])
        XCTAssertEqual(chunk.state, .more)
        XCTAssertEqual(chunk.items.count, 2)
        XCTAssertEqual(chunk.items[0].recordID, "903")
        XCTAssertEqual(chunk.items[0].completedAt, "2026-10-18T19:42:10.120+08:00")
        XCTAssertEqual(chunk.items[0].routeVersion, "4")
        XCTAssertEqual(chunk.items[0].elapsedSeconds, 60)
        XCTAssertTrue(chunk.items[0].routeAvailable)
        XCTAssertEqual(chunk.items[0].routeTitle, "老城墙夜行")
        XCTAssertEqual(chunk.items[1].routeTitle, "River loop")
        XCTAssertEqual(chunk.checkpoint.cursor, exportCursor1)
        XCTAssertEqual(chunk.checkpoint.offset, 2)
        XCTAssertFalse(chunk.restartRequired)
        XCTAssertNotNil(chunk.data)
    }
}
