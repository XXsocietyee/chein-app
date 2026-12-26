import CheinDesign
import CheinRoute
import Foundation
import Testing
@testable import L14Wallet

// Wallet pages driven through `L14Session` with a recording `L14WalletData` fake: every load state, server
// refusals, no double write, no guessed result, and where the buttons go. No DEBUG-only code is used.

private struct AllIn1226Apply: Equatable {
    let titleID: String
    let orderIDs: [String]
}

private struct AllIn1226Save: Equatable {
    let id: String?
    let company: Bool
    let name: String
    let taxNo: String?
    let isDefault: Bool
}

/// Records every call. While `hold` is true each call waits after it was recorded (a request still running).
@MainActor
private final class AllIn1226Wallet: L14WalletData {
    var signedIn = true
    var hold = false

    var overview: CheinLoad<L14WalletOverview> = .empty
    var detail: CheinLoad<L14WalletInvoice> = .empty
    var points: CheinLoad<[L14WalletPoint]> = .empty
    var firstPage: CheinLoad<L14WalletWithdrawalPage> = .empty
    var morePage: CheinLoad<L14WalletWithdrawalPage> = .empty
    var applyResult: L14WalletWrite = .done
    var saveResult: L14WalletWrite = .done
    var deleteResult: L14WalletWrite = .done
    var cancelResult: L14WalletWrite = .done

    var overviewCalls: [Bool] = []
    var detailCalls: [String] = []
    var pointsCalls = 0
    var withdrawCalls: [Bool] = []
    var applyCalls: [AllIn1226Apply] = []
    var saveCalls: [AllIn1226Save] = []
    var deleteCalls: [String] = []
    var cancelCalls: [String] = []

    var callCount: Int {
        overviewCalls.count + detailCalls.count + pointsCalls + withdrawCalls.count + applyCalls.count
            + saveCalls.count + deleteCalls.count + cancelCalls.count
    }

    var l14SignedIn: Bool { signedIn }

    private func gate() async {
        var spins = 0
        while hold && spins < 5000 {
            try? await Task.sleep(nanoseconds: 1_000_000)
            spins += 1
        }
    }

    func l14InvoiceOverview(manual: Bool) async -> CheinLoad<L14WalletOverview> {
        overviewCalls.append(manual)
        await gate()
        return overview
    }

    func l14InvoiceDetail(id: String) async -> CheinLoad<L14WalletInvoice> {
        detailCalls.append(id)
        await gate()
        return detail
    }

    func l14ApplyInvoice(titleID: String, orderIDs: [String]) async -> L14WalletWrite {
        applyCalls.append(AllIn1226Apply(titleID: titleID, orderIDs: orderIDs))
        await gate()
        return applyResult
    }

    func l14SaveTitle(id: String?, company: Bool, name: String, taxNo: String?, isDefault: Bool) async -> L14WalletWrite {
        saveCalls.append(AllIn1226Save(id: id, company: company, name: name, taxNo: taxNo, isDefault: isDefault))
        await gate()
        return saveResult
    }

    func l14DeleteTitle(id: String) async -> L14WalletWrite {
        deleteCalls.append(id)
        await gate()
        return deleteResult
    }

    func l14CancelInvoice(id: String) async -> L14WalletWrite {
        cancelCalls.append(id)
        await gate()
        return cancelResult
    }

    func l14Points() async -> CheinLoad<[L14WalletPoint]> {
        pointsCalls += 1
        await gate()
        return points
    }

    func l14Withdrawals(more: Bool) async -> CheinLoad<L14WalletWithdrawalPage> {
        withdrawCalls.append(more)
        await gate()
        return more ? morePage : firstPage
    }
}

private enum AllIn1226Data {
    static let company = L14WalletTitle(id: "301", company: true, name: "上海城瘾文化科技有限公司", masked: "9131********2X3X", isDefault: true)
    static let order = L14WalletOrder(id: "5104", name: "外滩夜行 · 成人票", amount: 126)
    static let group = L14WalletApplyGroup(id: "g1", name: "外滩夜行俱乐部", blocked: false, orders: [AllIn1226Data.order])

