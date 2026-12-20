import Foundation
#if canImport(QuestifyCore)
import QuestifyCore
#endif

#if DEBUG
/// DEBUG-only end-to-end override. `--e2e-test-host <url>` admits exactly one TEST host and
/// nothing else; Release builds compile none of this. The shipped reviewed composition is
/// reused unchanged, and only the outgoing production host is rewritten to the TEST host,
/// after every reviewed route guard has run. The session realm is separate from production.
enum E2ETestHostOverride {
    static let testHost = "https://8120-agqyfqxs5vwolymtoibzq3fhde.instabox.tech"
    static let realm = "cn-e2e-test"

    /// True when this DEBUG process was launched against the TEST host. Requests still name the production base URL
    /// and are rewritten in `E2ETestHostTransport`, so host-based switches use this to judge the real target.
    static var active: Bool { !hostedByXCTest && usesTestHost(arguments: ProcessInfo.processInfo.arguments) }

    /// QA-202: XCTest hosts the DEBUG app with no launch arguments, so the QA-001 TEST default would swap the
    /// shipped composition and the production gates under every unit test. Hosted unit tests keep the shipped
    /// composition; XCUITest / Maestro app processes carry no XCTest configuration and still use TEST.
    static var hostedByXCTest: Bool { ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil }

    /// QA 2026-12-19 (QA-001): a DEBUG build talks to TEST by default, so tapping the icon, a Maestro relaunch
    /// without arguments or a cold-start deep link can never reach production. Production from DEBUG needs the
    /// explicit `--debug-use-production` argument. `--e2e-test-host` with a different host still selects nothing.
    static func usesTestHost(arguments: [String]) -> Bool {
        if arguments.contains("--debug-use-production") { return false }
        if let i = arguments.firstIndex(of: "--e2e-test-host") {
            return arguments.indices.contains(i + 1) && arguments[i + 1] == testHost
        }
        return true
    }

    @MainActor static func selected(arguments: [String] = ProcessInfo.processInfo.arguments) -> AppCompositionRoot? {
        guard !hostedByXCTest, usesTestHost(arguments: arguments) else { return nil }
        let build = RegionalLaunchConfiguration.BuildMetadata(
            market: RegionalMarket.china.rawValue,
            baseURL: ReviewedMarketLaunch.chinaProductionBaseURL,
            bundleIdentifier: Bundle.main.bundleIdentifier,
            realm: realm
        )
        let transport: () -> any HTTPTransport = { E2ETestHostTransport(underlying: URLSessionTransport()) }
        return RegionalLaunchConfiguration.shippedComposition(build: build, makeTransport: transport)
    }
}

struct E2ETestHostTransport: HTTPTransport {
    let underlying: any HTTPTransport

    func send(_ request: URLRequest) async throws -> (Data, Int) {
        // QA-210: --e2e-force-offline simulates offline for the transport too, not only the banner.
        if ProcessInfo.processInfo.arguments.contains("--e2e-force-offline") { throw URLError(.notConnectedToInternet) }
        var outgoing = request
        if let url = request.url?.absoluteString, url.hasPrefix(ReviewedMarketLaunch.chinaProductionBaseURL) {
            let rest = url.dropFirst(ReviewedMarketLaunch.chinaProductionBaseURL.count)
            outgoing.url = URL(string: E2ETestHostOverride.testHost + "/" + rest)
        } else if request.url?.host?.lowercased() == "www.chengyinhub.com" {
            throw APIError.notConfigured
        }
        let started = Date()
        do {
            let (data, status) = try await underlying.send(outgoing)
            NSLog("[E2E] %@ %@ -> %d %.0fms", outgoing.httpMethod ?? "GET", outgoing.url?.path ?? "",
                  status, Date().timeIntervalSince(started) * 1000)
            return (data, status)
        } catch {
            NSLog("[E2E] %@ %@ -> error %@", outgoing.httpMethod ?? "GET", outgoing.url?.path ?? "",
                  LogFieldRedaction.redacted("\(error)"))
            throw error
        }
    }
}
#endif
