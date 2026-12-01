import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pin for the public topic detail read `api/topic/info-to-user`
/// (receipt `docs/release/receipts/k60-contracts-d-r3.md`, slice 21; MP `pages/topic/index`).
/// Drives the real `TopicService` through a recording transport and pins the method, the single
/// multipart field and the fields the MP topic page shows.
@MainActor final class K60TopicDetailReadContractTests: XCTestCase {
    private actor DetailRecorder: HTTPTransport {
        private(set) var requests: [URLRequest] = []
        private let reply: Data
        init(_ json: String) { reply = Data(json.utf8) }
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, 200) }
    }

    private let detailBase = URL(string: "https://topic-detail.test/prod-api/")!

    private func detailPartNames(_ request: URLRequest) throws -> Set<String> {
        let text = String(decoding: try XCTUnwrap(request.httpBody), as: UTF8.self)
        let regex = try NSRegularExpression(pattern: "name=\"([A-Za-z0-9_]+)\"")
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return Set(regex.matches(in: text, range: range).compactMap { match in
            Range(match.range(at: 1), in: text).map { String(text[$0]) }
        })
    }

    private let detailRow = #"{"id":4102,"memberId":55,"name":"外滩夜行 · 钟楼篇","description":"九个点位的夜间城市解谜","subtitle":"钟楼篇","imgUrl":"https://cdn.topic-detail.test/t4102.jpg","clubName":"申城夜行社","clubId":12,"publishMode":"ai_simple","averageRating":4.6,"totalTime":5400,"startDate":"2026-12-06","endDate":"2026-12-31","totalMileage":3.2,"locationCount":9,"templateCount":3,"productType":1,"selfPlay":1,"addressName":"外滩（中山东一路）","finishMedalName":"钟楼守夜人","finishMedalImg":"https://cdn.topic-detail.test/m4102.png","commentCount":28,"totalChapterCount":3,"unlockedChapterCount":1,"isSignUp":1,"storyLocked":0,"betaFlag":0,"sysCategoryList":[{"categoryName":"城市解谜"},{"categoryName":" "}],"chaptersList":[],"omsTicketList":[],"commentList":[]}"#

    func testInfoToUserIsMultipartPostWithIDOnlyAndDecodesTopicPageFields() async throws {
        let t = DetailRecorder(#"{"code":200,"msg":"ok","data":"# + detailRow + "}")
        let service = TopicService(configuration: try APIConfiguration(baseURL: detailBase), transport: t)
        let detail = try await service.detail(id: 4102, token: "k60-topic-token")
        let requests = await t.requests
        XCTAssertEqual(requests.count, 1)
        let request = try XCTUnwrap(requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/topic/info-to-user")
        XCTAssertNil(request.url?.query)
        XCTAssertTrue(request.value(forHTTPHeaderField: "Content-Type")?.hasPrefix("multipart/form-data") == true)
        XCTAssertEqual(try detailPartNames(request), ["id"])
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "k60-topic-token")
        XCTAssertEqual(detail.id, 4102)
        XCTAssertEqual(detail.name, "外滩夜行 · 钟楼篇")
        XCTAssertEqual(detail.introduction, "九个点位的夜间城市解谜")
        XCTAssertEqual(detail.subtitle, "钟楼篇")
        XCTAssertEqual(detail.imageURL, "https://cdn.topic-detail.test/t4102.jpg")
        XCTAssertEqual(detail.categoryNames, ["城市解谜"])
        XCTAssertEqual(detail.clubName, "申城夜行社")
        XCTAssertEqual(detail.clubID, 12)
        XCTAssertEqual(detail.publishMode, "ai_simple")
        XCTAssertEqual(detail.averageRating, 4.6)
        XCTAssertEqual(detail.totalTimeSeconds, 5400)
        XCTAssertEqual(detail.startDate, "2026-12-06")
        XCTAssertEqual(detail.endDate, "2026-12-31")
        XCTAssertEqual(detail.totalMileage, 3.2)
        XCTAssertEqual(detail.locationCount, 9)
        XCTAssertEqual(detail.templateCount, 3)
        XCTAssertEqual(detail.productType, 1)
        XCTAssertEqual(detail.selfPlay, 1)
        XCTAssertEqual(detail.addressName, "外滩（中山东一路）")
        XCTAssertEqual(detail.finishMedalName, "钟楼守夜人")
        XCTAssertEqual(detail.finishMedalImage, "https://cdn.topic-detail.test/m4102.png")
        XCTAssertEqual(detail.commentCount, 28)
        XCTAssertEqual(detail.totalChapterCount, 3)
        XCTAssertEqual(detail.unlockedChapterCount, 1)
        XCTAssertTrue(detail.isSignUp)
        XCTAssertFalse(detail.storyLocked)
        XCTAssertEqual(detail.ownerMemberID, 55)
        XCTAssertEqual(detail.reviews.commentCount, 28)
        XCTAssertTrue(detail.chapters.isEmpty)
    }
    /// Backend `new AjaxResult(404, "主题活动不存在")` (hidden/delisted/under review) is the refused state, like MP topic/index.js:2412.
    func testBusiness404IsUnavailableRefusal() async throws {
        let t = DetailRecorder(#"{"code":404,"msg":"主题活动不存在"}"#)
        let service = TopicService(configuration: try APIConfiguration(baseURL: detailBase), transport: t)
        do { _ = try await service.detail(id: 4102, token: "k60-topic-token"); XCTFail("refusal accepted") }
        catch { XCTAssertEqual(error as? TopicReadFailure, .unavailable) }
        let other = TopicService(configuration: try APIConfiguration(baseURL: detailBase), transport: DetailRecorder(#"{"code":500,"msg":"x"}"#))
        do { _ = try await other.detail(id: 4102, token: "k60-topic-token"); XCTFail("failure accepted") }
        catch { XCTAssertEqual(error as? APIError, .businessCode(500)) }
    }
}
