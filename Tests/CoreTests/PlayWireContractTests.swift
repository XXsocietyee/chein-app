import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

@MainActor final class PlayWireContractTests: XCTestCase {
    func testClientContextUsesOnlyDisplayPreferencesAndDropsPrivateLocaleExtensions() throws {
        let zone = try XCTUnwrap(TimeZone(identifier: "Asia/Shanghai"))
        let context = ClientContext(locale: Locale(identifier: "en-GB-u-cu-eur-x-private"), timeZone: zone)
        let fields = context.headers
        XCTAssertEqual(fields["Accept-Language"], "en-GB")
        XCTAssertEqual(fields["X-Client-Type"], PlayClientCapabilities.platform)
        XCTAssertEqual(fields["X-Currency"], "EUR")
        XCTAssertEqual(fields["X-Calendar"], "gregorian")
        XCTAssertEqual(fields["X-First-Weekday"], "2")
        XCTAssertEqual(fields["X-Use-24-Hour"], "true")
        XCTAssertEqual(fields["X-Time-Zone"], zone.identifier)
        XCTAssertTrue(Set(fields.keys).isSubset(of: ["Accept-Language", "X-Client-Type", "X-Client-Version",
                                                    "X-Time-Zone", "X-Currency", "X-Calendar", "X-First-Weekday", "X-Use-24-Hour"]))
        var calendar = Calendar(identifier: .buddhist)
        calendar.firstWeekday = 7
        let other = ClientContext(locale: Locale(identifier: "en_US"), timeZone: zone, calendar: calendar)
        XCTAssertEqual(other.headers["X-Calendar"], "buddhist")
        XCTAssertEqual(other.headers["X-First-Weekday"], "7")
        XCTAssertEqual(other.headers["X-Use-24-Hour"], "false")
    }

    func testClientContextOnlyOnOptedInThemeReads() async throws {
        let context = ClientContext(locale: Locale(identifier: "zh_CN"))
        let wire = PlayRecoveryRecordingTransport()
        let base = try XCTUnwrap(URL(string: "https://example.test/native"))
        let production = try XCTUnwrap(URL(string: ReviewedMarketLaunch.chinaProductionBaseURL))
        @MainActor func check(_ path: String, host: URL, declare: Bool = true, enabled: Bool = true,
                              post: Bool = false, expected: Bool) async throws {
            let config = try APIConfiguration(baseURL: host)
            let service = PlayExperienceService(configuration: config, transport: wire,
                enabled: declare ? [.reads, .capabilityDeclaration] : [.reads], clientContext: enabled ? context : nil)
            let endpoint = host.appendingPathComponent(path)
            wire.responses[endpoint.path] = .reply(Data(), 401)
            let count = wire.requests.count
            do {
                _ = try await service.request(path, postWithoutBody: post, capability: .reads, token: "synthetic-token")
                XCTFail("Expected the recorded refusal")
            } catch PlayExperienceError.unauthorized {}
            XCTAssertEqual(wire.requests.count, count + 1)
            let request = try XCTUnwrap(wire.requests.last)
            XCTAssertEqual(request.url, endpoint)
            XCTAssertEqual(request.httpMethod, post ? "POST" : "GET")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "synthetic-token")
            for (field, value) in context.headers {
                XCTAssertEqual(request.value(forHTTPHeaderField: field), expected ? value : nil, field)
            }
        }
        for path in ["api/play/nodes", "api/play/content-manifest"] {
            try await check(path, host: base, expected: true)
            try await check(path, host: base, declare: false, expected: false)
            try await check(path, host: base, enabled: false, expected: false)
            try await check(path, host: base, post: true, expected: false)
            try await check(path, host: production, expected: false)
        }
        try await check("api/play/route-state", host: base, expected: false)
    }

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
