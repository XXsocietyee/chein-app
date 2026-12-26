import CheinRoute
import L01Frame
import L09ClubOffice
import L15Account
import XCTest
@testable import Questify

private final class PhoneLinkVault: AppTokenStorage {
    var value: String? = "synthetic-7"
    func read() throws -> String? { value }
    func write(_ token: String) throws { value = token }
    func clear() throws { value = nil }
}

private final class PhoneLinkWire: HTTPTransport {
    var requests: [URLRequest] = []
    /// `POST api/config/features` data.
    var flags = "{}"
    var linkReply = #"{"code":500,"errorCode":"ACCOUNT_LINK_DISABLED"}"#
    var confirmReply = #"{"code":500,"errorCode":"ACCOUNT_LINK_TICKET_INVALID"}"#
    /// Runs while the link request is out.
    var duringLink: (@MainActor () -> Void)?
    var paths: [String] { requests.compactMap { $0.url?.path } }

    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        let path = request.url?.path ?? "", token = request.value(forHTTPHeaderField: "Authorization") ?? ""
        if path.hasSuffix("/api/userInfo") {
            let id = token.split(separator: "-").compactMap { Int($0) }.first ?? 7
            return (Data("{\"code\":200,\"appUser\":{\"id\":\(id),\"role\":\"player\"}}".utf8), 200)
        }
        if path.hasSuffix("/api/config/features") { return (Data("{\"code\":200,\"data\":\(flags)}".utf8), 200) }
        if path.hasSuffix("/api/account/phone/link/confirm") { return (Data(confirmReply.utf8), 200) }
        if path.hasSuffix("/api/account/phone/link") {
            await duringLink?()
            return (Data(linkReply.utf8), 200)
        }
        return (Data(#"{"code":200}"#.utf8), 200)
    }
}

/// Phone linking on a real `AppSession` with a synthetic server: the new token, a changed member, and the flag.
@MainActor final class AppSessionPhoneLinkTests: XCTestCase {
    private let phone = "13800008001"
    /// The app's network gate admits the two link routes (`AccountPhoneLinkContract.accepts`). If that branch is taken out
    /// again, set this back to true: the tests that need the routes are then skipped and the closed gate is checked.
    private static let linkRoutesClosed = false
    private func needsLinkRoutes() throws {
        try XCTSkipIf(Self.linkRoutesClosed, "Phone linking is off in 1.0, the network gate refuses its routes")
    }

    private func harness() async throws -> (session: AppSession, vault: PhoneLinkVault, wire: PhoneLinkWire) {
        let suite = "phone-link-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        addTeardownBlock { defaults.removePersistentDomain(forName: suite) }
        // One host per harness: the feature flags are cached for the whole process by host, member and epoch
        // (`PlatformTelemetryFlagCache`, 739400f3f), and every new session starts at the same epoch.
        let endpoint = "https://example.test/" + suite
        let deployment = try ReviewedAppDeployment(market: .china, baseURL: endpoint, approvedBaseURLs: [.china: [endpoint]],
            verifiedCapabilities: [.domesticChinaPhone], bundleIdentifier: "test.phone.link", realm: "synthetic")
        let vault = PhoneLinkVault(), wire = PhoneLinkWire()
        let root = AppCompositionRoot(deployment: .reviewed(deployment), storage: .init(defaults: defaults, tokenStore: { _ in vault }), makeTransport: { wire })
        let session = root.makeSession()
        await session.bootstrap()
        XCTAssertEqual(session.account?.id, 7)
        return (session, vault, wire)
    }

    func testLinkedReplacesTheTokenAndKeepsTheMember() async throws {
        try needsLinkRoutes()
        let (session, vault, wire) = try await harness(), before = session.sessionRevision
        wire.linkReply = #"{"code":200,"result":"LINKED","token":"synthetic-7-new","data":{"id":7,"role":"player"}}"#
        session.phoneLinkFlow.open(from: .profile)
        await session.phoneLinkFlow.link(phone: phone, code: "482913")
        XCTAssertEqual(session.phoneLinkFlow.state.outcome, .linked(maskedPhone: "138****8001", memberChanged: false))
        XCTAssertEqual(session.token, "synthetic-7-new"); XCTAssertEqual(vault.value, "synthetic-7-new")
        XCTAssertEqual(session.account?.id, 7); XCTAssertNotEqual(session.sessionRevision, before)
    }

