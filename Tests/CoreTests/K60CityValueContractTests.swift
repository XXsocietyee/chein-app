import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins, slice 3: `api/city-value/visits*` (player city value visits).
/// Each test drives the real `CityPlayerValueService` (through its scoped transport) with a recording
/// transport and pins the method, the query or JSON body names and the decoded fields.
/// Receipt: `docs/release/receipts/k60-contracts-r3.md`. Hosts are `*.example.test`; tokens are dummies.
private final class K60CityValueRecorder: HTTPTransport {
    var requests: [URLRequest] = []
    var reply = Data()
    func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, 200) }
}

@available(macOS 14.0, *) @MainActor final class K60CityValueContractTests: XCTestCase {
    private let base = URL(string: "https://city.example.test/native")!
    private let watermark = String(repeating: "a", count: 64)

    private func capture() throws -> CityValueBoundedCapture {
        let board = CityReadBoard(gameId: "g", boardId: "b", regionId: "r", seasonId: "s", rulesReleaseId: "v", rulesHash: String(repeating: "a", count: 64), lifecycle: "FROZEN", title: "Fixture", revision: 1)
        let bounds = CityValueBoundedBounds(south: 1, west: 2, north: 1.1, east: 2.1)
        let descriptor = CityValueBoundedDescriptor(contract: "CITY_BOUNDED_MAP_V1", datum: "WGS84", initialViewport: bounds, initialZoom: 10, minZoom: 0, maxZoom: 22, pageSize: 50, maxPages: 4, maxViewportSpanDegrees: 0.5)
        let point: [String: Any] = ["pointId": "p", "title": "Point", "latitude": 1.05, "longitude": 2.05, "mine": false, "datum": "WGS84", "domain": "POI", "collectedAt": "2026-01-01T00:00:00Z", "coordinateAssurance": "PLATFORM_REVIEWED_METADATA", "availability": "AVAILABLE", "ownership": "NOT_EVALUATED", "grantsNavigation": false, "grantsAction": false, "merchantVersion": 1, "platformVersion": 1]
        let decoded = try JSONDecoder().decode(CityValueBoundedPoint.self, from: JSONSerialization.data(withJSONObject: point))
        return .init(board: board, descriptor: descriptor, query: try .init(bounds: bounds, datum: "WGS84", zoom: 10), points: [decoded], watermark: watermark, page: 1, nextCursor: nil, complete: true, pageLimitReached: false)
    }

    private func service(_ recorder: K60CityValueRecorder) throws -> CityPlayerValueService {
        let c = try capture()
        let context = RuntimeDependencyContext(market: .china, baseURL: base, role: "player", session: try .init(accountID: 7, epoch: 1, namespace: "k60-city-value", token: "k60-city-value-token"))
        let read = try CityPlayerReadApproval(context: context, regionID: "r", expiresAt: Date().addingTimeInterval(600))
        let map = try CityValueBoundedMapApproval(readApproval: read)
        let approval = try CityPlayerValueApproval(mapApproval: map, capture: c, operations: Set(CityPlayerValueOperation.allCases))
        return try CityPlayerValueService(approval: approval, capture: c, transport: recorder, currentApproval: { approval }, currentMapApproval: { map }, currentCapture: { c }, currentContext: { context })
    }

    private func page(_ service: CityPlayerValueService) throws -> CityPlayerValueMapPage {
        try XCTUnwrap(service.mapPage)
    }

    private func envelope(_ data: [String: Any]) throws -> Data {
        try JSONSerialization.data(withJSONObject: ["code": 200, "msg": "ok", "data": data])
    }

