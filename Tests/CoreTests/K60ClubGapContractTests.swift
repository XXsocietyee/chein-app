import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the club gap catalog (`ClubGapSurface.all`, MP club pages).
/// Each test sends the catalog call through the real `ClubGapClient` and pins the HTTP method,
/// the body (or query) parameter names and the reply envelope fields the client reads.
/// Receipt: `docs/release/receipts/k60-contracts-r3.md`.
final class K60ClubGapContractTests: XCTestCase {
    private final class Recorder: HTTPTransport, @unchecked Sendable {
        var requests: [URLRequest] = []
        var reply = Data(#"{"code":200,"msg":"操作成功","data":{"id":1}}"#.utf8)
        var status = 200
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, status) }
    }

    private let base = URL(string: "https://8120.example.test/prod-api/")!

    private func surface(_ path: String) throws -> ClubGapSurface {
        try XCTUnwrap(ClubGapSurface.all.first { $0.path == path }, "missing catalog row for \(path)")
    }

    private func bodyKeys(_ request: URLRequest) throws -> Set<String> {
        let body = try XCTUnwrap(request.httpBody)
        let object = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        return Set(object.keys)
    }

    private func send(_ path: String, payout: Bool = false) async throws -> (URLRequest, ClubGapReply) {
        let recorder = Recorder()
        let client = ClubGapClient(baseURL: base, transport: recorder)
        let reply = await client.perform(try surface(path).call(), token: "k60-test-token", allowsPayout: payout, allowsMerchantWrite: false)
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(recorder.requests.count, 1)
        return (request, reply)
    }

    private func assertSucceeded(_ reply: ClubGapReply) {
        XCTAssertTrue(reply.sent)
        XCTAssertTrue(reply.succeeded)
        XCTAssertEqual(reply.httpStatus, 200)
        XCTAssertEqual(reply.code, 200)
        XCTAssertNil(reply.errorCode)
        XCTAssertEqual(reply.message, "操作成功")
    }

    func testActivityCancelContract() async throws {
        XCTAssertEqual(try surface("api/club/event-ops/waitlist/cancel").method, "POST")
        let (request, reply) = try await send("api/club/event-ops/waitlist/cancel")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/club/event-ops/waitlist/cancel")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(try bodyKeys(request), ["activityId", "ticketId"])
        assertSucceeded(reply)
    }

    func testActivityJoinContract() async throws {
        XCTAssertEqual(try surface("api/club/event-ops/waitlist/join").method, "POST")
        let (request, reply) = try await send("api/club/event-ops/waitlist/join")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/club/event-ops/waitlist/join")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(try bodyKeys(request), ["activityId", "ticketId"])
        assertSucceeded(reply)
    }

    func testEventsContract() async throws {
        XCTAssertEqual(try surface("api/club/event-ops/series/list").method, "POST")
        let (request, reply) = try await send("api/club/event-ops/series/list")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/club/event-ops/series/list")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(try bodyKeys(request), ["clubId"])
        assertSucceeded(reply)
    }

    func testEventsCheckinContract() async throws {
        XCTAssertEqual(try surface("api/club/event-ops/attendance/correct").method, "POST")
        let (request, reply) = try await send("api/club/event-ops/attendance/correct")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/club/event-ops/attendance/correct")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(try bodyKeys(request), ["clubId", "activityId", "memberId", "arrived", "expectedVersion", "reason", "requestId"])
        assertSucceeded(reply)
    }

    func testEventsSaveContract() async throws {
        XCTAssertEqual(try surface("api/club/event-ops/series/create").method, "POST")
        let (request, reply) = try await send("api/club/event-ops/series/create")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/club/event-ops/series/create")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(try bodyKeys(request), ["clubId", "topicId", "recurrenceType", "startDate", "startTime", "occurrenceCount", "customDates", "capacity", "defaultLeadMemberId", "waitlistEnabled", "offerMinutes", "requestId"])
        assertSucceeded(reply)
    }

    func testLeadContract() async throws {
        XCTAssertEqual(try surface("api/club/lead").method, "GET")
        let (request, reply) = try await send("api/club/lead")
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/prod-api/api/club/lead")
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.url?.query, "activityId=2")
        assertSucceeded(reply)
    }

    func testNoticesContract() async throws {
        XCTAssertEqual(try surface("api/club/event-notification/audience-counts").method, "POST")
        let (request, reply) = try await send("api/club/event-notification/audience-counts")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/club/event-notification/audience-counts")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(try bodyKeys(request), ["clubId"])
        assertSucceeded(reply)
    }

    func testNoticesSendContract() async throws {
        XCTAssertEqual(try surface("api/club/event-notification/send").method, "POST")
        let (request, reply) = try await send("api/club/event-notification/send")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/club/event-notification/send")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(try bodyKeys(request), ["clubId", "audienceType", "title", "content", "requestId"])
        assertSucceeded(reply)
    }

    func testPostContract() async throws {
        XCTAssertEqual(try surface("api/club/post").method, "POST")
        let (request, reply) = try await send("api/club/post")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/club/post")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(try bodyKeys(request), ["clubId", "limit"])
        assertSucceeded(reply)
    }

    func testPostOperationContract() async throws {
        XCTAssertEqual(try surface("api/club/post/operation").method, "POST")
        let (request, reply) = try await send("api/club/post/operation")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/club/post/operation")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(try bodyKeys(request), ["operationKind"])
        assertSucceeded(reply)
    }

    func testPostOperationCommentContract() async throws {
        XCTAssertEqual(try surface("api/club/post/operation/comment").method, "POST")
        let (request, reply) = try await send("api/club/post/operation/comment")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/club/post/operation/comment")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(try bodyKeys(request), ["operationKind"])
        assertSucceeded(reply)
    }

    func testRolesContract() async throws {
        XCTAssertEqual(try surface("api/club/roles").method, "POST")
        let (request, reply) = try await send("api/club/roles")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/club/roles")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(try bodyKeys(request), ["clubId"])
        assertSucceeded(reply)
    }

    func testWorkbenchContract() async throws {
        XCTAssertEqual(try surface("api/club/workbench").method, "POST")
        let (request, reply) = try await send("api/club/workbench")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/club/workbench")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(try bodyKeys(request), ["clubId"])
        assertSucceeded(reply)
    }

    func testCoopContract() async throws {
        XCTAssertEqual(try surface("api/coop").method, "POST")
        let (request, reply) = try await send("api/coop")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/coop")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(try bodyKeys(request), [])
        assertSucceeded(reply)
    }

    func testSettlementsExportContractStaysBehindPayoutSwitch() async throws {
        XCTAssertEqual(try surface("api/club/settlements/export").method, "POST")
        let recorder = Recorder()
        let client = ClubGapClient(baseURL: base, transport: recorder)
        let withheld = await client.perform(try surface("api/club/settlements/export").call(), token: "k60-test-token", allowsPayout: false, allowsMerchantWrite: false)
        XCTAssertEqual(withheld, .withheld)
        XCTAssertTrue(recorder.requests.isEmpty)
        // Request shape only: the switch is opened in-test, never in a release composition.
        let (request, reply) = try await send("api/club/settlements/export", payout: true)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/club/settlements/export")
        XCTAssertEqual(try bodyKeys(request), ["clubId"])
        assertSucceeded(reply)
    }

    func testRefusalEnvelopeKeepsCodeAndErrorCode() async throws {
        let recorder = Recorder()
        recorder.reply = Data(#"{"code":403,"msg":"没有权限","errorCode":"CLUB_FORBIDDEN"}"#.utf8)
        let client = ClubGapClient(baseURL: base, transport: recorder)
        let reply = await client.perform(try surface("api/club/workbench").call(), token: "k60-test-token", allowsPayout: false, allowsMerchantWrite: false)
        XCTAssertTrue(reply.sent)
        XCTAssertFalse(reply.succeeded)
        XCTAssertEqual(reply.code, 403)
        XCTAssertEqual(reply.errorCode, "CLUB_FORBIDDEN")
        XCTAssertEqual(reply.message, "没有权限")
    }

    // MARK: Slice 3 (11-29 run 3): the remaining catalog rows

    private func assertPostContract(_ path: String, keys: Set<String>) async throws {
        let declared = try surface(path).method
        XCTAssertEqual(declared, "POST")
        let (request, reply) = try await send(path)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/" + path)
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "k60-test-token")
        let sent = try bodyKeys(request)
        XCTAssertEqual(sent, keys)
        assertSucceeded(reply)
    }

    func testEvidenceContract() async throws {
        try await assertPostContract("api/club-compensation/quality/evidence", keys: ["clubId", "topicId", "dimension", "evidenceHash"])
    }

    func testActivityDetailContract() async throws {
        try await assertPostContract("api/club/event-ops/occurrence/status", keys: ["clubId", "activityId"])
    }

    func testChannelsContract() async throws {
        try await assertPostContract("api/club/channels", keys: ["clubId"])
    }

    func testProxyEnrollContract() async throws {
        try await assertPostContract("api/club/events/proxy-enroll", keys: ["clubId", "activityId", "memberId"])
    }

    func testGroupCodeContract() async throws {
        try await assertPostContract("api/club/group-code", keys: ["activityId"])
    }

    func testGroupCodeSaveContract() async throws {
        try await assertPostContract("api/club/group-code/save", keys: ["activityId"])
    }

    // routes-remap-1219: apply-to-join goes to the served POST /api/club/join (ApiClubController.join, Club body).
    func testJoinRequestsApplyContract() async throws {
        try await assertPostContract("api/club/join", keys: ["id", "joinMessage"])
    }

    func testApplyBodyCarriesClubIDAndJoinMessageValues() async throws {
        let (request, _) = try await send("api/club/join")
        let body = try XCTUnwrap(request.httpBody)
        let object = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        XCTAssertEqual(object["id"] as? Int, 1)
        XCTAssertEqual(object["joinMessage"] as? String, "")
    }
}
