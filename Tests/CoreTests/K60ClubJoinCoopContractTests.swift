import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins (receipt `docs/release/receipts/k60-contracts-r3.md`, slice 25):
/// `api/club/join` (MP `pages/club/detail/index.js` `doJoin`: JSON `{id, joinMessage}`), `api/club/merchants`
/// (MP `pages/coop/invite/index.js`: JSON `{}`, rows need `memberId` + `name`), `api/coop/invite` (club gap
/// merchant invite, behind `allowsMerchantWrite`) and `api/coop/pool/apply` (MP `pages/club/detail` `applyCoopPool`).
/// Real Core senders only, synthetic host and token. No switch is changed.
@MainActor final class K60ClubJoinCoopContractTests: XCTestCase {
    private final class JoinCoopRecorder: HTTPTransport {
        var requests: [URLRequest] = []
        var replies: [String] = []
        var status = 200
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            let next = replies.isEmpty ? "{\"code\":500}" : replies.removeFirst()
            return (Data(next.utf8), status)
        }
    }

    private let joinBase = URL(string: "https://club.example.test/prod-api/")!

    private func joinBody(_ request: URLRequest) throws -> [String: Any] {
        let body = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
    }

    // MARK: api/club/join

    func testClubJoinIsJSONPostWithClubIDOnlyAndDecodesMembershipState() async throws {
        let t = JoinCoopRecorder()
        t.replies = [#"{"code":200,"msg":"加入成功","data":{"state":"joined"}}"#]
        let service = ClubActionService(configuration: try APIConfiguration(baseURL: joinBase), transport: t)
        let receipt = try await service.perform(.join, clubID: 44, token: "synthetic-club-token")
        XCTAssertEqual(t.requests.count, 1)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/club/join")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "synthetic-club-token")
        XCTAssertNil(request.value(forHTTPHeaderField: "X-Club-Admission-Request-Id"))
        let body = try joinBody(request)
        XCTAssertEqual(Set(body.keys), ["id"])
        XCTAssertEqual(body["id"] as? Int, 44)
        XCTAssertEqual(receipt, ClubActionReceipt(state: "joined", message: "加入成功"))
    }

    func testClubApplyAddsJoinMessageAndDecodesPendingState() async throws {
        let t = JoinCoopRecorder()
        t.replies = [#"{"code":200,"msg":"已提交申请","data":{"state":"pending"}}"#]
        let service = ClubActionService(configuration: try APIConfiguration(baseURL: joinBase), transport: t)
        let receipt = try await service.perform(.apply, clubID: 44, token: "synthetic-club-token", joinMessage: "周末可以来")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/club/join")
        let body = try joinBody(request)
        XCTAssertEqual(Set(body.keys), ["id", "joinMessage"])
        XCTAssertEqual(body["id"] as? Int, 44)
        XCTAssertEqual(body["joinMessage"] as? String, "周末可以来")
        XCTAssertEqual(receipt.state, "pending")
        XCTAssertEqual(receipt.message, "已提交申请")
    }

    func testClubJoinWithoutPositiveIDSendsNothing() async throws {
        let t = JoinCoopRecorder()
        let service = ClubActionService(configuration: try APIConfiguration(baseURL: joinBase), transport: t)
        do {
            _ = try await service.perform(.join, clubID: 0, token: "synthetic-club-token")
            XCTFail("club id 0 must not be sent")
        } catch {}
        XCTAssertTrue(t.requests.isEmpty)
    }

    /// The member-gap sender now matches the MP body (it used to post form `clubId`, which the
    /// `@RequestBody Club` endpoint ignores).
    func testMemberGapJoinClubIsJSONPostWithIDAndJoinMessage() async throws {
        let t = JoinCoopRecorder()
        t.replies = [#"{"code":200,"msg":"ok","data":{"state":"joined"}}"#]
        let service = MemberRound2Service(baseURL: URL(string: "https://club.example.test")!, token: { "synthetic-club-token" }, transport: t)
        let reply = await service.joinClub(clubID: 44)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/club/join")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try joinBody(request)
        XCTAssertEqual(Set(body.keys), ["id", "joinMessage"])
        XCTAssertEqual(body["id"] as? Int, 44)
        XCTAssertEqual(body["joinMessage"] as? String, "")
        guard case .ok(let data, _) = reply else { return XCTFail("expected ok") }
        XCTAssertEqual(data["state"].text, "joined")
    }

    // MARK: api/club/merchants

    func testClubMerchantsIsJSONPostWithEmptyBodyAndDecodesNamedRows() async throws {
        let t = JoinCoopRecorder()
        t.replies = [#"{"code":200,"data":[{"memberId":88,"name":"梧桐咖啡","logo":"https://cdn.example.test/m.png","suitActivityTypes":"城市漫游","address":"武康路 1 号"}]}"#]
        let service = CoopFlowService(configuration: try APIConfiguration(baseURL: URL(string: "https://coop.example.test/")!), transport: t)
        let session = try CoopFlowSession(accountID: 31, epoch: 1, token: "synthetic-coop-token")
        let value = try await service.read(.merchants(name: nil), session: session)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/club/merchants")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "synthetic-coop-token")
        let body = try joinBody(request)
        XCTAssertTrue(body.isEmpty)
        let rows = try XCTUnwrap(value.rows)
        XCTAssertEqual(rows.count, 1)
        XCTAssertEqual(rows[0]["memberId"].integer, 88)
        XCTAssertEqual(rows[0]["name"].text, "梧桐咖啡")
        XCTAssertEqual(rows[0]["logo"].text, "https://cdn.example.test/m.png")
        XCTAssertEqual(rows[0]["suitActivityTypes"].text, "城市漫游")
        XCTAssertEqual(rows[0]["address"].text, "武康路 1 号")
    }

    func testClubMerchantsNameFilterIsTheOnlyBodyKey() async throws {
        let t = JoinCoopRecorder()
        t.replies = [#"{"code":200,"data":[]}"#]
        let service = CoopFlowService(configuration: try APIConfiguration(baseURL: URL(string: "https://coop.example.test/")!), transport: t)
        let session = try CoopFlowSession(accountID: 31, epoch: 1, token: "synthetic-coop-token")
        let value = try await service.read(.merchants(name: "咖啡"), session: session)
        let request = try XCTUnwrap(t.requests.first)
        let body = try joinBody(request)
        XCTAssertEqual(Set(body.keys), ["name"])
        XCTAssertEqual(body["name"] as? String, "咖啡")
        let rows = try XCTUnwrap(value.rows)
        XCTAssertEqual(rows.count, 0)
    }

    // MARK: api/coop/invite

    func testCoopInviteIsJSONPostWithInviteFieldsOnlyWhenMerchantWriteIsAllowed() async throws {
        let t = JoinCoopRecorder()
        t.replies = [#"{"code":200,"msg":"邀请已发出","data":{"id":901}}"#]
        let client = ClubGapClient(baseURL: joinBase, transport: t)
        let reply = await client.perform(ClubGapSurface.merchantInvite(topicID: 5012, recipientID: 88),
                                         token: "synthetic-club-token", allowsPayout: false, allowsMerchantWrite: true)
        XCTAssertEqual(t.requests.count, 1)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/coop/invite")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "synthetic-club-token")
        let body = try joinBody(request)
        XCTAssertEqual(Set(body.keys), ["inviteType", "toType", "toId", "topicId", "shareMode", "message"])
        XCTAssertEqual(body["toId"] as? Int, 88)
        XCTAssertEqual(body["topicId"] as? Int, 5012)
        XCTAssertEqual(body["shareMode"] as? Int, 0)
        XCTAssertEqual(body["message"] as? String, "邀请贵店承接本主题合作")
        // Pinned as sent today; MP `_invitePayload` uses inviteType 0 / toType "merchant" plus requestId (receipt finding).
        XCTAssertEqual(body["inviteType"] as? Int, 2)
        XCTAssertEqual(body["toType"] as? String, "MERCHANT")
        XCTAssertTrue(reply.sent)
        XCTAssertTrue(reply.succeeded)
        XCTAssertEqual(reply.code, 200)
        XCTAssertEqual(reply.message, "邀请已发出")
    }

    func testCoopInviteIsWithheldWithoutMerchantWriteSwitch() async throws {
        let t = JoinCoopRecorder()
        let client = ClubGapClient(baseURL: joinBase, transport: t)
        let reply = await client.perform(ClubGapSurface.merchantInvite(topicID: 5012, recipientID: 88),
                                         token: "synthetic-club-token", allowsPayout: true, allowsMerchantWrite: false)
        XCTAssertEqual(reply, ClubGapReply.withheld)
        XCTAssertTrue(t.requests.isEmpty)
    }

    // MARK: api/coop/pool/apply

    func testCoopPoolApplyIsJSONPostWithTopicClubAndTrimmedMessage() async throws {
        let t = JoinCoopRecorder()
        t.replies = [#"{"code":200,"msg":"申请已提交"}"#]
        let client = ClubCoopPoolApplyClient(configuration: try APIConfiguration(baseURL: joinBase), transport: t)
        try await client.apply(topicID: 5012, clubID: 44, message: "  带过 3 次夜游  ", token: "synthetic-club-token")
        XCTAssertEqual(t.requests.count, 1)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/coop/pool/apply")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "synthetic-club-token")
        let body = try joinBody(request)
        XCTAssertEqual(Set(body.keys), ["topicId", "clubId", "message"])
        XCTAssertEqual(body["topicId"] as? Int, 5012)
        XCTAssertEqual(body["clubId"] as? Int, 44)
        XCTAssertEqual(body["message"] as? String, "带过 3 次夜游")
    }

    func testCoopPoolApplyRefusalKeepsServerSentence() async throws {
        let t = JoinCoopRecorder()
        t.replies = [#"{"code":409,"msg":"该主题已有俱乐部承接"}"#]
        let client = ClubCoopPoolApplyClient(configuration: try APIConfiguration(baseURL: joinBase), transport: t)
        do {
            try await client.apply(topicID: 5012, clubID: 44, message: "", token: "synthetic-club-token")
            XCTFail("refusal must throw")
        } catch let refusal as MPGapServerRefusal {
            XCTAssertEqual(refusal, MPGapServerRefusal(code: 409, message: "该主题已有俱乐部承接"))
        }
        XCTAssertTrue(ClubCoopPoolApplyClient.canApply(state: "declined"))
        XCTAssertFalse(ClubCoopPoolApplyClient.canApply(state: "pending"))
    }

    func testCoopPoolApplyWithoutPositiveIDsSendsNothing() async throws {
        let t = JoinCoopRecorder()
        let client = ClubCoopPoolApplyClient(configuration: try APIConfiguration(baseURL: joinBase), transport: t)
        do {
            try await client.apply(topicID: 0, clubID: 44, message: "", token: "synthetic-club-token")
            XCTFail("topic id 0 must not be sent")
        } catch {}
        XCTAssertTrue(t.requests.isEmpty)
    }
}
