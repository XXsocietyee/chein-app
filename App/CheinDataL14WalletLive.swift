import CheinRoute
import Foundation
import L14Wallet

/// Live data for the wallet lane (CheinUI `L14Wallet`): 我的发票 / 申请开票 / 发票详情 / 发票抬头 / 抬头编辑,
/// 积分明细 and 提现记录. Built from the same session readers the retired screens used:
/// - invoices: `AppSession.makeInvoiceLaunchPresentation()` (InvoiceLaunchCoordinator: journalled writes, recovery);
/// - points: `PassMarketPointsBridge` commerce reader, `api/points/list` (`WalletLedgerView(kind: .assetPoints)`);
/// - withdrawals: `AppSession.walletHistoryReader` through `WithdrawalHistoryCoordinator` (`WithdrawalHistoryView`).
/// No new endpoints; every write goes through the existing coordinator, which persists the original request first.
@MainActor
final class L14WalletLive: L14WalletData {
    private weak var session: AppSession?
    private var withdrawalHistory: (identity: String, coordinator: WithdrawalHistoryCoordinator)?

    init(session: AppSession) {
        self.session = session
    }

    var l14SignedIn: Bool { session?.account != nil }

    // MARK: Invoices

    private func invoiceModel() -> InvoiceLaunchPresentation? {
        session?.makeInvoiceLaunchPresentation()
    }

    /// Page-level failure for a presentation issue (`InvoiceLaunchPresentation.fail`).
    private func failure(_ issue: String?) -> String {
        switch issue {
        case "session": return L14WalletFailure.signedOut
        case "unavailable": return L14WalletFailure.unavailable
        case "unknown", "storage": return L14WalletFailure.unknown
        default: return "loadFailed"
        }
    }

    func l14InvoiceOverview(manual: Bool) async -> CheinLoad<L14WalletOverview> {
        guard l14SignedIn else { return .failed(message: L14WalletFailure.signedOut) }
        guard let model = invoiceModel() else { return .failed(message: L14WalletFailure.unavailable) }
        await model.refresh(manual: manual)
        if let issue = model.issue, issue != "loadFailed" {
            return .failed(message: failure(issue))
        }
        guard let overview = model.overview else {
            return .failed(message: failure(model.issue))
        }
        return .loaded(overviewValue(overview, unresolved: model.unresolved, missed: model.recheckMissed))
    }

    func l14InvoiceDetail(id: String) async -> CheinLoad<L14WalletInvoice> {
        guard l14SignedIn else { return .failed(message: L14WalletFailure.signedOut) }
        guard let number = Int64(id), number > 0 else { return .empty }
        guard let model = invoiceModel() else { return .failed(message: L14WalletFailure.unavailable) }
        // QA-180: `loadDetail` also returns without a detail and without an issue when its read was overtaken (a
        // newer detail intent, an overview still holding the presentation) or its view task was cancelled. That is
        // not a failed read: the 200 reply was never looked at. It used to map to "loadFailed", the page's generic
        // 发票详情没有加载出来. Read again once; a cancelled task leaves the page loading for its next appearance.
        for _ in 0..<2 {
            await model.loadDetail(number)
            if let detail = model.detail, detail.id == number {
                return .loaded(invoiceValue(detail))
            }
            if let issue = model.issue { return .failed(message: failure(issue)) }
            if Task.isCancelled { return .loading }
        }
        return .failed(message: "loadFailed")
    }

    func l14ApplyInvoice(titleID: String, orderIDs: [String]) async -> L14WalletWrite {
        guard l14SignedIn else { return .signedOut }
        guard let model = invoiceModel(), let title = Int64(titleID) else { return .failed }
        let orders: [Int64] = orderIDs.compactMap { Int64($0) }
        guard orders.count == orderIDs.count, !orders.isEmpty else { return .rejected(code: nil) }
        // The presentation needs the overview it gates writes on.
        if model.overview == nil { await model.refresh() }
        let ok = await model.apply(titleID: title, orderIDs: orders)
        return writeResult(ok, model: model)
    }

