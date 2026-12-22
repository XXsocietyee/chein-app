#if DEBUG
import CheinDesign
import Foundation

// DEBUG only. The whole file compiles out of Release (the package builds without `DEBUG` there), so no fixture code,
// launch-argument name or file name reaches a Release product. Release proof: handoff/fixtures/README.md.

/// Who the tester plays in the fixture world (`--fixture-role`). Clubs show this role's view (member list only,
/// leader tools, director office, merchant console); other domains pick their role block from each fixture file.
public enum CheinFixtureRole: String, CaseIterable, Sendable {
    case member, leader, director, merchant
}

/// One fixture file per domain under `handoff/fixtures/fixture-<domain>-1224.json` (bundled in Debug only).
public enum CheinFixtureDomain: String, CaseIterable, Sendable {
    case clubs, events, orders, merchant, social, passport, roam, notifications

    /// The bundle resource name (no extension).
    public var fileName: String { "fixture-\(rawValue)-1224" }
}

/// The fixture world for every non-game domain: launch arguments, the per-domain JSON files and the role merge.
///
/// `--fixture-world` turns it on (the gameplay fixture rides on the same argument, see `L19FixtureWorld`).
/// `--fixture-role member|leader|director|merchant` picks the viewer (default `member`).
/// `--fixture-domains clubs,orders` limits which domains are swapped (default: all); the rest stay live.
public enum CheinFixtureWorld {
    public static let worldArgument = "--fixture-world"
    public static let roleArgument = "--fixture-role"
    public static let domainsArgument = "--fixture-domains"

    /// Whether `arguments` ask for the fixture world.
    public static func requested(_ arguments: [String] = ProcessInfo.processInfo.arguments) -> Bool {
        arguments.contains(worldArgument)
    }

    /// The role from `--fixture-role <value>`; `member` when it is missing or unknown.
    public static func role(_ arguments: [String] = ProcessInfo.processInfo.arguments) -> CheinFixtureRole {
        value(after: roleArgument, in: arguments).flatMap { CheinFixtureRole(rawValue: $0.lowercased()) } ?? .member
    }

    /// The domains from `--fixture-domains a,b`; every domain when it is missing. Unknown names are ignored.
    public static func domains(_ arguments: [String] = ProcessInfo.processInfo.arguments) -> Set<CheinFixtureDomain> {
        guard let raw = value(after: domainsArgument, in: arguments) else { return Set(CheinFixtureDomain.allCases) }
        let picked = raw.split(separator: ",").compactMap {
            CheinFixtureDomain(rawValue: $0.trimmingCharacters(in: .whitespaces).lowercased())
        }
        return Set(picked)
    }

    private static func value(after flag: String, in arguments: [String]) -> String? {
        guard let i = arguments.firstIndex(of: flag), i + 1 < arguments.count else { return nil }
        let next = arguments[i + 1]
        return next.hasPrefix("--") ? nil : next
    }

    /// Finds `domain`'s file in `bundle` (top level or `DebugFixtures/`), decodes it and applies `role`.
    /// Nil when the file is missing or malformed.
    public static func load(_ domain: CheinFixtureDomain, role: CheinFixtureRole, bundle: Bundle = .main) -> CheinFixtureNode? {
        guard let url = bundle.url(forResource: domain.fileName, withExtension: "json")
            ?? bundle.url(forResource: domain.fileName, withExtension: "json", subdirectory: "DebugFixtures"),
            let data = try? Data(contentsOf: url) else { return nil }
        return try? document(json: data, role: role)
    }

    /// Decodes a fixture file and merges `roles.<role>` over its top level (keys in the role block win; the
    /// `roles` key itself is dropped). A file without `roles` is the same for every role.
    public static func document(json: Data, role: CheinFixtureRole) throws -> CheinFixtureNode {
        let root = try CheinFixtureNode(json: json)
        guard case .fields(var fields) = root else { throw CheinFixtureError.notAnObject }
        let block = fields["roles"]?[role.rawValue]
        fields["roles"] = nil
        if case .fields(let overrides)? = block {
            for (key, value) in overrides { fields[key] = value }
        }
        fields["role"] = .text(role.rawValue)
        return .fields(fields)
    }
}

public enum CheinFixtureError: Error, Equatable {
    case notAnObject
    case malformed
}

