import CryptoKit
import Foundation

/// High-risk write endpoints that must remain fail-closed (blocked by default) across both
/// `CN` and `US` regional builds unless explicitly allowlisted for the active market.
public enum RegionalHighRiskWriteRoute: String, CaseIterable, Comparable, Hashable, Sendable {
    case assetWithdraw = "/api/asset/withdraw"
    case payCreate = "/api/pay/create"
    case npcChatDelete = "/api/npc/chat/delete"
    case topicLike = "/api/topic/like"
    case userSMSSend = "/api/user/sms/send"
    case merchantDecorSave = "/api/merchant/decor/save"

    public static func < (lhs: Self, rhs: Self) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    public static var canonicalPaths: [String] {
        allCases.map(\.rawValue)
    }

    /// Normalizes a route path or URL path component to a leading-slash canonical path.
    public static func normalizePath(_ rawPath: String) -> String {
        let trimmed = rawPath.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        if let components = URLComponents(string: trimmed),
           components.scheme != nil || components.host != nil {
            let urlPath = components.path.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !urlPath.isEmpty else { return "/" }
            return urlPath.hasPrefix("/") ? urlPath : "/" + urlPath
        }
        return trimmed.hasPrefix("/") ? trimmed : "/" + trimmed
    }

    public static func match(_ rawPathOrURL: String) -> Self? {
        let normalized = normalizePath(rawPathOrURL)
        return Self(rawValue: normalized)
    }
}

/// Deterministic release-preflight audit report for regional endpoint allowlist isolation (`CN` vs `US`).
public struct RegionalEndpointAuditReport: Equatable, Sendable {
    public enum RejectionReason: Equatable, Sendable {
        case legacyMiniProgramHostRejected
        case unapprovedOrMissingBaseURL
        case invalidEndpointURL
        case crossMarketEndpointIsolation
        case highRiskWriteBlockedByDefault
        case unallowlistedRoute
    }

    public struct RouteDecision: Equatable, Sendable {
        public let route: String
        public let isHighRiskWrite: Bool
        public let isAllowed: Bool
        public let rejectionReason: RejectionReason?

        public init(
            route: String,
            isHighRiskWrite: Bool,
            isAllowed: Bool,
            rejectionReason: RejectionReason?
        ) {
            self.route = route
            self.isHighRiskWrite = isHighRiskWrite
            self.isAllowed = isAllowed
            self.rejectionReason = rejectionReason
        }
    }

    public enum Violation: Equatable, Sendable {
        case legacyMiniProgramHostDetected(String)
        case unapprovedMarketBaseURL(String)
        case crossMarketBaseURLContamination(String)
        case unapprovedHighRiskWriteEnabled(String)
    }

    /// Business-release blockers. A fail-closed (safely closed) report can still be NOT releasable.
    public enum ReleaseBlocker: String, Equatable, Sendable, CaseIterable {
        case emptyBaseURL
        case missingRealm
        case missingApprovedConfiguration
        case baseURLNotApproved
    }

    public let market: RegionalMarket
    public let evaluatedBaseURL: String?
    public let isBaseURLApproved: Bool
    public let rejectedLegacyMiniProgramURLs: [String]
    public let blockedHighRiskRoutes: [String]
    public let allowlistedHighRiskRoutes: [String]
    public let routeDecisions: [RouteDecision]
    public let violations: [Violation]
    /// Defaults to every blocker (unconfigured) so a hand-built report never reads as release-ready.
    public let releaseBlockers: [ReleaseBlocker]

    public init(
        market: RegionalMarket,
        evaluatedBaseURL: String?,
        isBaseURLApproved: Bool,
        rejectedLegacyMiniProgramURLs: [String],
        blockedHighRiskRoutes: [String],
        allowlistedHighRiskRoutes: [String],
        routeDecisions: [RouteDecision],
        violations: [Violation],
        releaseBlockers: [ReleaseBlocker] = ReleaseBlocker.allCases
    ) {
        self.releaseBlockers = releaseBlockers
        self.market = market
        self.evaluatedBaseURL = evaluatedBaseURL
        self.isBaseURLApproved = isBaseURLApproved
        self.rejectedLegacyMiniProgramURLs = rejectedLegacyMiniProgramURLs
        self.blockedHighRiskRoutes = blockedHighRiskRoutes
        self.allowlistedHighRiskRoutes = allowlistedHighRiskRoutes
        self.routeDecisions = routeDecisions
        self.violations = violations
    }

