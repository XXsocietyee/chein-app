import CheinRoute
import Foundation

/// Live data for the wallet lane (invoices, points ledger, withdrawal history).
///
/// The app registers a live implementation (`App/CheinDataL14WalletLive.swift`). When nothing is registered
/// (previews, CheinHost, tests) the pages keep their sample data.
///
/// Reads return `CheinLoad`. A `.failed` message is one of the `L14WalletFailure` codes when the page has a
/// dedicated state for it (signed out, feature off, no permission, unconfirmed write); any other text is a
/// plain load failure (the page's retry state).
@MainActor
public protocol L14WalletData: AnyObject {
    /// False for a guest. Pages that need an account show their signed-out state and the deferred sign-in.
    var l14SignedIn: Bool { get }

    /// Titles, eligible orders and applications in one read (source invoice entry). `manual` is the
    /// 查询结果 tap that rechecks an unconfirmed write.
    func l14InvoiceOverview(manual: Bool) async -> CheinLoad<L14WalletOverview>
    func l14InvoiceDetail(id: String) async -> CheinLoad<L14WalletInvoice>
    func l14ApplyInvoice(titleID: String, orderIDs: [String]) async -> L14WalletWrite
    /// `id` nil adds a title. `taxNo` nil keeps the saved tax ID (never hydrated from the masked value).
    func l14SaveTitle(id: String?, company: Bool, name: String, taxNo: String?, isDefault: Bool) async -> L14WalletWrite
    func l14DeleteTitle(id: String) async -> L14WalletWrite
    func l14CancelInvoice(id: String) async -> L14WalletWrite

    /// The whole points ledger (the source read is unpaged; the page reveals it 20 rows at a time).
    func l14Points() async -> CheinLoad<[L14WalletPoint]>
    /// First page when `more` is false, otherwise the next page. Returns everything loaded so far.
    func l14Withdrawals(more: Bool) async -> CheinLoad<L14WalletWithdrawalPage>
}

/// `CheinLoad.failed(message:)` codes with their own page state.
public enum L14WalletFailure {
    public static let signedOut = "signed-out"
    public static let unavailable = "unavailable"
    public static let noPermission = "no-permission"
    /// An earlier write is not confirmed yet; the page shows its 查询结果 banner.
    public static let unknown = "unknown"
}

public struct L14WalletTitle: Sendable, Equatable {
    public let id: String
    public let company: Bool
    public let name: String
    public let masked: String?
    public let isDefault: Bool

    public init(id: String, company: Bool, name: String, masked: String?, isDefault: Bool) {
        self.id = id
        self.company = company
        self.name = name
        self.masked = masked
        self.isDefault = isDefault
    }
}

public struct L14WalletOrder: Sendable, Equatable {
    public let id: String
    public let name: String
    /// The English page's name: the same server title, but our own English word when the server sent none.
    public let nameEN: String
    public let amount: Double

    public init(id: String, name: String, nameEN: String? = nil, amount: Double) {
        self.id = id
        self.name = name
        self.nameEN = nameEN ?? name
        self.amount = amount
    }
}

public struct L14WalletInvoice: Sendable, Equatable {
    public let id: String
    /// Server status (`SUBMITTED`, `ISSUED`, `REJECTED`, `CANCELLED`, `PAUSED`; in-flight states read `SUBMITTED`).
    public let status: String
    /// Player state: `ing`, `paused`, `issued`, `rejected`, `cancelled`.
    public let key: String
    public let titleID: String?
    public let title: L14WalletTitle
    public let createdZH: String
    public let createdEN: String
    public let issuer: String?
    public let orderCount: Int
    public let orders: [L14WalletOrder]
    public let total: Double
    public let invoiceNo: String?
    public let issuedZH: String?
    public let issuedEN: String?
    public let reason: String?

    public init(id: String, status: String, key: String, titleID: String?, title: L14WalletTitle,
                createdZH: String, createdEN: String, issuer: String?, orderCount: Int, orders: [L14WalletOrder],
                total: Double, invoiceNo: String?, issuedZH: String?, issuedEN: String?, reason: String?) {
        self.id = id
        self.status = status
        self.key = key
        self.titleID = titleID
        self.title = title
        self.createdZH = createdZH
        self.createdEN = createdEN
        self.issuer = issuer
        self.orderCount = orderCount
        self.orders = orders
        self.total = total
        self.invoiceNo = invoiceNo
        self.issuedZH = issuedZH
        self.issuedEN = issuedEN
        self.reason = reason
    }
}

/// One 开票单位 section of 申请开票. `blocked` is the trailing 暂不可申请 group (no opened issuer).
public struct L14WalletApplyGroup: Sendable, Equatable {
    public let id: String
    public let name: String?
    public let blocked: Bool
    public let orders: [L14WalletOrder]

    public init(id: String, name: String?, blocked: Bool, orders: [L14WalletOrder]) {
        self.id = id
        self.name = name
        self.blocked = blocked
        self.orders = orders
    }
}

public struct L14WalletOverview: Sendable, Equatable {
    public let titles: [L14WalletTitle]
    public let applyGroups: [L14WalletApplyGroup]
    public let invoices: [L14WalletInvoice]
    /// Kind of an unconfirmed earlier write (`apply`, `saveTitle`, `deleteTitle`, `cancel`), or nil.
    public let pending: String?
    /// A manual recheck that still could not find the unconfirmed write (source 暂未查到这次申请).
    public let missed: Bool

    public init(titles: [L14WalletTitle], applyGroups: [L14WalletApplyGroup], invoices: [L14WalletInvoice], pending: String?, missed: Bool) {
        self.titles = titles
        self.applyGroups = applyGroups
        self.invoices = invoices
        self.pending = pending
        self.missed = missed
    }
}

public enum L14WalletWrite: Sendable, Equatable {
    case done
    /// The server refused it (nothing changed). `code` is the server reason when known.
    case rejected(code: String?)
    /// More orders than one application may merge.
    case tooMany
    /// Sent, outcome not confirmed. The page must not offer a second send.
    case unknown
    case signedOut
    case failed
}

public struct L14WalletPoint: Sendable, Equatable {
    public let id: String
    public let reason: String
    public let timeZH: String
    public let timeEN: String
    /// `yyyy-MM`, or empty when the time is unreadable.
    public let month: String
    /// Signed change, nil when the source row has none.
    public let delta: Int?
    /// Balance after the change, nil when unknown (never shown as zero).
    public let after: Int?

    public init(id: String, reason: String, timeZH: String, timeEN: String, month: String, delta: Int?, after: Int?) {
        self.id = id
        self.reason = reason
        self.timeZH = timeZH
        self.timeEN = timeEN
        self.month = month
        self.delta = delta
        self.after = after
    }
}

public struct L14WalletWithdrawal: Sendable, Equatable {
    public let id: String
    public let time: String
    /// Received amount, nil when the source has none (shown as a dash).
    public let amount: Double?
    /// 0 processing, 1 succeeded, 2 failed and refunded, 3 unconfirmed.
    public let status: Int

    public init(id: String, time: String, amount: Double?, status: Int) {
        self.id = id
        self.time = time
        self.amount = amount
        self.status = status
    }
}

public struct L14WalletWithdrawalPage: Sendable, Equatable {
    public let rows: [L14WalletWithdrawal]
    public let hasMore: Bool
    /// True when the load-more read failed; `rows` still holds what was already loaded.
    public let moreFailed: Bool

    public init(rows: [L14WalletWithdrawal], hasMore: Bool, moreFailed: Bool) {
        self.rows = rows
        self.hasMore = hasMore
        self.moreFailed = moreFailed
    }
}
