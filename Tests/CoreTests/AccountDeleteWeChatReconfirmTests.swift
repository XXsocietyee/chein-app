import Foundation
import XCTest
@testable import QuestifyCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

// st-wechat-reconfirm: a signed-in member confirms an account deletion with WeChat. Synthetic driver only;
// these tests never load the vendor SDK and never call a server.

@MainActor
private final class ReconfirmDriverFixture: WeChatSDKAuthDriving {
    var isLinked = true
    var isInstalledAndSupported = true
    var requests: [WeChatAppAuthorizationRequest] = []
    var responses: [(WeChatSDKAuthResponse) -> Void] = []
    var detaches = 0
    func register(_ configuration: WeChatSDKConfiguration) -> Bool { true }
    func send(_ request: WeChatAppAuthorizationRequest, launched: @escaping (Bool) -> Void,
              response: @escaping (WeChatSDKAuthResponse) -> Void) {
        requests.append(request); responses.append(response)
    }
    func detach() { detaches += 1 }
}

@MainActor
private final class ReconfirmExchangeFixture: WeChatAppExchanging {
    var codes: [String] = []
    func exchange(code: String) async throws -> LoginResult {
        codes.append(code)
        return LoginResult(token: "fixture-token", account: try JSONDecoder().decode(Account.self, from: Data(#"{"id":7}"#.utf8)))
    }
    func currentAccount(token: String) async throws -> Account {
        try JSONDecoder().decode(Account.self, from: Data(#"{"id":7}"#.utf8))
    }
}

private final class ReconfirmHTTPFake: HTTPTransport {
    var requests: [URLRequest] = []
    var responses: [String]
    init(_ responses: [String]) { self.responses = responses }
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        guard !responses.isEmpty else { throw URLError(.timedOut) }
        return (Data(responses.removeFirst().utf8), 200)
    }
}
@MainActor private final class ReconfirmAuthFake: AuthChannelServing {
    func sendSMSCode(phone: String) async throws {}
    func loginWithPhone(phone: String, code: String) async throws -> LoginResult { throw ComplianceFailure.unavailable }
    func loginWithApple(identityToken: String) async throws -> LoginResult { throw ComplianceFailure.unavailable }
    func currentAccount(token: String) async throws -> Account { throw ComplianceFailure.unavailable }
}
@MainActor private final class ReconfirmEffectsFake: ComplianceRoamEffects {
    func stopTracking() async throws {}
    func clearMapPrivacy() async throws {}
    func invalidateMapPrivacyCaches() {}
}

@MainActor
final class AccountDeleteWeChatReconfirmTests: XCTestCase {
    private var member: Int? = 7
    private var busy = false
    private var epoch: UInt64 = 1
    private var finished: [AccountDeleteWeChatReconfirm.Outcome] = []

    private func approved() -> WeChatAppAuthGate {
        var gate = WeChatAppAuthGate()
        gate.sdkVerified = true; gate.providerVerified = true; gate.legalVerified = true
        gate.appleAlternativeVerified = true; gate.liveExchangeApproved = true
        return gate
    }
    private func context() -> WeChatAppAuthContext {
        .init(session: .init(epoch: epoch, accountID: member, isBusy: busy), market: .china, namespace: "fixture.cn")
    }
    private func configuration() throws -> WeChatSDKConfiguration {
        try .init(appID: "wxFixture", universalLink: URL(string: "https://fixture.example/wechat/")!,
                  urlCallbacks: [.init(host: "fixture-auth", path: "/reply")],
                  universalLinkCallbacks: [.init(host: "fixture.example", path: "/wechat/reply")])
    }
    private func adapter(_ driver: ReconfirmDriverFixture, configured: Bool = true) throws -> WeChatSDKAuthAdapter {
        WeChatSDKAuthAdapter(driver: driver, configuration: configured ? try configuration() : nil,
                             gate: { self.approved() }, context: { self.context() })
    }
    private func reconfirm(_ adapter: WeChatSDKAuthAdapter?, timeout: UInt64 = 120_000_000_000,
                           grace: UInt64 = 5_000_000_000) -> AccountDeleteWeChatReconfirm {
        AccountDeleteWeChatReconfirm(adapter: adapter, member: { self.member }, timeoutNanoseconds: timeout,
                                     returnGraceNanoseconds: grace)
    }
    private func settle() async { for _ in 0..<30 { await Task.yield() } }

    // MARK: the sign-in path is unchanged

    func testSignInStillRefusedWhileSignedInAndStillWorksSignedOut() async throws {
        let driver = ReconfirmDriverFixture(), service = ReconfirmExchangeFixture()
        let adapter = try adapter(driver)
        var outcomes: [String] = []
        // Signed in: the sign-in purpose refuses exactly as before, nothing reaches WeChat.
        adapter.start(.init(attemptID: UUID(), state: UUID().uuidString)) { _, outcome in
            if case .unavailable = outcome { outcomes.append("unavailable") } else { outcomes.append("other") }
        }
        XCTAssertEqual(outcomes, ["unavailable"]); XCTAssertTrue(driver.requests.isEmpty)
        XCTAssertFalse(context().permitsLogin)
        let signIn = WeChatAppAuthCoordinator(adapter: adapter, service: service, gate: { self.approved() },
                                              context: { self.context() }, commit: { _, _ in XCTFail(); return false })
        XCTAssertFalse(signIn.canStart)

        // Signed out: the normal sign-in runs, exchanges once and commits once.
        member = nil
        var commits = 0
        let signedOut = WeChatAppAuthCoordinator(adapter: adapter, service: service, gate: { self.approved() },
                                                 context: { self.context() }, commit: { _, _ in commits += 1; return true })
        XCTAssertTrue(signedOut.canStart)
        signedOut.start()
        let state = driver.requests[0].state
        driver.responses[0](.init(state: state, code: "synthetic", errorCode: 0))
        await waitUntil("the sign-in to finish") { signedOut.phase == .signedIn }
        XCTAssertEqual(service.codes, ["synthetic"]); XCTAssertEqual(commits, 1); XCTAssertEqual(signedOut.phase, .signedIn)
    }

    func testReconfirmIsRefusedWhenSignedOutOrForAnotherMember() throws {
        let driver = ReconfirmDriverFixture(); let adapter = try adapter(driver)
        var results: [String] = []
        member = nil
        adapter.startAccountDeleteReconfirm(.init(attemptID: UUID(), state: UUID().uuidString), memberID: 7) { _, outcome in
            if case .unavailable = outcome { results.append("unavailable") }
        }
        member = 8
        adapter.startAccountDeleteReconfirm(.init(attemptID: UUID(), state: UUID().uuidString), memberID: 7) { _, outcome in
            if case .unavailable = outcome { results.append("unavailable") }
        }
        XCTAssertEqual(results, ["unavailable", "unavailable"]); XCTAssertTrue(driver.requests.isEmpty)
        XCTAssertFalse(context().permitsAccountDeleteReconfirm(memberID: 7))
        XCTAssertTrue(context().permitsAccountDeleteReconfirm(memberID: 8))
        XCTAssertFalse(context().permitsAccountDeleteReconfirm(memberID: 0))
    }

    func testReconfirmNeverExchangesOrCommitsAndBlocksASecondRequest() async throws {
        let driver = ReconfirmDriverFixture(); let adapter = try adapter(driver)
        let value = reconfirm(adapter)
        let task = Task { await value.run(memberID: 7) }
        await waitUntil("request 1 to reach WeChat") { driver.requests.count == 1 }
        XCTAssertTrue(value.isRunning)
        // One request at a time, across both purposes.
        let second = await value.run(memberID: 7)
        XCTAssertEqual(second, .failed)
        var signInOutcome = ""
        adapter.start(.init(attemptID: UUID(), state: UUID().uuidString)) { _, outcome in
            if case .launchFailed = outcome { signInOutcome = "launchFailed" }
        }
        XCTAssertEqual(signInOutcome, "launchFailed")
        XCTAssertEqual(driver.requests.count, 1)
        XCTAssertEqual(driver.requests[0].scope, "snsapi_userinfo")
        driver.responses[0](.init(state: driver.requests[0].state, code: "071synthetic", errorCode: 0))
        let result = await task.value
        XCTAssertEqual(result, .code("071synthetic"))
        XCTAssertFalse(value.isRunning)
    }

    // MARK: replies that are dropped

    func testReplyWithAnotherStateIsDroppedAndTheRightOneArrivesOnce() async throws {
        let driver = ReconfirmDriverFixture(); let value = reconfirm(try adapter(driver))
        finished = []
        let task = Task { let outcome = await value.run(memberID: 7); self.finished.append(outcome); return outcome }
        await waitUntil("request 1 to reach WeChat") { driver.requests.count == 1 }
        driver.responses[0](.init(state: "unrelated", code: "wrong", errorCode: 0))
        driver.responses[0](.init(state: "unrelated", code: nil, errorCode: -2))
        await settle()
        XCTAssertTrue(finished.isEmpty); XCTAssertTrue(value.isRunning)
        let state = driver.requests[0].state
        driver.responses[0](.init(state: state, code: "right", errorCode: 0))
        driver.responses[0](.init(state: state, code: "duplicate", errorCode: 0))
        let result = await task.value
        await settle()
        XCTAssertEqual(result, .code("right")); XCTAssertEqual(finished, [.code("right")])
    }

    func testReplyAfterTheMemberChangedOrSignedOutIsDropped() async throws {
        for change in [{ (test: AccountDeleteWeChatReconfirmTests) in test.member = 8 },
                       { (test: AccountDeleteWeChatReconfirmTests) in test.member = nil },
                       { (test: AccountDeleteWeChatReconfirmTests) in test.epoch = 2 }] {
            member = 7; epoch = 1
            let driver = ReconfirmDriverFixture(); let value = reconfirm(try adapter(driver))
            let task = Task { await value.run(memberID: 7) }
            await waitUntil("request 1 to reach WeChat") { driver.requests.count == 1 }
            change(self)
            driver.responses[0](.init(state: driver.requests[0].state, code: "stale", errorCode: 0))
            let result = await task.value
            XCTAssertEqual(result, .failed)
        }
    }

    func testReplyForTheSignInPurposeNeverReachesTheDeletePage() async throws {
        // A sign-in request that started signed out cannot hand its code to a delete reconfirmation.
        member = nil
        let driver = ReconfirmDriverFixture(); let adapter = try adapter(driver)
        var signIn: [String] = []
        adapter.start(.init(attemptID: UUID(), state: "sign-in-state")) { _, outcome in
            if case .code(let code) = outcome { signIn.append(code) } else { signIn.append("ended") }
        }
        member = 7
        let value = reconfirm(adapter)
        let result = await value.run(memberID: 7)
        XCTAssertEqual(result, .failed)
        driver.responses[0](.init(state: "sign-in-state", code: "signin-code", errorCode: 0))
        // The member signed in meanwhile: the sign-in reply is stale for its own purpose too.
        XCTAssertEqual(signIn, ["ended"])
        XCTAssertEqual(driver.requests.count, 1)
    }

    func testLateReplyAfterTheTimeLimitIsDropped() async throws {
        let driver = ReconfirmDriverFixture(); let value = reconfirm(try adapter(driver), timeout: 20_000_000)
        let task = Task { await value.run(memberID: 7) }
        await waitUntil("request 1 to reach WeChat") { driver.requests.count == 1 }
        let state = driver.requests[0].state
        let result = await task.value
        XCTAssertEqual(result, .failed); XCTAssertFalse(value.isRunning)
        driver.responses[0](.init(state: state, code: "late", errorCode: 0))
        await settle()
        XCTAssertFalse(value.isRunning)
    }

    func testCancelInWeChatIsCancelledNotAnError() async throws {
        let driver = ReconfirmDriverFixture(); let value = reconfirm(try adapter(driver))
        let task = Task { await value.run(memberID: 7) }
        await waitUntil("request 1 to reach WeChat") { driver.requests.count == 1 }
        driver.responses[0](.init(state: driver.requests[0].state, code: nil, errorCode: -2))
        let cancelled = await task.value
        XCTAssertEqual(cancelled, .cancelled)
        let denied = Task { await value.run(memberID: 7) }
        await waitUntil("request 2 to reach WeChat") { driver.requests.count == 2 }
        driver.responses[1](.init(state: driver.requests[1].state, code: nil, errorCode: -4))
        let deniedResult = await denied.value
        XCTAssertEqual(deniedResult, .failed)
        let closed = Task { await value.run(memberID: 7) }
        await waitUntil("request 3 to reach WeChat") { driver.requests.count == 3 }
        value.cancel()
        let closedResult = await closed.value
        XCTAssertEqual(closedResult, .cancelled)
    }

    // MARK: offered only when WeChat is installed and the SDK is configured

    func testNotInstalledOrNotConfiguredIsNotOffered() throws {
        let installed = ReconfirmDriverFixture()
        XCTAssertTrue(reconfirm(try adapter(installed)).isAvailable)
        let missing = ReconfirmDriverFixture(); missing.isInstalledAndSupported = false
        XCTAssertFalse(reconfirm(try adapter(missing)).isAvailable)
        let unlinked = ReconfirmDriverFixture(); unlinked.isLinked = false
        XCTAssertFalse(reconfirm(try adapter(unlinked)).isAvailable)
        XCTAssertFalse(reconfirm(try adapter(ReconfirmDriverFixture(), configured: false)).isAvailable)
        XCTAssertFalse(reconfirm(nil).isAvailable)

        XCTAssertEqual(AccountDeleteProofMethod.thisPhone, [.sms, .apple])
        XCTAssertEqual(AccountDeleteProofMethod.thisPhone(weChatAppReady: false), [.sms, .apple])
        XCTAssertEqual(AccountDeleteProofMethod.thisPhone(weChatAppReady: true), [.sms, .apple, .wechatApp])

        let list = Data(#"{"code":200,"data":{"status":"ELIGIBLE","blockers":[],"availableMethods":["WECHAT","WECHAT_APP"]}}"#.utf8)
        let off = AccountPublishMPContract.deregisterPrecheck(from: list, phoneCan: AccountDeleteProofMethod.thisPhone(weChatAppReady: false))
        XCTAssertEqual(off?.verificationMethod, "UNAVAILABLE"); XCTAssertEqual(off?.sendsMethod, false)
        let on = AccountPublishMPContract.deregisterPrecheck(from: list, phoneCan: AccountDeleteProofMethod.thisPhone(weChatAppReady: true))
        XCTAssertEqual(on?.verificationMethod, "WECHAT_APP"); XCTAssertEqual(on?.sendsMethod, true)

        let single = Data(#"{"code":200,"data":{"status":"ELIGIBLE","blockers":[],"verificationMethod":"WECHAT_APP"}}"#.utf8)
        XCTAssertEqual(AccountPublishMPContract.deregisterPrecheck(from: single)?.verificationMethod, "UNAVAILABLE")
        XCTAssertEqual(AccountPublishMPContract.deregisterPrecheck(from: single, phoneCan: AccountDeleteProofMethod.thisPhone(weChatAppReady: true))?.verificationMethod, "WECHAT_APP")
        // SMS and Apple accounts read exactly as before.
        let sms = Data(#"{"code":200,"data":{"status":"ELIGIBLE","blockers":[],"verificationMethod":"SMS"}}"#.utf8)
        XCTAssertEqual(AccountPublishMPContract.deregisterPrecheck(from: sms, phoneCan: AccountDeleteProofMethod.thisPhone(weChatAppReady: true))?.verificationMethod, "SMS")
    }

    // MARK: the code reaches apply once

    private var session: ComplianceSession? = .init(accountID: 7, epoch: 1, market: "CN", namespace: "deregister-wechat")
    private func coordinator(_ fake: ReconfirmHTTPFake) throws -> AccountComplianceCoordinator {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathComponent("journal.json")
        let service = AccountComplianceService(configuration: try APIConfiguration(baseURL: URL(string: "https://fixture.example")!), transport: fake,
                                               journal: ComplianceFileJournal(url: url), current: { [unowned self] in self.session }, token: { "synthetic-test-token" },
                                               readsEnabled: true, writesEnabled: true, legalApproved: { _, _ in true }, authoritativeMerchantID: { nil })
        return AccountComplianceCoordinator(service: service, auth: ReconfirmAuthFake(), effects: ReconfirmEffectsFake(),
                                            current: { [unowned self] in self.session }, invalidateSession: { _ in })
    }

    func testCodeReachesApplyOnceAndIsClearedAfterward() async throws {
        let value = try coordinator(ReconfirmHTTPFake([#"{"code":200,"data":{"status":"NORMAL"}}"#]))
        await value.load()
        let body = Data(#"{"code":200,"data":{"status":"ELIGIBLE","blockers":[],"availableMethods":["WECHAT_APP"]}}"#.utf8)
        let precheck = try XCTUnwrap(AccountPublishMPContract.deregisterPrecheck(from: body, phoneCan: AccountDeleteProofMethod.thisPhone(weChatAppReady: true)))
        value.adoptContractPrecheck(precheck, documentRead: true, explicitAgreement: true)
        XCTAssertEqual(value.state.step, .verify)
        XCTAssertEqual(value.state.status?.verifiesWithWeChatApp, true)

        value.noteWeChatAppReconfirmFailed(cancelled: true)
        XCTAssertNil(value.state.error)
        value.prepareAppleReview(identityToken: "a.b.c", authorizationCode: nil)
        XCTAssertNil(value.reviewedAppleProof)

        value.prepareWeChatAppReview(code: "071synthetic")
        XCTAssertEqual(value.state.step, .review)
        XCTAssertEqual(value.reviewedWeChatAppCode, "071synthetic")
        let request = try AccountPublishMPContract.deregisterApplyRequest(baseURL: URL(string: "https://fixture.example")!, requestID: "deregister-1",
                                                                         wxCode: value.reviewedWeChatAppCode, method: "WECHAT_APP")
        let sent = String(data: request.httpBody ?? Data(), encoding: .utf8) ?? ""
        XCTAssertTrue(sent.contains("wxcode=071synthetic")); XCTAssertFalse(sent.contains("smscode"))
        XCTAssertFalse(sent.contains("identityToken"))
        XCTAssertTrue(AccountDeleteApplyForm.accepts(["requestId": "deregister-1", "wxcode": "071synthetic", "method": "WECHAT_APP"]))

        let consented = await value.prepareContractApplyConsent(recordNoticeConsent: false, expectedConsentVersion: nil)
        XCTAssertTrue(consented)
        await value.adoptContractApply(nil, refusal: AccountDeleteRefusal.weChatAppFailedKey)
        XCTAssertEqual(value.state.step, .verify)
        XCTAssertEqual(value.state.error, AccountDeleteRefusal.weChatAppFailedKey)
        // Used once: a second apply needs a new reconfirmation.
        XCTAssertNil(value.reviewedWeChatAppCode)
        let again = await value.prepareContractApplyConsent(recordNoticeConsent: false, expectedConsentVersion: nil)
        XCTAssertFalse(again)
    }

    func testServiceLaneNeverOffersWeChatApp() async throws {
        let fake = ReconfirmHTTPFake([
            #"{"code":200,"data":{"status":"NORMAL"}}"#,
            #"{"code":200,"data":{"status":"ELIGIBLE","blockers":[],"verificationMethod":"WECHAT_APP"}}"#
        ])
        let value = try coordinator(fake)
        await value.load()
        await value.precheckAndAgree(documentRead: true, explicitAgreement: true, recordConsent: false)
        XCTAssertEqual(value.state.step, .verificationUnavailable)
        value.prepareWeChatAppReview(code: "071synthetic")
        XCTAssertNil(value.reviewedWeChatAppCode)
    }

    // MARK: review 7954352639: page closed, and back in the app without a reply

    /// The delete page closes while WeChat is open (`deregisterClosed` → `cancel()`), then Allow is tapped in WeChat:
    /// the code never comes back, so the page's send path (which runs only on `.code`) sends nothing.
    func testPageClosedThenCodeArrivesNothingIsSent() async throws {
        let driver = ReconfirmDriverFixture(); let value = reconfirm(try adapter(driver))
        finished = []   // stands in for the page's send path: it runs only on `.code`
        let task = Task { () -> AccountDeleteWeChatReconfirm.Outcome in
            let outcome = await value.run(memberID: 7)
            if case .code = outcome { self.finished.append(outcome) }
            return outcome
        }
        await waitUntil("request 1 to reach WeChat") { driver.requests.count == 1 }
        let state = driver.requests[0].state
        value.cancel()
        driver.responses[0](.init(state: state, code: "after-close", errorCode: 0))
        let result = await task.value
        await settle()
        XCTAssertEqual(result, .cancelled)
        XCTAssertTrue(finished.isEmpty)
        XCTAssertFalse(value.isRunning)
        XCTAssertEqual(driver.detaches, 1)
    }

    func testBackInTheAppWithoutAReplyEndsAsCancelledAndTheButtonWorksAgain() async throws {
        let driver = ReconfirmDriverFixture(); let value = reconfirm(try adapter(driver), grace: 20_000_000)
        let first = Task { await value.run(memberID: 7) }
        await waitUntil("request 1 to reach WeChat") { driver.requests.count == 1 }
        value.noteAppActive(false)   // off to WeChat
        value.noteAppActive(true)    // back, and no reply comes
        let result = await first.value
        XCTAssertEqual(result, .cancelled); XCTAssertFalse(value.isRunning)
        // A late reply for the first request is dropped; a second try starts at once.
        driver.responses[0](.init(state: driver.requests[0].state, code: "late", errorCode: 0))
        let second = Task { await value.run(memberID: 7) }
        await waitUntil("request 2 to reach WeChat") { driver.requests.count == 2 }
        XCTAssertEqual(driver.requests.count, 2)
        driver.responses[1](.init(state: driver.requests[1].state, code: "second", errorCode: 0))
        let secondResult = await second.value
        XCTAssertEqual(secondResult, .code("second"))
    }

    func testReplyThatArrivesAsTheAppOpensIsNotCutOff() async throws {
        let driver = ReconfirmDriverFixture(); let value = reconfirm(try adapter(driver), grace: 2_000_000_000)
        let task = Task { await value.run(memberID: 7) }
        await waitUntil("request 1 to reach WeChat") { driver.requests.count == 1 }
        value.noteAppActive(true)
        driver.responses[0](.init(state: driver.requests[0].state, code: "real", errorCode: 0))
        let result = await task.value
        XCTAssertEqual(result, .code("real"))
    }

    func testLeavingForWeChatAgainStopsTheGraceClock() async throws {
        let driver = ReconfirmDriverFixture(); let value = reconfirm(try adapter(driver), grace: 20_000_000)
        let task = Task { await value.run(memberID: 7) }
        await waitUntil("request 1 to reach WeChat") { driver.requests.count == 1 }
        value.noteAppActive(true)
        value.noteAppActive(false)
        try await Task.sleep(nanoseconds: 80_000_000)
        XCTAssertTrue(value.isRunning)
        driver.responses[0](.init(state: driver.requests[0].state, code: "later", errorCode: 0))
        let result = await task.value
        XCTAssertEqual(result, .code("later"))
    }

    func testNoteAppActiveWithoutARequestDoesNothing() {
        let value = reconfirm(nil, grace: 1)
        value.noteAppActive(true)
        XCTAssertFalse(value.isRunning)
    }
}
