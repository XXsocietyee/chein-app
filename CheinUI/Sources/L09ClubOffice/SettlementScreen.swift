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
    @Environment(\.cheinLang) private var lang

    init(state: String) {
        _mode = State(initialValue: state)
    }

    @MainActor private var live: L09ClubOfficeData? { L09Live.data }
    private var isLive: Bool { liveSummary != nil }

    private var topics: [L09SettlementTopic] {
        if let summary = liveSummary {
            return summary.topics.map { (row: L09LiveTopic) -> L09SettlementTopic in L09Live.topic(row) }
        }
        return L09SettlementData.topics
    }

    private var ledgers: [L09SettlementLedger] {
        if liveSummary != nil {
            return liveLedger.map { (row: L09LiveLedgerRow) -> L09SettlementLedger in L09Live.ledger(row) }
        }
        return L09SettlementData.ledgers
    }

    private var sessions: [L09SettlementSession] {
        if let summary = liveSummary {
            return summary.sessions.map { (row: L09LiveSession) -> L09SettlementSession in L09Live.session(row) }
        }
        return owner ? [L09SettlementData.session] : []
    }

    private var owner: Bool {
        if let summary = liveSummary { return summary.isOwner }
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
        OfficePage(title: CheinCopy(zh: "俱乐部结算", en: "Club settlement"), onBack: back) {
            content
                .id(mode)
                .transition(.opacity)
        }
        .animation(CheinMotion.push, value: mode)
        .overlay {
            if let sheet {
                sheetCard(sheet)
                    .id(sheet.id)
            }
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
        .sheet(isPresented: $signingIn, onDismiss: { liveRun += 1 }) {
            signInSheet
        }
        .clubPop(isPresented: $askSettle) {
            OfficeDialog(
                title: CheinCopy(zh: "标记已线下结清？", en: "Mark settled offline?"),
                confirm: CheinCopy(zh: "标记已结清", en: "Mark settled"),
                onConfirm: {
                    askSettle = false
                    office.report(CheinCopy(zh: "对账表已生成", en: "Statement ready"), .success)
                },
                onCancel: { askSettle = false }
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
    private func back() {
        if liveClub != nil, liveClubs.count > 1 {
            liveClub = nil
            liveSummary = nil
            mode = "clubs"
        } else {
            office.back()
        }
    }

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
            if clubs.count == 1, let only = clubs.first {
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
            VStack(alignment: .leading, spacing: CheinSpace.side) {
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
                if liveClubs.isEmpty {
                    ForEach(Array(L09SettlementData.clubs.enumerated()), id: \.offset) { index, club in
                        L09SettlementRow(title: club, divided: index > 0) {
                            mode = "normal"
                        }
                    }
                } else {
                    ForEach(Array(liveClubs.enumerated()), id: \.offset) { index, club in
                        L09SettlementRow(title: L09Live.server(club.name), divided: index > 0) {
                            liveClub = club
                            liveRun += 1
                        }
                    }
                }
            }
        }
    }

    // MARK: normal / admin / zero-balance / empty

    private var ledgerBody: some View {
        VStack(alignment: .leading, spacing: 0) {
            if isLive {
                if owner, !ledgers.isEmpty || liveLedgerFailed {
                    directPay
                }
                // MP settlement wxml:13: the funds stages show for the owner or the personal view (always personal here).
                funds
                // WP-01 (old `ClubPayoutReceiverLink`): the owner's 个人收款 for this real club; its status is read there.
                if owner, let club = liveClub {
                    L09SettlementCard {
                        L09SettlementRow(title: CheinCopy(zh: "个人收款", en: "Personal payments")) {
                            office.open(CheinLink.to("club-payout") + "?clubId=\(club.id)")
                        }
                    }
                    .padding(.top, CheinRadius.s)
                }
            } else if owner {
                directPay
                funds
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
                freeRoam
            }

            if mode == "empty" {
                OfficeStatus(
                    symbol: "tray",
                    title: CheinCopy(zh: "还没有平台分润记录", en: "No platform revenue-share records yet"),
                    detail: CheinCopy(zh: "主题有报名并完成结算后，分润会出现在这里", en: "Once a theme has sign-ups and settlement completes, revenue share will appear here")
                )
                .padding(.top, CheinSpace.titleToContent)
            } else {
                profit
            }
        }
    }

    /// Owner-only reference block. Marking settled only confirms; it does not write a ledger.
    private var freeRoam: some View {
        VStack(alignment: .leading, spacing: 0) {
            L09SettlementSection(CheinCopy(zh: "自由探索结算（参考）", en: "Free-roam settlement (reference)"))
            L09SettlementCard {
                L09SettlementRow(
                    title: CheinCopy(zh: "外滩夜行 · 老码头", en: "Bund Night Walk · Old Dock"),
                    subtitle: CheinCopy(zh: "参考金额，平台不代收代付，由主办方与店铺线下结款", en: "Reference only. The platform does not collect or pay this. The host and the shop settle offline."),
                    value: CheinCopy(zh: "待线下结款", en: "Settle offline")
                ) { askSettle = true }
            }
            CheinButton(CheinCopy(zh: "标记已线下结清？", en: "Mark settled offline?").text(lang)) {
                askSettle = true
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.s)
        }
        .padding(.top, CheinSpace.titleToContent)
    }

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
            HStack(spacing: CheinRadius.xs) {
                OfficeText(copy: CheinCopy(zh: "有疑问请联系客服", en: "Contact support if you have questions"), style: .caption, color: CheinColor.textTertiary)
                Button {
                    contactSupport()
                } label: {
                    OfficeText(copy: CheinCopy(zh: "联系客服", en: "Contact support"), style: .footnote, weight: .semibold)
                        .frame(minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(ClubPressStyle())
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private var pendingText: String {
        if isLive { return liveFunds?.pendingText ?? "—" }
        return "¥3,072"
    }

    private var disputedText: String {
        if isLive { return liveFunds?.disputedText ?? "—" }
        return "¥1,280"
    }

    private var withdrawableText: String {
        if isLive {
            guard let funds = liveFunds, funds.amountsKnown else { return "—" }
            return funds.withdrawableText
        }
        return withdraw == "zero" ? "¥0" : "¥8,128"
    }

    /// 资金: the three stage tiles; each one, and 说明, explains the stages.
    private var funds: some View {
        VStack(alignment: .leading, spacing: 0) {
            L09SettlementSection(CheinCopy(zh: "资金", en: "Funds")) {
                Button { present(.stage) } label: {
                    HStack(spacing: CheinRadius.xs / 4) {
                        OfficeText(copy: CheinCopy(zh: "说明", en: "Description"), style: .footnote, weight: .medium, color: CheinColor.textSecondary)
                        Image(systemName: "info.circle")
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                            .accessibilityHidden(true)
                    }
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
                }
                .buttonStyle(ClubPressStyle())
                .accessibilityLabel(Text(CheinCopy(zh: "资金阶段说明", en: "Funding stage details").text(lang)))
            }
            if isLive, liveFundsFailed {
                L09SettlementCard {
                    L09SettlementRow(
                        title: CheinCopy(zh: "加载失败", en: "Couldn't load"),
                        value: CheinCopy(zh: "重试", en: "Retry")
                    ) {
                        guard let live else { return }
                        Task { await loadFunds(live: live) }
                    }
                }
            } else {
                if isLive, let known = liveFunds?.amountsKnown, !known {
                    OfficeText(copy: CheinCopy(zh: "金额暂时无法确认", en: "Amounts can't be confirmed right now"), style: .footnote, color: CheinColor.textTertiary)
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.bottom, CheinRadius.xs)
                }
                HStack(alignment: .top, spacing: CheinRadius.xs) {
                    L09SettlementStat(value: pendingText, label: CheinCopy(zh: "待结算（活动未结束）", en: "Awaiting settlement (event not ended)")) { sheet = .stage }
                    L09SettlementStat(value: disputedText, label: CheinCopy(zh: "客诉处理中", en: "Complaint in progress")) { sheet = .stage }
                    L09SettlementStat(value: withdrawableText, label: CheinCopy(zh: "可提现", en: "Withdrawable")) { sheet = .stage }
                }
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinSpace.side)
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
        return "¥12,480.00"
    }

    private var profit: some View {
        let reason = withdrawReason
        let title = CheinCopy(zh: "联系平台客服提现", en: "Contact platform support to withdraw").text(lang)
        let unverified = liveSummary?.unverifiedCount ?? 0
        return VStack(alignment: .leading, spacing: 0) {
            if !isLive || !topics.isEmpty {
                L09SettlementCard {
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        OfficeText(copy: CheinCopy(zh: "已入账分润", en: "Credited revenue share"), style: .footnote, color: CheinColor.textTertiary)
                        Text(creditedText)
                            .font(.chein(.largeTitle, weight: .heavy))
                            .monospacedDigit()
                            .foregroundStyle(CheinColor.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                        if unverified > 0 {
                            OfficeText(
                                copy: CheinCopy(zh: "\(unverified) 笔已结算记录缺少入账证据，合计待核验",
                                                en: "\(unverified) settled records lack credit evidence; the total is pending verification"),
                                style: .caption,
                                color: CheinColor.textTertiary
                            )
                        }
                    }
                    .padding(CheinSpace.side)
                    .accessibilityElement(children: .combine)
                }
                .padding(.top, owner || isLive ? CheinRadius.s : 0)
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
                .padding(.top, CheinRadius.s)
                .accessibilityLabel(Text(withdrawLabel))

                if withdraw != "positive" {
                    OfficeText(copy: reason, style: .caption, color: CheinColor.textTertiary, alignment: .center)
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.top, CheinRadius.xs)
                }
            }

            if !sessions.isEmpty {
                L09SettlementSection(CheinCopy(zh: "各场次结算", en: "Settlement by session"))
                L09SettlementCard {
                    ForEach(Array(sessions.enumerated()), id: \.offset) { index, item in
                        sessionRow(item, index: index)
                    }
                }
            }

            if !topics.isEmpty {
                L09SettlementSection(CheinCopy(zh: "各主题结算", en: "Settlement by theme"))
                VStack(spacing: CheinRadius.s) {
                    ForEach(Array(topics.enumerated()), id: \.offset) { index, topic in
                        topicCard(topic, index: index)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
            }

            OfficeText(
                copy: CheinCopy(zh: "金额以平台入账记录为准，前端不做计算", en: "Amounts follow platform ledger records; the app does no calculations"),
                style: .caption,
                color: CheinColor.textTertiary,
                alignment: .center
            )
            .frame(maxWidth: .infinity)
            .padding(.top, CheinSpace.side)
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private func sessionRow(_ session: L09SettlementSession, index: Int) -> some View {
        Button { present(isLive ? .liveSession(index) : .session) } label: {
            VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                HStack(alignment: .firstTextBaseline, spacing: CheinSpace.side) {
                    OfficeText(copy: session.name, style: .subhead, weight: .semibold)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(session.net)
                        .font(.chein(.subhead, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(CheinColor.textPrimary)
                }
                Group {
                    OfficeText(copy: session.date, style: .footnote, color: CheinColor.textTertiary)
                    OfficeText(copy: CheinCopy(zh: "销售额 \(session.gross)", en: "Sales \(session.gross)"), style: .footnote, color: CheinColor.textTertiary)
                    OfficeText(copy: CheinCopy(zh: "\(session.feeLabel.zh) \(session.feeText)", en: "\(session.feeLabel.en) \(session.feeText)"), style: .footnote, color: CheinColor.textTertiary)
                    OfficeText(copy: CheinCopy(zh: "商家核销费 \(session.merchant)", en: "Merchant redemption fee \(session.merchant)"), style: .footnote, color: CheinColor.textTertiary)
                    OfficeText(copy: session.payee, style: .footnote, color: CheinColor.textTertiary)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinRadius.s)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .overlay(alignment: .top) {
                if index > 0 {
                    VStack(spacing: 0) {
                        Divider()
                    }
                    .padding(.leading, CheinSpace.side)
                }
            }
        }
        .buttonStyle(L09SettlementRowPress())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }

    private func topicCard(_ topic: L09SettlementTopic, index: Int) -> some View {
        Button { present(.topic(index)) } label: {
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                HStack(alignment: .firstTextBaseline, spacing: CheinSpace.side) {
                    OfficeText(copy: topic.name, style: .body, weight: .bold)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(topic.amount)
                        .font(.chein(.subhead, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(CheinColor.textPrimary)
                }
                HStack(alignment: .bottom, spacing: CheinSpace.side) {
                    VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                        ForEach(Array(topic.lines.enumerated()), id: \.offset) { _, line in
                            Text(line.joined(lang))
                                .font(.chein(.footnote))
                                .foregroundStyle(CheinColor.textTertiary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        if topic.showPaid {
                            Text(topic.paid.joined(lang))
                                .font(.chein(.footnote))
                                .foregroundStyle(CheinColor.textTertiary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    HStack(spacing: CheinRadius.xs) {
                        L09SettlementBadge(copy: topic.chip, ok: topic.ok)
                        Image(systemName: "chevron.right")
                            .font(.chein(.caption, weight: .semibold))
                            .foregroundStyle(CheinColor.textTertiary)
                            .accessibilityHidden(true)
                    }
                }
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .contentShape(CheinRadius.continuous(CheinRadius.card))
        }
        .buttonStyle(L09SettlementCardPress())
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

    // MARK: sheets — topic / session / ledger / stage

    private func sheetCard(_ item: L09SettlementSheet) -> some View {
        OfficePresenter(onDismiss: { sheet = nil }) {
            sheetBody(item)
        }
    }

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
            let session = L09SettlementData.session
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
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    OfficeText(copy: CheinCopy(zh: "待结算（活动未结束）：活动结束后进入客诉期。", en: "Awaiting settlement (event not ended): The complaint period starts after the event ends."), style: .footnote, color: CheinColor.textSecondary)
                    OfficeText(copy: CheinCopy(zh: "客诉处理中：客诉期内的金额暂不可提现。", en: "Complaint in progress: Amounts within the complaint period can't be withdrawn yet."), style: .footnote, color: CheinColor.textSecondary)
                    OfficeText(copy: CheinCopy(zh: "可提现：可以联系平台客服发起提现。", en: "Withdrawable: contact platform support to start a withdrawal."), style: .footnote, color: CheinColor.textSecondary)
                }
                L09SettlementSheetButton(title: CheinCopy(zh: "知道了", en: "Got it"), haptic: .light)
                    .padding(.top, CheinRadius.xs / 4)
            }
        }
    }
}

private let clubSheetPortion: CGFloat = 0.62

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

struct ClubSheetLayer<Content: View>: View {
    var presented: Bool
    var covered: Bool
    var showsScrim: Bool
    var card: Bool
    var startsOpen: Bool
    let onDismiss: () -> Void
    let onHidden: () -> Void
    @ViewBuilder var content: () -> Content

    @State private var rest: CGFloat = 1
    @State private var drag: CGFloat = 0
    @State private var dragging = false
    @State private var armed = false
    @State private var hiding = false
    @State private var tucked = false
    @State private var sheetHeight: CGFloat = 1
    @State private var pulls = 0
    @State private var snapArmed = false
    @State private var hideTask: Task<Void, Never>?

    var body: some View {
        GeometryReader { geo in
            let screen = max(geo.size.height, 1)
            let limit = sheetHeight > 1 ? sheetHeight : screen * clubSheetPortion
            let raw = screen * rest + drag
            let travel = L09Feel.resist(raw, range: 0...CGFloat.greatestFiniteMagnitude)
            let fade = max(0, 1 - min(travel, limit) / limit)
            ZStack(alignment: .bottom) {
                if showsScrim {
                    CheinColor.ground.opacity(0.72 * fade)
                        .ignoresSafeArea()
                        .contentShape(Rectangle())
                        .onTapGesture { requestDismiss() }
                }
                VStack(spacing: 0) {
                    if !card {
                        Capsule()
                            .fill(CheinColor.textTertiary)
                            .frame(width: CheinSpace.rowHeight, height: CheinRadius.xs / 2)
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                            .contentShape(Rectangle())
                    }
                    content()
                }
                .frame(maxWidth: .infinity, maxHeight: card ? nil : screen * clubSheetPortion, alignment: .bottom)
                .background {
                    if !card {
                        CheinColor.ground.ignoresSafeArea(edges: .bottom)
                    }
                }
                .background {
                    GeometryReader { cardGeo in
                        CheinColor.ground.opacity(0)
                            .onAppear { sheetHeight = max(cardGeo.size.height, 1) }
                            .onChange(of: cardGeo.size.height) { _, new in sheetHeight = max(new, 1) }
                    }
                }
                .offset(y: travel)
                .scaleEffect(tucked ? 0.92 : 1, anchor: .bottom)
                .offset(y: tucked ? -CheinRadius.xs : 0)
                .brightness(tucked ? -0.2 : 0)
                .simultaneousGesture(pull(limit, card: card))
            }
            .onAppear {
                rest = startsOpen ? 0 : 1
                if !startsOpen {
                    withAnimation(CheinMotion.sheet) { rest = 0 }
                }
                if covered {
                    withAnimation(CheinMotion.sheet) { tucked = true }
                }
                armed = true
            }
            .onChange(of: covered) { _, on in
                withAnimation(CheinMotion.sheet) { tucked = on }
            }
            .onChange(of: presented) { _, on in
                guard armed else { return }
                if on {
                    hiding = false
                    drag = 0
                    withAnimation(CheinMotion.sheet) { rest = 0 }
                } else {
                    hide()
                }
            }
        }
        .ignoresSafeArea()
        .cheinHaptic(.light, trigger: pulls)
    }

    private func pull(_ height: CGFloat, card: Bool) -> some Gesture {
        DragGesture(minimumDistance: 8, coordinateSpace: .local)
            .onChanged { value in
                let header = CheinSpace.rowHeight + CheinHit.minimum
                if !card && value.startLocation.y > header && hiding == false { return }
                if hiding {
                    hideTask?.cancel()
                    hiding = false
                    rest = 0
                }
                dragging = true
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    drag = value.translation.height
                }
                let inZone = value.translation.height > height * 0.5
                if inZone, snapArmed == false {
                    snapArmed = true
                    pulls += 1
                } else if inZone == false {
                    snapArmed = false
                }
            }
            .onEnded { value in
                guard dragging else { return }
                dragging = false
                if value.predictedEndTranslation.height > height * 0.5 {
                    requestDismiss(tick: snapArmed == false, velocity: value.velocity.height)
                } else {
                    snapArmed = false
                    withAnimation(L09Feel.release(CheinMotion.sheet, response: 0.33, dampingFraction: 1, velocity: value.velocity.height)) {
                        drag = 0
                    }
                }
            }
    }

    private func requestDismiss(tick: Bool = true, velocity: CGFloat = 0) {
        if tick { pulls += 1 }
        snapArmed = false
        onDismiss()
        hide(velocity: velocity)
    }

    private func hide(velocity: CGFloat = 0) {
        hideTask?.cancel()
        hiding = true
        dragging = false
        withAnimation(L09Feel.release(CheinMotion.sheet, response: 0.33, dampingFraction: 1, velocity: velocity)) {
            if velocity == 0 {
                rest = 1
                drag = 0
            } else {
                drag = max(sheetHeight, 1)
            }
        }
        hideTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 330_000_000)
            guard Task.isCancelled == false else { return }
            if presented {
                hiding = false
            } else {
                onHidden()
            }
        }
    }
}

struct ClubSheetStackModifier<Item: Identifiable, Sheet: View>: ViewModifier where Item.ID: Equatable {
    @Binding var back: Item?
    @Binding var front: Item?
    var frontCovered: Bool
    var card: Bool
    var clearsBack: Bool
    let sheet: (Item) -> Sheet
    @State private var backHeld: Item?
    @State private var frontHeld: Item?

    func body(content: Content) -> some View {
        content.overlay {
            ZStack {
                if let backHeld {
                    ClubSheetLayer(
                        presented: back != nil,
                        covered: front != nil,
                        showsScrim: front == nil,
                        card: card,
                        startsOpen: true,
                        onDismiss: {
                            back = nil
                            front = nil
                        },
                        onHidden: {
                            if back == nil { self.backHeld = nil }
                        }
                    ) { sheet(backHeld) }
                    .id(backHeld.id)
                }
                if let frontHeld {
                    ClubSheetLayer(
                        presented: front != nil,
                        covered: frontCovered,
                        showsScrim: true,
                        card: card,
                        startsOpen: false,
                        onDismiss: {
                            front = nil
                            if clearsBack { back = nil }
                        },
                        onHidden: {
                            if front == nil { self.frontHeld = nil }
                        }
                    ) { sheet(frontHeld) }
                    .id(frontHeld.id)
                }
            }
        }
        .onAppear { adopt() }
        .onChange(of: back?.id) { _, _ in adopt() }
        .onChange(of: front?.id) { _, _ in adopt() }
    }

    private func adopt() {
        if let back { backHeld = back }
        if let front { frontHeld = front }
    }
}

struct ClubFrontSheetModifier<Item: Identifiable, Sheet: View>: ViewModifier where Item.ID: Equatable {
    @Binding var item: Item?
    var covered: Bool
    var card: Bool
    let sheet: (Item) -> Sheet
    @State private var idle: Item?

    func body(content: Content) -> some View {
        content.modifier(
            ClubSheetStackModifier(
                back: $idle,
                front: $item,
                frontCovered: covered,
                card: card,
                clearsBack: false,
                sheet: sheet
            )
        )
    }
}

struct ClubPopModifier<Dialog: View>: ViewModifier {
    @Binding var isPresented: Bool
    let dialog: () -> Dialog
    @State private var held = false
    @State private var shown = false
    @State private var generation = 0

    func body(content: Content) -> some View {
        content.overlay {
            if held {
                ZStack {
                    CheinColor.ground.opacity(shown ? 0.72 : 0)
                        .ignoresSafeArea()
                    dialog()
                        .scaleEffect(shown ? 1 : 0.6)
                        .opacity(shown ? 1 : 0)
                }
                .animation(CheinMotion.pop, value: shown)
            }
        }
        .onAppear { sync() }
        .onChange(of: isPresented) { _, _ in sync() }
    }

    private func sync() {
        generation += 1
        let token = generation
        if isPresented {
            held = true
            withAnimation(CheinMotion.pop) { shown = true }
        } else if held {
            withAnimation(CheinMotion.pop) { shown = false }
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 360_000_000)
                if token == generation, !isPresented { held = false }
            }
        }
    }
}

struct ClubSwipeBack: ViewModifier {
    var confirms: Bool
    let onBack: () -> Void
    @State private var drag: CGFloat = 0
    @State private var dragging = false
    @State private var width: CGFloat = 1
    @State private var snapArmed = false
    @State private var snapTick = 0
    @State private var popTask: Task<Void, Never>?

    func body(content: Content) -> some View {
        content
            .offset(x: drag)
            .background {
                GeometryReader { geo in
                    CheinColor.ground.opacity(0)
                        .onAppear { width = max(geo.size.width, 1) }
                        .onChange(of: geo.size.width) { _, new in width = max(new, 1) }
                }
            }
            .simultaneousGesture(edge)
            .preference(key: CheinInnerNavigation.self, value: true)
            .cheinHaptic(.selection, trigger: snapTick)
    }

    private var edge: some Gesture {
        DragGesture(minimumDistance: 8, coordinateSpace: .local)
            .onChanged { value in
                let starting = dragging == false
                if starting {
                    guard value.startLocation.x < CheinSpace.titleToContent + CheinSpace.xsSpace else { return }
                    popTask?.cancel()
                }
                dragging = true
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    drag = L09Feel.resist(value.translation.width, range: 0...CGFloat.greatestFiniteMagnitude)
                }
                let inZone = value.translation.width > width * 0.5
                if inZone, snapArmed == false {
                    snapArmed = true
                    snapTick += 1
                } else if inZone == false {
                    snapArmed = false
                }
            }
            .onEnded { value in
                guard dragging else { return }
                dragging = false
                let projected = value.predictedEndTranslation.width
                if projected > width * 0.5 {
                    if snapArmed == false { snapTick += 1 }
                    snapArmed = false
                    if confirms {
                        withAnimation(L09Feel.release(CheinMotion.swipeBackCancel, response: 0.36, dampingFraction: 0.84, velocity: value.velocity.width)) {
                            drag = 0
                        }
                        onBack()
                    } else {
                        withAnimation(L09Feel.release(CheinMotion.swipeBackFinish, response: 0.32, dampingFraction: 1, velocity: value.velocity.width)) {
                            drag = width
                        }
                        popTask?.cancel()
                        popTask = Task { @MainActor in
                            try? await Task.sleep(nanoseconds: 320_000_000)
                            guard Task.isCancelled == false else { return }
                            onBack()
                        }
                    }
                } else {
                    snapArmed = false
                    withAnimation(L09Feel.release(CheinMotion.swipeBackCancel, response: 0.36, dampingFraction: 0.84, velocity: value.velocity.width)) {
                        drag = 0
                    }
                }
            }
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
        covered: Bool = false,
        card: Bool = false,
        @ViewBuilder content: @escaping (Item) -> V
    ) -> some View where Item.ID: Equatable {
        modifier(ClubFrontSheetModifier(item: item, covered: covered, card: card, sheet: content))
    }

    func clubSheetStack<Item: Identifiable, V: View>(
        back: Binding<Item?>,
        front: Binding<Item?>,
        clearsBack: Bool = false,
        @ViewBuilder content: @escaping (Item) -> V
    ) -> some View where Item.ID: Equatable {
        modifier(ClubSheetStackModifier(back: back, front: front, frontCovered: false, card: false, clearsBack: clearsBack, sheet: content))
    }

    func clubPop<Dialog: View>(isPresented: Binding<Bool>, @ViewBuilder content: @escaping () -> Dialog) -> some View {
        modifier(ClubPopModifier(isPresented: isPresented, dialog: content))
    }

    func clubSwipeBack(confirms: Bool = false, onBack: @escaping () -> Void) -> some View {
        modifier(ClubSwipeBack(confirms: confirms, onBack: onBack))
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
