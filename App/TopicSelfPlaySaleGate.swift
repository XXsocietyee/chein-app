import Foundation

/// mp-home r3 (release-readiness 14, P27): the build-level half of `AppSession.topicSelfPlayFlow`'s guard, without
/// building a flow. False means no player can buy the self-play pass in this build, so topic detail hides the price,
/// 立即解锁 and the bar's buy button instead of opening the "purchase unavailable" sheet.
@MainActor enum TopicSelfPlaySaleGate {
    static let features: [BusinessRuntimeFeature] = [.topicSelfPlayRead, .topicSelfPlayCreate, .topicSelfPlayConsentRead, .topicSelfPlayConsentWrite]

    static func onSale(factory: BusinessRuntimeFactory?, hasAPI: Bool, hasDocument: Bool) -> Bool {
        // Owner 2026-12-01 (v1 without IAP): the self-play pass is a digital good; no buy CTA while payment is closed.
        guard ReleaseMoneyWriteSwitch.paymentEnabled else { return false }
        guard let factory, hasAPI, hasDocument, factory.configuration.selfPlayExternalCheckoutApproved else { return false }
        for feature in features where !factory.permits(feature) { return false }
        return true
    }
}
