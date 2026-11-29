import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for `api/roam/passport/*` through the real `RoamPassportHistoryReader`
/// (receipt `docs/release/receipts/k60-contracts-d-r3.md`, slice 12).
@MainActor final class K60RoamPassportContractTests: XCTestCase {
    private final class PassportK60Recorder: HTTPTransport {
        var requests: [URLRequest] = []
        var replies: [Data] = []
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            return (replies.isEmpty ? Data() : replies.removeFirst(), 200)
        }
    }

    private let passportBase = URL(string: "https://passport.test/native")!

    private func passportReader(_ wire: PassportK60Recorder) throws -> RoamPassportHistoryReader {
        let context = RuntimeDependencyContext(market: .china, baseURL: passportBase, role: "player",
            session: try .init(accountID: 7, epoch: 1, namespace: "k60-passport", token: "test-token"))
        let approval = try OperationEndpointApproval(baseURL: passportBase, namespace: "k60-passport", accountID: 7,
                                                     paths: RoamPassportHistoryReadRoute.paths)
        let access = try RoamPassportHistoryReadAccess(context: context, approval: approval)
        let service = RoamPassportHistoryService(configuration: try APIConfiguration(baseURL: passportBase), transport: wire)
        return RoamPassportHistoryReader(service: service, current: { context }, viewerRevision: { 1 }, access: { _ in access })
    }

    private func passportQuery(_ request: URLRequest) -> [String: String] {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [:] }
        var values: [String: String] = [:]
        for item in parts.queryItems ?? [] { values[item.name] = item.value ?? "" }
        return values
    }

    private func assertPassportGet(_ request: URLRequest, path: String) {
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/native/" + path)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Accept"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "test-token")
    }

    func testPassportHistoryIsGetWithBeforeAndLimitAndDecodesLongIDRows() async throws {
        let wire = PassportK60Recorder()
        wire.replies = [Data(#"{"code":200,"msg":"ok","data":{"items":[{"sessionId":"9007199254740993","startedAt":1795000000000,"finishedAt":1795003600000,"distanceM":4210,"shops":3,"track":[[30.2590,120.1300],[30.2601,120.1322]]},{"sessionId":"9007199254740991","startedAt":1794900000000,"finishedAt":1794901800000,"distanceM":1200,"shops":0}],"hasMore":true,"nextBefore":"9007199254740991"}}"#.utf8)]
        let reader = try passportReader(wire)
        let page = try await reader.page(before: "9007199254740995")
        let request = try XCTUnwrap(wire.requests.first)
        assertPassportGet(request, path: "api/roam/passport/history")
        XCTAssertEqual(request.url?.query, "before=9007199254740995&limit=30")
        XCTAssertEqual(passportQuery(request), ["before": "9007199254740995", "limit": "30"])
        XCTAssertEqual(page.items.map(\.sessionID), ["9007199254740993", "9007199254740991"])
        XCTAssertTrue(page.hasMore)
        XCTAssertEqual(page.nextBefore, "9007199254740991")
        let first = try XCTUnwrap(page.items.first)
        XCTAssertEqual(first.startedAt, 1795000000000)
        XCTAssertEqual(first.finishedAt, 1795003600000)
        XCTAssertEqual(first.distanceM, 4210)
        XCTAssertEqual(first.shops, 3)
        XCTAssertEqual(first.track.count, 2)
        XCTAssertEqual(first.durationSeconds, 3600)
        XCTAssertEqual(page.items[1].track.count, 0)
    }

    func testPassportHistoryFirstPageSendsOnlyLimit() async throws {
        let wire = PassportK60Recorder()
        wire.replies = [Data(#"{"code":200,"data":{"items":[],"hasMore":false,"nextBefore":null}}"#.utf8)]
        let reader = try passportReader(wire)
        let page = try await reader.page(before: nil)
        let request = try XCTUnwrap(wire.requests.first)
        assertPassportGet(request, path: "api/roam/passport/history")
        XCTAssertEqual(passportQuery(request), ["limit": "30"])
        XCTAssertTrue(page.items.isEmpty)
        XCTAssertFalse(page.hasMore)
        XCTAssertNil(page.nextBefore)
    }

    func testPassportRecordIsGetWithSessionIDAndDecodesOneFact() async throws {
        let wire = PassportK60Recorder()
        wire.replies = [Data(#"{"code":200,"data":{"sessionId":"1834","startedAt":1795000000000,"finishedAt":1795002700000,"distanceM":2650,"shops":2,"track":[[30.2590,120.1300],[30.2610,120.1350],[30.2633,120.1381]]}}"#.utf8)]
        let reader = try passportReader(wire)
        let fact = try await reader.record(sessionID: "1834")
        let request = try XCTUnwrap(wire.requests.first)
        assertPassportGet(request, path: "api/roam/passport/record")
        XCTAssertEqual(passportQuery(request), ["sessionId": "1834"])
        XCTAssertEqual(fact.sessionID, "1834")
        XCTAssertEqual(fact.id, "server:1834")
        XCTAssertEqual(fact.distanceM, 2650)
        XCTAssertEqual(fact.distanceKM, 2.65)
        XCTAssertEqual(fact.shops, 2)
        XCTAssertEqual(fact.durationSeconds, 2700)
        XCTAssertEqual(fact.track.count, 3)
    }

    func testPassportSummaryIsBareGetAndDecodesServerTotals() async throws {
        let wire = PassportK60Recorder()
        wire.replies = [Data(#"{"code":200,"data":{"trips":12,"distanceM":38460,"days":9,"shops":17}}"#.utf8)]
        let reader = try passportReader(wire)
        let summary = try await reader.summary()
        let request = try XCTUnwrap(wire.requests.first)
        assertPassportGet(request, path: "api/roam/passport/summary")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(summary.trips, 12)
        XCTAssertEqual(summary.distanceM, 38460)
        XCTAssertEqual(summary.days, 9)
        XCTAssertEqual(summary.shops, 17)
        let shown = RoamHomeIndexPassportPresentation(server: summary)
        XCTAssertEqual(shown.tripsText, "12")
        XCTAssertEqual(shown.kilometersText, "38.5")
        XCTAssertEqual(shown.daysText, "9")
        XCTAssertEqual(shown.shopsText, "17")
    }
}
