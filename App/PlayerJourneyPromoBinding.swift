import Foundation
import SwiftUI

/// Read-only affiliate summary for the shipped China composition.
/// `GET /api/marketing/affiliate/summary?limit=20`. No referral issue, gift claim, withdraw, or payout; a credential's
/// token only becomes that invitation's own share link and is never logged.
@MainActor @Observable final class PlayerJourneyPromoModel: JourneyPromoBinding {
    private(set) var phase: JourneyPromoPhase = .loading
    private let source: JourneyLoopSource
    private let token: () -> String?

    init(source: JourneyLoopSource, token: @escaping () -> String?) {
        self.source = source
        self.token = token
    }

    func load() {
        phase = .loading
        Task { await reload() }
    }

    /// MP promo/index.js:29 `requireLogin({ reason: '登录后查看收益' })`.
    func signIn() { PlayerJourneySignInBridge.shared.request(reason: G8JJ.string("g8jj.promo.signInReason")) }

    func reload() async {
        guard let session = token(), AuthRequestBuilder.isValidToken(session) else {
            phase = .auth
            return
        }
        do {
            phase = PlayerJourneyPromoProjection.phase(try await source.affiliate(token: session))
        } catch {
            phase = .failed
        }
    }
}

enum PlayerJourneyPromoProjection {
    static func phase(_ envelope: JourneyEnvelope) -> JourneyPromoPhase {
        if envelope.code == "401" || envelope.httpStatus == 401 { return .auth }
        if envelope.unconfirmed || envelope.netFail || !envelope.ok { return .failed }
        guard let object = jsonObject(envelope.dataJSON) else { return .failed }
        return .ready(content(object))
    }

    /// Mini-program `affiliateView`. Amounts come only from `netAmount`. `held.amountFen` is not a balance.
    static func content(_ object: [String: Any]) -> JourneyPromoContent {
        let allocations = object["allocations"] as? [String: Any] ?? [:]
        let rows = JourneyPromoBucket.Kind.allCases.map { kind -> JourneyPromoBucket in
            let bucket = allocations[kind.rawValue] as? [String: Any]
            return JourneyPromoBucket(kind: kind, amountText: amount(bucket).text, multiCurrency: amount(bucket).multi,
                                      count: bucket.flatMap { integral($0["allocationCount"]) })
        }
        let hasAllocations = rows.contains { ($0.count ?? 0) > 0 }
        let held = (object["held"] as? [String: Any]).flatMap { integral($0["orders"]) }.flatMap { $0 > 0 ? $0 : nil }
        return JourneyPromoContent(buckets: hasAllocations ? rows : [], heldOrders: held,
                                   campaigns: campaigns(object["campaigns"]), links: links(object["credentials"]))
    }

    private static func amount(_ bucket: [String: Any]?) -> (text: String?, multi: Bool) {
        guard let bucket else { return (nil, false) }
        if text(bucket["amountUnavailableReason"]) == PWaveAffiliateSummaryFact.multipleCurrenciesReason {
            return (nil, true)
        }
        guard let number = finite(bucket["netAmount"]), let formatted = yuan(number) else { return (nil, false) }
        return (formatted, false)
    }

    /// Two fraction digits, the page's `toFixed(2)`. A non-finite or non-number stays nil so the row draws an em dash.
    private static func yuan(_ value: Double) -> String? {
        guard value.isFinite, abs(value) <= 9_007_199_254_740_991 else { return nil }
        let negative = value < 0
        let scaled = (abs(value) * 100).rounded()
        guard scaled.isFinite, scaled <= Double(Int64.max) else { return nil }
        let cents = Int64(scaled)
        let fraction = cents % 100
        return "\(negative ? "-" : "")¥\(cents / 100).\(fraction < 10 ? "0" : "")\(fraction)"
    }

