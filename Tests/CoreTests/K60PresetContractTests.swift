import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for `api/preset/{gameplay,route}/*` (receipt `docs/release/receipts/k60-contracts-d-r3.md`).
/// Official routes follow MP pages `subpackageRoam/official-routes` (row `id, name, cover, metaText`) and
/// `subpackageRoam/official-route` (node `order, name, address, stayText, img`). The gameplay preset draft
/// returns a personal template id; it is not a money write and money keys are never sent.
final class K60PresetContractTests: XCTestCase {
    private final class K60PresetRecorder: HTTPTransport, @unchecked Sendable {
        var requests: [URLRequest] = []
        var replies: [Data] = []
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            return (replies.isEmpty ? Data("{\"code\":200}".utf8) : replies.removeFirst(), 200)
        }
    }

    private let k60PresetBase = URL(string: "https://preset-k60.test/")!

    private func k60PresetQuery(_ request: URLRequest) -> [URLQueryItem] {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [] }
        return parts.queryItems ?? []
    }

    private func k60GameplayClient(_ recorder: K60PresetRecorder) throws -> GameplayPresetClient {
        GameplayPresetClient(configuration: try APIConfiguration(baseURL: k60PresetBase), transport: recorder, token: "k60-preset-token")
    }

    // MARK: api/preset/gameplay/{list,info,draft}

    func testGameplayListIsBareGetAndDecodesCatalogAndRequiredFields() async throws {
        let recorder = K60PresetRecorder()
        recorder.replies = [Data(#"""
        {"code":200,"data":{"catalogVersion":"2026.11","presets":[
          {"presetKey":"city-hunt","version":"3","sourceMark":"OFFICIAL","title":"City hunt","purpose":"Find five landmarks","category":"walk",
           "authorTodos":["Pick a start point"],"templateSource":"PRESET",
           "requiredFields":[{"key":"teamName","kind":"text","label":"Team name","maxLength":20},{"key":"steps","kind":"number","label":"Steps","min":1,"max":9}]}
        ]}}
        """#.utf8)]
        let client = try k60GameplayClient(recorder)
        let result = await client.list()
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/preset/gameplay/list")
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "k60-preset-token")
        guard case .value(let catalog) = result else { return XCTFail("Expected a catalog, got \(result)") }
        XCTAssertEqual(catalog.catalogVersion, "2026.11")
        let preset = try XCTUnwrap(catalog.presets.first)
        XCTAssertEqual(preset.presetKey, "city-hunt")
        XCTAssertEqual(preset.version, "3")
        XCTAssertEqual(preset.sourceMark, "OFFICIAL")
        XCTAssertEqual(preset.title, "City hunt")
        XCTAssertEqual(preset.purpose, "Find five landmarks")
        XCTAssertEqual(preset.category, "walk")
        XCTAssertEqual(preset.authorTodos, ["Pick a start point"])
        XCTAssertEqual(preset.templateSource, "PRESET")
        XCTAssertEqual(preset.requiredFields.map(\.key), ["teamName", "steps"])
        XCTAssertEqual(preset.requiredFields.first?.maxLength, 20)
        XCTAssertEqual(preset.requiredFields.last?.max, Decimal(9))
    }

    func testGameplayInfoIsGetWithPresetKeyAndDecodesWrappedPreset() async throws {
        let recorder = K60PresetRecorder()
        recorder.replies = [Data(#"{"code":200,"data":{"preset":{"presetKey":"city-hunt","title":"City hunt","requiredFields":[{"name":"route","kind":"order","label":"Route","items":["Gate","Bridge"]}]}}}"#.utf8)]
        let client = try k60GameplayClient(recorder)
        let result = await client.info(presetKey: "city-hunt")
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/preset/gameplay/info")
        let query = k60PresetQuery(request)
        XCTAssertEqual(query.map(\.name), ["presetKey"])
        XCTAssertEqual(query.first?.value, "city-hunt")
        guard case .value(let preset) = result else { return XCTFail("Expected a preset, got \(result)") }
        XCTAssertEqual(preset.presetKey, "city-hunt")
        let field = try XCTUnwrap(preset.requiredFields.first)
        XCTAssertEqual(field.key, "route")
        XCTAssertEqual(field.kind, "order")
        XCTAssertEqual(field.items, ["Gate", "Bridge"])
    }

    func testGameplayDraftIsJSONPostWithRequestPresetInputsAndDecodesReceipt() async throws {
        let recorder = K60PresetRecorder()
        recorder.replies = [Data(#"{"code":200,"data":{"draftId":5120,"writeReceipt":{"state":"APPLIED"},"authorTodos":["Add a cover"]}}"#.utf8)]
        let client = try k60GameplayClient(recorder)
        let result = await client.draft(requestID: "preset-k60-0001", presetKey: "city-hunt", inputs: ["teamName": "Lake runners"])
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/preset/gameplay/draft")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let bodyData = try XCTUnwrap(request.httpBody)
        let body = try XCTUnwrap(try JSONSerialization.jsonObject(with: bodyData) as? [String: Any])
        XCTAssertEqual(Set(body.keys), ["requestId", "presetKey", "inputs"])
        XCTAssertEqual(body["requestId"] as? String, "preset-k60-0001")
        XCTAssertEqual((body["inputs"] as? [String: Any])?["teamName"] as? String, "Lake runners")
        guard case .value(let receipt) = result else { return XCTFail("Expected a receipt, got \(result)") }
        XCTAssertEqual(receipt.draftID, 5120)
        XCTAssertEqual(receipt.state, .applied)
        XCTAssertTrue(receipt.opensEditor)
        XCTAssertEqual(receipt.authorTodos, ["Add a cover"])
    }

    func testGameplayDraftWithMoneyKeyIsNotSent() async throws {
        let recorder = K60PresetRecorder()
        let client = try k60GameplayClient(recorder)
        let result = await client.draft(requestID: "preset-k60-0002", presetKey: "city-hunt", inputs: ["price": 10])
        XCTAssertEqual(result, .notSent)
        XCTAssertTrue(recorder.requests.isEmpty)
    }

    // MARK: api/preset/route/{list,info}

    func testOfficialRouteListIsBareGetAndDecodesMPRowFields() async throws {
        let recorder = K60PresetRecorder()
        recorder.replies = [
            Data(#"{"code":200,"data":[{"id":12,"name":"West Lake loop","city":"Hangzhou","previewImg":"https://cdn.preset-k60.test/r12.png","totalDistance":"4.5","totalTime":95},{"id":"13","name":""}]}"#.utf8),
            Data(#"""
            {"code":200,"data":{"total":3,"rows":[
              {"id":9913001,"name":"线路9913001","productType":1,"contentPublisherType":"PLATFORM","cityName":"上海","imgArr":["a.jpg","b.jpg"],"imgUrl":"c.jpg"},
              {"id":1,"name":"俱乐部","productType":1,"contentPublisherType":"CLUB","cityName":"上海","imgUrl":"a.jpg"},
              {"id":2,"name":"自由","productType":2,"contentPublisherType":"PLATFORM","cityName":"上海","imgUrl":"a.jpg"},
              {"id":3,"name":"  ","productType":"1","contentPublisherType":"PLATFORM","cityName":"上海"},
              null,
              "not-a-topic"
            ]}}
            """#.utf8)
        ]
        let service = RoamService(configuration: try APIConfiguration(baseURL: k60PresetBase), transport: recorder)
        let rows = try await service.officialRoutes(token: "k60-preset-token")
        XCTAssertEqual(recorder.requests.count, 2)
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/preset/route/list")
        XCTAssertNil(request.url?.query)
        let topic = recorder.requests[1]
        XCTAssertEqual(topic.httpMethod, "POST")
        XCTAssertEqual(topic.url?.path, "/api/topic/list")
        XCTAssertNil(topic.url?.query)
        XCTAssertEqual(topic.value(forHTTPHeaderField: "Authorization"), "k60-preset-token")
        let body = String(data: topic.httpBody ?? Data(), encoding: .utf8) ?? ""
        for (key, value) in ["pageNum": "1", "pageSize": "50", "product_type": "CLASSIC"] {
            XCTAssertTrue(body.contains("name=\"\(key)\"\r\n\r\n\(value)\r\n"), key)
        }
        XCTAssertEqual(rows.map(\.id), ["12", "9913001"])
        XCTAssertEqual(rows.map(\.kind), [.preset, .topic])
        let row = try XCTUnwrap(rows.first)
        XCTAssertEqual(row.name, "West Lake loop")
        XCTAssertEqual(row.previewImage, "https://cdn.preset-k60.test/r12.png")
        XCTAssertEqual(OfficialRouteFormat.meta(row, chinese: false), "Hangzhou · 4.5 km · 1 h 35 min")
        let city = rows[1]
        XCTAssertEqual(city.name, "线路9913001")
        XCTAssertEqual(city.city, "上海")
        XCTAssertEqual(city.previewImage, "a.jpg")
        XCTAssertEqual(OfficialRouteFormat.meta(city, chinese: true), "上海")
    }

    func testOfficialRouteListAppendsLaterTopicPagesAndErrorsWhenTheTopicsFail() async throws {
        let serviceBase = try APIConfiguration(baseURL: k60PresetBase)
        let both = K60PresetRecorder()
        both.replies = [Data(#"{"code":500}"#.utf8), Data(#"{"code":500}"#.utf8)]
        do {
            _ = try await RoamService(configuration: serviceBase, transport: both).officialRoutes(token: "k60-preset-token")
            XCTFail("both reads failed")
        } catch {
            XCTAssertFalse(error is CancellationError)
        }
        XCTAssertEqual(both.requests.map(\.url?.path), ["/api/preset/route/list", "/api/topic/list"])

        let topicsOnly = K60PresetRecorder()
        topicsOnly.replies = [
            Data(#"{"code":500}"#.utf8),
            Data(#"{"code":200,"data":{"total":1,"rows":[{"id":9,"name":"外滩","productType":1,"contentPublisherType":"PLATFORM","cityName":"上海","imgUrl":"a.jpg;b.jpg"}]}}"#.utf8)
        ]
        let topicRows = try await RoamService(configuration: serviceBase, transport: topicsOnly).officialRoutes(token: "k60-preset-token")
        XCTAssertEqual(topicRows.map(\.kind), [.topic])
        XCTAssertEqual(topicRows.first?.previewImage, "a.jpg")

        let presetsOnly = K60PresetRecorder()
        presetsOnly.replies = [Data(#"{"code":200,"data":[{"id":12,"name":"West Lake loop"}]}"#.utf8), Data(#"{"code":500}"#.utf8)]
        do {
            _ = try await RoamService(configuration: serviceBase, transport: presetsOnly).officialRoutes(token: "k60-preset-token")
            XCTFail("a failed topic list is not a list without topics")
        } catch {
            XCTAssertFalse(error is CancellationError)
        }

        let pages = K60PresetRecorder()
        func page(_ id: Int, total: Int) -> Data {
            Data(#"{"code":200,"data":{"total":\#(total),"rows":[{"id":\#(id),"name":"线路\#(id)","productType":1,"contentPublisherType":"PLATFORM","cityName":"上海"}]}}"#.utf8)
        }
        pages.replies = [Data(#"{"code":200,"data":[]}"#.utf8), page(1, total: 120), page(2, total: 120), page(3, total: 120)]
        let paged = try await RoamService(configuration: serviceBase, transport: pages).officialRoutes(token: "k60-preset-token")
        XCTAssertEqual(paged.map(\.id), ["1", "2", "3"])
        let topicPaths = pages.requests.filter { $0.url?.path == "/api/topic/list" }
        XCTAssertEqual(topicPaths.count, 3)
        let third = String(data: topicPaths[2].httpBody ?? Data(), encoding: .utf8) ?? ""
        XCTAssertTrue(third.contains("name=\"pageNum\"\r\n\r\n3\r\n"))

        let cut = K60PresetRecorder()
        cut.replies = [Data(#"{"code":200,"data":[]}"#.utf8), page(1, total: 120), Data(#"{"code":500}"#.utf8)]
        do {
            _ = try await RoamService(configuration: serviceBase, transport: cut).officialRoutes(token: "k60-preset-token")
            XCTFail("half a topic list is not the list")
        } catch {
            XCTAssertFalse(error is CancellationError)
        }

        let capped = K60PresetRecorder()
        capped.replies = [Data(#"{"code":200,"data":[]}"#.utf8), page(1, total: 10000), page(2, total: 10000), page(3, total: 10000), page(4, total: 10000), page(5, total: 10000)]
        _ = try await RoamService(configuration: serviceBase, transport: capped).officialRoutes(token: "k60-preset-token")
        XCTAssertEqual(capped.requests.filter { $0.url?.path == "/api/topic/list" }.count, 4)
    }

    /// QA-216: a guest (no token) reads the public preset routes and the platform topics with no Authorization header.
    func testGuestOfficialRoutesSendNoAuthorization() async throws {
        let recorder = K60PresetRecorder()
        recorder.replies = [
            Data(#"{"code":200,"data":[{"id":12,"name":"West Lake loop","city":"Hangzhou"}]}"#.utf8),
            Data(#"{"code":200,"data":{"total":0,"rows":[]}}"#.utf8),
            Data(#"{"code":200,"data":{"id":"12","name":"West Lake loop","nodes":[]}}"#.utf8)
        ]
        let service = RoamService(configuration: try APIConfiguration(baseURL: k60PresetBase), transport: recorder)
        let rows = try await service.officialRoutes(token: nil)
        XCTAssertEqual(rows.map(\.name), ["West Lake loop"])
        _ = try await service.officialRoute(id: "12", token: nil)
        XCTAssertEqual(recorder.requests.map(\.url?.path), ["/api/preset/route/list", "/api/topic/list", "/api/preset/route/info"])
        XCTAssertEqual(recorder.requests.compactMap { $0.value(forHTTPHeaderField: "Authorization") }, [])
    }

    func testOfficialRouteInfoIsGetWithIDAndDecodesOrderedNodes() async throws {
        let recorder = K60PresetRecorder()
        recorder.replies = [Data(#"{"code":200,"data":{"id":"12","name":"West Lake loop","city":"Hangzhou","totalDistance":4.5,"totalTime":95,"nodes":[{"id":"1","name":"Broken Bridge","address":"Beishan Rd","imgUrl":"https://cdn.preset-k60.test/n1.png","nodeTime":15,"latitude":30.259,"longitude":120.151},{"name":""},{"id":"3","name":"Su Causeway","nodeTime":"20"}]}}"#.utf8)]
        let service = RoamService(configuration: try APIConfiguration(baseURL: k60PresetBase), transport: recorder)
        let detail = try await service.officialRoute(id: "12", token: "k60-preset-token")
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/preset/route/info")
        let query = k60PresetQuery(request)
        XCTAssertEqual(query.map(\.name), ["id"])
        XCTAssertEqual(query.first?.value, "12")
        XCTAssertEqual(detail.route.name, "West Lake loop")
        XCTAssertEqual(detail.nodes.map(\.order), [1, 2])
        XCTAssertEqual(detail.nodes.map(\.name), ["Broken Bridge", "Su Causeway"])
        let first = try XCTUnwrap(detail.nodes.first)
        XCTAssertEqual(first.address, "Beishan Rd")
        XCTAssertEqual(first.imageURL, "https://cdn.preset-k60.test/n1.png")
        XCTAssertEqual(first.stayMinutes, 15)
        XCTAssertEqual(first.latitude, 30.259)
        XCTAssertNil(detail.nodes.last?.latitude)
        XCTAssertEqual(detail.nodes.last?.stayMinutes, 20)
    }
}