/// A decoded JSON value with lenient accessors, so lane fixtures map records into their own value types.
public indirect enum CheinFixtureNode: Equatable, Sendable {
    case null
    case boolean(Bool)
    case numeric(Double)
    case text(String)
    case items([CheinFixtureNode])
    case fields([String: CheinFixtureNode])

    public init(json: Data) throws {
        guard let any = try? JSONSerialization.jsonObject(with: json, options: [.fragmentsAllowed]) else {
            throw CheinFixtureError.malformed
        }
        self.init(any: any)
    }

    init(any: Any) {
        switch any {
        case let n as NSNumber:
            // JSONSerialization boxes booleans as NSNumber; tell them apart by their CF type.
            if CFGetTypeID(n) == CFBooleanGetTypeID() { self = .boolean(n.boolValue) } else { self = .numeric(n.doubleValue) }
        case let s as String: self = .text(s)
        case let a as [Any]: self = .items(a.map(CheinFixtureNode.init(any:)))
        case let o as [String: Any]: self = .fields(o.mapValues(CheinFixtureNode.init(any:)))
        default: self = .null
        }
    }

    public subscript(key: String) -> CheinFixtureNode? {
        if case .fields(let o) = self { return o[key] }
        return nil
    }

    /// The object's keys, sorted (empty for non-objects).
    public var keys: [String] {
        if case .fields(let o) = self { return o.keys.sorted() }
        return []
    }

    /// Scalars as text: numbers print without a trailing `.0` when whole.
    public var stringValue: String? {
        switch self {
        case .text(let s): return s
        case .numeric(let d): return d.rounded() == d && abs(d) < 1e15 ? String(Int(d)) : String(d)
        case .boolean(let b): return b ? "true" : "false"
        default: return nil
        }
    }

    public var intValue: Int? {
        switch self {
        case .numeric(let d): return Int(d)
        case .text(let s): return Int(s)
        case .boolean(let b): return b ? 1 : 0
        default: return nil
        }
    }

    public var doubleValue: Double? {
        switch self {
        case .numeric(let d): return d
        case .text(let s): return Double(s)
        default: return nil
        }
    }

    public var boolValue: Bool? {
        switch self {
        case .boolean(let b): return b
        case .numeric(let d): return d != 0
        case .text(let s): return s == "true" || s == "1"
        default: return nil
        }
    }

    public var arrayValue: [CheinFixtureNode] {
        if case .items(let a) = self { return a }
        return []
    }

    /// `"text"` (same text for both languages) or `{"zh": …, "en": …}`.
    public var copyValue: CheinCopy? {
        switch self {
        case .text(let s): return CheinCopy(zh: s, en: s)
        case .fields(let o):
            let zh = o["zh"]?.stringValue ?? o["en"]?.stringValue ?? ""
            return CheinCopy(zh: zh, en: o["en"]?.stringValue ?? zh)
        default: return nil
        }
    }

    // Keyed shorthands for lane mappers: missing keys give the default.
    public func str(_ key: String, _ fallback: String = "") -> String { self[key]?.stringValue ?? fallback }
    public func optStr(_ key: String) -> String? { self[key]?.stringValue }
    public func int(_ key: String, _ fallback: Int = 0) -> Int { self[key]?.intValue ?? fallback }
    public func optInt(_ key: String) -> Int? { self[key]?.intValue }
    public func double(_ key: String, _ fallback: Double = 0) -> Double { self[key]?.doubleValue ?? fallback }
    public func bool(_ key: String, _ fallback: Bool = false) -> Bool { self[key]?.boolValue ?? fallback }
    public func list(_ key: String) -> [CheinFixtureNode] { self[key]?.arrayValue ?? [] }
    public func strings(_ key: String) -> [String] { list(key).compactMap(\.stringValue) }
    public func copy(_ key: String, _ fallback: String = "") -> CheinCopy { self[key]?.copyValue ?? CheinCopy(zh: fallback, en: fallback) }
    public func optCopy(_ key: String) -> CheinCopy? { self[key]?.copyValue }
}

/// What a fixture write answers: the fixture world never talks to a server, so writes succeed locally (or are
/// refused with this message when a fixture marks them so) and change nothing on disk.
public enum CheinFixtureCopy {
    public static let refused = CheinCopy(zh: "测试数据：此操作未提交", en: "Test data: this action wasn't sent")
}

/// The domain providers the app installs under `--fixture-world` (one closure per lane, registered by the app).
@MainActor
public enum CheinFixtureInstall {
    /// Installs every requested domain from `bundle` through `install(domain, document)`. Returns the domains that
    /// loaded. Does nothing (and returns empty) without `--fixture-world`.
    @discardableResult
    public static func run(
        arguments: [String] = ProcessInfo.processInfo.arguments,
        bundle: Bundle = .main,
        install: (CheinFixtureDomain, CheinFixtureNode) -> Void
    ) -> Set<CheinFixtureDomain> {
        guard CheinFixtureWorld.requested(arguments) else { return [] }
        let role = CheinFixtureWorld.role(arguments)
        var loaded: Set<CheinFixtureDomain> = []
        for domain in CheinFixtureDomain.allCases where CheinFixtureWorld.domains(arguments).contains(domain) {
            guard let doc = CheinFixtureWorld.load(domain, role: role, bundle: bundle) else { continue }
            install(domain, doc)
            loaded.insert(domain)
        }
        return loaded
    }
}
#endif