    func l14SaveTitle(id: String?, company: Bool, name: String, taxNo: String?, isDefault: Bool) async -> L14WalletWrite {
        guard l14SignedIn else { return .signedOut }
        guard let model = invoiceModel() else { return .failed }
        let titleID: Int64? = id.flatMap { Int64($0) }
        let draft: InvoiceLaunchTitleDraft
        do {
            draft = try InvoiceLaunchTitleDraft(id: titleID, titleType: company ? "COMPANY" : "PERSONAL",
                                                titleName: name, taxNo: company ? taxNo : nil, isDefault: isDefault)
        } catch {
            return .rejected(code: nil)
        }
        if model.overview == nil { await model.refresh() }
        let ok = await model.save(draft)
        return writeResult(ok, model: model)
    }

    func l14DeleteTitle(id: String) async -> L14WalletWrite {
        guard l14SignedIn else { return .signedOut }
        guard let model = invoiceModel(), let number = Int64(id) else { return .failed }
        if model.overview == nil { await model.refresh() }
        let ok = await model.delete(number)
        return writeResult(ok, model: model)
    }

    func l14CancelInvoice(id: String) async -> L14WalletWrite {
        guard l14SignedIn else { return .signedOut }
        guard let model = invoiceModel(), let number = Int64(id) else { return .failed }
        if model.overview == nil { await model.refresh() }
        let ok = await model.cancel(number)
        return writeResult(ok, model: model)
    }

    private func writeResult(_ ok: Bool, model: InvoiceLaunchPresentation) -> L14WalletWrite {
        if ok { return .done }
        if let notice = model.writeNotice {
            switch notice.kind {
            case .tooMany: return .tooMany
            case .unknown: return .unknown
            case .rejected: return .rejected(code: notice.code)
            }
        }
        if model.issue == "session" { return .signedOut }
        if model.unresolved { return .unknown }
        return .failed
    }

    private func overviewValue(_ overview: InvoiceLaunchOverview, unresolved: Bool, missed: Bool) -> L14WalletOverview {
        let groups: [L14WalletApplyGroup] = InvoiceLaunchApplyGroup.make(overview.eligibleOrders).map { group in
            let trimmed = group.name.trimmingCharacters(in: .whitespacesAndNewlines)
            let name: String? = trimmed.isEmpty || trimmed == InvoiceLaunchApplyPage.unknownDisplay ? nil : trimmed
            return L14WalletApplyGroup(id: group.id, name: name, blocked: group.blocked,
                                       orders: group.orders.map { orderValue($0) })
        }
        let pending: String? = overview.pending.map { $0.kind.rawValue } ?? (unresolved ? "unknown" : nil)
        return L14WalletOverview(
            titles: overview.titles.map { titleValue($0) },
            applyGroups: groups,
            invoices: overview.applications.map { invoiceValue($0) },
            pending: pending,
            missed: missed
        )
    }

    private func titleValue(_ title: InvoiceLaunchTitle) -> L14WalletTitle {
        L14WalletTitle(id: String(title.id), company: title.titleType == "COMPANY", name: title.titleName,
                       masked: title.taxNoMasked, isDefault: title.isDefault)
    }

    private func orderValue(_ order: InvoiceLaunchOrder) -> L14WalletOrder {
        L14WalletOrder(id: String(order.orderId),
                       name: invoiceLaunchOrderName(order, locale: Locale(identifier: "zh_Hans_CN")),
                       amount: double(order.amount))
    }

