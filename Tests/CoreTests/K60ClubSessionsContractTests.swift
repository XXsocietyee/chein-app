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
}
