import Foundation

/// Source utils/order-status.js facts that the shared lifecycle summary does not read.
/// Display only: no request, cancellation, refund or verification is derived from these.
public struct ParticipationParityFacts: Equatable {
    public let activityCancelTime: String?
    public let firstSuccessfulScanAt: String?
    /// QA-584: server `playStartedAt` (newest one-tap run of a self-play pass); started yes / no only.
    public let playStartedAt: String?
    public let selfPlayPass: Bool
    /// isFreeOrder: explicit zero totalAmount and payableAmount, and no non-zero point/WeChat payment.
    public let isFree: Bool
    public init(raw: PlayWireValue) {
        func moment(_ value: PlayWireValue) -> String? {
            if let text = ParticipationRecord.text(value) { return text }
            if let number = value.integer, number > 0 { return String(number) }
            return nil
        }
        let activity = raw["cmsActivity"]
        activityCancelTime = activity.object == nil ? nil : moment(activity["cancelTime"])
        if raw["firstSuccessfulScanAt"].integer == 0 {
            firstSuccessfulScanAt = "0"
        } else {
            firstSuccessfulScanAt = moment(raw["firstSuccessfulScanAt"])
        }
        playStartedAt = ParticipationRecord.text(raw["playStartedAt"])
        selfPlayPass = Self.isSelfPlayPass(raw)
        func zero(_ value: PlayWireValue) -> Bool {
            switch value {
            case .integer(let number): return number == 0
            case .number(let number): return number == 0
            case .string(let text):
                let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
                return !trimmed.isEmpty && Double(trimmed) == 0
            default: return false
            }
        }
        func absentOrZero(_ value: PlayWireValue) -> Bool { value == .null || zero(value) }
        isFree = zero(raw["totalAmount"]) && zero(raw["payableAmount"])
            && absentOrZero(raw["pointPaymentAmount"]) && absentOrZero(raw["wechatPaymentAmount"])
    }

    /// order-status.js isSelfPlayPass. A present purchase kind wins. Ticket id 0 stays 0 and is not a ticket.
    static func isSelfPlayPass(_ raw: PlayWireValue) -> Bool {
        let kind = raw["purchaseKind"]
        let kindPresent: Bool
        switch kind {
        case .null: kindPresent = false
        case .string(let text): kindPresent = !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        default: kindPresent = true
        }
        if kindPresent { return kind.tolerantInteger == 2 }
        let ticket = raw["ticketId"].tolerantInteger
        let noTicket = ticket == nil || ticket == 0
        let expires = raw["expiresAt"].text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return raw["ownerType"].tolerantInteger == 1 && noTicket && !expires.isEmpty
    }
}

/// Source mycanyu/mycanyuinfo status: summarizeOrderState with its activity-cancel,
/// paid-first-scan and free-order rules. The shared order summary stays unchanged.
public struct ParticipationStatus: Equatable {
    public let state: OrderLifecycleState
    public let activityCancelled: Bool
    /// Unused self-play pass: state stays notStarted, and the label is 可使用.
    public let passReady: Bool
    public init(state: OrderLifecycleState, activityCancelled: Bool, passReady: Bool = false) {
        self.state = state
        self.activityCancelled = activityCancelled
        self.passReady = passReady
    }
    public var labelKey: String {
        if activityCancelled { return "playerJourney.parity.state.activityCancelled" }
        if passReady { return "orderLifecycle.state.passReady" }
        return "orderLifecycle.state." + state.rawValue
    }
    public enum Tone: Equatable { case info, success, warning, neutral }
    /// List: not started info, in progress success, else neutral. Detail also marks pending/refunding.
    public func tone(detail: Bool) -> Tone {
        switch state {
        case .notStarted: return .info
        case .inProgress: return .success
        case .pendingPayment, .refunding: return detail && !activityCancelled ? .warning : .neutral
        default: return .neutral
        }
    }
}

public extension ParticipationRecord {
    func participationStatus(now: Date = Date()) -> ParticipationStatus {
        let base = order.summary(now: now).state
        switch base {
        case .manualRefund, .refunding, .refunded: return .init(state: base, activityCancelled: false)
        default: break
        }
        if OrderLifecycleTime.date(parity.activityCancelTime) != nil { return .init(state: .cancelled, activityCancelled: true) }
        guard order.registrationStatus == 2 else { return .init(state: base, activityCancelled: false) }
        func plain(_ state: OrderLifecycleState) -> ParticipationStatus { .init(state: state, activityCancelled: false) }
        if order.verificationStatus == 1 { return plain(.completed) }
        if order.paymentStatus == 2, OrderLifecycleTime.date(parity.firstSuccessfulScanAt) != nil { return plain(.completed) }
        if !parity.isFree, order.refundable == false { return plain(.nonRefundable) }
        let start = OrderLifecycleTime.date(order.ownerStartDate)
        let end = OrderLifecycleTime.date(order.ownerEndDate) ?? start
        if let end, now > end { return plain(.completed) }
        if let start, now < start { return plain(.notStarted) }
        if parity.selfPlayPass, OrderLifecycleTime.date(parity.firstSuccessfulScanAt) == nil {
            // QA-584: started with one tap reads 进行中, not 可使用 (display only, as this whole status).
            if OrderLifecycleTime.date(parity.playStartedAt) != nil { return plain(.inProgress) }
            return ParticipationStatus(state: .notStarted, activityCancelled: false, passReady: true)
        }
        return plain(.inProgress)
    }
    /// 自由探索 / 城市定向 / 线下活动, the same rule as the source modeText.
    var modeKey: String { isFreeExplore ? "playerJourney.freeExplore" : isTopic ? "playerJourney.route" : "playerJourney.activity" }
}

