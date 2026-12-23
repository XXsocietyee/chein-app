import CheinDesign
import CheinRoute
import Foundation
import SwiftUI

/// `club-settlement` (俱乐部结算). Prototype: `proto/pages/clubs-b/club-ops.js`.
/// The page reads amounts only; it never computes them (金额以平台入账记录为准).
/// With a registered `L09ClubOfficeData` it reads the signed-in owner's clubs, the club's settlement summary,
/// its direct ledger and the 资金 stages; without one (previews, CheinHost, tests) it shows the prototype samples.
struct SettlementScreen: View {
    @State private var mode: String
    @State private var sheet: L09SettlementSheet?
    @State private var askWithdraw = false
    @State private var reloading = false
    @State private var reloaded = 0
    @State private var picks = 0
    // Live data (nil / empty while previewing).
    @State private var liveClubs: [L09OwnedClub] = []
    @State private var liveClub: L09OwnedClub?
    @State private var liveSummary: L09LiveSummary?
    @State private var liveLedger: [L09LiveLedgerRow] = []
    @State private var liveLedgerFailed = false
    @State private var liveFunds: L09LiveFunds?
    @State private var liveFundsFailed = false
    @State private var liveMessage = ""
    @State private var liveRun = 0
    @State private var signingIn = false
    @State private var askSettle = false
    @Environment(\.office) private var office
    @Environment(\.officeParams) private var params
    @Environment(\.cheinLang) private var lang

    init(state: String) {
        _mode = State(initialValue: state)
    }

    /// The club picked on the pushing page (`settleClub`); the picker pushes one club's settlement.
    private var pickedClub: Int? { L09Params.int(params, "settleClub") }

    @MainActor private var live: L09ClubOfficeData? { L09Live.data }
    /// Preview builds with no provider registered show the prototype samples. A registered provider — or any
    /// Release build — reads live only: before (or without) a summary every block is empty, never a sample.
    private var prototype: Bool {
        #if DEBUG
        return live == nil
        #else
        return false
        #endif
    }

    private var isLive: Bool { !prototype }

    private var stageRows: [(String, String)] {
        var rows: [(String, String)] = [
            (CheinCopy(zh: "待结算", en: "Pending").text(lang), CheinCopy(zh: "活动结束后进入客诉期", en: "Complaint period starts after the event").text(lang)),
            (CheinCopy(zh: "客诉中", en: "In dispute").text(lang), CheinCopy(zh: "暂不可提现", en: "Not withdrawable yet").text(lang)),
            (CheinCopy(zh: "可提现", en: "Withdrawable").text(lang), CheinCopy(zh: "联系平台客服", en: "Contact platform support").text(lang))
        ]
        if !isLive {
            rows.append((CheinCopy(zh: "自由探索", en: "Free roam").text(lang), CheinCopy(zh: "线下结款，平台不代收", en: "Settled offline, not collected by the platform").text(lang)))
        }
        return rows
    }

    private var topics: [L09SettlementTopic] {
        if isLive {
            return (liveSummary?.topics ?? []).map { (row: L09LiveTopic) -> L09SettlementTopic in L09Live.topic(row) }
        }
        return L09SettlementData.topics
    }

    private var ledgers: [L09SettlementLedger] {
        if isLive {
            return liveLedger.map { (row: L09LiveLedgerRow) -> L09SettlementLedger in L09Live.ledger(row) }
        }
        return L09SettlementData.ledgers
    }

    private var sessions: [L09SettlementSession] {
        if isLive {
            return (liveSummary?.sessions ?? []).map { (row: L09LiveSession) -> L09SettlementSession in L09Live.session(row) }
        }
        return owner ? L09SettlementData.sessions : []
    }

    private var owner: Bool {
        if isLive { return liveSummary?.isOwner ?? false }
        return mode != "admin"
    }

    private var withdraw: String {
        if isLive {
            guard let funds = liveFunds, funds.amountsKnown else { return "unknown" }
            return funds.withdrawablePositive ? "positive" : "zero"
        }
        if mode == "zero-balance" { return "zero" }
        if mode == "admin" { return "unknown" }
        return "positive"
    }

