import Foundation

/// Owner decision 2026-12-01, "v1 without IAP". The first App Store release has no in-app purchase and no in-app
/// payment of any kind: no StoreKit, WeChat Pay, Alipay, Stripe or Apple Pay, for digital or physical items
/// (App Store Review Guidelines 3.1.1 and 3.1.3). Players sign in, browse, and use the tickets, passes and routes
/// their account already owns. Withdrawals, payouts and merchant money are off too.
///
/// This is the one switch every money gate consults: `ReviewedAreaSwitch` (its host labels and the
/// `ReleaseMoneyWriteSwitch` derivation it installs, which the route firewall and every Core money check read).
/// Refunds that need no in-app payment, and a host's cancel refund, are not purchases and keep their own switch.
public enum ReleaseCommerce {
    /// True for v1. Flipping it back is an owner decision that also needs IAP for digital content.
    public static let v1NoPurchase = true

    /// The China production API host. The shipped China composition always pins this host.
    public static let productionAPIHost = "www.chengyinhub.com"

    /// Money kinds that are purchases, payments or cash-outs. All closed while `v1NoPurchase` is true.
    public static let closedKinds: Set<ReleaseMoneyWriteKind> = [.payment, .payout, .withdrawal, .virtualGoods]

    /// True when `v1NoPurchase` closes `kind` for a request to `host`.
    /// Release and production: always closed. A DEBUG/TEST build on a non-production test host keeps the old
    /// host derivation so fixtures and E2E runs can still exercise the dormant payment code.
    public static func closes(_ kind: ReleaseMoneyWriteKind, host: String?) -> Bool {
        guard v1NoPurchase, closedKinds.contains(kind) else { return false }
        #if DEBUG || TEST
        guard let name = normalizedHost(host) else { return true }
        return name == productionAPIHost
        #else
        _ = host
        return true
        #endif
    }

    /// True when a build-wide (host-less) gate must stay closed for `kind`: a Release build, for every host.
    /// DEBUG/TEST builds leave the decision to the host-aware `closes(_:host:)`, which also closes production.
    public static func closesInThisBuild(_ kind: ReleaseMoneyWriteKind) -> Bool {
        guard v1NoPurchase, closedKinds.contains(kind) else { return false }
        #if DEBUG || TEST
        return false
        #else
        return true
        #endif
    }

    /// Purchase CTAs (buy, pay, renew, gift, tip, top-up, continue payment) are constructed only when this is true.
    /// Owned content (wallet, entry codes, owned passes, order history) does not read it.
    public static func showsPurchaseCTA(host: String?) -> Bool {
        !closes(.payment, host: host)
    }

    /// Withdrawal, payout and settlement-receiver controls are constructed only when this is true.
    public static func showsCashOut(host: String?) -> Bool {
        !closes(.withdrawal, host: host) && !closes(.payout, host: host)
    }

    /// True when a sign-up can complete with no payment: a ¥0 ticket, or (no ticket list) a ¥0 starting price.
    /// An unknown price is not free.
    public static func offersFreeSignUp(ticketPrices: [Decimal?], minimumAmount: Decimal?) -> Bool {
        if ticketPrices.isEmpty { return minimumAmount == Decimal.zero }
        return ticketPrices.contains { $0 == Decimal.zero }
    }

    /// The tickets a player may pick while payment is closed: the free ones. With payment open, all of them.
    public static func selectableTickets(_ tickets: [ActivityTicket], paymentOpen: Bool) -> [ActivityTicket] {
        if paymentOpen { return tickets }
        return tickets.filter { $0.price == Decimal.zero }
    }

    /// True when the sign-up CTA must not be constructed: payment is closed and nothing can be signed up for free.
    public static func hidesPaidSignUp(ticketPrices: [Decimal?], minimumAmount: Decimal?, paymentOpen: Bool) -> Bool {
        if paymentOpen { return false }
        return !offersFreeSignUp(ticketPrices: ticketPrices, minimumAmount: minimumAmount)
    }

    static func normalizedHost(_ raw: String?) -> String? {
        guard var text = raw?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(), !text.isEmpty else { return nil }
        if text.hasPrefix("http://") || text.hasPrefix("https://") {
            guard let host = URL(string: text)?.host?.lowercased(), !host.isEmpty else { return nil }
            text = host
        }
        return text
    }
}
