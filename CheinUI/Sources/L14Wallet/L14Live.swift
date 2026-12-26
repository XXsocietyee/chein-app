import CheinDesign
import CheinRoute
import SwiftUI

/// Live data flow for the wallet pages. Every method here returns early when no `L14WalletData` is registered,
/// so previews and CheinHost keep the prototype's sample flow.
extension L14Session {
    static let l14LivePages: Set<String> = [
        "invoice-list", "invoice-apply", "invoice-detail", "invoice-titles", "invoice-title-edit",
        "points-history", "withdraw-history"
    ]

    /// States a live read may replace. Write outcomes (submitting, success, failed, max, cancel-pending) stay put.
    static let l14Settleable: Set<String> = [
        "loading", "error", "signed-out", "unavailable", "no-permission", "normal", "empty", "unknown", "no-title", "edit"
    ]

    /// Source `ORDER_CHANGED` codes (invoice-apply/index.js:7): the selection is stale, pick again.
    static let l14OrderChangedCodes: Set<String> = [
        "INVOICE_ORDER_NOT_ELIGIBLE", "INVOICE_ORDER_ALREADY_INVOICED", "INVOICE_STATE_CONFLICT"
    ]

    /// A live page opens on its skeleton until the first read settles it.
    static func liveEntryState(pageID: String, state: String, overviewLoaded: Bool) -> String {
        guard l14LivePages.contains(pageID), state == "normal" || state == "edit" else { return state }
        if pageID == "invoice-title-edit", overviewLoaded { return state }
        return "loading"
    }

    // MARK: State

    func l14ForceState(_ state: String) {
        guard !routes.isEmpty else { return }
        if state == "signed-out" { newTitleDraft = nil }
        var copy = routes
        copy[copy.count - 1].state = state
        routes = copy
    }

    private func l14Settle(_ state: String) {
        guard Self.l14Settleable.contains(route.state) else { return }
        if route.state != state { l14ForceState(state) }
    }

    private func l14FailureState(_ message: String) -> String {
        let page = route.pageID
        switch message {
        case L14WalletFailure.signedOut:
            return "signed-out"
        case L14WalletFailure.unavailable:
            return page.hasPrefix("invoice") ? "unavailable" : "error"
        case L14WalletFailure.noPermission:
            return page == "withdraw-history" ? "no-permission" : "error"
        case L14WalletFailure.unknown:
            switch page {
            case "invoice-list", "invoice-apply", "invoice-titles", "invoice-title-edit": return "unknown"
            default: return "error"
            }
        default:
            return "error"
        }
    }

    private func l14OverviewState(_ overview: L14WalletOverview) -> String {
        switch route.pageID {
        case "invoice-list":
            if overview.pending != nil { return "unknown" }
            return invoices.isEmpty ? "empty" : "normal"
        case "invoice-apply":
            if overview.pending == "apply" { return "unknown" }
            if applyGroups.isEmpty { return "empty" }
            return titles.isEmpty ? "no-title" : "normal"
        case "invoice-titles":
            if overview.pending == "saveTitle" || overview.pending == "deleteTitle" { return "unknown" }
            return titles.isEmpty ? "empty" : "normal"
        case "invoice-title-edit":
            if overview.pending == "saveTitle" { return "unknown" }
            return editingTitle ? "edit" : "normal"
        default:
            return "normal"
        }
    }

    // MARK: Reads

