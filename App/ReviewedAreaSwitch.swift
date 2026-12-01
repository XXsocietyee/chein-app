import SwiftUI

/// Owner 2026-12-01 ("v1 without IAP", `ReleaseCommerce.v1NoPurchase`): payment, payout and withdrawal are OFF on
/// www.chengyinhub.com and in every Release build. Refund and host-cancel refund still follow an installed host.
/// A DEBUG/TEST build on a non-production test host keeps the 2026-11-25 derivation (money on) for fixtures and E2E.
/// A missing host stays off. Password login, merchant content writes, and external games do not follow that gate.
/// External games: `externalGames(apiHost:)` follows the host only; `externalGames(host:testOrDebug:)` also needs TEST/DEBUG.
/// Two label sets exist because the cur-be-gap branches were written separately.
enum ReviewedAreaSwitch {
    static let productionAPIHost = "www.chengyinhub.com"
    static let productionHost = productionAPIHost

    /// The production host, except in a DEBUG `--e2e-test-host` run, where every request is rewritten to the TEST host.
    private static func isProduction(_ host: String) -> Bool {
        #if DEBUG
        if E2ETestHostOverride.active { return false }
        #endif
        return host == productionAPIHost
    }

    static var compiledTestOrDebug: Bool {
        #if DEBUG
        return true
        #else
        return false
        #endif
    }

    // MARK: apiHost: labels

    static func payout(apiHost: String?, testOrDebug: Bool = compiledTestOrDebug) -> Bool {
        openMoney(apiHost: apiHost, testOrDebug: testOrDebug)
    }

    static func moneyPayments(apiHost: String?, testOrDebug: Bool = compiledTestOrDebug) -> Bool {
        openMoney(apiHost: apiHost, testOrDebug: testOrDebug)
    }

    static func merchantWrites(apiHost: String?, testOrDebug: Bool = compiledTestOrDebug) -> Bool {
        testHostOnly(apiHost: apiHost, testOrDebug: testOrDebug)
    }

    /// Owner 2026-12-01 (v1 without IAP): a host cancelling an activity refunds its registrations. That is a refund,
    /// not a purchase, so it follows an installed host and the Core host-cancel-refund switch, not `moneyPayments`.
    static func hostCancelRefund(apiHost: String?) -> Bool {
        guard normalizedHost(apiHost) != nil else { return false }
        return !ReleaseCommerce.closes(.hostCancelRefund, host: apiHost)
    }

    /// Owner 2026-12-01 (v1 without IAP): reading what the account already bought is owned-content use, not a
    /// purchase. It needs an installed host only.
    static func ownedPurchaseReads(apiHost: String?) -> Bool {
        normalizedHost(apiHost) != nil
    }

    static func passwordLogin(apiHost: String?, testOrDebug: Bool = compiledTestOrDebug) -> Bool {
        testHostOnly(apiHost: apiHost, testOrDebug: testOrDebug)
    }

    static func externalGames(apiHost: String?) -> Bool {
        guard let host = normalizedHost(apiHost) else { return false }
        return !isProduction(host)
    }

    // MARK: host: labels

    static func moneyPayments(host: String, testOrDebug: Bool) -> Bool {
        openMoney(apiHost: host, testOrDebug: testOrDebug)
    }

    static func payout(host: String, testOrDebug: Bool) -> Bool {
        openMoney(apiHost: host, testOrDebug: testOrDebug)
    }

    static func merchantWrites(host: String, testOrDebug: Bool) -> Bool {
        testHostOnly(apiHost: host, testOrDebug: testOrDebug)
    }

    static func passwordLogin(host: String, testOrDebug: Bool) -> Bool {
        testHostOnly(apiHost: host, testOrDebug: testOrDebug)
    }

    static func externalGames(host: String, testOrDebug: Bool) -> Bool {
        testHostOnly(apiHost: host, testOrDebug: testOrDebug)
    }

    // MARK: Core money-write switch