    static func invoice(_ id: String, key: String = "ing", status: String = "SUBMITTED", reason: String? = nil) -> L14WalletInvoice {
        L14WalletInvoice(id: id, status: status, key: key, titleID: "301", title: company,
                         createdZH: "12月20日 20:14", createdEN: "Dec 20 20:14", issuer: "外滩夜行俱乐部", orderCount: 1,
                         orders: [order], total: 126, invoiceNo: nil, issuedZH: nil, issuedEN: nil, reason: reason)
    }

    static func overview(titles: [L14WalletTitle] = [AllIn1226Data.company],
                         groups: [L14WalletApplyGroup] = [AllIn1226Data.group],
                         invoices: [L14WalletInvoice] = [],
                         pending: String? = nil, missed: Bool = false) -> L14WalletOverview {
        L14WalletOverview(titles: titles, applyGroups: groups, invoices: invoices, pending: pending, missed: missed)
    }

    static func withdrawal(_ id: String, status: Int = 1) -> L14WalletWithdrawal {
        L14WalletWithdrawal(id: id, time: "2026-12-08 14:22", amount: 320, status: status)
    }
}

/// Lets the session's own tasks run until `done` holds (bounded, never hangs).
@MainActor
private func allIn1226Wait(_ done: () -> Bool) async {
    for _ in 0..<3000 {
        if done() { return }
        try? await Task.sleep(nanoseconds: 1_000_000)
    }
}

/// invoice-apply, read and settled on `normal` with the one order ticked.
@MainActor
private func allIn1226ApplySession(_ wallet: AllIn1226Wallet) async -> L14Session {
    wallet.overview = .loaded(AllIn1226Data.overview())
    let session = L14Session(pageID: "invoice-apply", state: "normal", lang: .zh, params: [:], data: wallet)
    await session.liveLoad()
    session.toggleOrder("5104", group: "g1", blocked: false)
    return session
}

/// invoice-title-edit (new title), read and settled on `normal`.
@MainActor
private func allIn1226TitleSession(_ wallet: AllIn1226Wallet) async -> L14Session {
    wallet.overview = .loaded(AllIn1226Data.overview())
    let session = L14Session(pageID: "invoice-title-edit", state: "normal", lang: .zh, params: [:], data: wallet)
    await session.liveLoad()
    return session
}

@MainActor
@Suite struct AllIn1226Tests {
    /// invoice-list: opens on loading; every read answer settles its own state (guest reads nothing).
    @Test func invoiceListSettlesEveryReadOutcome() async {
        let cases: [(signedIn: Bool, read: CheinLoad<L14WalletOverview>, state: String)] = [
            (false, .loaded(AllIn1226Data.overview(invoices: [AllIn1226Data.invoice("8801")])), "signed-out"),
            (true, .loaded(AllIn1226Data.overview(invoices: [AllIn1226Data.invoice("8801")])), "normal"),
            (true, .loaded(AllIn1226Data.overview()), "empty"),
            (true, .empty, "empty"),
            (true, .failed(message: "loadFailed"), "error"),
            (true, .failed(message: L14WalletFailure.signedOut), "signed-out"),
            (true, .failed(message: L14WalletFailure.unavailable), "unavailable"),
            (true, .failed(message: L14WalletFailure.unknown), "unknown"),
            (true, .loaded(AllIn1226Data.overview(invoices: [AllIn1226Data.invoice("8801")], pending: "cancel")), "unknown")
        ]
        for (index, item) in cases.enumerated() {
            let wallet = AllIn1226Wallet()
            wallet.signedIn = item.signedIn
            wallet.overview = item.read
            let session = L14Session(pageID: "invoice-list", state: "normal", lang: .zh, params: [:], data: wallet)
            #expect(session.route.state == "loading", "case \(index)")
            await session.liveLoad()
            #expect(session.route.state == item.state, "case \(index)")
            let reads: [Bool] = item.signedIn ? [false] : []
            #expect(wallet.overviewCalls == reads, "case \(index)")
        }
    }

