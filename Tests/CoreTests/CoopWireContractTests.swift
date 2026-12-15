import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import XCTest
@testable import QuestifyCore

/// Capture final requests, including the method inherited from AuthRequestBuilder.
private final class CoopWireRecorder: HTTPTransport {
    var requests: [URLRequest] = []

    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        let data: String
        switch request.url?.path {
        case "/api/merchant/access/me":
            data = #"{"active":true,"merchant":{"id":31,"name":"Fixture"},"roleCode":"MERCHANT_OWNER","permissions":["merchant:project:manage"]}"#
        case "/api/registration/merchant/info": data = #"{"id":41}"#
        case "/api/merchant/city-node/list": data = #"{"nodes":[],"applications":[]}"#
        case "/api/roam/presence": data = "null"
        default: data = "[]"
        }
        return (Data("{\"code\":200,\"data\":\(data)}".utf8), 200)
    }

    func assertLastPOST(_ path: String, query: String? = nil) throws -> URLRequest {
        let request = try XCTUnwrap(requests.last)
        XCTAssertEqual(request.url?.path, path)
        XCTAssertEqual(request.url?.query, query)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "fixture-token")
        return request
    }
}

@MainActor final class CoopWireContractTests: XCTestCase {
    private func configuration() throws -> APIConfiguration {
        try APIConfiguration(baseURL: XCTUnwrap(URL(string: "https://wire.example.test/")))
    }

    private func assertForm(_ request: URLRequest, _ fields: [String: String]) throws {
        XCTAssertTrue(request.value(forHTTPHeaderField: "Content-Type")?.hasPrefix("multipart/form-data; boundary=") == true)
        let body = String(decoding: try XCTUnwrap(request.httpBody), as: UTF8.self)
        XCTAssertEqual(body.components(separatedBy: "Content-Disposition:").count - 1, fields.count)
        for (key, value) in fields {
            XCTAssertTrue(body.contains("name=\"\(key)\"\r\n\r\n\(value)\r\n"), key)
        }
    }

    func testCooperationDirectoriesAndApplicationsUsePOST() async throws {
        let wire = CoopWireRecorder()
        let api = CoopFlowService(configuration: try configuration(), transport: wire)
        let session = try CoopFlowSession(accountID: 7, epoch: 1, token: "fixture-token")

        _ = try await api.read(.clubs(name: "Studio"), session: session)
        let clubs = try wire.assertLastPOST("/api/merchant/clubs")
        XCTAssertEqual(clubs.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(try JSONDecoder().decode([String: String].self, from: XCTUnwrap(clubs.httpBody)), ["name": "Studio"])

        _ = try await api.read(.chapterApplicationsMine, session: session)
        let mine = try wire.assertLastPOST("/api/merchant/chapter-application/mine")
        XCTAssertEqual(try JSONDecoder().decode([String: String].self, from: XCTUnwrap(mine.httpBody)), [:])

        _ = try await api.read(.nearby(longitude: 121.4, latitude: 31.2), session: session)
        let nearby = try wire.assertLastPOST("/api/merchant/nearby")
        XCTAssertFalse(nearby.httpShouldHandleCookies)
        try assertForm(nearby, ["longitude": "121.4", "latitude": "31.2", "radius": "5000", "limit": "30"])
        XCTAssertEqual(wire.requests.count, 3)
    }

    func testMerchantReadsKeepQueryJSONAndEmptyPOSTDistinct() async throws {
        let wire = CoopWireRecorder()
        let session = try MerchantContentSession(accountID: 7, epoch: 1, storageScope: "fixture", token: "fixture-token")
        let api = MerchantContentService(configuration: try configuration(), transport: wire, currentSession: { session })

        _ = try await api.load(.registration(id: 41))
        let info = try wire.assertLastPOST("/api/registration/merchant/info", query: "id=41")
        XCTAssertNil(info.httpBody)

        _ = try await api.load(.upcoming(topicID: 33))
        let upcoming = try wire.assertLastPOST("/api/merchant/upcoming-runs")
        XCTAssertEqual(upcoming.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(try JSONDecoder().decode([String: Int].self, from: XCTUnwrap(upcoming.httpBody)), ["topicId": 33])

        _ = try await api.load(.city)
        let city = try wire.assertLastPOST("/api/merchant/city-node/list")
        XCTAssertNil(city.httpBody)
        XCTAssertEqual(wire.requests.filter { $0.url?.path == "/api/merchant/access/me" }.count, 3)
    }

    func testPresenceRequiresExplicitApprovalAndPostsForm() async throws {
        let wire = CoopWireRecorder()
        let config = try configuration()
        let endpoints = try OperationEndpointApproval(baseURL: config.baseURL, namespace: "standalone",
            accountID: 7, paths: RoamLiveApproval.requiredPaths.union(["api/roam/presence"]))
        let fix = try RoamDeviceFix(coordinate: XCTUnwrap(RoamCoordinate(latitude: 31.2, longitude: 121.4)),
                                    accuracyMeters: 10, measuredAt: Date(), datum: .gcj02)
        let cases: [(market: String, location: Bool, presence: Bool, approved: Bool)] = [
            ("us", true, true, false),
            ("cn", false, true, false),
            ("cn", true, false, false),
            ("cn", true, true, true)
        ]
        for (market, location, presence, approved) in cases {
            let scope = try RoamHistoryScope(market: market, deployment: config.baseURL, accountID: 7)
            let session = try RoamExperienceSession(scope: scope, epoch: 1, token: "fixture-token")
            let approval = RoamLiveApproval(endpoints: endpoints, foregroundLocation: location, presence: presence)
            let api = RoamLiveService(api: config, approval: approval, transport: wire, currentSession: { session })
            do {
                try await api.presence(sessionID: 41, fix: fix, explorationPercent: 42)
                XCTAssertTrue(approved)
            } catch RoamLiveFailure.unavailable {
                XCTAssertFalse(approved)
            }
            XCTAssertEqual(wire.requests.count, approved ? 1 : 0)
        }
        let request = try wire.assertLastPOST("/api/roam/presence")
        try assertForm(request, ["lat": "31.2", "lng": "121.4", "sessionId": "41", "explorePct": "42"])
    }
}