    /// Called by the host whenever the top route changes (push, back, first appearance). `pulled`: pull to refresh
    /// (`livePull`), where a failed read keeps the rows on screen.
    func liveLoad(manual: Bool = false, pulled: Bool = false) async {
        guard let live, !isPeek else { return }
        let token = route.token
        let page = route.pageID
        // withdraw-apply has no live read (support handles withdrawals offline), but a guest still gets the
        // prototype's 登录后查看收益 state instead of the earnings layer.
        if page == "withdraw-apply" {
            if !live.l14SignedIn, route.state == "normal" || route.state == "cs" {
                l14ForceState("signed-out")
            }
            return
        }
        guard Self.l14LivePages.contains(page), Self.l14Settleable.contains(route.state) else { return }
        guard live.l14SignedIn else {
            l14Settle("signed-out")
            return
        }
        switch page {
        case "points-history":
            let result = await live.l14Points()
            guard route.token == token else { return }
            switch result {
            case .loaded(let rows):
                let groups = l14PointGroups(rows)
                livePoints = groups
                pointLimit = 20
                showOlderPoints = filteredPointTotal(groups) <= pointLimit
                l14Settle(rows.isEmpty ? "empty" : "normal")
            case .empty:
                livePoints = []
                l14Settle("empty")
            case .failed(let message):
                l14Failed(message, pulled: pulled)
            case .loading:
                break
            }
        case "withdraw-history":
            let result = await live.l14Withdrawals(more: false)
            guard route.token == token else { return }
            switch result {
            case .loaded(let value):
                l14ApplyWithdrawals(value)
                l14Settle(value.rows.isEmpty ? "empty" : "normal")
            case .empty:
                liveWithdrawals = []
                liveWithdrawalsMore = false
                l14Settle("empty")
            case .failed(let message):
                l14Failed(message, pulled: pulled)
            case .loading:
                break
            }
        case "invoice-detail":
            let id = route.invoiceID
            guard !id.isEmpty else {
                l14ForceState("missing-param")
                return
            }
            let result = await live.l14InvoiceDetail(id: id)
            guard route.token == token else { return }
            switch result {
            case .loaded(let value):
                liveDetail = l14Invoice(value)
                l14Settle("normal")
            case .empty:
                l14ForceState("missing-param")
            case .failed(let message):
                l14Failed(message, pulled: pulled)
            case .loading:
                break
            }
        default:
            let result = await live.l14InvoiceOverview(manual: manual)
            guard route.token == token else { return }
            switch result {
            case .loaded(let value):
                l14ApplyOverview(value)
                l14Settle(l14OverviewState(value))
            case .empty:
                let blank = L14WalletOverview(titles: [], applyGroups: [], invoices: [], pending: nil, missed: false)
                l14ApplyOverview(blank)
                l14Settle(l14OverviewState(blank))
            case .failed(let message):
                l14Failed(message, pulled: pulled)
            case .loading:
                break
            }
        }
    }

    /// Pages that refresh on a pull (`L14Page`): the server pages with a read. invoice-title-edit (a form) and
    /// withdraw-apply (no read) do not.
    static let l14PullPages: Set<String> = [
        "invoice-list", "invoice-apply", "invoice-detail", "invoice-titles", "points-history", "withdraw-history"
    ]

    /// States that show the page's rows; a failed pull keeps them.
    static let l14ShownStates: Set<String> = ["normal", "empty", "no-title", "unknown"]

    /// True when the top page refreshes on a pull: live data only, never a peek.
    var l14Pulls: Bool { live != nil && !isPeek && Self.l14PullPages.contains(route.pageID) }

    /// Pull to refresh: the page's own read, as when it comes to the top; rows stay while it reads. Not
    /// `manual`, which is the 查询结果 recheck of an unconfirmed write.
    func livePull() async {
        guard l14Pulls else { return }
        await liveLoad(pulled: true)
    }

    /// A failed read. On a pull, rows already shown stay and the page says 刷新失败，请重试 once (no state change);
    /// otherwise (first read, retry, or signed out) the page settles into its failure state.
    private func l14Failed(_ message: String, pulled: Bool) {
        let state = l14FailureState(message)
        if pulled, state != "signed-out", Self.l14ShownStates.contains(route.state) {
            say(L14Copy.refreshFailed, .error)
            return
        }
        l14Settle(state)
    }

    /// Re-reads the invoice overview without changing the page state (after a refused write).
    private func l14QuietOverview() async {
        guard let live else { return }
        if case .loaded(let value) = await live.l14InvoiceOverview(manual: false) {
            l14ApplyOverview(value)
        }
    }

    func liveRetry() {
        guard busyKey == nil else { return }
        busyKey = "retry"
        let token = route.token
        Task { @MainActor in
            if self.route.pageID == "withdraw-history", self.route.state == "more-error" {
                await self.l14LoadMoreWithdrawals()
            } else {
                await self.liveLoad()
            }
            if self.busyKey == "retry" { self.busyKey = nil }
            if self.route.token == token, self.route.state == "normal" { self.chime(.success) }
        }
    }

    // MARK: Invoices