    /// points-history / withdraw-history: loading, empty, error, signed out and no permission per page; a row
    /// without its change reads a dash.
    @Test func fundsPagesSettleEveryReadOutcome() async {
        let guest = AllIn1226Wallet()
        guest.signedIn = false
        for page in ["points-history", "withdraw-history"] {
            let session = L14Session(pageID: page, state: "normal", lang: .zh, params: [:], data: guest)
            #expect(session.route.state == "loading")
            await session.liveLoad()
            #expect(session.route.state == "signed-out", "\(page)")
        }
        #expect(guest.callCount == 0)

        let pointCases: [(CheinLoad<[L14WalletPoint]>, String)] = [
            (.empty, "empty"), (.loaded([]), "empty"),
            (.failed(message: "loadFailed"), "error"),
            (.failed(message: L14WalletFailure.noPermission), "error"),
            (.failed(message: L14WalletFailure.signedOut), "signed-out")
        ]
        for (read, state) in pointCases {
            let wallet = AllIn1226Wallet()
            wallet.points = read
            let session = L14Session(pageID: "points-history", state: "normal", lang: .zh, params: [:], data: wallet)
            await session.liveLoad()
            #expect(session.route.state == state)
        }

        let withdrawCases: [(CheinLoad<L14WalletWithdrawalPage>, String)] = [
            (.empty, "empty"),
            (.loaded(L14WalletWithdrawalPage(rows: [], hasMore: false, moreFailed: false)), "empty"),
            (.failed(message: "loadFailed"), "error"),
            (.failed(message: L14WalletFailure.noPermission), "no-permission"),
            (.failed(message: L14WalletFailure.signedOut), "signed-out")
        ]
        for (read, state) in withdrawCases {
            let wallet = AllIn1226Wallet()
            wallet.firstPage = read
            let session = L14Session(pageID: "withdraw-history", state: "normal", lang: .zh, params: [:], data: wallet)
            await session.liveLoad()
            #expect(session.route.state == state)
            #expect(session.withdrawals().isEmpty)
        }

        let wallet = AllIn1226Wallet()
        wallet.points = .loaded([L14WalletPoint(id: "p1", reason: "完成「外滩夜行」通关奖励", timeZH: "12月10日 21:40",
                                                timeEN: "Dec 10, 21:40", month: "2026-12", delta: nil, after: nil)])
        let session = L14Session(pageID: "points-history", state: "normal", lang: .zh, params: [:], data: wallet)
        await session.liveLoad()
        #expect(session.route.state == "normal")
        guard let row = session.pointGroups().first?.rows.first else { Issue.record("no point row"); return }
        #expect(session.pointDeltaText(row) == "—")
        #expect(session.pointAfterText(row) == "—")
    }

    /// invoice-detail: no id reads nothing (missing-param), a gone id is missing-param, and the server's
    /// Chinese reject reason is kept word for word on the Chinese page; the English page shows our own line;
    /// without one no reason is shown.
    @Test func invoiceDetailReadsOnlyItsIDAndKeepsTheServerReason() async {
        let noID = AllIn1226Wallet()
        let bare = L14Session(pageID: "invoice-detail", state: "normal", lang: .zh, params: [:], data: noID)
        await bare.liveLoad()
        #expect(bare.route.state == "missing-param")
        #expect(noID.callCount == 0)

        let gone = AllIn1226Wallet()
        gone.detail = .empty
        let missing = L14Session(pageID: "invoice-detail", state: "normal", lang: .zh, params: ["id": "9"], data: gone)
        await missing.liveLoad()
        #expect(gone.detailCalls == ["9"])
        #expect(missing.route.state == "missing-param")

        let expired = AllIn1226Wallet()
        expired.detail = .failed(message: L14WalletFailure.signedOut)
        let out = L14Session(pageID: "invoice-detail", state: "normal", lang: .zh, params: ["id": "9"], data: expired)
        await out.liveLoad()
        #expect(out.route.state == "signed-out")

        let sentence = "抬头与订单信息不符，请修改后重新提交"
        for lang in [CheinLang.zh, .en] {
            let wallet = AllIn1226Wallet()
            wallet.detail = .loaded(AllIn1226Data.invoice("8790", key: "rejected", status: "REJECTED", reason: sentence))
            let session = L14Session(pageID: "invoice-detail", state: "normal", lang: lang, params: ["id": "8790"], data: wallet)
            await session.liveLoad()
            #expect(session.route.state == "normal")
            guard let invoice = session.detailInvoice() else { Issue.record("no detail"); continue }
            let shown: String? = session.rejectReason(invoice).map { session.t($0) }
            let expected: String = lang == .zh ? sentence : L14Copy.lineRejected.en
            #expect(shown == expected)
        }

        // A sentence a player may not read (no Chinese, or "exception") gives our own line on both pages.
        for raw in ["Title mismatch", "抬头 exception"] {
            let copy: CheinCopy = L14Session.l14RejectReason(raw)
            #expect(copy == L14Copy.lineRejected)
        }

        let silent = AllIn1226Wallet()
        silent.detail = .loaded(AllIn1226Data.invoice("8790", key: "rejected", status: "REJECTED", reason: nil))
        let quiet = L14Session(pageID: "invoice-detail", state: "normal", lang: .zh, params: ["id": "8790"], data: silent)
        await quiet.liveLoad()
        guard let invoice = quiet.detailInvoice() else { Issue.record("no detail"); return }
        #expect(quiet.rejectReason(invoice) == nil)
    }

