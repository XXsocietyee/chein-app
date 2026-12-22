import XCTest
@testable import QuestifyCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// c1-P1-2 / P1-3: city route catalog (MP pages/topic/routes) and the topic detail difficulty cell.
private final class CityRouteTransport: HTTPTransport {
    var requests: [URLRequest] = []
    var response = #"{"code":200,"data":{"rows":[]}}"#
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request); return (Data(response.utf8), 200)
    }
}

final class CityRouteCatalogTests: XCTestCase {
    private func row(_ json: String) throws -> TopicSummary {
        try JSONDecoder().decode(TopicSummary.self, from: Data(json.utf8))
    }

    func testCityKeyNormalisesLikeMiniProgram() {
        XCTAssertEqual(CityRouteCatalog.cityKey("深圳市"), "深圳")
        XCTAssertEqual(CityRouteCatalog.cityKey("  "), "上海")
        XCTAssertEqual(CityRouteCatalog.cityKey(nil), "上海")
        XCTAssertEqual(CityRouteCatalog.query(city: "杭州").cityKeyword, "杭州")
        XCTAssertEqual(CityRouteCatalog.query(city: "杭州").pageSize, 50)
    }

    func testCardStatesOnlyServerFacts() throws {
        let card = CityRouteCatalog.card(try row(#"{"id":1,"name":"A","totalTime":5400,"totalMileage":2.24,"locationCount":7,"minAmout":39,"selfPlayPrice":29,"difficulty":"HARD"}"#))
        XCTAssertEqual(card.minutes, 90)
        XCTAssertEqual(card.kilometres, 2.2)
        XCTAssertEqual(card.stops, 7)
        XCTAssertEqual(card.difficulty, "hard")
        XCTAssertEqual(card.price, Decimal(29))
        XCTAssertNil(card.rating)
        let explore = CityRouteCatalog.card(try row(#"{"id":2,"name":"B","productType":2,"totalTime":3600,"averageRating":4.66,"ratingTotal":3}"#))
        XCTAssertNil(explore.minutes)
        XCTAssertEqual(explore.rating, 4.7)
    }

    func testRatedFirstThenServerOrder() throws {
        let rows = try [#"{"id":1,"name":"a"}"#, #"{"id":2,"name":"b","averageRating":4,"ratingTotal":1}"#, #"{"id":3,"name":"c"}"#].map(row)
        XCTAssertEqual(CityRouteCatalog.cards(rows).map(\.id), [2, 1, 3])
    }

    func testListSendsCityKeywordOnlyWhenSet() async throws {
        let wire = CityRouteTransport()
        let service = TopicService(configuration: try APIConfiguration(baseURL: URL(string: "https://example.com/test/")!), transport: wire)
        _ = try await service.list(query: CityRouteCatalog.query(city: "成都"))
        _ = try await service.list(query: TopicQuery(recommend: true, pageSize: 5))
        let first = String(data: wire.requests[0].httpBody ?? Data(), encoding: .utf8) ?? ""
        let second = String(data: wire.requests[1].httpBody ?? Data(), encoding: .utf8) ?? ""
        XCTAssertTrue(first.contains("city_keyword"))
        XCTAssertFalse(second.contains("city_keyword"))
    }

    func testDetailDifficultyCellAppearsOnlyForKnownLevels() throws {
        let known = try JSONDecoder().decode(TopicDetail.self, from: Data(#"{"id":9,"name":"x","difficulty":"easy"}"#.utf8))
        XCTAssertTrue(TopicXcxFacts.statBar(known).contains(.difficulty("easy")))
        let unknown = try JSONDecoder().decode(TopicDetail.self, from: Data(#"{"id":9,"name":"x","difficulty":"weird"}"#.utf8))
        XCTAssertFalse(TopicXcxFacts.statBar(unknown).contains { if case .difficulty = $0 { return true } else { return false } })
    }
}
