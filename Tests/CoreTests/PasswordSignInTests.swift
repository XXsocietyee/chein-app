import XCTest
@testable import QuestifyCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Phone number and password (chengyin `docs/api/password-sign-in.md`). Synthetic numbers, tokens, passwords and replies only.
private let number = "13800000000"
private let secret = "sample-Text 1"
private let signedIn = #"{"code":200,"token":"synthetic-token","data":{"id":7,"userType":1,"avatar":"","nickname":"","role":"player"}}"#

private final class PasswordTransport: HTTPTransport {
    var replies: [Result<(String, Int), Error>]
    private(set) var requests: [URLRequest] = []
    init(_ replies: [Result<(String, Int), Error>]) { self.replies = replies }
    convenience init(_ json: String) { self.init([.success((json, 200))]) }
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        guard !replies.isEmpty else { throw URLError(.notConnectedToInternet) }
        let (text, status) = try replies.removeFirst().get()
        return (Data(text.utf8), status)
    }
}

private func failure(_ code: String, data: String = "null", number: Int = 500) -> String {
    #"{"code":\#(number),"msg":"text the app never reads","errorCode":"\#(code)","data":\#(data)}"#
}
private func configuration() throws -> APIConfiguration { try APIConfiguration(baseURL: URL(string: "https://api.example.com/gateway")!) }

// MARK: the wire