    /// Owner 2026-11-25: Release and DEBUG/TEST install the same host derivation.
    /// Payment, refund, and host-cancel refund follow `moneyPayments`. Payout and withdrawal follow `payout`.
    /// Virtual goods stay off. A missing host leaves every kind off.
    static func installReleaseMoneyDerivation(host: String?) {
        ReleaseMoneyWriteSwitch.testDerivation = { kind in releaseMoneyDerivation(kind, host: host) }
    }

    static func releaseMoneyDerivation(_ kind: ReleaseMoneyWriteKind, host: String?) -> Bool {
        if ReleaseCommerce.closes(kind, host: host) { return false }
        switch kind {
        case .payment: return moneyPayments(host: host)
        // Owner 2026-12-01: refunds need no in-app payment, so they follow an installed host, not the payment label.
        case .refund, .hostCancelRefund: return normalized(host) != nil
        case .payout, .withdrawal: return payout(host: host)
        case .virtualGoods: return false
        }
    }

    // MARK: shared

    /// Money needs an installed host and stays closed where `ReleaseCommerce.v1NoPurchase` closes it (production, Release).
    /// `testOrDebug` stays in the signature so existing call sites compile. A missing host stays off.
    private static func openMoney(apiHost: String?, testOrDebug _: Bool) -> Bool {
        guard normalizedHost(apiHost) != nil else { return false }
        return !ReleaseCommerce.closes(.payment, host: apiHost)
    }

    /// Password login, merchant content writes, and the test-or-debug external-game label.
    /// DEBUG/TEST and a non-production host only. Production and a missing host stay off.
    private static func testHostOnly(apiHost: String?, testOrDebug: Bool) -> Bool {
        guard testOrDebug, let host = normalizedHost(apiHost), !isProduction(host) else { return false }
        return true
    }

    private static func normalizedHost(_ apiHost: String?) -> String? {
        guard let apiHost else { return nil }
        let host = apiHost.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if host.isEmpty { return nil }
        return host
    }


    // MARK: cur-be-gap-play (one-argument host labels)

    static func merchantWrites(host: String?) -> Bool { open(host: host) }
    static func moneyPayments(host: String?) -> Bool { areaOpen(host) }

    /// A missing host is a fixture, not the production server.
    static func merchantWritesBlocked(host: String?) -> Bool {
        guard let normalizedHost = normalized(host) else { return false }
        return !open(host: normalizedHost)
    }

    /// TEST and DEBUG hosts other than the China production host. Production stays closed.
    static func open(host: String?) -> Bool {
        guard let normalizedHost = normalized(host), !isProduction(normalizedHost) else { return false }
        #if DEBUG
        return true
        #else
        return ProcessInfo.processInfo.environment["QUESTIFY_TEST_AREA_SWITCHES"] == "1"
        #endif
    }

    private static func normalized(_ host: String?) -> String? {
        guard let trimmed = host?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(), !trimmed.isEmpty else { return nil }
        return trimmed
    }

    // MARK: cur-be-gap-rewards (handover 21): build-wide flags from the configured API host, DEBUG only.
    // Screens stay visible; a cash action reads the flag and refuses instead of reporting success.

    static var moneyPayments: Bool { configuredMoneyEnabled }
    static var payout: Bool { configuredMoneyEnabled }
    static var merchantWrites: Bool { configuredEnabled }
    static var passwordLogin: Bool { configuredEnabled }
    static var externalGames: Bool { configuredEnabled }

    private static var configuredMoneyEnabled: Bool {
        guard let host = configuredHost else { return false }
        return !ReleaseCommerce.closes(.payment, host: host)
    }

    private static var configuredEnabled: Bool {
        #if DEBUG
        return configuredHostIsOffProduction
        #else
        return false
        #endif
    }

    private static var configuredHost: String? {
        let raw = Bundle.main.object(forInfoDictionaryKey: "QuestifyAPIBaseURL") as? String ?? ""
        guard let host = URL(string: raw)?.host?.lowercased(), host.isEmpty == false else { return nil }
        return host
    }

