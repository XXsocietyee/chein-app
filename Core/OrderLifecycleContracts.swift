import Foundation

/// Detailed registration read projection. Source: RegistrationDetail.fromJson.
/// No payment parameters, signed codes, personal contact fields or transaction identifiers.
public struct OrderLifecycleDetail: Decodable, Equatable, Identifiable {
    public let id: Int
    public let memberID: Int?
    public let ownerType: Int?
    public let ownerID: Int?
    public let registrationNumber: String?
    public let registrationStatus: Int?
    public let paymentStatus: Int?
    public let verificationStatus: Int?
    public let payableAmount: Decimal?
    /// Server `cancelRefundAmount` (`attachRefundVerdict`, same formula as the real refund — 50% inside 24 h of the
    /// start). MP order-refund-amount.js shows it as 本次取消将原路退回 ¥X; nil unless positive, never computed here.
    public let cancelRefundAmount: Decimal?
    public let title: String?
    public let ticketName: String?
    public let purchaseKind: String?
    public let createTime: String?
    public let paymentTime: String?
    public let verificationTime: String?
    public let payExpireTime: String?
    /// Server `firstSuccessfulScanAt`. Nil when absent. A zero or unreadable value is kept only as text; the timeline skips it.
    public let firstSuccessfulScanAt: String?
    /// QA-584: server `playStartedAt` (newest one-tap run of a self-play pass). Timeline step only, never a time and
    /// never read by a refund, cancel or payment rule; nil when absent.
    public let playStartedAt: String?
    /// `cmsTopic.productType`, else `cmsActivity.productType`. 1 is 城市定向. Nil when neither owner sent it.
    public let productType: Int?
    public let ownerStartDate: String?
    public let ownerEndDate: String?
    public let ownerMemberID: Int?
    public let teamMode: Int?
    public let teamMaxMembers: Int?
    public let refundable: Bool?
    public let refundReason: String?
    public let refundDeadline: String?
    /// Server `refundInfo.manualReview` (`RefundPolicy.Verdict`): the platform has to check first, the app refunds nothing.
    public let refundManualReview: Bool?
    /// Server `refundInfo.ratio`: the share of the cash paid that a refund now returns (1 full, 0.5 inside 24 h).
    /// Nil when not sent or not a number; never computed here.
    public let refundRatio: Decimal?
    public let refundApplication: OrderLifecycleRefund?
    public let manualRefundCaseStatus: String?
    public let entitlements: [TicketWalletEntitlement]
    /// OWN-U07-01. Nil when the server did not send `delivery`.
    public let delivery: OrderDeliveryFacts?
    /// OWN-U07-04. Nil when the server did not send `settlementSummary`.
    public let settlement: OrderSettlementFacts?
    /// OWN-U07-02. Channel names only. A WeChat flag is not an in-app purchase approval.
    public let paymentChannels: [String]?
    /// US r2: order `currency` (ISO 4217, e.g. `USD`). Nil on an old backend or a China order; nil stays CNY.
    public let currency: String?

