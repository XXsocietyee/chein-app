import XCTest
@testable import QuestifyCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// 免费领取 on a play ticket with the real client, consent service and request guard; only the server is scripted.
/// The other tests replace the client, so none saw that the guard refused every form the services send.
@MainActor final class TopicSelfPlaySendTests: XCTestCase {
    private static let base = URL(string: "https://example.com/scoped/")!

    func testAFreeTicketReachesTheServerInOrder() async throws {
        let server = Server(), flow = try makeFlow(server, topic: Self.topic())
        await flow.open(); try await claim(flow)
        XCTAssertEqual(server.paths, ["consents/latest", "info-to-user", "consents/latest", "consents", "consents/latest", "create", "info"])
        XCTAssertNil(flow.messageKey); XCTAssertEqual(flow.registrationID, 701)
        // `ReviewedPlayerWriteLeases.registrationCreateBody` refuses a named pay channel while purchases are off.
        XCTAssertNotNil(server.order); XCTAssertNil(server.order?["payChannel"])
    }
    func testAClubPlayKeepsItsSourceInTheOrder() async throws {
        let server = Server(), flow = try makeFlow(server, topic: Self.topic(club: 5))
        await flow.open(); try await claim(flow)
        XCTAssertEqual(flow.registrationID, 701); XCTAssertEqual(server.order?["sourceClubId"] as? Int, 5)
    }
    func testAConsentThatDidNotArriveIsSentAgainWithTheSameRequest() async throws {
        let server = Server(); server.failConsents = 1
        let flow = try makeFlow(server, topic: Self.topic())
        await flow.open(); try await claim(flow)
        XCTAssertEqual(flow.messageKey, "contextSelfPlay.notCreated"); XCTAssertNil(flow.pending)
        try await claim(flow)
        XCTAssertEqual(flow.registrationID, 701)
        XCTAssertEqual(server.consentIDs.count, 2); XCTAssertEqual(Set(server.consentIDs).count, 1)
    }
    /// The one-tap start shares the check. After a lost answer it reads the play, and on the next tap the order.
    func testTheOneTapStartRecoversALostAnswer() async throws {
        let server = Server(); server.loseCreates = 1
        let session = PublishingSession(namespace: "fixture", accountID: 1, epoch: UUID(), role: "player", region: .china)
        let client = TopicSelfPlayStartClient(configuration: try APIConfiguration(baseURL: Self.base),
            transport: TopicSelfPlayRuntimeTransport(baseURL: Self.base, transport: server),
            credentials: { try? PublishingCredentials(session: session, token: "synthetic") })
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "selfplay.start.\(UUID().uuidString)"))
        let starter = TopicSelfPlayStarter(client: client, journal: TopicSelfPlayStartDefaultsJournal(defaults: defaults), gate: TopicSelfPlayOperationGate())
        let first = await starter.start(topicID: 77)
        XCTAssertEqual(first, .failed); XCTAssertEqual(server.paths, ["create", "info-to-user"])
        let second = await starter.start(topicID: 77)
        XCTAssertEqual(second, .opened(registrationID: 701)); XCTAssertEqual(server.paths, ["create", "info-to-user", "create", "info"])
    }
    func testOnlyTheFormOfTheServicesPasses() throws {
        func passes(_ path: String, _ fields: [String: String]) throws -> Bool {
            TopicSelfPlayRuntimeTransport.validates(try AuthRequestBuilder.makeFormRequest(url: Self.base.appendingPathComponent(path), fields: fields, token: "synthetic"), baseURL: Self.base)
        }
        for path in ["api/topic/info-to-user", "api/registration/info", "api/registration/pay/app"] {
            XCTAssertTrue(try passes(path, ["id": "77"]))
            XCTAssertFalse(try passes(path, ["id": "0"])); XCTAssertFalse(try passes(path, ["id": "077"]))
            XCTAssertFalse(try passes(path, ["id": "77", "price": "1"])); XCTAssertFalse(try passes(path, ["topicId": "77"]))
        }
        XCTAssertFalse(try passes("api/topic/list", ["id": "77"]))
    }

    private static func topic(club: Int? = nil) throws -> TopicDetail {
        let source = club.map { ",\"clubId\":\($0)" } ?? ""
        return try JSONDecoder().decode(TopicDetail.self, from: Data("{\"id\":77,\"name\":\"Synthetic trail\",\"selfPlay\":1,\"selfPlayPrice\":0\(source)}".utf8))
    }
    private func claim(_ flow: TopicSelfPlayFlow) async throws {
        flow.realName = "Synthetic"; flow.phone = "13800000000"; flow.consented = true
        XCTAssertTrue(flow.prepare()); await flow.confirm(try XCTUnwrap(flow.review))
    }
    private func makeFlow(_ server: Server, topic: TopicDetail) throws -> TopicSelfPlayFlow {
        server.topic = topic.clubID
        let api = try APIConfiguration(baseURL: Self.base), token = "synthetic"
        let transport = TopicSelfPlayRuntimeTransport(baseURL: Self.base, transport: server)
        let session = PublishingSession(namespace: "fixture", accountID: 1, epoch: UUID(), role: "player", region: .china)
        let scope = ComplianceSession(accountID: 1, epoch: 1, market: "CN", namespace: "fixture")
        let context = RuntimeDependencyContext(market: .china, baseURL: Self.base, role: "player",
            session: try PlayExperienceSession(accountID: 1, epoch: 1, namespace: "fixture", token: token))
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("selfplay-\(UUID().uuidString).json")
        let consent = AccountComplianceService(configuration: api, transport: transport, journal: ComplianceFileJournal(url: url),
            current: { scope }, token: { token }, readsEnabled: true, writesEnabled: true, legalApproved: { subject, _ in subject == .signup })
        let client = TopicSelfPlayHTTPClient(configuration: api, transport: transport, consent: consent, complianceSession: { scope },
            documentProvider: Notice(consent: consent, scope: scope), captured: context, current: { context },
            credentials: { try? PublishingCredentials(session: session, token: token) })
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "selfplay.send.\(UUID().uuidString)"))
        return TopicSelfPlayFlow(topic: topic, client: client, journal: TopicSelfPlayDefaultsJournal(defaults: defaults))
    }
    private struct Notice: TopicSelfPlayDocumentProviding {
        let consent: AccountComplianceService, scope: ComplianceSession
        func currentDocument(context: RuntimeDependencyContext) async throws -> TopicSelfPlayDocument {
            _ = try? await consent.latest(.signup, session: scope)
            return try .init(version: "v2.1", officialURL: URL(string: "https://example.com/notice")!)
        }
    }
    @MainActor private final class Server: HTTPTransport {
        var paths: [String] = [], consentIDs: [String] = [], failConsents = 0, loseCreates = 0, topic: Int?, order: [String: Any]?
        private var agreed = false
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            let path = request.url!.path.replacingOccurrences(of: "/scoped/api/", with: "")
            let name = path.hasPrefix("compliance/") ? String(path.dropFirst(11)) : request.url!.lastPathComponent
            paths.append(name)
            let body = request.httpBody.flatMap { (try? JSONSerialization.jsonObject(with: $0)) as? [String: Any] }
            let row = #"{"docType":"activity_host_data_sharing","scene":"activity_signup","docVersion":"v2.1","eventType":"AGREE"}"#
            switch name {
            case "info-to-user":
                let source = topic.map { ",\"clubId\":\($0)" } ?? ""
                return reply("{\"id\":77,\"name\":\"Synthetic trail\",\"selfPlay\":1,\"selfPlayPrice\":0\(source)}")
            case "consents/latest": return reply(agreed ? row : "null")
            case "consents":
                consentIDs.append(body?["requestId"] as? String ?? "")
                if failConsents > 0 { failConsents -= 1; throw URLError(.timedOut) }
                agreed = true; return reply(row)
            case "create":
                order = body
                if loseCreates > 0 { loseCreates -= 1; throw URLError(.timedOut) }
                return reply(#"{"registrationId":701,"payableAmount":0}"#)
            case "info": return reply(#"{"id":701,"ownerType":1,"ownerId":77,"paymentStatus":1,"registrationStatus":2,"payableAmount":0}"#)
            default: return (Data(), 404)
            }
        }
        private func reply(_ data: String) -> (Data, Int) { (Data("{\"code\":200,\"msg\":\"ok\",\"data\":\(data)}".utf8), 200) }
    }
}
