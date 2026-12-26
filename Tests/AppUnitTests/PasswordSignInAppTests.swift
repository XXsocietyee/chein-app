import L15Account
import XCTest
@testable import Questify

private final class PasswordVault: AppTokenStorage {
    var value: String?
    var writes = 0
    init(_ value: String?) { self.value = value }
    func read() throws -> String? { value }
    func write(_ token: String) throws { value = token; writes += 1 }
    func clear() throws { value = nil }
}

private final class PasswordWire: HTTPTransport {
    private(set) var requests: [URLRequest] = []
    /// `POST api/config/features` data.
    var flags = #"{"passwordSignIn":true}"#
    var signIn = #"{"code":200,"token":"synthetic-7","data":{"id":7,"role":"player"}}"#
    var status = #"{"code":200,"data":{"enabled":true,"available":true,"set":false,"phoneMasked":"138****0000"}}"#
    var sendCode = #"{"code":200}"#
    var save = #"{"code":200,"data":{"enabled":true,"available":true,"set":true,"phoneMasked":"138****0000"}}"#
    /// Runs while the sign-in or the save is out.
    var during: (@MainActor () -> Void)?
    func count(_ suffix: String) -> Int { requests.filter { $0.url?.path.hasSuffix(suffix) == true }.count }

    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        let path = request.url?.path ?? "", token = request.value(forHTTPHeaderField: "Authorization") ?? ""
        func reply(_ text: String) -> (Data, Int) { (Data(text.utf8), 200) }
        if path.hasSuffix("/api/userInfo") {
            let id = token.split(separator: "-").compactMap { Int($0) }.first ?? 7
            return reply("{\"code\":200,\"appUser\":{\"id\":\(id),\"role\":\"player\"}}")
        }
        if path.hasSuffix("/api/config/features") { return reply("{\"code\":200,\"data\":\(flags)}") }
        if path.hasSuffix("/api/login/password") { await during?(); return reply(signIn) }
        if path.hasSuffix("/api/user/login-password/status") { return reply(status) }
        if path.hasSuffix("/api/user/login-password/send-code") { return reply(sendCode) }
        if path.hasSuffix("/api/user/login-password/set") { await during?(); return reply(save) }
        return reply(#"{"code":200}"#)
    }
}

/// Phone number and password on a real `AppSession` with a synthetic server and isolated storage.
@MainActor final class PasswordSignInAppTests: XCTestCase {
    private let phone = "13800000000", secret = "sample-text"

    private func harness(token: String? = nil) async throws -> (session: AppSession, vault: PasswordVault, wire: PasswordWire, defaults: UserDefaults, suite: String) {
        let suite = "password-sign-in-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        addTeardownBlock { defaults.removePersistentDomain(forName: suite) }
        let endpoint = "https://example.test/password-sign-in"
        let deployment = try ReviewedAppDeployment(market: .china, baseURL: endpoint, approvedBaseURLs: [.china: [endpoint]],
            verifiedCapabilities: [.domesticChinaPhone], bundleIdentifier: "test.password.sign.in", realm: "synthetic")
        let vault = PasswordVault(token), wire = PasswordWire()
        let root = AppCompositionRoot(deployment: .reviewed(deployment), storage: .init(defaults: defaults, tokenStore: { _ in vault }), makeTransport: { wire })
        let session = root.makeSession()
        await session.bootstrap()
        return (session, vault, wire, defaults, suite)
    }
    private func form(_ session: AppSession) async -> AuthChannelModel {
        let model = AuthChannelModel(coordinator: session.authChannels)
        model.country = .china
        model.phone = phone
        await model.loadPasswordOffer { await session.passwordSignInOffered() }
        return model
    }
    private func settled(_ model: AuthChannelModel) async {
        for _ in 0..<1_000 { if !model.isScheduled { return }; await Task.yield() }
        XCTFail("the sign-in did not settle")
    }

    func testTheSameCommitAsTheCodeAndNothingStoredButTheToken() async throws {
        let (session, vault, wire, defaults, suite) = try await harness(), model = await form(session)
        XCTAssertTrue(model.offersPassword(for: .china)); XCTAssertFalse(model.showsPasswordForm(for: .china))
        model.switchPasswordForm()
        XCTAssertTrue(model.showsPasswordForm(for: .china)); XCTAssertEqual(model.phone, phone)
        model.password = secret
        model.signInWithPassword(); model.signInWithPassword()
        await settled(model)
        XCTAssertEqual(session.account?.id, 7); XCTAssertEqual(vault.value, "synthetic-7"); XCTAssertEqual(vault.writes, 1)
        XCTAssertEqual(wire.count("/api/login/password"), 1); XCTAssertEqual(model.signInCountry, .china)
        XCTAssertFalse("\(defaults.persistentDomain(forName: suite) ?? [:])".contains(secret))
        XCTAssertEqual(model.password, "", "wiped with the answer")
        model.clear()
        XCTAssertEqual(model.password, ""); XCTAssertEqual(model.phone, "")
    }