    private func queryNames(_ request: URLRequest) -> Set<String> {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [] }
        return Set((parts.queryItems ?? []).map(\.name))
    }

    private func jsonObject(_ request: URLRequest) throws -> [String: Any] {
        let body = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
    }

    func testServicesIsGetWithScopeAndMapPageQueryAndDecodesServiceReference() async throws {
        let recorder = K60CityValueRecorder()
        recorder.reply = try envelope(["status": "AVAILABLE", "regionId": "r", "boardId": "b", "seasonId": "s", "rulesReleaseId": "v",
                                       "services": [["pointId": "p", "poiId": 8, "serviceType": "CITY_NODE_COUPON_REDEMPTION", "canBegin": true]],
                                       "mapPage": ["watermark": watermark, "page": 1, "pointIds": ["p"], "complete": true, "pageLimitReached": false]])
        let value = try service(recorder)
        let mapPage = try page(value)
        let response = try await value.send(.services(value.scope, page: mapPage), as: CityPlayerValueServices.self)
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(recorder.requests.count, 1)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/native/api/city-value/visits/services")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "k60-city-value-token")
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(queryNames(request), ["regionId", "boardId", "seasonId", "rulesReleaseId", "south", "west", "north", "east", "datum", "zoom", "layers", "limit", "revision", "mapWatermark", "mapPage"])
        try response.validate(try capture(), page: mapPage)
        XCTAssertEqual(response.status, "AVAILABLE")
        XCTAssertEqual(response.services.count, 1)
        XCTAssertEqual(response.services.first?.pointId, "p")
        XCTAssertEqual(response.services.first?.poiId, 8)
        XCTAssertEqual(response.services.first?.serviceType, "CITY_NODE_COUPON_REDEMPTION")
        XCTAssertEqual(response.services.first?.canBegin, true)
        XCTAssertNil(response.services.first?.visitId)
        XCTAssertEqual(response.mapPage.pointIds, ["p"])
    }

    func testVisitIsGetByIDWithoutQueryAndDecodesVisitFacts() async throws {
        let recorder = K60CityValueRecorder()
        recorder.reply = try envelope(["status": "VISIT", "visitId": "visit", "rulesReleaseId": "v", "regionId": "r", "boardId": "b", "seasonId": "s", "pointId": "p", "poiId": 8,
                                       "enteredAt": "2026-11-29T10:00:00Z", "closed": false, "meaningfulAction": "OBSERVED", "serviceSuccess": "OBSERVED",
                                       "publicGoal": "UNAVAILABLE", "cooperativeGoal": "UNAVAILABLE", "netPoints": "UNAVAILABLE", "budget": "UNAVAILABLE", "rating": 80])
        let value = try service(recorder)
        let visit = try await value.send(.visit("visit"), as: CityPlayerValueVisit.self)
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/native/api/city-value/visits/visit")
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(visit.status, "VISIT")
        XCTAssertEqual(visit.visitId, "visit")
        XCTAssertEqual(visit.pointId, "p")
        XCTAssertEqual(visit.poiId, 8)
        XCTAssertEqual(visit.enteredAt, "2026-11-29T10:00:00Z")
        XCTAssertFalse(visit.closed)
        XCTAssertEqual(visit.meaningfulAction, "OBSERVED")
        XCTAssertEqual(visit.serviceSuccess, "OBSERVED")
        XCTAssertEqual(visit.netPoints, "UNAVAILABLE")
        XCTAssertEqual(visit.rating, 80)
    }

    func testBeginIsPostJSONWithRequestPagePointPoiAndDecodesBinding() async throws {
        let recorder = K60CityValueRecorder()
        recorder.reply = try envelope(["status": "VISIT", "visitId": "visit", "rulesReleaseId": "v", "enteredAt": "2026-11-29T10:00:00Z"])
        let value = try service(recorder)
        let mapPage = try page(value)
        let binding = try await value.send(.begin(requestID: "k60request", scope: value.scope, page: mapPage, pointID: "p", poiID: 8), as: CityPlayerValueBinding.self)
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/native/api/city-value/visits")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let object = try jsonObject(request)
        XCTAssertEqual(Set(object.keys), ["requestId", "page", "pointId", "poiId"])
        XCTAssertEqual(object["requestId"] as? String, "k60request")
        XCTAssertEqual(object["pointId"] as? String, "p")
        let pageFields = try XCTUnwrap(object["page"] as? [String: String])
        XCTAssertEqual(Set(pageFields.keys), ["regionId", "boardId", "seasonId", "rulesReleaseId", "south", "west", "north", "east", "datum", "zoom", "layers", "limit", "revision", "mapWatermark", "mapPage"])
        XCTAssertEqual(binding.status, "VISIT")
        XCTAssertEqual(binding.visitId, "visit")
        XCTAssertEqual(binding.rulesReleaseId, "v")
        XCTAssertEqual(binding.enteredAt, "2026-11-29T10:00:00Z")
    }

    func testFeedbackIsPostJSONWithVisitKindAndReasonOrRating() async throws {
        let recorder = K60CityValueRecorder()
        recorder.reply = try envelope(["status": "VISIT", "visitId": "visit", "rulesReleaseId": "v", "enteredAt": "2026-11-29T10:00:00Z"])
        let value = try service(recorder)
        _ = try await value.send(.feedback(visitID: "visit", .exit(.noTime)), as: CityPlayerValueBinding.self)
        _ = try await value.send(.feedback(visitID: "visit", .rating(90)), as: CityPlayerValueBinding.self)
        XCTAssertEqual(recorder.requests.count, 2)
        let exit = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(exit.httpMethod, "POST")
        XCTAssertEqual(exit.url?.path, "/native/api/city-value/visits/feedback")
        XCTAssertEqual(exit.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let exitBody = try jsonObject(exit)
        XCTAssertEqual(Set(exitBody.keys), ["visitId", "kind", "reasonCode"])
        XCTAssertEqual(exitBody["kind"] as? String, "EXIT")
        XCTAssertEqual(exitBody["reasonCode"] as? String, "no_time")
        let rating = try XCTUnwrap(recorder.requests.last)
        let ratingBody = try jsonObject(rating)
        XCTAssertEqual(Set(ratingBody.keys), ["visitId", "kind", "rating"])
        XCTAssertEqual(ratingBody["kind"] as? String, "SERVICE_RATING")
        XCTAssertEqual(ratingBody["rating"] as? Int, 90)
    }

    func testRejectedEnvelopeKeepsErrorCode() async throws {
        let recorder = K60CityValueRecorder()
        recorder.reply = Data(#"{"code":409,"msg":"conflict","errorCode":"VISIT_CLOSED"}"#.utf8)
        let value = try service(recorder)
        do {
            _ = try await value.send(.visit("visit"), as: CityPlayerValueVisit.self)
            XCTFail("a refusal must throw")
        } catch {
            XCTAssertEqual(error as? CityPlayerValueFailure, .rejected("VISIT_CLOSED"))
        }
    }
}