public extension ParticipationFilter {
    /// Client-side tab filtering over one read, using the source participation status.
    func matches(_ value: ParticipationRecord, now: Date = Date()) -> Bool {
        self == .all || value.participationStatus(now: now).state.rawValue == rawValue
    }
    var emptyTitleKey: String { self == .all ? "playerJourney.empty" : "playerJourney.parity.filteredEmpty" }
    var emptyDetailKey: String { self == .all ? "playerJourney.parity.emptyDetail" : "playerJourney.parity.filteredEmptyDetail" }
}

public extension ParticipationDetail {
    /// Source canCancel: pending payment, or canRequestOrderRefund. Visibility only; the action
    /// still opens the existing reviewed order lifecycle screen and never dispatches here.
    func sourceCanCancel(now: Date = Date()) -> Bool {
        guard !needsModification else { return false }
        let status = record.participationStatus(now: now)
        if status.state == .pendingPayment, !status.activityCancelled { return true }
        let order = record.order
        let base = order.summary(now: now).state
        return base != .manualRefund && base != .refunding && base != .refunded
            && order.manualRefundCaseStatus?.isEmpty != false
            && order.registrationStatus == 2 && order.paymentStatus == 2
            && order.verificationStatus != 1 && order.refundable == true
    }
    /// 联系客服 falls back whenever self-service cancellation is unavailable (except 需修改).
    func showsContactService(now: Date = Date()) -> Bool { !sourceCanCancel(now: now) && !needsModification }
    /// Unknown statistics stay an em dash. A literal zero stays "0".
    var pendingText: String { pending.map(String.init) ?? "—" }
    var verifiedText: String { verified.map(String.init) ?? "—" }
    var totalText: String { total.map(String.init) ?? "—" }
}

/// Source list/detail load-failure copy. Server prose stays verbatim; local fallbacks are keys.
public struct ParticipationLoadIssue: Equatable {
    /// `gone`: K50 mycanyuinfo, MP participation-detail `readFailure` — 403 / 404 or 无权查看该报名信息 / 报名记录不存在
    /// is 链接已失效 · 返回, not a retryable load failure. Detail reads only.
    public enum Kind: Equatable { case signIn, notConfigured, failed, gone }
    public let kind: Kind
    public let serverMessage: String?
    public let fallbackKey: String
    public let isDetail: Bool
    public init(_ error: Error, detail: Bool) {
        isDetail = detail
        let prefix = detail ? "playerJourney.parity.detail." : "playerJourney.parity.list."
        if error as? APIError == .unauthorized { kind = .signIn; serverMessage = nil; fallbackKey = "playerJourney.login"; return }
        if error as? APIError == .notConfigured { kind = .notConfigured; serverMessage = nil; fallbackKey = "playerJourney.notConfigured"; return }
        if detail, Self.isGoneRecord(error) {
            kind = .gone; serverMessage = nil; fallbackKey = "playerJourney.parity.detail.gone"; return
        }
        kind = .failed
        if let failure = error as? PlayerJourneyFailure {
            serverMessage = failure.message; fallbackKey = prefix + "rejected"
        } else if error as? APIError == .malformedResponse {
            serverMessage = nil; fallbackKey = prefix + (detail ? "malformed" : "rejected")
        } else if case .httpStatus(_)? = error as? APIError {
            serverMessage = nil; fallbackKey = prefix + (detail ? "rejected" : "unavailable")
        } else {
            serverMessage = nil; fallbackKey = "playerJourney.parity.network"
        }
    }
    public var titleKey: String {
        switch kind {
        case .signIn: return "playerJourney.login"
        case .notConfigured: return "playerJourney.notConfigured"
        case .failed: return isDetail ? "playerJourney.parity.detailFailed" : "playerJourney.parity.listFailed"
        case .gone: return "playerJourney.parity.detail.gone"
        }
    }
    /// MP `GONE_RECORD_MSG = /无权查看该报名信息|报名记录不存在/` plus HTTP or business 403 / 404.
    static func isGoneRecord(_ error: Error) -> Bool {
        switch error as? APIError {
        case .httpStatus(let code)?, .businessCode(let code)?: return code == 403 || code == 404
        default: break
        }
        guard let failure = error as? PlayerJourneyFailure else { return false }
        if let code = failure.code, code == 403 || code == 404 { return true }
        let message = failure.message ?? ""
        return message.contains("无权查看该报名信息") || message.contains("报名记录不存在")
    }
}