    private func invoiceValue(_ row: InvoiceLaunchApplication) -> L14WalletInvoice {
        let zh = Locale(identifier: "zh_Hans_CN")
        let en = Locale(identifier: "en_US")
        let key: String
        switch row.status.playerState {
        case .issuing: key = "ing"
        case .paused: key = "paused"
        case .issued: key = "issued"
        case .rejected: key = "rejected"
        case .cancelled: key = "cancelled"
        }
        // Only a plain SUBMITTED application can be withdrawn (InvoiceLaunchHistoryRules.canWithdraw).
        let status: String = row.status == .submitted ? "SUBMITTED" : row.status.labelKey
        let issuer = row.issuerName?.trimmingCharacters(in: .whitespacesAndNewlines)
        let issuedZH = invoiceLaunchLiveTime(row.issuedAt, locale: zh)
        let issuedEN = invoiceLaunchLiveTime(row.issuedAt, locale: en)
        let number = row.invoiceNo?.trimmingCharacters(in: .whitespacesAndNewlines)
        let reason = row.rejectReason?.trimmingCharacters(in: .whitespacesAndNewlines)
        return L14WalletInvoice(
            id: String(row.id),
            status: status,
            key: key,
            titleID: row.titleId.map { String($0) },
            title: L14WalletTitle(id: row.titleId.map { String($0) } ?? "", company: row.titleType == "COMPANY",
                                  name: row.titleName, masked: row.taxNoMasked, isDefault: false),
            createdZH: invoiceLaunchLiveTime(row.createTime, locale: zh),
            createdEN: invoiceLaunchLiveTime(row.createTime, locale: en),
            issuer: issuer?.isEmpty == false ? issuer : nil,
            orderCount: row.orderCount,
            orders: row.orders.map { orderValue($0) },
            total: double(row.totalAmount),
            invoiceNo: number?.isEmpty == false ? number : nil,
            issuedZH: issuedZH.isEmpty ? nil : issuedZH,
            issuedEN: issuedEN.isEmpty ? nil : issuedEN,
            reason: reason?.isEmpty == false ? reason : nil
        )
    }

    private func double(_ value: Decimal) -> Double {
        NSDecimalNumber(decimal: value).doubleValue
    }

    // MARK: Points

    func l14Points() async -> CheinLoad<[L14WalletPoint]> {
        guard let session, session.account != nil else { return .failed(message: L14WalletFailure.signedOut) }
        let reader: WalletCommerceReader = PassMarketPointsBridge.slot(for: session).commerce
        guard reader.isConfigured else { return .failed(message: "unavailable") }
        guard reader.scope != nil else { return .failed(message: L14WalletFailure.signedOut) }
        do {
            let page: WalletPage<WalletLedgerRow> = try await reader.read { service, token in
                try await service.ledger(.assetPoints, token: token)
            }
            // QA-150: the ledger is unpaged and each row formats two dates (a DateFormatter each), so map it off
            // the main actor; a long ledger used to freeze the UI while 积分明细 / 邀请与收益 loaded.
            let source = page.rows
            let rows: [L14WalletPoint] = await Task.detached(priority: .userInitiated) {
                var seen = Set<Int>()
                return source.filter { seen.insert($0.id).inserted }.map { Self.pointValue($0) }
            }.value
            return rows.isEmpty ? .empty : .loaded(rows)
        } catch {
            if (error as? APIError) == .unauthorized { return .failed(message: L14WalletFailure.signedOut) }
            return .failed(message: "loadFailed")
        }
    }

    /// QA-453: earning and using points happened to the player, so a row reads on the phone's clock (CheinZone rule 1)
    /// and stands under that month. Invoices and withdrawals are money statements and keep Beijing time (rule 3).
    nonisolated static func pointTime(_ raw: String?, zone: TimeZone = CheinZone.player) -> String {
        CheinZone.wallText((raw ?? "").trimmingCharacters(in: .whitespacesAndNewlines), in: zone)
    }

