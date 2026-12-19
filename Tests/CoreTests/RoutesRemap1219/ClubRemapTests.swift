import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// routes-remap-1219 (CLUB rows): the club gap board's waitlist, series, attendance and notice rows
/// now call the served event-ops / event-notification routes.
/// Backend: chengyin master ApiClubEventOpsController, ApiClubEventNotificationController
/// (`@RequestBody` JSON DTOs ClubWaitlistRequest, ClubEventScopeRequest, ClubEventSeriesRequest,
/// ClubAttendanceCorrectionRequest, ClubEventCampaignRequest; reply `AjaxResult{code,msg,data}`).
final class ClubRemapTests: XCTestCase {
    private final class Recorder: HTTPTransport, @unchecked Sendable {
        var requests: [URLRequest] = []
        var reply = Data()
        var status = 200
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, status) }
    }

    private let base = URL(string: "https://8120.example.test/prod-api/")!
    private let token = "remap-1219-token"

    private func call(_ path: String) throws -> ClubGapCall {
        try XCTUnwrap(ClubGapSurface.all.first { $0.path == path }, path).call()
    }

    private func send(_ path: String, reply: String, status: Int = 200) async throws -> (URLRequest, [String: Any], ClubGapReply) {
        let recorder = Recorder()
        recorder.reply = Data(reply.utf8)
        recorder.status = status
        let result = await ClubGapClient(baseURL: base, transport: recorder)
            .perform(try call(path), token: token, allowsPayout: false, allowsMerchantWrite: false)
        XCTAssertEqual(recorder.requests.count, 1)
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/" + path)
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), token)
        let body = try XCTUnwrap(request.httpBody)
        let object = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        return (request, object, result)
    }

    private func assertOK(_ reply: ClubGapReply, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(reply.sent, file: file, line: line)
        XCTAssertTrue(reply.succeeded, file: file, line: line)
        XCTAssertEqual(reply.code, 200, file: file, line: line)
        XCTAssertEqual(reply.message, "操作成功", file: file, line: line)
    }

    func testRemappedPathsAreServedLiveRoutes() {
        let expected: [String: String] = [
            ClubGapPaths.activityCancel: "api/club/event-ops/waitlist/cancel",
            ClubGapPaths.activityDetail: "api/club/event-ops/occurrence/status",
            ClubGapPaths.activityJoin: "api/club/event-ops/waitlist/join",
            ClubGapPaths.events: "api/club/event-ops/series/list",
            ClubGapPaths.checkin: "api/club/event-ops/attendance/correct",
            ClubGapPaths.eventsSave: "api/club/event-ops/series/create",
            ClubGapPaths.notices: "api/club/event-notification/audience-counts",
            ClubGapPaths.noticesSend: "api/club/event-notification/send"
        ]
        for (path, served) in expected {
            XCTAssertEqual(path, served)
            XCTAssertTrue(ClubGapPaths.catalog.contains(path), path)
            XCTAssertEqual(ChinaReviewedRouteCapability.mark(for: "/" + path), .liveInProduction, path)
            XCTAssertTrue(ChinaReviewedRouteCapability.admitsChinaProductionCall("/" + path), path)
        }
        for old in ["api/club/activity/cancel", "api/club/activity/detail", "api/club/activity/join", "api/club/events",
                    "api/club/events/Checkin", "api/club/events/save", "api/club/notices", "api/club/notices/send"] {
            XCTAssertFalse(ClubGapPaths.catalog.contains(old), old)
        }
    }

    // MARK: /api/club/activity/join -> POST /api/club/event-ops/waitlist/join

    /// ApiClubEventOpsController.joinWaitlist -> IClubWaitlistService.join(member, activityId, ticketId);
    /// data is a ClubWaitlistEntry (ApiClubEventOpsControllerTest.seriesAndWaitlistUseAuthenticatedMemberInsteadOfClientActor).
    func testJoinWaitlistSendsActivityAndTicket() async throws {
        let (_, body, reply) = try await send(ClubGapPaths.activityJoin, reply: #"""
        {"code":200,"msg":"操作成功","data":{"id":91,"clubId":1,"activityId":2,"ticketId":4,"memberId":41,"state":"WAITING","version":0}}
        """#)
        XCTAssertEqual(Set(body.keys), ["activityId", "ticketId"])
        XCTAssertEqual(body["activityId"] as? Int, 2)
        XCTAssertEqual(body["ticketId"] as? Int, 4)
        assertOK(reply)
    }

    /// ClubWaitlistServiceImpl.join -> conflict("当前仍有名额，请直接报名") (HttpStatus.CONFLICT 409); serviceError keeps the code.
    func testJoinWaitlistRefusalIsNotSuccess() async throws {
        let (_, _, reply) = try await send(ClubGapPaths.activityJoin, reply: #"{"code":409,"msg":"当前仍有名额，请直接报名"}"#)
        XCTAssertTrue(reply.sent)
        XCTAssertFalse(reply.succeeded)
        XCTAssertEqual(reply.code, 409)
        XCTAssertEqual(reply.message, "当前仍有名额，请直接报名")
    }

    // MARK: /api/club/activity/cancel -> POST /api/club/event-ops/waitlist/cancel

    /// ApiClubEventOpsController.cancelWaitlist -> success(boolean).
    func testCancelWaitlistSendsActivityAndTicket() async throws {
        let (_, body, reply) = try await send(ClubGapPaths.activityCancel, reply: #"{"code":200,"msg":"操作成功","data":true}"#)
        XCTAssertEqual(Set(body.keys), ["activityId", "ticketId"])
        XCTAssertEqual(body["ticketId"] as? Int, 4)
        assertOK(reply)
    }

    // MARK: /api/club/activity/detail -> POST /api/club/event-ops/occurrence/status

    /// ApiClubEventOpsController.occurrenceStatus -> ClubEventCancellationStateVO (ClubEventScopeRequest clubId + activityId).
    func testOccurrenceStatusSendsClubAndActivity() async throws {
        let (_, body, reply) = try await send(ClubGapPaths.activityDetail, reply: #"""
        {"code":200,"msg":"操作成功","data":{"clubId":1,"activityId":2,"occurrenceStatus":"SCHEDULED","activityCancelled":false,"publishStatus":1,"cancellationReceiptState":"UNKNOWN"}}
        """#)
        XCTAssertEqual(Set(body.keys), ["clubId", "activityId"])
        XCTAssertEqual(body["clubId"] as? Int, 1)
        XCTAssertEqual(body["activityId"] as? Int, 2)
        assertOK(reply)
    }

    // MARK: /api/club/events -> POST /api/club/event-ops/series/list

    /// ApiClubEventOpsController.listSeries reads `clubId` from a Map body; data is a list of ClubEventSeriesView.
    func testSeriesListSendsClubID() async throws {
        let (_, body, reply) = try await send(ClubGapPaths.events, reply: #"{"code":200,"msg":"操作成功","data":[{"id":61,"clubId":1,"topicId":2,"status":"ACTIVE"}]}"#)
        XCTAssertEqual(Set(body.keys), ["clubId"])
        assertOK(reply)
    }

    /// No clubId -> `new AjaxResult(400, "缺少俱乐部参数")`.
    func testSeriesListBadRequestIsNotSuccess() async throws {
        let (_, _, reply) = try await send(ClubGapPaths.events, reply: #"{"code":400,"msg":"缺少俱乐部参数"}"#)
        XCTAssertFalse(reply.succeeded)
        XCTAssertEqual(reply.code, 400)
        XCTAssertEqual(reply.message, "缺少俱乐部参数")
    }

    // MARK: /api/club/events/save -> POST /api/club/event-ops/series/create

    /// ApiClubEventOpsController.createSeries takes ClubEventSeriesRequest; every board field is a DTO field.
    func testSeriesCreateSendsSeriesRequestFields() async throws {
        let (_, body, reply) = try await send(ClubGapPaths.eventsSave, reply: #"{"code":200,"msg":"操作成功","data":{"id":61,"clubId":1,"topicId":2,"status":"ACTIVE","version":0,"requestId":"series-1"}}"#)
        XCTAssertEqual(Set(body.keys), ["clubId", "topicId", "recurrenceType", "startDate", "startTime", "occurrenceCount",
                                         "customDates", "capacity", "defaultLeadMemberId", "waitlistEnabled", "offerMinutes", "requestId"])
        XCTAssertEqual(body["recurrenceType"] as? String, "ONCE")
        XCTAssertEqual(body["requestId"] as? String, "series-1")
        assertOK(reply)
    }

    // MARK: /api/club/events/Checkin -> POST /api/club/event-ops/attendance/correct

    /// ApiClubEventOpsController.correctAttendance takes ClubAttendanceCorrectionRequest; data is ClubEventAttendanceCorrection.
    func testAttendanceCorrectSendsCorrectionFields() async throws {
        let (_, body, reply) = try await send(ClubGapPaths.checkin, reply: #"""
        {"code":200,"msg":"操作成功","data":{"id":5,"clubId":1,"activityId":2,"memberId":3,"originalArrived":false,"newArrived":true,"reason":"arrived","actorMemberId":41,"requestId":"req-1","version":1}}
        """#)
        XCTAssertEqual(Set(body.keys), ["clubId", "activityId", "memberId", "arrived", "expectedVersion", "reason", "requestId"])
        XCTAssertEqual(body["arrived"] as? Bool, true)
        assertOK(reply)
    }

    // MARK: /api/club/notices -> POST /api/club/event-notification/audience-counts

    /// ClubEventNotificationServiceImpl.audienceCounts: {counts:{ALL_MEMBERS,ADMINS,INACTIVE,REGISTERED,WAITLIST,NO_SHOW}, activityScoped}.
    func testAudienceCountsSendsClubID() async throws {
        let (_, body, reply) = try await send(ClubGapPaths.notices, reply: #"""
        {"code":200,"msg":"操作成功","data":{"counts":{"ALL_MEMBERS":12,"ADMINS":2,"INACTIVE":3,"REGISTERED":null,"WAITLIST":null,"NO_SHOW":null},"activityScoped":false}}
        """#)
        XCTAssertEqual(Set(body.keys), ["clubId"])
        assertOK(reply)
    }

    // MARK: /api/club/notices/send -> POST /api/club/event-notification/send

    /// ClubEventCampaignRequest; ALL_MEMBERS is club-wide (activityId dropped), channel defaults to IN_APP.
    /// data is a ClubEventCampaign (ApiClubEventOpsControllerTest.notificationControllerScopesRetryToAuthenticatedActor).
    func testNotificationSendSendsCampaignFields() async throws {
        let (_, body, reply) = try await send(ClubGapPaths.noticesSend, reply: #"""
        {"code":200,"msg":"操作成功","data":{"id":101,"clubId":1,"activityId":null,"audienceType":"ALL_MEMBERS","channel":"IN_APP","title":"Meet","content":"Tonight","status":"PROCESSING","requestId":"notice-1","totalCount":12,"successCount":0,"failedCount":0}}
        """#)
        XCTAssertEqual(Set(body.keys), ["clubId", "audienceType", "title", "content", "requestId"])
        XCTAssertEqual(body["audienceType"] as? String, "ALL_MEMBERS")
        assertOK(reply)
    }

    func testSignedOutBoardCallsStayUnsent() async throws {
        let recorder = Recorder()
        let client = ClubGapClient(baseURL: base, transport: recorder)
        for path in [ClubGapPaths.activityJoin, ClubGapPaths.eventsSave, ClubGapPaths.noticesSend] {
            let reply = await client.perform(try call(path), token: nil, allowsPayout: false, allowsMerchantWrite: false)
            XCTAssertEqual(reply, .withheld, path)
        }
        XCTAssertTrue(recorder.requests.isEmpty)
    }
}