    private func l14ApplyOverview(_ overview: L14WalletOverview) {
        titles = overview.titles.map { l14Title($0) }
        invoices = overview.invoices.map { l14Invoice($0) }
        applyGroups = overview.applyGroups.map { group in
            L14ApplyGroup(
                id: group.id,
                name: group.name.map { CheinCopy(zh: $0, en: $0) },
                blocked: group.blocked,
                rows: group.orders.map { L14ApplyOrder(id: $0.id, name: CheinCopy(zh: $0.name, en: $0.nameEN), amount: $0.amount) }
            )
        }
        liveOverviewLoaded = true
        if !titles.contains(where: { $0.id == selectedTitleID }) {
            selectedTitleID = titles.first(where: { $0.isDefault })?.id ?? titles.first?.id ?? ""
        }
        // A selection survives a reload only while its orders are still eligible.
        let open = applyGroups.filter { !$0.blocked }
        let eligible = Set(open.flatMap { $0.rows.map { $0.id } })
        selectedOrders = selectedOrders.intersection(eligible)
        if selectedOrders.isEmpty { issuerID = nil }
        // invoice-apply opened from an order starts with that order ticked (prototype `AP.sel`).
        if route.pageID == "invoice-apply", selectedOrders.isEmpty, let order = route.params["order"],
           let group = open.first(where: { $0.rows.contains(where: { $0.id == order }) }) {
            selectedOrders = [order]
            issuerID = group.id
        }
    }

    private func l14Title(_ value: L14WalletTitle) -> L14Title {
        L14Title(id: value.id, kind: value.company ? .company : .personal, nameZH: value.name, nameEN: value.name,
                 masked: value.masked, isDefault: value.isDefault)
    }

    private func l14Invoice(_ value: L14WalletInvoice) -> L14Invoice {
        let issuer = value.issuer ?? "" // QA-114: no issuer drops the segment, never "—"
        var invoice = L14Invoice(
            id: value.id,
            status: value.status,
            key: value.key,
            titleID: value.titleID ?? "",
            created: CheinCopy(zh: value.createdZH, en: value.createdEN),
            issuer: CheinCopy(zh: issuer, en: issuer),
            orders: value.orders.map { L14InvoiceOrder(name: CheinCopy(zh: $0.name, en: $0.nameEN), amount: $0.amount, orderID: $0.id) },
            total: value.total,
            invoiceNo: value.invoiceNo,
            issued: value.issuedZH.map { CheinCopy(zh: $0, en: value.issuedEN ?? $0) },
            reason: value.reason.map { Self.l14RejectReason($0) }
        )
        invoice.title = l14Title(value.title)
        invoice.orderCount = value.orderCount
        return invoice
    }

    /// 驳回原因: the server's sentence only on the Chinese page and only when a player may read it
    /// (`CheinSafety.serverSentence`); the English page, and any other sentence, get our own line.
    static func l14RejectReason(_ raw: String) -> CheinCopy {
        let own: CheinCopy = L14Copy.lineRejected
        let sentence: String? = CheinSafety.serverSentence(raw)
        return CheinCopy(zh: sentence ?? own.zh, en: own.en)
    }

    func liveApply() {
        guard let live, let title = activeTitle() else { return }
        let orderIDs: [String] = Array(selectedOrders).sorted()
        let count = applyCount
        let total = applyTotal
        let before = Set(invoices.map { $0.id })
        let token = route.token
        setState("submitting")
        Task { @MainActor in
            let result = await live.l14ApplyInvoice(titleID: title.id, orderIDs: orderIDs)
            guard self.route.token == token, self.route.pageID == "invoice-apply", self.route.state == "submitting" else { return }
            switch result {
            case .done:
                self.appliedCount = count
                self.appliedTotal = total
                self.selectedOrders = []
                self.issuerID = nil
                await self.l14QuietOverview()
                self.appliedInvoiceID = self.invoices.first(where: { !before.contains($0.id) })?.id
                guard self.route.token == token else { return }
                self.l14ForceState("success")
                self.chime(.success)
            case .rejected(let code):
                if let code, Self.l14OrderChangedCodes.contains(code) {
                    self.l14ForceState("failed")
                    self.chime(.error)
                } else {
                    self.l14ForceState("normal")
                    self.say(self.l14ApplyRejectCopy(code), .error)
                }
                await self.l14QuietOverview()
            case .tooMany:
                self.l14ForceState("max")
                self.chime(.warning)
            case .unknown:
                self.l14ForceState("unknown")
                self.chime(.warning)
            case .signedOut:
                self.l14ForceState("signed-out")
            case .failed:
                self.l14ForceState("normal")
                self.say(L14Copy.applyNotSubmitted, .error)
            }
        }
    }

