import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins (receipt `docs/release/receipts/k60-contracts-d-r3.md`, slice 24) for the player support
/// ticket reads behind the MP customer-service history and detail pages (`SupportTicketReadReader`, r463): POST
/// `api/support/tickets/list` and POST `api/support/tickets/detail` (detail and its timeline projection).
/// Synthetic `*.test` host and a dummy token only; read projections, nothing written.
@MainActor final class K60SupportTicketContractTests: XCTestCase {
    private final class SupportContractWire: HTTPTransport {
        var requests: [URLRequest] = []
        var reply = ""
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            return (Data(reply.utf8), 200)
        }
    }

    private static let supportTicketRow = #"{"ticket_no":"CS20261128-000042","requester_role":"PLAYER","category":"ACTIVITY","subject":"Checkpoint 3 did not unlock","status":"PENDING_MEMBER","version":3,"timezone":"Asia/Shanghai","locale":"zh-Hans","sla_state":"ON_TRACK","sla_first_due_at":"2026-11-28T14:00:00Z","sla_resolve_due_at":"2026-11-30T12:00:00Z","create_time":"2026-11-28T12:00:00Z","related_reference":{"source":"cms_registration","domain_type":"REGISTRATION","resource_id":"5501","owner_type":"MEMBER","owner_member_id":"7"}}"#
    private static let supportMessageRow = #"{"id":81,"sender_type":"AGENT","content":"We reset checkpoint 3, please try again.","content_type":"TEXT","create_time":"2026-11-28T12:30:00Z","attachments":[901]}"#
    private static let supportEventRow = #"{"id":61,"event_type":"REPLY","actor_type":"SUPPORT","created_at":"2026-11-28T12:30:00Z","result_state":"APPLIED","historical_status":"PENDING_MEMBER","historical_version":3,"message_id":81}"#

    private func supportReader(_ wire: SupportContractWire) throws -> SupportTicketReadReader {
        let context = RuntimeDependencyContext(market: .china, baseURL: URL(string: "https://support-contract.test/native")!, role: "player",
            session: try .init(accountID: 7, epoch: 1, namespace: "k60-support", token: "k60-support-test-token", role: "player"))
        let approval = try SupportTicketReadApproval(context: context, expiresAt: Date().addingTimeInterval(600))
        return SupportTicketReadReader(approval: approval, transport: wire, current: { context }, selected: { _ in approval })
    }

    private func supportBody(_ request: URLRequest) -> [String: Any] {
        guard let body = request.httpBody,
              let object = try? JSONSerialization.jsonObject(with: body) as? [String: Any] else { return [:] }
        return object
    }

    // MARK: api/support/tickets/list

    func testTicketListIsJSONPostWithCursorOnlyAndDecodesTicketRows() async throws {
        let wire = SupportContractWire()
        wire.reply = "{\"code\":200,\"data\":{\"list\":[\(Self.supportTicketRow)],\"has_more\":false,\"next_cursor\":42}}"
        let page = try await supportReader(wire).history()
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(wire.requests.count, 1)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/native/api/support/tickets/list")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Cache-Control"), "no-store")
        let body = supportBody(request)
        XCTAssertEqual(Set(body.keys), ["cursor"])
        XCTAssertEqual((body["cursor"] as? NSNumber)?.intValue, 0)
        XCTAssertEqual(page.list.count, 1)
        XCTAssertFalse(page.has_more)
        XCTAssertEqual(page.next_cursor, 42)
        let ticket = try XCTUnwrap(page.list.first)
        XCTAssertEqual(ticket.ticket_no, "CS20261128-000042")
        XCTAssertEqual(ticket.requester_role, "PLAYER")
        XCTAssertEqual(ticket.category, "ACTIVITY")
        XCTAssertEqual(ticket.subject, "Checkpoint 3 did not unlock")
        XCTAssertEqual(ticket.status, "PENDING_MEMBER")
        XCTAssertEqual(ticket.version, 3)
        XCTAssertEqual(ticket.sla_state, "ON_TRACK")
        XCTAssertEqual(ticket.sla_resolve_due_at, "2026-11-30T12:00:00Z")
        XCTAssertEqual(ticket.create_time, "2026-11-28T12:00:00Z")
        XCTAssertNil(ticket.closed_at)
        XCTAssertEqual(ticket.related_reference?.domain_type, "REGISTRATION")
        XCTAssertEqual(ticket.related_reference?.resource_id, "5501")
    }

    func testTicketListNextPageSendsTheCursorFromThePreviousPage() async throws {
        let wire = SupportContractWire()
        wire.reply = "{\"code\":200,\"data\":{\"list\":[\(Self.supportTicketRow)],\"has_more\":false,\"next_cursor\":42}}"
        _ = try await supportReader(wire).history(before: 99)
        let body = supportBody(try XCTUnwrap(wire.requests.first))
        XCTAssertEqual((body["cursor"] as? NSNumber)?.intValue, 99)
    }

    // MARK: api/support/tickets/detail (messages, then the timeline projection on the same route)

    func testTicketDetailIsJSONPostWithTicketNoAndCursorAndDecodesMessages() async throws {
        let wire = SupportContractWire()
        wire.reply = "{\"code\":200,\"data\":{\"ticket\":\(Self.supportTicketRow),\"messages\":[\(Self.supportMessageRow)],\"next_cursor\":81,\"has_more\":false,\"business_result\":\"NO_FINANCIAL_ACTION\"}}"
        let detail = try await supportReader(wire).detail(number: "CS20261128-000042")
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/native/api/support/tickets/detail")
        XCTAssertNil(request.url?.query)
        let body = supportBody(request)
        XCTAssertEqual(Set(body.keys), ["ticket_no", "cursor"])
        XCTAssertEqual(body["ticket_no"] as? String, "CS20261128-000042")
        XCTAssertEqual((body["cursor"] as? NSNumber)?.intValue, 0)
        XCTAssertEqual(detail.ticket.ticket_no, "CS20261128-000042")
        XCTAssertEqual(detail.ticket.status, "PENDING_MEMBER")
        XCTAssertEqual(detail.messages.count, 1)
        let message = try XCTUnwrap(detail.messages.first)
        XCTAssertEqual(message.id, 81)
        XCTAssertEqual(message.sender_type, "AGENT")
        XCTAssertEqual(message.content, "We reset checkpoint 3, please try again.")
        XCTAssertEqual(message.content_type, "TEXT")
        XCTAssertEqual(message.create_time, "2026-11-28T12:30:00Z")
        XCTAssertEqual(message.attachments, [901])
        XCTAssertEqual(detail.next_cursor, 81)
        XCTAssertFalse(detail.has_more)
        XCTAssertNil(detail.timeline)
    }

    func testTicketTimelineIsTheDetailRouteWithEventCursorAndDecodesEvents() async throws {
        let wire = SupportContractWire()
        let timeline = "{\"resource_type\":\"CS_TICKET\",\"ticket_no\":\"CS20261128-000042\",\"audience\":\"MEMBER\",\"source\":\"cs_ticket_event\",\"events\":[\(Self.supportEventRow)],\"next_before\":61,\"has_more\":false}"
        wire.reply = "{\"code\":200,\"data\":{\"ticket\":\(Self.supportTicketRow),\"messages\":[\(Self.supportMessageRow)],\"next_cursor\":81,\"has_more\":false,\"business_result\":\"NO_FINANCIAL_ACTION\",\"timeline\":\(timeline)}}"
        let page = try await supportReader(wire).timeline(number: "CS20261128-000042")
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/native/api/support/tickets/detail")
        let body = supportBody(request)
        XCTAssertEqual(Set(body.keys), ["ticket_no", "cursor", "event_cursor"])
        XCTAssertEqual((body["cursor"] as? NSNumber)?.intValue, 0)
        XCTAssertEqual((body["event_cursor"] as? NSNumber)?.intValue, 0)
        XCTAssertEqual(page.events.count, 1)
        let event = try XCTUnwrap(page.events.first)
        XCTAssertEqual(event.id, 61)
        XCTAssertEqual(event.event_type, "REPLY")
        XCTAssertEqual(event.actor_type, "SUPPORT")
        XCTAssertEqual(event.result_state, "APPLIED")
        XCTAssertEqual(event.historical_status, "PENDING_MEMBER")
        XCTAssertEqual(event.historical_version, 3)
        XCTAssertEqual(event.message_id, 81)
        XCTAssertNil(event.request_id)
        XCTAssertEqual(page.next_before, 61)
        XCTAssertFalse(page.has_more)
    }
}