    func testJoinedSwitchesToTheKeptMember() async throws {
        try needsLinkRoutes()
        let (session, vault, wire) = try await harness()
        wire.linkReply = #"{"code":500,"errorCode":"ACCOUNT_LINK_CONFIRM_REQUIRED","nextStep":"CONFIRM","linkTicket":"one-time"}"#
        wire.confirmReply = #"{"code":200,"result":"JOINED","token":"synthetic-9","data":{"id":9,"role":"player"}}"#
        session.phoneLinkFlow.open(from: .checkout)
        await session.phoneLinkFlow.link(phone: phone, code: "482913")
        XCTAssertEqual(session.account?.id, 7, "nothing changes before the tap")
        await session.phoneLinkFlow.join()
        XCTAssertEqual(session.account?.id, 9); XCTAssertEqual(vault.value, "synthetic-9")
        XCTAssertEqual(session.phoneLinkFlow.state.outcome, .linked(maskedPhone: "138****8001", memberChanged: true))
    }

    private func join(_ session: AppSession, _ wire: PhoneLinkWire, as member: Int) async {
        wire.linkReply = #"{"code":500,"errorCode":"ACCOUNT_LINK_CONFIRM_REQUIRED","nextStep":"CONFIRM","linkTicket":"one-time"}"#
        wire.confirmReply = "{\"code\":200,\"result\":\"JOINED\",\"token\":\"synthetic-\(member)-new\",\"data\":{\"id\":\(member),\"role\":\"player\"}}"
        session.phoneLinkFlow.open(from: .profile)
        await session.phoneLinkFlow.link(phone: phone, code: "482913")
        await session.phoneLinkFlow.join()
    }

    /// Fills what this phone keeps for a member and returns the names of the stores that still hold something.
    private func fillMemberStores(_ session: AppSession) throws -> () -> [String] {
        let run = "phone-link-run", titles = "quest-cert.labels", counts = LeadGroupOutboxStore.prefix + "7.1"
        _ = try MyDataCopyFileStore.write(Data("{}".utf8), requestNo: "1")
        PlayNodesFileCache.shared.write(.object(["a": .bool(true)]), key: run)
        UserDefaults.standard.set(Data("{}".utf8), forKey: titles)
        UserDefaults.standard.set(Data("{}".utf8), forKey: counts)
        UserDefaults.standard.set(true, forKey: DeletedAccountLocalData.scanUploadConsentKey)
        session.pendingDeepLink = .roamGo
        return {
            var left: [String] = []
            if !MyDataCopyFileStore.isEmpty() { left.append("data copy") }
            if PlayNodesFileCache.shared.read(key: run) != nil { left.append("offline play") }
            if UserDefaults.standard.object(forKey: titles) != nil { left.append("ticket titles") }
            if UserDefaults.standard.object(forKey: counts) != nil { left.append("head counts") }
            if UserDefaults.standard.bool(forKey: DeletedAccountLocalData.scanUploadConsentKey) { left.append("upload consent") }
            if session.pendingDeepLink != nil { left.append("link") }
            return left
        }
    }

    /// Signing out and a changed member go through the same clean-up (`AppSession.forgetMember`).
    func testAChangedMemberLeavesTheSameNothingBehindAsSigningOut() async throws {
        let left = try await harness(), afterLogout = try fillMemberStores(left.session)
        XCTAssertGreaterThanOrEqual(afterLogout().count, 4, "the stores are filled")
        await left.session.logout()
        XCTAssertNil(left.session.account); XCTAssertEqual(afterLogout(), [])

        try needsLinkRoutes()
        let joined = try await harness(), afterJoin = try fillMemberStores(joined.session)
        await join(joined.session, joined.wire, as: 9)
        XCTAssertEqual(joined.session.account?.id, 9); XCTAssertEqual(afterJoin(), [])
    }

    func testTheSameMemberKeepsTheirWaitingWork() async throws {
        let (session, _, wire) = try await harness(), left = try fillMemberStores(session)
        await join(session, wire, as: 7)
        XCTAssertEqual(session.account?.id, 7)
        XCTAssertTrue(left().contains("head counts")); XCTAssertTrue(left().contains("ticket titles"))
        await session.logout()
        XCTAssertEqual(left(), [])
    }