    func testTheFlagIsReadWithoutASessionAndOffHidesTheChoice() async throws {
        for flags in ["{}", #"{"passwordSignIn":false}"#, #"{"passwordSignIn":"true"}"#, #"{"passwordSignIn":1}"#] {
            let (session, _, wire, _, _) = try await harness()
            wire.flags = flags
            let model = await form(session)
            XCTAssertFalse(model.offersPassword(for: .china), flags)
            model.switchPasswordForm(); model.password = secret; model.signInWithPassword()
            XCTAssertFalse(model.isScheduled); XCTAssertEqual(wire.count("/api/login/password"), 0)
            XCTAssertNil(wire.requests.first { $0.url?.path.hasSuffix("/api/config/features") == true }?.value(forHTTPHeaderField: "Authorization"))
        }
    }

    func testAnotherCountryLeavesThePasswordForm() async throws {
        let (session, _, _, _, _) = try await harness(), model = await form(session)
        model.switchPasswordForm(); model.password = secret
        model.country = .unitedStates
        XCTAssertFalse(model.offersPassword(for: model.country)); XCTAssertEqual(model.password, "")
        model.country = .china
        XCTAssertTrue(model.offersPassword(for: .china)); XCTAssertFalse(model.usesPassword)
    }

    func testAWrongPasswordIsWipedAndNotSentAgain() async throws {
        let (session, vault, wire, _, _) = try await harness(), model = await form(session)
        wire.signIn = #"{"code":500,"errorCode":"PASSWORD_INCORRECT"}"#
        model.switchPasswordForm(); model.password = secret; model.signInWithPassword()
        await settled(model)
        XCTAssertEqual(model.state.issue, .passwordIncorrect); XCTAssertEqual(model.password, ""); XCTAssertEqual(model.phone, phone)
        XCTAssertNil(session.account); XCTAssertNil(vault.value); XCTAssertEqual(wire.count("/api/login/password"), 1)
        model.password = "s"; model.passwordChanged()
        XCTAssertNil(model.state.issue)
        model.switchPasswordForm()
        XCTAssertEqual(model.password, "", "back to the code"); XCTAssertEqual(model.phone, phone)
    }

    /// The message belongs to the code that was refused, not to the next one or to the number.
    func testTheNextCodeRemovesTheMessageAndKeepsTheNumber() async throws {
        let (session, _, wire, _, _) = try await harness(), model = await form(session)
        for next in ["4", ""] {
            model.code = "123456"; model.signIn()
            await settled(model)
            XCTAssertNotNil(model.state.issue); XCTAssertEqual(model.code, "")
            model.code = next; model.codeChanged()
            XCTAssertNil(model.state.issue); XCTAssertEqual(model.phone, phone); XCTAssertEqual(model.code, next)
        }
        XCTAssertEqual(wire.count("/api/login/phone"), 2); XCTAssertEqual(wire.count("/api/sms/send"), 0)
    }

    func testLockedAndDisabled() async throws {
        let locked = try await harness(), first = await form(locked.session)
        locked.wire.signIn = #"{"code":500,"errorCode":"PASSWORD_LOCKED","data":{"retryAfterSeconds":541}}"#
        first.switchPasswordForm(); first.password = secret; first.signInWithPassword()
        await settled(first)
        XCTAssertEqual(first.passwordLockMinutes(at: Date()), 10); XCTAssertNil(first.passwordLockMinutes(at: Date().addingTimeInterval(600)))
        first.phoneChanged()
        XCTAssertNil(first.passwordLockMinutes(at: Date()))

        let off = try await harness(), second = await form(off.session)
        off.wire.signIn = #"{"code":500,"errorCode":"PASSWORD_SIGN_IN_DISABLED"}"#
        second.switchPasswordForm(); second.password = secret; second.signInWithPassword()
        await settled(second)
        XCTAssertFalse(second.offersPassword(for: .china)); XCTAssertFalse(second.usesPassword); XCTAssertEqual(second.state.issue, .passwordUnavailable)
    }

