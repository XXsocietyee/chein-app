import XCTest
@testable import QuestifyCore

/// st-devices: `deviceName` / `systemVersion` on every sign-in, and the sign-in allowlist accepting exactly them.
@MainActor final class SignInDeviceFieldsTests: XCTestCase {
    private let api = try! APIConfiguration(baseURL: URL(string: "https://fixture.example")!)

    func testMarketNamesNeverUseThePersonsName() {
        XCTAssertEqual(SignInDeviceFields.marketName(hardware: "iPhone18,3"), "iPhone 17")
        XCTAssertEqual(SignInDeviceFields.marketName(hardware: "iPhone17,1"), "iPhone 16 Pro")
        XCTAssertEqual(SignInDeviceFields.marketName(hardware: "iPhone99,9"), "iPhone")
        XCTAssertEqual(SignInDeviceFields.marketName(hardware: "iPad16,3"), "iPad")
        XCTAssertEqual(SignInDeviceFields.marketName(hardware: ""), "iPhone")
        for name in SignInDeviceFields.marketNames.values {
            XCTAssertLessThanOrEqual(name.count, 40)
            XCTAssertEqual(SignInDeviceFields.sanitizedName(name), name)
        }
    }

    func testSanitising() {
        XCTAssertEqual(SignInDeviceFields.sanitizedVersion("27.0.1"), "27.0.1")
        for bad in ["", "iOS 27", "27..0", ".27", "27.", "27.0-beta", String(repeating: "1", count: 17)] {
            XCTAssertNil(SignInDeviceFields.sanitizedVersion(bad), bad)
        }
        XCTAssertNil(SignInDeviceFields.sanitizedName("小明的 iPhone"))
        XCTAssertNil(SignInDeviceFields.sanitizedName(String(repeating: "a", count: 41)))
        XCTAssertNil(SignInDeviceFields(deviceName: nil, systemVersion: "27.0"))
        XCTAssertEqual(SignInDeviceFields(deviceName: "iPhone 17", systemVersion: "beta")?.fields, ["deviceName": "iPhone 17"])
        let current = SignInDeviceFields.current()
        XCTAssertNotNil(current)
        if let version = current?.systemVersion { XCTAssertEqual(SignInDeviceFields.sanitizedVersion(version), version) }
    }

    func testMergeNeverReplacesTheCallersField() {
        let fields = SignInDeviceFields(deviceName: "iPhone 17", systemVersion: "27.0")!
        XCTAssertEqual(fields.merged(into: ["code": "123456", "deviceName": "own"]),
                       ["code": "123456", "deviceName": "own", "systemVersion": "27.0"])
    }

