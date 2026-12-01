import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for account paths: `api/user/deregister/*`, `api/sms/send`,
/// `api/user/sms/send`, `api/userInfo`, `api/user/setInviter`, `api/welcome-screen/get`
/// (receipt `docs/release/receipts/k60-contracts-d-r3.md`).
@MainActor final class K60AccountContractTests: XCTestCase {
    private final class AccountRecorder: HTTPTransport {
        var requests: [URLRequest] = []
        var replies: [String]
        init(_ replies: [String]) { self.replies = replies }
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            guard !replies.isEmpty else { throw URLError(.timedOut) }
            return (Data(replies.removeFirst().utf8), 200)
        }
    }

    @MainActor private final class AccountSessionBox {
        var session: ComplianceSession? = .init(accountID: 71, epoch: 2, market: "CN", namespace: "k60-account")
    }

    private let acctBase = URL(string: "https://account.test/")!

    private func acctCompliance(_ t: AccountRecorder, box: AccountSessionBox) throws -> (AccountComplianceService, ComplianceFileJournal) {
        let location = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathComponent("operations.json")
        let journal = ComplianceFileJournal(url: location)
        let service = AccountComplianceService(configuration: try APIConfiguration(baseURL: acctBase), transport: t,
                                               journal: journal, current: { box.session }, token: { "test-token" },
                                               readsEnabled: true, writesEnabled: true, legalApproved: { _, _ in true })
        return (service, journal)
    }

    private func acctBody(_ request: URLRequest) -> String {
        String(data: request.httpBody ?? Data(), encoding: .utf8) ?? ""
    }

    // MARK: AccountComplianceService (deregister)

    func testDeregisterStatusIsBodylessGetAndDecodesPendingDate() async throws {
        let box = AccountSessionBox()
        let t = AccountRecorder([#"{"code":200,"msg":"ok","data":{"status":"PENDING","executeAfter":"2026-12-14T10:30:00.000+08:00","blockers":[]}}"#])
        let (service, _) = try acctCompliance(t, box: box)
        let session = try XCTUnwrap(box.session)
        let result = try await service.status(session: session)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/user/deregister/status")
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "test-token")
        XCTAssertEqual(result.status, "PENDING")
        XCTAssertEqual(result.executeAfter, "2026-12-14T10:30:00.000+08:00")
        XCTAssertEqual(result.blockers, [])
        XCTAssertTrue(result.pending)
        XCTAssertFalse(result.completed)
    }

    func testDeregisterPrecheckIsBodylessFormPostAndDecodesBlockersAndMethod() async throws {
        let box = AccountSessionBox()
        let t = AccountRecorder([#"{"code":200,"msg":"ok","data":{"status":"BLOCKED","blockers":["还有未完成的订单"],"verificationMethod":"SMS"}}"#])
        let (service, _) = try acctCompliance(t, box: box)
        let session = try XCTUnwrap(box.session)
        let result = try await service.precheck(session: session)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/user/deregister/precheck")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), AccountPublishMPContract.formContentType)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(result.status, "BLOCKED")
        XCTAssertTrue(result.blocked)
        XCTAssertFalse(result.eligible)
        XCTAssertEqual(result.blockers, ["还有未完成的订单"])
        XCTAssertEqual(result.verificationMethod, "SMS")
        XCTAssertTrue(result.verificationAvailableOnThisDevice)
    }

    func testDeregisterApplyIsFormPostWithRequestIDAndSMSCodeAndDecodesPending() async throws {
        let box = AccountSessionBox()
        let t = AccountRecorder([#"{"code":200,"msg":"ok","data":{"status":"PENDING","executeAfter":"2026-12-14T10:30:00.000+08:00","blockers":[]}}"#])
        let (service, journal) = try acctCompliance(t, box: box)
        let session = try XCTUnwrap(box.session)
        let result = try await service.apply(smscode: "123456", requestID: "k60-deregister-1", session: session)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(t.requests.count, 1)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/user/deregister/apply")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), AccountPublishMPContract.formContentType)
        XCTAssertEqual(acctBody(request), "requestId=k60-deregister-1&smscode=123456")
        XCTAssertTrue(result.pending)
        XCTAssertEqual(result.executeAfter, "2026-12-14T10:30:00.000+08:00")
        let pending = try journal.pending(scope: session.journalScope, operation: "deregister")
        XCTAssertEqual(pending?.requestID, "k60-deregister-1")
    }

    func testDeregisterCancelIsBodylessPostBetweenTwoStatusReads() async throws {
        let box = AccountSessionBox()
        let pendingReply = #"{"code":200,"data":{"status":"PENDING","executeAfter":"2026-12-14T10:30:00.000+08:00","blockers":[]}}"#
        let cancelledReply = #"{"code":200,"data":{"status":"CANCELLED","executeAfter":null,"blockers":[]}}"#
        let t = AccountRecorder([pendingReply, cancelledReply, cancelledReply])
        let (service, journal) = try acctCompliance(t, box: box)
        let session = try XCTUnwrap(box.session)
        try journal.begin(.init(scope: session.journalScope, operation: "deregister", requestID: "original-application", epoch: 1))
        let result = try await service.cancel(session: session)
        XCTAssertEqual(t.requests.map { $0.httpMethod ?? "" }, ["GET", "POST", "GET"])
        XCTAssertEqual(t.requests.map { $0.url?.path ?? "" },
                       ["/api/user/deregister/status", "/api/user/deregister/cancel", "/api/user/deregister/status"])
        XCTAssertNil(t.requests[1].httpBody)
        XCTAssertNil(t.requests[1].url?.query)
        XCTAssertEqual(result.status, "CANCELLED")
        XCTAssertTrue(result.cancellationConfirmed)
        let leftover = try journal.pending(scope: session.journalScope, operation: "deregisterCancel")
        XCTAssertNil(leftover)
    }

    func testDeregisterResultStaysOutOfTheReviewedCatalogAndIsNeverOffered() throws {
        XCTAssertNil(ChinaReviewedRouteCapability.mark(for: "/api/user/deregister/result"))
        var state = ComplianceState()
        state.status = try JSONDecoder().decode(ComplianceDeregistration.self,
            from: Data(#"{"status":"PENDING","executeAfter":"2026-12-14T10:30:00+08:00","blockers":[]}"#.utf8))
        let page = DeregisterIndexPageModel(state: state)
        XCTAssertFalse(page.offersResultRoute)
        XCTAssertEqual(page.statusText, "PENDING")
        XCTAssertEqual(page.executeAfterText, "2026-12-14T10:30:00+08:00")
    }

    // MARK: AuthChannelService (sms + userInfo)

    func testSMSSendForLoginIsAnonymousMultipartPostWithPhoneOnly() async throws {
        let t = AccountRecorder([#"{"code":200,"msg":"操作成功"}"#])
        let service = AuthChannelService(configuration: try APIConfiguration(baseURL: acctBase), transport: t)
        try await service.sendSMSCode(phone: " 13800138000 ")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/sms/send")
        XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
        XCTAssertTrue(request.value(forHTTPHeaderField: "Content-Type")?.hasPrefix("multipart/form-data; boundary=") == true)
        let body = acctBody(request)
        XCTAssertEqual(body.components(separatedBy: "Content-Disposition:").count - 1, 1)
        XCTAssertTrue(body.contains("name=\"phone\"\r\n\r\n13800138000\r\n"))
    }

    func testSMSSendForDeregisterIsFormPostWithBoundPhoneOnly() async throws {
        let t = AccountRecorder([#"{"code":200,"msg":"操作成功"}"#])
        let service = AuthChannelService(configuration: try APIConfiguration(baseURL: acctBase), transport: t)
        try await service.sendBoundDeregistrationCode(phone: " 138****8000 ")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/sms/send")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), AccountPublishMPContract.formContentType)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Accept"), "application/json")
        let body = acctBody(request)
        XCTAssertTrue(body.hasPrefix("phone="))
        XCTAssertFalse(body.contains("&"))
    }

    func testUserSMSSendIsRepointedToProductionSMSSendFormWithPhoneOnly() throws {
        let mapping = try XCTUnwrap(RePoint10Routes.mapping(for: "api/user/sms/send"))
        XCTAssertEqual(mapping.status, .repointed)
        XCTAssertEqual(mapping.productionMethod, "POST")
        XCTAssertEqual(mapping.productionPath, "/api/sms/send")
        XCTAssertEqual(mapping.encoding, "form")
        let request = try XCTUnwrap(RePoint10Routes.formRequest(baseURL: acctBase, iosPath: "/api/user/sms/send",
                                                                fields: ["phone": "13800138000"], token: "test-token"))
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/sms/send")
        XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
        XCTAssertEqual(acctBody(request), "phone=13800138000")
        XCTAssertNil(RePoint10Routes.formRequest(baseURL: acctBase, iosPath: "/api/user/sms/send",
                                                 fields: ["phone": "13800138000", "code": "1"], token: "test-token"))
    }

    func testUserInfoIsBearerPostWithoutBodyAndDecodesAppUser() async throws {
        let t = AccountRecorder([#"{"code":200,"msg":"ok","appUser":{"userId":71,"nickName":"阿青","avatar":"https://cdn.account.test/a/71.png","userType":"1","role":"player","point":340,"levelId":4}}"#])
        let service = AuthChannelService(configuration: try APIConfiguration(baseURL: acctBase), transport: t)
        let account = try await service.currentAccount(token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/userInfo")
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "test-token")
        XCTAssertEqual(account.id, 71)
        XCTAssertEqual(account.nickname, "阿青")
        XCTAssertEqual(account.avatar, "https://cdn.account.test/a/71.png")
        XCTAssertEqual(account.userType, 1)
        XCTAssertEqual(account.role, "player")
        XCTAssertEqual(account.xp, 340)
        XCTAssertEqual(account.level, 4)
        XCTAssertEqual(account.effectiveRole, "player")
    }

    // MARK: DoorReferralService

    func testSetInviterIsMultipartPostWithInviterIDOnly() async throws {
        let scope = DoorReferralSession(accountID: 7, epoch: UUID(), token: "test-token", restored: true)
        let t = AccountRecorder([#"{"code":200,"msg":"ok"}"#])
        let service = DoorReferralService(configuration: try APIConfiguration(baseURL: acctBase), transport: t,
                                          scanEnabled: false, bindingEnabled: true, currentSession: { scope })
        try await service.bind(inviter: 9, session: scope)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/user/setInviter")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "test-token")
        XCTAssertTrue(request.value(forHTTPHeaderField: "Content-Type")?.hasPrefix("multipart/form-data; boundary=") == true)
        let body = acctBody(request)
        XCTAssertEqual(body.components(separatedBy: "Content-Disposition:").count - 1, 1)
        XCTAssertTrue(body.contains("name=\"inviter_id\"\r\n\r\n9"))
    }

    // MARK: NativeChannelWelcomeFlow

    func testWelcomeScreenGetIsJSONPostWithGuildKindAndIDAndDecodesSignposts() async throws {
        let c = RuntimeDependencyContext(market: .china, baseURL: acctBase, role: "player",
            session: try PlayExperienceSession(accountID: 17, epoch: 3, namespace: "k60-account", token: "test-token"))
        let endpoint = try OperationEndpointApproval(baseURL: c.baseURL, namespace: c.session.namespace, accountID: 17,
                                                     paths: [NativeChannelWelcomeApproval.path])
        let approval = try NativeChannelWelcomeApproval(endpoint: endpoint, expiresAt: Date().addingTimeInterval(600))
        let scope = try NativeChannelManagementScope(guildKind: 1, guildID: .init("42"))
        let t = AccountRecorder([#"{"code":200,"msg":"ok","data":{"viewer_id":"17","guild_id":"42","entry_channel_id":"77","guild_kind":1,"version":3,"title":"欢迎来到西湖夜游俱乐部","description":"先看规则，再去打卡频道。","signposts":[{"channel_id":"78","label":"新手打卡","emoji":"🏮"},{"channel_id":"79","label":"活动公告","emoji":""}]}}"#])
        let flow = try NativeChannelWelcomeFlow(scope: scope, context: c, approval: approval, transport: t,
                                                current: { true }, unauthorized: {})
        await flow.activate()
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/welcome-screen/get")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "test-token")
        XCTAssertEqual(acctBody(request), #"{"guild_id":"42","guild_kind":1}"#)
        XCTAssertNil(flow.issue)
        let snapshot = try XCTUnwrap(flow.snapshot)
        XCTAssertEqual(snapshot.viewerID.rawValue, "17")
        XCTAssertEqual(snapshot.guildID.rawValue, "42")
        XCTAssertEqual(snapshot.entryChannelID.rawValue, "77")
        XCTAssertEqual(snapshot.guildKind, 1)
        XCTAssertEqual(snapshot.version, 3)
        XCTAssertEqual(snapshot.title, "欢迎来到西湖夜游俱乐部")
        XCTAssertEqual(snapshot.description, "先看规则，再去打卡频道。")
        XCTAssertEqual(snapshot.signposts.count, 2)
        XCTAssertEqual(snapshot.signposts[0].channelID.rawValue, "78")
        XCTAssertEqual(snapshot.signposts[0].label, "新手打卡")
        XCTAssertEqual(snapshot.signposts[0].emoji, "🏮")
        XCTAssertEqual(snapshot.signposts[1].emoji, "")
        XCTAssertTrue(flow.permits(try .init("78")))
        XCTAssertFalse(flow.permits(try .init("80")))
    }
}
