import CheinRoute
import Foundation
import L09ClubOffice
import XCTest
@testable import Questify

private final class CooperationVault: AppTokenStorage {
    var value: String? = "synthetic-7"
    var clears = 0
    func read() throws -> String? { value }
    func write(_ token: String) throws { value = token }
    func clear() throws { value = nil; clears += 1 }
}

private final class CooperationWire: HTTPTransport {
    var accountID = 7, status = 200
    var failure: Error?
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        guard let path = request.url?.path else { throw APIError.invalidRequest }
        if path.hasSuffix("/api/login/phone") {
            return (Data("{\"code\":200,\"token\":\"synthetic-new-\(accountID)\",\"data\":{\"id\":\(accountID),\"role\":\"player\"}}".utf8), 200)
        }
        if path.hasSuffix("/api/logout") { return (Data("{\"code\":200}".utf8), 200) }
        if let failure { throw failure }
        if status != 200 { return (Data(), status) }
        return (Data("{\"code\":200,\"appUser\":{\"id\":\(accountID),\"role\":\"player\"}}".utf8), 200)
    }
}

/// How the app behaves around the server's 30-day / 180-day session: the server ends it, the app only follows.
@MainActor final class ExpiredSessionCooperationTests: XCTestCase {
    private struct Harness {
        let root: AppCompositionRoot
        let session: AppSession
        let vault: CooperationVault
        let wire: CooperationWire
    }

    private func harness() async throws -> Harness {
        let suite = "expired-cooperation-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        addTeardownBlock { defaults.removePersistentDomain(forName: suite) }
        let endpoint = "https://example.test/expired-cooperation"
        let deployment = try ReviewedAppDeployment(market: .china, baseURL: endpoint,
            approvedBaseURLs: [.china: [endpoint]], verifiedCapabilities: [.domesticChinaPhone],
            bundleIdentifier: "test.expired.cooperation", realm: "synthetic")
        let vault = CooperationVault(), wire = CooperationWire()
        let root = AppCompositionRoot(deployment: .reviewed(deployment),
            storage: .init(defaults: defaults, tokenStore: { _ in vault }), makeTransport: { wire })
        let session = root.makeSession()
        await session.bootstrap()
        XCTAssertEqual(session.account?.id, 7)
        return Harness(root: root, session: session, vault: vault, wire: wire)
    }

    private func signIn(_ h: Harness, id: Int) async {
        h.wire.accountID = id; h.wire.status = 200; h.wire.failure = nil
        h.session.authChannels.cancel()
        await h.session.authChannels.loginWithPhone(phone: "10000000000", code: "123456")
        XCTAssertEqual(h.session.account?.id, id)
    }

    private func page(_ h: Harness) -> UInt64? {
        NativeSessionPageIdentity.revision(for: CheinSessionPage.externalGameImport, session: h.session)
    }

    func testSeveralSimultaneous401sShowOnePrompt() async throws {
        let h = try await harness()
        var state = SessionExpiryPresentationState()
        state.observe(.init(session: h.session))
        let session = h.session, stamp = session.gate.currentStamp, credential = session.token
        var prompts = 0
        await withTaskGroup(of: Void.self) { group in
            for _ in 0..<6 {
                group.addTask { @MainActor in
                    await Task.yield()
                    session.expireIfMatching(error: APIError.unauthorized, stamp: stamp, credential: credential)
                }
            }
            for await _ in group where state.observe(.init(session: session)) { prompts += 1 }
        }
        XCTAssertEqual(prompts, 1); XCTAssertEqual(h.vault.clears, 1); XCTAssertNil(session.account)
    }

