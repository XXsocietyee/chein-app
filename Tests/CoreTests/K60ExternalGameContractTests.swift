import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the external-game domain (receipt `docs/release/receipts/k60-contracts-r3.md`, slice 4).
/// Drives `ExternalGameReviewClient` through a recording transport and pins the HTTP method, the query/body
/// parameter names and the fields decoded from a realistic fixture. Paid orders are not sent here (money switch).
final class K60ExternalGameContractTests: XCTestCase {
    private final class Recorder: HTTPTransport {
        var requests: [URLRequest] = []
        var replies: [String] = []
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            let next = replies.isEmpty ? "{\"code\":500}" : replies.removeFirst()
            return (Data(next.utf8), 200)
        }
    }

    private func client(_ t: Recorder) throws -> ExternalGameReviewClient {
        let configuration = try APIConfiguration(baseURL: URL(string: "https://example.test/")!)
        return ExternalGameReviewClient(configuration: configuration, transport: t, nowMillis: { 1_700_000_000_000 }, entropy: { "k60abcd1" })
    }

    private func queryNames(_ request: URLRequest) -> Set<String> {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [] }
        return Set((parts.queryItems ?? []).map(\.name))
    }

    private func jsonBody(_ request: URLRequest) throws -> [String: Any] {
        let body = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
    }

    private func envelope(_ data: String) -> String { "{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}" }

    private let fixtureSha = String(repeating: "b", count: 64)

    private let monetizationJSON = #"{"gameId":"rpg.one","gameName":"Lantern Riddles","pricingMode":"FREE","priceFen":0,"currency":"CNY","creatorShareBps":7000,"channelFeeBearer":0,"trafficRewardMode":"POINTS","rewardPerPlayPoints":5,"rewardPerPlayFen":0,"dailyUserCap":3,"dailyGameCap":200,"minDurationMs":5000,"reviewStatus":"APPROVED","reviewNote":null,"entitled":true,"isOwner":true,"moneyGateOpen":false}"#

    func testCatalogIsGetWithLimitThenCursorAndDecodesApprovedFacts() async throws {
        let t = Recorder()
        let c = try client(t)
        t.replies = [
            envelope("{\"items\":[{\"submissionId\":\"9\",\"gameId\":\"rpg.one\",\"version\":\"1.2.0\",\"name\":\"Lantern Riddles\",\"author\":\"阿青\",\"summary\":\"Solve riddles at five lanterns\",\"contentRating\":\"ALL\",\"permissions\":[\"haptic\"],\"allowedDomains\":[],\"sha256\":\"\(fixtureSha)\",\"monetization\":\"NONE\",\"packageBytes\":204800,\"fileCount\":12,\"downloadPath\":\"/api/external-game/catalog/rpg.one/package?t=1\",\"downloadExpiresAt\":\"2026-11-29 12:00:00\"}],\"hasMore\":true,\"nextCursor\":\"c1\"}"),
            envelope("{\"items\":[{\"submissionId\":\"10\",\"gameId\":\"maze.two\",\"version\":\"0.9.1\",\"name\":\"Alley Maze\",\"contentRating\":\"ALL\",\"sha256\":\"\(fixtureSha)\"}],\"hasMore\":false,\"nextCursor\":null}")
        ]
        let read = await c.catalog(token: "game-token")
        XCTAssertEqual(t.requests.count, 2)
        let first = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(first.httpMethod, "GET")
        XCTAssertEqual(first.url?.path, "/api/external-game/catalog")
        XCTAssertEqual(queryNames(first), ["limit"])
        XCTAssertEqual(queryNames(t.requests[1]), ["limit", "cursor"])
        guard case .loaded(let items) = read else { return XCTFail("expected a loaded catalog") }
        XCTAssertEqual(items.count, 2)
        XCTAssertEqual(items[0].submissionID, "9")
        XCTAssertEqual(items[0].gameID, "rpg.one")
        XCTAssertEqual(items[0].version, "1.2.0")
        XCTAssertEqual(items[0].author, "阿青")
        XCTAssertEqual(items[0].summary, "Solve riddles at five lanterns")
        XCTAssertEqual(items[0].permissions, ["haptic"])
        XCTAssertEqual(items[0].monetization, "NONE")
        XCTAssertEqual(items[0].packageBytes, 204_800)
        XCTAssertEqual(items[0].fileCount, 12)
        XCTAssertEqual(items[0].downloadExpiresAt, "2026-11-29 12:00:00")
        XCTAssertEqual(items[1].name, "Alley Maze")
        XCTAssertNil(items[1].author)
    }

    func testCreatorSummaryIsGetWithoutQueryAndDecodesTotalsGatesAndConfigs() async throws {
        let t = Recorder()
        let c = try client(t)
        t.replies = [envelope("{\"paidOrders\":4,\"grossSalesFen\":3960,\"creatorSalesNetFen\":2772,\"trafficValidPlays\":57,\"trafficSettledPoints\":285,\"trafficSettledFen\":0,\"moneyGateOpen\":false,\"payoutGateOpen\":false,\"configs\":[" + monetizationJSON + "]}")]
        let summary = await c.creatorSummary(token: "game-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/external-game/creator/summary")
        XCTAssertNil(request.url?.query)
        let value = try XCTUnwrap(summary)
        XCTAssertEqual(value.paidOrders, 4)
        XCTAssertEqual(value.grossSalesFen, 3960)
        XCTAssertEqual(value.creatorSalesNetFen, 2772)
        XCTAssertEqual(value.trafficValidPlays, 57)
        XCTAssertEqual(value.trafficSettledPoints, 285)
        XCTAssertFalse(value.moneyGateOpen)
        XCTAssertFalse(value.payoutGateOpen)
        XCTAssertEqual(value.configs.count, 1)
        XCTAssertEqual(value.configs.first?.trafficRewardMode, "POINTS")
    }

    func testEntitlementsMineIsGetWithoutQueryAndDecodesOrders() async throws {
        let t = Recorder()
        let c = try client(t)
        t.replies = [envelope(#"{"items":[{"gameId":"rpg.one","gameName":"Lantern Riddles","version":"1.2.0","orderNo":"EGO20261128001","status":"ACTIVE"},{"gameId":"maze.two","orderNo":"EGO20261128002"}]}"#)]
        let rows = await c.myEntitlements(token: "game-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/external-game/entitlements/mine")
        XCTAssertNil(request.url?.query)
        let items = try XCTUnwrap(rows)
        XCTAssertEqual(items.count, 1)
        XCTAssertEqual(items.first?.gameID, "rpg.one")
        XCTAssertEqual(items.first?.gameName, "Lantern Riddles")
        XCTAssertEqual(items.first?.version, "1.2.0")
        XCTAssertEqual(items.first?.orderNo, "EGO20261128001")
        XCTAssertEqual(items.first?.status, "ACTIVE")
    }

    func testSessionsStartIsPostJSONWithGameNodeTopicActivityAndDecodesTicket() async throws {
        let t = Recorder()
        let c = try client(t)
        t.replies = [envelope(#"{"sessionId":"EGS_abc","gameId":"rpg.one","nodeId":501,"nonce":"n-123","issuedAtMs":1700000000000,"sessionSignature":"sig-xyz"}"#)]
        let ticket = await c.startSession(gameID: "rpg.one", nodeID: 501, topicID: 12, activityID: 5001, token: "game-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/external-game/sessions/start")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["gameId", "nodeId", "topicId", "activityId"])
        let value = try XCTUnwrap(ticket)
        XCTAssertEqual(value.sessionID, "EGS_abc")
        XCTAssertEqual(value.gameID, "rpg.one")
        XCTAssertEqual(value.nodeID, 501)
        XCTAssertEqual(value.nonce, "n-123")
        XCTAssertEqual(value.issuedAtMs, 1_700_000_000_000)
        XCTAssertEqual(value.sessionSignature, "sig-xyz")
    }

    func testNodeBindingIsPutJSONWithGameMinScoreRequirePassAndDeleteWithoutBody() async throws {
        let t = Recorder()
        let c = try client(t)
        t.replies = [envelope("{}"), envelope("{}")]
        let bound = await c.bindNode(nodeID: 501, gameID: "rpg.one", minScore: 60, requirePass: true, token: "game-token")
        let unbound = await c.unbindNode(nodeID: 501, token: "game-token")
        XCTAssertTrue(bound)
        XCTAssertTrue(unbound)
        XCTAssertEqual(t.requests.count, 2)
        let put = t.requests[0]
        XCTAssertEqual(put.httpMethod, "PUT")
        XCTAssertEqual(put.url?.path, "/api/external-game/nodes/501/binding")
        let body = try jsonBody(put)
        XCTAssertEqual(Set(body.keys), ["gameId", "minScore", "requirePass"])
        XCTAssertEqual(body["minScore"] as? Int, 60)
        let delete = t.requests[1]
        XCTAssertEqual(delete.httpMethod, "DELETE")
        XCTAssertEqual(delete.url?.path, "/api/external-game/nodes/501/binding")
        XCTAssertNil(delete.httpBody)
    }

    func testMonetizationIsGetThenPutJSONWithPricingRewardBearerRequestID() async throws {
        let t = Recorder()
        let c = try client(t)
        t.replies = [envelope(monetizationJSON), envelope(monetizationJSON)]
        let read = await c.monetizationConfig(gameID: "rpg.one", token: "game-token")
        let saved = await c.saveMonetizationConfig(gameID: "rpg.one", pricingMode: "FREE", priceFen: 0, trafficRewardMode: "POINTS", requestID: "egm-k60abcd1", token: "game-token")
        XCTAssertEqual(t.requests.count, 2)
        let get = t.requests[0]
        XCTAssertEqual(get.httpMethod, "GET")
        XCTAssertEqual(get.url?.path, "/api/external-game/catalog/rpg.one/monetization")
        XCTAssertNil(get.url?.query)
        let put = t.requests[1]
        XCTAssertEqual(put.httpMethod, "PUT")
        XCTAssertEqual(put.url?.path, "/api/external-game/catalog/rpg.one/monetization")
        XCTAssertEqual(Set(try jsonBody(put).keys), ["pricingMode", "priceFen", "trafficRewardMode", "channelFeeBearer", "requestId"])
        let value = try XCTUnwrap(read)
        XCTAssertEqual(value.gameID, "rpg.one")
        XCTAssertEqual(value.gameName, "Lantern Riddles")
        XCTAssertEqual(value.pricingMode, "FREE")
        XCTAssertEqual(value.creatorShareBps, 7000)
        XCTAssertEqual(value.rewardPerPlayPoints, 5)
        XCTAssertEqual(value.reviewStatus, "APPROVED")
        XCTAssertTrue(value.isOwner)
        XCTAssertFalse(value.moneyGateOpen)
        XCTAssertEqual(saved, value)
    }
}