    /// invoice-list error: 重试 tapped twice while the read runs sends one read, then the page shows its rows.
    @Test func retryWhileReadingSendsOneRead() async {
        let wallet = AllIn1226Wallet()
        wallet.overview = .failed(message: "loadFailed")
        let session = L14Session(pageID: "invoice-list", state: "normal", lang: .zh, params: [:], data: wallet)
        await session.liveLoad()
        #expect(session.route.state == "error")

        wallet.overview = .loaded(AllIn1226Data.overview(invoices: [AllIn1226Data.invoice("8801")]))
        wallet.hold = true
        L14StateBox.failed(session, title: L14Copy.invoicesNotLoaded).action?()
        #expect(session.busyKey == "retry")
        await allIn1226Wait { wallet.overviewCalls.count == 2 }
        L14StateBox.failed(session, title: L14Copy.invoicesNotLoaded).action?()
        #expect(wallet.overviewCalls.count == 2)

        wallet.hold = false
        await allIn1226Wait { session.busyKey == nil }
        #expect(wallet.overviewCalls.count == 2)
        #expect(session.route.state == "normal")
        #expect(session.invoices.map(\.id) == ["8801"])
        #expect(session.successTick == 1)
    }

    /// invoice-list pull to refresh: a failed pull keeps the rows and says 刷新失败; a lost session still signs out.
    @Test func pullFailureKeepsRowsAndSaysRefreshFailed() async {
        let wallet = AllIn1226Wallet()
        wallet.overview = .loaded(AllIn1226Data.overview(invoices: [AllIn1226Data.invoice("8801")]))
        let session = L14Session(pageID: "invoice-list", state: "normal", lang: .zh, params: [:], data: wallet)
        await session.liveLoad()
        #expect(session.route.state == "normal")

        wallet.overview = .failed(message: "loadFailed")
        await session.livePull()
        #expect(session.route.state == "normal")
        #expect(session.invoices.map(\.id) == ["8801"])
        #expect(session.toastText == L14Copy.refreshFailed.zh)

        wallet.overview = .failed(message: L14WalletFailure.signedOut)
        await session.livePull()
        #expect(session.route.state == "signed-out")
    }

    /// invoice-apply: a second 提交申请 while the first runs sends nothing and says 处理中; the order picks are locked.
    @Test func applySecondTapWhileSubmittingSendsNothing() async {
        let wallet = AllIn1226Wallet()
        let session = await allIn1226ApplySession(wallet)
        #expect(session.route.state == "normal")
        #expect(session.applyBlock() == nil)

        wallet.hold = true
        session.beginApplySubmit()
        #expect(session.route.state == "submitting")
        await allIn1226Wait { wallet.applyCalls.count == 1 }
        session.beginApplySubmit()
        session.toggleOrder("5104", group: "g1", blocked: false)
        #expect(wallet.applyCalls.count == 1)
        #expect(session.toastText == L14Copy.processing.zh)
        #expect(session.selectedOrders.sorted() == ["5104"])

        wallet.hold = false
        await allIn1226Wait { session.route.state == "success" }
        #expect(wallet.applyCalls == [AllIn1226Apply(titleID: "301", orderIDs: ["5104"])])
        #expect(session.route.state == "success")
    }

