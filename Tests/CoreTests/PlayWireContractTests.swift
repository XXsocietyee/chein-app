import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

@MainActor final class PlayWireContractTests: XCTestCase {
    /// These seven reads were misclassified as writes by the endpoint inventory.
    /// Stop at a synthetic 401 so the test only depends on the outbound wire contract.
    func testPlayReadsSendAuthenticatedBodylessGETsWithoutExpandingEntryRoutes() async throws {
        let base = try XCTUnwrap(URL(string: "https://example.test/native"))
        let wire = PlayRecoveryRecordingTransport()
        let service = PlayExperienceService(configuration: try APIConfiguration(baseURL: base), transport: wire, enabled: [.reads])
        let token = "synthetic-token"

        @MainActor func check(_ path: String, query: String? = nil, _ read: () async throws -> Void) async throws {
            let expected = "/native/api/play/" + path
            wire.responses[expected] = .reply(Data(), 401)
            let before = wire.requests.count
            do {
                try await read()
                XCTFail("Expected an authentication failure for \(path)")
            } catch PlayExperienceError.unauthorized {}
            XCTAssertEqual(wire.requests.count, before + 1, path)
            let request = try XCTUnwrap(wire.requests.last)
            let expectedURL = "https://example.test" + expected + (query.map { "?" + $0 } ?? "")
            XCTAssertEqual(request.url?.absoluteString, expectedURL)
            XCTAssertEqual(request.httpMethod, "GET", path)
            XCTAssertNil(request.httpBody, path)
            XCTAssertNil(request.httpBodyStream, path)
            XCTAssertNil(request.value(forHTTPHeaderField: "Content-Type"), path)
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), token, path)
            XCTAssertEqual(request.value(forHTTPHeaderField: "Accept"), "application/json", path)
            XCTAssertEqual(PlayReadRoute(request: request, baseURL: base) != nil, ["nodes", "route-state"].contains(path), path)
        }

        for (scope, query) in [(PlaySessionScope.activity(41), "activityId=41"), (.topic(71), "topicId=71")] {
            try await check("nodes", query: query) { _ = try await service.nodes(scope: scope, token: token) }
            try await check("route-state", query: query) { _ = try await service.route(scope: scope, token: token) }
            try await check("ending", query: query) { _ = try await service.ending(scope: scope, token: token) }
            try await check("leaderboard", query: query) { _ = try await service.leaderboard(scope: scope, token: token) }
            try await check("run-session", query: query) { _ = try await service.readPaused(scope: scope, token: token) }
        }
        try await check("run-session/list") { _ = try await service.pausedList(token: token) }
        try await check("os/71") { _ = try await service.operatingSystem(topicID: 71, token: token) }
    }
}
