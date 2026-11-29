import XCTest
@testable import QuestifyCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// K60-B slice 18: `/api/v1/community` governance routes driven through the real
/// `SquareGovernanceService` + `SquareGovernanceCoordinator` over a recording plain HTTP transport.
/// MP `subpackageMember/appeal-mine`, `report-detail` and the post-governance notices read the same fields.
private final class K60CommunityGovernanceWire: HTTPTransport {
    var requests: [URLRequest] = []
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        if request.httpMethod != "GET" {
            return (Data(#"{"code":200,"msg":"ok","data":null}"#.utf8), 200)
        }
        let json: String
        switch request.url?.path {
        case "/api/v1/community/me/enforcements":
            json = #"{"code":200,"data":{"items":[{"id":91,"enforcement_type":"CONTENT_LIMITED","rule_code":"SPAM_LINK","status":"ACTIVE","appeal_status":null},{"id":88,"enforcement_type":"COMMENT_REMOVED","rule_code":"HARASSMENT","status":"ACTIVE","appeal_status":"PENDING"}]}}"#
        case "/api/v1/community/notifications":
            json = #"{"code":200,"data":{"items":[{"id":81,"post_id":71,"read_at":null,"payload_json":"{\"action\":\"REPORT_STAGE_RESOLVED\",\"publicNote\":\"已处理，内容已限制展示\"}"},{"id":80,"post_id":70,"read_at":"2026-11-28T09:00:00Z","payload_json":{"action":"APPEAL_SUBMITTED","publicNote":"hidden"}}]}}"#
        case "/api/v1/community/notification-preferences":
            json = #"{"code":200,"data":{"interactionEnabled":true,"mentionEnabled":false,"socialEnabled":true}}"#
        default:
            throw SquareGovernanceFailure.invalid
        }
        return (Data(json.utf8), 200)
    }
}

@MainActor final class K60CommunityGovernanceContractTests: XCTestCase {
    private let k60GovernanceBase = URL(string: "https://8120.example.test")!

    private func k60GovernanceService(_ wire: K60CommunityGovernanceWire, grant: Set<SquareGovernanceCapability> = []) -> SquareGovernanceService {
        SquareGovernanceService(dormantBaseURL: k60GovernanceBase, transport: wire, readsEnabled: true,
                                grant: grant.isEmpty ? .disabled : .reviewedInjection(grant))
    }