    /// invoice-apply: no answer is 结果未确认 (never failed or done); submit stays blocked and 查询结果 only reads.
    @Test func applyWithoutAnswerStaysUnknownAndRecheckNeverResends() async {
        let wallet = AllIn1226Wallet()
        let session = await allIn1226ApplySession(wallet)
        wallet.applyResult = .unknown
        session.beginApplySubmit()
        await allIn1226Wait { session.route.state != "submitting" }
        #expect(session.route.state == "unknown")
        #expect(session.successTick == 0)
        #expect(session.errorTick == 0)
        #expect(session.toastText == nil)

        session.beginApplySubmit()
        #expect(session.toastText == L14Copy.applyUnconfirmed.zh)
        #expect(wallet.applyCalls.count == 1)

        wallet.overview = .loaded(AllIn1226Data.overview(pending: "apply"))
        session.confirmApply()
        await allIn1226Wait { session.busyKey == nil }
        #expect(wallet.overviewCalls.last == true)
        #expect(session.route.state == "unknown")
        #expect(session.toastText == L14Copy.notFoundYet.zh)

        wallet.overview = .loaded(AllIn1226Data.overview(missed: true))
        session.confirmApply()
        await allIn1226Wait { session.busyKey == nil }
        #expect(session.route.state == "unknown")

        wallet.overview = .loaded(AllIn1226Data.overview())
        session.confirmApply()
        await allIn1226Wait { session.busyKey == nil }
        #expect(session.route.state == "success")
        #expect(session.successCount == 1)
        #expect(wallet.applyCalls.count == 1)
        // The recheck cannot tell which application it was: 查看申请 opens the list, never a guessed record.
        session.openAppliedRequest()
        #expect(session.route.pageID == "invoice-list")
    }

    /// invoice-apply refusals: a known server code gets its own line, an unknown or missing code our own line.
    @Test func applyRefusalShowsOurLineForTheServerCode() async {
        let cases: [(result: L14WalletWrite, state: String, toast: CheinCopy?, rereads: Bool)] = [
            (.rejected(code: nil), "normal", L14Copy.applyNotSubmitted, true),
            (.rejected(code: "SOMETHING_NEW"), "normal", L14Copy.applyNotSubmitted, true),
            (.rejected(code: "INVOICE_TAX_NO_INVALID"), "normal", L14Copy.taxInvalid, true),
            (.rejected(code: "INVOICE_FEATURE_OFF"), "normal", L14Copy.invoicesClosed, true),
            (.rejected(code: "INVOICE_ORDER_ALREADY_INVOICED"), "failed", nil, true),
            (.tooMany, "max", nil, false),
            (.failed, "normal", L14Copy.applyNotSubmitted, false),
            (.signedOut, "signed-out", nil, false)
        ]
        for (index, item) in cases.enumerated() {
            let wallet = AllIn1226Wallet()
            let session = await allIn1226ApplySession(wallet)
            wallet.applyResult = item.result
            session.beginApplySubmit()
            let reads = item.rereads ? 2 : 1
            await allIn1226Wait { session.route.state != "submitting" && wallet.overviewCalls.count == reads }
            #expect(session.route.state == item.state, "case \(index)")
            #expect(session.toastText == item.toast?.zh, "case \(index)")
            #expect(wallet.overviewCalls == Array(repeating: false, count: reads), "case \(index)")
            #expect(wallet.applyCalls.count == 1, "case \(index)")
            #expect(session.successTick == 0, "case \(index)")
        }

        let wallet = AllIn1226Wallet()
        let session = await allIn1226ApplySession(wallet)
        wallet.applyResult = .rejected(code: "INVOICE_ORDER_NOT_ELIGIBLE")
        session.beginApplySubmit()
        await allIn1226Wait { session.route.state == "failed" }
        #expect(session.applyBlock() == L14Copy.orderChanged)
        session.resetApplySelection()
        #expect(session.route.state == "normal")
        #expect(session.selectedOrders.isEmpty)
    }