    private func l14ApplyRejectCopy(_ code: String?) -> CheinCopy {
        switch code {
        case "INVOICE_TAX_NO_INVALID": return L14Copy.taxInvalid
        case "INVOICE_FEATURE_OFF": return L14Copy.invoicesClosed
        default: return L14Copy.applyNotSubmitted
        }
    }

    private func l14TitleRejectCopy(_ code: String?) -> CheinCopy {
        switch code {
        case "INVOICE_TITLE_LIMIT": return L14Copy.titleLimit
        case "INVOICE_TAX_NO_INVALID": return L14Copy.taxInvalid
        case "INVOICE_FEATURE_OFF": return L14Copy.invoicesClosed
        default: return L14Copy.titleNotSaved
        }
    }

    /// 申请已提交 → 查看申请: the application this submit created, or the list when it is not readable yet.
    func openAppliedRequest() {
        if live == nil {
            go(CheinLink.to("invoice-detail"), invoiceID: "i1")
        } else if let id = appliedInvoiceID {
            go(CheinLink.to("invoice-detail"), invoiceID: id)
        } else {
            go(CheinLink.to("invoice-list"))
        }
    }

    func liveSaveTitle(name: String, tax: String, company: Bool, isDefault: Bool) {
        guard let live else { return }
        let editing = editingTitle
        let titleID: String? = editing ? route.titleID : nil
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let taxNo: String? = company && !tax.isEmpty ? tax : nil
        let token = route.token
        let settled = editing ? "edit" : "normal"
        setState("submitting")
        Task { @MainActor in
            let result = await live.l14SaveTitle(id: titleID, company: company, name: trimmed, taxNo: taxNo, isDefault: isDefault)
            guard self.route.token == token, self.route.pageID == "invoice-title-edit", self.route.state == "submitting" else { return }
            switch result {
            case .done:
                self.newTitleDraft = nil
                self.say(L14Copy.saved, .success)
                if self.routes.count > 1 {
                    self.back()
                } else {
                    self.l14ForceState(settled)
                    await self.l14QuietOverview()
                }
            case .rejected(let code):
                self.l14ForceState(settled)
                if code == "INVOICE_TAX_NO_INVALID", company { self.titleTaxRejected = true }
                self.say(self.l14TitleRejectCopy(code), .error)
            case .tooMany:
                self.l14ForceState(settled)
                self.say(L14Copy.titleNotSaved, .error)
            case .unknown:
                self.l14ForceState("unknown")
                self.chime(.warning)
            case .signedOut:
                // The session expired on save: keep the typed title on the form.
                self.l14ForceState(settled)
                self.say(L14Copy.titleSignIn, .warning)
            case .failed:
                self.l14ForceState("failed")
                self.chime(.error)
            }
        }
    }

    func liveDeleteTitle(_ id: String) {
        guard let live else { return }
        closeDialog()
        let key: String = "delete:" + id
        guard !writesInFlight.contains(key) else { return }
        writesInFlight.insert(key)
        let onEdit = route.pageID == "invoice-title-edit"
        let token = route.token
        Task { @MainActor in
            let result = await live.l14DeleteTitle(id: id)
            self.writesInFlight.remove(key)
            switch result {
            case .done:
                withAnimation(CheinMotion.push) {
                    self.titles.removeAll { $0.id == id }
                }
                self.say(L14Copy.deleted, .warning)
                if onEdit, self.route.token == token, self.routes.count > 1 {
                    self.back()
                } else if self.route.token == token {
                    await self.liveLoad()
                }
            case .unknown:
                self.say(L14Copy.deleteUnconfirmed, .warning)
                if self.route.token == token { await self.liveLoad() }
            case .signedOut:
                if self.route.token == token { self.l14ForceState("signed-out") }
            case .rejected, .tooMany, .failed:
                self.say(L14Copy.deleteFailed, .error)
            }
        }
    }

    func liveCancel(_ id: String) {
        guard let live else { return }
        closeDialog()
        let key: String = "cancel:" + id
        guard !writesInFlight.contains(key) else { return }
        writesInFlight.insert(key)
        let token = route.token
        Task { @MainActor in
            let result = await live.l14CancelInvoice(id: id)
            self.writesInFlight.remove(key)
            guard self.route.token == token else { return }
            switch result {
            case .done:
                self.say(L14Copy.withdrawnDone, .warning)
                await self.liveLoad()
            case .unknown:
                if self.route.pageID == "invoice-detail" {
                    self.l14ForceState("cancel-pending")
                    self.chime(.warning)
                } else {
                    self.say(L14Copy.withdrawUnconfirmed, .warning)
                    await self.liveLoad()
                }
            case .signedOut:
                self.l14ForceState("signed-out")
            case .rejected, .tooMany, .failed:
                self.say(L14Copy.cancelFailed, .error)
            }
        }
    }

