import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the templated official-event action routes (receipt `docs/release/receipts/k60-contracts-c-r3.md`, slice 10).
/// Each test drives the real Core service through a recording transport and pins the HTTP method,
/// the body parameter names and the receipt or fields decoded from a realistic fixture
/// (MP `pages/activity/official-detail`, `official-inbox`, `official-mine`, `components/event-attendance`, `pages/coop/list`).
@MainActor final class K60OfficialActionContractTests: XCTestCase {
    private final class Recorder: HTTPTransport {
        var requests: [URLRequest] = []
        var reply = Data()
        var status = 200
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            return (reply, status)
        }
    }

    private let token = "test-token"

    private func configuration() throws -> APIConfiguration {
        try APIConfiguration(baseURL: URL(string: "https://official-action.test/")!)
    }

    private func bodyObject(_ request: URLRequest) throws -> [String: Any] {
        let body = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
    }

    private func envelope(_ data: String) -> Data {
        Data(("{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}").utf8)
    }

    private func actions(_ t: Recorder) throws -> OfficialActionService {
        OfficialActionService(configuration: try configuration(), transport: t, enabled: true)
    }

    private func identity() -> OfficialActionIdentity {
        OfficialActionIdentity(accountID: 7, epoch: UUID(uuidString: "00000000-0000-0000-0000-000000000007")!, namespace: "k60")
    }

    // MARK: OfficialActionService templated writes

    func testCompleteIsBodilessPostToEventAndIsAcknowledged() async throws {
        let t = Recorder()
        t.reply = envelope("null")
        let receipt = try await actions(t).send(.complete(12), token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/official/events/12/complete")
        XCTAssertNil(request.httpBody)
        XCTAssertNil(request.value(forHTTPHeaderField: "Content-Type"))
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), token)
        XCTAssertEqual(receipt, .acknowledged)
    }

    func testArrivalIsPostJSONWithMissionLocationSessionRequestIDAndDecodesResult() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"accepted":true,"completed":false,"reason":"还差 1 个点位"}"#)
        let evidence = OfficialArrivalEvidence(identity: identity(), eventID: 12, sessionID: 301, missionCode: "m1", requestID: "arr-1",
                                               latitude: 30.25, longitude: 120.15, accuracyM: 8, expiresAt: Date().addingTimeInterval(60))
        let receipt = try await actions(t).send(.arrival(evidence), token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/official/events/12/arrivals")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try bodyObject(request)
        XCTAssertEqual(Set(body.keys), ["missionCode", "latitude", "longitude", "accuracyM", "sessionId", "requestId"])
        XCTAssertEqual(body["missionCode"] as? String, "m1")
        XCTAssertEqual(body["sessionId"] as? Int, 301)
        XCTAssertEqual(body["requestId"] as? String, "arr-1")
        XCTAssertEqual(body["latitude"] as? Double, 30.25)
        XCTAssertEqual(body["longitude"] as? Double, 120.15)
        XCTAssertEqual(body["accuracyM"] as? Double, 8)
        XCTAssertEqual(receipt, .arrival(accepted: true, completed: false, reason: "还差 1 个点位"))
    }

    func testArrivalWithoutTheResultShapeIsUnknown() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"ok":true}"#)
        let evidence = OfficialArrivalEvidence(identity: identity(), eventID: 12, sessionID: 301, missionCode: "m1", requestID: "arr-2",
                                               latitude: 30.25, longitude: 120.15, accuracyM: 8, expiresAt: Date().addingTimeInterval(60))
        do {
            _ = try await actions(t).send(.arrival(evidence), token: token)
            XCTFail("arrival without accepted/completed decoded")
        } catch {
            XCTAssertEqual(error as? OfficialActionFailure, .unknown)
        }
        XCTAssertEqual(t.requests.count, 1)
    }

    func testPartyAcceptIsPostToUppercaseActionWithEmptyJSONBody() async throws {
        let t = Recorder()
        t.reply = envelope("null")
        let receipt = try await actions(t).send(.respond(partyID: 44, type: "CLUB", action: .accept, reason: nil), token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/official/v2/parties/44/ACCEPT")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try bodyObject(request)
        XCTAssertTrue(body.isEmpty)
        XCTAssertEqual(receipt, .acknowledged)
    }

    func testPartyDeclineIsPostWithReasonOnly() async throws {
        let t = Recorder()
        t.reply = envelope("null")
        let receipt = try await actions(t).send(.respond(partyID: 44, type: "MERCHANT", action: .decline, reason: "档期冲突"), token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/official/v2/parties/44/DECLINE")
        let body = try bodyObject(request)
        XCTAssertEqual(Set(body.keys), ["reason"])
        XCTAssertEqual(body["reason"] as? String, "档期冲突")
        XCTAssertEqual(receipt, .acknowledged)
    }

    func testPartyWithdrawIsPostWithReasonAndARejectionKeepsServerSentence() async throws {
        let t = Recorder()
        t.reply = Data(#"{"code":409,"msg":"活动已开始，无法退出"}"#.utf8)
        do {
            _ = try await actions(t).send(.respond(partyID: 44, type: "CLUB", action: .withdraw, reason: "人手不足"), token: token)
            XCTFail("rejected withdraw returned a receipt")
        } catch {
            XCTAssertEqual(error as? OfficialActionFailure, .rejected(409, "活动已开始，无法退出"))
        }
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/official/v2/parties/44/WITHDRAW")
        let body = try bodyObject(request)
        XCTAssertEqual(Set(body.keys), ["reason"])
    }

    func testOrganizerInviteAcceptIsBodilessPostToLowercaseAction() async throws {
        let t = Recorder()
        t.reply = envelope("null")
        let receipt = try await actions(t).send(.respond(partyID: 55, type: "OFFICIAL", action: .accept, reason: nil), token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/official/v2/organizer-invites/55/accept")
        XCTAssertNil(request.httpBody)
        XCTAssertNil(request.value(forHTTPHeaderField: "Content-Type"))
        XCTAssertEqual(receipt, .acknowledged)
    }

    func testOrganizerInviteDeclineIsPostWithReasonBody() async throws {
        let t = Recorder()
        t.reply = envelope("null")
        let receipt = try await actions(t).send(.respond(partyID: 55, type: "OFFICIAL", action: .decline, reason: "不再负责该城市"), token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/official/v2/organizer-invites/55/decline")
        let body = try bodyObject(request)
        XCTAssertEqual(Set(body.keys), ["reason"])
        XCTAssertEqual(body["reason"] as? String, "不再负责该城市")
        XCTAssertEqual(receipt, .acknowledged)
    }

    func testOrganizerWithdrawAndClosedAdapterSendNothing() async throws {
        let t = Recorder()
        t.reply = envelope("null")
        do {
            _ = try await actions(t).send(.respond(partyID: 55, type: "OFFICIAL", action: .withdraw, reason: nil), token: token)
            XCTFail("organizer withdraw was accepted")
        } catch {
            XCTAssertEqual(error as? OfficialActionFailure, .invalid)
        }
        do {
            _ = try await OfficialActionService(configuration: configuration(), transport: t).send(.complete(12), token: token)
            XCTFail("disabled adapter sent")
        } catch {
            XCTAssertEqual(error as? OfficialActionFailure, .disabled)
        }
        XCTAssertTrue(t.requests.isEmpty)
    }

    // MARK: OfficialAttendanceService (event-attendance component)

    private let attendanceJSON = #"{"dutyState":"ON_DUTY","configVersion":3,"activeParticipation":true,"serverNow":1764500000000,"receiving":false,"receivingReason":"签到尚未开放","config":{"meetingName":"断桥集合","meetingAddress":"杭州西湖断桥东","latitude":30.259,"longitude":"120.151","phone":"13800000000","role":"现场负责人","backupPhone":"13900000000","backupRole":"医疗岗","meetingAt":1764510000000,"checkinOpenAt":1764508200000,"checkinCloseAt":1764513600000,"dutyStart":1764504000000,"dutyEnd":1764520000000},"mine":{"credential":"cred-1","checkedAt":"","qrImage":"https://img.test/qr.png","bib":17}}"#

    func testAttendanceIsGetWithoutQueryAndDecodesMeetingContactDutyAndMine() async throws {
        let t = Recorder()
        t.reply = envelope(attendanceJSON)
        let s = try await OfficialAttendanceService(configuration: configuration(), transport: t).fetchAttendance(eventID: 12, organizer: false, token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/official/events/12/attendance")
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), token)
        XCTAssertEqual(s.dutyState, "ON_DUTY")
        XCTAssertEqual(s.configVersion, 3)
        XCTAssertTrue(s.activeParticipation)
        XCTAssertEqual(s.meetingName, "断桥集合")
        XCTAssertEqual(s.meetingAddress, "杭州西湖断桥东")
        XCTAssertEqual(s.latitude, 30.259)
        XCTAssertEqual(s.longitude, 120.151)
        XCTAssertEqual(s.phone, "13800000000")
        XCTAssertEqual(s.backupPhone, "13900000000")
        XCTAssertEqual(s.role, "现场负责人")
        XCTAssertEqual(s.backupRole, "医疗岗")
        XCTAssertEqual(s.dutyStartMs, 1764504000000)
        XCTAssertEqual(s.dutyEndMs, 1764520000000)
        XCTAssertEqual(s.receiving, false)
        XCTAssertEqual(s.receivingReason, "签到尚未开放")
        XCTAssertEqual(s.meetingAtMs, 1764510000000)
        XCTAssertEqual(s.checkinOpenAtMs, 1764508200000)
        XCTAssertEqual(s.checkinCloseAtMs, 1764513600000)
        XCTAssertEqual(s.serverNowMs, 1764500000000)
        XCTAssertEqual(s.credential, "cred-1")
        XCTAssertEqual(s.checkedAtText, "")
        XCTAssertEqual(s.qrImage, "https://img.test/qr.png")
        XCTAssertEqual(s.bib, "17")
    }

    func testAttendanceManageIsGetForOrganizerAndOlderServerLeavesNewFieldsEmpty() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"dutyState":"UNCONFIGURED","config":{"meetingName":"","phone":""},"mine":{}}"#)
        let s = try await OfficialAttendanceService(configuration: configuration(), transport: t).fetchAttendance(eventID: 12, organizer: true, token: token)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/official/events/12/attendance/manage")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(s.dutyState, "UNCONFIGURED")
        XCTAssertEqual(s.role, "")
        XCTAssertEqual(s.backupRole, "")
        XCTAssertNil(s.dutyStartMs)
        XCTAssertNil(s.dutyEndMs)
        XCTAssertNil(s.receiving)
        XCTAssertEqual(s.receivingReason, "")
        XCTAssertFalse(s.activeParticipation)
    }

    func testAttendanceForbiddenIsUnauthorizedAndNoTokenSendsNothing() async throws {
        let t = Recorder()
        t.status = 403
        t.reply = Data(#"{"code":403,"msg":"无权限"}"#.utf8)
        let service = OfficialAttendanceService(configuration: try configuration(), transport: t)
        do {
            _ = try await service.fetchAttendance(eventID: 12, organizer: true, token: token)
            XCTFail("403 decoded a snapshot")
        } catch {
            XCTAssertEqual(error as? OfficialOrganizerFailure, .unauthorized)
        }
        do {
            _ = try await service.fetchAttendance(eventID: 12, organizer: false, token: nil)
            XCTFail("guest read was sent")
        } catch {
            XCTAssertEqual(error as? OfficialOrganizerFailure, .unauthorized)
        }
        XCTAssertEqual(t.requests.count, 1)
    }

    // MARK: Request builders (no sender in Core)

    func testShareCodePathIsTheEventShareCodeRoute() {
        XCTAssertEqual(OfficialEventShareCodeRoute.path(eventID: "12"), "api/official/events/12/share-code")
    }

    func testBroadcastRecoverIsBodilessPostToBroadcastID() throws {
        let request = try PlayerContentMPContract.broadcastRecover(baseURL: URL(string: "https://official-action.test")!, id: "91")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/official/broadcast/91/recover")
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        XCTAssertThrowsError(try PlayerContentMPContract.broadcastRecover(baseURL: URL(string: "https://official-action.test")!, id: "91/x"))
    }

    // MARK: CoopFlowService official merchant invites (pages/coop/list)

    func testMerchantInvitesIsGetWithoutBodyAndDecodesRewardStageDeadline() async throws {
        let t = Recorder()
        t.reply = envelope(#"[{"inviteId":71,"title":"城市点亮 · 茶馆补给","cover":"https://img.test/i.jpg","topicId":12,"status":0,"shareMode":1,"shareRate":"10%","expireTime":"2026-12-20 20:00:00"},{"inviteId":72,"title":"夜跑补给","status":1,"auditStatus":1,"shareMode":2,"fixedFee":"200.00"},{"inviteId":0,"title":"broken"}]"#)
        let service = CoopFlowService(configuration: try configuration(), transport: t)
        let session = try CoopFlowSession(accountID: 2, epoch: 1, token: token)
        let value = try await service.read(.officialMerchantInvites, session: session)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/official/merchant-invites")
        XCTAssertNil(request.httpBody)
        let rows = CoopOfficialInvite.rows(value)
        XCTAssertEqual(rows.count, 2)
        let first = try XCTUnwrap(rows.first)
        XCTAssertEqual(first.id, 71)
        XCTAssertEqual(first.title, "城市点亮 · 茶馆补给")
        XCTAssertEqual(first.coverURL, "https://img.test/i.jpg")
        XCTAssertEqual(first.topicID, 12)
        XCTAssertEqual(first.reward, .share(rate: "10%"))
        XCTAssertEqual(first.stage, .awaitingYou)
        XCTAssertEqual(first.deadline, .monthDay(month: 12, day: 20))
        XCTAssertTrue(first.actionable)
        let second = try XCTUnwrap(rows.last)
        XCTAssertEqual(second.reward, .fixed(fee: "200.00"))
        XCTAssertEqual(second.stage, .won)
        XCTAssertEqual(second.deadline, .unconfirmed)
        XCTAssertFalse(second.actionable)
    }
}