    private static var configuredHostIsOffProduction: Bool {
        guard let host = configuredHost else { return false }
        return !isProduction(host)
    }

    // MARK: cur-be-gap-workshop (handover 22). moneyPayments/merchantWrites(host: String?) are the play
    // branch's above; digital goods are not sold from these switches and external-game monetization stays NONE.

    static func payout(host: String?) -> Bool { areaOpen(host) }
    static func passwordLogin(host: String?) -> Bool { testAreaOnly(host) }
    static func externalGames(host: String?) -> Bool { testAreaOnly(host) }
    @MainActor static func paymentsOpen(session: AppSession) -> Bool {
        moneyPayments(host: session.regionalConfiguration?.apiConfiguration?.baseURL.host)
    }
    @MainActor static func payoutOpen(session: AppSession) -> Bool {
        payout(host: session.regionalConfiguration?.apiConfiguration?.baseURL.host)
    }

    /// Payment, payout, and withdrawal. Owner 2026-12-01: closed on production and in Release (`ReleaseCommerce`).
    private static func areaOpen(_ rawHost: String?) -> Bool {
        guard let given = rawHost?.trimmingCharacters(in: .whitespacesAndNewlines), !given.isEmpty else { return false }
        return !ReleaseCommerce.closes(.payment, host: given)
    }

    #if DEBUG || TEST
    /// Password login and external games. A non-production host in a DEBUG or TEST build only.
    private static func testAreaOnly(_ rawHost: String?) -> Bool {
        guard let given = rawHost else { return false }
        let trimmed = given.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        return !isProduction(trimmed.lowercased())
    }
    #else
    private static func testAreaOnly(_ rawHost: String?) -> Bool {
        _ = rawHost
        return false
    }
    #endif

    // MARK: cur-be-gap-merchant: one Access value for money, payout, merchant writes and the Apple session exchange.
    // Money follows an installed host. Password login and merchant content writes stay on the old test-host gate.

    struct Access: Equatable {
        let moneyPayments: Bool
        let payout: Bool
        let merchantWrites: Bool
        let passwordLogin: Bool
    }

    static func admits(debug: Bool, apiBaseURL: String) -> Access {
        let legacy = debug && !isProductionHost(apiBaseURL)
        let installed = installedHost(apiBaseURL)
        let money = installed && !ReleaseCommerce.closes(.payment, host: apiBaseURL)
        return Access(moneyPayments: money, payout: money, merchantWrites: legacy, passwordLogin: legacy)
    }

    /// A URL or bare host is installed. Blank text stays off. Production is installed.
    private static func installedHost(_ raw: String) -> Bool {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        if trimmed.hasPrefix("http://") || trimmed.hasPrefix("https://") {
            guard let name = URL(string: trimmed)?.host, !name.isEmpty else { return false }
            return true
        }
        return true
    }

    static var current: Access {
        #if DEBUG
        return admits(debug: true, apiBaseURL: bundleBaseURL())
        #else
        return admits(debug: false, apiBaseURL: bundleBaseURL())
        #endif
    }

    static func isProductionHost(_ raw: String) -> Bool {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let host: String
        if trimmed.hasPrefix("http://") || trimmed.hasPrefix("https://") {
            if let parsed = URL(string: trimmed), let name = parsed.host { host = name } else { host = trimmed }
        } else {
            host = trimmed
        }
        return isProduction(host.lowercased())
    }

    private static func bundleBaseURL() -> String {
        (Bundle.main.object(forInfoDictionaryKey: "QuestifyAPIBaseURL") as? String) ?? ""
    }
}

private struct PlayGapAPIHostKey: EnvironmentKey {
    static let defaultValue: String? = nil
}

extension EnvironmentValues {
    var playGapAPIHost: String? {
        get { self[PlayGapAPIHostKey.self] }
        set { self[PlayGapAPIHostKey.self] = newValue }
    }
}