    private static func campaigns(_ value: Any?) -> [JourneyPromoCampaign] {
        guard let rows = value as? [Any] else { return [] }
        return rows.enumerated().compactMap { index, item in
            guard let row = item as? [String: Any] else { return nil }
            let key = text(row["campaignKey"]) ?? ""
            let target = idText(row["targetId"]) ?? ""
            let id = key.isEmpty && target.isEmpty ? "campaign-\(index)" : "\(key):\(target)"
            return JourneyPromoCampaign(id: id, title: text(row["targetTitle"]),
                                        attributed: integral(row["attributedOrders"]),
                                        paid: integral(row["paidOrders"]),
                                        refunded: integral(row["refundedOrders"]))
        }
    }

    private static func links(_ value: Any?) -> [JourneyPromoLink] {
        guard let rows = value as? [Any] else { return [] }
        return rows.enumerated().compactMap { index, item in
            guard let row = item as? [String: Any] else { return nil }
            let type = idText(row["targetType"]) ?? ""
            let target = idText(row["targetId"]) ?? ""
            let issued = text(row["issuedAt"]) ?? ""
            let id = type.isEmpty && target.isEmpty && issued.isEmpty ? "link-\(index)" : "\(type):\(target):\(issued)"
            let active = jsonBool(row["active"]) == true
            return JourneyPromoLink(id: id, title: text(row["targetTitle"]), active: active,
                                    expiresText: expiryDay(row["expiresAt"]),
                                    shareURL: active ? shareURL(row) : nil)
        }
    }

    /// The invitation's own landing link: the credential's `token` with its target (1 topic, 2 activity, as the
    /// referral issue sends it), built by `PublicContentShareLink.journeyLanding`. Nil when any part does not parse.
    private static func shareURL(_ row: [String: Any]) -> JourneyPromoShareURL? {
        guard let token = text(row["token"]) else { return nil }
        let target = integral(row["targetId"]) ?? idText(row["targetId"]).flatMap { Int($0) }
        guard let target, target > 0 else { return nil }
        let type = integral(row["targetType"])
        guard type == 1 || type == 2 else { return nil }
        let intake = JourneyLinkIntake(kind: .referral, token: token, activityID: type == 2 ? target : nil,
                                       topicID: type == 1 ? target : nil)
        return PublicContentShareLink.journeyLanding(intake).map(JourneyPromoShareURL.init(url:))
    }

    /// MP journey-view.js `dateText(c.expiresAt)`: the Beijing day of a timestamp (epoch millis or a dated string).
    private static func expiryDay(_ value: Any?) -> String? {
        if let stamp = PlayerJourneyProjection.timeText(value), let dayPart = stamp.split(separator: " ").first { return String(dayPart) }
        return day(value)
    }

    private static func day(_ value: Any?) -> String? {
        guard let raw = text(value), let match = raw.range(of: #"^\d{4}-\d{2}-\d{2}"#, options: .regularExpression) else { return nil }
        return raw[match].replacingOccurrences(of: "-", with: ".")
    }

    private static func jsonObject(_ data: Data?) -> [String: Any]? {
        guard let data, let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        return object
    }

    private static func text(_ value: Any?) -> String? {
        guard let raw = value as? String else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : raw
    }

    private static func idText(_ value: Any?) -> String? {
        if let raw = text(value) { return raw }
        if let number = integral(value) { return String(number) }
        return nil
    }

    private static func integral(_ value: Any?) -> Int? {
        guard let number = finite(value), number.rounded() == number, abs(number) <= Double(Int.max) else { return nil }
        return Int(number)
    }

    private static func finite(_ value: Any?) -> Double? {
        guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() else { return nil }
        let double = number.doubleValue
        return double.isFinite ? double : nil
    }

    private static func jsonBool(_ value: Any?) -> Bool? {
        guard let number = value as? NSNumber, CFGetTypeID(number) == CFBooleanGetTypeID() else { return nil }
        return number.boolValue
    }
}

private extension JourneyPromoBucket.Kind {
    static var allCases: [JourneyPromoBucket.Kind] { [.pending, .confirmed, .paid, .reversed] }
}

/// An invitation's landing link. It carries a token: never printed, dumped or logged (no description, no mirror).
struct JourneyPromoShareURL: Equatable, CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    let url: URL
    var description: String { "invite link" }
    var debugDescription: String { "invite link" }
    var customMirror: Mirror { Mirror(self, children: [:]) }
}