    var body: some View {
        OfficePage(title: CheinCopy(zh: "俱乐部结算", en: "Club settlement")) {
            content
                .id(mode)
                .transition(.opacity)
        }
        .animation(CheinMotion.push, value: mode)
        .officeSheet(item: $sheet) { item in
            OfficeSheetCard { sheetBody(item) }
        }
        .cheinWithdrawalContact(isPresented: $askWithdraw)
        .task(id: reloading) {
            guard reloading else { return }
            if live != nil {
                reloading = false
                liveRun += 1
                return
            }
            try? await Task.sleep(nanoseconds: OfficeWait.save)
            guard !Task.isCancelled, reloading else { return }
            reloading = false
            reloaded += 1
            mode = "normal"
        }
        .task(id: liveRun) { await loadLive() }
        .officeSheet(isPresented: $signingIn, kind: .tall, onDismiss: { liveRun += 1 }) {
            signInSheet
        }
        .officeAlert(isPresented: $askSettle) {
            OfficeDialog(
                title: CheinCopy(zh: "标记已线下结清？", en: "Mark settled offline?"),
                confirm: CheinCopy(zh: "标记已结清", en: "Mark settled"),
                onConfirm: {
                    askSettle = false
                    office.report(CheinCopy(zh: "已标记结清", en: "Marked settled"), .success)
                }
            )
        }
        .task(id: mode) {
            guard mode == "export-failed", live == nil else { return }
            try? await Task.sleep(nanoseconds: OfficeWait.search)
            guard !Task.isCancelled, mode == "export-failed" else { return }
            office.report(CheinCopy(zh: "导出失败，请重试", en: "Export failed. Try again."), .warning)
        }
        .cheinHaptic(.success, trigger: reloaded)
        .cheinHaptic(.selection, trigger: picks)
    }

    @MainActor @ViewBuilder private var signInSheet: some View {
        if let live {
            live.l09SignInView()
        }
    }

    /// Back from one club's settlement returns to the club list when there is more than one club.
    // MARK: live reads

    @MainActor private func loadLive() async {
        guard let live else { return }
        guard live.l09SettlementOpen else { mode = "unavailable"; return }
        guard live.l09SignedIn else { mode = "signed-out"; return }
        if let club = liveClub {
            await loadClub(club, live: live)
            return
        }
        mode = "loading"
        let result: CheinLoad<[L09OwnedClub]> = await live.l09SettlementClubs()
        guard !Task.isCancelled else { return }
        switch result {
        case .loading:
            return
        case .empty:
            liveClubs = []
            mode = "no-club"
        case .failed(let message):
            fail(message)
        case .loaded(let clubs):
            liveClubs = clubs
            if let only = clubs.first(where: { $0.id == pickedClub }) ?? (clubs.count == 1 ? clubs.first : nil) {
                liveClub = only
                await loadClub(only, live: live)
            } else {
                mode = clubs.isEmpty ? "no-club" : "clubs"
            }
        }
    }

    @MainActor private func loadClub(_ club: L09OwnedClub, live: L09ClubOfficeData) async {
        mode = "loading"
        liveSummary = nil
        liveLedger = []
        liveLedgerFailed = false
        liveFunds = nil
        liveFundsFailed = false
        let result: CheinLoad<L09LiveSummary> = await live.l09SettlementSummary(clubID: club.id)
        guard !Task.isCancelled else { return }
        let summary: L09LiveSummary
        switch result {
        case .loading:
            return
        case .failed(let message):
            fail(message)
            return
        case .empty:
            summary = L09LiveSummary(settledAmountText: nil, unverifiedCount: 0, topics: [], sessions: [], isOwner: false, personal: true)
        case .loaded(let value):
            summary = value
        }
        liveSummary = summary
        mode = summary.isEmpty ? "empty" : "normal"
        if summary.isOwner {
            await loadLedger(club.id, live: live)
        }
        await loadFunds(live: live)
    }

    @MainActor private func loadLedger(_ clubID: Int, live: L09ClubOfficeData) async {
        liveLedgerFailed = false
        let result: CheinLoad<[L09LiveLedgerRow]> = await live.l09DirectLedger(clubID: clubID)
        guard !Task.isCancelled else { return }
        switch result {
        case .loaded(let rows): liveLedger = rows
        case .failed: liveLedger = []; liveLedgerFailed = true
        case .empty, .loading: liveLedger = []
        }
    }

    @MainActor private func loadFunds(live: L09ClubOfficeData) async {
        liveFundsFailed = false
        let result: CheinLoad<L09LiveFunds> = await live.l09Funds()
        guard !Task.isCancelled else { return }
        switch result {
        case .loaded(let funds): liveFunds = funds
        case .failed: liveFunds = nil; liveFundsFailed = true
        case .empty, .loading: liveFunds = nil
        }
    }

    private func fail(_ message: String) {
        if message == L09LoadMessage.offline {
            liveMessage = ""
            mode = "offline"
        } else {
            liveMessage = message
            mode = "error"
        }
    }

