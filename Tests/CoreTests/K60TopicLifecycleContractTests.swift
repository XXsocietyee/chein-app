import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for topic author reads (receipt `docs/release/receipts/k60-contracts-d-r3.md`):
/// `api/topic/cancel_preview` and `api/topic/xp-budget` through `PublisherLifecycleHTTP`, and
/// `api/topic/free-explore/visit-config` (GET list + POST change) through `FreeExplorationVisitConfigService`.
/// Each drives the real Core client through a recording transport and pins method, parameter names and decoded fields.
@MainActor final class K60TopicLifecycleContractTests: XCTestCase {
    private final class LifecycleRecorder: HTTPTransport {
        var requests: [URLRequest] = []
        var reply = Data()
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, 200) }
    }

    private func multipartNames(_ request: URLRequest) -> [String] {
        let body = String(decoding: request.httpBody ?? Data(), as: UTF8.self)
        let marker = "Content-Disposition: form-data; name=\""
        return body.components(separatedBy: marker).dropFirst().compactMap { $0.components(separatedBy: "\"").first }
    }

    private func lifecycleClient(_ t: LifecycleRecorder) throws -> PublisherLifecycleHTTP {
        let config = try APIConfiguration(baseURL: URL(string: "https://topic-life.test/")!)
        let session = PublishingSession(namespace: "k60-topic-life", accountID: 7, epoch: UUID(), role: "member", region: .china)
        let credentials = try PublishingCredentials(session: session, token: "test-token")
        let grant = try OperationEndpointApproval(baseURL: config.baseURL, namespace: "k60-topic-life", accountID: 7,
                                                  paths: ["api/topic/cancel_preview", "api/topic/xp-budget"])
        return PublisherLifecycleHTTP(configuration: config, transport: t, grants: .init(reads: grant), credentials: { credentials })
    }

    // MARK: api/topic/cancel_preview

    func testCancelPreviewIsMultipartPostWithIDAndScopeAndDecodesPaidPlayers() async throws {
        let t = LifecycleRecorder()
        t.reply = Data(#"{"code":200,"msg":"ok","data":{"paidPlayers":6,"cancellationEpoch":2}}"#.utf8)
        let resource = try PublishedResource(kind: .topic, value: 4012)
        let paid = try await lifecycleClient(t).paidPlayers(resource, scope: "future")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(t.requests.count, 1)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/topic/cancel_preview")
        XCTAssertNil(request.url?.query)
        XCTAssertTrue((request.value(forHTTPHeaderField: "Content-Type") ?? "").hasPrefix("multipart/form-data; boundary="))
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "test-token")
        XCTAssertEqual(multipartNames(request), ["id", "scope"])
        XCTAssertTrue(String(decoding: request.httpBody ?? Data(), as: UTF8.self).contains("\r\n\r\n4012\r\n"))
        XCTAssertEqual(paid, 6)
    }

    func testCancelPreviewWithoutPaidPlayersIsIncompleteNotZero() async throws {
        let t = LifecycleRecorder()
        t.reply = Data(#"{"code":200,"msg":"ok","data":{"cancellationEpoch":2}}"#.utf8)
        let resource = try PublishedResource(kind: .topic, value: 4012)
        do {
            _ = try await lifecycleClient(t).paidPlayers(resource)
            XCTFail("a missing paidPlayers must not read as 0")
        } catch {
            XCTAssertEqual(error as? PublisherLifecycleError, .incomplete)
        }
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(multipartNames(request), ["id"])
    }

    // MARK: api/topic/xp-budget

    func testXPBudgetIsMultipartPostWithTopicIDAndDecodesPerNodeBudget() async throws {
        let t = LifecycleRecorder()
        t.reply = Data(#"{"code":200,"msg":"ok","data":{"budget":1200,"totalXp":1350,"over":true,"overBy":150,"remain":0,"perNode":[{"nodeId":31,"name":"外白渡桥","xp":500},{"nodeId":32,"name":"和平饭店","xp":850},{"nodeId":0,"name":"无效","xp":1}]}}"#.utf8)
        let budget = try await lifecycleClient(t).budget(topicID: 4012)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/topic/xp-budget")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(multipartNames(request), ["topic_id"])
        XCTAssertEqual(budget.budget, 1200)
        XCTAssertEqual(budget.totalXP, 1350)
        XCTAssertEqual(budget.over, true)
        XCTAssertEqual(budget.overBy, 150)
        XCTAssertEqual(budget.remain, 0)
        XCTAssertEqual(budget.nodes.map(\.id), [31, 32])
        XCTAssertEqual(budget.nodes.map(\.name), ["外白渡桥", "和平饭店"])
        XCTAssertEqual(budget.nodes.map(\.xp), [500, 850])
    }

    // MARK: api/topic/free-explore/visit-config

    private func visitService(_ t: LifecycleRecorder) throws -> FreeExplorationVisitConfigService {
        FreeExplorationVisitConfigService(configuration: try APIConfiguration(baseURL: URL(string: "https://visit.test/")!), transport: t,
                                          authorWrites: true, readsEnabled: true, token: { "test-token" })
    }

    func testVisitConfigReadIsGetWithTopicIDAndDecodesRows() async throws {
        let t = LifecycleRecorder()
        t.reply = Data(#"{"code":200,"msg":"ok","data":[{"nodeId":31,"name":"外白渡桥","chapterId":5,"visitCheck":"gps","visitRadius":400,"hasCoordinates":true},{"nodeId":32,"name":"和平饭店","chapterId":5,"visitCheck":"SCAN","visitRadius":null,"hasCoordinates":false}]}"#.utf8)
        let rows = try await visitService(t).load(topicID: 4012)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/topic/free-explore/visit-config")
        let items = URLComponents(url: try XCTUnwrap(request.url), resolvingAgainstBaseURL: false)?.queryItems ?? []
        XCTAssertEqual(items.map(\.name), ["topicId"])
        XCTAssertEqual(items.first?.value, "4012")
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(rows.map(\.id), [31, 32])
        XCTAssertEqual(rows[0].name, "外白渡桥")
        XCTAssertEqual(rows[0].chapterID, 5)
        XCTAssertEqual(rows[0].visitCheck, .gps)
        XCTAssertEqual(rows[0].visitRadius, 400)
        XCTAssertTrue(rows[0].hasCoordinates)
        XCTAssertEqual(rows[1].visitCheck, .scan)
        XCTAssertNil(rows[1].visitRadius)
        XCTAssertFalse(rows[1].hasCoordinates)
    }

    func testVisitConfigWriteIsJSONPostWithNodeCheckAndRadius() async throws {
        let t = LifecycleRecorder()
        t.reply = Data(#"{"code":200,"msg":"ok","data":null}"#.utf8)
        let current = try FreeExplorationVisitConfigRow(raw: try JSONDecoder().decode(PlayWireValue.self, from: Data(#"{"nodeId":31,"name":"外白渡桥","chapterId":5,"visitCheck":"GPS","visitRadius":300,"hasCoordinates":true}"#.utf8)))
        let change = try FreeExplorationVisitConfigChange(nodeID: 31, visitCheck: .gps, visitRadius: 500)
        try await visitService(t).save(change, current: current)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/topic/free-explore/visit-config")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try XCTUnwrap(try JSONSerialization.jsonObject(with: try XCTUnwrap(request.httpBody)) as? [String: Any])
        XCTAssertEqual(Set(body.keys), ["nodeId", "visitCheck", "visitRadius"])
        XCTAssertEqual((body["nodeId"] as? NSNumber)?.intValue, 31)
        XCTAssertEqual(body["visitCheck"] as? String, "GPS")
        XCTAssertEqual((body["visitRadius"] as? NSNumber)?.intValue, 500)
    }
}
