import Foundation
import XCTest
@testable import QuestifyCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Backend AUTH-PROPOSAL A/B: rawNonce from `api/login/apple/nonce`, rawNonce + authorizationCode on `api/login/apple`,
/// and graceful fallback when the endpoint is absent. Synthetic transport only.
private final class NonceFixtureTransport: HTTPTransport {
    var responses: [(String, Int)]
    var requests: [URLRequest] = []
    init(_ responses: [(String, Int)]) { self.responses = responses }
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        guard !responses.isEmpty else { throw URLError(.notConnectedToInternet) }
        let next = responses.removeFirst()
        return (Data(next.0.utf8), next.1)
    }
}

@MainActor private final class NonceCoordinatorService: AuthChannelServing {
    var nonce: String?
    var seen: [(rawNonce: String?, code: String?)] = []
    /// Runs while the nonce read is in flight (e.g. the coordinator cancels the attempt).
    var duringNonce: (@MainActor () -> Void)?
    func account() throws -> Account {
        try JSONDecoder().decode(Account.self, from: Data("{\"id\":7,\"role\":\"player\",\"nickname\":\"N\"}".utf8))
    }
    func sendSMSCode(phone: String) async throws {}
    func loginWithPhone(phone: String, code: String) async throws -> LoginResult { LoginResult(token: "t", account: try account()) }
    func loginWithApple(identityToken: String) async throws -> LoginResult { LoginResult(token: "t", account: try account()) }
    func appleLoginNonce() async -> String? {
        duringNonce?()
        return nonce
    }
    func loginWithApple(identityToken: String, givenName: String?, familyName: String?,
                        rawNonce: String?, authorizationCode: String?) async throws -> LoginResult {
        seen.append((rawNonce, authorizationCode))
        return LoginResult(token: "t", account: try account())
    }
    func currentAccount(token: String) async throws -> Account { try account() }
}

@MainActor private final class NonceSessionBox {
    var snapshot = AuthChannelSessionSnapshot(epoch: 1, accountID: nil)
}

@MainActor
final class AppleLoginNonceTests: XCTestCase {
    private let raw = String(repeating: "ab", count: 32)
    private let success = #"{"code":200,"token":"synthetic-token","data":{"id":7,"nickname":"Fixture"}}"#

    private func service(_ transport: NonceFixtureTransport) throws -> AuthChannelService {
        try AuthChannelService(configuration: APIConfiguration(baseURL: URL(string: "https://api.example.com/gateway")!), transport: transport)
    }

