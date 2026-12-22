// Linux only. On Apple systems `import Foundation` also brings in CoreFoundation, Combine,
// Observation and the URL loading types; Core relies on that in many files. Package.swift imports
// this module implicitly into Core and its tests on Linux (-import-module), which gives the same
// names. The few extra declarations below are what swift-corelibs-foundation lacks; each one
// either does what Apple's does on a system without that feature, or stops the test.
@_exported import Combine
@_exported import CoreFoundation
@_exported import Foundation
#if canImport(FoundationNetworking)
@_exported import FoundationNetworking
#endif
@_exported import Observation

/// Apple bridges NSNumber to CFNumber implicitly. swift-corelibs NSNumber is the same object
/// (`CFNumberGetType(unsafeBitCast(NSNumber(value: 1.5), to: CFNumber.self))` is Float64), it only lacks the implicit cast.
@inline(__always)
public func CFNumberGetType(_ number: NSNumber) -> CFNumberType {
    CFNumberGetType(unsafeBitCast(number, to: CFNumber.self))
}

@inline(__always)
public func CFNumberIsFloatType(_ number: NSNumber) -> Bool {
    CFNumberIsFloatType(unsafeBitCast(number, to: CFNumber.self))
}

/// The value Apple's constant has. corelibs marks the constant unavailable because its
/// URLSession never raises a server-trust challenge (TLS is checked by libcurl), so on Linux
/// the comparison only decides the other challenge kinds, as on Apple.
public let NSURLAuthenticationMethodServerTrust = "NSURLAuthenticationMethodServerTrust"

extension URL {
    /// No sandbox and no security scope on Linux: no lease is taken, as on Apple for a URL that is not security-scoped.
    public func startAccessingSecurityScopedResource() -> Bool { false }
    public func stopAccessingSecurityScopedResource() {}
}

extension FileManager {
    /// Linux has no App Groups, so there is no group container (as on Apple without the entitlement).
    public func containerURL(forSecurityApplicationGroupIdentifier groupIdentifier: String) -> URL? { nil }
}

extension URLError {
    /// On Apple `URLError.Code(rawValue:)` is not optional. corelibs returns nil for a code it does not
    /// know; that case stops the test instead of picking some other code.
    public init(_ code: Code?) {
        guard let code else { preconditionFailure("URLError.Code(rawValue:) has no Linux value for this code") }
        self.init(code)
    }
}

/// The part of LocalizedStringResource Core uses: a key, a table, a locale; looked up in
/// Bundle.main the way `String(localized:)` does (the locale's .lproj first). A missing key
/// returns the key itself, as Apple's does.
public struct LocalizedStringResource: Sendable {
    public let key: String
    public let table: String?
    public let locale: Locale
    public init(_ keyAndValue: String.LocalizationValue, table: String? = nil, locale: Locale = .current) {
        self.key = keyAndValue.key; self.table = table; self.locale = locale
    }
}

extension String {
    public struct LocalizationValue: Sendable, ExpressibleByStringLiteral {
        public let key: String
        public init(stringLiteral value: String) { key = value }
        public init(_ value: String) { key = value }
    }

    public init(localized resource: LocalizedStringResource) {
        let main = Bundle.main
        var bundle = main
        for name in [resource.locale.identifier, resource.locale.language.languageCode?.identifier].compactMap({ $0 }) {
            if let path = main.path(forResource: name, ofType: "lproj"), let found = Bundle(path: path) { bundle = found; break }
        }
        self = bundle.localizedString(forKey: resource.key, value: resource.key, table: resource.table)
    }
}
