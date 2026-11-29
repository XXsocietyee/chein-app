import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for `api/map/*` (receipt `docs/release/receipts/k60-contracts-c-r3.md`).
/// Drives the real `MapSearchPlayerService` (geocode, place search, weather) and `SearchMapService`
/// (nearby, reverse geocode, public layers) through a recording transport. Reads only; no secrets.
@MainActor final class K60MapContractTests: XCTestCase {
    private final class Recorder: HTTPTransport {
        var requests: [URLRequest] = []
        var replies: [String: Data] = [:]
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            let path = request.url?.path ?? ""
            return (replies[path] ?? Data(), 200)
        }
    }

    private func player(_ t: Recorder) -> MapSearchPlayerService {
        MapSearchPlayerService(client: PlayerCapabilityClient(baseURL: URL(string: "https://map.test/")!, token: "test-token", transport: t))
    }

    private func searchMap(_ t: Recorder) throws -> SearchMapService {
        SearchMapService(configuration: try APIConfiguration(baseURL: URL(string: "https://map.test/")!), transport: t)
    }

    private func envelope(_ data: String) -> Data {
        Data(("{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}").utf8)
    }

    private func queryNames(_ request: URLRequest) -> Set<String> {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [] }
        return Set((parts.queryItems ?? []).map(\.name))
    }

    /// `application/x-www-form-urlencoded` body field names.
    private func urlFormNames(_ request: URLRequest) -> Set<String> {
        let text = String(decoding: request.httpBody ?? Data(), as: UTF8.self)
        return Set(text.split(separator: "&").compactMap { pair in pair.split(separator: "=", maxSplits: 1).first.map(String.init) })
    }

    /// `multipart/form-data` part names.
    private func multipartNames(_ request: URLRequest) -> Set<String> {
        guard let body = request.httpBody, let text = String(data: body, encoding: .utf8) else { return [] }
        let pattern = try? NSRegularExpression(pattern: "name=\"([A-Za-z0-9_]+)\"")
        let range = NSRange(text.startIndex..., in: text)
        let matches = pattern?.matches(in: text, range: range) ?? []
        return Set(matches.compactMap { Range($0.range(at: 1), in: text).map { String(text[$0]) } })
    }

    func testGeocodeIsPostFormWithAddressAndRegionAndDecodesCoordinate() async throws {
        let t = Recorder()
        t.replies["/api/map/geocode"] = envelope(#"{"lat":30.2741,"lng":120.1551,"title":"西湖区文三路","level":"street"}"#)
        let point = await player(t).geocode(address: " 文三路 90 号 ", region: "杭州市")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/map/geocode")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(urlFormNames(request), ["address", "region"])
        XCTAssertEqual(point?.latitude, 30.2741)
        XCTAssertEqual(point?.longitude, 120.1551)
    }

    func testPlaceSearchIsPostFormWithKeywordAndCentreAndDecodesPlaces() async throws {
        let t = Recorder()
        t.replies["/api/map/place-search"] = envelope(#"[{"name":"浙大玉泉校区","address":"西湖区浙大路38号","latitude":30.2655,"longitude":120.1238},{"name":"已收藏","address":"x","lat":30.1,"lng":120.1}]"#)
        let rows = try await player(t).placeSearch(keyword: "浙大", latitude: 30.27, longitude: 120.15, localNames: ["已收藏"])
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/map/place-search")
        XCTAssertEqual(urlFormNames(request), ["keyword", "longitude", "latitude"])
        XCTAssertEqual(rows.count, 1)
        XCTAssertEqual(rows.first?.name, "浙大玉泉校区")
        XCTAssertEqual(rows.first?.address, "西湖区浙大路38号")
        XCTAssertEqual(rows.first?.coordinate?.latitude, 30.2655)
        XCTAssertEqual(rows.first?.coordinate?.longitude, 120.1238)
    }

    func testWeatherIsGetWithCellCentreLatLngAndDecodesKindAndIntensity() async throws {
        let t = Recorder()
        t.replies["/api/map/weather"] = envelope(#"{"kind":"snow","intensity":0.7}"#)
        let weather = await player(t).weather(latitude: 30.2741, longitude: 120.1551)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/map/weather")
        XCTAssertEqual(queryNames(request), ["lat", "lng"])
        let query = request.url?.query ?? ""
        XCTAssertFalse(query.contains("30.2741"))
        XCTAssertEqual(weather?.kind, "snow")
        XCTAssertEqual(weather?.intensity, 0.7)
    }

    func testNearbyAndReverseGeocodeArePostFormAndDecodeNodesAndCity() async throws {
        let t = Recorder()
        t.replies["/api/map/nearby"] = envelope(#"[{"id":41,"addressName":"南山路书店","latitude":30.25,"longitude":120.16,"topicId":7,"nodeId":3,"address":"南山路 12 号","distance":320.5,"productType":1,"picUrl":"https://img.test/a.jpg","namePinyin":"nanshanlushudian","nameInitials":"nslsd"}]"#)
        t.replies["/api/map/reverse-geocode"] = envelope(#"{"city":"杭州市","manualInputRequired":false,"reason":null}"#)
        let coordinate = try XCTUnwrap(RoamCoordinate(latitude: 30.25, longitude: 120.16))
        let value = try await searchMap(t).nearby(area: RoamSearchArea(coordinate: coordinate, label: "西湖"), token: "test-token")
        XCTAssertEqual(t.requests.count, 2)
        let nearby = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(nearby.httpMethod, "POST")
        XCTAssertEqual(nearby.url?.path, "/api/map/nearby")
        XCTAssertEqual(multipartNames(nearby), ["longitude", "latitude", "radius", "limit"])
        let reverse = try XCTUnwrap(t.requests.last)
        XCTAssertEqual(reverse.httpMethod, "POST")
        XCTAssertEqual(reverse.url?.path, "/api/map/reverse-geocode")
        XCTAssertEqual(multipartNames(reverse), ["longitude", "latitude"])
        let node = try XCTUnwrap(value.nodes.first)
        XCTAssertEqual(node.id, 41)
        XCTAssertEqual(node.addressName, "南山路书店")
        XCTAssertEqual(node.coordinate?.latitude, 30.25)
        XCTAssertEqual(node.topicId, 7)
        XCTAssertEqual(node.nodeId, 3)
        XCTAssertEqual(node.address, "南山路 12 号")
        XCTAssertEqual(node.distance, 320.5)
        XCTAssertEqual(node.productType, 1)
        XCTAssertEqual(node.picUrl, "https://img.test/a.jpg")
        XCTAssertEqual(node.namePinyin, "nanshanlushudian")
        XCTAssertEqual(node.nameInitials, "nslsd")
        XCTAssertEqual(value.city.city, "杭州市")
        XCTAssertFalse(value.city.manualInputRequired)
        XCTAssertFalse(value.cityFailed)
    }

    func testReverseGeocodeRateLimitDecodesReasonAndManualInput() async throws {
        let t = Recorder()
        t.replies["/api/map/nearby"] = envelope("[]")
        t.replies["/api/map/reverse-geocode"] = envelope(#"{"city":"","manualInputRequired":true,"reason":"MAP_RATE_LIMITED"}"#)
        let coordinate = try XCTUnwrap(RoamCoordinate(latitude: 30.25, longitude: 120.16))
        let value = try await searchMap(t).nearby(area: RoamSearchArea(coordinate: coordinate, label: ""), token: nil)
        XCTAssertEqual(t.requests.last?.url?.path, "/api/map/reverse-geocode")
        XCTAssertNil(t.requests.last?.value(forHTTPHeaderField: "Authorization"))
        XCTAssertTrue(value.city.manualInputRequired)
        XCTAssertEqual(value.city.reason, "MAP_RATE_LIMITED")
        XCTAssertTrue(value.city.worthRetrying)
        XCTAssertFalse(value.city.resolved)
    }

    func testPublicLayersIsPostJSONWithCallerBodyAndReturnsDataObject() async throws {
        let t = Recorder()
        t.replies["/api/map/public-layers"] = envelope(#"{"layers":[{"type":"official_event","items":[{"id":"e1","latitude":30.2,"longitude":120.1}]}],"etag":"v3"}"#)
        let body = Data(#"{"bbox":{"south":30.1,"west":120.0,"north":30.4,"east":120.3},"zoom":13,"layers":["official_event"],"aggregatedQueryEnabled":false}"#.utf8)
        let data = try await searchMap(t).publicLayers(body: body, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/map/public-layers")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let sent = try XCTUnwrap(try JSONSerialization.jsonObject(with: try XCTUnwrap(request.httpBody)) as? [String: Any])
        XCTAssertEqual(Set(sent.keys), ["bbox", "zoom", "layers", "aggregatedQueryEnabled"])
        let object = try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(object["etag"] as? String, "v3")
        let layers = try XCTUnwrap(object["layers"] as? [[String: Any]])
        XCTAssertEqual(layers.count, 1)
        XCTAssertEqual(layers.first?["type"] as? String, "official_event")
    }

    func testPublicLayersRefusesAggregatedQueryWithoutSending() async throws {
        let t = Recorder()
        let body = Data(#"{"zoom":13,"aggregatedQueryEnabled":true}"#.utf8)
        do {
            _ = try await searchMap(t).publicLayers(body: body, token: "test-token")
            XCTFail("aggregated query must be refused")
        } catch {
            XCTAssertEqual(error as? APIError, .invalidRequest)
        }
        XCTAssertTrue(t.requests.isEmpty)
    }
}
