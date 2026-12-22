import Foundation
#if canImport(QuestifyCore)
import QuestifyCore
#endif

#if DEBUG
/// DEBUG-only end-to-end override. `--e2e-test-host <url>` admits the default TEST host or another port of that same
/// TEST machine; any other value stops the app. Release builds compile none of this. The shipped reviewed composition is
/// reused unchanged, and only the outgoing production host is rewritten to the TEST host,
/// after every reviewed route guard has run. The session realm is separate from production.
enum E2ETestHostOverride {
    static let testHost = "https://8120-agqyfqxs5vwolymtoibzq3fhde.instabox.tech"
    static let realm = "cn-e2e-test"
    private static let defaultPort = "8120"

    /// The TEST server of this launch: the default one, or the same machine on another port
    /// (`https://<4 digits>-<same name>`). nil = any other value, or no value after the argument.
    static func admittedHost(arguments: [String]) -> String? {
        guard let i = arguments.firstIndex(of: "--e2e-test-host") else { return testHost }
        guard arguments.indices.contains(i + 1) else { return nil }
        let value = arguments[i + 1]
        let port = String(value.dropFirst("https://".count).prefix(defaultPort.count))
        guard port.utf8.count == defaultPort.utf8.count, port.utf8.allSatisfy({ (0x30...0x39).contains($0) }),
              value == testHost.replacingOccurrences(of: "https://\(defaultPort)-", with: "https://\(port)-")
        else { return nil }
        return value
    }

    /// Why this launch must stop, or nil. An unknown TEST address never falls back to the build's own server.
    static func refusal(arguments: [String]) -> String? {
        guard !arguments.contains("--debug-use-production"), admittedHost(arguments: arguments) == nil else { return nil }
        return "--e2e-test-host is not a known TEST address. Copy it from the QA brief. No request was sent."
    }

    /// Each TEST server has its own accounts, so each keeps its own saved login: one server's 401 must not remove
    /// the other's session. The default server keeps the original realm.
    static func storageRealm(host: String) -> String {
        host == testHost ? realm : "\(realm)-\(host.dropFirst("https://".count).prefix(defaultPort.count))"
    }

    /// True when this DEBUG process was launched against the TEST host. Requests still name the production base URL
    /// and are rewritten in `E2ETestHostTransport`, so host-based switches use this to judge the real target.
    static var active: Bool { !hostedByXCTest && usesTestHost(arguments: ProcessInfo.processInfo.arguments) }

    /// QA-202: XCTest hosts the DEBUG app with no launch arguments, so the QA-001 TEST default would swap the
    /// shipped composition and the production gates under every unit test. Hosted unit tests keep the shipped
    /// composition; XCUITest / Maestro app processes carry no XCTest configuration and still use TEST.
    static var hostedByXCTest: Bool { ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil }

    /// QA 2026-12-19 (QA-001): a DEBUG build talks to TEST by default, so tapping the icon, a Maestro relaunch
    /// without arguments or a cold-start deep link can never reach production. Production from DEBUG needs the
    /// explicit `--debug-use-production` argument. An unknown `--e2e-test-host` stops the app (`refusal`).
    static func usesTestHost(arguments: [String]) -> Bool {
        if arguments.contains("--debug-use-production") { return false }
        return admittedHost(arguments: arguments) != nil
    }

    @MainActor static func selected(arguments: [String] = ProcessInfo.processInfo.arguments) -> AppCompositionRoot? {
        guard !hostedByXCTest else { return nil }
        if let reason = refusal(arguments: arguments) { fatalError(reason) }
        guard usesTestHost(arguments: arguments), let host = admittedHost(arguments: arguments) else { return nil }
        let build = RegionalLaunchConfiguration.BuildMetadata(
            market: RegionalMarket.china.rawValue,
            baseURL: ReviewedMarketLaunch.chinaProductionBaseURL,
            bundleIdentifier: Bundle.main.bundleIdentifier,
            realm: storageRealm(host: host)
        )
        let transport: () -> any HTTPTransport = { E2ETestHostTransport(underlying: URLSessionTransport(), host: host) }
        return RegionalLaunchConfiguration.shippedComposition(build: build, makeTransport: transport)
    }
}

struct E2ETestHostTransport: HTTPTransport {
    let underlying: any HTTPTransport
    let host: String

    func send(_ request: URLRequest) async throws -> (Data, Int) {
        // QA-210: --e2e-force-offline simulates offline for the transport too, not only the banner.
        if ProcessInfo.processInfo.arguments.contains("--e2e-force-offline") { throw URLError(.notConnectedToInternet) }
        var outgoing = request
        if let url = request.url?.absoluteString, url.hasPrefix(ReviewedMarketLaunch.chinaProductionBaseURL) {
            let rest = url.dropFirst(ReviewedMarketLaunch.chinaProductionBaseURL.count)
            outgoing.url = URL(string: host + "/" + rest)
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
