import Foundation

/// G2-wp-money WP-03: 「认领已有门店」 (mini-program `pages/merchant/components/merchant-claim-sheet` and
/// `pages/merchant/utils/merchant-claim.js`). Pure rules: validation order, the four status states and the submit
/// failure copy. Every message is a `Localizable` key whose zh-Hans value is the mini-program text verbatim.
public enum MerchantClaimFlow {
    public static let maxProofs = 10

    /// MP `describe(rows)`: approved > pending > the latest rejected; nothing else is `none` (the form).
    public enum State: Equatable, Sendable {
        case none
        case pending
        case approved
        /// nil reason shows 「审核未通过，未填写具体原因」.
        case rejected(reason: String?)

        public var titleKey: String? {
            switch self {
            case .none: return nil
            case .pending: return "merchantClaim.pending.title"
            case .approved: return "merchantClaim.approved.title"
            case .rejected: return "merchantClaim.rejected.title"
            }
        }
        public var descriptionKey: String? {
            switch self {
            case .none: return nil
            case .pending: return "merchantClaim.pending.desc"
            case .approved: return "merchantClaim.approved.desc"
            case .rejected: return "merchantClaim.rejected.desc"
            }
        }
    }

    public static func describe(_ rows: [MerchantClaimStatusItem]) -> State {
        func latest(_ status: String) -> MerchantClaimStatusItem? {
            rows.filter { $0.status == status }.max { $0.id < $1.id }
        }
        if latest("APPROVED") != nil { return .approved }
        if latest("PENDING") != nil { return .pending }
        if let rejected = latest("REJECTED") {
            let reason = rejected.auditReason?.trimmingCharacters(in: .whitespacesAndNewlines)
            return .rejected(reason: reason?.isEmpty == false ? reason : nil)
        }
        return .none
    }

    public struct Form: Equatable, Sendable {
        public var merchantID: Int?
        public var contactName = ""
        public var contactPhone = ""
        public var statement = ""
        public var proofURLs: [String] = []
        public init(merchantID: Int? = nil, contactName: String = "", contactPhone: String = "", statement: String = "", proofURLs: [String] = []) {
            self.merchantID = merchantID; self.contactName = contactName; self.contactPhone = contactPhone
            self.statement = statement; self.proofURLs = proofURLs
        }

        private func trimmed(_ text: String) -> String { text.trimmingCharacters(in: .whitespacesAndNewlines) }
        public var proofs: [String] { proofURLs.map(trimmed).filter { !$0.isEmpty } }

        /// MP `validate(form)`: the first problem, as a `Localizable` key; nil when the form can be sent.
        public func problemKey() -> String? {
            guard let merchantID, merchantID > 0 else { return "merchantClaim.error.pickStore" }
            let name = trimmed(contactName)
            if name.isEmpty { return "merchantClaim.error.contactName" }
            if name.count > 64 { return "merchantClaim.error.contactNameLong" }
            if trimmed(contactPhone).range(of: #"^[0-9+\-\s]{6,32}$"#, options: .regularExpression) == nil {
                return "merchantClaim.error.contactPhone"
            }
            if trimmed(statement).count > 1000 { return "merchantClaim.error.statementLong" }
            if proofs.isEmpty { return "merchantClaim.error.proofRequired" }
            if proofs.count > MerchantClaimFlow.maxProofs { return "merchantClaim.error.proofTooMany" }
            if proofs.contains(where: { $0.count > 255 }) { return "merchantClaim.error.proofURLLong" }
            return nil
        }

        public func submitDTO(requestID: String) -> MerchantClaimSubmitDTO? {
            guard problemKey() == nil, let merchantID, !requestID.isEmpty else { return nil }
            return MerchantClaimSubmitDTO(merchantId: merchantID, requestId: requestID, contactName: trimmed(contactName),
                                          contactPhone: trimmed(contactPhone), statement: trimmed(statement), proofs: proofs)
        }
    }

    /// MP `newRequestId`: `mc-<time36>-<rand36>`, well under the backend's 64 characters. A new id is minted whenever
    /// the form content changes (the backend answers IDEMPOTENCY_CONFLICT for the same id with other content).
    public static func newRequestID(now: Date = Date(), random: UInt32 = UInt32.random(in: 0..<1_000_000_000)) -> String {
        "mc-" + String(Int64(now.timeIntervalSince1970 * 1000), radix: 36) + "-" + String(random, radix: 36)
    }

    /// MP `submitErrorMessage`: the server sentence when there is one, else the code's copy, else 提交失败，请稍后重试.
    public enum SubmitFailure: Equatable, Sendable {
        case sentence(String)
        case key(String)
    }

    public static func submitFailure(_ error: Error) -> SubmitFailure {
        if let refusal = error as? MPGapServerRefusal {
            let message = refusal.message?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if !message.isEmpty { return .sentence(message) }
            switch refusal.code {
            case 400: return .key("merchantClaim.error.incomplete")
            case 401: return .key("merchantClaim.error.signIn")
            case 404: return .key("merchantClaim.error.accountMissing")
            default: return .key("merchantClaim.error.submitFailed")
            }
        }
        if let api = error as? APIError {
            switch api {
            case .unauthorized: return .key("merchantClaim.error.signIn")
            case .httpStatus, .businessCode, .malformedResponse: return .key("merchantClaim.error.submitFailed")
            case .notConfigured, .invalidConfiguration, .invalidRequest: return .key("merchantClaim.error.submitFailed")
            }
        }
        return .key("merchantClaim.error.network")
    }
}
