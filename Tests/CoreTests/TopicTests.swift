import XCTest
@testable import QuestifyCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

private final class TopicTransport: HTTPTransport {
    var response: String
    var status: Int
    var requests: [URLRequest] = []
    init(_ response: String = #"{"code":200,"data":{"rows":[]}}"#, status: Int = 200) {
        self.response = response; self.status = status
    }
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request); return (Data(response.utf8), status)
    }
}
private final class TopicSuspendedTransport: HTTPTransport {
    private let lock = NSLock()
    private var _continuation: CheckedContinuation<(Data, Int), Error>?
    private var _requests: [URLRequest] = []
    var continuation: CheckedContinuation<(Data, Int), Error>? {
        lock.withLock { _continuation }
    }
    var requests: [URLRequest] {
        lock.withLock { _requests }
    }
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        lock.withLock { _requests.append(request) }
        return try await withCheckedThrowingContinuation { cont in
            lock.withLock { _continuation = cont }
        }
    }
    func finish(_ json: String, status: Int = 200) {
        let cont = lock.withLock {
            let current = _continuation
            _continuation = nil
            return current
        }
        cont?.resume(returning: (Data(json.utf8), status))
    }
}
final class TopicTests: XCTestCase {
    private func decode<T: Decodable>(_ type: T.Type, _ json: String) throws -> T {
        try JSONDecoder().decode(type, from: Data(json.utf8))
    }
    func testTopicDisplayDoesNotPromoteCollaboratorsOrPublisherToInitiator() throws {
        let base = #"{"id":7,"name":"Synthetic route","clubName":"Synthetic club","isOwner":1"#
        let expected = try decode(TopicDetail.self, base + "}")
        for fields in [
            #", "collaboratorsList":null"#,
            #", "collaboratorsList":[]"#,
            #", "collaboratorsList":[{"memberId":41,"memberRealName":"First collaborator","memberAvatar":"first-avatar"}]"#,
            #", "collaboratorsList":[{"memberId":42,"memberRealName":"Other collaborator"},{"memberId":41,"memberRealName":"First collaborator"}]"#,
            #", "memberId":99,"umsMember":{"id":99,"nickname":"Public publisher","avatar":"publisher-avatar"},"contentPublisherName":"Content entity","collaboratorsList":[{"memberId":41,"memberRealName":"Collaborator"}]"#
        ] {
            let actual = try decode(TopicDetail.self, base + fields + "}")
            if fields.contains("contentPublisherName") {
                // 252af5c46 (MP player-content contract): the publisher line is the content entity's name, never a
                // collaborator or the member's nickname; memberId is kept only as the non-displayed owner id.
                XCTAssertEqual(actual.publisher?.name, "Content entity")
                XCTAssertFalse(["Public publisher", "Collaborator"].contains(actual.publisher?.name ?? ""))
                XCTAssertEqual(actual.ownerMemberID, 99)
            } else {
                XCTAssertEqual(actual, expected, "Unrendered person data must not become initiator attribution")
            }
            XCTAssertEqual(actual.clubName, "Synthetic club")
            XCTAssertTrue(actual.isOwner)
        }
    }
    func testOmittingInitiatorPreservesSeparateCollaboratorReviewEvidenceAndOwnerProof() throws {
        let raw = #"{"id":7,"name":"Synthetic route","isOwner":0,"betaFlag":1,"productType":1,"storyLocked":false,"totalChapterCount":0,"chaptersList":[],"omsTicketList":[],"collaboratorsList":[{"memberId":41,"memberRealName":"Collaborator","memberAvatar":"collaborator-avatar"}]}"#
        let detail = try decode(TopicDetail.self, raw)
        let evidence = try XCTUnwrap(detail.publisherAuthoritySource)
        XCTAssertFalse(detail.isOwner)
        XCTAssertFalse(evidence.viewerIsOwner, "A collaborator does not grant creator authority")
        XCTAssertEqual(evidence.stableFacts.object?["collaboratorsList"]?.array?.first?.object?["memberId"]?.integer, 41)
        XCTAssertEqual(evidence.stableFacts.object?["collaboratorsList"]?.array?.first?.object?["memberRealName"]?.text, "Collaborator")
        XCTAssertEqual(evidence.stableFacts.object?["collaboratorsList"]?.array?.first?.object?["memberAvatar"]?.text, "collaborator-avatar")
        let changed = raw.replacingOccurrences(of: "Collaborator", with: "Renamed collaborator")
        XCTAssertNotEqual(try decode(TopicDetail.self, changed).publisherAuthoritySource, evidence)
        let missingOwner = raw.replacingOccurrences(of: #""isOwner":0,"#, with: "")
        XCTAssertNil(try decode(TopicDetail.self, missingOwner).publisherAuthoritySource)
    }
    func testFullRouteCountPreservesUnknownZeroAndAuthoritativeTotal() throws {
        for fields in ["", ",\"locationCount\":null", ",\"locationCount\":-1"] {
            let raw = "{\"id\":7\(fields),\"chaptersList\":[{\"id\":11,\"nodes\":[{\"id\":21}]}]}"
            XCTAssertNil(try decode(TopicSummary.self, raw).locationCount)
            XCTAssertNil(try decode(TopicDetail.self, raw).locationCount)
        }
        for count in [0, 9, 3_000_000_000] {
            let raw = "{\"id\":7,\"locationCount\":\(count),\"storyLocked\":true,\"totalChapterCount\":4,\"chaptersList\":[{\"id\":11,\"nodes\":[{\"id\":21}]}]}"
            XCTAssertEqual(try decode(TopicSummary.self, raw).locationCount, count)
            let detail = try decode(TopicDetail.self, raw)
            XCTAssertEqual(detail.locationCount, count)
            XCTAssertEqual(detail.chapters.flatMap(\.nodes).count, 1)
            XCTAssertTrue(detail.storyLocked)
            XCTAssertEqual(detail.totalChapterCount, 4)
        }
    }
    private func service(_ transport: any HTTPTransport) throws -> TopicService {
        try TopicService(configuration: APIConfiguration(baseURL: URL(string: "https://example.com/test/")!), transport: transport)
    }
    private func body(_ request: URLRequest) -> String { String(data: request.httpBody ?? Data(), encoding: .utf8) ?? "" }
    func testPublicListExactMultipartFieldsAndRawToken() async throws {
        let t = TopicTransport()
        let page = try await service(t).list(query: TopicQuery(keyword: "forest & river", categoryID: "12", recommend: true, pageSize: 10), pageNumber: 2, token: "synthetic-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/test/api/topic/list")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "synthetic-token")
        XCTAssertTrue(request.value(forHTTPHeaderField: "Content-Type")?.hasPrefix("multipart/form-data; boundary=") == true)
        for (key, value) in ["is_my": "0", "pageNum": "2", "pageSize": "10", "keyword": "forest & river", "category_id": "12", "is_recommend": "1"] {
            XCTAssertTrue(body(request).contains("name=\"\(key)\"\r\n\r\n\(value)\r\n"))
        }
        XCTAssertEqual(page.pageNumber, 2); XCTAssertFalse(page.hasMore)
        XCTAssertEqual(request.cachePolicy, .reloadIgnoringLocalCacheData)
    }
    func testGuestAndNilOptionalFiltersNeverAddAuthOrPrivateList() async throws {
        let t = TopicTransport()
        _ = try await service(t).list()
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
        for absent in ["keyword", "city_keyword", "category_id", "is_recommend", "isMy", "page_num"] { XCTAssertFalse(body(request).contains("name=\"\(absent)\"")) }
        XCTAssertTrue(body(request).contains("name=\"is_my\"\r\n\r\n0\r\n"))
    }
    /// allin4-01: the city goes as `city_keyword`; one longer than the server takes is never sent.
    func testCityKeywordIsSentAndHasALimit() async throws {
        let t = TopicTransport()
        _ = try await service(t).list(query: TopicQuery(cityKeyword: "上海"))
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertTrue(body(request).contains("name=\"city_keyword\"\r\n\r\n上海\r\n"))
        _ = try await service(t).list(query: TopicQuery(cityKeyword: String(repeating: "城", count: 50)))
        XCTAssertEqual(t.requests.count, 2)
        do {
            _ = try await service(t).list(query: TopicQuery(cityKeyword: String(repeating: "城", count: 51)))
            XCTFail("a city of 51 characters")
        } catch { XCTAssertEqual(error as? APIError, .invalidRequest) }
        XCTAssertEqual(t.requests.count, 2)
    }
    func testPageEnvelopesUseNestedRowsThenRootFallback() async throws {
        for json in [#"{"code":200,"data":{"rows":[{"id":7,"name":"Nested"}]},"rows":[{"id":8,"name":"Root"}]}"#,
                     #"{"code":200,"data":{},"rows":[{"id":7,"name":"Root"}]}"#,
                     #"{"code":200,"rows":[{"id":7,"name":"Root"}]}"#] {
            let result = try await service(TopicTransport(json)).list()
            XCTAssertEqual(result.rows.map(\.id), [7])
        }
        do { _ = try await service(TopicTransport(#"{"code":200,"data":[{"id":7}]}"#)).list(); XCTFail("Bare arrays are not source list pages") }
        catch { XCTAssertEqual(error as? APIError, .malformedResponse) }
    }
    func testAuthFailurePrecedesPayloadAndBusinessFailuresAreNotEmptySuccess() async throws {
        for (json, status, expected) in [("html", 401, APIError.unauthorized), (#"{"code":401,"data":"bad"}"#, 200, .unauthorized), (#"{"code":500,"data":null}"#, 200, .businessCode(500)), ("html", 503, .httpStatus(503))] {
            do { _ = try await service(TopicTransport(json, status: status)).detail(id: 7); XCTFail() }
            catch { XCTAssertEqual(error as? APIError, expected) }
        }
    }
    func testDetailDocumentIsTheSameInfoToUserBody() async throws {
        let json = #"{"code":200,"data":{"id":7,"name":"Synthetic","chaptersList":[{"id":11,"routeGeometry":"keep"}]}}"#
        let t = TopicTransport(json)
        let doc = try await service(t).detailDocument(id: 7)
        XCTAssertEqual(doc.detail.id, 7)
        XCTAssertEqual(doc.detail.chapters.map(\.id), [11])
        XCTAssertEqual(doc.body, Data(json.utf8))
        XCTAssertTrue(String(decoding: doc.body, as: UTF8.self).contains("routeGeometry"))
        XCTAssertEqual(t.requests.count, 1)
        XCTAssertEqual(t.requests[0].url?.path, "/test/api/topic/info-to-user")
        let awaited = try await service(t).detail(id: 7).id
        XCTAssertEqual(awaited, 7)
        XCTAssertEqual(t.requests.count, 2)
    }
    func testDetailUsesOnlyInfoToUserAndRejectsWrongResource() async throws {
        let t = TopicTransport(#"{"code":200,"data":{"id":7,"name":"Synthetic"}}"#)
        let value = try await service(t).detail(id: 7)
        XCTAssertEqual(value.id, 7); XCTAssertEqual(t.requests.count, 1)
        XCTAssertEqual(t.requests[0].url?.path, "/test/api/topic/info-to-user")
        XCTAssertTrue(body(t.requests[0]).contains("name=\"id\"\r\n\r\n7\r\n"))
        for json in [#"{"code":200,"data":null}"#, #"{"code":200,"data":{"id":8,"name":"Wrong"}}"#, #"{"code":200,"data":{"id":7,"name":" "}}"#] {
            do { _ = try await service(TopicTransport(json)).detail(id: 7); XCTFail() }
            catch { XCTAssertEqual(error as? TopicReadFailure, .unavailable) }
        }
    }
    func testInvalidRequestDoesNotTouchTransport() async throws {
        let t = TopicTransport()
        let api = try service(t)
        for id in [0, -1] { do { _ = try await api.detail(id: id); XCTFail() } catch { XCTAssertEqual(error as? APIError, .invalidRequest) } }
        for query in [TopicQuery(pageSize: 0), TopicQuery(pageSize: 101)] {
            do { _ = try await api.list(query: query); XCTFail() } catch { XCTAssertEqual(error as? APIError, .invalidRequest) }
        }
        do { _ = try await api.list(pageNumber: 0); XCTFail() } catch { XCTAssertEqual(error as? APIError, .invalidRequest) }
        XCTAssertTrue(t.requests.isEmpty)
    }
    func testSummaryAliasesPricesAndStrictIDs() throws {
        let a = try decode(TopicSummary.self, #"{"id":"9","name":"A","imgUrl":"primary","picUrl":"fallback","description":"first","subtitle":"second","minAmout":0,"start_date":"later","betaFlag":"1"}"#)
        XCTAssertEqual(a.imageURL, "primary"); XCTAssertEqual(a.introduction, "first")
        XCTAssertEqual(a.minimumAmount, 0); XCTAssertEqual(a.startDate, "later"); XCTAssertEqual(a.betaFlag, 1)
        let b = try decode(TopicSummary.self, #"{"id":9,"name":"B","minAmount":50}"#)
        XCTAssertNil(b.minimumAmount)
        for raw in [#"{"name":"x"}"#, #"{"id":0}"#, #"{"id":-1}"#] { XCTAssertThrowsError(try decode(TopicSummary.self, raw)) }
    }
    func testNestedDetailPreservesOrderAndUnknownAmounts() throws {
        let d = try decode(TopicDetail.self, TopicSyntheticFixtures.detailJSON)
        XCTAssertEqual(d.chapters.map(\.id), [11, 12]); XCTAssertEqual(d.chapters[0].nodes.map(\.id), [21, 22])
        // P3 C9: chapter `totalTime` is seconds ("90" → 90 s → about 2 minutes), never 90 minutes.
        XCTAssertEqual(d.chapters[0].totalTimeSeconds, 90)
        XCTAssertEqual(TopicChapterCards.minutes(d.chapters[0]), 2)
        XCTAssertEqual(d.chapters[0].nodes[0].images, ["one", "two", "three"])
        XCTAssertNil(d.chapters[0].nodes[0].template?.validationMethod)
        XCTAssertEqual(d.chapters[0].nodes[0].template?.validationMethodText, "Ask the host")
        XCTAssertEqual(d.chapters[0].nodes[0].merchants.first?.name, "Synthetic cafe")
        XCTAssertEqual(d.tickets.first?.remaining, 0)
        XCTAssertNil(d.tickets.first?.price); XCTAssertNil(d.selfPlayPrice); XCTAssertNil(d.merchantCount)
        XCTAssertEqual(d.comments.first?.contents, "Synthetic review")
        XCTAssertEqual(d.tickets.first?.registrants.first?.nickname, "Example player")
    }
    func testPaywallFallbackAndGateMatrix() throws {
        func detail(_ fields: String) throws -> TopicDetail { try decode(TopicDetail.self, "{\"id\":7,\"name\":\"Synthetic\",\(fields)}") }
        let locked = try detail("\"storyLocked\":1,\"totalChapterCount\":4,\"chaptersList\":[{\"id\":1}]")
        XCTAssertEqual(locked.lockedChapterCount, 3); XCTAssertTrue(locked.showStoryPaywall)
        let overUnlocked = try detail("\"storyLocked\":true,\"totalChapterCount\":2,\"unlockedChapterCount\":9")
        XCTAssertEqual(overUnlocked.lockedChapterCount, 0); XCTAssertFalse(overUnlocked.showStoryPaywall)
        XCTAssertFalse(try detail("\"storyLocked\":false,\"totalChapterCount\":4").showStoryPaywall)
        for (fields, gate) in [("\"isSignUp\":1,\"lifecycle\":1,\"merchantClosed\":true", TopicAvailability.purchased), ("\"lifecycle\":1", .recruiting), ("\"lifecycle\":2", .pricing), ("\"merchantClosed\":true,\"selfPlay\":1", .merchantClosed), ("\"selfPlay\":1", .selfPlay), ("\"selfPlayPrice\":0", .sessions), ("\"lifecycle\":null", .sessions)] {
            XCTAssertEqual(try detail(fields).availability, gate)
        }
        XCTAssertFalse(try detail("\"merchantClosed\":true").canOfferPurchase)
        XCTAssertFalse(try detail("\"lifecycle\":2").canOfferPurchase)
        XCTAssertTrue(try detail("\"lifecycle\":null").canOfferPurchase)
        XCTAssertFalse(try detail("\"isOwner\":\"1\"").isOwner)
        XCTAssertTrue(try detail("\"isOwner\":1").isOwner)
    }
    func testPaginationDeduplicatesWithoutLosingFullPageContinuation() throws {
        let a = try decode(TopicSummary.self, #"{"id":1,"name":"a"}"#)
        let b = try decode(TopicSummary.self, #"{"id":2,"name":"b"}"#)
        var pages = TopicPagination()
        try pages.accept(TopicPage(rows: [a, a], pageNumber: 1, pageSize: 2))
        XCTAssertEqual(pages.rows.count, 1); XCTAssertTrue(pages.hasMore); XCTAssertEqual(pages.nextPage, 2)
        XCTAssertThrowsError(try pages.accept(TopicPage(rows: [b], pageNumber: 1, pageSize: 2)))
        try pages.accept(TopicPage(rows: [a, b], pageNumber: 2, pageSize: 2))
        XCTAssertEqual(pages.rows.map(\.id), [1, 2]); XCTAssertTrue(pages.hasMore)
        try pages.accept(TopicPage(rows: [], pageNumber: 3, pageSize: 2)); XCTAssertFalse(pages.hasMore)
        pages.reset(); XCTAssertTrue(pages.rows.isEmpty); XCTAssertEqual(pages.nextPage, 1)
    }
    @MainActor func testStaleSuccessAnd401CannotCrossAccountEpochTokenOrGuestChanges() async throws {
        let first = try TopicReadSession(accountID: 1, epoch: 1, token: "first-token")
        let transitions: [TopicReadSession?] = [nil,
            try TopicReadSession(accountID: 2, epoch: 1, token: "first-token"),
            try TopicReadSession(accountID: 1, epoch: 2, token: "first-token"),
            try TopicReadSession(accountID: 1, epoch: 1, token: "rotated-token")]
        for next in transitions {
            for unauthorized in [false, true] {
                var current: TopicReadSession? = first
                var invalidations = 0
                let transport = TopicSuspendedTransport()
                let reader = TopicSessionReader(service: try service(transport), currentSession: { current }, onUnauthorized: { _ in invalidations += 1 })
                let initialScope = reader.scope
                let task = Task { try await reader.topicDetail(id: 7) }
                while transport.continuation == nil { await Task.yield() }
                current = next
                XCTAssertNotEqual(initialScope, reader.scope)
                transport.finish(unauthorized ? #"{"code":401,"data":"bad"}"# : #"{"code":200,"data":{"id":7,"name":"Synthetic"}}"#)
                do { _ = try await task.value; XCTFail("Stale response was accepted") }
                catch { XCTAssertTrue(error is CancellationError) }
                XCTAssertEqual(invalidations, 0)
            }
        }
    }
    @MainActor func testGuestSuccessIsDiscardedOnLoginAndCurrent401InvalidatesOnlyCurrentSession() async throws {
        var current: TopicReadSession?
        var invalidations = 0
        let t = TopicSuspendedTransport()
        let reader = TopicSessionReader(service: try service(t), currentSession: { current }, onUnauthorized: { _ in invalidations += 1 })
        let task = Task { try await reader.topicList(query: TopicQuery(), pageNumber: 1) }
        while t.continuation == nil { await Task.yield() }
        current = try TopicReadSession(accountID: 1, epoch: 2, token: "test-token")
        t.finish(#"{"code":200,"data":{"rows":[]}}"#)
        do { _ = try await task.value; XCTFail() } catch { XCTAssertTrue(error is CancellationError) }
        let second = Task { try await reader.topicDetail(id: 7) }
        while t.continuation == nil { await Task.yield() }
        t.finish(#"{"code":401}"#)
        do { _ = try await second.value; XCTFail() } catch { XCTAssertEqual(error as? APIError, .unauthorized) }
        XCTAssertEqual(invalidations, 1)
    }
    @MainActor func testCancellationDropsCompletionAndNoServiceNeverStartsTransport() async throws {
        let t = TopicSuspendedTransport()
        let session = try TopicReadSession(accountID: 1, epoch: 1, token: "test-token")
        var invalidations = 0
        let reader = TopicSessionReader(service: try service(t), currentSession: { session }, onUnauthorized: { _ in invalidations += 1 })
        let task = Task { try await reader.topicDetail(id: 7) }
        while t.continuation == nil { await Task.yield() }
        task.cancel()
        t.finish(#"{"code":401}"#)
        do { _ = try await task.value; XCTFail() } catch { XCTAssertTrue(error is CancellationError) }
        XCTAssertEqual(invalidations, 0)
        let unconfigured = TopicSessionReader(service: nil, currentSession: { nil })
        do { _ = try await unconfigured.topicDetail(id: 7); XCTFail() }
        catch { XCTAssertEqual(error as? APIError, .notConfigured) }
        XCTAssertEqual(t.requests.count, 1)
    }

}
