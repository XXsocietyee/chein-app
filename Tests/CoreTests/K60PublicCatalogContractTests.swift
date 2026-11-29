import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for `api/public-catalog/*` (receipt `docs/release/receipts/k60-contracts-d-r3.md`).
/// `list` has two Core senders. The App's theme library (`market/library`, `MPParityPassSession`) uses
/// `PlatformPass.publicLibrary`: a JSON POST `{locale, sort, product_type?, pageNum, pageSize}` decoding the MP row
/// (`id, title, free, city, data, tags`). `PWaveReader.themeCatalog(.list)` (behind `PublicCatalogHost`) is the other
/// sender and posts ordinary form fields. The other five paths are sent only by `PWaveReader.themeCatalog`.
final class K60PublicCatalogContractTests: XCTestCase {
    private final class K60PublicCatalogRecorder: HTTPTransport, @unchecked Sendable {
        var requests: [URLRequest] = []
        var replies: [Data] = []
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            return (replies.isEmpty ? Data("{\"code\":200}".utf8) : replies.removeFirst(), 200)
        }
    }

    private let k60CatalogBase = URL(string: "https://catalog-k60.test/")!
    private let k60CatalogFormType = "application/x-www-form-urlencoded; charset=utf-8"

    private func k60CatalogReader(_ recorder: K60PublicCatalogRecorder) throws -> PWaveReader {
        try PWaveReader(configuration: APIConfiguration(baseURL: k60CatalogBase), transport: recorder,
                        endpointClass: .nonProduction,
                        capabilities: PWaveCapability(granted: [.themeCollection], supportedServerCapabilities: ["public.catalog"]))
    }

    private func k60CatalogScope() throws -> PWaveSessionScope {
        try PWaveSessionScope(accountID: 7, epoch: 1, namespace: "k60-catalog")
    }

    private func k60CatalogEnvelope(_ data: String) -> Data {
        Data(("{\"code\":200,\"msg\":\"ok\",\"requiredCapabilities\":[\"public.catalog\"],\"data\":" + data + "}").utf8)
    }

    private func k60CatalogBody(_ request: URLRequest) -> String {
        String(decoding: request.httpBody ?? Data(), as: UTF8.self)
    }

    private func k60CatalogReady(_ presentation: PWavePresentation<PWaveThemeCollectionFact>) throws -> PWaveThemeCollectionFact {
        guard case .ready(let fact)? = presentation.phase else {
            XCTFail("Expected a ready catalog, got \(String(describing: presentation.phase))")
            throw K60PublicCatalogFailure()
        }
        return fact
    }

    private struct K60PublicCatalogFailure: Error {}

    private let k60CatalogCardJSON = #"""
    {"id":9,"canonicalPath":"/catalog/info?id=9","cityCode":"HZ","cityName":"杭州","name":"西湖寻踪","subtitle":"湖畔夜游",
     "summary":"沿湖五站解谜","imgUrl":"https://cdn.catalog-k60.test/9.png","productType":"CITY","chapterNames":["断桥","苏堤"],
     "priceFrom":39,"priceState":"KNOWN","priceUnit":"元","saleState":"ON_SALE","freeSelfPlay":false,"groupEligible":true,
     "schoolEligible":null,"requestedLocale":"en-US","actualLocale":"zh-CN","translationState":"FALLBACK","revision":{"state":"PUBLISHED"}}
    """#

    // MARK: api/public-catalog/list (App sender: PlatformPass.publicLibrary)

    func testLibraryListIsJSONPostWithPagingAndDecodesMPLibraryRow() async throws {
        let recorder = K60PublicCatalogRecorder()
        recorder.replies = [Data(#"""
        {"code":200,"msg":"ok","data":{"total":2,"rows":[
          {"id":31,"name":"外滩夜行","imgUrl":"https://cdn.catalog-k60.test/31.png","productType":1,"cityName":"上海","totalTime":5400,"passCovered":true},
          {"id":"32","name":"山野漫游","productType":2,"passCovered":1}
        ]}}
        """#.utf8)]
        let pass = PlatformPass(configuration: try APIConfiguration(baseURL: k60CatalogBase), transport: recorder)
        let cards = try await pass.publicLibrary(kind: "city", token: "k60-catalog-token")
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/public-catalog/list")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "k60-catalog-token")
        let bodyData = try XCTUnwrap(request.httpBody)
        let body = try XCTUnwrap(try JSONSerialization.jsonObject(with: bodyData) as? [String: Any])
        XCTAssertEqual(Set(body.keys), ["locale", "sort", "product_type", "pageNum", "pageSize"])
        XCTAssertEqual(body["locale"] as? String, "zh-CN")
        XCTAssertEqual(body["sort"] as? String, "NEWEST")
        XCTAssertEqual(body["product_type"] as? String, "1")
        XCTAssertEqual(body["pageNum"] as? Int, 1)
        XCTAssertEqual(body["pageSize"] as? Int, 100)
        XCTAssertEqual(cards.count, 2)
        let first = try XCTUnwrap(cards.first)
        XCTAssertEqual(first.id, "31")
        XCTAssertEqual(first.title, "外滩夜行")
        XCTAssertEqual(first.cover, "https://cdn.catalog-k60.test/31.png")
        XCTAssertEqual(first.city, "上海")
        XCTAssertEqual(first.kind, "城市定向")
        XCTAssertEqual(first.data, "城市定向 · 约 90 分钟")
        XCTAssertTrue(first.free)
        XCTAssertEqual(first.tags, ["城市定向", "上海"])
        XCTAssertEqual(first.productType, 1)
        XCTAssertEqual(first.minuteCount, 90)
        let last = try XCTUnwrap(cards.last)
        XCTAssertEqual(last.id, "32")
        XCTAssertFalse(last.free)
        XCTAssertNil(last.minuteCount)
        XCTAssertEqual(last.tags, ["自由探索"])
    }

    func testLibraryListAllKindOmitsProductTypeAndGuestSendsNoAuthorization() async throws {
        let recorder = K60PublicCatalogRecorder()
        recorder.replies = [Data(#"{"code":200,"data":{"rows":[]}}"#.utf8)]
        let pass = PlatformPass(configuration: try APIConfiguration(baseURL: k60CatalogBase), transport: recorder)
        let cards = try await pass.publicLibrary(kind: "all", token: nil)
        XCTAssertTrue(cards.isEmpty)
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
        let bodyData = try XCTUnwrap(request.httpBody)
        let body = try XCTUnwrap(try JSONSerialization.jsonObject(with: bodyData) as? [String: Any])
        XCTAssertEqual(Set(body.keys), ["locale", "sort", "pageNum", "pageSize"])
    }

    // MARK: api/public-catalog/list (second sender: PWaveReader form post)

    func testReaderListIsFormPostAndDecodesCards() async throws {
        let recorder = K60PublicCatalogRecorder()
        recorder.replies = [k60CatalogEnvelope("[" + k60CatalogCardJSON + "]")]
        let scope = try k60CatalogScope()
        let presentation = try await k60CatalogReader(recorder).themeCatalog(
            .list, fields: ["city_code": "HZ", "locale": "zh-CN", "sort": "NEWEST"], token: nil, scope: scope, currentScope: { scope })
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/public-catalog/list")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), k60CatalogFormType)
        XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
        XCTAssertEqual(k60CatalogBody(request), "city_code=HZ&locale=zh-CN&sort=NEWEST")
        let fact = try k60CatalogReady(presentation)
        XCTAssertEqual(fact.cards.count, 1)
        XCTAssertEqual(fact.cards.first?.id, "9")
        XCTAssertEqual(fact.cards.first?.name, "西湖寻踪")
        XCTAssertEqual(fact.cards.first?.priceText, "39")
    }

    // MARK: api/public-catalog/info

    func testInfoIsFormPostWithIDAndDecodesEveryCardField() async throws {
        let recorder = K60PublicCatalogRecorder()
        recorder.replies = [k60CatalogEnvelope(k60CatalogCardJSON)]
        let scope = try k60CatalogScope()
        let presentation = try await k60CatalogReader(recorder).themeCatalog(
            .info, fields: ["id": "9", "locale": "en-US"], token: "k60-catalog-token", scope: scope, currentScope: { scope })
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/public-catalog/info")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), k60CatalogFormType)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "k60-catalog-token")
        XCTAssertEqual(k60CatalogBody(request), "id=9&locale=en-US")
        let fact = try k60CatalogReady(presentation)
        let card = try XCTUnwrap(fact.cards.first)
        XCTAssertEqual(card.id, "9")
        XCTAssertEqual(card.canonicalPath, "/catalog/info?id=9")
        XCTAssertEqual(card.cityCode, "HZ")
        XCTAssertEqual(card.cityName, "杭州")
        XCTAssertEqual(card.name, "西湖寻踪")
        XCTAssertEqual(card.subtitle, "湖畔夜游")
        XCTAssertEqual(card.summary, "沿湖五站解谜")
        XCTAssertEqual(card.imageURL, "https://cdn.catalog-k60.test/9.png")
        XCTAssertEqual(card.productType, "CITY")
        XCTAssertEqual(card.chapterNames, ["断桥", "苏堤"])
        XCTAssertEqual(card.sampleCountText, "2")
        XCTAssertEqual(card.priceFrom, .value(39))
        XCTAssertEqual(card.priceState, "KNOWN")
        XCTAssertEqual(card.priceUnit, "元")
        XCTAssertEqual(card.saleState, "ON_SALE")
        XCTAssertEqual(card.freeSelfPlay, false)
        XCTAssertEqual(card.groupEligible, true)
        XCTAssertNil(card.schoolEligible)
        XCTAssertFalse(card.schoolEligibilityDeclared)
        XCTAssertEqual(card.requestedLocale, "en-US")
        XCTAssertEqual(card.actualLocale, "zh-CN")
        XCTAssertEqual(card.localeFellBack, true)
        XCTAssertEqual(card.translationState, "FALLBACK")
        XCTAssertEqual(card.revisionState, "PUBLISHED")
    }

    func testInfoWithoutIDIsNotSent() async throws {
        let recorder = K60PublicCatalogRecorder()
        let scope = try k60CatalogScope()
        do {
            _ = try await k60CatalogReader(recorder).themeCatalog(.info, fields: ["locale": "zh-CN"], token: nil, scope: scope, currentScope: { scope })
            XCTFail("info needs id")
        } catch PWaveRefusal.invalidRequest {}
        XCTAssertTrue(recorder.requests.isEmpty)
    }

    // MARK: api/public-catalog/ids

    func testIdsIsFormPostWithIdsAndDecodesCards() async throws {
        let recorder = K60PublicCatalogRecorder()
        recorder.replies = [k60CatalogEnvelope(#"[{"id":9,"name":"西湖寻踪","priceState":"UNKNOWN","priceFrom":0},{"id":"12","name":"灵隐古道","priceFrom":0}]"#)]
        let scope = try k60CatalogScope()
        let presentation = try await k60CatalogReader(recorder).themeCatalog(
            .ids, fields: ["ids": "9,12", "locale": "zh-CN"], token: nil, scope: scope, currentScope: { scope })
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/public-catalog/ids")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), k60CatalogFormType)
        XCTAssertEqual(k60CatalogBody(request), "ids=9%2C12&locale=zh-CN")
        let fact = try k60CatalogReady(presentation)
        XCTAssertEqual(fact.cards.map(\.primaryTargetID), ["9", "12"])
        XCTAssertEqual(fact.cards.map(\.name), ["西湖寻踪", "灵隐古道"])
        XCTAssertEqual(fact.cards.first?.priceText, PWaveNumberFact.unknownDisplay)
        XCTAssertEqual(fact.cards.last?.priceText, "0")
    }

    // MARK: api/public-catalog/map

    func testMapIsFormPostWithCityCodeAndDecodesCityCards() async throws {
        let recorder = K60PublicCatalogRecorder()
        recorder.replies = [k60CatalogEnvelope(#"[{"id":9,"name":"西湖寻踪","cityCode":"HZ","cityName":"杭州"}]"#)]
        let scope = try k60CatalogScope()
        let presentation = try await k60CatalogReader(recorder).themeCatalog(
            .map, fields: ["city_code": "HZ"], token: nil, scope: scope, currentScope: { scope })
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/public-catalog/map")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), k60CatalogFormType)
        XCTAssertEqual(k60CatalogBody(request), "city_code=HZ")
        let fact = try k60CatalogReady(presentation)
        let card = try XCTUnwrap(fact.cards.first)
        XCTAssertEqual(card.id, "9")
        XCTAssertEqual(card.cityCode, "HZ")
        XCTAssertEqual(card.cityName, "杭州")
        XCTAssertTrue(fact.cities.isEmpty)
    }

    // MARK: api/public-catalog/filters

    func testFiltersIsFormPostAndDecodesCityOptions() async throws {
        let recorder = K60PublicCatalogRecorder()
        recorder.replies = [k60CatalogEnvelope(#"[{"cityCode":"HZ","cityName":"杭州"},{"cityCode":"SHA"}]"#)]
        let scope = try k60CatalogScope()
        let presentation = try await k60CatalogReader(recorder).themeCatalog(
            .filters, fields: ["locale": "zh-CN"], token: nil, scope: scope, currentScope: { scope })
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/public-catalog/filters")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), k60CatalogFormType)
        XCTAssertEqual(k60CatalogBody(request), "locale=zh-CN")
        let fact = try k60CatalogReady(presentation)
        XCTAssertTrue(fact.cards.isEmpty)
        XCTAssertEqual(fact.cities.map(\.cityCode), ["HZ", "SHA"])
        XCTAssertEqual(fact.cities.first?.cityName, "杭州")
        XCTAssertNil(fact.cities.last?.cityName)
    }

    // MARK: api/public-catalog/city/list

    func testCityListIsEmptyFormPostAndDecodesCities() async throws {
        let recorder = K60PublicCatalogRecorder()
        recorder.replies = [k60CatalogEnvelope(#"[{"cityCode":"HZ","cityName":"杭州"},{"cityCode":"SHA","cityName":"上海"}]"#)]
        let scope = try k60CatalogScope()
        let presentation = try await k60CatalogReader(recorder).themeCatalog(
            .cityList, fields: [:], token: "k60-catalog-token", scope: scope, currentScope: { scope })
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/public-catalog/city/list")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), k60CatalogFormType)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "k60-catalog-token")
        XCTAssertEqual(k60CatalogBody(request), "")
        let fact = try k60CatalogReady(presentation)
        XCTAssertEqual(fact.cities, [PWaveCatalogCity(cityCode: "HZ", cityName: "杭州"), PWaveCatalogCity(cityCode: "SHA", cityName: "上海")])
    }

    func testUnknownCatalogFieldIsNotSent() async throws {
        let recorder = K60PublicCatalogRecorder()
        let scope = try k60CatalogScope()
        do {
            _ = try await k60CatalogReader(recorder).themeCatalog(.list, fields: ["price": "0"], token: nil, scope: scope, currentScope: { scope })
            XCTFail("price is not a catalog field")
        } catch PWaveRefusal.invalidRequest {}
        XCTAssertTrue(recorder.requests.isEmpty)
    }
}