    enum CodingKeys: String, CodingKey {
        case id, memberId, ownerType, ownerId, registrationNo, registrationStatus, paymentStatus, verificationStatus
        case payableAmount, cancelRefundAmount, ticketName, purchaseKind, createTime, paymentTime, verificationTime, payExpireTime, firstSuccessfulScanAt
        case playStartedAt
        case cmsActivity, cmsTopic, refundInfo, refundApplication, manualRefundCaseStatus, entitlements
        case delivery, settlementSummary, paymentChannels, currency
    }
    private struct Owner: Decodable {
        let name: String?
        let memberId: OrderLifecycleInteger?
        let teamMode: OrderLifecycleInteger?
        let teamMaxMembers: OrderLifecycleInteger?
        let startDate: String?
        let startTime: String?
        let endDate: String?
        let endTime: String?
    }
    /// The place's zone and UTC moments (`timezone`, `…AtUtc`); empty from an older server. See `PlaceTimeFields`.
    public private(set) var placeTime: PlaceTimeFields = .empty
    private struct RefundInfo: Decodable {
        let refundable: Bool?; let reason: String?; let deadline: String?
        let manualReview: Bool?; let ratio: Decimal?
        enum CodingKeys: String, CodingKey { case refundable, reason, deadline, manualReview, ratio }
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            refundable = try c.decodeIfPresent(Bool.self, forKey: .refundable)
            reason = try c.decodeIfPresent(String.self, forKey: .reason)
            deadline = try c.decodeIfPresent(String.self, forKey: .deadline)
            // Added fields never fail the order: a missing or odd value is nil.
            manualReview = (try? c.decodeIfPresent(Bool.self, forKey: .manualReview)) ?? nil
            let share: Decimal? = (try? c.decodeIfPresent(Decimal.self, forKey: .ratio)) ?? nil
            ratio = share.flatMap { $0.isNaN || $0 < 0 || $0 > 1 ? nil : $0 }
        }
    }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(Int.self, forKey: .id)
        guard id > 0 else { throw APIError.malformedResponse }
        memberID = try c.decodeIfPresent(Int.self, forKey: .memberId)
        ownerType = try c.decodeIfPresent(Int.self, forKey: .ownerType)
        placeTime = PlaceTimeFields(lenient: decoder)
        ownerID = try c.decodeIfPresent(Int.self, forKey: .ownerId)
        registrationNumber = try c.decodeIfPresent(String.self, forKey: .registrationNo)
        registrationStatus = try c.decodeIfPresent(Int.self, forKey: .registrationStatus)
        paymentStatus = try c.decodeIfPresent(Int.self, forKey: .paymentStatus)
        verificationStatus = try c.decodeIfPresent(Int.self, forKey: .verificationStatus)
        payableAmount = try c.lifecycleMoney(.payableAmount)
        let refundQuote = (try? c.lifecycleMoney(.cancelRefundAmount)) ?? nil
        cancelRefundAmount = refundQuote.flatMap { $0 > 0 ? $0 : nil }
        ticketName = try c.decodeIfPresent(String.self, forKey: .ticketName)
        if let raw = try? c.decode(Int.self, forKey: .purchaseKind) {
            purchaseKind = [1: "GUIDED_TICKET", 2: "SELF_PASS", 3: "EXPLORE_PASS"][raw]
        } else { purchaseKind = try c.decodeIfPresent(String.self, forKey: .purchaseKind) }
        createTime = try c.decodeIfPresent(String.self, forKey: .createTime)
        paymentTime = try c.decodeIfPresent(String.self, forKey: .paymentTime)
        verificationTime = try c.decodeIfPresent(String.self, forKey: .verificationTime)
        payExpireTime = try c.decodeIfPresent(String.self, forKey: .payExpireTime)
        firstSuccessfulScanAt = Self.scanTime(c)
        playStartedAt = (try? c.decodeIfPresent(String.self, forKey: .playStartedAt)) ?? nil
        productType = Self.ownerProductType(c)
        let owner = try c.decodeIfPresent(Owner.self, forKey: .cmsActivity) ?? c.decodeIfPresent(Owner.self, forKey: .cmsTopic)
        title = owner?.name; ownerMemberID = owner?.memberId?.value
        teamMode = owner?.teamMode?.value; teamMaxMembers = owner?.teamMaxMembers?.value
        ownerStartDate = owner?.startDate ?? owner?.startTime
        ownerEndDate = owner?.endDate ?? owner?.endTime
        let policy = try c.decodeIfPresent(RefundInfo.self, forKey: .refundInfo)
        refundable = policy?.refundable; refundReason = policy?.reason; refundDeadline = policy?.deadline
        refundManualReview = policy?.manualReview; refundRatio = policy?.ratio
        refundApplication = try c.decodeIfPresent(OrderLifecycleRefund.self, forKey: .refundApplication)
        manualRefundCaseStatus = try c.decodeIfPresent(String.self, forKey: .manualRefundCaseStatus)
        entitlements = try c.decodeIfPresent([TicketWalletEntitlement].self, forKey: .entitlements) ?? []
        delivery = try? c.decodeIfPresent(OrderDeliveryFacts.self, forKey: .delivery)
        settlement = try? c.decodeIfPresent(OrderSettlementFacts.self, forKey: .settlementSummary)
        paymentChannels = try? c.decodeIfPresent([String].self, forKey: .paymentChannels)
        let rawCurrency: String? = try? c.decodeIfPresent(String.self, forKey: .currency)
        let trimmedCurrency = rawCurrency?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        currency = trimmedCurrency.isEmpty ? nil : trimmedCurrency.uppercased()
    }

    /// String, or a numeric instant. Zero stays `"0"` so the timeline can drop it. A bad type stays nil and does not fail the order.
    private static func scanTime(_ c: KeyedDecodingContainer<CodingKeys>) -> String? {
        if let text = try? c.decode(String.self, forKey: .firstSuccessfulScanAt) {
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }
        if let number = try? c.decode(Int64.self, forKey: .firstSuccessfulScanAt) { return String(number) }
        if let number = try? c.decode(Double.self, forKey: .firstSuccessfulScanAt), number.isFinite, number == number.rounded(),
           number >= Double(Int64.min), number < Double(Int64.max) {
            return String(Int64(number))
        }
        return nil
    }

    /// Live `isCityOrder`: `cmsTopic.productType` when that key is present, otherwise `cmsActivity.productType`.
    private static func ownerProductType(_ c: KeyedDecodingContainer<CodingKeys>) -> Int? {
        enum OwnerKey: String, CodingKey { case productType }
        func read(_ key: CodingKeys) -> (present: Bool, value: Int?) {
            guard let nested = try? c.nestedContainer(keyedBy: OwnerKey.self, forKey: key) else { return (false, nil) }
            guard nested.contains(.productType), (try? nested.decodeNil(forKey: .productType)) != true else { return (false, nil) }
            if let value = try? nested.decode(OrderLifecycleInteger.self, forKey: .productType) { return (true, value.value) }
            return (true, nil)
        }
        let topic = read(.cmsTopic)
        if topic.present { return topic.value }
        return read(.cmsActivity).value
    }
}

