import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins (receipt `docs/release/receipts/k60-contracts-r3.md`, slice 17): club event operations of
/// MP `pages/activity/baoming` (waitlist card, host request), `pages/club/event-ops/index` (series original result),
/// `pages/club/registrations/index` (topic registrations) and the club compensation editions list. Drives the real
/// `RegistrationWaitlistService`, `PlayerGapService`, `ClubSeriesOriginalResultReader` and `ClubGovernanceService`
/// through a recording transport. No money write is sent; no approval or switch changes.
@MainActor final class K60ClubEventOpsContractTests: XCTestCase {
    private final class EventOpsRecorder: ClubGovernanceOfflineTransport {
        var requests: [URLRequest] = []
        var replies: [String: String] = [:]
        var fallback = #"{"code":200,"msg":"ok","data":null}"#
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            let path = request.url?.path ?? ""
            return (Data((replies[path] ?? fallback).utf8), 200)
        }
    }
    private let eventOpsBase = URL(string: "https://eventops.example.test/")!
    private let eventOpsToken = "k60-club-event-ops-test-token"
    private let eventOpsAccess = #"{"code":200,"msg":"ok","data":{"active":true,"club":{"id":81,"name":"Riverside Runners"},"roleCodes":["CLUB_OWNER"],"permissions":["club:content:manage","club:member:manage","club:activity:manage","club:event:checkin","club:member:list:read","club:finance:read"],"canManageRoles":true,"eventAccesses":[]}}"#

    private func eventOpsBody(_ request: URLRequest) throws -> [String: Any] {
        let body = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
    }
    private func assertEventOpsPost(_ request: URLRequest, path: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(request.httpMethod, "POST", file: file, line: line)
        XCTAssertEqual(request.url?.path, path, file: file, line: line)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json", file: file, line: line)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), eventOpsToken, file: file, line: line)
    }
    private func waitlist(_ t: EventOpsRecorder) throws -> RegistrationWaitlistService {
        RegistrationWaitlistService(configuration: try APIConfiguration(baseURL: eventOpsBase), transport: t)
    }

    // MARK: waitlist

    func testWaitlistStatusIsPostJSONWithActivityAndTicketAndDecodesOfferAndHostReservation() async throws {
        let t = EventOpsRecorder()
        t.fallback = #"{"code":200,"msg":"ok","data":{"id":55,"activityId":101,"ticketId":921,"memberId":701,"state":"OFFERED","eligibilityState":"ELIGIBLE","waitlistJoinAllowed":false,"registrationId":null,"offerExpiresAt":"2026-12-01 20:00:00","offerToken":"offer-k60-55","reservationState":"REQUESTED"}}"#
        let scope = try RegistrationWaitlistScope(activityID: 101, ticketID: 921)
        let status = try await waitlist(t).status(scope, accountID: 701, token: eventOpsToken)
        XCTAssertEqual(t.requests.count, 1)
        let request = try XCTUnwrap(t.requests.first)
        assertEventOpsPost(request, path: "/api/club/event-ops/waitlist/status")
        let body = try eventOpsBody(request)
        XCTAssertEqual(Set(body.keys), ["activityId", "ticketId"])
        XCTAssertEqual(body["activityId"] as? Int, 101)
        XCTAssertEqual(body["ticketId"] as? Int, 921)
        XCTAssertEqual(status.id, 55)
        XCTAssertEqual(status.state, .offered)
        XCTAssertEqual(status.eligibility, .eligible)
        XCTAssertFalse(status.joinAllowed)
        XCTAssertTrue(status.canCancel)
        XCTAssertEqual(status.reservationState, "REQUESTED")
        XCTAssertNotNil(status.expiresAt)
        let offer = status.offer(at: Date(timeIntervalSince1970: 1_764_000_000))
        XCTAssertNotNil(offer)
        let host = status.hostReservation(ticketSoldOut: true)
        XCTAssertTrue(host.isShown)
        XCTAssertEqual(host.statusText, "主持申请中")
    }

    func testWaitlistJoinIsPostJSONWithActivityAndTicketAndReturnsWaitingRowID() async throws {
        let t = EventOpsRecorder()
        t.fallback = #"{"code":200,"msg":"ok","data":{"id":56,"activityId":101,"ticketId":921,"memberId":701,"state":"WAITING"}}"#
        let scope = try RegistrationWaitlistScope(activityID: 101, ticketID: 921)
        let id = try await waitlist(t).join(scope, accountID: 701, token: eventOpsToken)
        XCTAssertEqual(id, 56)
        let request = try XCTUnwrap(t.requests.first)
        assertEventOpsPost(request, path: "/api/club/event-ops/waitlist/join")
        XCTAssertEqual(Set(try eventOpsBody(request).keys), ["activityId", "ticketId"])
        t.fallback = #"{"code":200,"msg":"ok","data":{"id":57,"activityId":101,"ticketId":921,"memberId":702,"state":"WAITING"}}"#
        do {
            _ = try await waitlist(t).join(scope, accountID: 701, token: eventOpsToken)
            XCTFail("A join row for another member must not be accepted")
        } catch {
            XCTAssertEqual(error as? APIError, .malformedResponse)
        }
    }

    func testWaitlistCancelIsPostJSONWithActivityAndTicketAndDecodesBooleanData() async throws {
        let t = EventOpsRecorder()
        t.fallback = #"{"code":200,"msg":"ok","data":true}"#
        let scope = try RegistrationWaitlistScope(activityID: 101, ticketID: 921)
        try await waitlist(t).cancel(scope, token: eventOpsToken)
        let request = try XCTUnwrap(t.requests.first)
        assertEventOpsPost(request, path: "/api/club/event-ops/waitlist/cancel")
        let cancelBody = try eventOpsBody(request)
        XCTAssertEqual(Set(cancelBody.keys), ["activityId", "ticketId"])
        XCTAssertEqual(cancelBody["ticketId"] as? Int, 921)
        t.fallback = #"{"code":500,"msg":"候补已转为报名","data":null}"#
        do {
            try await waitlist(t).cancel(scope, token: eventOpsToken)
            XCTFail("A refused cancel must throw")
        } catch let failure as RegistrationResponseFailure {
            XCTAssertEqual(failure.code, 500)
            XCTAssertEqual(failure.message, "候补已转为报名")
        }
    }

    // MARK: host request

    func testHostRequestIsPostJSONWithActivityAndTicketAndDecodesReservationState() async throws {
        let t = EventOpsRecorder()
        t.fallback = #"{"code":200,"msg":"已提交主持申请","data":{"reservationState":"REQUESTED","activityId":101,"ticketId":921}}"#
        let token = eventOpsToken
        let service = PlayerGapService(baseURL: eventOpsBase, accountID: 701, token: { token }, transport: t)
        let reply = await service.requestHost(activityID: 101, ticketID: 921)
        XCTAssertEqual(t.requests.count, 1)
        let request = try XCTUnwrap(t.requests.first)
        assertEventOpsPost(request, path: "/api/club/event-ops/host/request")
        let hostBody = try eventOpsBody(request)
        XCTAssertEqual(Set(hostBody.keys), ["activityId", "ticketId"])
        XCTAssertEqual(hostBody["activityId"] as? Int, 101)
        XCTAssertEqual(hostBody["ticketId"] as? Int, 921)
        guard case .ok(let data, let message) = reply else { return XCTFail("Expected ok, got \(reply)") }
        XCTAssertEqual(data["reservationState"].text, "REQUESTED")
        XCTAssertEqual(message, "已提交主持申请")
        let invalid = await service.requestHost(activityID: 0, ticketID: 921)
        XCTAssertEqual(invalid, .unknown)
        XCTAssertEqual(t.requests.count, 1)
    }

    // MARK: series original result

    private let seriesFieldsJSON = #"{"clubId":81,"topicId":91,"recurrenceType":"WEEKLY","startDate":"2026-12-06","startTime":"19:30","occurrenceCount":2,"customDates":[],"capacity":20,"defaultLeadMemberId":704,"waitlistEnabled":true,"offerMinutes":30,"requestId":"club-native-series-k60"}"#

    private func seriesSetup() throws -> (RuntimeDependencyContext, ClubSeriesOriginalRequest, ClubSeriesOriginalResultApproval) {
        let context = try WorkshopOwnedTestData.context()
        let realm = "\(context.market)|\(context.baseURL.absoluteString)|\(context.session.namespace)"
        let fields = try JSONSerialization.jsonObject(with: Data(seriesFieldsJSON.utf8))
        let stored: [String: Any] = ["version": 1, "realm": realm, "accountID": context.session.accountID, "lockKey": "k60-series-lock", "fields": fields]
        let original = try JSONDecoder().decode(ClubSeriesOriginalRequest.self, from: JSONSerialization.data(withJSONObject: stored))
        let endpoints = try OperationEndpointApproval(baseURL: context.baseURL, namespace: context.session.namespace, accountID: context.session.accountID, paths: [ClubSeriesOriginalResultApproval.path])
        let approval = try ClubSeriesOriginalResultApproval(endpoints: endpoints, scopes: [ClubGovernanceScope(clubID: 81, topicID: 91)], reads: true)
        return (context, original, approval)
    }

    func testSeriesOriginalResultIsPostJSONWithOriginalFieldsAndDecodesAppliedSeriesAndOccurrences() async throws {
        let (context, original, approval) = try seriesSetup()
        let account = context.session.accountID
        let hashA = String(repeating: "a", count: 64), hashB = String(repeating: "b", count: 64)
        let wire = #"{"clubId":81,"topicId":91,"recurrenceType":"WEEKLY","startDate":"2026-12-06","startTime":"19:30","occurrenceCount":2,"customDates":[],"capacity":20,"defaultLeadMemberId":704,"waitlistEnabled":true,"offerMinutes":30,"requestId":"club-native-series-k60","rrule":null,"seriesId":null,"expectedVersion":null}"#
        let series = "{\"id\":7001,\"clubId\":81,\"topicId\":91,\"createdByMemberId\":\(account),\"requestId\":\"club-native-series-k60\",\"status\":\"ACTIVE\",\"version\":0,\"timezone\":\"Asia/Shanghai\",\"defaultLeadMemberId\":704,\"waitlistEnabled\":true,\"defaultCapacity\":20,\"offerMinutes\":30,\"createdAtEpochMs\":1796000000000,\"updatedAtEpochMs\":1796000000000,\"requestFingerprint\":\"\(hashA)\",\"recurrenceType\":\"WEEKLY\"}"
        let rows = "[{\"id\":8001,\"activityId\":501,\"seriesId\":7001,\"defaultLeadMemberId\":704,\"status\":\"ACTIVE\",\"version\":0,\"createdAtEpochMs\":1796000000000,\"occurrenceAtEpochMs\":1796556600000},{\"id\":8002,\"activityId\":502,\"seriesId\":7001,\"defaultLeadMemberId\":704,\"status\":\"ACTIVE\",\"version\":0,\"createdAtEpochMs\":1796000000000,\"occurrenceAtEpochMs\":1797161400000}]"
        let data = "{\"version\":1,\"actorMemberId\":\(account),\"clubId\":81,\"topicId\":91,\"requestId\":\"club-native-series-k60\",\"state\":\"APPLIED\",\"wire\":\(wire),\"series\":\(series),\"effectiveDates\":[\"2026-12-06\",\"2026-12-13\"],\"startTime\":\"19:30\",\"occurrences\":\(rows),\"receiptHash\":\"\(hashB)\"}"
        let t = EventOpsRecorder()
        t.fallback = "{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}"
        let reader = ClubSeriesOriginalResultReader(transport: t, current: { context }, approval: { _ in approval })
        let identity = ClubReadIdentity(accountID: account, epoch: context.session.epoch)
        let result = try await reader.read(original, identity: identity, check: {})
        XCTAssertEqual(t.requests.count, 1)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url, context.baseURL.appendingPathComponent("api/club/event-ops/series/original-result"))
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try eventOpsBody(request)
        XCTAssertEqual(Set(body.keys), ["clubId", "topicId", "recurrenceType", "startDate", "startTime", "occurrenceCount", "customDates", "capacity", "defaultLeadMemberId", "waitlistEnabled", "offerMinutes", "requestId"])
        XCTAssertEqual(body["requestId"] as? String, "club-native-series-k60")
        guard case .applied(let receipt) = result else { return XCTFail("Expected an applied original result, got \(result)") }
        XCTAssertEqual(receipt.seriesID, 7001)
        XCTAssertEqual(receipt.requestID, "club-native-series-k60")
        XCTAssertEqual(receipt.occurrences.count, 2)
        XCTAssertEqual(receipt.occurrences.compactMap { $0["activityId"].int }, [501, 502])
        XCTAssertEqual(receipt.series["timezone"], .string("Asia/Shanghai"))
    }

    func testSeriesOriginalResultDecodesUnknownWithTheOriginalRequestID() async throws {
        let (context, original, approval) = try seriesSetup()
        let account = context.session.accountID
        let t = EventOpsRecorder()
        t.fallback = "{\"code\":200,\"msg\":\"ok\",\"data\":{\"version\":1,\"actorMemberId\":\(account),\"clubId\":81,\"topicId\":91,\"requestId\":\"club-native-series-k60\",\"state\":\"UNKNOWN\"}}"
        let reader = ClubSeriesOriginalResultReader(transport: t, current: { context }, approval: { _ in approval })
        let result = try await reader.read(original, identity: ClubReadIdentity(accountID: account, epoch: context.session.epoch), check: {})
        XCTAssertEqual(result, .unknown(requestID: "club-native-series-k60"))
    }

    // MARK: governance reads

    private func governanceRead(_ operation: ClubGovernanceRead, scope: ClubGovernanceScope, reply: String) async throws -> (ClubGovernanceSnapshot, EventOpsRecorder) {
        let t = EventOpsRecorder()
        t.replies["/api/club/access/me"] = eventOpsAccess
        t.replies["/" + operation.path] = reply
        let service = ClubGovernanceService(configuration: try APIConfiguration(baseURL: eventOpsBase), transport: t)
        let session = try ClubGovernanceSession(accountID: 701, epoch: 1, token: eventOpsToken)
        let snapshot = try await service.read(operation, scope: scope, session: session, check: {})
        return (snapshot, t)
    }

    func testTopicRegistrationsIsPostJSONWithClubAndTopicAndDecodesTicketsAndRegistrants() async throws {
        let reply = #"{"code":200,"msg":"ok","data":{"clubId":81,"topicId":91,"canRefund":true,"omsTicketList":[{"id":921,"name":"Saturday 10k","mode":1,"totalInventory":20,"signupDeadline":"2026-12-05T18:00:00","teamStatus":1,"cmsRegistrationList":[{"id":121,"memberId":704,"avatar":"https://cdn.example.test/a/704.png","nickname":"Lin","paymentStatus":2,"verificationStatus":0},{"id":122,"memberId":705,"nickname":"Zhou","paymentStatus":2,"verificationStatus":1}]},{"id":922,"name":"Sunday 5k","totalInventory":0,"cmsRegistrationList":null}]}}"#
        let scope = ClubGovernanceScope(clubID: 81, topicID: 91)
        let (snapshot, t) = try await governanceRead(.registrations, scope: scope, reply: reply)
        let request = try XCTUnwrap(t.requests.last)
        assertEventOpsPost(request, path: "/api/club/topic-registrations")
        let body = try eventOpsBody(request)
        XCTAssertEqual(Set(body.keys), ["clubId", "topicId"])
        XCTAssertEqual(body["topicId"] as? Int, 91)
        let roster = try ClubEnrollmentRoster(value: snapshot.value, scope: scope)
        XCTAssertTrue(roster.canRefund)
        XCTAssertEqual(roster.tickets.map(\.id), [921, 922])
        XCTAssertEqual(roster.tickets[0].name, "Saturday 10k")
        XCTAssertEqual(roster.tickets[0].capacity, 20)
        XCTAssertEqual(roster.tickets[0].deadline, "2026-12-05 18:00")
        XCTAssertEqual(roster.tickets[0].signupNumeratorText, "2 / 20")
        XCTAssertEqual(roster.tickets[0].registrants[0].nickname, "Lin")
        XCTAssertEqual(roster.tickets[0].registrants[0].avatar, "https://cdn.example.test/a/704.png")
        XCTAssertEqual(roster.tickets[0].registrants[1].checkin, .done)
        XCTAssertEqual(roster.tickets[1].registrants.count, 0)
        XCTAssertEqual(roster.tickets[1].capacityText, "0")
        XCTAssertEqual(roster.paidCount, 2)
        XCTAssertEqual(roster.refundableCount, 1)
        XCTAssertEqual(roster.teamStatus, 1)
    }

    func testCompensationEditionsIsPostJSONWithClubIDAndKeepsEditionRows() async throws {
        let reply = #"{"code":200,"msg":"ok","data":[{"topicId":91,"topicName":"Riverside night run","executingClubId":81,"startDate":"2026-10-08","status":"RUNNING"},{"topicId":92,"topicName":"Lantern walk","executingClubId":null,"startDate":"2026-11-01"}]}"#
        let (snapshot, t) = try await governanceRead(.editions, scope: ClubGovernanceScope(clubID: 81), reply: reply)
        let request = try XCTUnwrap(t.requests.last)
        assertEventOpsPost(request, path: "/api/club-compensation/editions")
        let body = try eventOpsBody(request)
        XCTAssertEqual(Set(body.keys), ["clubId"])
        XCTAssertEqual(body["clubId"] as? Int, 81)
        let rows = try XCTUnwrap(snapshot.value.array)
        XCTAssertEqual(rows.compactMap { $0["topicId"].int }, [91, 92])
        XCTAssertEqual(rows[0]["topicName"], .string("Riverside night run"))
        XCTAssertEqual(rows[0]["startDate"], .string("2026-10-08"))
        XCTAssertEqual(rows[0]["executingClubId"], .integer(81))
    }
}