@MainActor final class PasswordSignInWireTests: XCTestCase {
    func testSignInSendsExactlyPhoneAndPasswordWithoutASession() async throws {
        let transport = PasswordTransport(signedIn)
        let result = try await AuthChannelService(configuration: configuration(), transport: transport).loginWithPassword(phone: " \(number) ", password: secret)
        XCTAssertEqual(result.token, "synthetic-token"); XCTAssertEqual(result.account.id, 7)
        let request = try XCTUnwrap(transport.requests.first)
        XCTAssertEqual(transport.requests.count, 1)
        XCTAssertEqual(request.url?.absoluteString, "https://api.example.com/gateway/api/login/password")
        XCTAssertEqual(request.httpMethod, "POST"); XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(String(decoding: request.httpBody ?? Data(), as: UTF8.self), #"{"password":"\#(secret)","phone":"\#(number)"}"#)
    }

    func testSignInSendsTheDeviceFieldsAndTheTransportCheckAdmitsOnlyThem() async throws {
        let api = try configuration(), transport = PasswordTransport(signedIn)
        let device = try XCTUnwrap(SignInDeviceFields(deviceName: "iPhone 17", systemVersion: "27.0"))
        _ = try await AuthChannelService(configuration: api, transport: transport, deviceFields: device).loginWithPassword(phone: number, password: secret)
        let request = try XCTUnwrap(transport.requests.first)
        let sent = try JSONDecoder().decode([String: String].self, from: XCTUnwrap(request.httpBody))
        XCTAssertEqual(sent, ["phone": number, "password": secret, "deviceName": "iPhone 17", "systemVersion": "27.0"])
        XCTAssertTrue(PasswordSignInContract.acceptsSignIn(request, configuration: api))
        for extra in [["deviceName": "someone's phone"], ["systemVersion": "27.0"], ["deviceName": "iPhone", "systemVersion": "iOS 27"], ["deviceName": "iPhone", "role": "merchant"]] {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
            var bad = request
            bad.httpBody = try encoder.encode(["phone": number, "password": secret].merging(extra) { own, _ in own })
            XCTAssertFalse(PasswordSignInContract.acceptsSignIn(bad, configuration: api), "\(extra)")
        }
    }

    func testThePasswordIsNotTrimmedOrNormalised() async throws {
        // "e" and a combining accent, spaces at both ends.
        let typed = " cafe\u{301} / 城市 "
        let request = try PasswordSignInContract.signInRequest(configuration: configuration(), phone: number, password: typed)
        let sent = try JSONDecoder().decode([String: String].self, from: XCTUnwrap(request.httpBody))["password"]
        XCTAssertEqual(sent.map { Array($0.unicodeScalars) }, Array(typed.unicodeScalars))
        XCTAssertTrue(PasswordSignInContract.acceptsSignIn(request, configuration: try configuration()))
    }

    func testEveryFailureCodeWinsOverTheEnvelopeCode() async throws {
        let cases: [(String, AuthChannelError)] = [
            (failure("PASSWORD_INCORRECT"), .passwordIncorrect), (failure("PASSWORD_INCORRECT", number: 401), .passwordIncorrect),
            (failure("PASSWORD_LOCKED", data: #"{"retryAfterSeconds":600}"#), .passwordLocked(retryAfterSeconds: 600)),
            (failure("PASSWORD_LOCKED", data: #"{"retryAfterSeconds":42}"#, number: 429), .passwordLocked(retryAfterSeconds: 42)),
            (failure("PASSWORD_LOCKED", data: #"{"retryAfterSeconds":9223372036854775807}"#), .passwordLocked(retryAfterSeconds: 86_400)),
            (failure("PASSWORD_LOCKED"), .rateLimited), (failure("PASSWORD_LOCKED", data: #"{"retryAfterSeconds":0}"#), .rateLimited),
            (failure("PASSWORD_SIGN_IN_DISABLED"), .passwordSignInDisabled), (failure("PASSWORD_SIGN_IN_UNAVAILABLE"), .passwordSignInUnavailable),
            (failure("ACCOUNT_FROZEN"), .accountFrozen), (failure("ACCOUNT_DELETED"), .accountDeleted)
        ]
        for (json, expected) in cases {
            let service = AuthChannelService(configuration: try configuration(), transport: PasswordTransport(json))
            do { _ = try await service.loginWithPassword(phone: number, password: secret); XCTFail(json) }
            catch { XCTAssertEqual(error as? AuthChannelError, expected, json) }
        }
    }

    /// The words of the message never decide, and the code sign-in reads none of the new codes.
    func testAnUnknownCodeIsRefusedWhateverTheMessageSays() async throws {
        let json = #"{"code":500,"msg":"手机号或密码错误","errorCode":"SOMETHING_NEW"}"#
        do { _ = try await AuthChannelService(configuration: configuration(), transport: PasswordTransport(json)).loginWithPassword(phone: number, password: secret); XCTFail("refused") }
        catch { XCTAssertEqual(error as? APIError, .businessCode(500)) }
        do { _ = try await AuthChannelService(configuration: configuration(), transport: PasswordTransport(failure("PASSWORD_INCORRECT"))).loginWithPhone(phone: number, code: "123456"); XCTFail("refused") }
        catch { XCTAssertEqual(error as? APIError, .businessCode(500)) }
    }

    func testAnAmericanNumberAndAnImpossiblePasswordAreNeverSent() async throws {
        let transport = PasswordTransport([])
        let service = AuthChannelService(configuration: try configuration(), transport: transport)
        do { _ = try await service.loginWithPassword(phone: "+14155550132", password: secret); XCTFail("+1") }
        catch { XCTAssertEqual(error as? AuthChannelError, .invalidPhone) }
        for bad in ["", "line\nbreak", String(repeating: "a", count: 65), String(repeating: "城", count: 25)] {
            do { _ = try await service.loginWithPassword(phone: number, password: bad); XCTFail("sent") }
            catch { XCTAssertEqual(error as? AuthChannelError, .passwordIncorrect) }
        }
        XCTAssertTrue(transport.requests.isEmpty)
    }

    func testTheTransportCheckAdmitsOnlyTheExactRequests() async throws {
        let api = try configuration()
        let login = try PasswordSignInContract.signInRequest(configuration: api, phone: number, password: secret)
        let status = try PasswordSignInContract.statusRequest(configuration: api, token: "token-a")
        let send = try PasswordSignInContract.sendCodeRequest(configuration: api, token: "token-a")
        let save = try PasswordSignInContract.setRequest(configuration: api, code: "123456", password: secret, token: "token-a")
        XCTAssertTrue(PasswordSignInContract.acceptsSignIn(login, configuration: api))
        for request in [status, send, save] {
            XCTAssertTrue(PasswordSignInContract.acceptsMember(request, configuration: api, token: "token-a"))
            XCTAssertFalse(PasswordSignInContract.acceptsMember(request, configuration: api, token: "token-b"), "another session")
            XCTAssertFalse(PasswordSignInContract.acceptsMember(request, configuration: api, token: nil))
            XCTAssertFalse(PasswordSignInContract.acceptsSignIn(request, configuration: api))
        }
        XCTAssertFalse(PasswordSignInContract.acceptsMember(login, configuration: api, token: "token-a"))

        func changed(_ request: URLRequest, _ change: (inout URLRequest) -> Void) -> URLRequest { var copy = request; change(&copy); return copy }
        func body(_ text: String) -> (inout URLRequest) -> Void { return { request in request.httpBody = Data(text.utf8) } }
        let badLogins: [(String, URLRequest)] = [
            ("extra field", changed(login, body(#"{"password":"\#(secret)","phone":"\#(number)","role":"admin"}"#))),
            ("missing field", changed(login, body(#"{"phone":"\#(number)"}"#))),
            ("twice", changed(login, body(#"{"password":"a","password":"\#(secret)","phone":"\#(number)"}"#))),
            ("+1", changed(login, body(#"{"password":"\#(secret)","phone":"+14155550132"}"#))),
            ("number type", changed(login, body(#"{"password":12345678,"phone":"\#(number)"}"#))),
            ("no body", changed(login) { $0.httpBody = nil }), ("GET", changed(login) { $0.httpMethod = "GET" }),
            ("session", changed(login) { $0.setValue("token-a", forHTTPHeaderField: "Authorization") }),
            ("query", changed(login) { $0.url = URL(string: login.url!.absoluteString + "?a=1") }),
            ("host", changed(login) { $0.url = URL(string: "https://other.example.com/gateway/api/login/password") }),
            ("old route", changed(login) { $0.url = api.url(for: .password) })
        ]
        for (label, request) in badLogins { XCTAssertFalse(PasswordSignInContract.acceptsSignIn(request, configuration: api), label) }
        let badMembers: [(String, URLRequest)] = [
            ("status with a body", changed(status, body("{}"))), ("another number", changed(send, body(#"{"phone":"\#(number)"}"#))),
            ("short code", changed(save, body(#"{"code":"12345","password":"\#(secret)"}"#))),
            ("extra field", changed(save, body(#"{"code":"123456","password":"\#(secret)","phone":"\#(number)"}"#)))
        ]
        for (label, request) in badMembers { XCTAssertFalse(PasswordSignInContract.acceptsMember(request, configuration: api, token: "token-a"), label) }
    }

    func testTheProductionGateOpensExactlyTheseFourRoutes() async {
        for path in ["/api/login/password", "/api/user/login-password/status", "/api/user/login-password/send-code", "/api/user/login-password/set"] {
            XCTAssertTrue(ChinaReviewedRouteCapability.admitsChinaProductionCall(path), path)
            XCTAssertFalse(ChinaReviewedRouteCapability.isBackendMissing(path), path)
        }
        for path in ["/api/login", "/api/login/password/reset", "/api/user/login-password", "/api/user/login-password/set/extra"] {
            XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall(path), path)
        }
        XCTAssertEqual(ChinaReviewedRouteCapability.passwordSignInGrant.count, 4)
    }

    func testTheFlagIsOffUnlessTheServerSendsAnExactTrue() async throws {
        func on(_ json: String) throws -> Bool { try LaunchFeatureFlags.decode(Data(json.utf8)).isOn(PasswordSignInContract.featureFlagKey) }
        XCTAssertEqual(PasswordSignInContract.featureFlagKey, "passwordSignIn")
        XCTAssertFalse(LaunchFeatureFlags.allOff.isOn("passwordSignIn"))
        for value in ["1", "\"true\"", "null", "false", "{}"] { XCTAssertFalse(try on(#"{"code":200,"data":{"passwordSignIn":\#(value)}}"#), value) }
        XCTAssertFalse(try on(#"{"code":200,"data":{}}"#))
        XCTAssertTrue(try on(#"{"code":200,"data":{"passwordSignIn":true}}"#))
    }

    /// The signed-out flag read goes out on `composition.makeTransport()`; the production wrapper there lets it pass.
    func testTheProductionTransportPassesTheFlagReadWithoutASession() async throws {
        let wire = PasswordTransport(#"{"code":200,"data":{"passwordSignIn":true}}"#)
        let api = try APIConfiguration(baseURL: XCTUnwrap(URL(string: ReviewedMarketLaunch.chinaProductionBaseURL)))
        let reader = LaunchFeatureFlagsReader(configuration: api, transport: ChinaReviewedProductionTransport(underlying: wire), approved: true, currentIdentity: { nil })
        guard case .loaded(let flags) = await reader.load(token: nil) else { return XCTFail("refused") }
        XCTAssertTrue(flags.isOn("passwordSignIn"))
        XCTAssertEqual(wire.requests.count, 1); XCTAssertNil(wire.requests.first?.value(forHTTPHeaderField: "Authorization")); XCTAssertNil(wire.requests.first?.httpBody)
    }

    func testTheOfflineQueueKnowsNoneOfTheRoutes() async throws {
        let api = try configuration()
        let requests = [try PasswordSignInContract.signInRequest(configuration: api, phone: number, password: secret),
                        try PasswordSignInContract.setRequest(configuration: api, code: "123456", password: secret, token: "token-a")]
        for request in requests {
            let path = ChinaReviewedRouteCapability.normalized(BackendIdempotentWriteRouteCatalog.apiRoutePath(request.url!.path))
            XCTAssertFalse(BackendIdempotentWriteRouteCatalog.nonMoneyIdempotentSpecs.contains { $0.path == path }, path)
        }
    }
}

final class LoginPasswordRulesTests: XCTestCase {
    func testRules() {
        for good in ["abcdefg1", "        a", "密码密码密码密码一二", "🎈🎈🎈🎈🎈🎈🎈a", String(repeating: "ab", count: 32)] { XCTAssertNil(LoginPasswordRules.problem(good), good) }
        for simple in ["", "abcdefg", "aaaaaaaa", "abcdefg\n", "abcdefg\t"] { XCTAssertEqual(LoginPasswordRules.problem(simple), .tooSimple, simple) }
        for long in [String(repeating: "ab", count: 33), String(repeating: "城市", count: 13)] { XCTAssertEqual(LoginPasswordRules.problem(long), .tooLong) }
    }
    func testMinutesAreRoundedUp() {
        let now = Date(timeIntervalSince1970: 1_000)
        for (seconds, minutes) in [(-5.0, 0), (0, 0), (0.2, 1), (1, 1), (60, 1), (60.1, 2), (61, 2), (599, 10), (600, 10), (601, 11)] {
            XCTAssertEqual(AuthChannelCoordinator.passwordLockMinutes(until: now.addingTimeInterval(seconds), now: now), minutes, "\(seconds)")
        }
        XCTAssertEqual(AuthChannelCoordinator.passwordLockMinutes(until: nil, now: now), 0)
    }
    func testAnUnmaskedNumberFromTheServerIsMasked() {
        func shown(_ value: String?) -> String? { LoginPasswordStatus(enabled: true, available: true, isSet: false, phoneMasked: value).phoneMasked }
        XCTAssertEqual(shown("138****0000"), "138****0000"); XCTAssertEqual(shown(number), "138****0000")
        XCTAssertNil(shown(nil)); XCTAssertNil(shown("12345"))
    }
}

// MARK: sign-in

@MainActor private final class PasswordAuth: AuthChannelServing {
    var answers: [Result<LoginResult, Error>] = []
    var member = 7
    /// Runs while the request is out.
    var during: (@MainActor () async -> Void)?
    private(set) var passwords: [String] = []
    func forget() { passwords = [] }
    private(set) var sms = 0
    func sendSMSCode(phone: String) async throws { sms += 1 }
    func loginWithPhone(phone: String, code: String) async throws -> LoginResult { throw APIError.notConfigured }
    func loginWithApple(identityToken: String) async throws -> LoginResult { throw APIError.notConfigured }
    func loginWithPassword(phone: String, password: String) async throws -> LoginResult {
        passwords.append(password)
        await during?()
        return try answers.removeFirst().get()
    }
    func currentAccount(token: String) async throws -> Account { person(member) }
}
private func person(_ id: Int) -> Account { Account(id: id, nickname: "", avatar: "", role: "player", userType: 1, xp: 0, level: 1) }

@MainActor private final class PasswordHost {
    var snapshot = AuthChannelSessionSnapshot(epoch: 1, accountID: nil)
    var now = Date(timeIntervalSince1970: 1_000)
    var commits: [LoginResult] = []
    let service = PasswordAuth()
    lazy var coordinator = AuthChannelCoordinator(service: service, currentSession: { [unowned self] in snapshot }, commitLogin: { [unowned self] result, expected in
        guard snapshot == expected else { return false }
        commits.append(result)
        snapshot = AuthChannelSessionSnapshot(epoch: snapshot.epoch + 1, accountID: result.account.id)
        return true
    }, now: { [unowned self] in now })
}

@MainActor final class PasswordSignInCoordinatorTests: XCTestCase {
    private let success = LoginResult(token: "synthetic-token", account: person(7))

    func testSuccessCommitsOnceThroughTheSharedCommit() async {
        let host = PasswordHost(); host.service.answers = [.success(success)]
        await host.coordinator.loginWithPassword(phone: number, password: secret)
        XCTAssertTrue(host.coordinator.state.signedIn); XCTAssertEqual(host.commits.map(\.token), ["synthetic-token"])
        XCTAssertNil(host.coordinator.state.issue); XCTAssertEqual(host.service.passwords, [secret])
    }

    func testADoubleTapSendsOneRequest() async throws {
        let host = PasswordHost(); host.service.answers = [.success(success)]
        let coordinator = host.coordinator
        let intent = try XCTUnwrap(coordinator.captureIntent(for: .passwordLogin))
        host.service.during = {
            XCTAssertEqual(coordinator.state.work, .passwordLogin)
            await coordinator.loginWithPassword(phone: number, password: secret, intent: intent)
            await coordinator.loginWithPassword(phone: number, password: secret)
            await coordinator.sendSMSCode(phone: number)
        }
        await coordinator.loginWithPassword(phone: number, password: secret, intent: intent)
        XCTAssertEqual(host.service.passwords.count, 1); XCTAssertEqual(host.service.sms, 0); XCTAssertEqual(host.commits.count, 1)
    }

    func testAChangedSessionDropsTheAnswer() async {
        for answer in [Result<LoginResult, Error>.success(success), .failure(AuthChannelError.passwordIncorrect)] {
            let host = PasswordHost(); host.service.answers = [answer]
            host.service.during = { host.snapshot = AuthChannelSessionSnapshot(epoch: 9, accountID: 99) }
            await host.coordinator.loginWithPassword(phone: number, password: secret)
            XCTAssertTrue(host.commits.isEmpty); XCTAssertNil(host.coordinator.state.issue); XCTAssertFalse(host.coordinator.state.isWorking)
        }
    }

    func testIssues() async {
        let cases: [(Error, AuthChannelIssue)] = [
            (AuthChannelError.passwordIncorrect, .passwordIncorrect), (AuthChannelError.passwordSignInUnavailable, .passwordUnavailable),
            (AuthChannelError.passwordSignInDisabled, .passwordUnavailable), (AuthChannelError.accountFrozen, .accountFrozen),
            (AuthChannelError.accountDeleted, .accountDeleted), (AuthChannelError.rateLimited, .rateLimited),
            (URLError(.timedOut), .network), (APIError.businessCode(500), .rejected)
        ]
        for (error, issue) in cases {
            let host = PasswordHost(); host.service.answers = [.failure(error)]
            await host.coordinator.loginWithPassword(phone: number, password: secret)
            XCTAssertEqual(host.coordinator.state.issue, issue); XCTAssertEqual(host.service.passwords.count, 1, "no retry")
            XCTAssertEqual(host.coordinator.state.passwordDisabled, (error as? AuthChannelError) == .passwordSignInDisabled)
        }
    }

    func testALockHoldsForThatNumberOnlyAndOutlivesTheForm() async {
        let host = PasswordHost(), coordinator = host.coordinator
        host.service.answers = [.failure(AuthChannelError.passwordLocked(retryAfterSeconds: 90)), .failure(AuthChannelError.passwordIncorrect), .success(success)]
        await coordinator.loginWithPassword(phone: number, password: secret)
        XCTAssertEqual(coordinator.state.issue, .passwordLocked)
        XCTAssertEqual(AuthChannelCoordinator.passwordLockMinutes(until: coordinator.state.passwordLockedUntil, now: host.now), 2)
        coordinator.cancel()
        await coordinator.loginWithPassword(phone: number, password: secret)
        XCTAssertEqual(coordinator.state.issue, .passwordLocked); XCTAssertEqual(host.service.passwords.count, 1, "not sent")
        coordinator.resetPhoneFeedback()
        XCTAssertNil(coordinator.state.passwordLockedUntil)
        await coordinator.loginWithPassword(phone: "13800000001", password: secret)
        XCTAssertEqual(coordinator.state.issue, .passwordIncorrect); XCTAssertEqual(host.service.passwords.count, 2)
        await coordinator.sendSMSCode(phone: number)
        XCTAssertEqual(host.service.sms, 1, "the code stays open while the password is locked")
        host.now = host.now.addingTimeInterval(91)
        await coordinator.loginWithPassword(phone: number, password: secret)
        XCTAssertTrue(coordinator.state.signedIn)
    }

    func testAnAmericanNumberIsRefusedHere() async {
        let host = PasswordHost()
        await host.coordinator.loginWithPassword(phone: "+14155550132", password: secret)
        XCTAssertEqual(host.coordinator.state.issue, .invalidPhone); XCTAssertTrue(host.service.passwords.isEmpty)
    }

    func testSwitchingFormsKeepsASentCode() async {
        let host = PasswordHost(); host.service.answers = [.failure(AuthChannelError.passwordIncorrect)]
        await host.coordinator.sendSMSCode(phone: number)
        await host.coordinator.loginWithPassword(phone: number, password: secret)
        host.coordinator.clearIssue()
        XCTAssertNil(host.coordinator.state.issue); XCTAssertTrue(host.coordinator.state.smsSent)
    }

    func testNoSecretInDescriptions() async {
        let host = PasswordHost(); host.service.answers = [.failure(AuthChannelError.passwordIncorrect)]
        await host.coordinator.loginWithPassword(phone: number, password: secret)
        var text = "", mirror = ""
        host.service.forget() // the double records it; the coordinator must not
        dump(host.coordinator.state, to: &text); dump(host.coordinator, to: &mirror)
        for shown in [text, mirror, "\(host.coordinator.state)", "\(AuthChannelError.passwordIncorrect)"] { XCTAssertFalse(shown.contains(secret)) }
    }
}

// MARK: Settings

@MainActor private final class PasswordSettings: LoginPasswordServing {
    var statuses: [Result<LoginPasswordStatus, LoginPasswordFailure>] = []
    var codeAnswer: LoginPasswordFailure?
    var saves: [LoginPasswordFailure?] = []
    var during: (@MainActor () async -> Void)?
    private(set) var codes = 0
    private(set) var saved: [(code: String, password: String, token: String)] = []
    func status(token: String) async -> Result<LoginPasswordStatus, LoginPasswordFailure> { await during?(); return statuses.removeFirst() }
    func sendCode(token: String) async -> LoginPasswordFailure? { codes += 1; await during?(); return codeAnswer }
    func save(code: String, password: String, token: String) async -> LoginPasswordFailure? {
        saved.append((code, password, token)); await during?()
        return saves.removeFirst()
    }
}

@MainActor private final class SettingsHost {
    var snapshot = AuthChannelSessionSnapshot(epoch: 4, accountID: 42)
    var token: String? = "old-token"
    var now = Date(timeIntervalSince1970: 1_000)
    var expired: [String] = []
    let service = PasswordSettings()
    lazy var flow = LoginPasswordFlow(
        service: service, session: { [unowned self] in snapshot }, token: { [unowned self] in token },
        onSignInExpired: { [unowned self] in expired.append($0) }, now: { [unowned self] in now })
}

@MainActor final class LoginPasswordServiceTests: XCTestCase {
    private func service(_ transport: PasswordTransport) throws -> LoginPasswordService { LoginPasswordService(configuration: try configuration(), transport: transport) }

    func testStatusReadsOnlyExactBooleans() async throws {
        let full = try await service(PasswordTransport(#"{"code":200,"data":{"enabled":true,"available":true,"set":true,"phoneMasked":"138****0000"}}"#)).status(token: "token-a")
        XCTAssertEqual(full, .success(LoginPasswordStatus(enabled: true, available: true, isSet: true, phoneMasked: "138****0000")))
        let odd = try await service(PasswordTransport(#"{"code":200,"data":{"enabled":1,"available":"true","phoneMasked":null}}"#)).status(token: "token-a")
        XCTAssertEqual(odd, .success(LoginPasswordStatus(enabled: false, available: false, isSet: false, phoneMasked: nil)))
        let none = try await service(PasswordTransport(#"{"code":200}"#)).status(token: "token-a")
        XCTAssertEqual(none, .failure(.network))
    }

    func testRequestsCarryTheSessionAndNoNumber() async throws {
        let transport = PasswordTransport([.success((#"{"code":200}"#, 200)), .success((#"{"code":200,"data":{"enabled":true,"available":true,"set":true}}"#, 200))])
        let service = try service(transport)
        let sent = await service.sendCode(token: "token-a")
        let saved = await service.save(code: "123456", password: secret, token: "token-a")
        XCTAssertNil(sent); XCTAssertNil(saved)
        XCTAssertEqual(transport.requests.map { $0.url?.path }, ["/gateway/api/user/login-password/send-code", "/gateway/api/user/login-password/set"])
        XCTAssertTrue(transport.requests.allSatisfy { $0.value(forHTTPHeaderField: "Authorization") == "token-a" })
        XCTAssertNil(transport.requests[0].httpBody)
        XCTAssertEqual(String(decoding: transport.requests[1].httpBody ?? Data(), as: UTF8.self), #"{"code":"123456","password":"\#(secret)"}"#)
    }

    func testEveryFailureCode() async throws {
        let cases: [(String, Int, LoginPasswordFailure)] = [
            (failure("SMS_CODE_INCORRECT"), 200, .wrongCode), (failure("PASSWORD_INVALID"), 200, .invalidPassword),
            (failure("PASSWORD_PHONE_REQUIRED"), 200, .phoneRequired), (failure("PASSWORD_SIGN_IN_DISABLED"), 200, .disabled),
            (failure("SMS_NOT_SENT"), 200, .codeNotSent), (failure("SMS_CODE_INCORRECT", number: 401), 200, .wrongCode),
            (#"{"code":401,"msg":""}"#, 200, .signInExpired), ("", 401, .signInExpired), (#"{"code":500,"msg":"验证码错误"}"#, 200, .refused),
            ("<html>", 200, .network), ("", 404, .network), ("", 502, .network)
        ]
        for (json, status, expected) in cases {
            let reply = try await service(PasswordTransport([.success((json, status))])).save(code: "123456", password: secret, token: "token-a")
            XCTAssertEqual(reply, expected, "\(json) \(status)")
            let sent = try await service(PasswordTransport([.success((json, status))])).sendCode(token: "token-a")
            XCTAssertEqual(sent, expected, "\(json) \(status)")
        }
    }

    func testNetworkAndTheRouteGate() async throws {
        let cases: [(Error, LoginPasswordFailure)] = [(URLError(.notConnectedToInternet), .unreachable), (URLError(.timedOut), .network), (APIError.notConfigured, .disabled)]
        for (error, expected) in cases {
            let transport = PasswordTransport([.failure(error)])
            let reply = try await service(transport).save(code: "123456", password: secret, token: "token-a")
            XCTAssertEqual(reply, expected); XCTAssertEqual(transport.requests.count, 1, "no retry")
        }
    }
}

@MainActor final class LoginPasswordFlowTests: XCTestCase {
    func testSaveKeepsThisSession() async {
        let host = SettingsHost(); host.flow.open(); host.service.saves = [nil]
        await host.flow.sendCode()
        XCTAssertTrue(host.flow.state.codeSent); XCTAssertEqual(host.flow.resendRemaining(at: host.now), 60)
        await host.flow.save(code: "123456", password: secret)
        XCTAssertEqual(host.flow.state.outcome, .saved)
        XCTAssertEqual(host.service.saved.first?.token, "old-token"); XCTAssertEqual(host.expired, [])
    }

    func testAChangedSessionIsNotASuccess() async {
        let changed = SettingsHost(); changed.flow.open(); changed.service.saves = [nil]
        changed.service.during = { changed.snapshot = AuthChannelSessionSnapshot(epoch: 5, accountID: 99) }
        await changed.flow.save(code: "123456", password: secret)
        XCTAssertEqual(changed.flow.state.outcome, .signedOut)
    }

    func testADoubleTapSavesOnce() async {
        let host = SettingsHost(); host.flow.open(); host.service.saves = [nil]
        host.service.during = { await host.flow.save(code: "123456", password: secret); await host.flow.sendCode() }
        await host.flow.save(code: "123456", password: secret)
        XCTAssertEqual(host.service.saved.count, 1); XCTAssertEqual(host.service.codes, 0)
    }

    func testLocalChecksSendNothing() async {
        let host = SettingsHost(); host.flow.open()
        for (code, password, issue) in [("12", secret, LoginPasswordIssue.wrongCode), ("123456", "short", .tooSimple), ("123456", String(repeating: "ab", count: 40), .tooLong)] {
            await host.flow.save(code: code, password: password)
            XCTAssertEqual(host.flow.state.issue, issue)
        }
        XCTAssertTrue(host.service.saved.isEmpty)
        host.flow.edited()
        XCTAssertNil(host.flow.state.issue)
    }

    func testFailures() async {
        let issues: [(LoginPasswordFailure, LoginPasswordIssue)] = [(.wrongCode, .wrongCode), (.invalidPassword, .tooSimple),
            (.unreachable, .network), (.refused, .refused), (.codeTooSoon, .codeTooSoon), (.dailyLimit, .dailyLimit), (.codeNotSent, .codeNotSent)]
        for (failure, issue) in issues {
            let host = SettingsHost(); host.flow.open(); host.service.saves = [failure]
            await host.flow.save(code: "123456", password: secret)
            XCTAssertEqual(host.flow.state.issue, issue); XCTAssertNil(host.flow.state.outcome); XCTAssertEqual(host.service.saved.count, 1)
        }
        for (failure, outcome) in [(LoginPasswordFailure.disabled, LoginPasswordOutcome.unavailable), (.phoneRequired, .unavailable), (.signInExpired, .signedOut)] {
            let host = SettingsHost(); host.flow.open(); host.service.saves = [failure]
            await host.flow.save(code: "123456", password: secret)
            XCTAssertEqual(host.flow.state.outcome, outcome); XCTAssertEqual(host.expired, failure == .signInExpired ? ["old-token"] : [])
        }
    }

    /// The password may be saved and the code used: the status decides, and nothing is saved twice.
    func testALostAnswerIsSettledByTheStatus() async {
        func read(_ isSet: Bool) -> Result<LoginPasswordStatus, LoginPasswordFailure> {
            .success(LoginPasswordStatus(enabled: true, available: true, isSet: isSet, phoneMasked: nil))
        }
        let cases: [(before: Bool?, after: Result<LoginPasswordStatus, LoginPasswordFailure>, saved: Bool)] = [
            (false, read(true), true), (false, read(false), false), (true, read(true), false), (nil, read(true), false), (false, .failure(.network), false)
        ]
        for (before, after, saved) in cases {
            let host = SettingsHost(); host.flow.open(); host.service.saves = [.network]
            if let before { host.service.statuses = [read(before)]; _ = await host.flow.status() }
            host.service.statuses = [after]
            await host.flow.save(code: "123456", password: secret)
            XCTAssertEqual(host.flow.state.outcome, saved ? .saved : nil); XCTAssertEqual(host.flow.state.issue, saved ? nil : .answerLost)
            XCTAssertEqual(host.service.saved.count, 1)
        }
    }

    func testAfterASaveTheStatusSaysSet() async {
        let host = SettingsHost(); host.flow.open()
        host.service.statuses = [.success(LoginPasswordStatus(enabled: true, available: true, isSet: false, phoneMasked: nil))]
        _ = await host.flow.status()
        host.service.saves = [nil]
        await host.flow.save(code: "123456", password: secret)
        XCTAssertEqual(host.flow.knownStatus?.isSet, true)
    }

    func testAnotherMembersStatusIsNeverUsed() async {
        let host = SettingsHost(); host.flow.open()
        host.service.statuses = [.success(LoginPasswordStatus(enabled: true, available: true, isSet: false, phoneMasked: "138****0000"))]
        _ = await host.flow.status()
        XCTAssertEqual(host.flow.knownStatus?.phoneMasked, "138****0000")
        host.snapshot = AuthChannelSessionSnapshot(epoch: 5, accountID: 43)
        XCTAssertNil(host.flow.knownStatus)
        host.service.saves = [.network]
        host.service.statuses = [.success(LoginPasswordStatus(enabled: true, available: true, isSet: true, phoneMasked: nil))]
        await host.flow.save(code: "123456", password: secret)
        XCTAssertNil(host.flow.state.outcome); XCTAssertEqual(host.flow.state.issue, .answerLost)
    }

    func testTheWaitForACodeOutlivesThePage() async {
        let host = SettingsHost(); host.flow.open()
        await host.flow.sendCode(); host.flow.close(); host.flow.open()
        await host.flow.sendCode()
        XCTAssertEqual(host.service.codes, 1); XCTAssertEqual(host.flow.state.issue, .codeTooSoon)
        host.now = host.now.addingTimeInterval(61); host.service.codeAnswer = .unreachable
        await host.flow.sendCode()
        XCTAssertEqual(host.flow.state.issue, .network); XCTAssertEqual(host.flow.resendRemaining(at: host.now), 0, "nothing left the device")
    }

    func testStatusIsDroppedWhenTheSessionChanged() async {
        let host = SettingsHost(), answer = LoginPasswordStatus(enabled: true, available: true, isSet: true, phoneMasked: nil)
        host.service.statuses = [.success(answer), .success(answer), .failure(.signInExpired)]
        let read = await host.flow.status()
        XCTAssertEqual(read, answer)
        host.service.during = { host.snapshot = AuthChannelSessionSnapshot(epoch: 5, accountID: 43) }
        let late = await host.flow.status()
        XCTAssertNil(late)
        host.service.during = nil
        let expired = await host.flow.status()
        XCTAssertNil(expired); XCTAssertEqual(host.expired, ["old-token"])
        host.token = nil
        let guest = await host.flow.status()
        XCTAssertNil(guest)
    }

    func testNoSecretInDescriptions() async {
        let host = SettingsHost(); host.flow.open(); host.service.saves = [.unreachable]
        await host.flow.save(code: "135790", password: secret)
        var text = ""
        dump(host.flow.state, to: &text)
        XCTAssertFalse(text.contains(secret)); XCTAssertFalse(text.contains("135790")); XCTAssertFalse("\(LoginPasswordFailure.invalidPassword)".contains(secret))
    }
}