    /// 查询结果 on an unconfirmed write: a read-only recheck. It never resends the write.
    func liveRecheck(_ key: String) {
        guard let live, busyKey == nil else { return }
        busyKey = key
        let token = route.token
        let count = applyCount
        let total = applyTotal
        Task { @MainActor in
            let result = await live.l14InvoiceOverview(manual: true)
            if self.busyKey == key { self.busyKey = nil }
            guard self.route.token == token else { return }
            switch result {
            case .loaded(let value):
                self.l14ApplyOverview(value)
                if value.pending != nil || value.missed {
                    self.l14ForceState("unknown")
                    self.say(L14Copy.notFoundYet, .warning)
                    return
                }
                switch key {
                case "apply-query":
                    self.appliedCount = count
                    self.appliedTotal = total
                    // The recheck cannot tell which application this submit created: 查看申请 opens the list.
                    self.appliedInvoiceID = nil
                    self.selectedOrders = []
                    self.issuerID = nil
                    self.l14ForceState("success")
                    self.chime(.success)
                case "edit-query":
                    self.newTitleDraft = nil
                    self.say(L14Copy.saveConfirmed, .success)
                    if self.routes.count > 1 { self.back() } else { self.l14ForceState(self.l14OverviewState(value)) }
                case "titles-query":
                    self.newTitleDraft = nil
                    self.l14ForceState(self.l14OverviewState(value))
                    self.say(L14Copy.saveConfirmed, .success)
                default:
                    self.l14ForceState(self.l14OverviewState(value))
                    self.say(L14Copy.confirmedSubmitted, .success)
                }
            case .failed(let message):
                if message == L14WalletFailure.signedOut {
                    self.l14ForceState("signed-out")
                } else {
                    self.say(L14Copy.networkRetry, .error)
                }
            case .empty, .loading:
                self.say(L14Copy.notFoundYet, .warning)
            }
        }
    }

    /// 撤回结果未确认 → 刷新: re-read this application.
    func liveRefreshPending() {
        guard let live, busyKey == nil else { return }
        busyKey = "refresh"
        let token = route.token
        let id = route.invoiceID
        Task { @MainActor in
            let result = await live.l14InvoiceDetail(id: id)
            if self.busyKey == "refresh" { self.busyKey = nil }
            guard self.route.token == token else { return }
            switch result {
            case .loaded(let value):
                self.liveDetail = self.l14Invoice(value)
                if value.key == "cancelled" {
                    self.l14ForceState("normal")
                    self.say(L14Copy.withdrawConfirmed, .success)
                } else if value.key == "ing" {
                    self.say(L14Copy.withdrawUnconfirmed, .warning)
                } else {
                    self.l14ForceState("normal")
                }
            case .failed(let message):
                if message == L14WalletFailure.signedOut {
                    self.l14ForceState("signed-out")
                } else {
                    self.say(L14Copy.networkRetry, .error)
                }
            case .empty, .loading:
                self.say(L14Copy.networkRetry, .error)
            }
        }
    }

    // MARK: Points

    /// QA-150: group and row ids are unique across the whole ledger. Rows keep the server order and adjacent rows of
    /// one month form a group (MP rows.js groupByMonth), so a month can come back later (a back-dated row, or the
    /// unreadable-time "other" bucket); keyed by month alone, that second group repeated an id, and when 加载更多
    /// revealed it at the bottom of the list SwiftUI dropped the rows and the page went blank.
    private func l14PointGroups(_ rows: [L14WalletPoint]) -> [L14PointGroup] {
        var groups: [L14PointGroup] = []
        var seenRows = Set<String>()
        for row in rows {
            guard seenRows.insert(row.id).inserted else { continue }
            let point = L14Point(
                id: row.id,
                reason: CheinCopy(zh: row.reason, en: row.reason),
                time: CheinCopy(zh: row.timeZH, en: row.timeEN),
                delta: row.delta ?? 0,
                after: row.after ?? 0,
                link: .dismiss,
                deltaKnown: row.delta != nil,
                afterKnown: row.after != nil
            )
            let key = row.month.isEmpty ? "other" : row.month
            if let last = groups.last, last.monthKey == key {
                groups[groups.count - 1].rows.append(point)
            } else {
                groups.append(L14PointGroup(id: key + "-" + String(groups.count), month: l14MonthCopy(row.month), rows: [point], monthKey: key))
            }
        }
        return groups
    }

