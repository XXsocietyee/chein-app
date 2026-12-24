import Foundation
import XCTest
@testable import QuestifyCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

private final class AuthChannelFixtureTransport: HTTPTransport {
    var responses: [(String, Int)]
    var requests: [URLRequest] = []
    init(_ responses: [(String, Int)]) { self.responses = responses }
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        guard !responses.isEmpty else { throw URLError(.badServerResponse) }
        let next = responses.removeFirst()
        return (Data(next.0.utf8), next.1)
    }
}

@MainActor
final class AuthChannelServiceTests: XCTestCase {
    private let success = #"{"code":200,"token":"synthetic-token","data":{"id":7,"nickname":"Fixture"}}"#
    private func service(_ transport: AuthChannelFixtureTransport) throws -> AuthChannelService {
        try AuthChannelService(configuration: APIConfiguration(baseURL: URL(string: "https://api.example.com/gateway")!), transport: transport)
    }
    func testSMSPhoneAppleAndCurrentAccountUseExistingRoutesAndShapes() async throws {
        let transport = AuthChannelFixtureTransport([
            (#"{"code":200,"data":{"unrelated":true}}"#, 200), (success, 200), (success, 200),
            (#"{"code":200,"appUser":{"userId":7,"nickName":"Updated","userType":2,"role":"merchant"}}"#, 200)
        ])
        let service = try service(transport)
        try await service.sendSMSCode(phone: " 10000000000 ")
        let phone = try await service.loginWithPhone(phone: "10000000000", code: " 123456 ")
        let apple = try await service.loginWithApple(identityToken: "synthetic.apple.token")
        let current = try await service.currentAccount(token: apple.token)
        XCTAssertEqual(phone.account.id, 7); XCTAssertEqual(apple.token, "synthetic-token")
        XCTAssertEqual(current.nickname, "Updated"); XCTAssertEqual(current.effectiveRole, "merchant")
        XCTAssertEqual(transport.requests.map { $0.url!.path }, ["/gateway/api/sms/send", "/gateway/api/login/phone", "/gateway/api/login/apple", "/gateway/api/userInfo"])
        XCTAssertTrue(transport.requests.allSatisfy { $0.httpMethod == "POST" })
        for request in transport.requests.prefix(3) {
            XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
            XCTAssertTrue(request.value(forHTTPHeaderField: "Content-Type")!.hasPrefix("multipart/form-data; boundary="))
        }
        let smsBody = String(data: transport.requests[0].httpBody!, encoding: .utf8)!
        XCTAssertTrue(smsBody.contains("name=\"phone\"\r\n\r\n10000000000\r\n"))
        XCTAssertFalse(smsBody.contains("code"))
        let phoneBody = String(data: transport.requests[1].httpBody!, encoding: .utf8)!
        XCTAssertTrue(phoneBody.contains("name=\"code\"\r\n\r\n123456\r\n"))
        let appleBody = String(data: transport.requests[2].httpBody!, encoding: .utf8)!
        XCTAssertTrue(appleBody.contains("name=\"identityToken\"\r\n\r\nsynthetic.apple.token\r\n"))
        XCTAssertFalse(appleBody.contains("name=\"email\""))
        XCTAssertEqual(transport.requests[3].value(forHTTPHeaderField: "Authorization"), "synthetic-token")
        XCTAssertNil(transport.requests[3].httpBody)
    }
    /// P2-5: the first Apple authorization's given/family name reach `/api/login/apple` so a new account is not 城瘾用户.
    func testAppleLoginForwardsFirstAuthorizationNameParts() async throws {
        let transport = AuthChannelFixtureTransport([(success, 200), (success, 200)])
        let service = try service(transport)
        _ = try await service.loginWithApple(identityToken: "synthetic.apple.token", givenName: " 三 ", familyName: "张")
        _ = try await service.loginWithApple(identityToken: "synthetic.apple.token", givenName: "  ", familyName: nil)
        let named = String(data: transport.requests[0].httpBody!, encoding: .utf8)!
        XCTAssertTrue(named.contains("name=\"givenName\"\r\n\r\n三\r\n"))
        XCTAssertTrue(named.contains("name=\"familyName\"\r\n\r\n张\r\n"))
        XCTAssertTrue(named.contains("name=\"identityToken\"\r\n\r\nsynthetic.apple.token\r\n"))
        let unnamed = String(data: transport.requests[1].httpBody!, encoding: .utf8)!
        XCTAssertFalse(unnamed.contains("givenName"))
        XCTAssertFalse(unnamed.contains("familyName"))
        XCTAssertEqual(AuthChannelService.appleNamePart(String(repeating: "A", count: 40))?.count, 30)
        XCTAssertNil(AuthChannelService.appleNamePart("\u{0}"))
    }
    /// US launch: +1 SMS keeps the E.164 plus in the multipart body. China stays the bare 11 digits.
    func testUnitedStatesSMSKeepsTheE164Plus() async throws {
        XCTAssertEqual(try AuthChannelInput.phone("+14155550132"), "+14155550132")
        XCTAssertEqual(try AuthChannelInput.phone("13800138000"), "13800138000")
        XCTAssertThrowsError(try AuthChannelInput.phone("+11155550132")) { error in
            XCTAssertEqual(error as? AuthChannelError, .invalidPhone)
        }
        let transport = AuthChannelFixtureTransport([(#"{"code":200}"#, 200), (success, 200)])
        let service = try service(transport)
        try await service.sendSMSCode(phone: "+14155550132")
        _ = try await service.loginWithPhone(phone: "+14155550132", code: "123456")
        let sms = String(data: transport.requests[0].httpBody!, encoding: .utf8)!
        let login = String(data: transport.requests[1].httpBody!, encoding: .utf8)!
        XCTAssertTrue(sms.contains("name=\"phone\"\r\n\r\n+14155550132\r\n"), sms)
        XCTAssertTrue(login.contains("name=\"phone\"\r\n\r\n+14155550132\r\n"), login)
    }
    func testInvalidPhoneAndCodeNeverDispatch() async throws {
        let transport = AuthChannelFixtureTransport([]), service = try service(transport)
        for phone in ["", "20000000000", "1000000000", "100000000000", "+8610000000000", "１0000000000", "1000000000x", "1000\n000000"] {
            do { try await service.sendSMSCode(phone: phone); XCTFail("Invalid phone must fail") }
            catch { XCTAssertEqual(error as? AuthChannelError, .invalidPhone) }
        }
        for code in ["", "1", "12345", "1234567", "１２３", "12 3", "12\n3", "a123"] {
            do { _ = try await service.loginWithPhone(phone: "10000000000", code: code); XCTFail("Invalid code must fail") }
            catch { XCTAssertEqual(error as? AuthChannelError, .invalidCode) }
        }
        XCTAssertTrue(transport.requests.isEmpty)
    }
    func testInvalidAppleCredentialNeverDispatches() async throws {
        let transport = AuthChannelFixtureTransport([]), service = try service(transport)
        for token in ["", " ", "bad\r\ncredential", "bad\tcredential", "bad\0credential", "非ASCII"] {
            do { _ = try await service.loginWithApple(identityToken: token); XCTFail("Invalid credential must fail") }
            catch { XCTAssertEqual(error as? AuthChannelError, .invalidAppleCredential) }
        }
        XCTAssertTrue(transport.requests.isEmpty)
    }
    func testMalformedLoginNeverCreatesResult() async throws {
        for json in [#"{"code":200}"#, #"{"code":200,"token":"token","data":{"id":0}}"#,
                     #"{"code":200,"token":" ","data":{"id":7}}"#,
                     #"{"code":200,"token":"bad\nheader","data":{"id":7}}"#,
                     #"{"code":200,"token":"token","data":[]}"#, "not-json"] {
            let transport = AuthChannelFixtureTransport([(json, 200)])
            do { _ = try await service(transport).loginWithPhone(phone: "10000000000", code: "123456"); XCTFail("Malformed login must fail") }
            catch { XCTAssertEqual(error as? APIError, .malformedResponse) }
            XCTAssertEqual(transport.requests.count, 1)
        }
    }
    func testPhoneLoginWrongOrExpiredCodeIsTypedButOtherBusinessErrorsStayGeneric() async throws {
        let rejected = AuthChannelFixtureTransport([(#"{"code":500,"msg":"验证码错误或已过期"}"#, 200)])
        do { _ = try await service(rejected).loginWithPhone(phone: "10000000000", code: "123456"); XCTFail("Must fail") }
        catch { XCTAssertEqual(error as? AuthChannelError, .codeRejected) }
        for (message, expected) in [("账号已被冻结", AuthChannelError.accountFrozen), ("账号已删除", .accountDeleted)] {
            let body = #"{"code":500,"msg":""# + message + #""}"#
            do { _ = try await service(AuthChannelFixtureTransport([(body, 200)])).loginWithPhone(phone: "10000000000", code: "123456"); XCTFail("Must fail") }
            catch { XCTAssertEqual(error as? AuthChannelError, expected) }
            do { _ = try await service(AuthChannelFixtureTransport([(body, 200)])).loginWithApple(identityToken: "synthetic.apple.token"); XCTFail("Must fail") }
            catch { XCTAssertEqual(error as? AuthChannelError, expected) }
            do { try await service(AuthChannelFixtureTransport([(body, 200)])).sendSMSCode(phone: "10000000000"); XCTFail("Must fail") }
            catch { XCTAssertEqual(error as? APIError, .businessCode(500)) }
        }
        let other = AuthChannelFixtureTransport([(#"{"code":500,"msg":"注册失败"}"#, 200)])
        do { _ = try await service(other).loginWithPhone(phone: "10000000000", code: "123456"); XCTFail("Must fail") }
        catch { XCTAssertEqual(error as? APIError, .businessCode(500)) }
        let sms = AuthChannelFixtureTransport([(#"{"code":500,"msg":"验证码错误或已过期"}"#, 200)])
        do { try await service(sms).sendSMSCode(phone: "10000000000"); XCTFail("Must fail") }
        catch { XCTAssertEqual(error as? APIError, .businessCode(500)) }
        XCTAssertEqual(AuthChannelIssue.codeRejected.localizationKey, "auth.channels.codeRejected")
    }
    func testHTTPAndBusinessRateLimitsNeverRetry() async throws {
        for response in [("{}", 429), (#"{"code":429,"msg":"arbitrary private details"}"#, 200)] {
            let transport = AuthChannelFixtureTransport([response])
            do { try await service(transport).sendSMSCode(phone: "10000000000"); XCTFail("Must fail") }
            catch { XCTAssertEqual(error as? AuthChannelError, .rateLimited) }
            XCTAssertEqual(transport.requests.count, 1)
        }
    }
    /// P1-16: SmsVerificationService answers code 500 with a typed errorCode; each maps to its own message.
    func testBackendSMSErrorCodesMapToTypedFailures() async throws {
        let cases: [(String, AuthChannelError)] = [("SMS_RATE_LIMITED", .rateLimited), ("SMS_DAILY_LIMIT", .smsDailyLimit),
                                                   ("SMS_INTL_NOT_CONFIGURED", .smsRegionUnavailable)]
        for (code, expected) in cases {
            let body = #"{"code":500,"msg":"private","errorCode":""# + code + #""}"#
            let transport = AuthChannelFixtureTransport([(body, 200)])
            do { try await service(transport).sendSMSCode(phone: "10000000000"); XCTFail("Must fail") }
            catch { XCTAssertEqual(error as? AuthChannelError, expected) }
            XCTAssertEqual(transport.requests.count, 1)
        }
        XCTAssertNil(AuthChannelError.sms(errorCode: "OTHER"))
        XCTAssertNil(AuthChannelError.sms(errorCode: nil))
        XCTAssertEqual(AuthChannelIssue.smsDailyLimit.localizationKey, "auth.channels.smsDailyLimit")
        XCTAssertEqual(AuthChannelIssue.smsRegionUnavailable.localizationKey, "auth.channels.smsRegionUnavailable")
    }
    func testBusinessAndHTTPFailuresKeepStructuredCodesWithoutRawMessage() async throws {
        for (response, expected) in [((#"{"code":500,"msg":"private server internals"}"#, 200), APIError.businessCode(500)),
                                    ((#"{"code":401}"#, 200), APIError.unauthorized),
                                    (("{}", 401), APIError.unauthorized), (("{}", 503), APIError.httpStatus(503)),
                                    (("<html>error</html>", 200), APIError.malformedResponse)] {
            let transport = AuthChannelFixtureTransport([response])
            do { try await service(transport).sendSMSCode(phone: "10000000000"); XCTFail("Must fail") }
            catch { XCTAssertEqual(error as? APIError, expected) }
            XCTAssertEqual(transport.requests.count, 1)
        }
    }
    func testAlreadyCancelledTaskNeverDispatches() async throws {
        let transport = AuthChannelFixtureTransport([]), service = try service(transport)
        let task = Task { () -> Bool in
            withUnsafeCurrentTask { $0?.cancel() }
            do { try await service.sendSMSCode(phone: "10000000000"); return false }
            catch { return error is CancellationError }
        }
        let cancelled = await task.value
        XCTAssertTrue(cancelled); XCTAssertTrue(transport.requests.isEmpty)
    }
}