    nonisolated private static func pointValue(_ row: WalletLedgerRow) -> L14WalletPoint {
        let raw = pointTime(row.createTime)
        let chars = Array(raw)
        var month = ""
        if chars.count >= 7, chars[4] == "-", chars[0...3].allSatisfy({ $0.isNumber }), chars[5...6].allSatisfy({ $0.isNumber }) {
            month = String(chars[0...6])
        }
        var delta: Int?
        if let amount = row.changePoints {
            let magnitude = NSDecimalNumber(decimal: amount.value < 0 ? -amount.value : amount.value).intValue
            switch row.assetDirection {
            case .income: delta = magnitude
            case .expense: delta = -magnitude
            case .unknown: delta = NSDecimalNumber(decimal: amount.value).intValue
            }
        }
        let after: Int? = row.afterPoints.map { NSDecimalNumber(decimal: $0.value).intValue }
        let reason = (row.changeReason ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return L14WalletPoint(
            id: String(row.id),
            reason: reason.isEmpty ? cheinLiveText("chein.live.points.change") : reason,
            timeZH: raw.isEmpty ? "—" : WalletPointsShortTime.text(raw, locale: Locale(identifier: "zh_Hans_CN")),
            timeEN: raw.isEmpty ? "—" : WalletPointsShortTime.text(raw, locale: Locale(identifier: "en_US")),
            month: month,
            delta: delta,
            after: after
        )
    }

    // MARK: Withdrawals

    private func withdrawalCoordinator() -> WithdrawalHistoryCoordinator? {
        guard let session else { return nil }
        let identity = session.walletHistoryViewIdentity
        if let current = withdrawalHistory, current.identity == identity { return current.coordinator }
        let coordinator = WithdrawalHistoryCoordinator(reader: session.walletHistoryReader)
        withdrawalHistory = (identity, coordinator)
        return coordinator
    }

    func l14Withdrawals(more: Bool) async -> CheinLoad<L14WalletWithdrawalPage> {
        guard l14SignedIn, let coordinator = withdrawalCoordinator() else {
            return .failed(message: L14WalletFailure.signedOut)
        }
        if more {
            // LATE L14-1: 加载更多 while a pull reads the first page sends nothing and is no failure; the pull's
            // answer settles the page.
            if coordinator.phase == .loading { return .loading }
            await coordinator.loadMore()
            // A pull that started while this page was on its way answers for the page.
            if coordinator.phase == .loading { return .loading }
        } else {
            await coordinator.load()
        }
        switch coordinator.phase {
        case .ready:
            let rows: [L14WalletWithdrawal] = coordinator.rows.enumerated().map { index, row in
                withdrawalValue(row, index: index)
            }
            return .loaded(L14WalletWithdrawalPage(rows: rows, hasMore: coordinator.hasMore, moreFailed: more && coordinator.loadMoreFailed))
        case .empty:
            return .empty
        case .login:
            return .failed(message: L14WalletFailure.signedOut)
        case .denied:
            return .failed(message: L14WalletFailure.noPermission)
        case .unavailable:
            return .failed(message: L14WalletFailure.unavailable)
        case .idle, .loading, .failed:
            return .failed(message: "loadFailed")
        }
    }

    /// The server's `ums_member_withdrawal.status` is 0 待审核, 1 审核通过, 2 审核失败 (balance returned), 3 已打款
    /// (`UmsMemberWithdrawalServiceImpl.reviewWithdrawal` writes 1 or 2, `confirmPayout` 1 → 3). Core reads raw 1 as
    /// `.succeeded` and 3 as `.unknown` (`WithdrawalHistoryRow.status(_:)`), so `.succeeded` is an approved request
    /// whose money has not been paid yet: 处理中, never 已到账. A paid one stays 状态待确认 until Core reads 3.
    nonisolated static func withdrawalState(_ status: WithdrawalHistoryRow.Status) -> Int {
        switch status {
        case .processing, .succeeded: return 0
        case .failed: return 2
        case .unknown: return 3
        }
    }

    private func withdrawalValue(_ row: WithdrawalHistoryRow, index: Int) -> L14WalletWithdrawal {
        let status: Int = Self.withdrawalState(row.status)
        return L14WalletWithdrawal(
            id: row.id.map { String($0) } ?? "row-\(index)",
            time: row.createTime ?? "—",
            amount: row.receivedAmount.map { NSDecimalNumber(decimal: $0).doubleValue },
            status: status
        )
    }
}

/// The integrator calls this from the app root (not wired here: QuestifyApp.swift is integrator-owned).
@MainActor
enum L14WalletLiveRegistration {
    static func register(_ session: AppSession) {
        CheinData.register(L14WalletData.self, L14WalletLive(session: session))
    }
}