    func testNetworkErrorsTimeoutsAndServerFailuresDoNotSignOut() async throws {
        let h = try await harness()
        let before = h.session.gate.currentStamp
        for code in [URLError.Code.timedOut, .notConnectedToInternet, .networkConnectionLost] {
            h.wire.failure = URLError(code)
            await h.session.refreshOwnAccount()
            XCTAssertEqual(h.session.account?.id, 7)
        }
        h.wire.failure = nil
        for status in [403, 429, 500, 502, 503, 504] {
            h.wire.status = status
            await h.session.refreshOwnAccount()
            XCTAssertEqual(h.session.account?.id, 7, "\(status)")
        }
        XCTAssertEqual(h.vault.value, "synthetic-7"); XCTAssertEqual(h.vault.clears, 0)
        XCTAssertEqual(h.session.gate.currentStamp, before); XCTAssertNil(h.session.errorKey)
    }

    func testColdStartKeepsTheAccountOnServerFailureAndEndsItOn401() async throws {
        for status in [500, 503] {
            let h = try await harness()
            h.wire.status = status
            let next = h.root.makeSession()
            await next.bootstrap()
            XCTAssertEqual(next.account?.id, 7, "\(status)"); XCTAssertEqual(next.token, "synthetic-7")
            XCTAssertTrue(next.accountRestoredOffline, "read again when the app is back in front")
            XCTAssertEqual(h.vault.clears, 0)
        }
        let h = try await harness()
        h.wire.status = 401
        let next = h.root.makeSession()
        await next.bootstrap()
        XCTAssertNil(next.account); XCTAssertEqual(h.vault.clears, 1)
    }

    func testOpenFormPageSurvivesExpiryAndTheSameAccountsSignIn() async throws {
        let h = try await harness()
        let open = page(h)
        h.wire.status = 401
        await h.session.refreshOwnAccount()
        XCTAssertNil(h.session.account); XCTAssertEqual(page(h), open); XCTAssertTrue(h.session.expiredPages.isHeld)
        await signIn(h, id: 7)
        XCTAssertEqual(page(h), open, "back on the same page with what was typed")
        XCTAssertNotEqual(NativeSessionPageIdentity.revision(for: "my-posts", session: h.session), open)
        h.wire.status = 401
        await h.session.refreshOwnAccount()
        await signIn(h, id: 8)
        XCTAssertNotEqual(page(h), open, "another account never gets the first one's form")
        let second = page(h)
        await h.session.logout()
        XCTAssertNotEqual(page(h), second)
    }

    /// An expiry keeps what this phone holds for the member (unsent head counts, seen photos) until somebody else signs in,
    /// also when the app was closed in between.
    func testAnotherPersonAfterAnExpiryFindsNoCopiesOfTheFirst() async throws {
        let counts = LeadGroupOutboxStore.prefix + "7.expired"
        addTeardownBlock { UserDefaults.standard.removeObject(forKey: counts) }
        for restarts in [false, true] {
            let h = try await harness()
            UserDefaults.standard.set(Data("{}".utf8), forKey: counts)
            h.wire.status = 401
            await h.session.refreshOwnAccount()
            XCTAssertNil(h.session.account)
            await signIn(h, id: 7)
            XCTAssertNotNil(UserDefaults.standard.object(forKey: counts), "the same person keeps the unsent work")
            h.wire.status = 401
            await h.session.refreshOwnAccount()
            var next = h
            if restarts {
                next = Harness(root: h.root, session: h.root.makeSession(), vault: h.vault, wire: h.wire)
                await next.session.bootstrap()
                XCTAssertNil(next.session.account)
            }
            await signIn(next, id: 8)
            XCTAssertNil(UserDefaults.standard.object(forKey: counts), "restarts: \(restarts)")
            await next.session.logout()
            XCTAssertNil(next.session.lastMemberID)
        }
    }

    private enum Change: CaseIterable { case signOutThenOther, expiryThenOther, expiryThenSame }

    private func run(_ change: Change, _ h: Harness) async {
        if change == .signOutThenOther {
            await h.session.logout()
        } else {
            h.wire.status = 401
            await h.session.refreshOwnAccount()
        }
        XCTAssertNil(h.session.account)
    }