    /// True when all 6 high-risk write routes remain blocked and no legacy host or cross-market violations exist.
    public var isFailClosedDefaultCompliant: Bool {
        allowlistedHighRiskRoutes.isEmpty &&
            Set(blockedHighRiskRoutes) == Set(RegionalHighRiskWriteRoute.canonicalPaths) &&
            rejectedLegacyMiniProgramURLs.isEmpty &&
            violations.isEmpty
    }

    /// True when no legacy production DB host URLs or policy violations were detected.
    public var passesReleasePreflight: Bool {
        rejectedLegacyMiniProgramURLs.isEmpty && violations.isEmpty
    }

    /// "Safely closed": nothing risky is enabled. Says nothing about business releasability.
    public var isSafelyClosed: Bool { isFailClosedDefaultCompliant }

    /// True only when preflight passes AND deployment is configured (URL, realm, approved config).
    /// Empty/unconfigured deployments are safely closed but NOT releasable.
    public var isBusinessReleasable: Bool {
        passesReleasePreflight && releaseBlockers.isEmpty
    }

    public func decision(for route: RegionalHighRiskWriteRoute) -> RouteDecision? {
        routeDecisions.first { $0.route == route.rawValue }
    }

    public func decision(forPath rawPath: String) -> RouteDecision? {
        let normalized = RegionalHighRiskWriteRoute.normalizePath(rawPath)
        return routeDecisions.first { $0.route == normalized }
    }
}

/// Pure auditor enforcing `CN` vs `US` endpoint allowlist isolation, default fail-closed blocking
/// of high-risk write endpoints, and rejection of the legacy mini-program host (the production DB host,
/// compared by SHA-256 digest via `ForbiddenProductionHost`).
public enum RegionalEndpointAllowlistAudit {
    /// Legacy mini-program IP host that must never be used in any regional configuration or endpoint URL.
    public static let forbiddenLegacyMiniProgramHostSHA256 = ForbiddenProductionHost.productionDatabaseHostSHA256

    /// Canonical list of high-risk write routes audited on every release preflight check.
    public static var requiredHighRiskWriteRoutes: [String] {
        RegionalHighRiskWriteRoute.canonicalPaths
    }

    /// Returns true if the candidate URL string or `URL` targets the legacy mini-program host (digest compare).
    public static func targetsLegacyMiniProgramHost(_ rawURL: String?) -> Bool {
        guard let trimmed = rawURL?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty else {
            return false
        }
        if let components = URLComponents(string: trimmed),
           let host = components.host?.lowercased(),
           ForbiddenProductionHost.matches(host) {
            return true
        }
        return ForbiddenProductionHost.occurs(in: trimmed)
    }

