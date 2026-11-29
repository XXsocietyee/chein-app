import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for `api/login*` and `api/logout` (receipt `docs/release/receipts/k60-contracts-c-r3.md`).
/// Drives the real `AuthService`, `AuthChannelService` and `WeChatAppAuthService` through a recording transport.
/// Every sign-in route is POST multipart form with a raw `Authorization` only where the session already exists.
/// Credentials in fixtures are dummy strings; nothing is persisted.
@MainActor final class K60LoginContractTests: XCTestCase {
    private final class Recorder: HTTPTransport {
        var requests: [URLRequest] = []
        var reply = Data()
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, 200) }
    }

    private func configuration() throws -> APIConfiguration {
        try APIConfiguration(baseURL: URL(string: "https://auth.test/")!)
    }

    private let accountJSON = #"{"userId":7,"nickName":"夜跑小林","avatar":"https://cdn.test/avatar/7.png","role":"player","userType":"1","point":1280,"levelId":5}"#

    private func loginReply() -> Data {
        Data(("{\"code\":200,\"msg\":\"ok\",\"token\":\"k60-session-token\",\"data\":" + accountJSON + "}").utf8)
    }

    /// Multipart field names in send order (the builder sorts them).
    private func formNames(_ request: URLRequest) -> [String] {
        let text = String(decoding: request.httpBody ?? Data(), as: UTF8.self)
        var names: [String] = []
        for part in text.components(separatedBy: "Content-Disposition: form-data; name=\"").dropFirst() {
            if let end = part.firstIndex(of: "\"") { names.append(String(part[..<end])) }
        }
        return names
    }

    private func formValue(_ request: URLRequest, _ key: String) -> String? {
        let text = String(decoding: request.httpBody ?? Data(), as: UTF8.self)
        let marker = "name=\"" + key + "\"\r\n\r\n"
        guard let start = text.range(of: marker), let end = text[start.upperBound...].range(of: "\r\n") else { return nil }
        return String(text[start.upperBound..<end.lowerBound])
    }

    private func assertMultipartPost(_ request: URLRequest, _ path: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(request.httpMethod, "POST", file: file, line: line)
        XCTAssertEqual(request.url?.path, path, file: file, line: line)
        XCTAssertNil(request.url?.query, file: file, line: line)
        let type = request.value(forHTTPHeaderField: "Content-Type") ?? ""
        XCTAssertTrue(type.hasPrefix("multipart/form-data; boundary="), file: file, line: line)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Accept"), "application/json", file: file, line: line)
    }

    private func assertAccount(_ account: Account, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(account.id, 7, file: file, line: line)
        XCTAssertEqual(account.nickname, "夜跑小林", file: file, line: line)
        XCTAssertEqual(account.avatar, "https://cdn.test/avatar/7.png", file: file, line: line)
        XCTAssertEqual(account.role, "player", file: file, line: line)
        XCTAssertEqual(account.userType, 1, file: file, line: line)
        XCTAssertEqual(account.xp, 1280, file: file, line: line)
        XCTAssertEqual(account.level, 5, file: file, line: line)
    }

    func testPasswordLoginIsPostFormWithUsernamePasswordAndDecodesTokenAndAccount() async throws {
        let t = Recorder()
        t.reply = loginReply()
        let result = try await AuthService(configuration: configuration(), transport: t).login(username: "k60-user", password: "k60-dummy-pass")
        let request = try XCTUnwrap(t.requests.first)
        assertMultipartPost(request, "/api/login")
        XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
        XCTAssertEqual(formNames(request), ["password", "username"])
        XCTAssertEqual(formValue(request, "username"), "k60-user")
        XCTAssertEqual(result.token, "k60-session-token")
        assertAccount(result.account)
        XCTAssertFalse(result.linkedMiniProgram)
    }

    func testPhoneLoginIsPostFormWithPhoneAndCodeAndDecodesTokenAndAccount() async throws {
        let t = Recorder()
        t.reply = loginReply()
        let result = try await AuthChannelService(configuration: configuration(), transport: t).loginWithPhone(phone: "13800138000", code: "246810")
        let request = try XCTUnwrap(t.requests.first)
        assertMultipartPost(request, "/api/login/phone")
        XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
        XCTAssertEqual(formNames(request), ["code", "phone"])
        XCTAssertEqual(formValue(request, "phone"), "13800138000")
        XCTAssertEqual(formValue(request, "code"), "246810")
        XCTAssertEqual(result.token, "k60-session-token")
        assertAccount(result.account)
    }

    func testAppleLoginIsPostFormWithIdentityTokenAndNamePartsAndDecodesAccount() async throws {
        let t = Recorder()
        t.reply = loginReply()
        let result = try await AuthChannelService(configuration: configuration(), transport: t)
            .loginWithApple(identityToken: "k60.dummy.identity", givenName: " 小林 ", familyName: "陈")
        let request = try XCTUnwrap(t.requests.first)
        assertMultipartPost(request, "/api/login/apple")
        XCTAssertEqual(formNames(request), ["familyName", "givenName", "identityToken"])
        XCTAssertEqual(formValue(request, "givenName"), "小林")
        XCTAssertEqual(formValue(request, "identityToken"), "k60.dummy.identity")
        assertAccount(result.account)
    }

    func testAppleLoginWithoutNameSendsOnlyIdentityToken() async throws {
        let t = Recorder()
        t.reply = loginReply()
        _ = try await AuthChannelService(configuration: configuration(), transport: t).loginWithApple(identityToken: "k60.dummy.identity")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(formNames(request), ["identityToken"])
    }

    func testWeChatAppLoginIsPostFormWithCodeAndDecodesLinkedMiniProgram() async throws {
        let t = Recorder()
        t.reply = Data(("{\"code\":200,\"token\":\"k60-session-token\",\"linkedMiniProgram\":true,\"data\":" + accountJSON + "}").utf8)
        let result = try await WeChatAppAuthService(configuration: configuration(), transport: t).exchange(code: "k60-wx-code")
        let request = try XCTUnwrap(t.requests.first)
        assertMultipartPost(request, "/api/login/wechat/app")
        XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
        XCTAssertEqual(formNames(request), ["code"])
        XCTAssertEqual(formValue(request, "code"), "k60-wx-code")
        XCTAssertEqual(result.token, "k60-session-token")
        XCTAssertTrue(result.linkedMiniProgram)
        assertAccount(result.account)
    }

    func testLogoutIsPostEmptyFormWithRawAuthorization() async throws {
        let t = Recorder()
        t.reply = Data(#"{"code":200,"msg":"退出成功"}"#.utf8)
        try await AuthService(configuration: configuration(), transport: t).logout(token: "k60-session-token")
        let request = try XCTUnwrap(t.requests.first)
        assertMultipartPost(request, "/api/logout")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "k60-session-token")
        XCTAssertTrue(formNames(request).isEmpty)
    }

    func testLoginCodeRequestIsPostURLEncodedWithOnlyCode() throws {
        let request = try Cov3AMPContract.loginCode(baseURL: URL(string: "https://auth.test/")!, code: "k60 wx/code")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/login/code")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/x-www-form-urlencoded;")
        XCTAssertEqual(String(decoding: request.httpBody ?? Data(), as: UTF8.self), "code=k60%20wx%2Fcode")
    }

    func testLoginWithoutTokenOrAccountIsMalformed() async throws {
        let t = Recorder()
        t.reply = Data(#"{"code":200,"msg":"ok","data":{"userId":7}}"#.utf8)
        do {
            _ = try await AuthService(configuration: configuration(), transport: t).login(username: "k60-user", password: "k60-dummy-pass")
            XCTFail("a login reply without a token must be refused")
        } catch {
            XCTAssertEqual(error as? APIError, .malformedResponse)
        }
    }
}
