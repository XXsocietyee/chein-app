import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins (receipt `docs/release/receipts/k60-contracts-r3.md`, slice 17): the club create / edit /
/// openness / member-role writes and the create-page name check of MP `pages/club/create/index`,
/// `pages/club/edit/index` and `pages/club/manage/index`. Drives the real `ClubOperationsService` (`dispatch` and
/// `checkName`) through a recording transport. Request shape and receipt decoding only; no approval or switch changes.
@MainActor final class K60ClubOperationsContractTests: XCTestCase {
    private final class ClubCreateOpsRecorder: HTTPTransport {
        var requests: [URLRequest] = []
        var reply = #"{"code":200,"msg":"ok","data":null}"#
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            return (Data(reply.utf8), 200)
        }
    }
    private let opsBase = URL(string: "https://clubops.example.test/")!
    private let opsToken = "k60-club-ops-test-token"
    private let opsProfileJSON = #"{"id":81,"name":"Riverside Runners","city":"Hangzhou","isOwner":true,"viewerIsAdmin":false,"isJoined":true,"clubType":"兴趣社群","activityPrefs":"轻社交","joinPolicySupported":true,"joinPolicy":0,"prioritySignupEnabled":1,"memberReservedQuota":4,"publicVisible":1,"memberPostAllowed":0,"merchantUndertakeOpen":1}"#

    private func opsService(_ t: ClubCreateOpsRecorder) throws -> ClubOperationsService {
        ClubOperationsService(configuration: try APIConfiguration(baseURL: opsBase), transport: t)
    }
    private func opsSession() throws -> ClubOperationsSession {
        try ClubOperationsSession(accountID: 701, epoch: 1, token: opsToken)
    }
    private func ownerProfile() throws -> ClubOperationsProfile {
        try JSONDecoder().decode(ClubOperationsProfile.self, from: Data(opsProfileJSON.utf8))
    }
    private func ownerSnapshot() throws -> ClubOperationsSnapshot {
        let members = try JSONDecoder().decode([ClubMember].self, from: Data(#"[{"memberId":701,"isOwner":true,"role":1},{"memberId":704,"isOwner":false,"role":0}]"#.utf8))
        return ClubOperationsSnapshot(target: .club(81), profile: try ownerProfile(), members: members)
    }
    private func jsonBody(_ request: URLRequest) throws -> [String: Any] {
        let body = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
    }
    private func assertJSONPost(_ request: URLRequest, path: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(request.httpMethod, "POST", file: file, line: line)
        XCTAssertEqual(request.url?.path, path, file: file, line: line)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json", file: file, line: line)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), opsToken, file: file, line: line)
    }

    func testClubCreateIsPostJSONWithDraftFieldsAndDecodesClubIDAndPendingReview() async throws {
        let t = ClubCreateOpsRecorder()
        t.reply = #"{"code":200,"msg":"已重新提交，等待审核","data":{"clubId":91,"status":0}}"#
        var draft = ClubOperationsDraft()
        draft.name = " Night Walkers "; draft.city = "Hangzhou"; draft.clubType = "兴趣社群"
        draft.description = "Evening city walks"; draft.keywords = "walk,night"; draft.style = "Relaxed"
        draft.activityPrefs = ["轻社交", "城市定向"]
        let snapshot = ClubOperationsSnapshot(target: .create, accountRole: "club", ownedClubIDs: [81])
        let receipt = try await opsService(t).dispatch(.create(draft), snapshot: snapshot, session: try opsSession(), checkSession: {})
        XCTAssertEqual(t.requests.count, 1)
        let request = try XCTUnwrap(t.requests.first)
        assertJSONPost(request, path: "/api/club/create")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["name", "logo", "cover", "description", "clubType", "activityPrefs", "city", "address", "keywords", "style"])
        XCTAssertEqual(body["name"] as? String, "Night Walkers")
        XCTAssertEqual(body["activityPrefs"] as? String, "轻社交,城市定向")
        XCTAssertEqual(body["address"] as? String, "Hangzhou")
        XCTAssertNil(body["id"])
        XCTAssertNil(body["memberDiscountPrice"])
        XCTAssertEqual(receipt.clubID, 91)
        XCTAssertEqual(receipt.pendingReview, true)
        XCTAssertEqual(receipt.message, "已重新提交，等待审核")
    }

    func testClubUpdateMineIsPostJSONWithIDAndOwnerOperationFields() async throws {
        let t = ClubCreateOpsRecorder()
        t.reply = #"{"code":200,"msg":"保存成功","data":null}"#
        let snapshot = try ownerSnapshot()
        let profile = try XCTUnwrap(snapshot.profile)
        var draft = ClubOperationsDraft(profile: profile)
        draft.description = "Saturday riverside runs"
        let receipt = try await opsService(t).dispatch(.update(draft, original: profile), snapshot: snapshot, session: try opsSession(), checkSession: {})
        let request = try XCTUnwrap(t.requests.first)
        assertJSONPost(request, path: "/api/club/update-mine")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["id", "name", "logo", "cover", "description", "clubType", "activityPrefs", "city", "address", "keywords", "style", "operationConfigUpdated", "prioritySignupEnabled", "memberReservedQuota", "joinPolicy"])
        XCTAssertEqual(body["id"] as? Int, 81)
        XCTAssertEqual(body["description"] as? String, "Saturday riverside runs")
        XCTAssertEqual(body["operationConfigUpdated"] as? Bool, true)
        XCTAssertEqual(body["prioritySignupEnabled"] as? Int, 1)
        XCTAssertEqual(body["memberReservedQuota"] as? Int, 4)
        XCTAssertEqual(body["joinPolicy"] as? Int, 0)
        XCTAssertEqual(receipt.message, "保存成功")
        XCTAssertNil(receipt.clubID)
    }

    func testOpenSettingsPublicVisibleIsPostJSONWithIDAndFlagAndDecodesSavedValue() async throws {
        let t = ClubCreateOpsRecorder()
        t.reply = #"{"code":200,"msg":"ok","data":{"publicVisible":0,"memberPostAllowed":0,"merchantUndertakeOpen":1}}"#
        let receipt = try await opsService(t).dispatch(.openSetting(.publicVisible, enabled: false, previous: true), snapshot: try ownerSnapshot(), session: try opsSession(), checkSession: {})
        let request = try XCTUnwrap(t.requests.first)
        assertJSONPost(request, path: "/api/club/open-settings/public-visible")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["id", "publicVisible"])
        XCTAssertEqual(body["id"] as? Int, 81)
        XCTAssertEqual(body["publicVisible"] as? Int, 0)
        XCTAssertEqual(receipt.settingValue, false)
    }

    func testOpenSettingsMemberPostIsPostJSONWithIDAndFlagAndDecodesSavedValue() async throws {
        let t = ClubCreateOpsRecorder()
        t.reply = #"{"code":200,"msg":"ok","data":{"publicVisible":1,"memberPostAllowed":1,"merchantUndertakeOpen":1}}"#
        let receipt = try await opsService(t).dispatch(.openSetting(.memberPostAllowed, enabled: true, previous: false), snapshot: try ownerSnapshot(), session: try opsSession(), checkSession: {})
        let request = try XCTUnwrap(t.requests.first)
        assertJSONPost(request, path: "/api/club/open-settings/member-post")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["id", "memberPostAllowed"])
        XCTAssertEqual(body["memberPostAllowed"] as? Int, 1)
        XCTAssertEqual(receipt.settingValue, true)
    }

    func testOpenSettingsMerchantCoopIsPostJSONWithIDAndFlagAndDecodesSavedValue() async throws {
        XCTAssertEqual(ClubOpenSetting.merchantUndertakeOpen.path, "api/club/open-settings/merchant-coop")
        XCTAssertEqual(try ownerProfile().merchantUndertakeOpen, true)
        let t = ClubCreateOpsRecorder()
        t.reply = #"{"code":200,"msg":"ok","data":{"publicVisible":1,"memberPostAllowed":0,"merchantUndertakeOpen":0}}"#
        let receipt = try await opsService(t).dispatch(.openSetting(.merchantUndertakeOpen, enabled: false, previous: true), snapshot: try ownerSnapshot(), session: try opsSession(), checkSession: {})
        XCTAssertEqual(t.requests.count, 1)
        let request = try XCTUnwrap(t.requests.first)
        assertJSONPost(request, path: "/api/club/open-settings/merchant-coop")
        XCTAssertNil(request.url?.query)
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["id", "merchantUndertakeOpen"])
        XCTAssertEqual(body["id"] as? Int, 81)
        XCTAssertEqual(body["merchantUndertakeOpen"] as? Int, 0)
        XCTAssertEqual(receipt.settingValue, false)
    }

    func testOpenSettingReplyWithoutTheSettingStaysOutcomeUnknown() async throws {
        let t = ClubCreateOpsRecorder()
        t.reply = #"{"code":200,"msg":"ok","data":{"publicVisible":1}}"#
        do {
            _ = try await opsService(t).dispatch(.openSetting(.memberPostAllowed, enabled: true, previous: false), snapshot: try ownerSnapshot(), session: try opsSession(), checkSession: {})
            XCTFail("A reply without memberPostAllowed must not be read as saved")
        } catch let error as ClubActionWriteError {
            guard case .outcomeUnknown = error else { return XCTFail("Expected outcomeUnknown, got \(error)") }
        }
        XCTAssertEqual(t.requests.count, 1)
    }

    func testSetMemberRoleIsPostJSONWithClubMemberAndRole() async throws {
        let t = ClubCreateOpsRecorder()
        t.reply = #"{"code":200,"msg":"设置成功","data":null}"#
        let receipt = try await opsService(t).dispatch(.memberRole(memberID: 704, admin: true, previousRole: 0), snapshot: try ownerSnapshot(), session: try opsSession(), checkSession: {})
        let request = try XCTUnwrap(t.requests.first)
        assertJSONPost(request, path: "/api/club/set-member-role")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["clubId", "memberId", "role"])
        XCTAssertEqual(body["clubId"] as? Int, 81)
        XCTAssertEqual(body["memberId"] as? Int, 704)
        XCTAssertEqual(body["role"] as? Int, 1)
        XCTAssertEqual(receipt.message, "设置成功")
    }

    func testNameCheckIsPostJSONWithTrimmedNameAndDecodesTakenReason() async throws {
        let t = ClubCreateOpsRecorder()
        t.reply = #"{"code":200,"msg":"ok","data":{"available":false,"reason":"俱乐部名称已存在"}}"#
        let service = try opsService(t)
        let result = await service.checkName("  Riverside Runners  ", token: opsToken)
        XCTAssertEqual(result, .taken("俱乐部名称已存在"))
        XCTAssertEqual(t.requests.count, 1)
        let request = try XCTUnwrap(t.requests.first)
        assertJSONPost(request, path: "/api/club/name-check")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["name"])
        XCTAssertEqual(body["name"] as? String, "Riverside Runners")
    }

    func testNameCheckDecodesAvailableAndSendsNothingForABlankName() async throws {
        let t = ClubCreateOpsRecorder()
        t.reply = #"{"code":200,"msg":"ok","data":{"available":true}}"#
        let service = try opsService(t)
        let free = await service.checkName("Night Walkers", token: opsToken)
        XCTAssertEqual(free, .available)
        let blank = await service.checkName("   ", token: opsToken)
        XCTAssertEqual(blank, .unchecked)
        XCTAssertEqual(t.requests.count, 1)
    }
}