    func testPhoneSignInSendsTheFieldsAndTheAllowlistAdmitsThem() async throws {
        let transport = DeviceFieldsTransport(#"{"code":200,"token":"tok","data":{"id":7,"role":"player"}}"#)
        let device = SignInDeviceFields(deviceName: "iPhone 17", systemVersion: "27.0")!
        let service = AuthChannelService(configuration: api, transport: transport, deviceFields: device)
        _ = try? await service.loginWithPhone(phone: "13800000000", code: "123456")
        let request = try XCTUnwrap(transport.requests.first)
        let body = try XCTUnwrap(String(data: try XCTUnwrap(request.httpBody), encoding: .utf8))
        XCTAssertTrue(body.contains("name=\"deviceName\"\r\n\r\niPhone 17\r\n"))
        XCTAssertTrue(body.contains("name=\"systemVersion\"\r\n\r\n27.0\r\n"))
        XCTAssertTrue(CNAccountSessionService.accepts(request, configuration: api))
    }

    func testAllowlistStillAdmitsTheOldShapeAndRefusesAnythingElse() throws {
        let url = api.url(for: .phone)
        let base = ["phone": "13800000000", "code": "123456"]
        let old = try AuthRequestBuilder.makeFormRequest(url: url, fields: base, token: nil, boundary: "b-1")
        XCTAssertTrue(CNAccountSessionService.accepts(old, configuration: api), "a build without the fields still signs in")
        let nameOnly = try AuthRequestBuilder.makeFormRequest(url: url, fields: base.merging(["deviceName": "iPhone"]) { a, _ in a }, token: nil, boundary: "b-1")
        XCTAssertTrue(CNAccountSessionService.accepts(nameOnly, configuration: api))
        for extra in [["deviceName": "小明的 iPhone"], ["systemVersion": "27.0"], ["deviceName": "iPhone", "systemVersion": "iOS 27"],
                      ["deviceName": "iPhone", "role": "merchant"]] {
            let request = try AuthRequestBuilder.makeFormRequest(url: url, fields: base.merging(extra) { a, _ in a }, token: nil, boundary: "b-1")
            XCTAssertFalse(CNAccountSessionService.accepts(request, configuration: api), "\(extra)")
        }
    }

    func testOptionalFieldsReader() {
        let boundary = "b-2"
        let part = { (key: String, value: String) in "--\(boundary)\r\nContent-Disposition: form-data; name=\"\(key)\"\r\n\r\n\(value)\r\n" }
        XCTAssertEqual(SignInDeviceFields.optionalFields(inMultipart: part("code", "x"), boundary: boundary), [:])
        XCTAssertEqual(SignInDeviceFields.optionalFields(inMultipart: part("deviceName", "iPhone 17") + part("systemVersion", "27.0"), boundary: boundary),
                       ["deviceName": "iPhone 17", "systemVersion": "27.0"])
        XCTAssertNil(SignInDeviceFields.optionalFields(inMultipart: part("deviceName", "Bob's phone"), boundary: boundary))
    }

    func testWeChatExchangeSendsTheFieldsNextToTheCode() async throws {
        let transport = DeviceFieldsTransport(#"{"code":200,"token":"tok","data":{"id":7,"role":"player"}}"#)
        let service = WeChatAppAuthService(configuration: api, transport: transport,
                                           deviceFields: SignInDeviceFields(deviceName: "iPhone Air", systemVersion: "26.1"))
        _ = try? await service.exchange(code: "wx-code")
        let body = try XCTUnwrap(String(data: try XCTUnwrap(transport.requests.first?.httpBody), encoding: .utf8))
        XCTAssertTrue(body.contains("name=\"code\"\r\n\r\nwx-code\r\n"))
        XCTAssertTrue(body.contains("name=\"deviceName\"\r\n\r\niPhone Air\r\n"))
        XCTAssertTrue(body.contains("name=\"systemVersion\"\r\n\r\n26.1\r\n"))
    }

    func testWithoutFieldsTheFormIsUnchanged() async throws {
        let transport = DeviceFieldsTransport(#"{"code":200}"#)
        _ = try? await WeChatAppAuthService(configuration: api, transport: transport).exchange(code: "wx-code")
        let body = try XCTUnwrap(String(data: try XCTUnwrap(transport.requests.first?.httpBody), encoding: .utf8))
        XCTAssertFalse(body.contains("deviceName"))
    }

    // MARK: Sign-in allowlists (Apple, phone, WeChat): with the fields, without them, an unknown extra refused

    private let device = ["deviceName": "iPhone 17", "systemVersion": "27.0"]

    func testAppleFormAdmitsTheDeviceFields() throws {
        let url = api.url(for: .apple)
        let boundary = UUID().uuidString
        let base = ["identityToken": "header.payload.signature"]
        func body(_ fields: [String: String]) throws -> Data {
            try XCTUnwrap(try AuthRequestBuilder.makeFormRequest(url: url, fields: fields, token: nil, boundary: boundary).httpBody)
        }
        XCTAssertNotNil(AuthChannelService.appleLoginFormFields(try body(base), url: url, boundary: boundary))
        XCTAssertNotNil(AuthChannelService.appleLoginFormFields(try body(base.merging(device) { a, _ in a }), url: url, boundary: boundary))
        XCTAssertNil(AuthChannelService.appleLoginFormFields(try body(base.merging(device) { a, _ in a }.merging(["role": "merchant"]) { a, _ in a }), url: url, boundary: boundary))
        XCTAssertNil(AuthChannelService.appleLoginFormFields(try body(base.merging(["deviceName": "Bob's iPhone"]) { a, _ in a }), url: url, boundary: boundary))
    }

    func testPhoneFormAdmitsTheDeviceFields() throws {
        let url = api.url(for: .phone)
        let base = ["phone": "13800000000", "code": "123456"]
        func request(_ fields: [String: String]) throws -> URLRequest {
            try AuthRequestBuilder.makeFormRequest(url: url, fields: fields, token: nil, boundary: "b-3")
        }
        XCTAssertTrue(CNAccountSessionService.accepts(try request(base), configuration: api))
        XCTAssertTrue(CNAccountSessionService.accepts(try request(base.merging(device) { a, _ in a }), configuration: api))
        XCTAssertFalse(CNAccountSessionService.accepts(try request(base.merging(device) { a, _ in a }.merging(["role": "merchant"]) { a, _ in a }), configuration: api))
    }

    func testWeChatFormAdmitsTheDeviceFields() throws {
        let url = api.url(for: .wechatApp)
        let boundary = UUID().uuidString
        let base = ["code": "wx-code"]
        func body(_ fields: [String: String]) throws -> Data {
            try XCTUnwrap(try AuthRequestBuilder.makeFormRequest(url: url, fields: fields, token: nil, boundary: boundary).httpBody)
        }
        XCTAssertTrue(WeChatAppLoginForm.accepts(try body(base), url: url, boundary: boundary))
        XCTAssertTrue(WeChatAppLoginForm.accepts(try body(base.merging(device) { a, _ in a }), url: url, boundary: boundary))
        XCTAssertFalse(WeChatAppLoginForm.accepts(try body(base.merging(device) { a, _ in a }.merging(["role": "merchant"]) { a, _ in a }), url: url, boundary: boundary))
        XCTAssertFalse(WeChatAppLoginForm.accepts(try body(base.merging(["systemVersion": "27.0"]) { a, _ in a }), url: url, boundary: boundary))
    }
}

private final class DeviceFieldsTransport: HTTPTransport, @unchecked Sendable {
    private let answer: String
    private(set) var requests: [URLRequest] = []
    init(_ answer: String) { self.answer = answer }
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        return (Data(answer.utf8), 200)
    }
}
