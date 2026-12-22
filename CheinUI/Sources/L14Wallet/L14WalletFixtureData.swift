#if DEBUG
import CheinDesign
import CheinRoute
import Foundation

// DEBUG only. The fixture world's wallet (`handoff/fixtures/fixture-merchant-1224.json`): invoice titles, eligible
// orders, applications in every player state, the points ledger and two pages of withdrawals. Writes succeed locally
// and change the in-memory lists (apply adds an 开票中 application, cancel marks it 已撤回, titles add / edit / delete);
// nothing reaches a server.

/// The wallet pages' data in the fixture world. Roles come from the file's `roles` blocks: `member` / `leader` have
/// no withdrawals (`.empty`); `director` has one page; `merchant` has two pages covering every withdrawal status.
@MainActor
public final class L14WalletFixtureData: L14WalletData {
    /// More orders than this in one application answer `.tooMany` (as the source rule caps merges).
    static let mergeLimit = 20

    private(set) var titles: [L14WalletTitle]
    private(set) var groups: [L14WalletApplyGroup]
    private(set) var invoices: [L14WalletInvoice]
    let points: [L14WalletPoint]
    let withdrawalsFirst: [L14WalletWithdrawal]
    let withdrawalsMore: [L14WalletWithdrawal]
    private var nextID = 1

    public init(_ doc: CheinFixtureNode) {
        titles = doc.list("invoiceTitles").map { L14WalletFixtureData.title($0) }
        groups = doc.list("invoiceGroups").map { (g: CheinFixtureNode) -> L14WalletApplyGroup in
            L14WalletApplyGroup(
                id: g.str("id"),
                name: g.optStr("name"),
                blocked: g.bool("blocked"),
                orders: g.list("orders").map { L14WalletFixtureData.order($0) }
            )
        }
        invoices = doc.list("invoices").map { L14WalletFixtureData.invoice($0) }
        points = doc.list("points").map { (p: CheinFixtureNode) -> L14WalletPoint in
            L14WalletPoint(
                id: p.str("id"),
                reason: p.str("reason"),
                timeZH: p.str("timeZH", "—"),
                timeEN: p.str("timeEN", "—"),
                month: p.str("month"),
                delta: p.optInt("delta"),
                after: p.optInt("after")
            )
        }
        withdrawalsFirst = doc.list("withdrawals").map { L14WalletFixtureData.withdrawal($0) }
        withdrawalsMore = doc.list("withdrawalsMore").map { L14WalletFixtureData.withdrawal($0) }
    }

    // MARK: L14WalletData

    public var l14SignedIn: Bool { true }

    public func l14InvoiceOverview(manual: Bool) async -> CheinLoad<L14WalletOverview> {
        .loaded(L14WalletOverview(titles: titles, applyGroups: groups, invoices: invoices, pending: nil, missed: false))
    }

    public func l14InvoiceDetail(id: String) async -> CheinLoad<L14WalletInvoice> {
        guard let row = invoices.first(where: { $0.id == id }) else { return .failed(message: "loadFailed") }
        return .loaded(row)
    }

    public func l14ApplyInvoice(titleID: String, orderIDs: [String]) async -> L14WalletWrite {
        guard let title = titles.first(where: { $0.id == titleID }) else { return .rejected(code: nil) }
        guard orderIDs.count <= Self.mergeLimit else { return .tooMany }
        let wanted: Set<String> = Set(orderIDs)
        var picked: [L14WalletOrder] = []
        var issuer: String?
        for group in groups where !group.blocked {
            let hits: [L14WalletOrder] = group.orders.filter { wanted.contains($0.id) }
            if !hits.isEmpty, issuer == nil { issuer = group.name }
            picked.append(contentsOf: hits)
        }
        guard !picked.isEmpty else { return .rejected(code: nil) }
        groups = groups.compactMap { (group: L14WalletApplyGroup) -> L14WalletApplyGroup? in
            let left: [L14WalletOrder] = group.orders.filter { !wanted.contains($0.id) }
            if left.isEmpty { return nil }
            return L14WalletApplyGroup(id: group.id, name: group.name, blocked: group.blocked, orders: left)
        }
        let id: String = "fx-inv-new-\(nextID)"
        nextID += 1
        let row = L14WalletInvoice(
            id: id,
            status: "SUBMITTED",
            key: "ing",
            titleID: title.id,
            title: L14WalletTitle(id: title.id, company: title.company, name: title.name, masked: title.masked, isDefault: false),
            createdZH: "刚刚",
            createdEN: "Just now",
            issuer: issuer,
            orderCount: picked.count,
            orders: picked,
            total: picked.reduce(0) { $0 + $1.amount },
            invoiceNo: nil,
            issuedZH: nil,
            issuedEN: nil,
            reason: nil
        )
        invoices.insert(row, at: 0)
        return .done
    }

