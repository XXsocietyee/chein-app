import CheinRoute
import L01Frame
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

    private func harness() async throws -> (session: AppSession, vault: PhoneLinkVault, wire: PhoneLinkWire) {
        let suite = "phone-link-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        addTeardownBlock { defaults.removePersistentDomain(forName: suite) }
        let endpoint = "https://example.test/phone-link"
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
        let (session, vault, wire) = try await harness(), before = session.sessionRevision
        wire.linkReply = #"{"code":200,"result":"LINKED","token":"synthetic-7-new","data":{"id":7,"role":"player"}}"#
        session.phoneLinkFlow.open(from: .profile)
        await session.phoneLinkFlow.link(phone: phone, code: "482913")
        XCTAssertEqual(session.phoneLinkFlow.state.outcome, .linked(maskedPhone: "138****8001", memberChanged: false))
        XCTAssertEqual(session.token, "synthetic-7-new"); XCTAssertEqual(vault.value, "synthetic-7-new")
        XCTAssertEqual(session.account?.id, 7); XCTAssertNotEqual(session.sessionRevision, before)
    }

    func testJoinedSwitchesToTheKeptMember() async throws {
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

    /// The server ends the old sign-in before its answer arrives, so an unrelated 401 in between is not a sign-out.
    func testA401WhileLinkingDoesNotSignTheMemberOut() async throws {
        let (session, _, wire) = try await harness()
        wire.linkReply = #"{"code":200,"result":"LINKED","token":"synthetic-7-new","data":{"id":7,"role":"player"}}"#
        wire.duringLink = { session.expireIfCurrentCredential("synthetic-7") }
        session.phoneLinkFlow.open(from: .profile)
        await session.phoneLinkFlow.link(phone: phone, code: "482913")
        XCTAssertEqual(session.token, "synthetic-7-new"); XCTAssertNil(session.errorKey)
        session.expireIfCurrentCredential("synthetic-7-new")
        XCTAssertNil(session.account, "afterwards a 401 counts again")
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