    /// invoice-apply done: 申请已提交 with the sent count and amount; 查看申请 opens that new application.
    @Test func applyDoneOpensTheNewApplication() async {
        let wallet = AllIn1226Wallet()
        let session = await allIn1226ApplySession(wallet)
        wallet.overview = .loaded(AllIn1226Data.overview(groups: [], invoices: [AllIn1226Data.invoice("8801")]))
        wallet.detail = .loaded(AllIn1226Data.invoice("8801"))
        session.beginApplySubmit()
        await allIn1226Wait { session.route.state == "success" }
        #expect(session.successCount == 1)
        #expect(session.successTotal == 126)
        #expect(session.selectedOrders.isEmpty)
        #expect(session.appliedInvoiceID == "8801")
        // Fifteenth group: the server keeps no e-invoice, so the live line never says one arrives in 我的发票.
        #expect(session.successMessage().hasSuffix(L14Copy.successDetailLive.zh))
        #expect(!session.successMessage().contains(L14Copy.successDetail.zh))

        session.openAppliedRequest()
        #expect(session.route.pageID == "invoice-detail")
        #expect(session.route.invoiceID == "8801")
        #expect(session.route.state == "loading")
        await session.liveLoad()
        #expect(wallet.detailCalls == ["8801"])
        #expect(session.detailInvoice()?.id == "8801")
    }

    /// invoice-title-edit: a second 保存 while saving sends nothing; no answer locks the form and 查询结果 only reads.
    @Test func titleSaveSecondTapAndUnknownSendNothing() async {
        let wallet = AllIn1226Wallet()
        let session = await allIn1226TitleSession(wallet)
        #expect(session.route.state == "normal")

        wallet.hold = true
        wallet.saveResult = .unknown
        session.beginTitleSave(name: " 上海城瘾文化科技有限公司 ", tax: "91310000MA1K2X3X0Q", company: true, isDefault: true, missing: nil)
        #expect(session.route.state == "submitting")
        await allIn1226Wait { wallet.saveCalls.count == 1 }
        session.beginTitleSave(name: "上海城瘾文化科技有限公司", tax: "91310000MA1K2X3X0Q", company: true, isDefault: true, missing: nil)
        #expect(wallet.saveCalls.count == 1)

        wallet.hold = false
        await allIn1226Wait { session.route.state != "submitting" }
        #expect(session.route.state == "unknown")
        #expect(session.toastText == nil)
        #expect(wallet.saveCalls == [AllIn1226Save(id: nil, company: true, name: "上海城瘾文化科技有限公司", taxNo: "91310000MA1K2X3X0Q", isDefault: true)])

        session.beginTitleSave(name: "上海城瘾文化科技有限公司", tax: "91310000MA1K2X3X0Q", company: true, isDefault: true, missing: nil)
        #expect(wallet.saveCalls.count == 1)
        wallet.overview = .loaded(AllIn1226Data.overview(pending: "saveTitle"))
        session.confirmEdit()
        await allIn1226Wait { session.busyKey == nil }
        #expect(wallet.overviewCalls.last == true)
        #expect(session.route.state == "unknown")
        #expect(wallet.saveCalls.count == 1)
    }

    /// invoice-title-edit refusals: the form stays with the server code's line (tax ID marks its field), else ours.
    @Test func titleSaveRefusalKeepsTheForm() async {
        let cases: [(result: L14WalletWrite, state: String, toast: CheinCopy?, taxFlag: Bool)] = [
            (.rejected(code: "INVOICE_TAX_NO_INVALID"), "normal", L14Copy.taxInvalid, true),
            (.rejected(code: "INVOICE_TITLE_LIMIT"), "normal", L14Copy.titleLimit, false),
            (.rejected(code: "INVOICE_FEATURE_OFF"), "normal", L14Copy.invoicesClosed, false),
            (.rejected(code: nil), "normal", L14Copy.titleNotSaved, false),
            (.tooMany, "normal", L14Copy.titleNotSaved, false),
            (.signedOut, "normal", L14Copy.titleSignIn, false),
            (.failed, "failed", nil, false)
        ]
        for (index, item) in cases.enumerated() {
            let wallet = AllIn1226Wallet()
            let session = await allIn1226TitleSession(wallet)
            wallet.saveResult = item.result
            session.beginTitleSave(name: "上海城瘾文化科技有限公司", tax: "9131000", company: true, isDefault: false, missing: nil)
            await allIn1226Wait { session.route.state != "submitting" }
            #expect(session.route.state == item.state, "case \(index)")
            #expect(session.toastText == item.toast?.zh, "case \(index)")
            #expect(session.titleTaxRejected == item.taxFlag, "case \(index)")
            #expect(wallet.saveCalls.count == 1, "case \(index)")
        }
    }

