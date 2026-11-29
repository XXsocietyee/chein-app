import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the post-game reads (`api/play/player-journey/*`) and the ticket seat
/// routes (`api/play/seat-invitations*`) (receipt `docs/release/receipts/k60-contracts-d-r3.md`, slice 19).
/// Each test drives the real `JourneyLoopSource` (or `PWaveReader` for the seat list) through a recording
/// transport and pins the HTTP method, the query/body parameter names and the fields the seats, report and
/// memory pages read from a realistic fixture. Seat writes are not money writes; no switch is changed.
final class K60SeatInvitationContractTests: XCTestCase {
    private final class SeatRecorder: HTTPTransport, @unchecked Sendable {
        var requests: [URLRequest] = []
        var reply = Data()
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, 200) }
    }

    private let seatBase = URL(string: "https://journey.test/")!

    private func seatSource(_ t: SeatRecorder) throws -> JourneyLoopSource {
        try JourneyLoopSource(configuration: try APIConfiguration(baseURL: seatBase), transport: t,
                              store: JourneyMemoryRequestStore(), endpointClass: .nonProduction,
                              nowMillis: { 1_764_400_000_000 }, entropy: { "k60seats" })
    }

    private func seatEnvelope(_ data: String) -> Data {
        Data(("{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}").utf8)
    }

    private func seatQuery(_ request: URLRequest) -> [String: String] {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [:] }
        var fields: [String: String] = [:]
        for item in parts.queryItems ?? [] { fields[item.name] = item.value ?? "" }
        return fields
    }

    private func seatJSON(_ data: Data?) -> [String: Any] {
        guard let data, let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return [:] }
        return object
    }

    // MARK: GET /api/play/player-journey/report

    func testReportIsGetWithRunScopeAndDecodesScoreRankAndNodes() async throws {
        let t = SeatRecorder()
        t.reply = seatEnvelope(#"{"scopeKind":"RUN","runId":9001,"topicId":12,"activityId":55,"runState":"COMPLETED","completionKind":"LEGITIMATE_COMPLETION","completedAt":1764403600000,"startedAt":1764398200000,"completedNodes":6,"totalNodes":6,"score":{"state":"SCORED","score":880,"penalties":20},"rank":{"qualified":true,"rank":3,"score":880},"nodes":[{"nodeId":41,"name":"Stone bridge","scored":true,"score":150,"photoUrl":"https://cdn.test/bridge.jpg"},{"nodeId":42,"name":"Old gate","completionMode":"REVEALED","scored":false}],"runStartMode":"TEAM","rewardsState":"AVAILABLE","rewards":{"items":[{"name":"Postcard"},{"name":"Stamp"}]}}"#)
        let envelope = try await seatSource(t).report(activityID: "55", topicID: "12", runID: "9001", token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/play/player-journey/report")
        XCTAssertEqual(seatQuery(request), ["activityId": "55", "topicId": "12", "runId": "9001"])
        XCTAssertNil(request.httpBody)
        XCTAssertTrue(envelope.ok)
        let report = try XCTUnwrap(PostGameRunReport.decode(envelope.dataJSON))
        XCTAssertEqual(report.runID, "9001")
        XCTAssertEqual(report.topicID, "12")
        XCTAssertEqual(report.activityID, "55")
        XCTAssertFalse(report.legacyScope)
        XCTAssertEqual(report.completion, .legitimate)
        XCTAssertTrue(report.win)
        XCTAssertEqual(report.completedNodes, 6)
        XCTAssertEqual(report.totalNodes, 6)
        XCTAssertEqual(report.elapsedSeconds, 5400)
        XCTAssertEqual(report.score, 880)
        XCTAssertEqual(report.penalties, 20)
        XCTAssertEqual(report.rank, 3)
        XCTAssertEqual(report.rankScore, 880)
        XCTAssertEqual(report.nodes.map(\.id), ["41", "42"])
        XCTAssertEqual(report.nodes.first?.score, 150)
        XCTAssertEqual(report.nodes.first?.photoURL, "https://cdn.test/bridge.jpg")
        XCTAssertEqual(report.assistedCount, 1)
        XCTAssertEqual(report.backpackItems, 2)
    }

    // MARK: GET /api/play/player-journey/memory

    func testMemoryIsGetWithTopicOnlyAndDecodesMomentsAndCompanions() async throws {
        let t = SeatRecorder()
        t.reply = seatEnvelope(#"{"runId":9001,"moments":[{"nodeId":41,"name":"Stone bridge","fragmentText":"The water was green.","picUrl":"https://cdn.test/m1.jpg","checkinTime":1764399000000},{"nodeId":42,"name":"Old gate","fragmentText":"Someone carved a lantern here.","picUrl":null,"checkinTime":1764401000000}],"participantCount":3,"photoShareCapability":"AVAILABLE","photoShareReason":null}"#)
        let envelope = try await seatSource(t).memory(topicID: "12", token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/play/player-journey/memory")
        XCTAssertEqual(seatQuery(request), ["topicId": "12"])
        let memory = try XCTUnwrap(PostGameRunMemory.decode(envelope.dataJSON))
        XCTAssertEqual(memory.runID, "9001")
        XCTAssertEqual(memory.moments.map(\.id), ["41", "42"])
        XCTAssertEqual(memory.moments.first?.text, "The water was green.")
        XCTAssertEqual(memory.moments.first?.pictureURL?.absoluteString, "https://cdn.test/m1.jpg")
        XCTAssertNil(memory.moments.last?.pictureURL)
        XCTAssertEqual(memory.companions, 3)
        XCTAssertTrue(memory.peerPhotosAvailable)
        XCTAssertTrue(memory.hasPhotos)
    }

    // MARK: GET /api/play/player-journey/choices

    func testChoicesIsGetWithActivityAndTopicAndKeepsTeamCapacity() async throws {
        let t = SeatRecorder()
        t.reply = seatEnvelope(#"{"configState":"PUBLISHED","choices":[{"mode":"SOLO","label":"Play alone"},{"mode":"TEAM","label":"Play as a team","teamCapacity":{"teamId":7001,"max":4,"joined":2}}]}"#)
        let envelope = try await seatSource(t).choices(activityID: "55", topicID: "12", token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/play/player-journey/choices")
        XCTAssertEqual(seatQuery(request), ["activityId": "55", "topicId": "12"])
        XCTAssertEqual(JourneyRankBoardContract.teamID(choicesJSON: envelope.dataJSON), "7001")
        let object = seatJSON(envelope.dataJSON)
        XCTAssertEqual(object["configState"] as? String, "PUBLISHED")
        XCTAssertEqual((object["choices"] as? [Any])?.count, 2)
    }

    // MARK: GET /api/play/player-journey/seats

    func testSeatsIsGetWithRegistrationIDAndKeepsSeatRowsAndTransferFlags() async throws {
        let t = SeatRecorder()
        t.reply = seatEnvelope(#"{"registrationId":3001,"topicId":12,"ownerType":2,"ownerId":55,"freeSeats":1,"buyerIsCaller":true,"readOnly":false,"seatCancelSupported":true,"seatPhoneTransferSupported":true,"seats":[{"seatNo":1,"state":"CLAIMED","name":"Me"},{"seatNo":2,"state":"INVITED","invitationId":4401,"channel":"PHONE","name":"Lin","maskedPhone":"138****0000","expiresAt":"2026-11-30 20:00:00"},{"seatNo":3,"state":"AVAILABLE"}]}"#)
        let envelope = try await seatSource(t).seats(registrationID: "3001", token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/play/player-journey/seats")
        XCTAssertEqual(seatQuery(request), ["registrationId": "3001"])
        XCTAssertEqual(JourneySeatsSessionGate.phase(hasValidSession: true, envelope: envelope), .ready)
        let object = seatJSON(envelope.dataJSON)
        XCTAssertEqual(object["freeSeats"] as? Int, 1)
        XCTAssertEqual(object["buyerIsCaller"] as? Bool, true)
        XCTAssertEqual(object["seatPhoneTransferSupported"] as? Bool, true)
        let seats = object["seats"] as? [[String: Any]] ?? []
        XCTAssertEqual(seats.compactMap { $0["seatNo"] as? Int }, [1, 2, 3])
        XCTAssertEqual(seats.compactMap { $0["state"] as? String }, ["CLAIMED", "INVITED", "AVAILABLE"])
        XCTAssertEqual(seats[1]["invitationId"] as? Int, 4401)
        XCTAssertEqual(JourneySeatPhoneTransfer.who(channel: seats[1]["channel"] as? String, state: seats[1]["state"] as? String,
                                                    name: seats[1]["name"] as? String, maskedPhone: seats[1]["maskedPhone"] as? String),
                       "Lin 138****0000")
        XCTAssertTrue(JourneySeatPhoneTransfer.canTransfer(state: "AVAILABLE", seatNo: 3, phoneTransferSupported: true, buyerIsCaller: true, readOnly: false))
    }

    // MARK: GET /api/play/seat-invitations (PWave seat list)

    func testSeatInvitationListIsGetWithRegistrationIDAndDecodesSeatRows() async throws {
        let t = SeatRecorder()
        t.reply = seatEnvelope(#"[{"invitationId":4401,"state":"INVITED","expiresAt":"2026-11-30T12:00:00Z","originalPaid":false},{"invitationId":4402,"state":"CLAIMED","expiresAt":"UNKNOWN","originalPaid":true}]"#)
        let reader = try PWaveReader(configuration: try APIConfiguration(baseURL: seatBase), transport: t, endpointClass: .nonProduction,
                                     capabilities: PWaveCapability(granted: [.ticketSeats], supportedServerCapabilities: []))
        let scope = try PWaveSessionScope(accountID: 23, epoch: 1, namespace: "cn")
        let presentation = try await reader.seatInvitations(registrationID: "3001", token: "test-token", scope: scope, currentScope: { scope })
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/play/seat-invitations")
        XCTAssertEqual(seatQuery(request), ["registrationId": "3001"])
        guard case .ready(let list)? = presentation.phase else { return XCTFail("expected seat rows") }
        XCTAssertEqual(list.rows.map(\.expiresAt), ["2026-11-30T12:00:00Z", "UNKNOWN"])
        XCTAssertEqual(list.rows.map(\.originalPaid), [false, true])
        XCTAssertEqual(list.rows.map(\.expiresAtIsUnknown), [false, true])
        XCTAssertFalse(list.playAdmissionSatisfied)
        XCTAssertFalse(list.writesAvailable)
    }

    // MARK: GET /api/play/seat-invitations/{invitationId}

    func testSeatInvitationDetailIsGetOnInvitationPathWithoutQuery() async throws {
        let t = SeatRecorder()
        t.reply = seatEnvelope(#"{"invitationId":4401,"registrationId":3001,"seatNo":2,"state":"INVITED","topicId":12,"topicName":"Old Town Walk","inviterName":"Chen","expiresAt":"2026-11-30 20:00:00"}"#)
        let envelope = try await seatSource(t).seatInvitation(id: "4401", token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/play/seat-invitations/4401")
        XCTAssertNil(request.url?.query)
        let object = seatJSON(envelope.dataJSON)
        XCTAssertEqual(object["state"] as? String, "INVITED")
        XCTAssertEqual(object["seatNo"] as? Int, 2)
        XCTAssertEqual(object["topicName"] as? String, "Old Town Walk")
        XCTAssertEqual(object["inviterName"] as? String, "Chen")
    }

    // MARK: POST /api/play/seat-invitations/invite

    func testSeatInviteIsJSONPostWithRegistrationAndRequestIDAndKeepsHold() async throws {
        let t = SeatRecorder()
        t.reply = seatEnvelope(#"{"invitationId":4403,"token":"seat-share-credential","seatNo":3,"expiresAt":"2026-11-30 20:00:00"}"#)
        let envelope = try await seatSource(t).seatInvite(registrationID: "3001", token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/play/seat-invitations/invite")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = seatJSON(request.httpBody)
        XCTAssertEqual(Set(body.keys), ["registrationId", "requestId"])
        XCTAssertEqual(body["registrationId"] as? String, "3001")
        let requestID = try XCTUnwrap(body["requestId"] as? String)
        XCTAssertTrue(requestID.hasPrefix("seatinv-"))
        XCTAssertTrue(requestID.hasSuffix("-k60seats"))
        let object = seatJSON(envelope.dataJSON)
        let hold = JourneyHeldSeatInviteRule.hold(invitationID: (object["invitationId"] as? Int).map(String.init), token: object["token"] as? String)
        XCTAssertEqual(hold, JourneyHeldSeatInvite(invitationID: "4403", token: "seat-share-credential"))
    }

    // MARK: POST /api/play/seat-invitations/claim

    func testSeatClaimIsJSONPostWithTokenAndRequestID() async throws {
        let t = SeatRecorder()
        t.reply = seatEnvelope(#"{"invitationId":4403,"state":"CLAIMED","registrationId":3001,"topicId":12,"seatNo":3}"#)
        let envelope = try await seatSource(t).seatClaim(token: "seat-share-credential", sessionToken: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/play/seat-invitations/claim")
        let body = seatJSON(request.httpBody)
        XCTAssertEqual(Set(body.keys), ["token", "requestId"])
        XCTAssertEqual(body["token"] as? String, "seat-share-credential")
        XCTAssertEqual((body["requestId"] as? String)?.hasPrefix("seat-"), true)
        let object = seatJSON(envelope.dataJSON)
        XCTAssertEqual(object["state"] as? String, "CLAIMED")
        XCTAssertEqual(object["topicId"] as? Int, 12)
    }

    // MARK: POST /api/play/seat-invitations/{invitationId}/cancel

    func testSeatCancelIsJSONPostOnInvitationPathWithRequestIDOnly() async throws {
        let t = SeatRecorder()
        t.reply = seatEnvelope(#"{"invitationId":4403,"state":"CANCELLED"}"#)
        let envelope = try await seatSource(t).seatCancel(invitationID: "4403", token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/play/seat-invitations/4403/cancel")
        let body = seatJSON(request.httpBody)
        XCTAssertEqual(Set(body.keys), ["requestId"])
        XCTAssertEqual((body["requestId"] as? String)?.hasPrefix("seatcxl-"), true)
        XCTAssertEqual(seatJSON(envelope.dataJSON)["state"] as? String, "CANCELLED")
    }

    // MARK: POST /api/play/seat-invitations/transfer-phone

    func testSeatTransferPhoneIsJSONPostWithNumericIDsNameNormalizedPhoneAndRequestID() async throws {
        let t = SeatRecorder()
        t.reply = seatEnvelope(#"{"invitationId":4404,"seatNo":3,"state":"INVITED","channel":"PHONE","maskedPhone":"139****8888"}"#)
        let envelope = try await seatSource(t).seatTransferPhone(registrationID: "3001", seatNo: 3, name: "  Lin  ", phone: "+86 139-1234-8888", token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/play/seat-invitations/transfer-phone")
        let body = seatJSON(request.httpBody)
        XCTAssertEqual(Set(body.keys), ["registrationId", "seatNo", "name", "phone", "requestId"])
        XCTAssertEqual(body["registrationId"] as? Int, 3001)
        XCTAssertEqual(body["seatNo"] as? Int, 3)
        XCTAssertEqual(body["name"] as? String, "Lin")
        XCTAssertEqual(body["phone"] as? String, "13912348888")
        XCTAssertEqual((body["requestId"] as? String)?.hasPrefix("seatphone-"), true)
        let object = seatJSON(envelope.dataJSON)
        XCTAssertEqual(object["channel"] as? String, "PHONE")
        XCTAssertEqual(object["maskedPhone"] as? String, "139****8888")
    }

    // MARK: POST /api/play/seat-invitations/claim-phone/{token}

    func testSeatClaimPhoneIsJSONPostWithEmptyObjectOnTokenPath() async throws {
        let t = SeatRecorder()
        t.reply = seatEnvelope(#"{"invitationId":4404,"state":"CLAIMED","registrationId":3001,"topicId":12}"#)
        let envelope = try await seatSource(t).seatClaimPhone(token: "phone-claim-credential", sessionToken: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/play/seat-invitations/claim-phone/phone-claim-credential")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(seatJSON(request.httpBody).count, 0)
        XCTAssertEqual(String(data: request.httpBody ?? Data(), encoding: .utf8), "{}")
        XCTAssertEqual(seatJSON(envelope.dataJSON)["state"] as? String, "CLAIMED")
    }

    // MARK: GET /api/play/seat-invitations/mine

    func testSeatMineIsGetWithoutQueryAndKeepsPendingPhoneInvites() async throws {
        let t = SeatRecorder()
        t.reply = seatEnvelope(#"{"invitations":[{"invitationId":4404,"token":"phone-claim-credential","topicId":12,"topicName":"Old Town Walk","inviterName":"Chen","seatNo":3,"state":"INVITED"}]}"#)
        let envelope = try await seatSource(t).seatMine(token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/play/seat-invitations/mine")
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        let rows = seatJSON(envelope.dataJSON)["invitations"] as? [[String: Any]] ?? []
        XCTAssertEqual(rows.count, 1)
        XCTAssertEqual(rows.first?["token"] as? String, "phone-claim-credential")
        XCTAssertEqual(rows.first?["topicName"] as? String, "Old Town Walk")
        XCTAssertEqual(rows.first?["state"] as? String, "INVITED")
    }
}