public struct OrderLifecycleRefund: Decodable, Equatable {
    public let payoutStatus: Int?
    public let applicationStatus: Int?
    public let amount: Decimal?
    public let payoutTime: String?
    public let updateTime: String?
    enum CodingKeys: String, CodingKey { case payoutStatus, status, refundAmount, payoutTime, updateTime }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        payoutStatus = try c.decodeIfPresent(OrderLifecycleInteger.self, forKey: .payoutStatus)?.value
        applicationStatus = try c.decodeIfPresent(OrderLifecycleInteger.self, forKey: .status)?.value
        amount = try c.lifecycleMoney(.refundAmount)
        payoutTime = try c.decodeIfPresent(String.self, forKey: .payoutTime)
        updateTime = try c.decodeIfPresent(String.self, forKey: .updateTime)
    }
}

public enum OrderLifecycleState: String, Equatable {
    case manualRefund, refunding, refunded, pendingPayment, cancelled, expired
    case completed, nonRefundable, notStarted, inProgress, unknown
}
public struct OrderLifecycleSummary: Equatable {
    public let state: OrderLifecycleState
    /// Local key only; backend prose remains separate and is displayed verbatim.
    public let explanationKey: String
    public let serverReason: String?
}
public struct OrderLifecycleTimelineRow: Equatable, Identifiable {
    public let id: String
    public let labelKey: String
    public let time: String?
    public let done: Bool
}