    /// What one member answered or chose is asked again of the next one; the same person after an expiry keeps it.
    func testAnswersOfOneMemberNeverCountForTheNext() async throws {
        let defaults = UserDefaults.standard, keys = DeletedAccountLocalData.memberAnswerKeys
        XCTAssertEqual(Set(keys), ["roamLivePurposeAcceptedV1", "hiddenStampIDsV1", "l01.userBg"])
        addTeardownBlock { for key in keys { UserDefaults.standard.removeObject(forKey: key) } }
        for change in Change.allCases {
            let h = try await harness()
            for key in keys { defaults.set("answered", forKey: key) }
            await run(change, h)
            let same = change == .expiryThenSame
            await signIn(h, id: same ? 7 : 8)
            for key in keys { XCTAssertEqual(defaults.object(forKey: key) != nil, same, "\(change) \(key)") }
            await h.session.logout()
        }
    }

    /// QA1226-D-06: region and dial code go at a sign-out and for another person. An expiry alone keeps them.
    func testTheMarketHintsGoWithTheMember() async throws {
        let defaults = UserDefaults.standard
        let keys = [UserMarketMemory.accountRegionKey, UserMarketMemory.signInDialCodeKey]
        addTeardownBlock { for key in keys { UserDefaults.standard.removeObject(forKey: key) } }
        for change in Change.allCases {
            let h = try await harness()
            defaults.set("US", forKey: keys[0]); defaults.set("+1", forKey: keys[1])
            await run(change, h)
            for key in keys { XCTAssertEqual(defaults.object(forKey: key) != nil, change != .signOutThenOther, "\(change) \(key)") }
            let same = change == .expiryThenSame
            await signIn(h, id: same ? 7 : 8)
            for key in keys { XCTAssertEqual(defaults.object(forKey: key) != nil, same, "\(change) \(key)") }
            await h.session.logout()
        }
    }

    func testDecliningGoesOnAsAGuestWithoutAnotherPrompt() async throws {
        let h = try await harness()
        var state = SessionExpiryPresentationState()
        state.observe(.init(session: h.session))
        let stamp = h.session.gate.currentStamp, credential = h.session.token
        h.wire.status = 401
        await h.session.refreshOwnAccount()
        XCTAssertTrue(state.observe(.init(session: h.session)))
        state.dismissPrompt(try XCTUnwrap(state.prompt))
        // Late replies to the old session and new guest reads that are refused.
        h.session.expireIfMatching(error: APIError.unauthorized, stamp: stamp, credential: credential)
        h.session.expireIfMatching(error: APIError.unauthorized, stamp: h.session.gate.currentStamp, credential: h.session.token)
        await h.session.refreshOwnAccount()
        XCTAssertFalse(state.observe(.init(session: h.session)))
        XCTAssertNil(state.active); XCTAssertNil(h.session.account); XCTAssertEqual(h.vault.clears, 1)
    }

    func testUnsentChatTextComesBackForTheSameAccountOnly() {
        @MainActor final class Writer: MessageActionWriting {
            var identity: MessagingReadIdentity?
            let isConfigured = true
            init(_ account: Int) { identity = .init(accountID: account, epoch: 1) }
            func send(_ intent: MessageTextIntent, expectedIdentity: MessagingReadIdentity) async throws -> MessagingMessage { throw APIError.notConfigured }
        }
        func composer(_ account: Int, _ writer: Writer, conversation: Int = 9) -> MessageComposerModel {
            let model = MessageComposerModel(.init(accountID: account, conversationID: conversation, writer: writer))
            model.observe(); return model
        }
        MessageComposerModel.forgetKeptDrafts()
        let writer = Writer(7), open = composer(7, writer)
        open.draft = "see you at the gate"
        writer.identity = nil // the session expired; the chat page goes away with it
        open.retire()
        XCTAssertEqual(composer(8, Writer(8)).draft, "")
        XCTAssertEqual(composer(7, Writer(7), conversation: 10).draft, "")
        XCTAssertEqual(composer(7, Writer(7)).draft, "see you at the gate")
        XCTAssertEqual(composer(7, Writer(7)).draft, "", "restored once")
        let left = composer(7, Writer(7)); left.draft = "left on purpose"; left.retire()
        XCTAssertEqual(composer(7, Writer(7)).draft, "", "leaving a chat still drops the text")
    }