    /// The server closes an account that looks empty to it; its drafts are only on this phone.
    func testStoriesOfTheClosedAccountStayReachable() async throws {
        try needsLinkRoutes()
        let (session, _, wire) = try await harness(), id = "phone-link-" + UUID().uuidString
        let closed = try Studio2DraftStore(accountID: "7"), kept = try Studio2DraftStore(accountID: "9")
        addTeardownBlock { try? closed.delete(id); try? kept.delete(id) }
        try closed.save(Studio2Draft(id: id, title: "draft"))
        await join(session, wire, as: 9)
        XCTAssertEqual(try kept.load(id)?.title, "draft"); XCTAssertNil(try closed.load(id))
    }

    /// The server ends the old sign-in before its answer arrives, so an unrelated 401 in between is not a sign-out.
    func testA401WhileLinkingDoesNotSignTheMemberOut() async throws {
        try needsLinkRoutes()
        let (session, _, wire) = try await harness()
        wire.linkReply = #"{"code":200,"result":"LINKED","token":"synthetic-7-new","data":{"id":7,"role":"player"}}"#
        wire.duringLink = { session.expireIfCurrentCredential("synthetic-7") }
        session.phoneLinkFlow.open(from: .profile)
        await session.phoneLinkFlow.link(phone: phone, code: "482913")
        XCTAssertEqual(session.token, "synthetic-7-new"); XCTAssertNil(session.errorKey)
        session.expireIfCurrentCredential("synthetic-7-new")
        XCTAssertNil(session.account, "afterwards a 401 counts again")
    }

    /// Even with the server's flag on, 1.0 sends no link request.
    func testNoLinkRequestLeavesThePhoneWhileTheRoutesAreClosed() async throws {
        try XCTSkipUnless(Self.linkRoutesClosed, "The link routes are open")
        let (session, _, wire) = try await harness()
        wire.flags = #"{"accountLink":true}"#
        session.phoneLinkFlow.open(from: .profile)
        await session.phoneLinkFlow.link(phone: phone, code: "482913")
        XCTAssertEqual(session.phoneLinkFlow.state.outcome, .disabled)
        XCTAssertFalse(wire.paths.contains { $0.contains("/account/phone/link") })
        XCTAssertEqual(session.token, "synthetic-7")
    }

    func testTheFeatureIsOffWithoutTheFlagAndAfterADisabledAnswer() async throws {
        let off = try await harness()
        let missing = await off.session.phoneLinkOffered()
        XCTAssertFalse(missing)
        XCTAssertFalse(off.wire.paths.contains { $0.contains("/account/phone/link") })

        let on = try await harness()
        on.wire.flags = #"{"accountLink":true}"#
        let offered = await on.session.phoneLinkOffered()
        XCTAssertTrue(offered)
        on.session.phoneLinkFlow.open(from: .profile)
        await on.session.phoneLinkFlow.link(phone: phone, code: "482913")
        XCTAssertEqual(on.session.phoneLinkFlow.state.outcome, .disabled)
        let afterwards = await on.session.phoneLinkOffered()
        XCTAssertFalse(afterwards)
    }

    func testTheFormModelEndsOnceAndForgetsTheInput() async throws {
        try needsLinkRoutes()
        let (session, _, wire) = try await harness()
        wire.linkReply = #"{"code":500,"errorCode":"ACCOUNT_LINK_REVIEW_REQUIRED","reviewOpen":true}"#
        let model = PhoneLinkFormModel(flow: session.phoneLinkFlow)
        var endings: [AccountPhoneLinkOutcome] = []
        model.onOutcome = { endings.append($0) }
        model.open(from: .checkout)
        model.setPhone(phone); model.setCode("482913")
        await session.phoneLinkFlow.link(phone: model.phone, code: model.code)
        XCTAssertEqual(model.ask, .payOrContact); XCTAssertEqual(model.code, "")
        model.continueToPay()
        XCTAssertEqual(endings, [.payWith(phone: phone)]); XCTAssertEqual(model.phone, ""); XCTAssertNil(model.ask)
        model.close()
        XCTAssertEqual(endings.count, 1); XCTAssertEqual(session.token, "synthetic-7")
    }

    func testPagesOnlyEverSeeTheMaskedNumber() {
        XCTAssertEqual(CheinPhoneLinkResult(.payWith(phone: phone)), .payWith(maskedPhone: "138****8001"))
        XCTAssertEqual(CheinPhoneLinkResult(.contactSupport(reviewOpen: false)), .contactSupport(reviewOpen: false))
        XCTAssertEqual(CheinPhoneLinkResult(.disabled), .unavailable)
        XCTAssertEqual(CheinPhoneLinkResult(.signedOut), .closed)
    }
}