/// MP utils/order-status.js `summarizeOrderState` precedence, kept in step with the list's `ProfileOrder.historyState`
/// for the facts a detail read carries: money returned (payout 1/4) wins over a manual case, a date-only end covers
/// the whole day, and a free order or self-play pass is never 不可退款. Never infer payout from cancellation.
public extension OrderLifecycleDetail {
    func summary(now: Date = Date()) -> OrderLifecycleSummary {
        func result(_ state: OrderLifecycleState, _ explanation: String, reason: String? = nil) -> OrderLifecycleSummary {
            OrderLifecycleSummary(state: state, explanationKey: "orderLifecycle.explanation." + explanation, serverReason: reason?.isEmpty == false ? reason : nil)
        }
        if let payout = refundApplication?.payoutStatus, payout == 1 || payout == 4 { return result(.refunded, "refunded") }
        if manualRefundCaseStatus?.isEmpty == false { return result(.manualRefund, "manualRefund", reason: refundReason) }
        if let refund = refundApplication {
            switch refund.payoutStatus {
            case 1, 4: return result(.refunded, "refunded")
            case 2: return result(.refunding, "manualProcessing")
            case 3: return result(.refunding, "manualReview")
            default: break
            }
            if (refund.amount.map { $0 > 0 } ?? true), refund.applicationStatus != 2 {
                if refund.applicationStatus == 0 { return result(.refunding, "refundReview") }
                if refund.payoutStatus == 0 { return result(.refunding, "refundAccepted") }
                if refund.applicationStatus == 1 { return result(.refunding, "refundApproved") }
                return result(.refunding, "refundUpdating")
            }
        }
        switch registrationStatus {
        case 1: return result(.pendingPayment, "pendingPayment")
        case 3: return result(.cancelled, "cancelled")
        case 4: return result(.expired, "expired")
        case 2: break
        default: return result(.unknown, "unknown")
        }
        if verificationStatus == 1 { return result(.completed, "verified") }
        let pass = purchaseKind == "SELF_PASS", free = payableAmount == .zero
        if refundable == false, !pass, !free { return result(.nonRefundable, "nonRefundable", reason: refundReason) }
        let start = OrderLifecycleTime.date(ownerStartDate)
        let end = ProfileOrderHistoryClock.end(ownerEndDate) ?? start
        if let end, now > end { return result(.completed, "ended") }
        if let start, now < start { return result(.notStarted, "refundPolicy", reason: refundReason) }
        return result(.inProgress, "refundPolicy", reason: refundReason)
    }
    func timeline(now: Date = Date()) -> [OrderLifecycleTimelineRow] {
        let state = summary(now: now).state
        func row(_ id: String, _ label: String, _ time: String?, _ done: Bool) -> OrderLifecycleTimelineRow {
            OrderLifecycleTimelineRow(id: id, labelKey: "orderLifecycle.timeline." + label, time: OrderLifecycleTime.display(time), done: done)
        }
        var rows = [row("created", "created", createTime, true)]
        guard paymentStatus == 2 else {
            rows.append(row(state == .cancelled ? "cancelled" : "payment", state == .cancelled ? "cancelled" : "awaitingPayment", nil, state == .cancelled))
            return rows
        }
        rows.append(row("paid", "paid", paymentTime, true))
        if state == .refunding || state == .refunded {
            let refundTime = refundApplication?.payoutTime?.isEmpty == false ? refundApplication?.payoutTime : refundApplication?.updateTime
            rows.append(row("refund", state == .refunded ? "refunded" : "refunding", refundTime, state == .refunded))
            return rows
        }
        rows.append(row("verification", verificationStatus == 1 ? "verified" : "awaitingVerification", verificationStatus == 1 ? verificationTime : nil, verificationStatus == 1))
        if state == .manualRefund {
            rows.append(row("manualRefund", "manualRefund", nil, ["NO_REFUND", "MANUAL_REFUND_EVIDENCE_VERIFIED"].contains(manualRefundCaseStatus ?? "")))
        }
        return rows
    }
}

/// Source wall-clock dates are Asia/Shanghai, never the device's local time zone.
/// Explicit ISO offsets are respected. No fabricated time for missing/malformed values.
public enum OrderLifecycleTime {
    public static func date(_ raw: String?) -> Date? {
        guard let raw else { return nil }
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        if text.allSatisfy(\.isNumber), let value = Double(text), value > 0 {
            if text.count == 10 { return Date(timeIntervalSince1970: value) }
            if text.count == 13 { return Date(timeIntervalSince1970: value / 1000) }
            return nil
        }
        let iso = ISO8601DateFormatter()
        if let date = iso.date(from: text) { return date }
        iso.formatOptions.insert(.withFractionalSeconds)
        if let date = iso.date(from: text) { return date }
        for format in ["yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd HH:mm", "yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd'T'HH:mm", "yyyy-MM-dd"] {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.calendar = Calendar(identifier: .gregorian)
            formatter.timeZone = TimeZone(secondsFromGMT: 8 * 3600)
            formatter.dateFormat = format; formatter.isLenient = false
            if let date = formatter.date(from: text), formatter.string(from: date) == text { return date }
        }
        return nil
    }
    /// Beijing time: the default of `display`, for server days and deadlines (validity, refund deadline, points and
    /// wallet statements). The pay deadline is the player's (rule 1) and is shown on the phone's clock.
    public static let beijing = TimeZone(secondsFromGMT: 8 * 3600)!