    func testNonceEndpointReturnsRawNonce() async throws {
        let transport = NonceFixtureTransport([(#"{"code":200,"data":{"rawNonce":"\#(raw)"}}"#, 200)])
        let svc = try service(transport)
        let nonce = await svc.appleLoginNonce()
        XCTAssertEqual(nonce, raw)
        XCTAssertEqual(transport.requests.first?.url?.path, "/gateway/api/login/apple/nonce")
        XCTAssertEqual(transport.requests.first?.httpMethod, "POST")
        XCTAssertNil(transport.requests.first?.value(forHTTPHeaderField: "Authorization"))
    }

    func testMissingOrBrokenEndpointFallsBackToNoNonce() async throws {
        for response in [("<html>Not Found</html>", 404), (#"{"code":500,"msg":"x"}"#, 200),
                         (#"{"code":200,"data":{"rawNonce":"short"}}"#, 200), (#"{"code":429}"#, 429)] {
            let svc = try service(NonceFixtureTransport([response]))
            let nonce = await svc.appleLoginNonce()
            XCTAssertNil(nonce, "\(response)")
        }
        let offlineService = try service(NonceFixtureTransport([]))
        let offline = await offlineService.appleLoginNonce()
        XCTAssertNil(offline)
    }

    func testLoginSendsRawNonceAndAuthorizationCode() async throws {
        let transport = NonceFixtureTransport([(success, 200), (success, 200)])
        let service = try service(transport)
        _ = try await service.loginWithApple(identityToken: "synthetic.apple.token", givenName: nil, familyName: nil,
                                             rawNonce: raw, authorizationCode: "c0de.synthetic")
        _ = try await service.loginWithApple(identityToken: "synthetic.apple.token", givenName: nil, familyName: nil,
                                             rawNonce: "not-hex", authorizationCode: " ")
        let first = String(data: transport.requests[0].httpBody!, encoding: .utf8)!
        XCTAssertTrue(first.contains("name=\"rawNonce\"\r\n\r\n\(raw)\r\n"))
        XCTAssertTrue(first.contains("name=\"authorizationCode\"\r\n\r\nc0de.synthetic\r\n"))
        let second = String(data: transport.requests[1].httpBody!, encoding: .utf8)!
        XCTAssertFalse(second.contains("rawNonce"))
        XCTAssertFalse(second.contains("authorizationCode"))
        XCTAssertEqual(transport.requests.map { $0.url!.path }, ["/gateway/api/login/apple", "/gateway/api/login/apple"])
    }

    func testCoordinatorUsesNonceOnceAndFallsBackWithoutIt() async throws {
        let backend = NonceCoordinatorService()
        let session = NonceSessionBox()
        let coordinator = AuthChannelCoordinator(service: backend, appleConfigurationVerified: true,
            currentSession: { session.snapshot },
            commitLogin: { result, expected in
                session.snapshot = .init(epoch: expected.epoch + 1, accountID: result.account.id)
                return true
            })
        backend.nonce = raw
        let attempt = try XCTUnwrap(coordinator.beginAppleAuthorization())
        let fetched = await coordinator.prepareAppleNonce(attempt)
        XCTAssertEqual(fetched, raw)
        await coordinator.completeAppleAuthorization(attempt, identityToken: "synthetic.apple.token", authorizationCode: "code-1")
        XCTAssertEqual(backend.seen.first?.rawNonce, raw)
        XCTAssertEqual(backend.seen.first?.code, "code-1")

        // Older backend: no nonce, sign-in still completes without one.
        coordinator.cancel()
        session.snapshot = .init(epoch: 9, accountID: nil)
        backend.nonce = nil
        let second = try XCTUnwrap(coordinator.beginAppleAuthorization())
        let none = await coordinator.prepareAppleNonce(second)
        XCTAssertNil(none)
        await coordinator.completeAppleAuthorization(second, identityToken: "synthetic.apple.token")
        XCTAssertEqual(backend.seen.count, 2)
        XCTAssertNil(backend.seen[1].rawNonce)
        XCTAssertNil(backend.seen[1].code)
    }

    func testCancelledAttemptDropsFetchedNonce() async throws {
        let backend = NonceCoordinatorService()
        backend.nonce = raw
        let coordinator = AuthChannelCoordinator(service: backend, appleConfigurationVerified: true,
            currentSession: { AuthChannelSessionSnapshot(epoch: 1, accountID: nil) }, commitLogin: { _, _ in true })
        let attempt = try XCTUnwrap(coordinator.beginAppleAuthorization())
        coordinator.cancel()
        let nonce = await coordinator.prepareAppleNonce(attempt)
        XCTAssertNil(nonce)
    }

    func testCancelWhileNonceLoadsMakesAttemptUncompletable() async throws {
        let backend = NonceCoordinatorService()
        backend.nonce = raw
        let coordinator = AuthChannelCoordinator(service: backend, appleConfigurationVerified: true,
            currentSession: { AuthChannelSessionSnapshot(epoch: 1, accountID: nil) }, commitLogin: { _, _ in true })
        let attempt = try XCTUnwrap(coordinator.beginAppleAuthorization())
        XCTAssertTrue(coordinator.canCompleteAppleAuthorization(attempt))
        backend.duringNonce = { [weak coordinator] in coordinator?.cancel() }
        let nonce = await coordinator.prepareAppleNonce(attempt)
        // The Apple button reads exactly this after the nonce returns and opens no sheet when it is false.
        XCTAssertNil(nonce)
        XCTAssertFalse(coordinator.canCompleteAppleAuthorization(attempt))
        await coordinator.completeAppleAuthorization(attempt, identityToken: "synthetic.apple.token")
        XCTAssertTrue(backend.seen.isEmpty)
    }

    func testChinaProductionAdmitsOnlyTheNonceRead() {
        XCTAssertTrue(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/login/apple/nonce"))
        XCTAssertFalse(ChinaReviewedRouteCapability.isBackendMissing("/api/login/apple/nonce"))
        XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/login/apple/nonce/extra"))
    }
}

/// Review 1222: the app's own request check (`appleLoginFormFields`, `isAppleNonceRequest`) admits exactly the
/// forms `AuthChannelService` sends. Synthetic values only.
@MainActor
final class AppleLoginFormGateTests: XCTestCase {
    private let configuration = try! APIConfiguration(baseURL: URL(string: "https://api.example.com/gateway")!)
    private let nonce = String(repeating: "ab", count: 32)
    private let success = #"{"code":200,"token":"synthetic-token","data":{"id":7,"nickname":"Fixture"}}"#
    private var apple: URL { configuration.url(for: .apple) }

    private func fields(of request: URLRequest) -> [String: String]? {
        let prefix = "multipart/form-data; boundary="
        guard let type = request.value(forHTTPHeaderField: "Content-Type"), type.hasPrefix(prefix),
              let body = request.httpBody else { return nil }
        return AuthChannelService.appleLoginFormFields(body, url: request.url!, boundary: String(type.dropFirst(prefix.count)))
    }
    private func form(_ fields: [String: String], boundary: String = UUID().uuidString) throws -> URLRequest {
        try AuthRequestBuilder.makeFormRequest(url: apple, fields: fields, token: nil, boundary: boundary)
    }

    func testEveryFormTheServiceSendsIsAccepted() async throws {
        let transport = NonceFixtureTransport([(success, 200), (success, 200), (success, 200), (success, 200)])
        let service = AuthChannelService(configuration: configuration, transport: transport)
        _ = try await service.loginWithApple(identityToken: "synthetic.apple.token", givenName: "  Synthetic\n",
                                             familyName: "Fixture", rawNonce: nonce, authorizationCode: " c0de.synthetic ")
        _ = try await service.loginWithApple(identityToken: "synthetic.apple.token")
        _ = try await service.loginWithApple(identityToken: "synthetic.apple.token", givenName: String(repeating: "名", count: 40),
                                             familyName: nil, rawNonce: nil, authorizationCode: String(repeating: "c", count: 2048))
        XCTAssertEqual(fields(of: transport.requests[0]), ["identityToken": "synthetic.apple.token", "givenName": "Synthetic",
                                                           "familyName": "Fixture", "rawNonce": nonce, "authorizationCode": "c0de.synthetic"])
        XCTAssertEqual(fields(of: transport.requests[1]), ["identityToken": "synthetic.apple.token"])
        XCTAssertEqual(fields(of: transport.requests[2])?["givenName"], String(repeating: "名", count: 30))
        XCTAssertEqual(fields(of: transport.requests[2])?["authorizationCode"]?.utf8.count, 2048)
        // The cut at 30 characters lands on a space: the name is trimmed again, so the form still passes.
        _ = try await service.loginWithApple(identityToken: "synthetic.apple.token", givenName: String(repeating: "x", count: 29) + " Synthetic",
                                             familyName: nil, rawNonce: nil, authorizationCode: nil)
        XCTAssertEqual(fields(of: transport.requests[3])?["givenName"], String(repeating: "x", count: 29))
    }

    func testUnknownMalformedOrDuplicateFieldsAreRefused() throws {
        let token = "synthetic.apple.token"
        for bad in [
            ["givenName": "Synthetic"],                                   // no identityToken
            ["identityToken": " synthetic.apple.token"],                   // untrimmed token
            ["identityToken": token, "email": "synthetic"],                // unknown field
            ["identityToken": token, "code": "synthetic"],                 // the WeChat field name
            ["identityToken": token, "rawNonce": String(repeating: "AB", count: 32)],
            ["identityToken": token, "rawNonce": String(repeating: "a", count: 63)],
            ["identityToken": token, "givenName": " Synthetic"],
            ["identityToken": token, "familyName": String(repeating: "x", count: 31)],
            ["identityToken": token, "familyName": "Fix\u{7}ture"],
            ["identityToken": token, "authorizationCode": String(repeating: "c", count: 2049)],
            ["identityToken": token, "authorizationCode": "synthetic\u{9}code"],
        ] {
            XCTAssertNil(fields(of: try form(bad)), "\(bad.keys.sorted())")
        }
        // Duplicate part, trailing bytes, a missing close and an unusual boundary.
        let boundary = UUID().uuidString
        let good = try form(["identityToken": token, "givenName": "Synthetic"], boundary: boundary)
        let text = String(decoding: good.httpBody!, as: UTF8.self)
        let part = "--\(boundary)\r\nContent-Disposition: form-data; name=\"givenName\"\r\n\r\nSynthetic\r\n"
        XCTAssertNotNil(AuthChannelService.appleLoginFormFields(good.httpBody!, url: apple, boundary: boundary))
        for body in [part + text, text + "x", String(text.dropLast("--\(boundary)--\r\n".count))] {
            XCTAssertNil(AuthChannelService.appleLoginFormFields(Data(body.utf8), url: apple, boundary: boundary))
        }
        for odd in ["CustomBoundary", boundary.lowercased(), "CoopNative-\(boundary)"] {
            let request = try form(["identityToken": token], boundary: odd)
            XCTAssertNil(AuthChannelService.appleLoginFormFields(request.httpBody!, url: apple, boundary: odd), odd)
        }
    }

    func testNonceRequestIsAdmittedOnlyInTheBuilderShape() async throws {
        let transport = NonceFixtureTransport([(#"{"code":200,"data":{"rawNonce":"\#(nonce)"}}"#, 200)])
        _ = await AuthChannelService(configuration: configuration, transport: transport).appleLoginNonce()
        let sent = try XCTUnwrap(transport.requests.first)
        XCTAssertTrue(AuthChannelService.isAppleNonceRequest(sent, configuration: configuration))
        XCTAssertTrue(AuthChannelService.isAppleNonceRequest(try AccountDeleteAppleNonce.request(baseURL: configuration.baseURL),
                                                             configuration: configuration))
        var withToken = sent; withToken.setValue("synthetic-token", forHTTPHeaderField: "Authorization")
        var withHeader = sent; withHeader.setValue("synthetic", forHTTPHeaderField: "X-Synthetic")
        var asGet = sent; asGet.httpMethod = "GET"
        var withQuery = sent; withQuery.url = URL(string: sent.url!.absoluteString + "?a=1")
        var otherPath = sent; otherPath.url = configuration.url(for: .apple)
        let boundary = UUID().uuidString
        let withField = try AuthRequestBuilder(configuration: configuration).make(.appleNonce, fields: ["rawNonce": nonce], boundary: boundary)
        let oddBoundary = try AuthRequestBuilder(configuration: configuration).make(.appleNonce, boundary: "CustomBoundary")
        for (label, request) in [("token", withToken), ("header", withHeader), ("GET", asGet), ("query", withQuery),
                                 ("path", otherPath), ("field", withField), ("boundary", oddBoundary)] {
            XCTAssertFalse(AuthChannelService.isAppleNonceRequest(request, configuration: configuration), label)
        }
    }
}