    /// Evaluates whether a single endpoint URL or route is permitted for the active regional market.
    public static func evaluateEndpoint(
        urlOrPath: String,
        market: RegionalMarket,
        baseURL: String?,
        approvedBaseURLs: [RegionalMarket: Set<String>] = [:],
        allowlistedWriteRoutes: [RegionalMarket: Set<String>] = [:]
    ) -> RegionalEndpointAuditReport.RouteDecision {
        let trimmedTarget = urlOrPath.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedPath = RegionalHighRiskWriteRoute.normalizePath(trimmedTarget)
        let isHighRisk = RegionalHighRiskWriteRoute.match(normalizedPath) != nil

        if targetsLegacyMiniProgramHost(trimmedTarget) || targetsLegacyMiniProgramHost(baseURL) {
            return RegionalEndpointAuditReport.RouteDecision(
                route: normalizedPath.isEmpty ? trimmedTarget : normalizedPath,
                isHighRiskWrite: isHighRisk,
                isAllowed: false,
                rejectionReason: .legacyMiniProgramHostRejected
            )
        }

        // If `urlOrPath` is a full URL, verify its scheme and origin match the active market's approved base URL.
        if let targetComponents = URLComponents(string: trimmedTarget),
           targetComponents.scheme != nil || targetComponents.host != nil {
            guard targetComponents.scheme?.lowercased() == "https",
                  let targetHost = targetComponents.host, !targetHost.isEmpty,
                  targetComponents.user == nil, targetComponents.password == nil else {
                return RegionalEndpointAuditReport.RouteDecision(
                    route: normalizedPath,
                    isHighRiskWrite: isHighRisk,
                    isAllowed: false,
                    rejectionReason: .invalidEndpointURL
                )
            }
            let foreignMarket: RegionalMarket = market == .china ? .unitedStates : .china
            if let foreignSet = approvedBaseURLs[foreignMarket],
               foreignSet.contains(where: { trimmedTarget.hasPrefix($0) }) {
                return RegionalEndpointAuditReport.RouteDecision(
                    route: normalizedPath,
                    isHighRiskWrite: isHighRisk,
                    isAllowed: false,
                    rejectionReason: .crossMarketEndpointIsolation
                )
            }
        }

        let trimmedBase = baseURL?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let foreignMarket: RegionalMarket = market == .china ? .unitedStates : .china
        if !trimmedBase.isEmpty,
           approvedBaseURLs[foreignMarket]?.contains(trimmedBase) == true,
           approvedBaseURLs[market]?.contains(trimmedBase) != true {
            return RegionalEndpointAuditReport.RouteDecision(
                route: normalizedPath,
                isHighRiskWrite: isHighRisk,
                isAllowed: false,
                rejectionReason: .crossMarketEndpointIsolation
            )
        }

        let isBaseApproved: Bool
        if !trimmedBase.isEmpty,
           let parsedBase = URL(string: trimmedBase),
           (try? APIConfiguration(baseURL: parsedBase)) != nil,
           approvedBaseURLs[market]?.contains(trimmedBase) == true {
            isBaseApproved = true
        } else {
            isBaseApproved = false
        }

        guard isBaseApproved else {
            return RegionalEndpointAuditReport.RouteDecision(
                route: normalizedPath,
                isHighRiskWrite: isHighRisk,
                isAllowed: false,
                rejectionReason: .unapprovedOrMissingBaseURL
            )
        }

        let marketAllowlist = Set(
            (allowlistedWriteRoutes[market] ?? []).map(RegionalHighRiskWriteRoute.normalizePath)
        )

        if isHighRisk {
            guard marketAllowlist.contains(normalizedPath) else {
                return RegionalEndpointAuditReport.RouteDecision(
                    route: normalizedPath,
                    isHighRiskWrite: true,
                    isAllowed: false,
                    rejectionReason: .highRiskWriteBlockedByDefault
                )
            }
            return RegionalEndpointAuditReport.RouteDecision(
                route: normalizedPath,
                isHighRiskWrite: true,
                isAllowed: true,
                rejectionReason: nil
            )
        }

        guard marketAllowlist.contains(normalizedPath) else {
            return RegionalEndpointAuditReport.RouteDecision(
                route: normalizedPath,
                isHighRiskWrite: false,
                isAllowed: false,
                rejectionReason: .unallowlistedRoute
            )
        }

        return RegionalEndpointAuditReport.RouteDecision(
            route: normalizedPath,
            isHighRiskWrite: false,
            isAllowed: true,
            rejectionReason: nil
        )
    }

