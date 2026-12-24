import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for club chat entry and the club calendar (receipt `docs/release/receipts/k60-contracts-r3.md`, slice 4).
/// Drives `ClubChatService` and `ClubGovernanceService.readCalendarSessions` through a recording transport.
final class K60ClubSessionsContractTests: XCTestCase {
    private final class Recorder: HTTPTransport {
        var requests: [URLRequest] = []
        var reply = Data()
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, 200) }
    }

    private let baseURL = URL(string: "https://8120.example.test/prod-api/")!

    private func jsonBody(_ request: URLRequest) throws -> [String: Any] {
        let body = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
    }

    @MainActor func testClubChatIsPostJSONWithClubIDAndDecodesConversationID() async throws {
        let t = Recorder()
        t.reply = Data(#"{"code":200,"msg":"ok","data":{"conversationId":7701}}"#.utf8)
        let snapshot = try GroupPollSession(accountID: 2, epoch: 1, token: "club-token")
        let service = ClubChatService(configuration: try APIConfiguration(baseURL: baseURL), transport: t, enabled: true, session: { snapshot })
        let conversationID = try await service.enter(clubID: 81, expectedIdentity: snapshot.identity)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(t.requests.count, 1)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/club/chat")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["id"])
        XCTAssertEqual(body["id"] as? Int, 81)
        XCTAssertEqual(conversationID, 7701)
    }

    @MainActor func testClubChatIsNotSentWhileDisabled() async throws {
        let t = Recorder()
        let snapshot = try GroupPollSession(accountID: 2, epoch: 1, token: "club-token")
        let service = ClubChatService(configuration: try APIConfiguration(baseURL: baseURL), transport: t, session: { snapshot })
        do { _ = try await service.enter(clubID: 81, expectedIdentity: snapshot.identity); XCTFail("disabled club chat must not send") } catch {}
        XCTAssertTrue(t.requests.isEmpty)
    }

    func testCalendarSessionsIsPostJSONWithClubIDAndMonthAndDecodesSessions() async throws {
        let t = Recorder()
        t.reply = Data(#"{"code":200,"msg":"ok","data":{"clubId":81,"month":"2026-11","scope":"GOVERNOR","truncated":false,"updatedAt":"2026-11-28 09:30:00","sessions":[{"activityId":5001,"topicId":12,"name":"West Lake Night Walk","date":"2026-11-29","startDate":"2026-11-29 19:00:00","endDate":"2026-11-29 21:30:00","state":"PUBLISHED","updatedAt":"2026-11-27 18:00:00"},{"activityId":5002,"topicId":0,"name":null,"date":"2026-11-30","startDate":"2026-11-30 14:00:00","endDate":null,"state":"UNPUBLISHED","updatedAt":null}]}}"#.utf8)
        let service = ClubGovernanceService(configuration: try APIConfiguration(baseURL: baseURL), transport: t)
        let session = try ClubGovernanceSession(accountID: 2, epoch: 1, token: "club-token")
        let month = try XCTUnwrap(ClubEventMonth(year: 2026, month: 11))
        let snapshot = try await service.readCalendarSessions(clubID: 81, month: month, session: session, check: {})
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/club/calendar/sessions")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["clubId", "month"])
        XCTAssertEqual(body["clubId"] as? Int, 81)
        XCTAssertEqual(body["month"] as? String, "2026-11")
        XCTAssertEqual(snapshot.clubID, 81)
        XCTAssertEqual(snapshot.visibility, .governor)
        XCTAssertFalse(snapshot.truncated)
        XCTAssertEqual(snapshot.updatedAt, "2026-11-28 09:30:00")
        XCTAssertEqual(snapshot.sessions.count, 2)
        let first = try XCTUnwrap(snapshot.sessions.first)
        XCTAssertEqual(first.activityID, 5001)
        XCTAssertEqual(first.topicID, 12)
        XCTAssertEqual(first.name, "West Lake Night Walk")
        XCTAssertEqual(first.day.day, 29)
        XCTAssertEqual(first.startDate, "2026-11-29 19:00:00")
        XCTAssertEqual(first.endDate, "2026-11-29 21:30:00")
        XCTAssertEqual(first.state, .published)
        let second = try XCTUnwrap(snapshot.sessions.last)
        XCTAssertNil(second.topicID)
        XCTAssertNil(second.name)
        XCTAssertNil(second.endDate)
        XCTAssertEqual(second.state, .unpublished)
    }

    private func calendar(_ reply: String) throws -> (ClubGovernanceService, ClubGovernanceSession, ClubEventMonth, Recorder) {
        let t = Recorder()
        t.reply = Data(reply.utf8)
        return (ClubGovernanceService(configuration: try APIConfiguration(baseURL: baseURL), transport: t),
                try ClubGovernanceSession(accountID: 2, epoch: 1, token: "club-token"),
                try XCTUnwrap(ClubEventMonth(key: "2026-11")), t)
    }

    /// The calendar page reads the fields the snapshot leaves out from the same, checked answer.
    func testCalendarSessionsDataKeepsTheRowsOtherFields() async throws {
        let (service, session, month, t) = try calendar(#"{"code":200,"data":{"clubId":81,"month":"2026-11","scope":"PUBLIC","truncated":false,"updatedAt":null,"sessions":[{"activityId":5001,"topicId":12,"name":"Night Walk","date":"2026-11-29","startDate":"2026-11-29 19:00:00","endDate":null,"startAt":"2026-11-29T11:00:00Z","timezone":"Asia/Shanghai","coverUrl":"https://img.example/a.jpg","placeName":"Garden Bridge","myReply":"GOING","state":"PUBLISHED","updatedAt":null}]}}"#)
        let data = try await service.readCalendarSessionsData(clubID: 81, month: month, session: session, check: {})
        XCTAssertEqual(t.requests.count, 1)
        XCTAssertEqual(t.requests.first?.url?.path, "/prod-api/api/club/calendar/sessions")
        let object = try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(object["clubId"] as? Int, 81)
        XCTAssertEqual(object["month"] as? String, "2026-11")
        let row = try XCTUnwrap((object["sessions"] as? [[String: Any]])?.first)
        XCTAssertEqual(row["activityId"] as? Int, 5001)
        XCTAssertEqual(row["startAt"] as? String, "2026-11-29T11:00:00Z")
        XCTAssertEqual(row["timezone"] as? String, "Asia/Shanghai")
        XCTAssertEqual(row["coverUrl"] as? String, "https://img.example/a.jpg")
        XCTAssertEqual(row["placeName"] as? String, "Garden Bridge")
        XCTAssertEqual(row["myReply"] as? String, "GOING")
    }

    func testCalendarSessionsDataRefusesAnotherClubOrMonth() async throws {
        for (club, key) in [(82, "2026-11"), (81, "2026-12")] {
            let (service, session, month, _) = try calendar(#"{"code":200,"data":{"clubId":\#(club),"month":"\#(key)","scope":"PUBLIC","truncated":false,"updatedAt":null,"sessions":[]}}"#)
            do {
                _ = try await service.readCalendarSessionsData(clubID: 81, month: month, session: session, check: {})
                XCTFail("an answer for club \(club), \(key) must not be shown")
            } catch { XCTAssertEqual(error as? ClubGovernanceFailure, .malformed) }
        }
    }

    func testCalendarSessionsRefusalsAreNamed() async throws {
        let cases: [(String, ClubCalendarSessionsRefusal?)] = [
            (#"{"code":401,"msg":"x"}"#, .signedOut),
            (#"{"code":500,"msg":"请先登录"}"#, .signedOut),
            (#"{"code":500,"msg":"这个俱乐部只对成员开放"}"#, .membersOnly),
            (#"{"code":500,"msg":"俱乐部不存在"}"#, .clubMissing),
            (#"{"code":500,"msg":"系统繁忙，请稍后重试"}"#, nil),
            ("not json", nil)
        ]
        for (reply, expected) in cases {
            let (service, session, month, _) = try calendar(reply)
            do {
                _ = try await service.readCalendarSessionsData(clubID: 81, month: month, session: session, check: {})
                XCTFail(reply)
            } catch { XCTAssertEqual(ClubCalendarSessionsRefusal(error), expected, reply) }
        }
        XCTAssertNil(ClubCalendarSessionsRefusal(URLError(.timedOut)))
    }

    func testCalendarMonthKeyRoundTrip() {
        XCTAssertEqual(ClubEventMonth(key: "2026-11")?.key, "2026-11")
        for key in ["2026-13", "2026-1", "2026-11-05", ""] { XCTAssertNil(ClubEventMonth(key: key), key) }
    }
}
