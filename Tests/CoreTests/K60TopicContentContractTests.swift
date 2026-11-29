import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for topic list, favorites, topic actions and pricing (receipt
/// `docs/release/receipts/k60-contracts-d-r3.md`, slice 14). Reads go through the real `TopicService`,
/// `AccountCollectionService` and `PlayerContentGapService` with a recording transport; the topic actions and
/// the pricing writes are built with the real `PlayerContentMPContract` builders and nothing is sent.
@MainActor final class K60TopicContentContractTests: XCTestCase {
    private actor Recorder: HTTPTransport {
        private(set) var requests: [URLRequest] = []
        private let reply: Data
        init(_ json: String) { reply = Data(json.utf8) }
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, 200) }
    }

    private let baseURL = URL(string: "https://topic-content.test/prod-api/")!
    private let rootURL = URL(string: "https://topic-content.test")!
    private let token = "k60-topic-token"

    private func only(_ t: Recorder) async throws -> URLRequest {
        let requests = await t.requests
        XCTAssertEqual(requests.count, 1)
        return try XCTUnwrap(requests.first)
    }

    /// Field names of a multipart body built by `AuthRequestBuilder.makeFormRequest`.
    private func multipartNames(_ request: URLRequest) throws -> Set<String> {
        let text = String(decoding: try XCTUnwrap(request.httpBody), as: UTF8.self)
        let regex = try NSRegularExpression(pattern: "name=\"([A-Za-z0-9_]+)\"")
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return Set(regex.matches(in: text, range: range).compactMap { match in
            Range(match.range(at: 1), in: text).map { String(text[$0]) }
        })
    }

    private func urlForm(_ request: URLRequest) -> [String: String] {
        let text = String(decoding: request.httpBody ?? Data(), as: UTF8.self)
        let items = URLComponents(string: "?" + text)?.queryItems ?? []
        return Dictionary(uniqueKeysWithValues: items.map { ($0.name, $0.value ?? "") })
    }

    private func urlFormOrder(_ request: URLRequest) -> [String] {
        let text = String(decoding: request.httpBody ?? Data(), as: UTF8.self)
        return (URLComponents(string: "?" + text)?.queryItems ?? []).map(\.name)
    }

    private func queryNames(_ request: URLRequest) -> [String] {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [] }
        return (parts.queryItems ?? []).map(\.name)
    }

    private func json(_ request: URLRequest) throws -> [String: Any] {
        let body = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
    }

    private let topicRow = #"{"id":4102,"name":"外滩夜行 · 钟楼篇","imgUrl":"https://cdn.topic-content.test/t4102.jpg","description":"九个点位的夜间城市解谜","minAmout":39,"startDate":"2026-12-06","addressName":"外滩","isRecommend":1,"betaFlag":0,"isLike":1,"likeNum":128,"locationCount":9,"sysCategoryList":[{"categoryName":"城市解谜"},{"categoryName":" "}],"clubName":"申城夜行社","statusLabel":"报名中","productType":1,"enrollCount":36}"#

    // MARK: api/topic/list

    func testTopicListIsMultipartPostWithIsMyPagingFiltersAndDecodesTopicCardFields() async throws {
        let t = Recorder(#"{"code":200,"msg":"ok","data":{"rows":["# + topicRow + #"],"total":1}}"#)
        let service = TopicService(configuration: try APIConfiguration(baseURL: baseURL), transport: t)
        let query = TopicQuery(keyword: "夜行", categoryID: "12", recommend: true, pageSize: 10, sortType: "1")
        let page = try await service.list(query: query, pageNumber: 2, token: token)
        let request = try await only(t)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/topic/list")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(try multipartNames(request), ["is_my", "pageNum", "pageSize", "keyword", "category_id", "is_recommend", "sort_type"])
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), token)
        XCTAssertEqual(page.pageNumber, 2)
        let row = try XCTUnwrap(page.rows.first)
        XCTAssertEqual(row.id, 4102)
        XCTAssertEqual(row.name, "外滩夜行 · 钟楼篇")
        XCTAssertEqual(row.imageURL, "https://cdn.topic-content.test/t4102.jpg")
        XCTAssertEqual(row.introduction, "九个点位的夜间城市解谜")
        XCTAssertEqual(row.minimumAmount, Decimal(39))
        XCTAssertEqual(row.addressName, "外滩")
        XCTAssertEqual(row.isRecommend, 1)
        XCTAssertEqual(row.isLike, 1)
        XCTAssertEqual(row.likeCount, 128)
        XCTAssertEqual(row.locationCount, 9)
        XCTAssertEqual(row.categoryNames, ["城市解谜"])
        XCTAssertEqual(row.clubName, "申城夜行社")
        XCTAssertEqual(row.statusLabel, "报名中")
        XCTAssertEqual(row.productType, 1)
        XCTAssertEqual(row.signupCount, 36)
    }

    func testTopicListDefaultQuerySendsOnlyIsMyAndPaging() async throws {
        let t = Recorder(#"{"code":200,"msg":"ok","data":{"rows":[]}}"#)
        let service = TopicService(configuration: try APIConfiguration(baseURL: baseURL), transport: t)
        let page = try await service.list(token: token)
        let request = try await only(t)
        XCTAssertEqual(try multipartNames(request), ["is_my", "pageNum", "pageSize"])
        XCTAssertTrue(page.rows.isEmpty)
        XCTAssertFalse(page.hasMore)
    }

    func testDiscoverSearchTopicLaneIsURLEncodedPostWithoutIsMy() throws {
        let request = try PlayerContentMPContract.searchTopicList(baseURL: rootURL, keyword: "钟楼", pageNum: 1, pageSize: 20, categoryID: 12)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/topic/list")
        XCTAssertEqual(urlFormOrder(request), ["keyword", "pageNum", "pageSize", "category_id"])
        XCTAssertEqual(urlForm(request)["keyword"], "钟楼")
    }

    // MARK: api/topic/like_list, api/topic/like

    func testLikeListIsMultipartPostWithPagingOnlyAndDecodesFavoriteTopicRows() async throws {
        let t = Recorder(#"{"code":200,"msg":"ok","data":{"rows":["# + topicRow + #"],"total":1}}"#)
        let service = AccountCollectionService(configuration: try APIConfiguration(baseURL: baseURL), transport: t)
        let page = try await service.favorites(pageNumber: 1, pageSize: 10, token: token)
        let request = try await only(t)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/topic/like_list")
        XCTAssertEqual(try multipartNames(request), ["pageNum", "pageSize"])
        XCTAssertEqual(page.rows.map(\.id), [4102])
        XCTAssertEqual(page.rows.first?.favoriteCategoryText, "城市解谜")
        XCTAssertEqual(page.rows.first?.clubLabel, "申城夜行社")
        XCTAssertEqual(AccountCollectionTopicsPathPin.path, "/api/topic/like_list")
    }

    func testLikeListAcceptsABareDataArray() async throws {
        let t = Recorder(#"{"code":200,"msg":"ok","data":["# + topicRow + #"]}"#)
        let service = AccountCollectionService(configuration: try APIConfiguration(baseURL: baseURL), transport: t)
        let page = try await service.favorites(token: token)
        XCTAssertEqual(page.rows.count, 1)
    }

    func testLikeIsURLEncodedPostWithIDAndTypeOnlyRequestShape() throws {
        let request = try PlayerContentMPContract.like(baseURL: rootURL, id: 4102, type: 1)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/topic/like")
        XCTAssertEqual(urlFormOrder(request), ["id", "type"])
        XCTAssertEqual(urlForm(request), ["id": "4102", "type": "1"])
        let unlike = try PlayerContentMPContract.like(baseURL: rootURL, id: 4102, type: 0)
        XCTAssertEqual(urlForm(unlike)["type"], "0")
    }

    // MARK: topic actions (request shape only)

    func testBetaGraduateIsURLEncodedPostWithTopicIDOnly() throws {
        let request = try PlayerContentMPContract.betaGraduate(baseURL: rootURL, topicID: 4102)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/topic/beta/graduate")
        XCTAssertEqual(urlForm(request), ["topicId": "4102"])
        XCTAssertTrue((request.value(forHTTPHeaderField: "Content-Type") ?? "").hasPrefix("application/x-www-form-urlencoded"))
    }

    func testTransferToClubIsURLEncodedPostWithTopicIDAndClubIDNotJSON() throws {
        let request = try PlayerContentMPContract.transferToClub(baseURL: rootURL, topicID: 4102, clubID: 77)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/topic/transfer-to-club")
        XCTAssertEqual(urlFormOrder(request), ["topicId", "clubId"])
        XCTAssertEqual(urlForm(request), ["topicId": "4102", "clubId": "77"])
        XCTAssertNotEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
    }

    func testRecruitSlotQRCodeIsURLEncodedPostWithIDChapterIDAndScope() throws {
        let request = try PlayerContentMPContract.recruitSlotQrcode(baseURL: rootURL, id: 4102, chapterID: 81, scope: "club:3")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/topic/recruit-slot-qrcode")
        XCTAssertEqual(urlFormOrder(request), ["id", "chapterId", "scope"])
        XCTAssertEqual(urlForm(request), ["id": "4102", "chapterId": "81", "scope": "club:3"])
    }

    // MARK: api/topic/pricing/*

    func testSaleStatusIsGetWithTopicIDOnlyAndDecodesTheMessage() async throws {
        let t = Recorder(#"{"code":200,"msg":"ok","data":{"message":"终价已提交，等待上架审核","saleState":"PENDING_REVIEW"}}"#)
        let gap = PlayerContentGapService(baseURL: baseURL, token: { "k60-topic-token" }, transport: t)
        let reply = await gap.fetchTopicPricingSaleStatus(topicID: 4102)
        let request = try await only(t)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/prod-api/api/topic/pricing/sale-status")
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(queryNames(request), ["topicId"])
        let data = try XCTUnwrap(reply.data)
        XCTAssertEqual(data["message"].text, "终价已提交，等待上架审核")
        XCTAssertEqual(data["saleState"].text, "PENDING_REVIEW")
        let scoped = try PlayerContentMPContract.saleStatus(baseURL: rootURL, topicID: 4102, scope: "club:3")
        XCTAssertEqual(queryNames(scoped), ["topicId", "scope"])
        let blank = try PlayerContentMPContract.saleStatus(baseURL: rootURL, topicID: 4102, scope: "")
        XCTAssertEqual(queryNames(blank), ["topicId"])
    }

    func testSettlementPendingIsGetWithTopicIDAndDecodesRowsThePricingPageShows() async throws {
        let t = Recorder(#"{"code":200,"msg":"ok","data":[{"topicId":4102,"activityName":"12月6日 夜场","money":120.5,"reason":"场次结束后 7 天结算"},{"topicId":"5001","activityName":"别的主题","money":9}]}"#)
        let gap = PlayerContentGapService(baseURL: baseURL, token: { "k60-topic-token" }, transport: t)
        let reply = await gap.fetchTopicPricingSettlementPending(topicID: 4102)
        let request = try await only(t)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/prod-api/api/topic/pricing/settlement-pending")
        XCTAssertEqual(queryNames(request), ["topicId"])
        let rows = try XCTUnwrap(reply.data?.array)
        let mine = rows.filter { $0["topicId"].tolerantInteger == 4102 }
        XCTAssertEqual(mine.count, 1)
        XCTAssertEqual(mine.first?["activityName"].text, "12月6日 夜场")
        XCTAssertEqual(mine.first?["money"].double, 120.5)
        XCTAssertEqual(mine.first?["reason"].text, "场次结束后 7 天结算")
        XCTAssertEqual(rows.last?["topicId"].tolerantInteger, 5001)
        let scoped = try PlayerContentMPContract.settlementPending(baseURL: rootURL, topicID: 4102, scope: "club:3")
        XCTAssertEqual(queryNames(scoped), ["scope", "topicId"])
    }

    func testPricingRefusalKeepsTheServerSentence() async throws {
        let t = Recorder(#"{"code":403,"msg":"只有主题作者可以查看定价"}"#)
        let gap = PlayerContentGapService(baseURL: baseURL, token: { "k60-topic-token" }, transport: t)
        let reply = await gap.fetchTopicPricingSaleStatus(topicID: 4102)
        XCTAssertNil(reply.data)
        XCTAssertEqual(reply.message, "只有主题作者可以查看定价")
    }

    func testPricingPreviewIsJSONPostWithTopicSubTypeScopeAndGuidedCostKeys() throws {
        let guided = try PlayerContentMPContract.pricingPreview(baseURL: rootURL, topicID: 4102, subType: "guided", scope: "club:3",
                                                                 guided: true, leadCost: 200, teamSize: nil)
        XCTAssertEqual(guided.httpMethod, "POST")
        XCTAssertEqual(guided.url?.path, "/api/topic/pricing/preview")
        XCTAssertEqual(guided.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try json(guided)
        XCTAssertEqual(Set(body.keys), ["topicId", "subType", "scope", "leadCost", "teamSize"])
        XCTAssertEqual(body["leadCost"] as? Int, 200)
        XCTAssertTrue(body["teamSize"] is NSNull)
        let selfPlay = try PlayerContentMPContract.pricingPreview(baseURL: rootURL, topicID: 4102, subType: "self", scope: nil,
                                                                   guided: false, leadCost: 200, teamSize: 4)
        XCTAssertEqual(Set(try json(selfPlay).keys), ["topicId", "subType"])
    }

    func testPricingConfirmIsJSONPostWithFinalPriceTicketRowsAndCostKeysRequestShapeOnly() throws {
        XCTAssertTrue(PlayerContentMPContract.pricingGrantEnabled)
        let request = try PlayerContentMPContract.pricingConfirm(
            baseURL: rootURL, topicID: 4102, scope: "club:3", guidedPrice: 3990,
            ticketPrices: [PlayerContentMPContract.TicketPrice(ticketID: 5, price: 3990), PlayerContentMPContract.TicketPrice(ticketID: 6, price: 5990)],
            leadCost: 200, teamSize: 4, selfPrice: 2990)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/topic/pricing/confirm")
        let body = try json(request)
        XCTAssertEqual(Set(body.keys), ["topicId", "scope", "guidedPrice", "ticketPrices", "leadCost", "teamSize", "selfPrice"])
        let tickets = try XCTUnwrap(body["ticketPrices"] as? [[String: Any]])
        XCTAssertEqual(tickets.count, 2)
        XCTAssertEqual(Set(tickets[0].keys), ["ticketId", "price"])
        XCTAssertEqual(tickets[1]["price"] as? Int, 5990)
        let selfOnly = try PlayerContentMPContract.pricingConfirm(
            baseURL: rootURL, topicID: 4102, scope: nil, guidedPrice: nil, ticketPrices: [],
            leadCost: 200, teamSize: 4, selfPrice: 0)
        XCTAssertEqual(Set(try json(selfOnly).keys), ["topicId", "selfPrice"])
    }

    // MARK: path constants with no Core builder

    func testAuthorSaleAndSelfSupplyPathsArePinnedConstantsThatNeverSend() {
        XCTAssertEqual(PlayerContentMPContract.feSaleReadinessPath, "api/topic/fe/sale-readiness")
        XCTAssertEqual(PlayerContentMPContract.fePublishForSalePath, "api/topic/fe/publish-for-sale")
        XCTAssertEqual(PlayerContentMPContract.chapterSelfSupplyPath, "api/topic/chapter/self-supply")
        XCTAssertEqual(PlayerContentMPContract.chapterSelfSupplyWithdrawPath, "api/topic/chapter/self-supply/withdraw")
    }
}

/// The favorites path as `AccountCollectionContracts` publishes it.
private enum AccountCollectionTopicsPathPin {
    static var path: String { AccountCollectionFavoritesPageModel.topicsPath }
}