    /// Generates a deterministic `RegionalEndpointAuditReport` for release preflight inspection.
    public static func audit(
        market: RegionalMarket,
        baseURL: String? = nil,
        approvedBaseURLs: [RegionalMarket: Set<String>] = [:],
        allowlistedWriteRoutes: [RegionalMarket: Set<String>] = [:],
        signedOffHighRiskRoutes: [RegionalMarket: Set< RegionalHighRiskWriteRoute >]? = nil,
        additionalCandidateURLs: [String] = [],
        realm: String? = nil
    ) -> RegionalEndpointAuditReport {
        let trimmedBase = baseURL?.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedBase = (trimmedBase?.isEmpty == true) ? nil : trimmedBase

        var rejectedLegacyURLs: Set<String> = []
        var violations: [RegionalEndpointAuditReport.Violation] = []

        if let normalizedBase, targetsLegacyMiniProgramHost(normalizedBase) {
            rejectedLegacyURLs.insert(normalizedBase)
            violations.append(.legacyMiniProgramHostDetected(normalizedBase))
        }

        for (_, urls) in approvedBaseURLs {
            for candidate in urls.sorted() where targetsLegacyMiniProgramHost(candidate) {
                if rejectedLegacyURLs.insert(candidate).inserted {
                    violations.append(.legacyMiniProgramHostDetected(candidate))
                }
            }
        }

        for candidate in additionalCandidateURLs where targetsLegacyMiniProgramHost(candidate) {
            let cleaned = candidate.trimmingCharacters(in: .whitespacesAndNewlines)
            if rejectedLegacyURLs.insert(cleaned).inserted {
                violations.append(.legacyMiniProgramHostDetected(cleaned))
            }
        }

        let foreignMarket: RegionalMarket = market == .china ? .unitedStates : .china
        let isBaseApproved: Bool
        if let normalizedBase {
            if targetsLegacyMiniProgramHost(normalizedBase) {
                isBaseApproved = false
            } else if approvedBaseURLs[foreignMarket]?.contains(normalizedBase) == true &&
                        approvedBaseURLs[market]?.contains(normalizedBase) != true {
                isBaseApproved = false
                violations.append(.crossMarketBaseURLContamination(normalizedBase))
            } else if let url = URL(string: normalizedBase),
                      (try? APIConfiguration(baseURL: url)) != nil,
                      approvedBaseURLs[market]?.contains(normalizedBase) == true {
                isBaseApproved = true
            } else {
                isBaseApproved = false
                violations.append(.unapprovedMarketBaseURL(normalizedBase))
            }
        } else {
            isBaseApproved = false
        }

        var decisions: [RegionalEndpointAuditReport.RouteDecision] = []
        var blockedHighRisk: [String] = []
        var allowlistedHighRisk: [String] = []

        for highRiskRoute in RegionalHighRiskWriteRoute.allCases {
            let decision = evaluateEndpoint(
                urlOrPath: highRiskRoute.rawValue,
                market: market,
                baseURL: normalizedBase,
                approvedBaseURLs: approvedBaseURLs,
                allowlistedWriteRoutes: allowlistedWriteRoutes
            )
            decisions.append(decision)
            if decision.isAllowed {
                allowlistedHighRisk.append(highRiskRoute.rawValue)
                if let signedOffHighRiskRoutes,
                   signedOffHighRiskRoutes[market]?.contains(highRiskRoute) != true {
                    violations.append(.unapprovedHighRiskWriteEnabled(highRiskRoute.rawValue))
                }
            } else {
                blockedHighRisk.append(highRiskRoute.rawValue)
            }
        }

        for candidate in additionalCandidateURLs {
            let normalized = RegionalHighRiskWriteRoute.normalizePath(candidate)
            if RegionalHighRiskWriteRoute.match(normalized) != nil && !targetsLegacyMiniProgramHost(candidate) {
                continue
            }
            let decision = evaluateEndpoint(
                urlOrPath: candidate,
                market: market,
                baseURL: normalizedBase,
                approvedBaseURLs: approvedBaseURLs,
                allowlistedWriteRoutes: allowlistedWriteRoutes
            )
            decisions.append(decision)
        }

        var blockers: [RegionalEndpointAuditReport.ReleaseBlocker] = []
        if normalizedBase == nil { blockers.append(.emptyBaseURL) }
        if realm?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true {
            blockers.append(.missingRealm)
        }
        if approvedBaseURLs[market]?.isEmpty ?? true {
            blockers.append(.missingApprovedConfiguration)
        }
        if normalizedBase != nil, !isBaseApproved { blockers.append(.baseURLNotApproved) }

        return RegionalEndpointAuditReport(
            market: market,
            evaluatedBaseURL: normalizedBase,
            isBaseURLApproved: isBaseApproved,
            rejectedLegacyMiniProgramURLs: rejectedLegacyURLs.sorted(),
            blockedHighRiskRoutes: blockedHighRisk.sorted(),
            allowlistedHighRiskRoutes: allowlistedHighRisk.sorted(),
            routeDecisions: decisions,
            violations: violations,
            releaseBlockers: blockers
        )
    }
}

