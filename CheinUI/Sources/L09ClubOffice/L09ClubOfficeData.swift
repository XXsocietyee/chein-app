import CheinDesign
import CheinRoute
import SwiftUI

// MARK: - Live data seam for `club-workbench` and `club-settlement`
//
// The app registers `L09ClubOfficeLive` (App/CheinDataL09ClubOfficeLive.swift) built from `AppSession` and the same
// Core readers the old screens used (owned clubs, `/api/club/settlement/mine`, `/api/club/settlement/summary`,
// the club direct ledger and `/api/wallet/stages`). When nothing is registered (previews, CheinHost, tests) the
// pages keep the prototype sample data and states.

/// One club the signed-in account owns (or can settle for).
public struct L09OwnedClub: Sendable, Equatable, Identifiable {
    public let id: Int
    public let name: String
    /// The club's member count when the read carries it (主理人 · n 名成员 on the picker).
    public let memberCount: Int?
    /// The club's logo address, when the read carries one.
    public let logoURL: String?
    /// Waiting join requests (· n 条入会申请); nil when the read does not say.
    public let pendingRequests: Int?

    public init(id: Int, name: String, memberCount: Int? = nil, logoURL: String? = nil, pendingRequests: Int? = nil) {
        self.id = id
        self.name = name
        self.memberCount = memberCount
        self.logoURL = logoURL
        self.pendingRequests = pendingRequests
    }
}

/// One 各主题结算 row. Every text is the server's; the app never computes an amount.
public struct L09LiveTopic: Sendable, Equatable, Identifiable {
    public let id: Int
    public let name: String
    /// nil when the server marks the amount unverified (待核验).
    public let amountText: String?
    public let originalAmountText: String
    public let executedAdjustmentText: String
    public let netAmountText: String
    public let arrivedText: String
    public let paidText: String
    /// `settled`, `pending` or `void`.
    public let status: String

    public init(id: Int, name: String, amountText: String?, originalAmountText: String, executedAdjustmentText: String,
                netAmountText: String, arrivedText: String, paidText: String, status: String) {
        self.id = id
        self.name = name
        self.amountText = amountText
        self.originalAmountText = originalAmountText
        self.executedAdjustmentText = executedAdjustmentText
        self.netAmountText = netAmountText
        self.arrivedText = arrivedText
        self.paidText = paidText
        self.status = status
    }
}

/// One 各场次结算 row (session money paid straight to the owner).
public struct L09LiveSession: Sendable, Equatable, Identifiable {
    public var id: Int { activityID }
    public let activityID: Int
    public let name: String
    public let dateText: String
    public let netText: String
    public let payeeText: String
    public let grossText: String?
    public let feeText: String?
    public let feeRateText: String?
    public let merchantFeeText: String?

    public init(activityID: Int, name: String, dateText: String, netText: String, payeeText: String,
                grossText: String?, feeText: String?, feeRateText: String?, merchantFeeText: String?) {
        self.activityID = activityID
        self.name = name
        self.dateText = dateText
        self.netText = netText
        self.payeeText = payeeText
        self.grossText = grossText
        self.feeText = feeText
        self.feeRateText = feeRateText
        self.merchantFeeText = merchantFeeText
    }
}

/// `/api/club/settlement/summary` for one club, in the lane's own shape.
public struct L09LiveSummary: Sendable, Equatable {
    public let settledAmountText: String?
    public let unverifiedCount: Int
    public let topics: [L09LiveTopic]
    public let sessions: [L09LiveSession]
    public let isOwner: Bool
    public let personal: Bool

    public var isEmpty: Bool { topics.isEmpty && sessions.isEmpty }

    public init(settledAmountText: String?, unverifiedCount: Int, topics: [L09LiveTopic], sessions: [L09LiveSession],
                isOwner: Bool, personal: Bool) {
        self.settledAmountText = settledAmountText
        self.unverifiedCount = unverifiedCount
        self.topics = topics
        self.sessions = sessions
        self.isOwner = isOwner
        self.personal = personal
    }
}