    /// invoice-detail 撤回申请: no answer shows 撤回结果未确认 (never 已撤回); 刷新 only re-reads the application.
    @Test func detailCancelWithoutAnswerIsPendingAndRefreshOnlyReads() async {
        let wallet = AllIn1226Wallet()
        wallet.detail = .loaded(AllIn1226Data.invoice("8801"))
        let session = L14Session(pageID: "invoice-detail", state: "normal", lang: .zh, params: ["id": "8801"], data: wallet)
        await session.liveLoad()
        #expect(session.route.state == "normal")

        wallet.cancelResult = .unknown
        session.withdrawInvoice("8801")
        await allIn1226Wait { session.route.state == "cancel-pending" }
        #expect(session.route.state == "cancel-pending")
        #expect(session.toastText == nil)
        #expect(wallet.cancelCalls == ["8801"])

        session.refreshPending()
        await allIn1226Wait { session.busyKey == nil }
        #expect(session.route.state == "cancel-pending")
        #expect(session.toastText == L14Copy.withdrawUnconfirmed.zh)

        wallet.detail = .loaded(AllIn1226Data.invoice("8801", key: "cancelled", status: "CANCELLED"))
        session.refreshPending()
        await allIn1226Wait { session.busyKey == nil }
        #expect(session.route.state == "normal")
        #expect(session.toastText == L14Copy.withdrawConfirmed.zh)
        #expect(session.detailInvoice()?.key == "cancelled")
        #expect(wallet.cancelCalls == ["8801"])
        #expect(wallet.detailCalls == ["8801", "8801", "8801"])
    }

    /// withdraw-history 加载更多: one read while it runs; a failed page keeps the rows and 重试 reads the next page.
    @Test func withdrawMoreReadsOnceAndRetryReadsTheNextPage() async {
        let wallet = AllIn1226Wallet()
        wallet.firstPage = .loaded(L14WalletWithdrawalPage(rows: [AllIn1226Data.withdrawal("w1")], hasMore: true, moreFailed: false))
        let session = L14Session(pageID: "withdraw-history", state: "normal", lang: .zh, params: [:], data: wallet)
        await session.liveLoad()
        #expect(session.route.state == "normal")
        #expect(session.liveWithdrawalsMore)

        wallet.hold = true
        wallet.morePage = .loaded(L14WalletWithdrawalPage(rows: [AllIn1226Data.withdrawal("w1")], hasMore: true, moreFailed: true))
        session.loadOlderWithdrawals()
        await allIn1226Wait { wallet.withdrawCalls.count == 2 }
        session.loadOlderWithdrawals()
        #expect(wallet.withdrawCalls == [false, true])
        wallet.hold = false
        await allIn1226Wait { session.route.state == "more-error" }
        #expect(session.route.state == "more-error")
        #expect(session.withdrawals().map(\.id) == ["w1"])

        wallet.morePage = .loaded(L14WalletWithdrawalPage(rows: [AllIn1226Data.withdrawal("w1"), AllIn1226Data.withdrawal("w2", status: 3)],
                                                          hasMore: false, moreFailed: false))
        session.retryPage()
        await allIn1226Wait { session.busyKey == nil }
        #expect(wallet.withdrawCalls == [false, true, true])
        #expect(session.route.state == "normal")
        #expect(session.withdrawals().map(\.id) == ["w1", "w2"])
        #expect(session.showOlderWithdrawals)
    }

    /// invoice-list / invoice-titles: 抬头 opens invoice-titles, a row its own invoice-detail, 新增抬头 a new form with
    /// its draft, a title row the editor for that title.
    @Test func invoiceNavigationOpensTheRightPage() async {
        let wallet = AllIn1226Wallet()
        wallet.overview = .loaded(AllIn1226Data.overview(invoices: [AllIn1226Data.invoice("8801")]))
        let list = L14Session(pageID: "invoice-list", state: "normal", lang: .zh, params: [:], data: wallet)
        await list.liveLoad()
        list.go(CheinLink.to("invoice-detail"), invoiceID: "8801")
        #expect(list.route.pageID == "invoice-detail")
        #expect(list.route.invoiceID == "8801")
        #expect(list.route.state == "loading")
        list.back()
        list.go(CheinLink.to("invoice-titles"))
        #expect(list.route.pageID == "invoice-titles")
        #expect(list.route.state == "loading")
        await list.liveLoad()
        #expect(list.route.state == "normal")

        list.go(CheinLink.to("invoice-title-edit"))
        #expect(list.route.pageID == "invoice-title-edit")
        #expect(list.route.state == "normal")
        #expect(!list.editingTitle)
        #expect(list.newTitleDraft?.company == true)
        #expect(list.newTitleDraft?.isDefault == false)
        list.back()
        #expect(list.route.pageID == "invoice-titles")

        list.go(CheinLink.to("invoice-title-edit"), state: "edit", titleID: "301")
        #expect(list.route.state == "edit")
        #expect(list.route.titleID == "301")
        #expect(list.editingTitle)
        let draftCleared = list.newTitleDraft == nil
        #expect(draftCleared)
    }

