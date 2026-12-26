import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// A closed session: what it does not send, and what it always sends.
@MainActor final class AgeSessionGateTests: XCTestCase {
    private final class Count: @unchecked Sendable { var value = 0 }
    private final class Wire: HTTPTransport, @unchecked Sendable {
        var paths: [String] = []
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            paths.append(request.url!.path)
            return (Data(#"{"code":200,"data":{}}"#.utf8), 200)
        }
    }
    private final class Store: OfficialSignupCommandStoring {
        var kept: [String: OfficialSignupCommand] = [:]
        func load(key: String) -> OfficialSignupCommand? { kept[key] }
        func save(_ command: OfficialSignupCommand, key: String) -> Bool { kept[key] = command; return true }
        func clear(key: String) -> Bool { kept[key] = nil; return true }
    }

    override func tearDown() async throws {
        AgeSessionGate.shared.set(closed: false)
        AgeSessionGate.shared.onRefused(nil)
    }

    private func close() -> Count {
        let shown = Count()
        AgeSessionGate.shared.set(closed: true)
        AgeSessionGate.shared.onRefused { shown.value += 1 }
        return shown
    }

    private func request(_ path: String, _ method: String = "POST", body: String? = nil) -> URLRequest {
        var request = URLRequest(url: URL(string: "https://example.test" + path)!)
        request.httpMethod = method
        request.httpBody = body.map { Data($0.utf8) }
        return request
    }

