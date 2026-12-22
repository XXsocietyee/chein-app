import Foundation

public enum APIError: Error, Equatable {
    case notConfigured, invalidConfiguration, invalidRequest, malformedResponse
    case unauthorized, httpStatus(Int), businessCode(Int)
}

/// No production default: callers must explicitly supply an approved endpoint.
public struct APIConfiguration: Sendable {
    public let baseURL: URL
    public init(baseURL: URL) throws {
        guard let parts = URLComponents(url: baseURL, resolvingAgainstBaseURL: false),
              parts.scheme == "https", let host = parts.host, !host.isEmpty,
              !host.lowercased().hasSuffix(".invalid"), host.lowercased() != "invalid",
              parts.user == nil, parts.password == nil,
              parts.query == nil, parts.fragment == nil,
              !parts.path.split(separator: "/").contains("..") else {
            throw APIError.invalidConfiguration
        }
        self.baseURL = baseURL
    }
    public func url(for endpoint: AuthEndpoint) -> URL {
        baseURL.appendingPathComponent(endpoint.rawValue)
    }
}

public enum AuthEndpoint: String {
    case password = "api/login"
    case wechatApp = "api/login/wechat/app"
    case apple = "api/login/apple"
    /// Backend feature/apple-auth-nonce-revoke: one-time rawNonce for Sign in with Apple. Older backends 404 it.
    case appleNonce = "api/login/apple/nonce"
    case smsSend = "api/sms/send"
    case phone = "api/login/phone"
    case userInfo = "api/userInfo"
    case logout = "api/logout"
    // No refresh or Google/Facebook route is invented without a verified server contract.
}

/// W0 display preferences only. No device, account, session or attribution identifiers.
// Unused today (created nowhere, so nothing is sent): the App Store privacy answers must change before anyone sends it.
public struct ClientContext: Sendable, Equatable {
    public let headers: [String: String]

    public init(locale: Locale = .current, timeZone: TimeZone = .current, calendar: Calendar? = nil) {
        let calendar = calendar ?? locale.calendar
        let use24Hour = locale.hourCycle == .zeroToTwentyThree || locale.hourCycle == .oneToTwentyFour
        var values = [
            "X-Client-Type": PlayClientCapabilities.platform,
            "X-Time-Zone": timeZone.identifier,
            "X-Calendar": String(describing: calendar.identifier),
            "X-First-Weekday": String(calendar.firstWeekday), // Foundation: Sunday = 1
            "X-Use-24-Hour": use24Hour ? "true" : "false"
        ]
        // Keep one language tag. Drop locale extensions, variants and private-use subtags.
        let tag = locale.identifier(.bcp47)
        if let range = tag.range(of: #"^[a-z]{2,3}(?:-[A-Z][a-z]{3})?(?:-[A-Z]{2}|-[0-9]{3})?(?=-|$)"#, options: .regularExpression) {
            values["Accept-Language"] = String(tag[range])
        }
        if let currency = locale.currency?.identifier, currency.range(of: #"^[A-Z]{3}$"#, options: .regularExpression) != nil {
            values["X-Currency"] = currency
        }
        if let version = PlayClientCapabilities.bundleVersion,
           version.range(of: #"^[0-9A-Za-z._-]{1,32}$"#, options: .regularExpression) != nil {
            values["X-Client-Version"] = version
        }
        headers = values
    }
}