    private func k60GovernanceBody(_ request: URLRequest?) throws -> [String: Any] {
        let data = try XCTUnwrap(request?.httpBody)
        return try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    private func k60GovernanceQuery(_ request: URLRequest?) -> [URLQueryItem] {
        guard let url = request?.url else { return [] }
        return URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
    }

    private func k60GovernanceConfirm(_ action: SquareGovernanceAction, grant: SquareGovernanceCapability,
                                      access: SquareGovernanceSyntheticAccess) async throws -> URLRequest {
        let wire = K60CommunityGovernanceWire()
        let coordinator = SquareGovernanceCoordinator(service: k60GovernanceService(wire, grant: [grant]), journal: .ephemeral())
        let snapshot = try await coordinator.load(access: access)
        let review = try coordinator.prepare(action, snapshot: snapshot, access: access)
        let receipt = try await coordinator.confirm(review, access: access)
        XCTAssertEqual(receipt, .acknowledgedNeedsRefresh)
        let writes = wire.requests.filter { $0.httpMethod != "GET" }
        XCTAssertEqual(writes.count, 1)
        let write = try XCTUnwrap(writes.first)
        XCTAssertEqual(write.value(forHTTPHeaderField: "Authorization"), "synthetic-only-token")
        XCTAssertEqual(write.value(forHTTPHeaderField: "Content-Type"), "application/json")
        return write
    }

    func testEnforcementsIsGetWithLimitThirtyAndCursorAndDecodesTypeRuleStatusAppeal() async throws {
        let wire = K60CommunityGovernanceWire()
        let service = k60GovernanceService(wire)
        let rows = try await service.enforcements(cursor: 88, token: "synthetic-only-token", check: {})
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/v1/community/me/enforcements")
        XCTAssertEqual(k60GovernanceQuery(request), [URLQueryItem(name: "limit", value: "30"), URLQueryItem(name: "cursor", value: "88")])
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(rows.map(\.id), [91, 88])
        XCTAssertEqual(rows.first?.type, "CONTENT_LIMITED")
        XCTAssertEqual(rows.first?.rule, "SPAM_LINK")
        XCTAssertEqual(rows.first?.status, "ACTIVE")
        XCTAssertNil(rows.first?.appealStatus)
        XCTAssertEqual(rows.first?.canRequestReview, true)
        XCTAssertEqual(rows.last?.appealStatus, "PENDING")
        XCTAssertEqual(rows.last?.canRequestReview, false)
    }

    func testNotificationsIsGetWithLimitFiftyAndDecodesUnreadPostActionAndPublicNote() async throws {
        let wire = K60CommunityGovernanceWire()
        let rows = try await k60GovernanceService(wire).notifications(token: "synthetic-only-token", check: {})
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/v1/community/notifications")
        XCTAssertEqual(k60GovernanceQuery(request), [URLQueryItem(name: "limit", value: "50")])
        XCTAssertEqual(rows.count, 2)
        XCTAssertEqual(rows.first?.postID, 71)
        XCTAssertEqual(rows.first?.unread, true)
        XCTAssertEqual(rows.first?.action, "REPORT_STAGE_RESOLVED")
        XCTAssertEqual(rows.first?.publicNote, "已处理，内容已限制展示")
        XCTAssertEqual(rows.last?.unread, false)
        XCTAssertEqual(rows.last?.action, "APPEAL_SUBMITTED")
        XCTAssertNil(rows.last?.publicNote, "a public note is shown only for REPORT_STAGE_* notices")
    }

    func testNotificationPreferencesIsGetThenPatchWithOnlyChangedSwitch() async throws {
        let wire = K60CommunityGovernanceWire()
        let preferences = try await k60GovernanceService(wire).preferences(token: "synthetic-only-token", check: {})
        let read = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(read.httpMethod, "GET")
        XCTAssertEqual(read.url?.path, "/api/v1/community/notification-preferences")
        XCTAssertTrue(k60GovernanceQuery(read).isEmpty)
        XCTAssertEqual(preferences["interactionEnabled"].bool, true)
        XCTAssertEqual(preferences["mentionEnabled"].bool, false)
        XCTAssertEqual(preferences["socialEnabled"].bool, true)

        let write = try await k60GovernanceConfirm(.preferences([.mentionEnabled: true]), grant: .preferences, access: SquareGovernanceSyntheticAccess())
        XCTAssertEqual(write.httpMethod, "PATCH")
        XCTAssertEqual(write.url?.path, "/api/v1/community/notification-preferences")
        let body = try k60GovernanceBody(write)
        XCTAssertEqual(Set(body.keys), ["mentionEnabled"])
        XCTAssertEqual(body["mentionEnabled"] as? Bool, true)
    }

    func testAppealIsPostWithEnforcementTrimmedReasonEmptyEvidenceAndRequestID() async throws {
        let write = try await k60GovernanceConfirm(.appeal(enforcementID: 91, reason: "  链接是俱乐部活动报名页  "), grant: .appeal, access: SquareGovernanceSyntheticAccess())
        XCTAssertEqual(write.httpMethod, "POST")
        XCTAssertEqual(write.url?.path, "/api/v1/community/appeals")
        let body = try k60GovernanceBody(write)
        XCTAssertEqual(Set(body.keys), ["enforcementId", "reason", "evidenceAssetIds", "requestId"])
        XCTAssertEqual(body["enforcementId"] as? Int, 91)
        XCTAssertEqual(body["reason"] as? String, "链接是俱乐部活动报名页")
        XCTAssertEqual((body["evidenceAssetIds"] as? [Any])?.count, 0)
        XCTAssertEqual((body["requestId"] as? String)?.hasPrefix("appeal-"), true)
    }

    func testNotificationReadIsPostOnNotificationIDWithRequestIDOnly() async throws {
        let write = try await k60GovernanceConfirm(.markRead(notificationID: 81), grant: .markRead, access: SquareGovernanceSyntheticAccess())
        XCTAssertEqual(write.httpMethod, "POST")
        XCTAssertEqual(write.url?.path, "/api/v1/community/notifications/81/read")
        let body = try k60GovernanceBody(write)
        XCTAssertEqual(Set(body.keys), ["requestId"])
        XCTAssertEqual((body["requestId"] as? String)?.hasPrefix("notification-read-"), true)
    }

    func testCommentApproveIsPostWithExpectedVersionAndRequestID() async throws {
        let write = try await k60GovernanceConfirm(.approveComment(postID: 71, commentID: 61), grant: .approveComment, access: SquareGovernanceSyntheticAccess())
        XCTAssertEqual(write.httpMethod, "POST")
        XCTAssertEqual(write.url?.path, "/api/v1/community/posts/71/comments/61/approve")
        let body = try k60GovernanceBody(write)
        XCTAssertEqual(Set(body.keys), ["expectedVersion", "requestId"])
        XCTAssertEqual(body["expectedVersion"] as? Int, 3)
        XCTAssertEqual((body["requestId"] as? String)?.hasPrefix("comment-approve-"), true)
    }

    func testVersionedOwnCommentDeleteIsDeleteWithExpectedVersionAndRequestID() async throws {
        let access = SquareGovernanceSyntheticAccess()
        access.comments = [
            SquareGovernanceComment(id: 63, postID: 71, postAuthorID: 22,
                                    raw: .object(["author_id": .integer(11), "version": .integer(4), "author_approval_state": .string("VISIBLE"), "lifecycle": .string("PUBLISHED")]),
                                    generation: .communityV1)
        ]
        let write = try await k60GovernanceConfirm(.deleteOwnComment(commentID: 63), grant: .deleteOwnComment, access: access)
        XCTAssertEqual(write.httpMethod, "DELETE")
        XCTAssertEqual(write.url?.path, "/api/v1/community/posts/71/comments/63")
        let body = try k60GovernanceBody(write)
        XCTAssertEqual(Set(body.keys), ["expectedVersion", "requestId"])
        XCTAssertEqual(body["expectedVersion"] as? Int, 4)
        XCTAssertNotNil(body["requestId"] as? String)
    }
}