    func testLoginRegionsUseTheSharedCountryCodes() {
        XCTAssertEqual(PhoneCountryCode.china.loginRegion.dialCode, PhoneCountryCode.china.dialCode)
        let us = PhoneCountryCode.unitedStates.loginRegion
        XCTAssertEqual(us.dialCode, PhoneCountryCode.unitedStates.dialCode)
        XCTAssertEqual(us.full("4155550132"), "+1 (415) 555-0132")
        for raw in ["4155550132", "1155550132", "4151550132", "415555013"] {
            let code = PhoneCountryCode.unitedStates
            XCTAssertEqual(us.rule.isValid(code.fieldText(raw)), code.isValid(raw), raw)
        }
    }
}

@MainActor final class L01ProfileReadTests: XCTestCase {
    private func read(profile: String? = "p", growth: String? = "g", orders: String? = "o", stamps: Int? = 3,
                      current: @escaping @MainActor () -> Bool = { true }) async -> (profile: String?, growth: String?, orders: String?, stamps: Int?)? {
        await L01ProfileRead.parts(isCurrent: current, hasGrowth: { (value: String) in value != "empty" },
                                   profile: { profile }, growth: { growth }, orders: { orders }, stamps: { stamps })
    }

    func testEachPartMayBeMissing() async {
        let whole = await read()
        XCTAssertEqual(whole?.profile, "p"); XCTAssertEqual(whole?.growth, "g"); XCTAssertEqual(whole?.orders, "o"); XCTAssertEqual(whole?.stamps, 3)
        let noProfile = await read(profile: nil)
        XCTAssertNotNil(noProfile); XCTAssertNil(noProfile?.profile); XCTAssertEqual(noProfile?.stamps, 3)
        let noGrowth = await read(growth: nil)
        XCTAssertNotNil(noGrowth); XCTAssertNil(noGrowth?.growth); XCTAssertEqual(noGrowth?.profile, "p")
        let noOrders = await read(orders: nil)
        XCTAssertNotNil(noOrders); XCTAssertNil(noOrders?.orders); XCTAssertEqual(noOrders?.profile, "p")
        let noStamps = await read(stamps: nil)
        XCTAssertNotNil(noStamps); XCTAssertNil(noStamps?.stamps); XCTAssertEqual(noStamps?.profile, "p")
    }

    func testFailsOnlyWhenEveryPartIsMissing() async {
        let none = await read(profile: nil, growth: nil, orders: nil, stamps: nil)
        XCTAssertNil(none)
        let emptyGrowth = await read(profile: nil, growth: "empty", orders: nil, stamps: nil)
        XCTAssertNil(emptyGrowth, "an overview without center and progress is a missing part")
        let onlyStamps = await read(profile: nil, growth: nil, orders: nil, stamps: 0)
        XCTAssertEqual(onlyStamps?.stamps, 0)
    }

    func testAccountSwitchWhileLoadingDropsTheResult() async {
        var account = 7
        let result = await L01ProfileRead.parts(isCurrent: { account == 7 }, hasGrowth: { (_: String) in true },
            profile: { () async -> String? in account = 8; return "p" }, growth: { () async -> String? in "g" },
            orders: { () async -> String? in "o" }, stamps: { 1 })
        XCTAssertNil(result)
    }

    func testPartsAreReadAtTheSameTime() async {
        var started = 0
        // Each part answers only after all four have started; one after the other would never get there.
        @MainActor func part<Value>(_ value: Value) async -> Value? {
            started += 1
            for _ in 0..<10_000 { if started == 4 { return value }; await Task.yield() }
            return nil
        }
        let result = await L01ProfileRead.parts(isCurrent: { true }, hasGrowth: { (_: String) in true },
            profile: { await part("p") }, growth: { await part("g") }, orders: { await part("o") }, stamps: { await part(1) })
        XCTAssertEqual(result?.profile, "p"); XCTAssertEqual(result?.growth, "g"); XCTAssertEqual(result?.orders, "o"); XCTAssertEqual(result?.stamps, 1)
    }
}
