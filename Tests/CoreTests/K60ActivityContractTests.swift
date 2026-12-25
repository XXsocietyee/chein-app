import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the activity domain (receipt `docs/release/receipts/k60-contracts-r3.md`, slice 5).
/// Drives `ActivityService` (list / info) and `ActivityHostCancelHTTPAccess` (cancel_preview / cancel) through a
/// recording transport. The host cancel refund is a money write: only its request shape is pinned, and the
/// `ReleaseMoneyWriteSwitch` is opened in-test only (never in a release composition).
@MainActor final class K60ActivityContractTests: XCTestCase {
    private actor Recorder: HTTPTransport {
        private(set) var requests: [URLRequest] = []
        private let reply: Data
        init(_ json: String) { reply = Data(json.utf8) }
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, 200) }
    }

    private let baseURL = URL(string: "https://8120.example.test/prod-api/")!
    private let token = "activity-k60-token"

    private func firstRequest(_ t: Recorder) async throws -> URLRequest {
        let requests = await t.requests
        XCTAssertEqual(requests.count, 1)
        return try XCTUnwrap(requests.first)
    }

    /// Field names of a multipart/form-data body built by `AuthRequestBuilder.makeFormRequest`.
    private func formNames(_ request: URLRequest) throws -> Set<String> {
        let text = String(decoding: try XCTUnwrap(request.httpBody), as: UTF8.self)
        let regex = try NSRegularExpression(pattern: "name=\"([A-Za-z0-9_]+)\"")
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return Set(regex.matches(in: text, range: range).compactMap { match in
            Range(match.range(at: 1), in: text).map { String(text[$0]) }
        })
    }

    private func formBody(_ request: URLRequest) throws -> String {
        String(decoding: try XCTUnwrap(request.httpBody), as: UTF8.self)
    }

    /// The one form field `name` of a multipart body (`AuthRequestBuilder.makeFormRequest`); nil when it is not sent.
    private func formField(_ name: String, _ request: URLRequest) -> String? {
        let text = String(decoding: request.httpBody ?? Data(), as: UTF8.self)
        guard let start = text.range(of: "name=\"\(name)\"\r\n\r\n"), let end = text[start.upperBound...].range(of: "\r\n") else { return nil }
        return String(text[start.upperBound..<end.lowerBound])
    }

    private func cancelAccess(_ t: Recorder) throws -> ActivityHostCancelHTTPAccess {
        let sessionToken = token
        return ActivityHostCancelHTTPAccess(configuration: try APIConfiguration(baseURL: baseURL), transport: t,
                                            enabled: { true }, session: { (accountID: 101, token: sessionToken) })
    }

    private let activityRow = #"{"id":55,"name":"西湖夜走 · 断桥篇","description":"两小时夜走","imgUrl":"https://friend.test/a55.jpg","addressName":"断桥残雪","address":"杭州市西湖区北山街","minAmout":20,"startDate":"2026-12-05 19:00:00","endDate":"2026-12-05 21:00:00","latitude":"30.2590","longitude":120.1500,"productType":1,"topicId":"12","isLiked":1,"sysCategoryList":[{"categoryName":"夜走"},{"categoryName":" "}],"clubName":"西湖夜行社","merchantName":null,"statusLabel":"报名中","distance":850}"#

    // MARK: api/activity/list

    func testListIsPostFormWithIsMyPageKeywordAndDecodesRows() async throws {
        let t = Recorder("{\"code\":200,\"msg\":\"ok\",\"rows\":[" + activityRow + "],\"total\":1}")
        let service = ActivityService(configuration: try APIConfiguration(baseURL: baseURL), transport: t)
        let rows = try await service.list(page: 2, pageSize: 10, keyword: "夜走", token: token)
        let request = try await firstRequest(t)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/activity/list")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(try formNames(request), ["is_my", "pageNum", "pageSize", "keyword"])
        let body = try formBody(request)
        XCTAssertTrue(body.contains("name=\"pageNum\"\r\n\r\n2\r\n"))
        XCTAssertTrue(body.contains("name=\"is_my\"\r\n\r\n0\r\n"))
        XCTAssertEqual(rows.count, 1)
        let row = try XCTUnwrap(rows.first)
        XCTAssertEqual(row.id, 55)
        XCTAssertEqual(row.name, "西湖夜走 · 断桥篇")
        XCTAssertEqual(row.imageURL, "https://friend.test/a55.jpg")
        XCTAssertEqual(row.addressName, "断桥残雪")
        XCTAssertEqual(row.minimumAmount, Decimal(20))
        XCTAssertEqual(row.startDate, "2026-12-05 19:00:00")
        XCTAssertEqual(row.latitude, 30.259)
        XCTAssertEqual(row.longitude, 120.15)
        XCTAssertEqual(row.linkedTopicID, 12)
        XCTAssertEqual(row.categoryNames, ["夜走"])
        XCTAssertEqual(row.clubName, "西湖夜行社")
        XCTAssertNil(row.merchantName)
        XCTAssertEqual(row.statusLabel, "报名中")
        XCTAssertEqual(row.likeState, .liked)
        XCTAssertEqual(row.distanceMeters, 850)
    }

    func testListWithoutKeywordSendsNoKeywordField() async throws {
        let t = Recorder(#"{"code":200,"msg":"ok","data":{"rows":[]}}"#)
        let service = ActivityService(configuration: try APIConfiguration(baseURL: baseURL), transport: t)
        let rows = try await service.list(keyword: "  ", token: token)
        let request = try await firstRequest(t)
        XCTAssertEqual(try formNames(request), ["is_my", "pageNum", "pageSize"])
        XCTAssertTrue(rows.isEmpty)
    }

    // MARK: api/activity/info

    func testInfoIsPostFormWithIDAndDecodesDetailTicketsPeopleReviews() async throws {
        let detail = String(activityRow.dropLast()) + #","memberId":101,"isSignUp":1,"cancelTime":null,"organizerShopName":"夜行小店","organizerShopLogo":"https://friend.test/shop.png","merchantClosed":0,"omsTicketList":[{"id":801,"name":"成人票","price":20,"remainingInventory":0,"startTime":"2026-12-05 19:00:00","endTime":"2026-12-05 21:00:00","meetingPoint":" 断桥东侧 ","childCount":"1","childAgeMin":6,"childAgeMax":12}],"collaboratorsList":[{"memberId":101,"memberRealName":"阿青","memberAvatar":"https://friend.test/a101.png"}],"registrationList":[{"memberId":102,"nickname":"小周","avatar":"https://friend.test/a102.png"}],"registrationCount":17,"averageRating":4.6,"commentCount":3,"commentList":[],"memberTemplateList":[{"id":"66","title":"断桥寻踪","players":4,"duration":90}]}"#
        let t = Recorder("{\"code\":200,\"msg\":\"ok\",\"data\":" + detail + "}")
        let service = ActivityService(configuration: try APIConfiguration(baseURL: baseURL), transport: t)
        let access = try await service.detail(id: 55, token: token)
        let request = try await firstRequest(t)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/activity/info")
        XCTAssertEqual(ActivityDetailPageCapability.readPath, "api/activity/info")
        XCTAssertEqual(try formNames(request), ["id"])
        XCTAssertTrue(try formBody(request).contains("name=\"id\"\r\n\r\n55\r\n"))
        guard case .allowed(let value) = access else { return XCTFail("expected an allowed detail") }
        XCTAssertEqual(value.summary.id, 55)
        XCTAssertEqual(value.hostMemberID, 101)
        XCTAssertEqual(value.signUpFlag, 1)
        XCTAssertFalse(value.isCancelled)
        XCTAssertEqual(value.organizerShopName, "夜行小店")
        XCTAssertEqual(value.organizerShopLogo, "https://friend.test/shop.png")
        XCTAssertFalse(value.merchantClosed)
        let ticket = try XCTUnwrap(value.tickets.first)
        XCTAssertEqual(ticket.id, 801)
        XCTAssertEqual(ticket.name, "成人票")
        XCTAssertEqual(ticket.price, Decimal(20))
        XCTAssertTrue(ticket.isSoldOut)
        XCTAssertEqual(ticket.meetingPoint, "断桥东侧")
        XCTAssertEqual(ticket.childCount, 1)
        XCTAssertEqual(ticket.childAgeRange, ActivityChildAgeRange(minAge: 6, maxAge: 12))
        XCTAssertEqual(value.people.host?.memberID, 101)
        XCTAssertEqual(value.people.host?.name, "阿青")
        XCTAssertEqual(value.people.participants.count, 1)
        XCTAssertEqual(value.people.registrationCount, 17)
        XCTAssertEqual(value.reviews.averageRating, 4.6)
        XCTAssertEqual(value.reviews.commentCount, 3)
        XCTAssertEqual(value.associatedPlays.first?.title, "断桥寻踪")
        XCTAssertEqual(value.associatedPlays.first?.players, "4")
        XCTAssertEqual(value.associatedPlays.first?.durationMinutes, 90)
        XCTAssertEqual(value.associatedPlays.first?.publicTemplateID, 66)
    }

    func testInfoClubGateAndCancelledEnvelopeDecode() async throws {
        let gate = Recorder(#"{"code":200,"msg":"ok","data":{"gate":true,"clubId":"7","message":"加入俱乐部后可查看"}}"#)
        let gated = try await ActivityService(configuration: try APIConfiguration(baseURL: baseURL), transport: gate).detail(id: 55, token: token)
        XCTAssertEqual(gated, .clubRequired(clubID: 7, message: "加入俱乐部后可查看"))
        let cancelled = Recorder(#"{"code":500,"msg":"活动已取消","errorCode":"ACTIVITY_CANCELLED","canViewOwnOrders":true}"#)
        let result = try await ActivityService(configuration: try APIConfiguration(baseURL: baseURL), transport: cancelled).detail(id: 55, token: token)
        XCTAssertEqual(result, .cancelled(canViewOwnOrders: true))
    }

    // MARK: api/activity/cancel_preview, api/activity/cancel

    func testCancelPreviewIsPostFormWithIDOnlyAndDecodesPaidPlayers() async throws {
        let t = Recorder(#"{"code":200,"msg":"ok","data":{"paidPlayers":6}}"#)
        let preview = try await cancelAccess(t).preview(activityID: 55)
        let request = try await firstRequest(t)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/activity/cancel_preview")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type")?.hasPrefix("multipart/form-data; boundary="), true)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), token)
        XCTAssertEqual(formField("id", request), "55")
        XCTAssertNil(formField("reason", request)); XCTAssertNil(formField("scope", request))
        XCTAssertEqual(preview, .paidPlayers(6))
        XCTAssertEqual(preview.paidPlayerCountText, "6")
    }

    func testCancelPreviewMerchantScopeAddsScopeField() async throws {
        let t = Recorder(#"{"code":403,"msg":"无权操作"}"#)
        let access = try cancelAccess(t)
        access.operationScope = .merchant
        let preview = try await access.preview(activityID: 55)
        let request = try await firstRequest(t)
        XCTAssertEqual(formField("id", request), "55")
        XCTAssertEqual(formField("scope", request), "MERCHANT")
        XCTAssertEqual(preview, .blocked("无权操作"))
    }

    func testCancelStaysBehindHostCancelRefundSwitchThenPostsIDAndReason() async throws {
        ReleaseMoneyWriteSwitch.testDerivation = nil
        let withheld = Recorder(#"{"code":200,"msg":"ok"}"#)
        do {
            _ = try await cancelAccess(withheld).cancel(activityID: 55, reason: "天气原因")
            XCTFail("host cancel refund must stay off while the switch is closed")
        } catch let error as ActivityHostCancelFailure {
            XCTAssertEqual(error, .disabled)
        }
        let withheldRequests = await withheld.requests
        XCTAssertTrue(withheldRequests.isEmpty)
        // Request shape only: the switch is opened in-test, never in a release composition.
        ReleaseMoneyWriteSwitch.testDerivation = { $0 == .hostCancelRefund }
        defer { ReleaseMoneyWriteSwitch.testDerivation = nil }
        let t = Recorder(#"{"code":200,"msg":"已取消，2 笔已核销订单需线下处理"}"#)
        let outcome = try await cancelAccess(t).cancel(activityID: 55, reason: "  天气原因  ")
        let request = try await firstRequest(t)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/activity/cancel")
        XCTAssertEqual(formField("id", request), "55")
        XCTAssertEqual(formField("reason", request), "天气原因")
        XCTAssertNil(formField("scope", request))
        XCTAssertEqual(outcome, .cancelled("已取消，2 笔已核销订单需线下处理"))
    }
}
