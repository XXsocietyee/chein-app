import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins (receipt `docs/release/receipts/k60-contracts-r3.md`, slice 15): the club governance,
/// roles and join-request routes of MP `pages/club/governance/index`, `pages/club/roles/index`,
/// `pages/club/join-requests/index` and the club detail leaderboard / recruit / dissolve reads. Drives the real
/// `ClubGovernanceService` (reads, and `dispatch` through an offline transport) and `ClubManagementService`
/// through a recording transport. Dissolve is request shape only; no release switch or grant changes.
@MainActor final class K60ClubGovernanceContractTests: XCTestCase {
    private final class GovernanceRecorder: ClubGovernanceOfflineTransport {
        var requests: [URLRequest] = []
        var replies: [String: String] = [:]
        var fallback = #"{"code":200,"msg":"ok","data":null}"#
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            let path = request.url?.path ?? ""
            return (Data((replies[path] ?? fallback).utf8), 200)
        }
    }
    private let governanceBase = URL(string: "https://clubgov.example.test/")!
    private let governanceToken = "k60-club-governance-test-token"
    // An owner holds every permission (ClubPermissionPolicy.java:16); recruit/overview needs ACTIVITY_READ
    // (chengyin ClubChapterRecruitServiceImpl.java:65), so the owner reply carries club:activity:read.
    private let ownerAccess = #"{"code":200,"msg":"ok","data":{"active":true,"club":{"id":81,"name":"Riverside Runners"},"roleCodes":["CLUB_OWNER"],"permissions":["club:member:manage","club:content:manage","club:notify:send","club:activity:read"],"canManageRoles":true,"eventAccesses":[]}}"#

    private func envelope(_ data: String) -> String { "{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}" }
    private func readService(_ t: GovernanceRecorder) throws -> ClubGovernanceService {
        ClubGovernanceService(configuration: try APIConfiguration(baseURL: governanceBase), transport: t)
    }
    private func writeService(_ t: GovernanceRecorder) throws -> ClubGovernanceService {
        ClubGovernanceService(offlineConfiguration: try APIConfiguration(baseURL: governanceBase), offlineTransport: t, risks: [.administrative, .identity, .financial, .provider])
    }
    private func governanceSession() throws -> ClubGovernanceSession {
        try ClubGovernanceSession(accountID: 701, epoch: 1, token: governanceToken)
    }
    private func jsonFields(_ request: URLRequest) throws -> [String: ClubGovernanceValue] {
        let body = try XCTUnwrap(request.httpBody)
        return try JSONDecoder().decode([String: ClubGovernanceValue].self, from: body)
    }
    private func assertJSONPost(_ request: URLRequest, path: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(request.httpMethod, "POST", file: file, line: line)
        XCTAssertEqual(request.url?.path, path, file: file, line: line)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json", file: file, line: line)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), governanceToken, file: file, line: line)
    }
    private func read(_ operation: ClubGovernanceRead, scope: ClubGovernanceScope, options: [String: ClubGovernanceValue] = [:], reply: String) async throws -> (ClubGovernanceSnapshot, GovernanceRecorder) {
        let t = GovernanceRecorder()
        t.replies["/api/club/access/me"] = ownerAccess
        t.replies["/" + operation.path] = reply
        let snapshot = try await readService(t).read(operation, scope: scope, options: options, session: try governanceSession(), check: {})
        return (snapshot, t)
    }
    private func dispatch(_ operation: ClubGovernanceMutation, scope: ClubGovernanceScope, values: [String: ClubGovernanceValue], reply: String? = nil) async throws -> (URLRequest, ClubGovernanceValue) {
        let t = GovernanceRecorder()
        if let reply { t.fallback = reply }
        let command = try ClubGovernanceCommand(operation: operation, scope: scope, values: values)
        let value = try await writeService(t).dispatch(command, session: try governanceSession(), check: {})
        XCTAssertEqual(t.requests.count, 1)
        let request = try XCTUnwrap(t.requests.first)
        assertJSONPost(request, path: "/" + operation.path)
        return (request, value)
    }

    // MARK: reads

    func testAccessMeIsPostJSONWithClubIDAndDecodesRolesPermissionsAndRoleManagement() async throws {
        let (snapshot, t) = try await read(.access, scope: .init(clubID: 81), reply: ownerAccess)
        XCTAssertEqual(t.requests.count, 1)
        let request = try XCTUnwrap(t.requests.first)
        assertJSONPost(request, path: "/api/club/access/me")
        XCTAssertEqual(try jsonFields(request), ["clubId": .integer(81)])
        let permissions = try XCTUnwrap(snapshot.permissions)
        XCTAssertEqual(permissions.clubID, 81)
        XCTAssertEqual(permissions.roleCodes, ["CLUB_OWNER"])
        XCTAssertTrue(permissions.permissions.contains("club:member:manage"))
        XCTAssertTrue(permissions.canManageRoles)
        XCTAssertTrue(permissions.canGovernMembers)
        XCTAssertEqual(snapshot.value["club"]["name"], .string("Riverside Runners"))
    }

    func testAccessMeAddsActivityIDForAnEventScopedRead() async throws {
        let t = GovernanceRecorder()
        t.replies["/api/club/access/me"] = ownerAccess
        _ = try await readService(t).read(.access, scope: .init(clubID: 81, activityID: 101), session: try governanceSession(), check: {})
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(try jsonFields(request), ["clubId": .integer(81), "activityId": .integer(101)])
    }

    func testGovernanceListIsPostJSONWithClubIDAndKeepsEveryBanRowFieldTheMPShows() async throws {
        let rows = #"[{"id":161,"clubId":81,"targetMemberId":704,"targetNickname":"Lin","version":2,"sourceType":"CLUB","status":"ACTIVE","banReason":"Repeated no-shows","bannedAt":"2026-11-20 09:00:00","expiresAt":"2026-12-20 09:00:00","canClubUnban":true},{"id":162,"clubId":81,"targetMemberId":705,"targetNickname":"Zhou","version":3,"sourceType":"PLATFORM","status":"UNBANNED","banReason":"Platform review","unbanReason":"Appeal approved","canClubUnban":false}]"#
        let (snapshot, t) = try await read(.bans, scope: .init(clubID: 81), reply: envelope(rows))
        XCTAssertEqual(t.requests.map { $0.url?.path ?? "" }, ["/api/club/access/me", "/api/club/governance/list"])
        let request = try XCTUnwrap(t.requests.last)
        assertJSONPost(request, path: "/api/club/governance/list")
        XCTAssertEqual(try jsonFields(request), ["clubId": .integer(81)])
        let list = try XCTUnwrap(snapshot.value.array)
        XCTAssertEqual(list.count, 2)
        XCTAssertEqual(list[0]["targetNickname"], .string("Lin"))
        XCTAssertEqual(list[0]["expiresAt"], .string("2026-12-20 09:00:00"))
        XCTAssertEqual(list[0]["bannedAt"], .string("2026-11-20 09:00:00"))
        XCTAssertEqual(list[0]["canClubUnban"], .bool(true))
        XCTAssertEqual(list[0]["version"], .integer(2))
        XCTAssertEqual(list[1]["sourceType"], .string("PLATFORM"))
        XCTAssertEqual(list[1]["unbanReason"], .string("Appeal approved"))
    }

    func testCasesMineIsPostJSONWithClubIDAndCarriesActiveBanBesideTheCaseRows() async throws {
        let reply = #"{"code":200,"msg":"ok","data":[{"id":171,"clubId":81,"caseType":"APPEAL","targetType":"BAN","targetId":161,"status":"REJECTED","version":1,"reason":"I was travelling","decisionReason":"Three missed events","createTime":"2026-11-22 10:30:00"},{"id":172,"clubId":81,"caseType":"REPORT","targetType":"MEMBER","targetId":706,"status":"PENDING","version":0,"reason":"Spam in the group chat","createTime":"2026-11-27 18:05:00"}],"activeBan":{"id":161,"clubId":81,"status":"ACTIVE","sourceType":"CLUB","banReason":"Repeated no-shows","expiresAt":"2026-12-20 09:00:00"}}"#
        let (snapshot, t) = try await read(.cases, scope: .init(clubID: 81), reply: reply)
        let request = try XCTUnwrap(t.requests.last)
        assertJSONPost(request, path: "/api/club/governance/cases/mine")
        XCTAssertEqual(try jsonFields(request), ["clubId": .integer(81)])
        let cases = try XCTUnwrap(snapshot.value["data"].array)
        XCTAssertEqual(cases.compactMap { $0["id"].int }, [171, 172])
        XCTAssertEqual(cases[0]["decisionReason"], .string("Three missed events"))
        XCTAssertEqual(cases[0]["createTime"], .string("2026-11-22 10:30:00"))
        XCTAssertEqual(cases[1]["targetType"], .string("MEMBER"))
        XCTAssertEqual(snapshot.value["activeBan"]["banReason"], .string("Repeated no-shows"))
        XCTAssertEqual(snapshot.value["activeBan"]["id"], .integer(161))
    }

    func testRolesListIsPostJSONWithClubIDAndKeepsOnlyDelegableClubRolesAndAssignments() async throws {
        let roles = #"{"roles":[{"roleCode":"CLUB_OWNER","scopeType":"CLUB","name":"Owner","permissions":["club:finance:read"]},{"roleCode":"CLUB_CO_OWNER","scopeType":"CLUB","name":"Co-owner","summary":"Members and events","permissions":["club:member:manage","club:activity:manage"]},{"roleCode":"CLUB_OPERATOR","scopeType":"CLUB","name":"Operator","summary":"Posts and notices","permissions":["club:content:manage"]}],"assignments":[{"id":301,"targetMemberId":704,"memberName":"Lin","roleCode":"CLUB_OPERATOR","roleName":"Operator","scopeType":"CLUB","scopeId":81,"version":1,"expiresAt":null}]}"#
        let (snapshot, t) = try await read(.roles, scope: .init(clubID: 81), reply: envelope(roles))
        let request = try XCTUnwrap(t.requests.last)
        assertJSONPost(request, path: "/api/club/roles/list")
        XCTAssertEqual(try jsonFields(request), ["clubId": .integer(81)])
        let kept = try XCTUnwrap(snapshot.value["roles"].array)
        XCTAssertEqual(kept.compactMap { $0["roleCode"].string }, ["CLUB_CO_OWNER", "CLUB_OPERATOR"])
        XCTAssertEqual(kept[0]["summary"], .string("Members and events"))
        let assignments = try XCTUnwrap(snapshot.value["assignments"].array)
        XCTAssertEqual(assignments.count, 1)
        XCTAssertEqual(assignments[0]["memberName"], .string("Lin"))
        XCTAssertEqual(assignments[0]["roleName"], .string("Operator"))
        XCTAssertEqual(assignments[0]["version"], .integer(1))
    }

    func testRecruitOverviewIsPostJSONWithClubAndTopicIDsAndDecodesNodes() async throws {
        let nodes = #"{"nodes":[{"nodeId":141,"name":"Bund station","merchantName":"Harbour Cafe","state":"OPEN"},{"nodeId":142,"name":"Old dock","merchantName":null,"state":"RECRUITING"}]}"#
        let (snapshot, t) = try await read(.recruit, scope: .init(clubID: 81, topicID: 91), reply: envelope(nodes))
        let request = try XCTUnwrap(t.requests.last)
        assertJSONPost(request, path: "/api/club/recruit/overview")
        XCTAssertEqual(try jsonFields(request), ["clubId": .integer(81), "topicId": .integer(91)])
        let list = try XCTUnwrap(snapshot.value["nodes"].array)
        XCTAssertEqual(list.compactMap { $0["nodeId"].int }, [141, 142])
        XCTAssertEqual(list[0]["merchantName"], .string("Harbour Cafe"))
        XCTAssertEqual(list[1]["state"], .string("RECRUITING"))
    }

    func testDissolutionBlockersIsPostJSONWithIDAndDecodesDepositsAndSettlements() async throws {
        let blockers = #"{"deposits":[{"id":51,"name":"Venue deposit","amountText":"200.00"}],"settlements":[{"id":61,"name":"Nov topic","statusText":"Pending"}]}"#
        let (snapshot, t) = try await read(.dissolutionBlockers, scope: .init(clubID: 81), reply: envelope(blockers))
        let request = try XCTUnwrap(t.requests.last)
        assertJSONPost(request, path: "/api/club/dissolution-blockers")
        XCTAssertEqual(try jsonFields(request), ["id": .integer(81)])
        XCTAssertEqual(snapshot.value["deposits"].array?.count, 1)
        XCTAssertEqual(snapshot.value["deposits"].array?.first?["amountText"], ClubGovernanceValue.string("200.00"))
        XCTAssertEqual(snapshot.value["settlements"].array?.first?["statusText"], ClubGovernanceValue.string("Pending"))
    }

    func testLeaderboardIsPostJSONWithIDAndSortByAndDecodesRankingFields() async throws {
        let rows = #"[{"memberId":704,"nickname":"Lin","avatar":"https://img.example.test/lin.png","score":42,"clearCount":6,"mileage":38.5,"durationMin":410,"hostedCount":2,"pace":6.2,"completionDuration":3600},{"memberId":705,"nickname":"Zhou","score":30,"clearCount":4,"mileage":21,"durationMin":260,"hostedCount":0,"pace":null,"completionDuration":null}]"#
        let (snapshot, t) = try await read(.leaderboard, scope: .init(clubID: 81), options: ["sortBy": .string("mileage")], reply: envelope(rows))
        let request = try XCTUnwrap(t.requests.last)
        assertJSONPost(request, path: "/api/club/leaderboard")
        XCTAssertEqual(try jsonFields(request), ["id": .integer(81), "sortBy": .string("mileage")])
        let list = try XCTUnwrap(snapshot.value.array)
        XCTAssertEqual(list.compactMap { $0["memberId"].int }, [704, 705])
        XCTAssertEqual(list[0]["mileage"], .decimal(38.5))
        XCTAssertEqual(list[0]["clearCount"], .integer(6))
        XCTAssertEqual(list[0]["hostedCount"], .integer(2))
        XCTAssertEqual(list[1]["pace"], .null)
        XCTAssertThrowsError(try ClubGovernanceRead.leaderboard.fields(scope: .init(clubID: 81), options: ["sortBy": .string("likes")]))
    }

    // MARK: writes (offline transport; release grants unchanged)

    func testBanIsPostJSONWithClubTargetReasonRequestIDAndChosenDayCount() async throws {
        let (request, _) = try await dispatch(.ban, scope: .init(clubID: 81), values: ["targetMemberId": .integer(704), "reason": .string("Repeated no-shows"), "requestId": .string("k60-ban-1"), "durationDays": .integer(30)])
        XCTAssertEqual(try jsonFields(request), ["clubId": .integer(81), "targetMemberId": .integer(704), "reason": .string("Repeated no-shows"), "requestId": .string("k60-ban-1"), "durationDays": .integer(30)])
        XCTAssertThrowsError(try ClubGovernanceCommand(operation: .ban, scope: .init(clubID: 81), values: ["targetMemberId": .integer(704), "reason": .string("x"), "requestId": .string("k60-ban-2"), "durationDays": .integer(14)]))
    }

    func testUnbanIsPostJSONWithClubBanIDVersionReasonAndRequestID() async throws {
        let (request, _) = try await dispatch(.unban, scope: .init(clubID: 81), values: ["banId": .integer(161), "version": .integer(2), "reason": .string(""), "requestId": .string("k60-unban-1")])
        XCTAssertEqual(try jsonFields(request), ["clubId": .integer(81), "banId": .integer(161), "version": .integer(2), "reason": .string(""), "requestId": .string("k60-unban-1")])
    }

    func testOwnerTransferIsPostJSONWithClubTargetReasonAndRequestID() async throws {
        let (request, _) = try await dispatch(.transferOwner, scope: .init(clubID: 81), values: ["targetMemberId": .integer(704), "reason": .string("Moving abroad"), "requestId": .string("k60-transfer-1")])
        XCTAssertEqual(try jsonFields(request), ["clubId": .integer(81), "targetMemberId": .integer(704), "reason": .string("Moving abroad"), "requestId": .string("k60-transfer-1")])
    }

    func testCaseReportIsPostJSONWithTargetTypeIDReasonRequestIDAndEmptyEvidence() async throws {
        let (request, _) = try await dispatch(.report, scope: .init(clubID: 81), values: ["targetType": .string("MEMBER"), "targetId": .integer(706), "reason": .string("Spam in the group chat"), "requestId": .string("k60-report-1")])
        XCTAssertEqual(try jsonFields(request), ["clubId": .integer(81), "targetType": .string("MEMBER"), "targetId": .integer(706), "reason": .string("Spam in the group chat"), "requestId": .string("k60-report-1"), "evidence": .object([:])])
    }

    func testCaseAppealIsPostJSONWithClubReasonAndRequestIDOnly() async throws {
        let (request, _) = try await dispatch(.appeal, scope: .init(clubID: 81), values: ["reason": .string("I was travelling"), "requestId": .string("k60-appeal-1")])
        XCTAssertEqual(try jsonFields(request), ["clubId": .integer(81), "reason": .string("I was travelling"), "requestId": .string("k60-appeal-1")])
    }

    func testRoleAssignIsPostJSONWithClubTargetRoleCodeAndRequestID() async throws {
        let (request, _) = try await dispatch(.assignRole, scope: .init(clubID: 81), values: ["targetMemberId": .integer(704), "roleCode": .string("CLUB_OPERATOR"), "requestId": .string("k60-assign-1")])
        XCTAssertEqual(try jsonFields(request), ["clubId": .integer(81), "targetMemberId": .integer(704), "roleCode": .string("CLUB_OPERATOR"), "requestId": .string("k60-assign-1")])
    }

    func testRoleAssignForAnEventCheckInDelegateAddsActivityIDAndPhoneVisibility() async throws {
        let (request, _) = try await dispatch(.assignRole, scope: .init(clubID: 81, activityID: 101), values: ["targetMemberId": .integer(704), "roleCode": .string("EVENT_CHECKIN"), "requestId": .string("k60-assign-2"), "customerPhoneVisible": .bool(true)])
        XCTAssertEqual(try jsonFields(request), ["clubId": .integer(81), "activityId": .integer(101), "targetMemberId": .integer(704), "roleCode": .string("EVENT_CHECKIN"), "requestId": .string("k60-assign-2"), "customerPhoneVisible": .bool(true)])
    }

    func testRoleRevokeIsPostJSONWithClubAssignmentVersionReasonAndRequestID() async throws {
        let (request, _) = try await dispatch(.revokeRole, scope: .init(clubID: 81), values: ["assignmentId": .integer(301), "version": .integer(1), "reason": .string("Season ended"), "requestId": .string("k60-revoke-1")])
        XCTAssertEqual(try jsonFields(request), ["clubId": .integer(81), "assignmentId": .integer(301), "version": .integer(1), "reason": .string("Season ended"), "requestId": .string("k60-revoke-1")])
    }

    func testDissolveIsPostJSONWithIDAndBothConfirmationsOnly() async throws {
        let (request, _) = try await dispatch(.dissolve, scope: .init(clubID: 81), values: ["dissolveConfirmed": .bool(true), "memberConsequencesConfirmed": .bool(true)])
        XCTAssertEqual(try jsonFields(request), ["id": .integer(81), "dissolveConfirmed": .bool(true), "memberConsequencesConfirmed": .bool(true)])
        XCTAssertThrowsError(try ClubGovernanceCommand(operation: .dissolve, scope: .init(clubID: 81), values: ["dissolveConfirmed": .bool(false), "memberConsequencesConfirmed": .bool(true)]))
    }

    func testBecomeLeaderIsPostJSONWithTheFourteenHostApplicationFields() async throws {
        let values: [String: ClubGovernanceValue] = [
            "leaderName": .string("Chen Yu"), "phone": .string("13800000000"), "identity": .string("Run club captain"),
            "coFounders": .string(""), "experience": .string("5-20场"), "hasExperience": .integer(1),
            "maxEventSize": .integer(40), "avgEventSize": .integer(18), "canDesignRoute": .integer(1), "canDesignTask": .integer(1),
            "canNpc": .integer(0), "canMerchantCoop": .integer(1), "hasGuideCert": .integer(0), "certImages": .string("")
        ]
        let (request, _) = try await dispatch(.hostApply, scope: .init(), values: values)
        let fields = try jsonFields(request)
        XCTAssertEqual(Set(fields.keys), Set(values.keys))
        XCTAssertEqual(fields, values)
        XCTAssertNil(fields["clubId"])
    }

    // MARK: join requests and member removal (ClubManagementService)

    private final class ManagementRecorder: HTTPTransport {
        var requests: [URLRequest] = []
        var replies: [String: String] = [:]
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            return (Data((replies[request.url?.path ?? ""] ?? #"{"code":200,"msg":"操作成功"}"#).utf8), 200)
        }
    }
    private func managementService(_ t: ManagementRecorder) throws -> ClubManagementService {
        ClubManagementService(configuration: try APIConfiguration(baseURL: governanceBase), transport: t)
    }
    private func managementBody(_ request: URLRequest) throws -> [String: ClubGovernanceValue] {
        let body = try XCTUnwrap(request.httpBody)
        return try JSONDecoder().decode([String: ClubGovernanceValue].self, from: body)
    }

    func testJoinRequestsIsPostJSONWithClubIDAndDecodesApplicantRows() async throws {
        let t = ManagementRecorder()
        t.replies["/api/club/detail"] = #"{"code":200,"msg":"ok","data":{"id":82,"name":"Harbour Walkers","isOwner":true,"viewerIsAdmin":false,"isJoined":true}}"#
        t.replies["/api/club/join-requests"] = #"{"code":200,"msg":"ok","data":[{"memberId":706,"nickname":"Gao","avatar":"https://img.example.test/gao.png","joinTime":"2026-11-28T08:15:30","joinMessage":"Friend of Lin, I run 10k weekly"}]}"#
        t.replies["/api/club/members"] = #"{"code":200,"msg":"ok","data":[{"memberId":701,"nickname":"Owner","isOwner":true,"role":1},{"memberId":704,"nickname":"Lin","isOwner":false,"role":0}]}"#
        let snapshot = try await managementService(t).snapshot(clubID: 82, token: governanceToken, checkSession: {})
        XCTAssertEqual(t.requests.map { $0.url?.path ?? "" }, ["/api/club/detail", "/api/club/join-requests", "/api/club/members"])
        let request = t.requests[1]
        assertJSONPost(request, path: "/api/club/join-requests")
        XCTAssertEqual(try managementBody(request), ["clubId": .integer(82)])
        let applicant = try XCTUnwrap(snapshot.requests.first)
        XCTAssertEqual(applicant.memberId, 706)
        XCTAssertEqual(applicant.nickname, "Gao")
        XCTAssertEqual(applicant.avatar, "https://img.example.test/gao.png")
        XCTAssertEqual(applicant.joinMessage, "Friend of Lin, I run 10k weekly")
        XCTAssertEqual(applicant.requestTimeText, "2026-11-28 08:15")
        XCTAssertEqual(snapshot.members.map(\.memberId), [701, 704])
    }

    func testJoinRequestApproveIsPostJSONWithClubAndMemberIDs() async throws {
        let t = ManagementRecorder()
        let receipt = try await managementService(t).perform(.approve, clubID: 82, memberID: 706, token: governanceToken)
        let request = try XCTUnwrap(t.requests.first)
        assertJSONPost(request, path: "/api/club/join-request/approve")
        XCTAssertEqual(try managementBody(request), ["clubId": .integer(82), "memberId": .integer(706)])
        XCTAssertEqual(receipt.message, "操作成功")
    }

    func testJoinRequestRejectIsPostJSONWithClubMemberAndOptionalReviewReason() async throws {
        let t = ManagementRecorder()
        _ = try await managementService(t).perform(.reject, clubID: 82, memberID: 706, token: governanceToken, reviewReason: "Club is full this season")
        let request = try XCTUnwrap(t.requests.first)
        assertJSONPost(request, path: "/api/club/join-request/reject")
        XCTAssertEqual(try managementBody(request), ["clubId": .integer(82), "memberId": .integer(706), "reviewReason": .string("Club is full this season")])
    }

    func testRemoveMemberIsPostJSONWithClubAndMemberIDsAndNeverCarriesAReason() async throws {
        let t = ManagementRecorder()
        _ = try await managementService(t).perform(.remove, clubID: 82, memberID: 704, token: governanceToken)
        let request = try XCTUnwrap(t.requests.first)
        assertJSONPost(request, path: "/api/club/remove-member")
        XCTAssertEqual(try managementBody(request), ["clubId": .integer(82), "memberId": .integer(704)])
        let refused = ManagementRecorder()
        do {
            _ = try await managementService(refused).perform(.remove, clubID: 82, memberID: 704, token: governanceToken, reviewReason: "No")
            XCTFail("remove-member must not carry a review reason")
        } catch {
            XCTAssertTrue(refused.requests.isEmpty)
        }
    }
}