    /// One live path per line of the review: checkout, official and event sign-up, self-play, club and team join, direct
    /// messages, live location, publishing.
    private let closedWrites: [(String, String?, AgeGatedFeature)] = [
        ("/api/registration/create", nil, .eventRegistration), ("/api/registration/pay", nil, .paidOrders),
        ("/api/registration/pay/app", nil, .paidOrders), ("/api/pay/create", nil, .paidOrders),
        ("/api/pay/stripe/checkout", nil, .paidOrders), ("/api/platform-pass/orders", nil, .paidOrders),
        ("/api/platform-pass/orders/12/pay", nil, .paidOrders), ("/api/free-explore/bundle/order", nil, .paidOrders),
        ("/api/official/signup-command", nil, .eventRegistration),
        ("/api/official/signup-command", #"{"action":"signup","targetId":"7"}"#, .eventRegistration), ("/api/official/events/12/signup", nil, .eventRegistration),
        ("/api/club/event-ops/waitlist/join", nil, .eventRegistration), ("/api/club/activity/join", nil, .eventRegistration),
        ("/api/play/seat-invitations/claim", nil, .eventRegistration),
        ("/api/club/join", nil, .clubJoin), ("/api/team/create", nil, .clubJoin), ("/api/team/join", nil, .clubJoin),
        ("/api/team/apply", nil, .clubJoin), ("/api/team/command", #"{"action":"join","targetId":"7"}"#, .clubJoin),
        ("/api/marketing/product/order", nil, .paidOrders),
        ("/api/team/pickup/create", nil, .clubJoin), ("/api/team/pickup/join", nil, .clubJoin),
        ("/api/play/crew/create", nil, .clubJoin), ("/api/play/crew/join", nil, .clubJoin),
        ("/api/play/invites/iv_9x-Q/accept", "{}", .clubJoin), ("/api/club/create", nil, .clubJoin),
        ("/api/play/crew/phrases/send", nil, .directMessagesWithNonConnections), ("/api/play/invites", nil, .directMessagesWithNonConnections),
        ("/api/im/chain/create", nil, .directMessagesWithNonConnections), ("/api/im/chain/join", nil, .directMessagesWithNonConnections),
        ("/api/im/poll/create", nil, .directMessagesWithNonConnections),
        ("/api/club/event-ops/series/create", nil, .studioPublishing), ("/api/external-game/submissions/sub-9x/resubmit", nil, .studioPublishing),
        ("/api/club/post/comment/create", nil, .studioPublishing), ("/api/v1/community/posts/9/comments", nil, .studioPublishing),
        ("/api/comment/add", "owner_type=3&owner_id=9", .studioPublishing),
        ("/api/im/start", nil, .directMessagesWithNonConnections), ("/api/im/send", nil, .directMessagesWithNonConnections),
        ("/api/location-share/personal/grants", nil, .publicLocationVisibility), ("/api/roam/share/snapshot", nil, .publicLocationVisibility),
        ("/api/roam/presence-visibility", "sessionId=3&visible=true&consentVersion=v1", .publicLocationVisibility),
        ("/api/team/area/consent", #"{"activityId":"3","share":true}"#, .publicLocationVisibility),
        ("/api/template/publish", nil, .studioPublishing), ("/api/topic/v2/create", #"{"name":"x"}"#, .studioPublishing),
        ("/api/activity/publish", nil, .studioPublishing), ("/api/official/publish", nil, .studioPublishing),
        ("/api/creativesquare/action", nil, .studioPublishing), ("/api/club/post/create", nil, .studioPublishing),
        ("/api/v1/community/posts", nil, .studioPublishing), ("/api/v1/community/posts/9/publish", nil, .studioPublishing),
        ("/api/topic/update_user_status", #"{"expectedUserStatus":0,"id":5}"#, .studioPublishing),
        ("/api/template/updateLibraryStatus", #"{"publish_status":1,"template_id":5}"#, .studioPublishing)
    ]

    /// Never blocked.
    private let openRequests: [(String, String, String?)] = [
        ("/api/registration/cancel-refund", "POST", nil), ("/api/registration/cancel", "POST", nil),
        ("/api/free-explore/bundle/order/refund", "POST", nil), ("/api/free-explore/bundle/reservation", "POST", nil),
        ("/api/registration/scan_qr_code", "POST", nil), ("/api/registration/scan_dynamic_code", "POST", nil),
        ("/api/club/events/Checkin", "POST", nil), ("/api/registration/info", "POST", nil), ("/api/registration/list", "POST", nil),
        ("/api/order-center/detail", "POST", nil), ("/api/platform-pass/orders", "GET", nil),
        ("/api/platform-pass/apple/transactions", "POST", nil), ("/api/official/signup-command/query", "POST", nil),
        ("/api/official/signup-command", "POST", #"{"action":"attendance-claim","targetId":"7"}"#),
        ("/api/official/signup-command", "POST", #"{"action":"attendance-rotate","targetId":"7"}"#),
        ("/api/official/signup-command/cancel", "POST", nil), ("/api/club/event-ops/waitlist/cancel", "POST", nil),
        ("/api/support/ticket", "POST", nil), ("/api/support/tickets/list", "POST", nil),
        ("/api/community-trust/reports/submit", "POST", nil), ("/api/im/report", "POST", nil), ("/api/im/block", "POST", nil),
        ("/api/user/deregister/apply", "POST", nil), ("/api/user/deregister/cancel", "POST", nil), ("/api/logout", "POST", nil),
        ("/api/user/info", "POST", nil), ("/api/compliance/consents", "POST", nil), ("/api/club/quit", "POST", nil),
        ("/api/team/quit", "POST", nil), ("/api/team/command", "POST", #"{"action":"quit","targetId":"7"}"#),
        ("/api/location-share/personal/requests/7/revoke", "POST", "{}"), ("/api/roam/share/revoke", "POST", nil),
        ("/api/roam/presence-visibility", "POST", "sessionId=&visible=false&consentVersion="),
        ("/api/team/area/consent", "POST", #"{"activityId":"3","share":false}"#),
        ("/api/topic/v2/create", "POST", #"{"name":"x","saveDraft":1}"#),
        ("/api/topic/update_user_status", "POST", #"{"expectedUserStatus":1,"id":5}"#),
        ("/api/template/updateLibraryStatus", "POST", #"{"publish_status":0,"template_id":5}"#),
        ("/api/comment/add", "POST", "owner_type=1&owner_id=9"), ("/api/comment/add", "POST", "owner_type=2&owner_id=3"),
        ("/api/play/presence", "POST", #"{"scope":{},"visible":false}"#), ("/api/play/presence/leave", "POST", "{}"),
        ("/api/play/crew/leave", "POST", nil), ("/api/play/invites", "GET", nil), ("/api/play/invites/iv_9x-Q/decline", "POST", "{}"),
        ("/api/play/people/p_1/block", "POST", "{}"), ("/api/play/people/p_1/report", "POST", "{}"),
        ("/api/im/chain/withdraw", "POST", nil), ("/api/external-game/submissions/sub-9x/cancel", "POST", nil),
        ("/api/cart/settlement", "POST", nil), ("/api/coop/deposit/create/app", "POST", nil),
        ("/api/marketing/product/gifts/claim", "POST", nil), ("/api/withdrawal/create", "POST", nil),
        ("/api/merchant/info", "POST", nil), ("/api/merchant/reviews/create", "POST", nil),
        ("/api/activity/update_publish_status", "POST", #"{"id":5}"#),
        ("/api/template/draft", "POST", nil), ("/api/topic/list", "POST", nil), ("/api/im/messages", "GET", nil)
    ]

    func testAClosedSessionSendsNoneOfTheClosedWritesAndShowsThePageOncePerTap() async {
        let shown = close(), wire = Wire()
        let transport = ChinaReviewedProductionTransport(underlying: wire)
        for (index, (path, body, feature)) in closedWrites.enumerated() {
            let sent = request(path, body: body)
            XCTAssertEqual(AgeClosedRoutes.match(sent), .init(feature: feature, announces: true), path)
            do { _ = try await transport.send(sent); XCTFail(path) } catch { XCTAssertEqual(error as? APIError, .notConfigured, path) }
            XCTAssertEqual(shown.value, index + 1, path)
        }
        XCTAssertEqual(wire.paths, [])
    }

    func testAClosedSessionStillSendsEverythingThatIsNeverBlocked() async throws {
        let shown = close(), wire = Wire()
        let transport = ChinaReviewedProductionTransport(underlying: wire)
        for (path, method, body) in openRequests { _ = try await transport.send(request(path, method, body: body)) }
        XCTAssertEqual(wire.paths.count, openRequests.count)
        XCTAssertEqual(shown.value, 0)
    }

    func testRepeatedPositionsStopWithoutAPage() {
        let shown = close()
        for path in ["/api/play/presence", "/api/roam/presence", "/api/team/area/sync", "/api/location-share/personal/grants/4/observations"] {
            XCTAssertThrowsError(try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(request(path)), path)
        }
        XCTAssertEqual(shown.value, 0)
    }

    func testAnOpenSessionIsUnchanged() async throws {
        let wire = Wire(), transport = ChinaReviewedProductionTransport(underlying: wire)
        for (path, body, _) in closedWrites { _ = try await transport.send(request(path, body: body)) }
        XCTAssertEqual(wire.paths.count, closedWrites.count)
        for feature in AgeGatedFeature.allCases { XCTAssertTrue(AgeSessionGate.shared.enter(feature)) }
    }

    func testFormAndMultipartBodiesAreReadToo() {
        XCTAssertNil(AgeClosedRoutes.match(request("/api/roam/presence-visibility", body: "visible=false")))
        let boundary = "--b\r\nContent-Disposition: form-data; name=\"expectedUserStatus\"\r\n\r\n0\r\n--b--\r\n"
        XCTAssertEqual(AgeClosedRoutes.match(request("/api/topic/update_user_status", body: boundary))?.feature, .studioPublishing)
        XCTAssertNil(AgeClosedRoutes.match(request("/api/topic/update_user_status", body: boundary.replacingOccurrences(of: "\r\n0\r\n", with: "\r\n1\r\n"))))
    }

    @MainActor private final class Writer: MyProjectMutating {
        var sent: [MyProjectMutationRequest] = []
        func perform(_ request: MyProjectMutationRequest) async -> MyProjectMutationOutcome { sent.append(request); return .done }
    }

    /// The activity toggle has no status in its request: the flow decides, and only offline → online is closed.
    func testOnlyPuttingSomethingOnlineIsClosed() async {
        let shown = close(), writer = Writer()
        let model = MyProjectMutationModel(writer: writer, scope: "")
        await model.begin(.toggleOnline(biz: .activity, id: 5, currentlyOnline: false))
        XCTAssertTrue(writer.sent.isEmpty)
        XCTAssertEqual(shown.value, 1)
        await model.begin(.toggleOnline(biz: .activity, id: 5, currentlyOnline: true))
        XCTAssertEqual(writer.sent.count, 1)
        XCTAssertEqual(shown.value, 1)
        XCTAssertTrue(MyProjectMutation.setTemplateLibrary(id: 1, published: true).publishes)
        XCTAssertFalse(MyProjectMutation.delete(biz: .activity, id: 1).publishes)
    }

    /// A refused sign-up must not look like one that was sent.
    func testARefusedSignUpKeepsNoRequest() async {
        let shown = close(), wire = Wire(), store = Store()
        let service = PlayerGapService(baseURL: URL(string: "https://example.test")!, accountID: 7, token: { "synthetic-token" }, transport: wire)
        let flow = OfficialSignupCommandFlow(service: service, store: store, accountID: 7, eventID: 3)
        let state = await flow.start()
        XCTAssertNil(state)
        XCTAssertEqual(flow.phase, .idle)
        XCTAssertTrue(store.kept.isEmpty)
        XCTAssertEqual(wire.paths, [])
        XCTAssertEqual(shown.value, 1)
        AgeSessionGate.shared.set(closed: false)
        _ = await flow.start()
        XCTAssertEqual(wire.paths.count, 1)
    }
}
