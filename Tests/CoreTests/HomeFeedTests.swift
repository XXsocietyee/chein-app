import XCTest
@testable import QuestifyCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

private final class HomeFeedTransport: HTTPTransport {
    var requests: [URLRequest] = []
    var response = #"{"code":200,"data":{"rows":[]}}"#
    var status = 200
    /// Answers for the next requests, in order; then `response`.
    var queue: [String] = []
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        let body = queue.isEmpty ? response : queue.removeFirst()
        return (Data(body.utf8), status)
    }
}
private final class HomeFeedSuspendedTransport: HTTPTransport {
    var continuation: CheckedContinuation<(Data, Int), Error>?
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        try await withCheckedThrowingContinuation { continuation = $0 }
    }
}
final class HomeFeedTests: XCTestCase {
    private func service(_ transport: any HTTPTransport) throws -> HomeFeedService {
        try HomeFeedService(configuration: APIConfiguration(baseURL: URL(string: "https://example.com/test/")!), transport: transport)
    }
    private func fields(_ request: URLRequest) -> String { String(data: request.httpBody ?? Data(), encoding: .utf8) ?? "" }
    func testTypedIdentityAndMissingCurrency() throws {
        let a = try HomeFeedSyntheticFixtures.activity(); let t = try HomeFeedSyntheticFixtures.topic()
        XCTAssertNotEqual(a.id, t.id); XCTAssertEqual(Set([a.id, t.id]).count, 2)
        XCTAssertNil(a.currencyCode); XCTAssertNil(t.currencyCode)
        XCTAssertEqual(a.amount, Decimal.zero); XCTAssertTrue(t.isBeta); XCTAssertFalse(a.isBeta)
    }
    func testPaginationUsesRawCountDeduplicatesAndRejectsOutOfOrder() throws {
        var paging = HomeFeedPagination(); let a = try HomeFeedSyntheticFixtures.activity(); let t = try HomeFeedSyntheticFixtures.topic()
        try paging.accept(HomeFeedPage(items: [a, a], number: 1, size: 2))
        XCTAssertEqual(paging.items.count, 1); XCTAssertTrue(paging.hasMore); XCTAssertEqual(paging.nextPage, 2)
        XCTAssertThrowsError(try paging.accept(HomeFeedPage(items: [t], number: 3, size: 2)))
        try paging.accept(HomeFeedPage(items: [a, t], number: 2, size: 2))
        XCTAssertEqual(paging.items.count, 2)
        try paging.accept(HomeFeedPage(items: [], number: 3, size: 2)); XCTAssertFalse(paging.hasMore)
    }
    /// G2-api-player: list `data.total` decides the next page, as MP index.js:1156 does (`ceil(total/pageSize) > pageNo`).
    func testTotalStopsAFullLastPage() throws {
        let a = try HomeFeedSyntheticFixtures.activity(); let t = try HomeFeedSyntheticFixtures.topic()
        XCTAssertFalse(HomeFeedPage(items: [a, t], number: 2, size: 2, total: 4).hasMore)
        XCTAssertTrue(HomeFeedPage(items: [a, t], number: 1, size: 2, total: 4).hasMore)
        XCTAssertTrue(HomeFeedPage(items: [a, t], number: 1, size: 2).hasMore)
        XCTAssertFalse(TopicPage(rows: [], pageNumber: 2, pageSize: 20, total: 40).hasMore)
        XCTAssertTrue(TopicPage(rows: [], pageNumber: 1, pageSize: 20, total: 40).hasMore)
    }
    func testTopicStreamCarriesServerTotal() async throws {
        let transport = HomeFeedTransport()
        transport.response = #"{"code":200,"data":{"rows":[],"total":20}}"#
        let page = try await service(transport).page(query: HomeFeedQuery(kind: .topics, pageSize: 20), number: 1, token: nil)
        XCTAssertEqual(page.total, 20); XCTAssertFalse(page.hasMore)
    }
    func testLIVERequiresKnownInstantAndDoesNotInventRegion() throws {
        let china = try XCTUnwrap(TimeZone(identifier: "Asia/Shanghai"))
        XCTAssertNil(HomeFeedDate.parse("2026-10-01 08:00:00"))
        XCTAssertEqual(HomeFeedDate.parse("2026-10-01 08:00:00", sourceTimeZone: china), HomeFeedDate.parse("2026-10-01T00:00:00Z"))
        XCTAssertNil(HomeFeedDate.parse("2026-02-30 08:00:00", sourceTimeZone: china))
        XCTAssertNil(HomeFeedDate.parse("2026-10-01T08:00:00+24:00"))
        XCTAssertNil(HomeFeedDate.parse("0000000000")); XCTAssertNil(HomeFeedDate.parse("bad"))
        XCTAssertEqual(HomeFeedDate.parse("1700000000"), HomeFeedDate.parse("1700000000000"))
        let english = Locale(identifier: "en_US")
        let shown = HomeFeedDate.display("2026-10-01T00:00:00Z", locale: english, displayTimeZone: china)
        XCTAssertEqual(shown, HomeFeedDate.display("2026-10-01T08:00:00+08:00", locale: english, displayTimeZone: china))
        XCTAssertTrue(shown.contains("Oct") && shown.contains("8:00"), shown)
        XCTAssertEqual(HomeFeedDate.display("2026-10-01 08:00:00", locale: english, displayTimeZone: china), "2026-10-01 08:00:00")
        XCTAssertEqual(HomeFeedDate.display("soon", locale: english, displayTimeZone: china), "soon")
        XCTAssertEqual(HomeFeedDate.display(nil, locale: english, displayTimeZone: china), "—")
        let a = try HomeFeedSyntheticFixtures.activity(); let start = try XCTUnwrap(HomeFeedDate.parse(a.startDate))
        XCTAssertFalse(a.isLive(at: start.addingTimeInterval(-1))); XCTAssertTrue(a.isLive(at: start))
        XCTAssertFalse(try HomeFeedSyntheticFixtures.topic().isLive(at: .distantFuture, sourceTimeZone: china))
    }
    func testActivityQueryUsesPublicReadFiltersAndNoLocationOrCurrency() async throws {
        let transport = HomeFeedTransport()
        _ = try await service(transport).page(query: HomeFeedQuery(kind: .activities, keyword: "river", categoryID: 2), number: 3, token: nil)
        let request = try XCTUnwrap(transport.requests.first)
        XCTAssertEqual(request.url?.path, "/test/api/activity/list"); XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
        for (key, value) in ["is_my": "0", "status": "1", "sort_type": "1", "keyword": "river", "category_id": "2", "pageNum": "3", "pageSize": "20"] {
            XCTAssertTrue(fields(request).contains("name=\"\(key)\"\r\n\r\n\(value)\r\n"))
        }
        for key in ["latitude", "longitude", "currency", "city_keyword"] { XCTAssertFalse(fields(request).contains("name=\"\(key)\"")) }
    }
    func testUpcomingAndNearbyHaveDistinctSourceRequests() async throws {
        let transport = HomeFeedTransport(); let api = try service(transport)
        _ = try await api.section(.nearby, token: nil); _ = try await api.section(.upcoming, token: nil)
        XCTAssertTrue(fields(transport.requests[0]).contains("name=\"sort_type\"\r\n\r\n2\r\n"))
        XCTAssertTrue(fields(transport.requests[1]).contains("name=\"is_my\"\r\n\r\n2\r\n"))
        // PC-A-1-1: 即将上线 matches MP index.js:773-779.
        for (key, value) in ["status": "2", "sort_type": "2", "pageSize": "4"] {
            XCTAssertTrue(fields(transport.requests[1]).contains("name=\"\(key)\"\r\n\r\n\(value)\r\n"))
        }
        XCTAssertTrue(fields(transport.requests[0]).contains("name=\"pageSize\"\r\n\r\n4\r\n"))
    }
    /// allin4-01: 推荐主题 of a city = its first thirty themes (`city_keyword`): best rated first, a rating nobody gave does
    /// not count, then the recommended ones, then the server's order; five at most.
    func testRecommendedOfACityRanksByRatingThenRecommendedThenServerOrder() async throws {
        let transport = HomeFeedTransport(); let api = try service(transport)
        transport.response = #"{"code":200,"data":{"rows":[{"id":1,"name":"a"},{"id":2,"name":"b","averageRating":4.5,"ratingTotal":2},{"id":3,"name":"c","averageRating":5.0,"ratingTotal":0},{"id":4,"name":"d","averageRating":4.9,"ratingTotal":1},{"id":5,"name":"e","averageRating":4.5,"ratingTotal":9,"isRecommend":1},{"id":6,"name":"f","isRecommend":1}]}}"#
        let items = try await HomeFeedService.$homeCity.withValue("上海") { try await api.section(.recommended, token: nil) }
        XCTAssertEqual(items.map(\.id), [.topic(4), .topic(5), .topic(2), .topic(6), .topic(1)])
        XCTAssertEqual(transport.requests.count, 1)
        let request = try XCTUnwrap(transport.requests.first)
        XCTAssertEqual(request.url?.path, "/test/api/topic/list")
        for (key, value) in ["city_keyword": "上海", "is_my": "0", "pageNum": "1", "pageSize": "30"] {
            XCTAssertTrue(fields(request).contains("name=\"\(key)\"\r\n\r\n\(value)\r\n"), key)
        }
        XCTAssertFalse(fields(request).contains("name=\"is_recommend\""))
    }
    /// allin4-01: 附近 of a city = its first six themes in the server's order, never the open activities.
    func testNearbyOfACityListsTheCitysThemes() async throws {
        let transport = HomeFeedTransport(); let api = try service(transport)
        transport.response = #"{"code":200,"data":{"rows":[{"id":1,"name":"a"},{"id":2,"name":"b","averageRating":4.5,"ratingTotal":3},{"id":3,"name":"c"}]}}"#
        let items = try await HomeFeedService.$homeCity.withValue("上海") { try await api.section(.nearby, token: nil) }
        XCTAssertEqual(items.map(\.id), [.topic(1), .topic(2), .topic(3)])
        XCTAssertEqual(transport.requests.map { $0.url?.path }, ["/test/api/topic/list"])
        let request = try XCTUnwrap(transport.requests.first)
        for (key, value) in ["city_keyword": "上海", "pageSize": "6"] {
            XCTAssertTrue(fields(request).contains("name=\"\(key)\"\r\n\r\n\(value)\r\n"), key)
        }
    }
    /// allin4-01: a city without themes: the same read once more without the city, and only once.
    func testACityWithoutThemesIsReadOnceMoreWithoutTheCity() async throws {
        let reads: [(HomeFeedSection, String)] = [(.recommended, "30"), (.nearby, "6")]
        for (section, size) in reads {
            let transport = HomeFeedTransport(); let api = try service(transport)
            transport.queue = [#"{"code":200,"data":{"rows":[]}}"#, #"{"code":200,"data":{"rows":[{"id":9,"name":"z"}]}}"#]
            let items = try await HomeFeedService.$homeCity.withValue("宁波") { try await api.section(section, token: nil) }
            XCTAssertEqual(items.map(\.id), [.topic(9)])
            XCTAssertEqual(transport.requests.map { $0.url?.path }, ["/test/api/topic/list", "/test/api/topic/list"])
            XCTAssertEqual(transport.requests.map { fields($0).contains("name=\"city_keyword\"") }, [true, false])
            for request in transport.requests {
                XCTAssertTrue(fields(request).contains("name=\"pageSize\"\r\n\r\n\(size)\r\n"))
                XCTAssertFalse(fields(request).contains("name=\"is_recommend\""))
            }
            transport.requests = []
            let none = try await HomeFeedService.$homeCity.withValue("宁波") { try await api.section(section, token: nil) }
            XCTAssertTrue(none.isEmpty)
            XCTAssertEqual(transport.requests.count, 2)
        }
    }
    /// allin4-01: a read that failed, the first or the second, is a failure and never an empty list.
    func testAFailedCityReadIsAFailure() async throws {
        let failed = #"{"code":500,"data":null}"#
        let empty = #"{"code":200,"data":{"rows":[]}}"#
        let cases: [([String], Int)] = [([failed], 1), ([empty, failed], 2)]
        for section in [HomeFeedSection.recommended, .nearby] {
            for (answers, count) in cases {
                let transport = HomeFeedTransport(); let api = try service(transport)
                transport.queue = answers
                do {
                    _ = try await HomeFeedService.$homeCity.withValue("宁波") { try await api.section(section, token: nil) }
                    XCTFail("a failed city read")
                } catch { XCTAssertEqual(error as? APIError, .businessCode(500)) }
                XCTAssertEqual(transport.requests.count, count)
            }
        }
    }
    /// allin4-01: without a city both sections stay as they were.
    func testWithoutACityTheSectionsKeepTheirReads() async throws {
        let transport = HomeFeedTransport(); let api = try service(transport)
        _ = try await api.section(.recommended, token: nil); _ = try await api.section(.nearby, token: nil)
        XCTAssertEqual(transport.requests.map { $0.url?.path }, ["/test/api/topic/list", "/test/api/activity/list"])
        XCTAssertTrue(fields(transport.requests[0]).contains("name=\"is_recommend\"\r\n\r\n1\r\n"))
        XCTAssertTrue(fields(transport.requests[0]).contains("name=\"pageSize\"\r\n\r\n5\r\n"))
        for request in transport.requests { XCTAssertFalse(fields(request).contains("name=\"city_keyword\"")) }
    }
    func testErrorsRemainErrorsAndInvalidQueryNeverSends() async throws {
        let transport = HomeFeedTransport(); let api = try service(transport)
        do { _ = try await api.page(query: HomeFeedQuery(categoryID: -2), number: 1, token: nil); XCTFail() } catch { XCTAssertEqual(error as? APIError, .invalidRequest) }
        XCTAssertTrue(transport.requests.isEmpty)
        for (response, status, expected) in [("bad", 401, APIError.unauthorized), (#"{"code":401,"data":"wrong"}"#, 200, .unauthorized), (#"{"code":500,"data":null}"#, 200, .businessCode(500)), ("bad", 200, .malformedResponse)] {
            transport.response = response; transport.status = status
            do { _ = try await api.page(query: HomeFeedQuery(kind: .activities), number: 1, token: nil); XCTFail() } catch { XCTAssertEqual(error as? APIError, expected) }
        }
    }
    @MainActor func testGuestToAccountTransitionDropsStaleUnauthorizedWithoutLogout() async throws {
        let transport = HomeFeedSuspendedTransport()
        var session: HomeFeedSession?
        var unauthorized = 0
        let reader = HomeFeedSessionReader(service: try service(transport), currentSession: { session }, onUnauthorized: { _ in unauthorized += 1 })
        let scope = reader.scope
        let task = Task { try await reader.page(query: HomeFeedQuery(kind: .activities), number: 1) }
        while transport.continuation == nil { await Task.yield() }
        session = try HomeFeedSession(accountID: 2, epoch: 1, token: "synthetic-token")
        XCTAssertNotEqual(scope, reader.scope)
        transport.continuation?.resume(returning: (Data("bad".utf8), 401)); transport.continuation = nil
        do { _ = try await task.value; XCTFail() } catch { XCTAssertTrue(error is CancellationError) }
        XCTAssertEqual(unauthorized, 0)
    }
    @MainActor func testSameAccountNewEpochDropsLateSuccessfulContent() async throws {
        let transport = HomeFeedSuspendedTransport()
        var session = try HomeFeedSession(accountID: 2, epoch: 1, token: "synthetic-token")
        let reader = HomeFeedSessionReader(service: try service(transport), currentSession: { session })
        let task = Task { try await reader.page(query: HomeFeedQuery(kind: .activities), number: 1) }
        while transport.continuation == nil { await Task.yield() }
        session = try HomeFeedSession(accountID: 2, epoch: 2, token: "synthetic-token")
        transport.continuation?.resume(returning: (Data(#"{"code":200,"data":{"rows":[]}}"#.utf8), 200)); transport.continuation = nil
        do { _ = try await task.value; XCTFail() } catch { XCTAssertTrue(error is CancellationError) }
    }

    @MainActor func testRoleOnlyAndUnobservedRoleABARetireReaderScope() async throws {
        let transport = HomeFeedTransport()
        var session = try HomeFeedSession(accountID: 7, epoch: 1, token: "synthetic", role: "player", viewerRevision: 1)
        let reader = HomeFeedSessionReader(service: try service(transport), currentSession: { session })
        let first = reader.scope
        session = try HomeFeedSession(accountID: 7, epoch: 1, token: "synthetic", role: "merchant", viewerRevision: 2)
        XCTAssertNotEqual(reader.scope, first)
        let beforeABA = reader.scope
        session = try HomeFeedSession(accountID: 7, epoch: 1, token: "synthetic", role: "player", viewerRevision: 3)
        session = try HomeFeedSession(accountID: 7, epoch: 1, token: "synthetic", role: "merchant", viewerRevision: 4)
        XCTAssertNotEqual(reader.scope, beforeABA)
        XCTAssertTrue(transport.requests.isEmpty)
    }
    func testSurfaceStatesUseEmDashForUnknownAndDoNotInventZero() throws {
        XCTAssertEqual(HomeFeedSurfaceState.unknownText, "—")
        XCTAssertEqual(HomeFeedSurfaceState.slot(failed: false, loaded: false, loading: false, isEmpty: true), .loading)
        XCTAssertEqual(HomeFeedSurfaceState.slot(failed: false, loaded: false, loading: true, isEmpty: true), .loading)
        XCTAssertEqual(HomeFeedSurfaceState.slot(failed: true, loaded: false, loading: false, isEmpty: true), .error)
        XCTAssertEqual(HomeFeedSurfaceState.slot(failed: true, loaded: true, loading: true, isEmpty: false), .error)
        XCTAssertEqual(HomeFeedSurfaceState.slot(failed: false, loaded: true, loading: false, isEmpty: true), .empty)
        XCTAssertEqual(HomeFeedSurfaceState.slot(failed: false, loaded: true, loading: false, isEmpty: false), .ready)
        XCTAssertEqual(HomeFeedAmountState(nil).text, "—")
        XCTAssertNotEqual(HomeFeedAmountState(nil).text, "0")
        XCTAssertEqual(HomeFeedAmountState(Decimal(0)).text, "0")
        XCTAssertEqual(HomeFeedTextState(optional: nil).text, "—")
        XCTAssertEqual(HomeFeedTextState(optional: "  ").text, "—")
        XCTAssertEqual(HomeFeedTextState(optional: "soon").text, "soon")
        let missing = try JSONDecoder().decode(ActivitySummary.self, from: HomeFeedFixtureData.missingFactsActivity)
        let unknown = HomeFeedItem.activity(missing)
        XCTAssertNil(unknown.amount)
        XCTAssertEqual(unknown.amountState, .unknown)
        XCTAssertEqual(unknown.amountState.text, "—")
        XCTAssertEqual(unknown.placeState.text, "—")
        XCTAssertEqual(unknown.dateState.text, "—")
        let listedZero = try JSONDecoder().decode(ActivitySummary.self, from: HomeFeedFixtureData.activity)
        XCTAssertEqual(listedZero.minimumAmount, Decimal.zero)
        XCTAssertEqual(HomeFeedItem.activity(listedZero).amountState.text, "0")
        let priced = try JSONDecoder().decode(TopicSummary.self, from: HomeFeedFixtureData.topic)
        let pricedAmount = try XCTUnwrap(priced.minimumAmount)
        XCTAssertEqual(pricedAmount, Decimal(string: "12.5"))
        let pricedText = HomeFeedItem.topic(priced).amountState.text
        XCTAssertEqual(pricedText, NSDecimalNumber(decimal: pricedAmount).stringValue)
        XCTAssertNotEqual(pricedText, "—")
        XCTAssertNotEqual(pricedText, "0")
        let empty = try JSONDecoder().decode(ActivityListResponse.self, from: HomeFeedFixtureData.emptyActivityPage)
        XCTAssertTrue(empty.rows.isEmpty)
    }
    func testDefaultRoleAndRevisionPreserveConstructionAndExactIdentity() throws {
        let original = try HomeFeedSession(accountID: 7, epoch: 1, token: "synthetic")
        XCTAssertEqual(original, try HomeFeedSession(accountID: 7, epoch: 1, token: "synthetic", role: nil, viewerRevision: 0))
        XCTAssertNotEqual(original, try HomeFeedSession(accountID: 7, epoch: 1, token: "synthetic", role: "player"))
        XCTAssertNotEqual(original, try HomeFeedSession(accountID: 7, epoch: 1, token: "synthetic", viewerRevision: 1))
        XCTAssertNotEqual(original, try HomeFeedSession(accountID: 7, epoch: 1, token: "other"))
    }

}
