import XCTest
@testable import QuestifyCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// G2-api-ops: operator-side request contracts pinned to the mini-program and backend.
private final class G2OpsRecordingTransport: HTTPTransport {
    var requests: [URLRequest] = []
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        return (Data(#"{"code":200,"data":{}}"#.utf8), 200)
    }
}

final class ParityG2ApiOpsTests: XCTestCase {
    private func queryItems(_ request: URLRequest) -> [String: String] {
        let items = URLComponents(url: request.url!, resolvingAgainstBaseURL: false)?.queryItems ?? []
        return Dictionary(uniqueKeysWithValues: items.map { ($0.name, $0.value ?? "") })
    }

    /// MP `pages/topic/pricing/index.js:333,354` sends `scope` so merchant staff resolve to the store owner.
    func testTopicPricingReadsForwardMerchantScope() async {
        let transport = G2OpsRecordingTransport()
        let service = PlayerContentGapService(baseURL: URL(string: "https://example.com")!, token: { "valid-token-123" }, transport: transport)
        _ = await service.fetchTopicPricingSaleStatus(topicID: 7, scope: "merchant")
        _ = await service.fetchTopicPricingSettlementPending(topicID: 7, scope: "MERCHANT")
        _ = await service.fetchTopicPricingSaleStatus(topicID: 7)
        _ = await service.fetchTopicPricingSettlementPending(topicID: 7, scope: "  ")
        XCTAssertEqual(transport.requests.map { $0.url?.path }, [
            "/api/topic/pricing/sale-status", "/api/topic/pricing/settlement-pending",
            "/api/topic/pricing/sale-status", "/api/topic/pricing/settlement-pending"
        ])
        XCTAssertEqual(queryItems(transport.requests[0]), ["topicId": "7", "scope": "MERCHANT"])
        XCTAssertEqual(queryItems(transport.requests[1]), ["topicId": "7", "scope": "MERCHANT"])
        XCTAssertEqual(queryItems(transport.requests[2]), ["topicId": "7"])
        XCTAssertEqual(queryItems(transport.requests[3]), ["topicId": "7"])
        XCTAssertTrue(transport.requests.allSatisfy { $0.httpMethod == "GET" })
    }