    private func l14MonthCopy(_ month: String) -> CheinCopy {
        let parts = month.split(separator: "-")
        guard parts.count == 2, let year = Int(parts[0]), let number = Int(parts[1]), (1...12).contains(number) else {
            return CheinCopy(zh: "更早", en: "Earlier")
        }
        let names = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        return CheinCopy(zh: "\(year)年\(number)月", en: "\(names[number - 1]) \(year)")
    }

    /// The first `pointLimit` rows, still grouped by month (source reveals 20 rows at a time).
    func livePointWindow(_ groups: [L14PointGroup]) -> [L14PointGroup] {
        var left = pointLimit
        var shown: [L14PointGroup] = []
        for group in groups where left > 0 {
            var copy = group
            copy.rows = Array(group.rows.prefix(left))
            left -= copy.rows.count
            shown.append(copy)
        }
        return shown
    }

    func revealMorePoints(_ groups: [L14PointGroup]) {
        pointLimit += 20
        showOlderPoints = pointLimit >= filteredPointTotal(groups)
        chime(.selection)
    }

    /// Rows the current segment can show (QA-150: the window and the end note count the filtered list).
    func filteredPointTotal(_ groups: [L14PointGroup]) -> Int {
        filteredPoints(groups).reduce(0) { $0 + $1.rows.count }
    }

    /// QA-150: a new segment starts again at the first 20 of its own rows, and ends where they end.
    func choosePointFilter(_ filter: Int) {
        pointFilter = filter
        guard let livePoints else { return }
        pointLimit = 20
        showOlderPoints = pointLimit >= filteredPointTotal(livePoints)
    }

    func pointDeltaText(_ row: L14Point) -> String {
        row.deltaKnown ? deltaText(row.delta) : "—"
    }

    func pointAfterText(_ row: L14Point) -> String {
        row.afterKnown ? "\(row.after)" : "—"
    }

    func pointBalanceLabel(_ row: L14Point) -> String {
        row.afterKnown ? balanceLabel(row.after) : "\(t(L14Copy.balanceWord)) —"
    }

    // MARK: Withdrawals

    private func l14ApplyWithdrawals(_ page: L14WalletWithdrawalPage) {
        liveWithdrawals = page.rows.map { row in
            L14Withdrawal(id: row.id, time: row.time, amount: row.amount ?? 0, status: row.status, amountKnown: row.amount != nil)
        }
        liveWithdrawalsMore = page.hasMore
        showOlderWithdrawals = !page.hasMore
        // The open detail shows only the row that was tapped: when a re-read no longer has it, the sheet closes.
        if sheet == .withdrawal, pickedWithdrawal() == nil {
            closeSheet()
        }
    }

    func withdrawAmountText(_ item: L14Withdrawal) -> String {
        item.amountKnown ? L14Money.full(item.amount) : "—"
    }

    func liveMoreWithdrawals() {
        guard live != nil, liveWithdrawalsMore, !loadingOlderWithdrawals else { return }
        Task { @MainActor in
            await self.l14LoadMoreWithdrawals()
        }
    }

    private func l14LoadMoreWithdrawals() async {
        guard let live else { return }
        let token = route.token
        loadingOlderWithdrawals = true
        let result = await live.l14Withdrawals(more: true)
        loadingOlderWithdrawals = false
        guard route.token == token else { return }
        switch result {
        case .loaded(let value):
            if value.moreFailed {
                l14ForceState("more-error")
                chime(.error)
            } else {
                l14ApplyWithdrawals(value)
                if route.state == "more-error" { l14ForceState(value.rows.isEmpty ? "empty" : "normal") }
                chime(.selection)
            }
        case .empty:
            liveWithdrawals = []
            liveWithdrawalsMore = false
            l14ForceState("empty")
        case .failed(let message):
            l14ForceState(message == L14WalletFailure.signedOut ? "signed-out" : "more-error")
        case .loading:
            break
        }
    }
}