    func testClosingWhileTheRequestIsOutKeepsTheMemberSignedOut() async throws {
        let (session, vault, wire, _, _) = try await harness(), model = await form(session)
        model.switchPasswordForm(); model.password = secret
        wire.during = { model.clear() }
        model.signInWithPassword()
        for _ in 0..<200 { await Task.yield() }
        XCTAssertNil(session.account); XCTAssertNil(vault.value); XCTAssertEqual(model.password, "")
    }

    func testSettingsRowFollowsTheFlagAndTheStatus() async throws {
        let (session, _, wire, _, _) = try await harness(token: "synthetic-7")
        XCTAssertEqual(session.account?.id, 7)
        let live = L15LoginPasswordLive(session: session)
        let row = await live.loginPasswordStatus()
        XCTAssertEqual(row, L15LoginPasswordStatus(isSet: false))
        for status in [#"{"code":200,"data":{"enabled":false,"available":true,"set":false}}"#, #"{"code":200,"data":{"enabled":true,"available":false,"set":false}}"#, #"{"code":500}"#] {
            wire.status = status
            let hidden = await live.loginPasswordStatus()
            XCTAssertNil(hidden, status)
        }
        let off = try await harness(token: "synthetic-8")
        off.wire.flags = "{}"
        let none = await L15LoginPasswordLive(session: off.session).loginPasswordStatus()
        XCTAssertNil(none); XCTAssertEqual(off.wire.count("/api/user/login-password/status"), 0, "nothing is asked while the flag is off")
    }

    func testSavingKeepsTheSession() async throws {
        let (session, vault, _, _, _) = try await harness(token: "synthetic-7"), model = LoginPasswordPageModel(flow: session.loginPasswordFlow)
        var outcomes: [LoginPasswordOutcome] = []
        model.onOutcome = { outcomes.append($0) }
        model.open(); model.setCode("123456"); model.setPassword(secret)
        await session.loginPasswordFlow.save(code: model.code, password: model.password)
        XCTAssertEqual(outcomes, [.saved]); XCTAssertEqual(session.token, "synthetic-7"); XCTAssertEqual(vault.writes, 0)
        model.close()
        XCTAssertEqual(model.password, ""); XCTAssertEqual(model.code, "")
    }

    func testPageErrorsAndTheBackground() async throws {
        let (session, _, wire, _, _) = try await harness(token: "synthetic-7"), model = LoginPasswordPageModel(flow: session.loginPasswordFlow)
        model.open(); model.setCode("123456"); model.setPassword(secret)
        wire.save = #"{"code":500,"errorCode":"SMS_CODE_INCORRECT"}"#
        await session.loginPasswordFlow.save(code: model.code, password: model.password)
        XCTAssertEqual(model.codeError, LoginPasswordCopy.wrongCode); XCTAssertNil(model.passwordError)
        XCTAssertEqual(model.code, ""); XCTAssertEqual(model.password, secret, "only the code was wrong")
        model.setCode("123456")
        XCTAssertNil(model.codeError)
        wire.save = #"{"code":500,"errorCode":"PASSWORD_INVALID"}"#
        await session.loginPasswordFlow.save(code: model.code, password: model.password)
        XCTAssertEqual(model.passwordError, LoginPasswordCopy.tooSimple); XCTAssertEqual(model.password, ""); XCTAssertEqual(model.code, "123456")
        model.setPassword(secret); model.wipePassword()
        XCTAssertEqual(model.password, "")
    }

    /// A send the server refused: the error stands under the code field, not under the password, and nothing counts as sent.
    func testASendErrorStandsUnderTheCodeField() async throws {
        let (session, _, wire, _, _) = try await harness(token: "synthetic-7"), model = LoginPasswordPageModel(flow: session.loginPasswordFlow)
        model.open()
        wire.sendCode = #"{"code":500,"errorCode":"SOMETHING_ELSE"}"#
        model.send()
        for _ in 0..<200 where model.state.issue == nil { try await Task.sleep(nanoseconds: 5_000_000) }
        XCTAssertNotNil(model.codeError); XCTAssertNil(model.passwordError); XCTAssertFalse(model.state.codeSent)
    }

    /// 账号注销 › 预计执行时间: the page's own form in China time, never the server's raw text.
    func testTheDeletionTimeIsWrittenInChinaTime() {
        XCTAssertEqual(L15SettingsLive.executeAfterText("2027-01-15T16:00:00Z"), "2027-01-16 00:00")
        XCTAssertEqual(L15SettingsLive.executeAfterText("2027-01-15 16:00:00"), "2027-01-15 16:00")
        XCTAssertEqual(L15SettingsLive.executeAfterText("soon"), "—")
    }
}
