import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins (receipt `docs/release/receipts/k60-contracts-r3.md`, slice 17): club membership and role
/// recovery routes of MP `pages/club/detail/index` (leave), `pages/club/manage/index` (welcome note),
/// `pages/club/roles/index` (assign / revoke receipts) and the join-application recovery read. Drives the real
/// `ClubRoleAssignmentClient`, `ClubRoleRevocationClient`, `Adapt3ClubBackendClient` and `ClubActionService` through a
/// recording transport. Reads and request shape only; no approval, grant or switch changes.
@MainActor final class K60ClubMembershipContractTests: XCTestCase {
    private final class MembershipRecorder: HTTPTransport {
        var requests: [URLRequest] = []
        var reply = #"{"code":200,"msg":"ok","data":null}"#
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            return (Data(reply.utf8), 200)
        }
    }
    private let membershipBase = URL(string: "https://clubmember.example.test/")!
    private let membershipToken = "k60-club-membership-test-token"

    private func membershipBody(_ request: URLRequest) throws -> [String: Any] {
        let body = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
    }
    private func roleEndpoints(_ context: RuntimeDependencyContext, paths: Set<String>) throws -> OperationEndpointApproval {
        try OperationEndpointApproval(baseURL: context.baseURL, namespace: context.session.namespace, accountID: context.session.accountID, paths: paths)
    }
    private func nativeRequestID() -> String { "club-native-" + UUID().uuidString }

    // MARK: role receipts

    func testRolesAssignReceiptIsPostJSONWithOriginalIdentityAndDecodesAppliedAssignment() async throws {
        let context = try WorkshopOwnedTestData.context()
        let approval = try ClubRoleAssignmentApproval(endpoints: try roleEndpoints(context, paths: ClubRoleAssignmentRoute.paths), scopes: [ClubGovernanceScope(clubID: 81)], grants: [], reviewedPolicyVersion: "k60-role-assign-v1", reads: true)
        let requestID = nativeRequestID()
        let stored: [String: Any] = ["formatVersion": 1, "accountID": context.session.accountID, "clubID": 81, "targetMemberID": 704,
            "namespace": context.session.namespace, "realm": context.baseURL.absoluteString, "requestID": requestID, "roleCode": "CLUB_OPERATOR", "outcome": "UNKNOWN"]
        let entry = try JSONDecoder().decode(ClubRoleAssignmentEntry.self, from: JSONSerialization.data(withJSONObject: stored))
        let t = MembershipRecorder()
        t.reply = "{\"code\":200,\"msg\":\"ok\",\"data\":{\"clubId\":81,\"activityId\":null,\"targetMemberId\":704,\"requestId\":\"" + requestID + "\",\"roleCode\":\"CLUB_OPERATOR\",\"state\":\"APPLIED\",\"expiresAtEpochMs\":null,\"assignmentId\":301,\"version\":0,\"auditId\":9001,\"appliedAt\":1800000000000}}"
        let client = ClubRoleAssignmentClient(transport: t, current: { context }, approval: { _ in approval })
        let receipt = try await client.receipt(entry, context: context)
        XCTAssertEqual(t.requests.count, 1)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url, context.baseURL.appendingPathComponent("api/club/roles/assign-receipt"))
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try membershipBody(request)
        XCTAssertEqual(Set(body.keys), ["clubId", "targetMemberId", "requestId", "roleCode", "expiresAtEpochMs"])
        XCTAssertEqual(body["targetMemberId"] as? Int, 704)
        XCTAssertEqual(body["requestId"] as? String, requestID)
        XCTAssertTrue(body["expiresAtEpochMs"] is NSNull)
        XCTAssertEqual(receipt.state, "APPLIED")
        XCTAssertEqual(receipt.assignmentId, 301)
        XCTAssertEqual(receipt.version, 0)
        XCTAssertEqual(receipt.auditId, 9001)
        XCTAssertEqual(receipt.appliedAt, 1_800_000_000_000)
        XCTAssertNil(receipt.activityId)
    }

    func testRolesRevokeReceiptIsPostJSONWithAssignmentVersionAndReasonHashAndDecodesApplied() async throws {
        let context = try WorkshopOwnedTestData.context()
        let approval = try ClubRoleRevocationApproval(endpoints: try roleEndpoints(context, paths: ClubRoleRevocationRoute.paths), scopes: [ClubGovernanceScope(clubID: 81)], grants: [], reviewedPolicyVersion: "k60-role-revoke-v1", reads: true)
        let requestID = nativeRequestID()
        let reasonHash = ClubRoleRevocationRoute.digest(ClubGovernanceFormDraft.revokeRoleReason)
        let stored: [String: Any] = ["formatVersion": 1, "accountID": context.session.accountID, "clubID": 81, "assignmentID": 301, "targetMemberID": 704, "assignmentVersion": 1,
            "namespace": context.session.namespace, "realm": context.baseURL.absoluteString, "requestID": requestID, "roleCode": "CLUB_OPERATOR", "reasonSHA256": reasonHash, "outcome": "UNKNOWN"]
        let entry = try JSONDecoder().decode(ClubRoleRevocationEntry.self, from: JSONSerialization.data(withJSONObject: stored))
        let t = MembershipRecorder()
        t.reply = "{\"code\":200,\"msg\":\"ok\",\"data\":{\"clubId\":81,\"activityId\":null,\"assignmentId\":301,\"targetMemberId\":704,\"version\":1,\"requestId\":\"" + requestID + "\",\"roleCode\":\"CLUB_OPERATOR\",\"reasonSHA256\":\"" + reasonHash + "\",\"state\":\"APPLIED\",\"auditId\":9002,\"appliedAt\":1800000000500}}"
        let client = ClubRoleRevocationClient(transport: t, current: { context }, approval: { _ in approval })
        let receipt = try await client.receipt(entry, context: context)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url, context.baseURL.appendingPathComponent("api/club/roles/revoke-receipt"))
        let body = try membershipBody(request)
        XCTAssertEqual(Set(body.keys), ["clubId", "assignmentId", "targetMemberId", "version", "requestId", "roleCode", "reasonSHA256"])
        XCTAssertEqual(body["assignmentId"] as? Int, 301)
        XCTAssertEqual(body["version"] as? Int, 1)
        XCTAssertEqual(body["reasonSHA256"] as? String, reasonHash)
        XCTAssertNil(body["reason"])
        XCTAssertEqual(receipt.state, "APPLIED")
        XCTAssertEqual(receipt.auditId, 9002)
        XCTAssertEqual(receipt.appliedAt, 1_800_000_000_500)
        XCTAssertEqual(receipt.version, 1)
    }

    // MARK: leave, welcome note

    func testClubQuitIsPostJSONWithIDAndDecodesLeftAndNotMember() async throws {
        let t = MembershipRecorder()
        t.reply = #"{"code":200,"msg":"已退出","data":null}"#
        let client = try Adapt3ClubBackendClient(baseURL: membershipBase, token: membershipToken, transport: t)
        let left = try await client.leave(clubID: 81)
        XCTAssertEqual(left, .applied(.left, message: "已退出"))
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/club/quit")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), membershipToken)
        XCTAssertEqual(request.httpBody, Data(#"{"id":81}"#.utf8))
        t.reply = #"{"code":200,"msg":"未加入","data":null}"#
        let notMember = try await client.leave(clubID: 81)
        XCTAssertEqual(notMember, .applied(.notMember, message: "未加入"))
        t.reply = #"{"code":500,"msg":"群主不能退出俱乐部","data":null}"#
        let owner = try await client.leave(clubID: 81)
        XCTAssertEqual(owner, .rejected(code: 500, message: "群主不能退出俱乐部"))
    }

    func testOpenSettingsWelcomeNoteIsPostJSONWithTrimmedNoteAndRequiresMatchingReadBack() async throws {
        let t = MembershipRecorder()
        t.reply = #"{"code":200,"msg":"ok","data":{"id":81,"welcomeNote":"Welcome to Riverside Runners"}}"#
        let client = try Adapt3ClubBackendClient(baseURL: membershipBase, token: membershipToken, transport: t)
        let saved = try await client.saveWelcomeNote(clubID: 81, note: "  Welcome to Riverside Runners \n")
        XCTAssertEqual(saved, .applied("Welcome to Riverside Runners", message: "ok"))
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/club/open-settings/welcome-note")
        let body = try membershipBody(request)
        XCTAssertEqual(Set(body.keys), ["id", "welcomeNote"])
        XCTAssertEqual(body["id"] as? Int, 81)
        XCTAssertEqual(body["welcomeNote"] as? String, "Welcome to Riverside Runners")
        t.reply = #"{"code":200,"msg":"ok","data":{"id":81,"welcomeNote":"An older note"}}"#
        let mismatch = try await client.saveWelcomeNote(clubID: 81, note: "Welcome to Riverside Runners")
        XCTAssertEqual(mismatch, .unknown)
    }

    // MARK: admission receipt

    func testAdmissionReceiptIsPostJSONWithOriginalRequestAndDecodesMembershipState() async throws {
        let t = MembershipRecorder()
        let pending = ClubOrdinaryAdmissionPending(accountID: 701, clubID: 81, requestID: UUID(), action: .apply, hasOriginalReceipt: true, message: "Weekend runner, 10k pace")
        let requestID = pending.requestID.uuidString.lowercased()
        t.reply = "{\"code\":200,\"msg\":\"ok\",\"data\":{\"actorMemberId\":701,\"clubId\":81,\"requestId\":\"" + requestID + "\",\"action\":\"apply\",\"state\":\"APPLIED\",\"membershipState\":\"pending\",\"payloadSHA256\":\"" + pending.payloadSHA256 + "\"}}"
        let service = ClubActionService(configuration: try APIConfiguration(baseURL: membershipBase), transport: t)
        let fact = try await service.recover(pending, token: membershipToken)
        XCTAssertEqual(t.requests.count, 1)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/club/admission/receipt")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), membershipToken)
        let body = try membershipBody(request)
        XCTAssertEqual(Set(body.keys), ["clubId", "requestId", "action", "payloadSHA256"])
        XCTAssertEqual(body["requestId"] as? String, requestID)
        XCTAssertEqual(body["action"] as? String, "apply")
        XCTAssertNil(body["message"])
        XCTAssertEqual(fact.state, "APPLIED")
        XCTAssertEqual(fact.membershipState, "pending")
        XCTAssertEqual(fact.action, .apply)
        XCTAssertEqual(fact.actorMemberId, 701)
    }

    func testAdmissionReceiptWithoutOriginalReceiptSupportSendsNothing() async throws {
        let t = MembershipRecorder()
        let pending = ClubOrdinaryAdmissionPending(accountID: 701, clubID: 81, requestID: UUID(), action: .join, hasOriginalReceipt: false, message: "")
        let service = ClubActionService(configuration: try APIConfiguration(baseURL: membershipBase), transport: t)
        do {
            _ = try await service.recover(pending, token: membershipToken)
            XCTFail("A pending row without an original receipt must not be queried")
        } catch {
            XCTAssertEqual(error as? APIError, .notConfigured)
        }
        XCTAssertTrue(t.requests.isEmpty)
    }
}