/// Production hosts that must never be contacted, stored only as SHA-256 digests.
///
/// This repository is public, so the production database host is never written here in plain text
/// (same scheme as the backend repository's `ci/forbidden_hosts_gate.py`; Python twin:
/// `tools/forbidden_hosts.py`). Guards hash candidates and compare digests instead of literals:
/// - `matches(_:)` replaces `host == <literal>`;
/// - `occurs(in:)` replaces `text.contains(<literal>)` by hashing every IPv4-shaped substring.
/// Extra hosts may be supplied at runtime via `QUESTIFY_EXTRA_FORBIDDEN_HOSTS` (comma separated).
/// Tests use it to plant a documentation-range (TEST-NET) address and drive the same digest path.
public enum ForbiddenProductionHost {
    /// SHA-256 of the production database host's dotted IPv4 form.
    public static let productionDatabaseHostSHA256 =
        "d8c695fe7dd5f6ffc048b72c96621f7e7d13d3ec23b76aab523514183e7474d9"
    public static let extraHostsEnvironmentKey = "QUESTIFY_EXTRA_FORBIDDEN_HOSTS"
    /// Stand-in wherever UI text or diagnostics used to print the address.
    public static let redactedLabel = "生产库主机（仅存 SHA-256 摘要）"

    public static func sha256Hex(_ text: String) -> String {
        SHA256.hash(data: Data(text.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    /// Built-in digest plus digests of `QUESTIFY_EXTRA_FORBIDDEN_HOSTS` entries.
    public static var digests: Set<String> {
        var result: Set<String> = [productionDatabaseHostSHA256]
        let extra = ProcessInfo.processInfo.environment[extraHostsEnvironmentKey] ?? ""
        for entry in extra.split(separator: ",") {
            let host = entry.trimmingCharacters(in: .whitespaces).lowercased()
            if !host.isEmpty { result.insert(sha256Hex(host)) }
        }
        return result
    }

    /// Exact comparison: true when `host` is a forbidden host.
    public static func matches(_ host: String) -> Bool {
        digests.contains(sha256Hex(host))
    }

    /// Substring comparison: true when any IPv4-shaped substring of `text` is a forbidden host.
    public static func occurs(in text: String) -> Bool {
        let hashes = digests
        let bytes = Array(text.utf8)
        for start in bytes.indices where isDigit(bytes[start]) {
            for end in ipv4Ends(bytes, from: start)
            where hashes.contains(sha256Hex(String(decoding: bytes[start..<end], as: UTF8.self))) {
                return true
            }
        }
        return false
    }

    /// End offsets of every `d{1,3}.d{1,3}.d{1,3}.d{1,3}` run beginning at `start`.
    private static func ipv4Ends(_ bytes: [UInt8], from start: Int) -> [Int] {
        var frontier = [start]
        for octet in 0..<4 {
            var next: [Int] = []
            for position in frontier {
                var cursor = position
                while cursor < bytes.count, cursor - position < 3, isDigit(bytes[cursor]) {
                    cursor += 1
                    if octet == 3 {
                        next.append(cursor)
                    } else if cursor < bytes.count, bytes[cursor] == UInt8(ascii: ".") {
                        next.append(cursor + 1)
                    }
                }
            }
            frontier = next
        }
        return frontier
    }

    private static func isDigit(_ byte: UInt8) -> Bool { byte >= 0x30 && byte <= 0x39 }
}