/// One 俱乐部直接付款 (direct ledger) row.
public struct L09LiveLedgerRow: Sendable, Equatable, Identifiable {
    public let id: Int
    public let redemptionID: Int
    public let amountText: String
    /// `OPEN`, `SETTLED`, `VOID`, `REFUND_DUE` or `REFUNDED`.
    public let status: String
    public let claimNumber: String?
    public let voucher: String?
    public let timeText: String

    public init(id: Int, redemptionID: Int, amountText: String, status: String, claimNumber: String?, voucher: String?, timeText: String) {
        self.id = id
        self.redemptionID = redemptionID
        self.amountText = amountText
        self.status = status
        self.claimNumber = claimNumber
        self.voucher = voucher
        self.timeText = timeText
    }
}

/// One amount waiting in the complaint period, with the day it becomes withdrawable.
public struct L09LiveComplaintPeriod: Sendable, Equatable {
    public let amountText: String
    public let availableDate: String

    public init(amountText: String, availableDate: String) {
        self.amountText = amountText
        self.availableDate = availableDate
    }
}

/// `/api/wallet/stages` (资金) for the signed-in owner.
public struct L09LiveFunds: Sendable, Equatable {
    public let amountsKnown: Bool
    public let pendingText: String
    public let disputedText: String
    public let withdrawableText: String
    public let withdrawablePositive: Bool
    public let complaintPeriod: [L09LiveComplaintPeriod]

    public init(amountsKnown: Bool, pendingText: String, disputedText: String, withdrawableText: String,
                withdrawablePositive: Bool, complaintPeriod: [L09LiveComplaintPeriod]) {
        self.amountsKnown = amountsKnown
        self.pendingText = pendingText
        self.disputedText = disputedText
        self.withdrawableText = withdrawableText
        self.withdrawablePositive = withdrawablePositive
        self.complaintPeriod = complaintPeriod
    }
}

/// Live reads for the club office pages. Reads only: settlement moves no money here, and withdrawal is the
/// platform-support contact (never a bank form).
@MainActor public protocol L09ClubOfficeData: AnyObject {
    /// A signed-in account. Signed out, both pages show their signed-out state with the deferred sign-in.
    var l09SignedIn: Bool { get }
    /// Settlement opens only while the payout switch is on and the API is configured (as the old route did).
    var l09SettlementOpen: Bool { get }
    /// 联系平台客服提现 is drawn only while withdrawals are on.
    var l09WithdrawalOpen: Bool { get }
    /// The clubs the account owns (`club-workbench`).
    func l09OwnedClubs() async -> CheinLoad<[L09OwnedClub]>
    /// `/api/club/settlement/mine`.
    func l09SettlementClubs() async -> CheinLoad<[L09OwnedClub]>
    /// `/api/club/settlement/summary?clubId=&personal=1`.
    func l09SettlementSummary(clubID: Int) async -> CheinLoad<L09LiveSummary>
    /// The owner's 俱乐部直接付款 ledger for one club.
    func l09DirectLedger(clubID: Int) async -> CheinLoad<[L09LiveLedgerRow]>
    /// The owner's 资金 stages.
    func l09Funds() async -> CheinLoad<L09LiveFunds>
    /// The app's sign-in screen, shown as a sheet from the signed-out state.
    func l09SignInView() -> AnyView
    /// May this account create a club here (club-mine's `createEligibility()`)? Creating is China only.
    func l09ClubCreation() async -> L09ClubCreation
}

/// The answer of the club-creation check. `unknown`: the check failed or there is none; that is not `closed`.
public enum L09ClubCreation: Sendable, Equatable {
    case allowed
    case closed
    case unknown
}

public extension L09ClubOfficeData {
    func l09ClubCreation() async -> L09ClubCreation { .unknown }
}

/// 创建俱乐部 on the club office pages: never where creating is closed. Live, it waits for the check's answer;
/// a failed check keeps the entry. Without a provider (the review host) the sample entry stays.
enum L09CreateEntry {
    static func shows(_ answer: L09ClubCreation?, live: Bool) -> Bool {
        guard live else { return true }
        guard let answer else { return false }
        return answer != .closed
    }
}