    /// MP `pages/coop/list/index.js:541`: the merchant operating view posts `{scope: "MERCHANT"}`; the player view posts `{}`.
    func testCoopReceivedRegistrationsForwardMerchantScope() async throws {
        let transport = G2OpsRecordingTransport()
        let service = try CooperationService(configuration: APIConfiguration(baseURL: URL(string: "https://example.com/test/")!), transport: transport)
        _ = try await service.registrations(token: "valid-token-123", scope: "MERCHANT")
        _ = try await service.registrations(token: "valid-token-123")
        _ = try await service.registrations(token: "valid-token-123", scope: "merchant-ish")
        XCTAssertEqual(transport.requests.map { $0.url?.path }, Array(repeating: "/test/api/coop/candidates/received", count: 3))
        let bodies = transport.requests.map { String(decoding: $0.httpBody ?? Data(), as: UTF8.self) }
        XCTAssertEqual(bodies, [#"{"scope":"MERCHANT"}"#, "{}", "{}"])
        XCTAssertTrue(transport.requests.allSatisfy { $0.httpMethod == "POST" && $0.value(forHTTPHeaderField: "Content-Type") == "application/json" })
    }

    /// MP `pages/coop/nearby/index.js:343`: `{topicId, longitude, latitude, scope?}`; scope only in the merchant view.
    func testInvitableRequestCarriesCoordinatesAndMerchantScope() throws {
        let point = try ChapterReplacementInvitationCoordinates(latitude: 31.25, longitude: 121.5)
        let merchant = try ChapterReplacementInvitationInvitableRequest(topicID: 70, coordinates: point, scope: .merchant).fields()
        XCTAssertEqual(merchant["topicId"], .integer(70))
        XCTAssertEqual(merchant["scope"], .string("MERCHANT"))
        XCTAssertNotNil(merchant["latitude"]); XCTAssertNotNil(merchant["longitude"])
        let personal = try ChapterReplacementInvitationInvitableRequest(topicID: 70).fields()
        XCTAssertEqual(Set(personal.keys), ["topicId"])
        XCTAssertFalse(CoopNearbyTopicContext(topicID: 70, topicName: "T").merchantScope)
        XCTAssertTrue(CoopNearbyTopicContext(topicID: 70, topicName: "T", merchantScope: true).merchantScope)
    }

    /// Coop workbench (merchant view): same `candidates/received` path, body `{scope: "MERCHANT"}`.
    func testCoopFlowMerchantRegistrationsReadCarriesScope() throws {
        XCTAssertEqual(CoopFlowRead.merchantRegistrations.path, CoopFlowRead.registrations.path)
        XCTAssertEqual(try CoopFlowRead.merchantRegistrations.body(), .object(["scope": .string("MERCHANT")]))
        XCTAssertEqual(try CoopFlowRead.registrations.body(), .object([:]))
        XCTAssertFalse(CoopFlowRead.merchantRegistrations.expectsArray)
    }

    /// MP coop-center `loadMoreRoutes`: `{items, hasMore, total}`; rows use the first-screen card filter.
    func testCoopCenterRecruitRoutesPageParsing() throws {
        let data = try JSONDecoder().decode(MerchantContentValue.self, from: Data(#"{"items":[{"id":11,"name":"Route A"},{"name":"no id"}],"hasMore":true,"total":23}"#.utf8))
        let page = try MerchantCoopCenterPlaza.page(data, now: Date(timeIntervalSince1970: 0))
        XCTAssertEqual(page.routes.map(\.id), ["11"])
        XCTAssertTrue(page.hasMore)
        XCTAssertEqual(page.total, 23)
        let missing = try JSONDecoder().decode(MerchantContentValue.self, from: Data(#"{"hasMore":false}"#.utf8))
        XCTAssertThrowsError(try MerchantCoopCenterPlaza.page(missing, now: Date()))
        XCTAssertEqual(MerchantCoopCenterPlaza.recruitRoutesPageSize, 10)
    }

    /// MP verify-records `todayView`: rows without `redemptionId` drop; topic → session grouping; China `HH:mm`.
    func testDeskArrivalsTodayGroupsLikeTheMiniProgram() throws {
        let json = #"{"redeemed":[{"redemptionId":"r1","topicId":5,"topicName":"Old town","activityId":9,"activityName":"Sat 10:00","chapterName":"Tea house","redeemedAt":"2026-11-30 10:05:00"},{"redemptionId":"r2","topicId":5,"topicName":"Old town","activityId":9,"activityName":"Sat 10:00"},{"redemptionId":"r3"},{"topicId":5}]}"#
        let value = try JSONDecoder().decode(MerchantBusinessValue.self, from: Data(json.utf8))
        let today = try XCTUnwrap(MerchantDeskArrivalsToday(data: value))
        XCTAssertEqual(today.total, 3)
        XCTAssertEqual(today.topics.map(\.id), ["5", "unknown"])
        XCTAssertEqual(today.topics[0].count, 2)
        XCTAssertEqual(today.topics[0].sessions.map(\.id), ["5:9"])
        XCTAssertEqual(today.topics[0].sessions[0].items.map(\.time), ["10:05", nil])
        XCTAssertNil(today.topics[1].title)
        XCTAssertEqual(today.topics[1].sessions.first?.id, "unknown:none")
        XCTAssertNil(MerchantDeskArrivalsToday(data: .object([:])))
        XCTAssertEqual(MerchantDeskArrivalsToday.path, "api/merchant/desk/arrivals/today")
    }

    /// MP coop/invite/index.js:865: the invite body carries `requestId`; the review never lists it.
    func testCoopInviteCarriesRequestIDButNotAsAReviewRow() throws {
        let invitation = try CoopFlowInvitation(kind: .merchant, recipient: CoopFlowIdentity(domain: .member, id: 2), topicID: 3,
                                                message: "Synthetic invitation", requestID: "req-g2-1")
        let operation = CoopFlowMutation.invite(invitation)
        let body = try operation.body()
        XCTAssertEqual(body["requestId"], .string("req-g2-1"))
        let review = try CoopFlowRequestReviewContext(operation: operation)
        XCTAssertFalse(review.rows.contains { $0.id == "requestId" })
        XCTAssertEqual(review.requestBody["requestId"], .string("req-g2-1"))
        XCTAssertThrowsError(try CoopFlowInvitation(kind: .merchant, recipient: CoopFlowIdentity(domain: .member, id: 2), topicID: 3,
                                                    message: "x", requestID: "bad id!"))
        let legacy = try CoopFlowInvitation(kind: .merchant, recipient: CoopFlowIdentity(domain: .member, id: 2), topicID: 3, message: "x")
        XCTAssertEqual(try CoopFlowMutation.invite(legacy).body()["requestId"], .null)
    }
}