    public func l14SaveTitle(id: String?, company: Bool, name: String, taxNo: String?, isDefault: Bool) async -> L14WalletWrite {
        let trimmed: String = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .rejected(code: nil) }
        let existing: L14WalletTitle? = id.flatMap { key in titles.first { $0.id == key } }
        if id != nil, existing == nil { return .rejected(code: nil) }
        let masked: String?
        if let taxNo, !taxNo.isEmpty {
            masked = taxNo.count > 6 ? String(taxNo.prefix(2)) + "****" + String(taxNo.suffix(4)) : "****"
        } else {
            masked = company ? existing?.masked : nil
        }
        let titleID: String = existing?.id ?? "fx-title-new-\(nextID)"
        if existing == nil { nextID += 1 }
        let saved = L14WalletTitle(id: titleID, company: company, name: trimmed, masked: masked,
                                   isDefault: isDefault || titles.isEmpty)
        var next: [L14WalletTitle] = titles.map { (t: L14WalletTitle) -> L14WalletTitle in
            guard saved.isDefault, t.id != titleID else { return t }
            return L14WalletTitle(id: t.id, company: t.company, name: t.name, masked: t.masked, isDefault: false)
        }
        if let index = next.firstIndex(where: { $0.id == titleID }) {
            next[index] = saved
        } else {
            next.append(saved)
        }
        titles = next
        return .done
    }

    public func l14DeleteTitle(id: String) async -> L14WalletWrite {
        guard titles.contains(where: { $0.id == id }) else { return .rejected(code: nil) }
        titles.removeAll { $0.id == id }
        return .done
    }

    public func l14CancelInvoice(id: String) async -> L14WalletWrite {
        guard let index = invoices.firstIndex(where: { $0.id == id }) else { return .rejected(code: nil) }
        let row: L14WalletInvoice = invoices[index]
        guard row.status == "SUBMITTED" else { return .rejected(code: nil) }
        invoices[index] = L14WalletInvoice(
            id: row.id, status: "CANCELLED", key: "cancelled", titleID: row.titleID, title: row.title,
            createdZH: row.createdZH, createdEN: row.createdEN, issuer: row.issuer, orderCount: row.orderCount,
            orders: row.orders, total: row.total, invoiceNo: nil, issuedZH: nil, issuedEN: nil, reason: nil
        )
        return .done
    }

    public func l14Points() async -> CheinLoad<[L14WalletPoint]> {
        points.isEmpty ? .empty : .loaded(points)
    }

    /// `more: false` is the first page (`hasMore` while the file has a second page); `more: true` adds the second
    /// page and ends the list.
    public func l14Withdrawals(more: Bool) async -> CheinLoad<L14WalletWithdrawalPage> {
        if withdrawalsFirst.isEmpty && withdrawalsMore.isEmpty { return .empty }
        if more {
            return .loaded(L14WalletWithdrawalPage(rows: withdrawalsFirst + withdrawalsMore, hasMore: false, moreFailed: false))
        }
        return .loaded(L14WalletWithdrawalPage(rows: withdrawalsFirst, hasMore: !withdrawalsMore.isEmpty, moreFailed: false))
    }

    // MARK: Mapping

    nonisolated static func title(_ node: CheinFixtureNode) -> L14WalletTitle {
        L14WalletTitle(
            id: node.str("id"),
            company: node.bool("company"),
            name: node.str("name"),
            masked: node.optStr("masked"),
            isDefault: node.bool("isDefault")
        )
    }

    nonisolated static func order(_ node: CheinFixtureNode) -> L14WalletOrder {
        L14WalletOrder(id: node.str("id"), name: node.str("name"), amount: node.double("amount"))
    }

    nonisolated static func invoice(_ node: CheinFixtureNode) -> L14WalletInvoice {
        let orders: [L14WalletOrder] = node.list("orders").map { L14WalletFixtureData.order($0) }
        let titleID: String? = node.optStr("titleId")
        return L14WalletInvoice(
            id: node.str("id"),
            status: node.str("status", "SUBMITTED"),
            key: node.str("key", "ing"),
            titleID: titleID,
            title: L14WalletTitle(
                id: titleID ?? "",
                company: node.bool("company"),
                name: node.str("titleName"),
                masked: node.optStr("masked"),
                isDefault: false
            ),
            createdZH: node.str("createdZH"),
            createdEN: node.str("createdEN"),
            issuer: node.optStr("issuer"),
            orderCount: node.int("orderCount", orders.count),
            orders: orders,
            total: node.double("total", orders.reduce(0) { $0 + $1.amount }),
            invoiceNo: node.optStr("invoiceNo"),
            issuedZH: node.optStr("issuedZH"),
            issuedEN: node.optStr("issuedEN"),
            reason: node.optStr("reason")
        )
    }

    nonisolated static func withdrawal(_ node: CheinFixtureNode) -> L14WalletWithdrawal {
        L14WalletWithdrawal(
            id: node.str("id"),
            time: node.str("time", "—"),
            amount: node["amount"]?.doubleValue,
            status: node.int("status")
        )
    }
}
#endif
