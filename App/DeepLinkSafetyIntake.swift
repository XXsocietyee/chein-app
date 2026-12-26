import Foundation

extension AppSession {
    /// Audits `url` before any legacy parser. Returns true when this intake owns the URL
    /// (routed, or inert). Returns false only for `chein://`, its `chengyin://` alias, `wx…`
    /// SDK callbacks and the Alipay return a waiting payment accepts, so those existing handlers still run.
    /// Unsafe, unknown, cross-realm, unauthenticated, payment, and password URLs do not navigate.
    func consumeDeepLinkSafetyAudit(_ url: URL) -> Bool {
        let scheme = url.scheme?.lowercased() ?? ""
        // links-1226: a provider's return is not a link. WeChat comes back on `wx<AppID>://pay/…` (`pay` is a closed
        // segment) and Alipay on `<scheme>://safepay/…` (not chein, not wx); both were taken here as inert, so the
        // payment drivers after this intake never saw them and the pay step waited for its timeout as unknown. The
        // drivers act only on an attempt they are waiting for; anything else they refuse falls to the unsupported page.
        if DeepLinkSafetyIntake.isProviderReturn(scheme: scheme, alipayWaiting: alipayPay.adapter.acceptsURL(url)) {
            return false
        }
        // QA-163: chein://mp/pages/coop/withdraw/index (and /records) matched the closed `withdraw` segment and was
        // dropped here without a word, so the player stayed on 首页. Those two pages are display-only in the app.
        let closed = DeepLinkAndUniversalLinkSafetyAudit.isPaymentOrPasswordRoute(url)
            && !DeepLinkAndUniversalLinkSafetyAudit.isDisplayOnlyWithdrawalLink(url)
        if !closed, CheinDeepLink.isPlayerScheme(scheme) || scheme.hasPrefix("wx") {
            return false
        }
        let context = DeepLinkAndUniversalLinkSafetyAudit.SessionContext(
            realmIdentifier: DeepLinkSafetyAudit.realmIdentifier(market: operationalMarket),
            isAuthenticated: (account?.id ?? 0) > 0,
            accountID: account?.id ?? 0
        )
        let report = DeepLinkAndUniversalLinkSafetyAudit.audit(
            url: url,
            session: context,
            verifiedHTTPSHosts: DeepLinkSafetyAudit.verifiedHTTPSHosts
        )
        DeepLinkSafetySnapshot.recordIntake(
            report: report,
            marketCode: operationalMarket?.rawValue.lowercased() ?? "",
            realmIdentifier: context.realmIdentifier,
            allowlistedHTTPSHostsCount: DeepLinkSafetyAudit.verifiedHTTPSHosts.count
        )
        if case .allowReadOnly(let destination) = report.decision,
           !closed,
           let intent = DeepLinkSafetyAudit.navigationIntent(for: destination) {
            receiveNativeIntent(intent)
        } else if CheinDeepLink.isPlayerScheme(scheme) {
            // links-1226: a closed chein link (`chein://login`, `chein://mp/pages/pay/index`, a `password=` query) was
            // dropped here without a word and left the player where they were. It says so on 无法打开此页面 (首页 button);
            // it still opens nothing of the closed page.
            receiveNativeIntent(.routeError(.unsupported))
        }
        return true
    }
}

/// links-1226: which incoming URLs belong to a payment or sign-in SDK rather than to the link intake. Pure, so it is tested.
enum DeepLinkSafetyIntake {
    /// Every `wx…` scheme is the WeChat SDK's (sign-in and payment callbacks); an Alipay return only while the
    /// Alipay adapter waits on an order and accepts this URL. Never `chein` / `chengyin` (the player intake reads those).
    static func isProviderReturn(scheme: String, alipayWaiting: Bool) -> Bool {
        let value = scheme.lowercased()
        if CheinDeepLink.isPlayerScheme(value) || value == "https" || value == "http" { return false }
        return value.hasPrefix("wx") || alipayWaiting
    }
}