    /// Cards built from plain buttons report the tap with the same selection tick as the office rows.
    private func present(_ item: L09SettlementSheet) {
        picks += 1
        sheet = item
    }

    /// 联系客服: live pages open the platform support contact; the prototype only confirms.
    private func contactSupport() {
        if isLive {
            askWithdraw = true
        } else {
            office.report(CheinCopy(zh: "已为你接通客服", en: "Connected you to support"), .success)
        }
    }

    @ViewBuilder
    private var content: some View {
        switch mode {
        case "loading":
            OfficeLoading(label: CheinCopy(zh: "正在加载结算数据", en: "Loading settlement data"))
        case "missing-param":
            OfficeStatus(
                symbol: "exclamationmark.triangle",
                title: CheinCopy(zh: "链接已失效", en: "Link has expired"),
                actionTitle: CheinCopy(zh: "返回", en: "Back"),
                primary: false,
                hugAction: true,
                action: { office.back() }
            )
        case "signed-out":
            L09SignedOutStatus(
                detail: CheinCopy(zh: "请登录后查看", en: "Log in to view"),
                onSignIn: { signingIn = true }
            )
        case "unavailable":
            OfficeStatus(symbol: "exclamationmark.triangle",
                         title: CheinCopy(zh: "此功能暂不可用", en: "This feature is currently unavailable"))
        case "no-club":
            OfficeStatus(
                symbol: "tray",
                title: CheinCopy(zh: "还没有平台分润记录", en: "No platform revenue-share records yet"),
                detail: CheinCopy(zh: "主题有报名并完成结算后，分润会出现在这里", en: "Once a theme has sign-ups and settlement completes, revenue share will appear here")
            )
        case "error":
            OfficeStatus(
                symbol: "exclamationmark.triangle",
                title: CheinCopy(zh: "结算数据暂不可用", en: "Settlement data is unavailable right now"),
                detail: liveMessage.isEmpty
                    ? CheinCopy(zh: "结算数据需要重新加载", en: "Settlement data needs to be reloaded")
                    : CheinCopy(zh: liveMessage, en: liveMessage),
                actionTitle: CheinCopy(zh: "重新加载", en: "Reload"),
                busy: reloading,
                hugAction: true,
                action: { reloading = true }
            )
        case "offline":
            VStack(alignment: .leading, spacing: 0) {
                // Only the prototype has a cached copy to keep showing.
                if live == nil {
                    OfficeBanner(copy: CheinCopy(zh: "网络未连接，显示的是上次缓存的内容", en: "No connection; showing content cached last time"))
                }
                OfficeStatus(
                    symbol: "wifi.slash",
                    title: CheinCopy(zh: "网络连接失败", en: "Network connection failed"),
                    detail: CheinCopy(zh: "网络没有连上", en: "Couldn’t connect to the network"),
                    actionTitle: CheinCopy(zh: "重新加载", en: "Reload"),
                    busy: reloading,
                    hugAction: true,
                    action: { reloading = true }
                )
            }
        case "clubs":
            clubPicker
        default:
            ledgerBody
        }
    }

    // MARK: clubs — 选择要查看结算的俱乐部

