import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins (receipt `docs/release/receipts/k60-contracts-r3.md`, slice 13): the circle-theme
/// session routes of MP `pages/play/circle/index` (open / join / record / answer, plus the organiser's
/// `instance/configure`), the analytics batch (`utils/analytics.js postBatch`), and the city-node reads and
/// favorite toggle of MP `pages/mylike/mylike` and the map. Drives the real `PlayExperienceService`,
/// `PlayerGapService` and `SearchMapService` through recording transports. No money route; dummy tokens only.
@MainActor final class K60CircleThemeCityNodeContractTests: XCTestCase {
    private final class CircleNodeRecorder: HTTPTransport {
        var requests: [URLRequest] = []
        var reply = Data(#"{"code":200,"msg":"ok","data":null}"#.utf8)
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, 200) }
    }

    private let circleBase = URL(string: "https://circle.example.test/prod-api")!
    private let circleToken = "k60-circle-test-token"

    private func playService(_ t: CircleNodeRecorder) throws -> PlayExperienceService {
        PlayExperienceService(configuration: try APIConfiguration(baseURL: circleBase), transport: t, enabled: [.circle, .reads])
    }

    private func gapService(_ t: CircleNodeRecorder) -> PlayerGapService {
        PlayerGapService(baseURL: URL(string: "https://gap.example.test/")!, accountID: 7, token: { "k60-gap-test-token" }, transport: t)
    }

    private func envelope(_ data: String) -> Data {
        Data(("{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}").utf8)
    }

    private func jsonBody(_ request: URLRequest) throws -> [String: Any] {
        let body = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
    }

    private func queryItems(_ request: URLRequest) -> [String: String] {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [:] }
        var result: [String: String] = [:]
        for item in parts.queryItems ?? [] { result[item.name] = item.value ?? "" }
        return result
    }

    // MARK: circle theme

    func testCircleSessionOpenIsPostJSONWithTopicIDAndReturnsSessionID() async throws {
        let t = CircleNodeRecorder()
        t.reply = envelope(#"{"id":"cs_8801","themeCode":"friends","status":"OPEN","inviteCode":"K7Q2"}"#)
        let sessionID = try await playService(t).circleOpen(topicID: 7901, inviteCode: nil, token: circleToken)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(t.requests.count, 1)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/circle-theme/session")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), circleToken)
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["topicId"])
        XCTAssertEqual(body["topicId"] as? Int, 7901)
        XCTAssertEqual(sessionID, "cs_8801")
    }

    func testCircleSessionJoinIsPostJSONWithTrimmedUppercasedInviteCode() async throws {
        let t = CircleNodeRecorder()
        t.reply = envelope(#"{"sessionId":8802,"themeCode":"DATE","status":"OPEN"}"#)
        let sessionID = try await playService(t).circleOpen(topicID: 7901, inviteCode: "  k7q2 ", token: circleToken)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/circle-theme/session/join")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["inviteCode"])
        XCTAssertEqual(body["inviteCode"] as? String, "K7Q2")
        XCTAssertNil(body["topicId"])
        XCTAssertEqual(sessionID, "8802")
    }

    func testCircleSessionRecordIsPostJSONWithSessionOfferAndTrimmedNote() async throws {
        let t = CircleNodeRecorder()
        try await playService(t).circleWrite(sessionID: "cs_8801", intent: .record(offerID: "3301", note: "  拿铁不加糖 "), token: circleToken)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/circle-theme/session/record")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["sessionId", "offerId", "note"])
        XCTAssertEqual(body["sessionId"] as? String, "cs_8801")
        XCTAssertEqual(body["offerId"] as? Int, 3301)
        XCTAssertEqual(body["note"] as? String, "拿铁不加糖")
    }

    func testCircleSessionAnswerIsPostJSONWithSessionStageAndTrimmedValue() async throws {
        let t = CircleNodeRecorder()
        try await playService(t).circleWrite(sessionID: "cs_8801", intent: .answer(stage: "PRE_WISH", value: " 一起看日落 "), token: circleToken)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/circle-theme/session/answer")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["sessionId", "stage", "value"])
        XCTAssertEqual(body["stage"] as? String, "PRE_WISH")
        XCTAssertEqual(body["value"] as? String, "一起看日落")
    }

    func testCircleCardDecodesTheRecordsAndAnswersTheWritesAreConfirmedBy() throws {
        let raw = try JSONDecoder().decode(PlayWireValue.self, from: Data(#"{"id":"cs_8801","themeCode":"friends","status":"OPEN","recordedMerchantCount":0,"records":[{"offerId":3301,"note":"拿铁不加糖"}],"answers":[{"answerStage":"PRE_WISH","answerValue":"一起看日落"}],"memoryLines":["第一站：湖滨咖啡"]}"#.utf8))
        let card = try PlayCircleCard(raw, expectedSessionID: "cs_8801")
        XCTAssertEqual(card.themeCode, "FRIENDS")
        XCTAssertEqual(card.status, "OPEN")
        XCTAssertEqual(card.memoryLines, ["第一站：湖滨咖啡"])
        XCTAssertEqual(card.stages, ["PRE_WISH"])
        XCTAssertTrue(card.confirms(.record(offerID: "3301", note: "")))
        XCTAssertTrue(card.confirms(.answer(stage: "PRE_WISH", value: " 一起看日落 ")))
        XCTAssertFalse(card.confirms(.record(offerID: "3302", note: "")))
    }

    func testCircleInstanceConfigureIsPostJSONWithTopicCandidateCodesAndEmptyScope() async throws {
        let t = CircleNodeRecorder()
        t.reply = envelope(#"{"topicId":7901,"candidateCodes":["FRIENDS","DATE"]}"#)
        let reply = await gapService(t).configureCircleInstance(topicID: 7901, candidateCodes: ["FRIENDS", "DATE"])
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/circle-theme/instance/configure")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["topicId", "candidateCodes", "scope"])
        XCTAssertEqual(body["topicId"] as? Int, 7901)
        XCTAssertEqual(body["candidateCodes"] as? [String], ["FRIENDS", "DATE"])
        XCTAssertEqual(body["scope"] as? String, "")
        guard case .ok(let data, _) = reply else { return XCTFail("expected ok") }
        XCTAssertEqual(data["topicId"].integer, 7901)
    }

    func testCircleInstanceConfigureWithoutCandidatesSendsNothing() async throws {
        let t = CircleNodeRecorder()
        let reply = await gapService(t).configureCircleInstance(topicID: 7901, candidateCodes: [])
        XCTAssertEqual(reply, .unknown)
        XCTAssertTrue(t.requests.isEmpty)
    }

    // MARK: analytics

    func testAnalyticsBatchIsPostJSONWithEventsArrayOfTwelveKeysAndCountsAccepted() async throws {
        let t = CircleNodeRecorder()
        t.reply = envelope(#"{"accepted":2}"#)
        let first = AnalyticsQueuedEvent(eventName: "page_view", anonymousId: "anon-k60-1", actorScope: "PLAYER", sessionId: "sess-k60-1", source: "ios",
                                         pagePath: "pages/play/circle/index", bizType: "topic", bizId: 7901, cityCode: "330100",
                                         propertiesJson: "{}", idempotencyKey: "idem-k60-1", occurredAt: "2026-11-29T08:00:00Z")
        let second = AnalyticsQueuedEvent(eventName: "circle_open", anonymousId: "anon-k60-1", actorScope: "PLAYER", sessionId: "sess-k60-1", source: "ios",
                                          pagePath: "pages/play/circle/index", bizType: "topic", bizId: nil, cityCode: "330100",
                                          propertiesJson: "{\"theme\":\"FRIENDS\"}", idempotencyKey: "idem-k60-2", occurredAt: "2026-11-29T08:00:05Z")
        let accepted = await gapService(t).postAnalyticsBatch([first, second])
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/analytics/events/batch")
        let body = try jsonBody(request)
        // r17-L04: the batch also carries the send time so the server can correct clock skew.
        XCTAssertEqual(Set(body.keys), ["events", "clientNowAtSend"])
        let events = try XCTUnwrap(body["events"] as? [[String: Any]])
        XCTAssertEqual(events.count, 2)
        let row = try XCTUnwrap(events.first)
        XCTAssertEqual(Set(row.keys), ["eventName", "anonymousId", "actorScope", "sessionId", "source", "pagePath", "bizType", "bizId", "cityCode", "propertiesJson", "idempotencyKey", "occurredAt"])
        XCTAssertEqual(row["bizId"] as? Int, 7901)
        XCTAssertTrue(events[1]["bizId"] is NSNull)
        XCTAssertEqual(accepted, .settled)
    }

    func testAnalyticsBatchWithPartialAcceptanceIsNotConfirmed() async throws {
        let t = CircleNodeRecorder()
        t.reply = envelope(#"{"accepted":1}"#)
        let only = AnalyticsQueuedEvent(eventName: "page_view", anonymousId: "anon-k60-2", actorScope: "GUEST", sessionId: "sess-k60-2", source: "ios",
                                        pagePath: "pages/index/index", bizType: "", bizId: nil, cityCode: "",
                                        propertiesJson: "{}", idempotencyKey: "idem-k60-3", occurredAt: "2026-11-29T08:01:00Z")
        let accepted = await gapService(t).postAnalyticsBatch([only, only])
        XCTAssertEqual(t.requests.count, 1)
        XCTAssertEqual(accepted, .refused(unsupportedEvent: nil))
    }

    // MARK: city nodes

    func testCityNodesIsGetWithCenterRadiusKeywordAndDecodesMapRows() async throws {
        let t = CircleNodeRecorder()
        t.reply = envelope(#"[{"poiId":501,"name":"湖滨咖啡","description":"西湖边的老店","lat":30.2592,"lng":120.1636,"radiusM":80,"tags":"咖啡,打卡","coverImg":"https://img.example.test/p501.jpg","distance":320.5,"status":1,"merchantId":88,"merchantName":"湖滨咖啡","templateId":73,"templateTitle":"寻香记","validationMethod":2,"favorited":true}]"#)
        let service = SearchMapService(configuration: try APIConfiguration(baseURL: URL(string: "https://map.example.test/")!), transport: t)
        let query = CityNodeSearchQuery(filter: GlobalSearchQuery(keyword: "咖啡"), area: try .manual(latitude: "30.25", longitude: "120.16"))
        let rows = try await service.cityNodes(query, token: "k60-map-test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/city/nodes")
        XCTAssertNil(request.httpBody)
        let items = queryItems(request)
        XCTAssertEqual(Set(items.keys), ["lat", "lng", "radius", "keyword"])
        XCTAssertEqual(items["radius"], "20000")
        XCTAssertEqual(items["keyword"], "咖啡")
        let row = try XCTUnwrap(rows.first)
        XCTAssertEqual(row.poiID, 501)
        XCTAssertEqual(row.name, "湖滨咖啡")
        XCTAssertEqual(row.radiusM, 80)
        XCTAssertEqual(row.imageURL, "https://img.example.test/p501.jpg")
        XCTAssertEqual(row.merchantID, 88)
        XCTAssertEqual(row.templateID, 73)
        XCTAssertEqual(row.validationMethod, 2)
        XCTAssertTrue(row.favorited)
        XCTAssertNotNil(row.coordinate)
    }

    func testCityNodeFavoritesIsGetWithoutQueryAndDecodesMyLikeRows() async throws {
        let t = CircleNodeRecorder()
        t.reply = envelope(#"[{"poiId":501,"name":"湖滨咖啡","address":"上城区湖滨路12号","coverImg":"https://img.example.test/p501.jpg"},{"poiId":"502","name":"断桥","address":null,"cover":"https://img.example.test/p502.jpg"},{"poiId":0,"name":"无效"}]"#)
        let rows = await gapService(t).favoriteCityNodes()
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/city/nodes/favorites")
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        let list = try XCTUnwrap(rows)
        XCTAssertEqual(list.map(\.id), [501, 502])
        XCTAssertEqual(list.first?.address, "上城区湖滨路12号")
        XCTAssertEqual(list.first?.cover, "https://img.example.test/p501.jpg")
        XCTAssertEqual(list.last?.cover, "https://img.example.test/p502.jpg")
    }

    func testCityNodeFavoriteToggleIsPostJSONEmptyBodyOnTheNodeAndReadsFavorited() async throws {
        let t = CircleNodeRecorder()
        t.reply = envelope(#"{"poiId":501,"favorited":false}"#)
        let favorited = await gapService(t).toggleCityNodeFavorite(poiID: 501)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/city/nodes/501/favorite")
        let body = try jsonBody(request)
        XCTAssertEqual(body.count, 0)
        XCTAssertEqual(favorited, false)
    }
}
