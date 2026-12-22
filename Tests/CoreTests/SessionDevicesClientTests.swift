import XCTest
@testable import QuestifyCore

/// st-devices: `/api/session/devices/*` request shapes and answers (backend draft contract in BRIEF-3).
final class SessionDevicesClientTests: XCTestCase {
    private let base = URL(string: "https://fixture.example")!

    func testListAndRevokeOthersArePostsWithoutBody() throws {
        for request in [try SessionDevicesContract.listRequest(baseURL: base, token: "tok"),
                        try SessionDevicesContract.revokeOthersRequest(baseURL: base, token: "tok")] {
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertNil(request.httpBody)
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "tok")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Accept"), "application/json")
        }
        XCTAssertEqual(try SessionDevicesContract.listRequest(baseURL: base, token: "tok").url?.path, "/api/session/devices/list")
        XCTAssertEqual(try SessionDevicesContract.revokeOthersRequest(baseURL: base, token: "tok").url?.path, "/api/session/devices/revoke-others")
    }

    func testRevokeSendsOnlyTheDeviceID() throws {
        let request = try SessionDevicesContract.revokeRequest(baseURL: base, token: "tok", deviceID: "d-15")
        XCTAssertEqual(request.url?.path, "/api/session/devices/revoke")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(String(data: try XCTUnwrap(request.httpBody), encoding: .utf8), #"{"deviceId":"d-15"}"#)
        XCTAssertThrowsError(try SessionDevicesContract.revokeRequest(baseURL: base, token: "tok", deviceID: ""))
        XCTAssertThrowsError(try SessionDevicesContract.revokeRequest(baseURL: base, token: "tok", deviceID: "a\"b"))
        XCTAssertThrowsError(try SessionDevicesContract.listRequest(baseURL: URL(string: "http://fixture.example")!, token: "tok"))
        XCTAssertThrowsError(try SessionDevicesContract.listRequest(baseURL: base, token: " tok"))
    }

    func testListPutsThisPhoneFirstAndKeepsNullsAsNil() throws {
        let body = #"{"code":200,"data":{"devices":[{"deviceId":"mp-1","deviceName":null,"clientType":"MINI_PROGRAM","system":null,"signedInAt":null,"lastActiveAt":"2026-12-21T12:00:00Z","current":false},{"deviceId":"d-this","deviceName":"iPhone 17","clientType":"APP","system":"iOS 27.0","signedInAt":"2026-12-02 09:00:00","lastActiveAt":1766404800000,"current":true},{"deviceId":"x","clientType":"WATCH","lastActiveAt":null,"current":false},{"deviceName":"no id"}]}}"#
        let devices = try SessionDevicesContract.parseList(status: 200, body: Data(body.utf8)).get()
        XCTAssertEqual(devices.map(\.deviceID), ["d-this", "mp-1", "x"])
        XCTAssertEqual(devices[0].deviceName, "iPhone 17")
        XCTAssertNotNil(devices[0].signedInAt)
        XCTAssertNotNil(devices[0].lastActiveAt)
        XCTAssertNil(devices[1].deviceName)
        XCTAssertNil(devices[1].system)
        XCTAssertEqual(devices[1].clientType, .miniProgram)
        XCTAssertEqual(devices[2].clientType, .unknown, "an unknown clientType is UNKNOWN, never dropped")
        XCTAssertNil(devices[2].lastActiveAt)
    }

    func testListAcceptsTopLevelDevices() throws {
        let body = #"{"devices":[{"deviceId":"a","clientType":"APP","current":true}]}"#
        XCTAssertEqual(try SessionDevicesContract.parseList(status: 200, body: Data(body.utf8)).get().count, 1)
    }

    func testRevokedCount() throws {
        XCTAssertEqual(try SessionDevicesContract.parseRevoked(status: 200, body: Data(#"{"code":200,"data":{"revoked":1}}"#.utf8)).get(), 1)
        XCTAssertEqual(try SessionDevicesContract.parseRevoked(status: 200, body: Data(#"{"revoked":4}"#.utf8)).get(), 4)
        XCTAssertEqual(SessionDevicesContract.parseRevoked(status: 200, body: Data(#"{"code":200}"#.utf8)), .failure(.rejected))
    }

    func testErrorsMapToTheBriefsBehaviour() {
        func list(_ status: Int, _ body: String) -> SessionDevicesFailure? {
            if case .failure(let failure) = SessionDevicesContract.parseList(status: status, body: Data(body.utf8)) { return failure }
            return nil
        }
        XCTAssertEqual(list(200, #"{"code":500,"errorCode":"SESSION_DEVICE_NOT_FOUND"}"#), .notFound)
        XCTAssertEqual(list(200, #"{"code":500,"errorCode":"SESSION_DEVICE_IS_CURRENT"}"#), .isCurrent)
        XCTAssertEqual(list(429, #"{"code":429,"errorCode":"SESSION_DEVICES_RATE_LIMITED"}"#), .rateLimited)
        XCTAssertEqual(list(429, ""), .rateLimited)
        XCTAssertEqual(list(200, #"{"code":429}"#), .rateLimited)
        XCTAssertEqual(list(401, ""), .signedOut)
        XCTAssertEqual(list(404, ""), .unavailable, "an older server without the route hides the feature")
        XCTAssertEqual(list(409, #"{"code":409}"#), .unavailable)
        XCTAssertEqual(list(502, ""), .network)
        XCTAssertEqual(list(200, "not json"), .rejected)
        XCTAssertEqual(SessionDevicesContract.failure(for: APIError.notConfigured), .unavailable, "the route gate's refusal is not an error")
        XCTAssertEqual(SessionDevicesContract.failure(for: APIError.unauthorized), .signedOut)
        XCTAssertEqual(SessionDevicesContract.failure(for: URLError(.notConnectedToInternet)), .network)
    }

    func testNoLocationIsRead() throws {
        let body = #"{"devices":[{"deviceId":"a","clientType":"APP","current":true,"city":"上海","ip":"1.2.3.4"}]}"#
        let device = try XCTUnwrap(try SessionDevicesContract.parseList(status: 200, body: Data(body.utf8)).get().first)
        XCTAssertFalse(String(describing: device).contains("上海"))
        XCTAssertFalse(String(describing: device).contains("1.2.3.4"))
    }
}
