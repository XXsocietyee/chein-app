import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for `api/video-bounty/*` (receipt `docs/release/receipts/k60-contracts-d-r3.md`).
/// MP page `subpackageA/pages/video-bounty/index` (`docs/mp-pages/subpackageA/pages/video-bounty/index.md`):
/// submission rows show title (platform), status, url, window, note, canAppeal, canCancel; accrual rows show
/// amount, views, groupViews. Each test drives the real `VideoBountySource` through a recording transport,
/// pins method, path and query/body names, and projects a realistic fixture with the real projection.
/// Payout, withdraw and wallet stay off this type; nothing here changes a switch.
final class K60VideoBountyContractTests: XCTestCase {
    private final class K60VideoBountyRecorder: HTTPTransport, @unchecked Sendable {
        var requests: [URLRequest] = []
        var replies: [Data] = []
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            guard !replies.isEmpty else { return (Data("{\"code\":200}".utf8), 200) }
            return (replies.removeFirst(), 200)
        }
    }

    private func k60Source(_ recorder: K60VideoBountyRecorder) throws -> VideoBountySource {
        try VideoBountySource(configuration: APIConfiguration(baseURL: URL(string: "https://bounty-k60.test")!),
                              transport: recorder, store: JourneyMemoryRequestStore(),
                              nowMillis: { 1_796_054_400_000 }, entropy: { "k60abcde" })
    }

    private func k60Body(_ request: URLRequest) throws -> [String: Any] {
        let body = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
    }

    private func k60AssertGet(_ request: URLRequest, path: String) {
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, path)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "k60-session-token")
    }

    private func k60AssertJSONPost(_ request: URLRequest, path: String) {
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, path)
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "k60-session-token")
    }

    // MARK: reads

    func testSubmissionMineIsBareGetAndProjectsMPRowFields() async throws {
        let recorder = K60VideoBountyRecorder()
        recorder.replies = [Data(#"""
        {"code":200,"data":[
          {"id":41,"platform":"tiktok","sourceUrl":"https://www.tiktok.com/@k60/video/1","statusLabel":"APPROVED","windowEndsAt":1796054400000,"reviewNote":"ignored"},
          {"id":"42","platform":"youtube","sourceUrl":"https://youtu.be/k60","statusLabel":"REJECTED","reviewNote":"Link is a channel page"}
        ]}
        """#.utf8)]
        let envelope = try await k60Source(recorder).submissions(token: "k60-session-token")
        let request = try XCTUnwrap(recorder.requests.first)
        k60AssertGet(request, path: "/api/video-bounty/submission/mine")
        XCTAssertNil(request.url?.query)
        XCTAssertTrue(envelope.ok)

        let rows = try XCTUnwrap(VideoBountySource.submissions(in: envelope))
        XCTAssertEqual(rows.count, 2)
        XCTAssertEqual(rows[0], VideoBountySubmissionFact(id: "41", platform: "tiktok", sourceURL: "https://www.tiktok.com/@k60/video/1",
                                                          statusLabel: "APPROVED", reviewNote: nil, windowEndText: "2026.12.01",
                                                          canAppeal: false, canCancel: false))
        XCTAssertEqual(rows[1].statusLabel, "REJECTED")
        XCTAssertEqual(rows[1].reviewNote, "Link is a channel page")
        XCTAssertNil(rows[1].windowEndText)
        XCTAssertTrue(rows[1].canAppeal)
        XCTAssertTrue(rows[1].canCancel)
    }

    func testAccrualMineIsBareGetAndProjectsAmountViewsAndGroupViews() async throws {
        let recorder = K60VideoBountyRecorder()
        recorder.replies = [Data(#"{"code":200,"data":[{"id":7,"payableAmount":"3.20","currency":"CNY","basisViews":1600,"groupBasisViews":2400,"payoutState":0}]}"#.utf8)]
        let envelope = try await k60Source(recorder).accruals(token: "k60-session-token")
        let request = try XCTUnwrap(recorder.requests.first)
        k60AssertGet(request, path: "/api/video-bounty/accrual/mine")
        XCTAssertNil(request.url?.query)
        let rows = try XCTUnwrap(VideoBountySource.accruals(in: envelope))
        XCTAssertEqual(rows, [VideoBountyAccrualFact(id: "7", amountText: "¥3.20", views: 1600, groupViews: 2400)])
    }

    func testCampaignListIsBareGetAndProjectsKeyTitleDescriptionWindow() async throws {
        let recorder = K60VideoBountyRecorder()
        recorder.replies = [Data(#"{"code":200,"data":[{"campaignKey":"west-lake-night","title":"West Lake Night Walk","description":"Post a walk video","windowDays":14}]}"#.utf8)]
        let envelope = try await k60Source(recorder).campaigns(token: "k60-session-token")
        let request = try XCTUnwrap(recorder.requests.first)
        k60AssertGet(request, path: "/api/video-bounty/campaign/list")
        XCTAssertNil(request.url?.query)
        let rows = try XCTUnwrap(VideoBountySource.campaigns(in: envelope))
        XCTAssertEqual(rows, [VideoBountyCampaign(campaignKey: "west-lake-night", title: "West Lake Night Walk",
                                                  description: "Post a walk video", windowDays: 14)])
    }

    func testSubmissionAttributionIsBareGetWithIDInPathAndShowsBoundCounts() async throws {
        let recorder = K60VideoBountyRecorder()
        recorder.replies = [Data(#"{"code":200,"data":{"status":"BOUND","confirmed":true,"attributedOrders":5,"paidOrders":4,"paidAmount":"51.00","refundedOrders":1,"refundedAmount":"12.75","amountCurrency":"CNY"}}"#.utf8)]
        let envelope = try await k60Source(recorder).submissionAttribution(submissionID: "41", token: "k60-session-token")
        let request = try XCTUnwrap(recorder.requests.first)
        k60AssertGet(request, path: "/api/video-bounty/submission/41/attribution")
        XCTAssertNil(request.url?.query)
        let fact = try XCTUnwrap(VideoBountySource.attribution(in: envelope))
        XCTAssertTrue(fact.showsCounts)
        XCTAssertEqual(fact.attributedOrders, "5")
        XCTAssertEqual(fact.paidOrders, "4")
        XCTAssertEqual(fact.paidAmount, "51.00")
        XCTAssertEqual(fact.refundedOrders, "1")
        XCTAssertEqual(fact.refundedAmount, "12.75")
        XCTAssertEqual(fact.amountCurrency, "CNY")
    }

    func testCampaignAttributionIsGetWithTopicIDQueryAndKeepsUnconfirmedCountsAsDash() async throws {
        let recorder = K60VideoBountyRecorder()
        recorder.replies = [Data(#"{"code":200,"data":{"status":"PENDING","confirmed":false,"attributedOrders":0}}"#.utf8)]
        let envelope = try await k60Source(recorder).campaignAttribution(campaignID: "9", topicID: "15", token: "k60-session-token")
        let request = try XCTUnwrap(recorder.requests.first)
        k60AssertGet(request, path: "/api/video-bounty/campaign/9/attribution")
        let items = URLComponents(url: try XCTUnwrap(request.url), resolvingAgainstBaseURL: false)?.queryItems ?? []
        XCTAssertEqual(items.map(\.name), ["topicId"])
        XCTAssertEqual(items.first?.value, "15")
        let fact = try XCTUnwrap(VideoBountySource.attribution(in: envelope))
        XCTAssertEqual(fact.status, "PENDING")
        XCTAssertFalse(fact.showsCounts)
        XCTAssertEqual(fact.attributedOrders, VideoBountyAttributionFact.unknownMark)
    }

    // MARK: writes (one saved request id each)

    func testSubmissionIsJSONPostWithCampaignTopicPlatformURLGroupAndRequestID() async throws {
        let recorder = K60VideoBountyRecorder()
        recorder.replies = [Data(#"{"code":200,"data":{"id":43,"statusLabel":"SUBMITTED"}}"#.utf8)]
        let envelope = try await k60Source(recorder).submit(campaignKey: "west-lake-night", topicID: "15", platform: "reels",
                                                            sourceURL: " https://www.instagram.com/reel/k60 ", originGroupKey: "",
                                                            token: "k60-session-token")
        let request = try XCTUnwrap(recorder.requests.first)
        k60AssertJSONPost(request, path: "/api/video-bounty/submission")
        let body = try k60Body(request)
        XCTAssertEqual(Set(body.keys), ["campaignKey", "topicId", "platform", "sourceUrl", "originGroupKey", "requestId"])
        XCTAssertEqual(body["campaignKey"] as? String, "west-lake-night")
        XCTAssertEqual(body["topicId"] as? Int, 15)
        XCTAssertEqual(body["platform"] as? String, "reels")
        XCTAssertEqual(body["sourceUrl"] as? String, "https://www.instagram.com/reel/k60")
        XCTAssertTrue(body["originGroupKey"] is NSNull)
        let expectedID = JourneyLoopSource.makeRequestID(prefix: "vbsub", nowMillis: 1_796_054_400_000, entropy: "k60abcde")
        XCTAssertEqual(body["requestId"] as? String, expectedID)
        XCTAssertTrue(envelope.ok)
        XCTAssertTrue(envelope.confirmed)
    }

    func testAppealIsJSONPostWithTrimmedNoteAndRequestIDOnly() async throws {
        let recorder = K60VideoBountyRecorder()
        let envelope = try await k60Source(recorder).appeal(submissionID: "42", note: "  It is the video page  ", token: "k60-session-token")
        let request = try XCTUnwrap(recorder.requests.first)
        k60AssertJSONPost(request, path: "/api/video-bounty/submission/42/appeal")
        let body = try k60Body(request)
        XCTAssertEqual(Set(body.keys), ["note", "requestId"])
        XCTAssertEqual(body["note"] as? String, "It is the video page")
        XCTAssertEqual(body["requestId"] as? String, JourneyLoopSource.makeRequestID(prefix: "vbapl", nowMillis: 1_796_054_400_000, entropy: "k60abcde"))
        XCTAssertTrue(envelope.confirmed)
    }

    func testCancelIsJSONPostWithRequestIDOnly() async throws {
        let recorder = K60VideoBountyRecorder()
        let envelope = try await k60Source(recorder).cancel(submissionID: "42", token: "k60-session-token")
        let request = try XCTUnwrap(recorder.requests.first)
        k60AssertJSONPost(request, path: "/api/video-bounty/submission/42/cancel")
        let body = try k60Body(request)
        XCTAssertEqual(Array(body.keys), ["requestId"])
        XCTAssertEqual(body["requestId"] as? String, JourneyLoopSource.makeRequestID(prefix: "vbcxl", nowMillis: 1_796_054_400_000, entropy: "k60abcde"))
        XCTAssertTrue(envelope.confirmed)
    }
}