/// `CheinLoad.failed(message:)` uses this message for a transport failure, so the page shows its offline state.
public enum L09LoadMessage {
    public static let offline = "l09.offline"
    /// The server refused the read for this role (or the account manages no club).
    public static let noPermission = "l09.no-permission"
    /// The page has no real club / member / registration to read.
    public static let missingParam = "l09.missing-param"
}

enum L09Live {
    @MainActor static var data: L09ClubOfficeData? { CheinData.resolve(L09ClubOfficeData.self) }

    static func chip(_ topic: L09LiveTopic) -> (CheinCopy, Bool) {
        if topic.status == "void" { return (CheinCopy(zh: "已作废", en: "Voided"), false) }
        if topic.status == "pending" { return (CheinCopy(zh: "待入账", en: "Pending credit"), false) }
        if topic.amountText == nil { return (CheinCopy(zh: "待核验", en: "Pending verification"), false) }
        return (CheinCopy(zh: "已入账", en: "Credited"), true)
    }

    static func server(_ text: String) -> CheinCopy {
        CheinCopy(zh: text, en: text)
    }

    /// A live topic in the page's card shape. The sheet lists only the server's lines (no sample fee or number).
    static func topic(_ topic: L09LiveTopic) -> L09SettlementTopic {
        let badge: (CheinCopy, Bool) = L09Live.chip(topic)
        // An unverified amount has no number; the 待核验 chip says why.
        let amount: String = topic.amountText ?? "—"
        return L09SettlementTopic(
            name: server(topic.name),
            amount: amount,
            lines: [
                L09SettlementLine(key: CheinCopy(zh: "原始应结", en: "Original amount due"), value: server(topic.originalAmountText)),
                L09SettlementLine(key: CheinCopy(zh: "已执行调整", en: "Adjustment applied"), value: server(topic.executedAdjustmentText)),
                L09SettlementLine(key: CheinCopy(zh: "核算净额", en: "Net amount"), value: server(topic.netAmountText)),
                L09SettlementLine(key: server(topic.arrivedText))
            ],
            paid: L09SettlementLine(key: server(topic.paidText)),
            showPaid: topic.status == "void" || topic.amountText == nil,
            chip: badge.0,
            ok: badge.1,
            creditNo: nil,
            live: true
        )
    }

    static func ledgerStatus(_ status: String) -> CheinCopy {
        switch status {
        case "OPEN": return CheinCopy(zh: "待结清", en: "To settle")
        case "SETTLED": return CheinCopy(zh: "已结清", en: "Settled")
        case "VOID": return CheinCopy(zh: "核销已撤销", en: "Redemption revoked")
        case "REFUND_DUE": return CheinCopy(zh: "待退回", en: "To refund")
        case "REFUNDED": return CheinCopy(zh: "已退回", en: "Refunded")
        default: return server(status)
        }
    }

    static func ledger(_ row: L09LiveLedgerRow) -> L09SettlementLedger {
        L09SettlementLedger(
            number: String(row.redemptionID),
            record: row.claimNumber ?? "—",
            voucher: row.voucher ?? "—",
            amount: row.amountText,
            status: ledgerStatus(row.status)
        )
    }

    static func session(_ row: L09LiveSession) -> L09SettlementSession {
        let rate: String = row.feeRateText ?? ""
        return L09SettlementSession(
            name: server(row.name),
            net: row.netText,
            date: server(row.dateText),
            gross: row.grossText ?? "—",
            feeLabel: rate.isEmpty
                ? CheinCopy(zh: "平台服务费", en: "Platform service fee")
                : CheinCopy(zh: "平台服务费 \(rate)", en: "Platform service fee \(rate)"),
            feeText: row.feeText ?? "—",
            merchant: row.merchantFeeText ?? "—",
            payee: server(row.payeeText)
        )
    }
}

/// Signed-out state shared by both live pages: one forward action that opens the app's sign-in.
struct L09SignedOutStatus: View {
    let detail: CheinCopy
    let onSignIn: () -> Void

    var body: some View {
        OfficeStatus(
            symbol: "person",
            title: CheinCopy(zh: "登录后查看", en: "Sign in to view"),
            detail: detail,
            actionTitle: CheinCopy(zh: "登录", en: "Sign in"),
            hugAction: true,
            action: onSignIn
        )
    }
}