    private var clubPicker: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            OfficeText(copy: CheinCopy(zh: "选择要查看结算的俱乐部", en: "Choose a club to view settlement"), style: .subhead, weight: .semibold, color: CheinColor.textSecondary)
                .padding(.horizontal, CheinSpace.side)
            L09SettlementCard {
                if !isLive {
                    ForEach(Array(L09SettlementData.clubs.enumerated()), id: \.offset) { index, club in
                        L09SettlementRow(title: club, divided: index > 0) {
                            office.open("club-settlement?state=normal")
                        }
                    }
                } else {
                    ForEach(Array(liveClubs.enumerated()), id: \.offset) { index, club in
                        L09SettlementRow(title: L09Live.server(club.name), divided: index > 0) {
                            office.open("club-settlement?settleClub=\(club.id)")
                        }
                    }
                }
            }
        }
    }

    // MARK: normal / admin / zero-balance / empty

    /// Live: the funds stages show for the owner or the personal view (MP settlement wxml:13); the prototype: owner only.
    private var showsFunds: Bool { isLive || owner }

    /// club-ops.js order: hero 已入账分润 → stage figures → 联系平台客服提现 → 个人收款 → 各场次结算 → 各主题结算
    /// → 自由探索结算. The empty state shows the direct ledger, the stages, 个人收款 and the empty box.
    private var ledgerBody: some View {
        VStack(alignment: .leading, spacing: 0) {
            if mode == "empty" {
                if owner, !ledgers.isEmpty || liveLedgerFailed {
                    directPay
                }
                if showsFunds {
                    funds
                        .padding(.top, CheinSpace.side)
                }
                payoutCard
                OfficeStatus(
                    symbol: "tray",
                    title: CheinCopy(zh: "还没有平台分润记录", en: "No platform revenue-share records yet"),
                    detail: CheinCopy(zh: "主题有报名并完成结算后，分润会出现在这里", en: "Once a theme has sign-ups and settlement completes, revenue share will appear here")
                )
            } else {
                profit
            }
        }
    }

    /// `B.row({ title: '个人收款', value: '已绑定', tone: 'ok' })` (margin-top 12) → club-payout.
    @ViewBuilder private var payoutCard: some View {
        if isLive {
            // WP-01 (old `ClubPayoutReceiverLink`): the owner's 个人收款 for this real club; its status is read there.
            if owner, let club = liveClub {
                L09SettlementCard {
                    L09SettlementRow(title: CheinCopy(zh: "个人收款", en: "Personal payments")) {
                        office.open(CheinLink.to("club-payout") + "?clubId=\(club.id)")
                    }
                }
                .padding(.top, CheinRadius.s)
            }
        } else {
            #if DEBUG
            // Preview prototype only: the sample owner's bound receiver.
            if owner {
                L09SettlementCard {
                    L09SettlementRow(
                        title: CheinCopy(zh: "个人收款", en: "Personal payments"),
                        value: CheinCopy(zh: "已绑定", en: "Linked"),
                        valueColor: CheinColor.success
                    ) {
                        office.open(CheinLink.to("club-payout") + "?clubId=42&state=bound")
                    }
                }
                .padding(.top, CheinRadius.s)
            }
            #endif
        }
    }

    #if DEBUG
    /// Owner-only reference block (preview prototype only). Marking settled only confirms; it does not write a ledger.
    private var freeRoam: some View {
        VStack(alignment: .leading, spacing: 0) {
            L09SettlementSection(CheinCopy(zh: "自由探索结算", en: "Free-roam settlement")) {
                Button { present(.stage) } label: {
                    Image(systemName: "info.circle")
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textSecondary)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(ClubPressStyle())
                .accessibilityLabel(Text(CheinCopy(zh: "说明", en: "About").text(lang)))
            }
            L09SettlementCard {
                VStack(alignment: .leading, spacing: CheinRadius.s + 2) {
                    HStack(alignment: .center, spacing: CheinSpace.side) {
                        OfficeText(copy: CheinCopy(zh: "外滩夜行 · 老码头", en: "Bund Night Walk · Old Dock"), style: .subhead, weight: .semibold)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        L09Dot(tone: CheinColor.warning, word: CheinCopy(zh: "待线下结款", en: "Settle offline"))
                    }
                    HStack(spacing: CheinRadius.xs) {
                        CheinButton(CheinCopy(zh: "标记已结清", en: "Mark settled").text(lang), kind: .secondary) {
                            askSettle = true
                        }
                        CheinButton(CheinCopy(zh: "导出", en: "Export").text(lang), kind: .secondary) {
                            office.report(CheinCopy(zh: "对账表已生成", en: "Statement ready"), .success)
                        }
                    }
                }
                .padding(CheinSpace.side)
            }
            .padding(.top, CheinRadius.s)
        }
    }
    #endif

    /// 俱乐部直接付款 + the 联系客服 note.
    private var directPay: some View {
        VStack(alignment: .leading, spacing: 0) {
            L09SettlementSection(CheinCopy(zh: "俱乐部直接付款", en: "Club pays directly"))
            L09SettlementCard {
                if liveLedgerFailed {
                    L09SettlementRow(
                        title: CheinCopy(zh: "直接付款记录暂不可用", en: "Direct payments are unavailable right now"),
                        value: CheinCopy(zh: "重试", en: "Retry")
                    ) {
                        guard let live, let club = liveClub else { return }
                        Task { await loadLedger(club.id, live: live) }
                    }
                } else {
                    ForEach(Array(ledgers.enumerated()), id: \.offset) { index, item in
                        L09SettlementRow(
                            title: item.title,
                            subtitle: item.subtitle,
                            value: CheinCopy(zh: item.amount, en: item.amount),
                            divided: index > 0
                        ) {
                            sheet = .ledger(index)
                        }
                    }
                }
            }
            .padding(.top, CheinRadius.s)
            // `.clubs-b-note`: one 联系客服 link.
            Button {
                contactSupport()
            } label: {
                OfficeText(copy: CheinCopy(zh: "联系客服", en: "Contact support"), style: .footnote, weight: .semibold, color: CheinColor.textSecondary)
                    .frame(minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
            }
            .buttonStyle(ClubPressStyle())
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private var pendingText: String {
        if isLive { return liveFunds?.pendingText ?? "" }
        #if DEBUG
        return "3,072"
        #else
        return ""
        #endif
    }

    private var disputedText: String {
        if isLive { return liveFunds?.disputedText ?? "" }
        #if DEBUG
        return "1,280"
        #else
        return ""
        #endif
    }

    private var withdrawableText: String {
        if isLive {
            // Unknown amounts say so in words (the 金额暂时无法确认 note above explains), never a dash.
            guard let funds = liveFunds, funds.amountsKnown else { return CheinCopy(zh: "待确认", en: "Unconfirmed").text(lang) }
            return funds.withdrawableText
        }
        #if DEBUG
        return withdraw == "zero" ? "0" : "8,128"
        #else
        return ""
        #endif
    }

    /// `P.c7.stat` 待结算 · 客诉中 · 可提现 (dots ink3 / orange / green); a tap explains the stages.
    private var funds: some View {
        VStack(alignment: .leading, spacing: 0) {
            if isLive, liveFundsFailed {
                L09SettlementCard {
                    L09SettlementRow(
                        title: CheinCopy(zh: "资金加载失败", en: "Couldn't load funds"),
                        value: CheinCopy(zh: "重试", en: "Retry")
                    ) {
                        guard let live else { return }
                        Task { await loadFunds(live: live) }
                    }
                }
            } else if isLive, liveFunds == nil {
                // Live with no funds read (yet): an honest line instead of three empty figures.
                OfficeText(copy: CheinCopy(zh: "暂无资金数据", en: "No funds data yet"), style: .footnote, color: CheinColor.textTertiary)
                    .padding(.horizontal, CheinSpace.side)
            } else {
                if isLive, let known = liveFunds?.amountsKnown, !known {
                    OfficeText(copy: CheinCopy(zh: "金额暂时无法确认", en: "Amounts can't be confirmed right now"), style: .footnote, color: CheinColor.textTertiary)
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.bottom, CheinRadius.xs)
                }
                Button { present(.stage) } label: {
                    L09Stats(items: [
                        L09StatItem(value: pendingText, label: CheinCopy(zh: "待结算", en: "Pending"), dot: CheinColor.textTertiary),
                        L09StatItem(value: disputedText, label: CheinCopy(zh: "客诉中", en: "In dispute"), dot: CheinColor.warning),
                        L09StatItem(value: withdrawableText, label: CheinCopy(zh: "可提现", en: "Withdrawable"), dot: CheinColor.success)
                    ])
                    .contentShape(Rectangle())
                }
                .buttonStyle(ClubPressStyle())
                .accessibilityHint(Text(CheinCopy(zh: "查看资金阶段说明", en: "Explains the funding stages").text(lang)))
                if let periods = liveFunds?.complaintPeriod, !periods.isEmpty {
                    VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                        ForEach(Array(periods.enumerated()), id: \.offset) { _, period in
                            OfficeText(
                                copy: CheinCopy(zh: "客诉期 \(period.amountText) · \(period.availableDate) 后可提现",
                                                en: "Complaint period \(period.amountText) · withdrawable after \(period.availableDate)"),
                                style: .footnote,
                                color: CheinColor.textTertiary
                            )
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinRadius.xs)
                }
            }
        }
    }

    private var complaintWaiting: Bool {
        !(liveFunds?.complaintPeriod.isEmpty ?? true)
    }

    private var withdrawReason: CheinCopy {
        if isLive {
            if withdraw == "zero" {
                return complaintWaiting
                    ? CheinCopy(zh: "客诉期结束后可提现", en: "Withdrawable after the complaint period ends")
                    : CheinCopy(zh: "当前没有可提现金额", en: "Nothing is withdrawable right now")
            }
            return CheinCopy(zh: "可提现余额待确认", en: "Withdrawable balance not yet confirmed")
        }
        return withdraw == "zero"
            ? CheinCopy(zh: "客诉期结束后可提现", en: "Withdrawable after the complaint period ends")
            : CheinCopy(zh: "仅主理人可发起提现", en: "Only the club host can start a withdrawal")
    }

    /// Live: the credited card follows the topic rows, and the withdraw button only while withdrawals are on.
    @MainActor private var showsWithdraw: Bool {
        guard isLive else { return true }
        return (live?.l09WithdrawalOpen ?? false) && !(liveSummary?.isEmpty ?? true)
    }

    private var creditedText: String {
        if let summary = liveSummary {
            return summary.settledAmountText ?? CheinCopy(zh: "金额待核验", en: "Amount pending verification").text(lang)
        }
        #if DEBUG
        if !isLive { return "¥12,480.00" }
        #endif
        return CheinCopy(zh: "金额待核验", en: "Amount pending verification").text(lang)
    }

    private var profit: some View {
        let reason = withdrawReason
        let title = CheinCopy(zh: "联系平台客服提现", en: "Contact platform support to withdraw").text(lang)
        let unverified = liveSummary?.unverifiedCount ?? 0
        return VStack(alignment: .leading, spacing: 0) {
            if !isLive || !topics.isEmpty {
                // `B.hero('12,480.00', '已入账分润', '¥')` — the page's one big number.
                L09Hero(value: creditedText, label: CheinCopy(zh: "已入账分润", en: "Credited revenue share"))
                    .padding(.top, CheinRadius.xs / 2)
                if unverified > 0 {
                    OfficeText(
                        copy: CheinCopy(zh: "\(unverified) 笔已结算记录缺少入账证据，合计待核验",
                                        en: "\(unverified) settled records lack credit evidence; the total is pending verification"),
                        style: .caption,
                        color: CheinColor.textTertiary
                    )
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinRadius.xs / 2)
                }
            }

            if showsFunds {
                funds
                    .padding(.top, CheinSpace.titleToContent)
            }

            if showsWithdraw {
                Group {
                    if withdraw == "positive" {
                        CheinButton(title) {
                            askWithdraw = true
                        }
                    } else {
                        // Looks dimmed like the prototype, but a tap still says why it is unavailable.
                        CheinButton(title, kind: .secondary, haptic: .light) {
                            office.report(reason, .warning)
                        }
                        .opacity(0.45)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.titleToContent)
                .accessibilityLabel(Text(withdrawLabel))

                if withdraw != "positive" {
                    // `.clubs-b-hint`.
                    OfficeText(copy: reason, style: .caption, color: CheinColor.textTertiary, alignment: .center)
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.top, CheinRadius.xs)
                }
            }

            payoutCard

            if !sessions.isEmpty {
                L09SettlementSection(CheinCopy(zh: "各场次结算", en: "Settlement by session"))
                    .padding(.top, CheinRadius.s)
                L09SettlementCard {
                    ForEach(Array(sessions.enumerated()), id: \.offset) { index, item in
                        sessionRow(item, index: index)
                    }
                }
                .padding(.top, CheinRadius.xs)
            }

            if !topics.isEmpty {
                L09SettlementSection(CheinCopy(zh: "各主题结算", en: "Settlement by theme"))
                    .padding(.top, CheinRadius.s)
                L09SettlementCard {
                    ForEach(Array(topics.enumerated()), id: \.offset) { index, topic in
                        topicRow(topic, index: index)
                    }
                }
                .padding(.top, CheinRadius.xs)
            }

            // Live owners keep the direct ledger (the mini-program's 俱乐部直接付款) after the theme rows.
            if isLive, owner, !ledgers.isEmpty || liveLedgerFailed {
                directPay
                    .padding(.top, CheinRadius.s)
            }

            #if DEBUG
            if !isLive, owner {
                freeRoam
                    .padding(.top, CheinRadius.s)
            }
            #endif
        }
    }

    /// `.clubs-b-row` (top aligned): name bold, `date · 销售额 gross`, the net amount and a chevron.
    private func sessionRow(_ session: L09SettlementSession, index: Int) -> some View {
        Button { present(isLive ? .liveSession(index) : .session) } label: {
            HStack(alignment: .top, spacing: CheinRadius.s) {
                VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                    OfficeText(copy: session.name, style: .subhead, weight: .semibold)
                    Text(session.date.text(lang) + " · " + CheinCopy(zh: "销售额 \(session.gross)", en: "Sales \(session.gross)").text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textTertiary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Text(session.net)
                    .font(.chein(.subhead, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(CheinColor.textPrimary)
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinRadius.s + 2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .overlay(alignment: .top) {
                if index > 0 {
                    Rectangle()
                        .fill(CheinColor.separator)
                        .frame(height: 0.5)
                        .padding(.leading, CheinSpace.side)
                }
            }
        }
        .buttonStyle(L09SettlementRowPress())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }

    /// `B.row({ html: name, sub: lines[3], right: amount + chip })` inside one card.
    private func topicRow(_ topic: L09SettlementTopic, index: Int) -> some View {
        Button { present(.topic(index)) } label: {
            HStack(alignment: .center, spacing: CheinRadius.s) {
                VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                    OfficeText(copy: topic.name, style: .subhead, weight: .semibold)
                    if let status = topic.lines.last {
                        Text(status.joined(lang))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textTertiary)
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .trailing, spacing: CheinRadius.xs / 2) {
                    Text(topic.amount)
                        .font(.chein(.body, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(CheinColor.textPrimary)
                    L09Dot(tone: topic.ok ? CheinColor.success : CheinColor.warning, word: topic.chip)
                }
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinRadius.s)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight + CheinRadius.xs, alignment: .leading)
            .contentShape(Rectangle())
            .overlay(alignment: .top) {
                if index > 0 {
                    Rectangle()
                        .fill(CheinColor.separator)
                        .frame(height: 0.5)
                        .padding(.leading, CheinSpace.side)
                }
            }
        }
        .buttonStyle(L09SettlementRowPress())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(topic.a11y.text(lang)))
        .accessibilityValue(Text("\(topic.amount), \(topic.chip.text(lang))"))
        .accessibilityAddTraits(.isButton)
    }

    private var withdrawLabel: String {
        switch withdraw {
        case "zero":
            return CheinCopy(zh: "联系平台客服提现，当前可提现为 0", en: "Contact platform support to withdraw. Withdrawable is currently ¥0").text(lang)
        case "unknown":
            return CheinCopy(zh: "联系平台客服提现，可提现余额待确认", en: "Contact platform support to withdraw. Withdrawable balance not yet confirmed").text(lang)
        default:
            return CheinCopy(zh: "联系平台客服提现", en: "Contact platform support to withdraw").text(lang)
        }
    }

    /// The prototype's sample session sheet (preview builds only; live rows open `.liveSession`).
    @ViewBuilder private var prototypeSessionSheet: some View {
        #if DEBUG
        if let session = L09SettlementData.sessions.first {
            L09SettlementSheetBody(title: CheinCopy(zh: "本场结算明细", en: "This session's settlement details")) {
                L09SettlementKVList(rows: [
                    (CheinCopy(zh: "日期", en: "Date").text(lang), session.date.text(lang)),
                    (CheinCopy(zh: "销售额", en: "Sales").text(lang), session.gross),
                    (session.feeLabel.text(lang), session.feeText),
                    (CheinCopy(zh: "商家核销费", en: "Merchant redemption fee").text(lang), session.merchant),
                    (CheinCopy(zh: "本场净入", en: "This session's net income").text(lang), session.net),
                    (CheinCopy(zh: "收款", en: "Payee").text(lang), CheinCopy(zh: "主理人本人 · 微信", en: "Club host (you) · WeChat").text(lang))
                ])
                L09SettlementSheetButton(title: CheinCopy(zh: "查看这场活动", en: "View this event")) {
                    office.open(CheinLink.to("club-topic-detail") + "?topicId=9")
                }
            }
        }
        #else
        EmptyView()
        #endif
    }

    // MARK: sheets — topic / session / ledger / stage

    @ViewBuilder
    private func sheetBody(_ item: L09SettlementSheet) -> some View {
        switch item {
        case .topic(let index):
            let topic = topics[min(max(index, 0), topics.count - 1)]
            let rows = topic.sheetRows.map { line in
                (line.key.text(lang), line.value?.text(lang) ?? "—")
            }
            L09SettlementSheetBody(title: topic.sheetTitle) {
                L09SettlementKVList(rows: rows)
                L09SettlementSheetButton(title: CheinCopy(zh: "复制对账单", en: "Copy statement")) {
                    let statement = ([topic.sheetTitle.text(lang)] + rows.map { "\($0.0) \($0.1)" }).joined(separator: "\n")
                    OfficePasteboard.copy(statement)
                    office.report(CheinCopy(zh: "对账单已复制", en: "Statement copied"), .success)
                }
            }
        case .liveSession(let index):
            let item = sessions[min(max(index, 0), max(sessions.count - 1, 0))]
            L09SettlementSheetBody(title: CheinCopy(zh: "本场结算明细", en: "This session's settlement details")) {
                L09SettlementKVList(rows: [
                    (CheinCopy(zh: "日期", en: "Date").text(lang), item.date.text(lang)),
                    (CheinCopy(zh: "销售额", en: "Sales").text(lang), item.gross),
                    (item.feeLabel.text(lang), item.feeText),
                    (CheinCopy(zh: "商家核销费", en: "Merchant redemption fee").text(lang), item.merchant),
                    (CheinCopy(zh: "本场净入", en: "This session's net income").text(lang), item.net),
                    (CheinCopy(zh: "收款", en: "Payee").text(lang), item.payee.text(lang))
                ])
                L09SettlementSheetButton(title: CheinCopy(zh: "知道了", en: "Got it"), haptic: .light)
            }
        case .session:
            prototypeSessionSheet
        case .ledger(let index):
            let entry = ledgers[min(max(index, 0), ledgers.count - 1)]
            L09SettlementSheetBody(title: entry.title) {
                L09SettlementKVList(rows: [
                    (CheinCopy(zh: "记录编号", en: "Record number").text(lang), entry.record),
                    (CheinCopy(zh: "凭证", en: "Voucher").text(lang), entry.voucher),
                    (CheinCopy(zh: "金额", en: "Amount").text(lang), entry.amount),
                    (CheinCopy(zh: "状态", en: "Status").text(lang), (entry.status ?? CheinCopy(zh: "已计酬", en: "Paid out")).text(lang))
                ])
                L09SettlementSheetButton(title: CheinCopy(zh: "有疑问请联系客服", en: "Contact support if you have questions")) {
                    contactSupport()
                }
            }
        case .stage:
            L09SettlementSheetBody(title: CheinCopy(zh: "资金阶段", en: "Funding stage")) {
                // The prototype's key/value list; 自由探索 only where the free-roam block shows (review host).
                L09SettlementKVList(rows: stageRows)
                L09SettlementSheetButton(title: CheinCopy(zh: "知道了", en: "Got it"), haptic: .light)
                    .padding(.top, CheinRadius.xs / 4)
            }
        }
    }
}

struct ClubPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

func clubPush(_ office: OfficeActions, page: String, leaving: Binding<Bool>) {
    withAnimation(CheinMotion.push) { leaving.wrappedValue = true }
    office.open(CheinLink.to(page))
    Task { @MainActor in
        try? await Task.sleep(nanoseconds: 360_000_000)
        leaving.wrappedValue = false
    }
}

struct ClubFrontSheetModifier<Item: Identifiable, Sheet: View>: ViewModifier {
    @Binding var item: Item?
    let kind: (Item) -> CheinPresentationKind
    let sheet: (Item) -> Sheet

    func body(content: Content) -> some View {
        content.officeSheet(item: $item, kind: kind, content: sheet)
    }
}

struct ClubPushSettle: ViewModifier {
    var leaving: Bool
    @State private var width: CGFloat = 1

    func body(content: Content) -> some View {
        content
            .offset(x: leaving ? -width * 0.3 : 0)
            .animation(CheinMotion.push, value: leaving)
            .background {
                GeometryReader { geo in
                    CheinColor.ground.opacity(0).onAppear { width = max(geo.size.width, 1) }
                }
            }
    }
}

private struct ClubFlag: Identifiable, Equatable {
    let id: String
}

struct ClubBoolSheetModifier<Sheet: View>: ViewModifier {
    @Binding var isPresented: Bool
    let sheet: () -> Sheet
    @State private var flag: ClubFlag?

    func body(content: Content) -> some View {
        content
            .onAppear { flag = isPresented ? ClubFlag(id: "sheet") : nil }
            .onChange(of: isPresented) { _, on in
                flag = on ? ClubFlag(id: "sheet") : nil
            }
            .clubSheet(item: Binding(get: { flag }, set: { new in
                flag = new
                isPresented = new != nil
            })) { _ in
                sheet()
            }
    }
}

extension View {
    func clubSheet<V: View>(isPresented: Binding<Bool>, @ViewBuilder content: @escaping () -> V) -> some View {
        modifier(ClubBoolSheetModifier(isPresented: isPresented, sheet: content))
    }

    func clubSheet<Item: Identifiable, V: View>(
        item: Binding<Item?>,
        kind: @escaping (Item) -> CheinPresentationKind = { _ in .medium },
        @ViewBuilder content: @escaping (Item) -> V
    ) -> some View {
        modifier(ClubFrontSheetModifier(item: item, kind: kind, sheet: content))
    }

    func clubPushSettle(_ leaving: Bool) -> some View {
        modifier(ClubPushSettle(leaving: leaving))
    }
}

#Preview("club-settlement") {
    OfficeStateGallery(states: ["normal", "admin", "zero-balance", "empty", "clubs", "loading", "error", "offline", "missing-param", "signed-out", "export-failed"]) {
        SettlementScreen(state: $0)
    }
}