    /// Signed out pages: 登录 opens login; withdraw-apply never reads or sends anything and shows no figures live.
    @Test func signedOutPagesOfferSignInAndWithdrawApplySendsNothing() async {
        let guest = AllIn1226Wallet()
        guest.signedIn = false
        let apply = L14Session(pageID: "invoice-apply", state: "normal", lang: .zh, params: [:], data: guest)
        await apply.liveLoad()
        #expect(apply.route.state == "signed-out")
        L14StateBox.signedOut(apply).action?()
        #expect(apply.lastLink == "login")

        let withdraw = L14Session(pageID: "withdraw-apply", state: "normal", lang: .zh, params: [:], data: guest)
        await withdraw.liveLoad()
        #expect(withdraw.route.state == "signed-out")

        let member = AllIn1226Wallet()
        let signedIn = L14Session(pageID: "withdraw-apply", state: "normal", lang: .zh, params: [:], data: member)
        await signedIn.liveLoad()
        #expect(signedIn.route.state == "normal")
        #expect(signedIn.counterpart == nil)
        #expect(guest.callCount == 0)
        #expect(member.callCount == 0)
    }
}

/// u3-allin11 orderwords: the withdrawal detail writes 申请时间 in the row's form, never the server's raw
/// `createTime` (`yyyy-MM-dd HH:mm:ss`, BaseEntity @JsonFormat).
@Test func withdrawalDetailTimeIsTheRowForm() {
    #expect(L14FundsMoney.day("2026-12-08 14:22:05", lang: .zh) == "12月8日 14:22")
    #expect(L14FundsMoney.day("2026-12-08 14:22:05", lang: .en) == "Dec 8 14:22")
    #expect(L14FundsMoney.day("2026-12-08", lang: .zh) == "12月8日")
    #expect(L14FundsMoney.day("—", lang: .zh) == "—")
}

/// Thirteenth group: an invoice order without a server title keeps our own English word on the English page.
@Test func l14WalletOrderKeepsItsEnglishFallbackName() {
    let fallback = L14WalletOrder(id: "7", name: "报名订单", nameEN: "Registration order", amount: 12)
    #expect(fallback.name == "报名订单")
    #expect(fallback.nameEN == "Registration order")
    let titled = L14WalletOrder(id: "8", name: "外滩夜行 · 成人票", amount: 126)
    #expect(titled.nameEN == "外滩夜行 · 成人票")
}

/// Fifteenth group: a live withdrawal's stages mark only what its server status proves. 处理中 (待审核 or 审核通过)
/// has only 发起提现 done; 审核失败 is reviewed and returned without an offline payout; 状态待确认 proves nothing more.
@MainActor
@Test func liveWithdrawalStagesClaimOnlyTheServerStatus() {
    let processing: [Bool] = L14Session.liveWithdrawStages(0).map { $0.1 }
    #expect(processing == [true, false, false, false])
    let paid: [Bool] = L14Session.liveWithdrawStages(1).map { $0.1 }
    #expect(paid == [true, true, true, true])
    #expect(L14Session.liveWithdrawStages(1)[3].0 == L14Copy.credited)
    let refused: [Bool] = L14Session.liveWithdrawStages(2).map { $0.1 }
    #expect(refused == [true, true, false, true])
    #expect(L14Session.liveWithdrawStages(2)[3].0 == L14Copy.returnedBalance)
    let unknown: [Bool] = L14Session.liveWithdrawStages(3).map { $0.1 }
    #expect(unknown == [true, false, false, false])
}