    /// `yyyy-MM-dd HH:mm` in `zone`. The default stays Beijing; pass the phone's zone
    /// (`TimeZone.autoupdatingCurrent`) only for what happened to the player: created, paid, scanned, verified,
    /// refunded, and the pay deadline (until when the player must pay). A day without a time (`yyyy-MM-dd`) is a
    /// server day and stays in Beijing in every zone.
    public static func display(_ raw: String?, zone: TimeZone = beijing) -> String? {
        guard let date = date(raw) else { return nil }
        let text = raw?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let dayOnly = text.count == 10 && text.contains("-")  // `yyyy-MM-dd`; 10 digits are epoch seconds
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = dayOnly ? beijing : zone
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return formatter.string(from: date)
    }
    /// i18n r2: `display` for the reader's locale. Chinese is byte-identical; other languages read
    /// `Nov 27, 2026, 3:05 PM` on the same wall clock as `display(_:zone:)`.
    public static func display(_ raw: String?, locale: Locale, zone: TimeZone = beijing) -> String? {
        display(raw, zone: zone).map { LocaleDisplay.civil($0, locale: locale) }
    }
}

/// Registration acceptance and cash settlement stay independent. In Flutter the verifier
/// treats registrationStatus==2 OR paymentStatus==2 as success; we expose both dimensions
/// so the UI never relabels acceptance alone as money paid.
/// An unrecognized payment code, or both statuses absent, explains itself.
/// Known codes 0–4 keep their existing observation. Money stays off.
public enum UnknownPaymentState {
    public static let knownCodes: Set<Int> = [0, 1, 2, 3, 4]
    public static func explanation(payment: Int?, registration: Int?) -> String? {
        let unrecognized = payment.map { !knownCodes.contains($0) } ?? false
        let bothAbsent = payment == nil && registration == nil
        guard unrecognized || bothAbsent else { return nil }
        // A missing code is unknown. Unknown is an em dash, in both languages.
        let code = payment.map(String.init) ?? "—"
        return W8Text.t(
            "支付状态无法识别（\(code)）。这台设备不会收款，也不会把订单标成已支付。",
            "Payment state \(code) is not recognized. This device will not collect payment or mark the order paid.")
    }
}

public enum OrderPaymentObservation: String, Equatable {
    case paid, registrationAccepted, failed, pending, unknown
    public init(payment: Int?, registration: Int?) {
        if payment == 2 { self = .paid }
        else if registration == 2 { self = .registrationAccepted }
        else if payment == 3 || payment == 4 || registration == 3 { self = .failed }
        else if payment == nil && registration == nil { self = .unknown }
        else { self = .pending }
    }
}

private struct OrderLifecycleInteger: Decodable { let value: Int
    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if let value = try? c.decode(Int.self) { self.value = value }
        else if let text = try? c.decode(String.self), let value = Int(text) { self.value = value }
        else { throw APIError.malformedResponse }
    }
}
private extension KeyedDecodingContainer {
    func lifecycleMoney(_ key: Key) throws -> Decimal? {
        guard contains(key), try !decodeNil(forKey: key) else { return nil }
        guard (try? decode(String.self, forKey: key)) == nil else { throw APIError.malformedResponse }
        let value = try decode(Decimal.self, forKey: key)
        guard !value.isNaN, value >= 0 else { throw APIError.malformedResponse }
        return value
    }
}

/// G2-launch (App Store 3.1.1): an unpaid self-play pass order (`purchaseKind` 2 / `SELF_PASS`) unlocks in-app play,
/// a digital good. The MP pays it through WeChat virtual payment (XPAY, `utils/checkout/selfplay-xpay-pay.js`); the
/// backend refuses the app channel for XPAY-routed orders (409 `XPAY_CHANNEL_ONLY`) but still issues WeChat APP pay
/// for a JSAPI-routed one (merchant-owned topic). Until StoreKit sells it (`ReleaseMoneyWriteSwitch.virtualGoodsEnabled`),
/// order detail offers no in-app re-pay for it. Guided tickets, activity tickets and explore passes are unchanged.
public enum OrderInAppRepayPolicy {
    public static func isSelfPlayPass(_ purchaseKind: String?) -> Bool {
        guard let kind = purchaseKind?.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() else { return false }
        return kind == "SELF_PASS" || kind == "SELF_PLAY_PASS" || kind == "2"
    }

    public static func offersInAppRepay(purchaseKind: String?,
                                        virtualGoodsEnabled: Bool = ReleaseMoneyWriteSwitch.virtualGoodsEnabled) -> Bool {
        !isSelfPlayPass(purchaseKind) || virtualGoodsEnabled
    }
}
