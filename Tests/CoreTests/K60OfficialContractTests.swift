import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the official-event domain (receipt `docs/release/receipts/k60-contracts-c-r3.md`).
/// Each test drives the real Core service through a recording transport and pins the HTTP method,
/// the query/body parameter names and the fields decoded from a realistic fixture
/// (MP pages `pages/activity/list`, `official-detail`, `official-inbox`, `official-mine`, `official-organizer`).
@MainActor final class K60OfficialContractTests: XCTestCase {
    private final class Recorder: HTTPTransport {
        var requests: [URLRequest] = []
        var reply = Data()
        var replies: [String: Data] = [:]
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            let path = request.url?.path ?? ""
            if let value = replies[path] { return (value, 200) }
            return (reply, 200)
        }
    }

    private let token = "test-token"

    private func configuration() throws -> APIConfiguration {
        try APIConfiguration(baseURL: URL(string: "https://official.test/")!)
    }

    private func queryNames(_ request: URLRequest) -> Set<String> {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [] }
        return Set((parts.queryItems ?? []).map(\.name))
    }

    private func queryValue(_ request: URLRequest, _ key: String) -> String? {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        return parts.queryItems?.first(where: { $0.name == key })?.value
    }

    private func bodyObject(_ request: URLRequest) throws -> [String: Any] {
        let body = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
    }

    private func envelope(_ data: String) -> Data {
        Data(("{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}").utf8)
    }

    private let eventJSON = #"{"id":12,"title":"城市点亮","subtitle":"夜跑西湖","coverImg":"https://img.test/c.jpg","city":"杭州","status":2,"activityStart":1764000000000,"activityEnd":"2026-12-20 20:00","participants":34,"signed":false,"roamEnabled":true,"contractVersion":2,"category":"city_light","missions":[{"missionCode":"m1","title":"到达断桥","missionType":"ARRIVAL","complete":false,"canVerifyArrival":true}]}"#

    // MARK: OfficialEventService (GET reads)

    func testEventsIsGetWithCityAndDecodesListFieldsAndDropsIncompleteRows() async throws {
        let t = Recorder()
        t.reply = envelope("[" + eventJSON + #",{"id":0,"title":"broken"}]"#)
        let rows = try await OfficialEventService(configuration: configuration(), transport: t).events(city: "杭州", token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/official/events")
        XCTAssertEqual(queryNames(request), ["city"])
        XCTAssertEqual(queryValue(request, "city"), "杭州")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), token)
        XCTAssertEqual(rows.count, 1)
        let row = try XCTUnwrap(rows.first)
        XCTAssertEqual(row.id, 12)
        XCTAssertEqual(row.title, "城市点亮")
        XCTAssertEqual(row.subtitle, "夜跑西湖")
        XCTAssertEqual(row.coverImage, "https://img.test/c.jpg")
        XCTAssertEqual(row.city, "杭州")
        XCTAssertEqual(row.status, 2)
        XCTAssertEqual(row.activityStart, .milliseconds(1764000000000))
        XCTAssertEqual(row.activityEnd, .text("2026-12-20 20:00"))
        XCTAssertEqual(row.participants, 34)
        XCTAssertEqual(row.signed, false)
        XCTAssertTrue(row.roamEnabled)
        XCTAssertTrue(row.isV2)
        XCTAssertEqual(row.missions.count, 1)
        XCTAssertEqual(row.missions.first?.code, "m1")
        XCTAssertEqual(row.missions.first?.canVerifyArrival, true)
    }

    func testEventsWithoutCityOrTokenSendsNoQueryAndNoAuthorization() async throws {
        let t = Recorder()
        t.reply = envelope("[]")
        let rows = try await OfficialEventService(configuration: configuration(), transport: t).events()
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/official/events")
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
        XCTAssertTrue(rows.isEmpty)
    }

    func testDetailIsGetByIDAndDecodesSafetyNoticeParticipationAndLeaderboard() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"id":12,"title":"城市点亮","status":3,"signed":true,"contractVersion":2,"safetyNotice":{"title":"夜跑安全须知","version":3},"participation":{"state":"WITHDRAWN"},"leaderboard":{"enabled":true,"myRank":4,"final":false,"rows":[{"rank":1,"name":"阿青","doneCount":5,"totalCount":5,"elapsedSeconds":3725}]}}"#)
        let value = try await OfficialEventService(configuration: configuration(), transport: t).detail(id: 12, token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/official/events/12")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(value.id, 12)
        XCTAssertEqual(value.safetyNoticeTitle, "夜跑安全须知")
        XCTAssertEqual(value.participationState, "WITHDRAWN")
        XCTAssertTrue(value.participationInvalid)
        let board = try XCTUnwrap(value.leaderboard)
        XCTAssertEqual(board.myRank, 4)
        XCTAssertEqual(board.chipText, "暂列第 4 名")
        XCTAssertEqual(board.rows.count, 1)
        XCTAssertEqual(board.rows.first?.displayName, "阿青")
        XCTAssertEqual(board.rows.first?.scoreText, "5 / 5 · 1:02:05")
    }

    func testMyEventsIsGetWithoutQueryAndDecodesSignedRows() async throws {
        let t = Recorder()
        t.reply = envelope(#"[{"id":31,"title":"老街寻宝","status":3,"signed":true,"myProgress":2,"city":"上海"}]"#)
        let rows = try await OfficialEventService(configuration: configuration(), transport: t).myEvents(token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/official/my-events")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(rows.count, 1)
        XCTAssertEqual(rows.first?.id, 31)
        XCTAssertEqual(rows.first?.signed, true)
        XCTAssertEqual(rows.first?.myProgress, 2)
        XCTAssertEqual(rows.first?.city, "上海")
    }

    func testCanPublishIsGetWithoutQueryAndDecodesFlag() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"canPublish":true}"#)
        let allowed = try await OfficialEventService(configuration: configuration(), transport: t).canPublish(token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/official/can-publish")
        XCTAssertNil(request.url?.query)
        XCTAssertTrue(allowed)
    }

    func testCanPublishPermissionSentenceIsANormalNoPermissionState() async throws {
        let t = Recorder()
        t.reply = Data(#"{"code":500,"msg":"无官方发布权限","data":null}"#.utf8)
        do {
            _ = try await OfficialEventService(configuration: configuration(), transport: t).canPublish(token: token)
            XCTFail("permission sentence accepted")
        } catch {
            XCTAssertEqual(error as? OfficialReadFailure, .noPublisherPermission)
        }
        XCTAssertEqual(t.requests.count, 1)
    }

    func testPartyInboxIsGetWithoutQueryAndDecodesRoleScopeCapacityAndWindow() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"rows":[{"partyId":41,"partyType":"OFFICIAL","eventTitle":"西湖夜行","status":"INVITED","role":"CO_ORGANIZER","targetType":"ROUTE","responsibilitySummary":"负责北线","capacity":0,"controlState":"PAUSED","windowStart":1764000000000,"windowEnd":"2026-12-01 18:00","city":"杭州"}]}"#)
        let rows = try await OfficialEventService(configuration: configuration(), transport: t).partyInbox(token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/official/v2/party-inbox")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(rows.count, 1)
        let row = try XCTUnwrap(rows.first)
        XCTAssertEqual(row.id, 41)
        XCTAssertEqual(row.title, "负责北线")
        XCTAssertEqual(row.partyType, "OFFICIAL")
        XCTAssertEqual(row.eventTitle, "西湖夜行")
        XCTAssertEqual(row.sourceStatusKey, "official.inbox.status.invited")
        XCTAssertEqual(row.roleKey, "official.inbox.role.coOrganizer")
        XCTAssertEqual(row.scopeKey, "official.inbox.scope.route")
        XCTAssertEqual(row.responsibilitySummary, "负责北线")
        XCTAssertNil(row.capacity)
        XCTAssertEqual(row.capacityFact, .known(0))
        XCTAssertTrue(row.isPaused)
        XCTAssertEqual(row.windowFacts?.windowStart, .milliseconds(1764000000000))
        XCTAssertEqual(row.windowFacts?.windowEnd, .text("2026-12-01 18:00"))
    }

    func testMyPublishedIsGetWithoutQueryAndDecodesEventsAndBroadcastRowFacts() async throws {
        let t = Recorder()
        t.reply = envelope("{\"events\":[" + eventJSON + #"],"broadcasts":[{"id":5,"title":"周末通知","content":"周六开跑","reachedCount":120,"copyMode":2,"audience":"player,merchant","status":2,"city":"杭州"}]}"#)
        let value = try await OfficialEventService(configuration: configuration(), transport: t).myPublished(token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/official/my-published")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(value.events.count, 1)
        XCTAssertEqual(value.events.first?.id, 12)
        XCTAssertEqual(value.broadcasts.count, 1)
        let row = try XCTUnwrap(value.broadcasts.first)
        XCTAssertEqual(row.id, 5)
        XCTAssertEqual(row.title, "周末通知")
        XCTAssertEqual(row.content, "周六开跑")
        XCTAssertEqual(row.reach, 120)
        XCTAssertEqual(row.facts?.mode, .separate)
        XCTAssertEqual(row.facts?.status, .sent)
        XCTAssertEqual(row.facts?.audience, [.player, .merchant])
        XCTAssertEqual(row.facts?.city, "杭州")
        XCTAssertEqual(row.facts?.sourceStatusText, "已发")
    }

    func testBroadcastStatsIsGetByIDAndDecodesRecoverFlagAndDeliveryCounts() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"reached":120,"clicked":8,"canRecoverInapp":true,"deliveryCounts":{"INAPP_STORED":100,"CHANNEL_ACCEPTED":15,"REJECTED":1,"NOT_SUBMITTED":0,"RETRYABLE":2,"UNKNOWN":1,"LEGACY_UNCONFIRMED":0,"CAPPED":1}}"#)
        let value = try await OfficialEventService(configuration: configuration(), transport: t).broadcastStats(id: 5, token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/official/broadcast/5/stats")
        XCTAssertNil(request.url?.query)
        XCTAssertTrue(value.canRecoverInapp)
        let counts = try XCTUnwrap(value.deliveryCounts)
        XCTAssertEqual(counts.inappStored, 100)
        XCTAssertEqual(counts.channelAccepted, 15)
        XCTAssertEqual(counts.retryable, 2)
        XCTAssertEqual(counts.capped, 1)
        XCTAssertEqual(value.summaryLine, counts.line)
    }

    // MARK: OfficialActionService (POST writes; the adapter is dormant until enabled)

    func testPublishIsPostJSONWithDraftFieldsAndDecodesEventID() async throws {
        let t = Recorder()
        t.reply = envelope("88")
        var draft = OfficialEventDraft()
        draft.title = "城市点亮"; draft.subtitle = "夜跑"; draft.city = "杭州"
        draft.start = Date(timeIntervalSince1970: 1_764_000_000); draft.end = Date(timeIntervalSince1970: 1_764_086_400)
        draft.collective = true; draft.threshold = 500; draft.experience = 20; draft.badge = true
        let receipt = try await OfficialActionService(configuration: configuration(), transport: t, enabled: true).send(.publish(draft), token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/official/publish")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try bodyObject(request)
        XCTAssertEqual(Set(body.keys), ["title", "subtitle", "city", "category", "activityStart", "activityEnd", "settleTime",
                                        "collectiveEnabled", "collectiveMetric", "collectiveThreshold", "rewardJson"])
        XCTAssertEqual(body["title"] as? String, "城市点亮")
        XCTAssertEqual(body["category"] as? String, "city_light")
        XCTAssertEqual(body["collectiveMetric"] as? String, "light_count")
        XCTAssertEqual(receipt, .published(88))
    }

    func testBroadcastIsPostJSONWithAudienceChannelsCopyAndDecodesBroadcastID() async throws {
        let t = Recorder()
        t.reply = envelope("5")
        var draft = OfficialBroadcastDraft()
        draft.eventID = 12; draft.city = "杭州"
        draft.audience = [.player, .club]; draft.channels = [.inapp]
        draft.unified = OfficialCopy(title: "周末开跑", sub: "周六 19:00 断桥集合")
        let receipt = try await OfficialActionService(configuration: configuration(), transport: t, enabled: true).send(.broadcast(draft), token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/official/broadcast")
        let body = try bodyObject(request)
        XCTAssertEqual(Set(body.keys), ["eventId", "title", "audience", "copyMode", "contentJson", "channels", "city"])
        XCTAssertEqual(body["eventId"] as? Int, 12)
        XCTAssertEqual(body["audience"] as? String, "player,club")
        XCTAssertEqual(body["channels"] as? String, "inapp")
        XCTAssertEqual(body["copyMode"] as? Int, 1)
        XCTAssertEqual(body["title"] as? String, "周末开跑")
        XCTAssertEqual(receipt, .broadcastSubmitted(5))
    }

    func testInviteMerchantsIsPostJSONWithMerchantIDsAndDecodesInviteIDs() async throws {
        let t = Recorder()
        t.reply = envelope("[101,102]")
        let receipt = try await OfficialActionService(configuration: configuration(), transport: t, enabled: true).send(.inviteMerchants([3, 4]), token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/official/invites")
        let body = try bodyObject(request)
        XCTAssertEqual(Set(body.keys), ["merchantIds"])
        XCTAssertEqual(body["merchantIds"] as? [Int], [3, 4])
        XCTAssertEqual(receipt, .invitesIssued([101, 102]))
    }

    func testSignupIsBodilessPostToEventAndIsAcknowledged() async throws {
        let t = Recorder()
        t.reply = envelope("null")
        let receipt = try await OfficialActionService(configuration: configuration(), transport: t, enabled: true).send(.signup(12), token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/official/events/12/signup")
        XCTAssertNil(request.httpBody)
        XCTAssertNil(request.value(forHTTPHeaderField: "Content-Type"))
        XCTAssertEqual(receipt, .acknowledged)
    }

    func testActionWritesStayOffWhileTheAdapterIsDisabled() async throws {
        let t = Recorder()
        t.reply = envelope("88")
        do {
            _ = try await OfficialActionService(configuration: configuration(), transport: t).send(.inviteMerchants([3]), token: token)
            XCTFail("disabled adapter sent")
        } catch {
            XCTAssertEqual(error as? OfficialActionFailure, .disabled)
        }
        XCTAssertTrue(t.requests.isEmpty)
    }

    // MARK: OfficialInviteTrackingService

    func testInviteTrackingIsGetWithStatusAndKeepsScalarFacts() async throws {
        let t = Recorder()
        t.reply = envelope(#"[{"merchantId":3,"merchantName":"茶馆","inviteStatus":"SENT"},{"merchantId":4,"merchantName":"书店","inviteStatus":"ACCEPTED"}]"#)
        let rows = try await OfficialInviteTrackingService(configuration: configuration(), transport: t, enabled: true).invites(status: 2, token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/official/invites")
        XCTAssertEqual(queryNames(request), ["status"])
        XCTAssertEqual(queryValue(request, "status"), "2")
        XCTAssertEqual(rows.count, 2)
        XCTAssertEqual(rows[0]["merchantName"], .text("茶馆"))
        XCTAssertEqual(rows[1]["inviteStatus"], .text("ACCEPTED"))
    }

    func testBroadcastClickIsPostWithChannelQueryOnly() async throws {
        let t = Recorder()
        t.reply = envelope("null")
        try await OfficialInviteTrackingService(configuration: configuration(), transport: t, enabled: true).reportClick(id: 5, channel: "subscribe", token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/official/broadcast/5/click")
        XCTAssertEqual(queryNames(request), ["channel"])
        XCTAssertEqual(queryValue(request, "channel"), "subscribe")
        XCTAssertNil(request.httpBody)
    }

    // MARK: OfficialOrganizerHTTPAccess (organizer console)

    private func organizer(_ t: Recorder) throws -> OfficialOrganizerHTTPAccess {
        let tokenValue = token
        return OfficialOrganizerHTTPAccess(configuration: try configuration(), transport: t, enabled: { true },
                                           session: { (accountID: 2, token: tokenValue) })
    }

    func testPublishCheckIsGetUnderV2EventsAndDecodesBlockersAndRisks() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"blockers":[],"risks":["天气预警"]}"#)
        let result = try await organizer(t).publishCheck(eventID: 12)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/official/v2/events/12/publish-check")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(result, .allowed(OfficialOrganizerCheck(known: true, blockers: [], risks: ["天气预警"], risksKnown: true)))
    }

    func testEventStateFallsBackToMyPublishedForAV1RowAndDecodesControl() async throws {
        let t = Recorder()
        t.replies["/api/official/events/12"] = envelope(#"{"id":12,"title":"城市点亮","contractVersion":1,"status":1}"#)
        t.replies["/api/official/my-published"] = envelope(#"{"events":[{"id":12,"title":"城市点亮","status":1,"controlState":"PAUSED","pausedReason":"暴雨"}],"broadcasts":[]}"#)
        let state = try await organizer(t).eventState(eventID: 12)
        XCTAssertEqual(t.requests.map { $0.url?.path ?? "" }, ["/api/official/events/12", "/api/official/my-published"])
        XCTAssertEqual(t.requests.map { $0.httpMethod ?? "" }, ["GET", "GET"])
        XCTAssertEqual(state?.status, 1)
        XCTAssertEqual(state?.control, .paused)
        XCTAssertEqual(state?.pausedReason, "暴雨")
    }

    func testCommandSubmitIsPostJSONWithFieldsTargetActionRequestIDAndDecodesReceipt() async throws {
        let t = Recorder()
        let requestID = OfficialOrganizerCommand.newRequestID()
        let fields = ["reason": "暴雨", "impactScope": "全场", "alternativePlan": "改到周日", "notificationPlan": "站内信通知"]
        let command = OfficialOrganizerCommand(eventID: 12, action: .pause, requestId: requestID, fields: fields)
        t.reply = envelope("{\"requestId\":\"\(requestID)\",\"state\":\"APPLIED\",\"message\":\"已暂停\"}")
        let receipt = try await organizer(t).command(command, mode: .submit)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/official/command")
        let body = try bodyObject(request)
        XCTAssertEqual(Set(body.keys), ["reason", "impactScope", "alternativePlan", "notificationPlan", "targetId", "action", "requestId"])
        XCTAssertEqual(body["targetId"] as? String, "12")
        XCTAssertEqual(body["action"] as? String, "pause")
        XCTAssertEqual(body["requestId"] as? String, requestID)
        XCTAssertEqual(receipt?.state, .applied)
        XCTAssertEqual(receipt?.message, "已暂停")
    }

    func testCommandQueryIsPostJSONWithOnlyRequestIDAndDecodesRejection() async throws {
        let t = Recorder()
        let requestID = OfficialOrganizerCommand.newRequestID()
        let command = OfficialOrganizerCommand(eventID: 12, action: .resume, requestId: requestID, fields: ["reason": "雨停了"])
        t.reply = envelope("{\"requestId\":\"\(requestID)\",\"state\":\"REJECTED\",\"message\":\"活动已结束\"}")
        let receipt = try await organizer(t).command(command, mode: .query)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/official/command/query")
        let body = try bodyObject(request)
        XCTAssertEqual(Set(body.keys), ["requestId"])
        XCTAssertEqual(receipt?.state, .rejected)
        XCTAssertEqual(receipt?.message, "活动已结束")
    }

    func testCommandCancelIsPostJSONWithFrozenCommandAndAReceiptForAnotherRequestIsUnknown() async throws {
        let t = Recorder()
        let requestID = OfficialOrganizerCommand.newRequestID()
        let command = OfficialOrganizerCommand(eventID: 12, action: .resume, requestId: requestID, fields: ["reason": "雨停了"])
        t.reply = envelope(#"{"requestId":"00000000000000000000000000000000","state":"CANCELLED","message":""}"#)
        let receipt = try await organizer(t).command(command, mode: .cancel)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/official/command/cancel")
        let body = try bodyObject(request)
        XCTAssertEqual(Set(body.keys), ["reason", "targetId", "action", "requestId"])
        XCTAssertEqual(body["action"] as? String, "resume")
        XCTAssertNil(receipt)
    }
}
