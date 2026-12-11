import SwiftUI

/// Masks sensitive financial/wallet/payout screens whenever the scene leaves `.active` (including `.inactive` app switcher snapshots).
private struct AppSwitcherPrivacyShieldModifier: ViewModifier {
    @Environment(\.scenePhase) private var scenePhase
    func body(content: Content) -> some View {
        content
            .privacySensitive()
            .redacted(reason: scenePhase == .active ? [] : .privacy)
            .overlay {
                if scenePhase != .active {
                    ZStack {
                        Rectangle().fill(.background).ignoresSafeArea()
                        Image(systemName: "lock.fill")
                            .font(.largeTitle)
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityHidden(true)
                }
            }
    }
}

extension View {
    func appSwitcherPrivacyShield() -> some View { modifier(AppSwitcherPrivacyShieldModifier()) }
}

/// Liquid Dark (std-refs 12-10): player wallet pages sit on the black canvas with one ambient glow; the merchant /
/// editor domains keep their light page. Apply inside the page's `themeDomain` / `cyDomainScreen` so it reads it.
private struct WalletLiquidCanvasModifier: ViewModifier {
    @Environment(\.themeDomain) private var domain
    var enabled = true
    @ViewBuilder func body(content: Content) -> some View {
        if enabled, domain != .merchant, domain != .topicEditor {
            content.cyLiquidCanvas()
        } else {
            content
        }
    }
}

extension View {
    func walletLiquidCanvas(_ enabled: Bool = true) -> some View { modifier(WalletLiquidCanvasModifier(enabled: enabled)) }
}

/// Liquid Dark page body: a lazy scroll of grouped cards, 16 pt page margins and 24 pt between groups
/// (replaces the inset-grouped `List`; rows stay lazy so paging `.onAppear` triggers still fire on scroll).
struct WalletCardScroll<Content: View>: View {
    private let content: Content
    init(@ViewBuilder content: () -> Content) { self.content = content() }
    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 24) { content }
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.vertical, 16)
        }
    }
}

/// Group heading above a grouped card (13 pt secondary, sentence case), the scroll-page counterpart of a List header.
struct WalletGroupHeading<Trailing: View>: View {
    private let title: Text
    private let trailing: Trailing
    init(_ title: Text, @ViewBuilder trailing: () -> Trailing) { self.title = title; self.trailing = trailing() }
    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            title.cyText(.label).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            trailing
        }
        .padding(.horizontal, 4)
    }
}

extension WalletGroupHeading where Trailing == EmptyView {
    init(_ title: Text) { self.init(title) { EmptyView() } }
}

/// A denied capability is unavailable; transient/business failures remain retryable.
enum WalletReadFailurePresentation {
    static func isUnavailable(_ error: Error) -> Bool {
        (error as? APIError) == .notConfigured || (error as? WalletCommerceSafetyError) == .unavailable
    }
    static func isForbidden(_ error: Error) -> Bool {
        if let apiError = error as? APIError {
            return apiError == .httpStatus(403) || apiError == .businessCode(403)
        }
        return false
    }
    static func incomeSourceBadge(for row: WalletLedgerRow) -> String? {
        switch row.eventType {
        case 1: return "wallet.income.badge.creation"
        case 2, 5: return "wallet.income.badge.brand"
        default: return nil
        }
    }
}

/// Why a wallet read failed; drives `WalletIssueView` (login prompt vs unavailable vs retry).
struct WalletReadFailure: Equatable { var requiresLogin: Bool; var unavailable: Bool }

@MainActor final class WalletScreen<Value>: ObservableObject {
    /// One load lifecycle instead of `value` / `failed` / `loading` / `requiresLogin` / `unavailable`
    /// (docs/release/state-machines/views.md). Impossible combinations (loading with a value, failed with a value) cannot exist.
    @Published private(set) var phase: CYPhase<Value, WalletReadFailure> = .idle
    @Published var loadedScope: WalletCommerceScope?
    var value: Value? { phase.value }
    var failed: Bool { phase.isFailed }
    var loading: Bool { phase.isLoading }
    var requiresLogin: Bool { phase.failure?.requiresLogin ?? false }
    var unavailable: Bool { phase.failure?.unavailable ?? false }
    private var generation = UUID()
    func cancel() { generation = UUID(); if phase.isLoading { phase = .idle } }
    func clear() { generation = UUID(); phase = .idle; loadedScope = nil }
    /// Shows the skeleton immediately (a caller retired old results and a load is scheduled).
    func markLoading() { phase = .loading }
    func load(_ reader: WalletCommerceReader, operation: (WalletCommerceService, String) async throws -> Value) async {
        let stamp = UUID(); generation = stamp; phase = .loading
        let scope = reader.scope
        loadedScope = nil
        defer { if stamp == generation, phase.isLoading { phase = .idle } }
        do {
            let result = try await reader.read(operation)
            guard stamp == generation else { return }
            guard scope == reader.scope else { clear(); return }
            phase = .loaded(result); loadedScope = scope
        } catch {
            guard stamp == generation else { return }
            guard scope == reader.scope else { clear(); return }
            if error is CancellationError { return }
            if (error as? WalletCommerceSafetyError) == .staleSession { clear(); return }
            phase = .failed(WalletReadFailure(requiresLogin: (error as? APIError) == .unauthorized,
                                              unavailable: WalletReadFailurePresentation.isUnavailable(error)), retry: nil)
        }
    }
}
/// The account earnings overview uses the same owner-scoped read as withdrawal support.
/// It does not load fund stages or authorize any payout operation.
extension WalletScreen where Value == WithdrawalBalance {
    func loadEarnings(_ reader: WalletCommerceReader) async {
        guard let owner = reader.scope?.accountID else { clear(); return }
        await load(reader) { service, token in
            try await service.withdrawalBalance(memberID: owner, token: token)
        }
    }
}
@MainActor private struct WalletIssueView: View {
    @Environment(\.locale) private var locale
    @Environment(\.rootSignIn) private var rootSignIn
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    private var format: WalletFormatting { .init(locale: locale) }
    let reader: WalletCommerceReader
    var requiresLogin = false
    var unavailable = false
    /// FIN-18-3: the points ledger says 积分明细加载失败 (MP points-history/index.wxml:11).
    var failedKey = "wallet.failed"
    /// Round 4 copy (MP scene-asset-earnings:7, scene-asset-income-detail:41): page wording for the signed-out and
    /// no-permission states. nil keeps the shared 登录后可查看 / 暂时无法显示.
    var loginKey: String? = nil
    var deniedKey: String? = nil
    var retry: () -> Void
    private var titleKey: String {
        (reader.scope == nil || requiresLogin) ? (loginKey ?? "wallet.login")
            : reader.isConfigured && !unavailable ? failedKey
            : reader.isConfigured ? (deniedKey ?? "wallet.unavailable") : "wallet.unavailable"
    }
    private var canRetry: Bool { reader.isConfigured && reader.scope != nil && !requiresLogin && !unavailable }
    /// mp-mine r3 (F21 pattern): signed out or expired is not a dead end; one 登录 opens root sign-in (or the Me tab).
    private var needsSignIn: Bool { reader.scope == nil || requiresLogin }
    private var signInAction: (() -> Void)? { rootSignIn.signedOutAction(fallback: rootTabSwitch) }
    /// mp-states r3: the one state pattern — ContentUnavailableView, one bordered 重试. Copy unchanged.
    var body: some View {
        ContentUnavailableView {
            Label { Text(LocalizedStringKey(titleKey)).accessibilityIdentifier("wallet.issue") } icon: {
                Image(systemName: canRetry ? "exclamationmark.triangle" : "lock")
            }
        } actions: { CYStateActions {
            if canRetry {
                Button("wallet.retry", action: retry)
                    .buttonStyle(.cy(.secondary))
            } else if needsSignIn, let signIn = signInAction {
                Button(action: signIn) { Text("mp.common.signIn") }
                    .buttonStyle(.cy(.primary))
                    .accessibilityIdentifier("wallet.signIn")
            }
        } }
    }
}
/// Additive destination only. Host must keep existing entry gates and reset .id(reader.scope)
/// whenever deployment/account/epoch changes; no new root navigation entry is installed here.
/// Withdraw / payout entries follow the withdrawal switch. Owner 2026-11-25: money is on for Release and
/// DEBUG/TEST when an API host is installed, including www.chengyinhub.com. A missing host stays off.
/// Unknown amounts still render as an em dash.
enum WalletPayoutCapability {
    /// A present host opens payout. A missing host stays closed. `testOrDebug` does not close Release.
    static func decision(testOrDebug: Bool, apiHost: String?) -> Bool {
        ReviewedAreaSwitch.payout(apiHost: apiHost, testOrDebug: testOrDebug)
    }
    /// Follows the Core withdrawal switch, which the composition derives from its API host (`installReleaseMoneyDerivation`).
    static var isOn: Bool { ReleaseMoneyWriteSwitch.withdrawalEnabled }
}

@MainActor struct WalletCommerceHomeView: View {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var earnings = WalletScreen<WithdrawalBalance>()
    @StateObject private var funds = WalletScreen<WalletFundsStages>()
    @StateObject private var monthModel = WalletPagerScreen()
    @State private var isVisible = false
    @State private var showsMore = false
    /// pp8 (MP scene-asset-earnings 更多 cy-sheet): a menu row closes the menu, then its page opens on the wallet stack.
    @State private var morePending: WalletEarningsMoreItem?
    @State private var moreOpened: WalletEarningsMoreItem?
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    private var format: WalletFormatting { .init(locale: locale) }
    let reader: WalletCommerceReader
    let visibility: WalletCommerceVisibility
    let onCooperationFinance: () -> Void
    var invitationHistory: WalletInvitationHistoryAccess? = nil
    var showsWithdrawalSupport = true
    var showsCooperationFinance = true
    var organizerFinance: WalletOrganizerFinanceAccess? = nil
    /// R7-PC-D5-2 (MP scene-asset-earnings 更多): 本人俱乐部结算 / 个人收款, supplied by a session host.
    var clubSettlement: (() -> AnyView)? = nil
    var personalPayout: (() -> AnyView)? = nil
    /// MP `theme === 'merchant'`: the zero-balance empty state is not shown on the merchant entry.
    var merchantView = false
    /// R7-PC-D5-3 (MP scene-asset-earnings/index.wxml:22): a loaded zero balance shows only 还没有收益 + 去发布路线.
    private var showsZeroBalanceOnly: Bool {
        guard !merchantView, visibility.income, let value = earnings.value, earnings.loadedScope == reader.scope,
              reader.scope != nil else { return false }
        return value.balance.value == 0
    }
    /// pp8 (MP scene-asset-earnings/index.wxml:4-16): the four round actions sit under a loaded balance only; while the
    /// balance loads or fails the page shows just the skeleton / state (MP `_hasCurrentBalance` guards every tap).
    private var balanceShown: Bool {
        guard visibility.income else { return true }
        return earnings.value != nil && reader.isConfigured && earnings.loadedScope == reader.scope && reader.scope != nil
    }
    var body: some View {
        WalletCardScroll {
            if visibility.income {
                // Liquid Dark: the balance hero floats on the canvas (no card), as the Revolut balance header.
                VStack(spacing: 0) {
                    if earnings.loading {
                        CYSkeleton(variant: .merchantMetric, label: "wallet.earnings.loadingWords").accessibilityIdentifier("wallet.earnings.loading")
                    } else if let value = earnings.value, reader.isConfigured,
                              earnings.loadedScope == reader.scope, reader.scope != nil {
                        // PC-D-5-3: MP label 账户收益 (the currency symbol is drawn beside the number).
                        WalletEarningsHero(label: appLocalized("wallet.earnings.balance", locale: locale),
                                           number: WalletNumberLocalization.money(value.balance.text, locale: locale),
                                           symbol: WalletCurrencySymbol.symbol(value.currency, locale: locale))
                            .privacySensitive()
                            .accessibilityIdentifier("wallet.earnings.balance")
                    } else {
                        WalletIssueView(reader: reader, requiresLogin: earnings.requiresLogin,
                            unavailable: earnings.unavailable, failedKey: "wallet.earnings.loadFailed",
                            loginKey: "wallet.earnings.signInRequired", deniedKey: "wallet.earnings.denied") { Task { await loadEarnings() } }
                    }
                }
                .frame(maxWidth: .infinity)
                // vf 12-11 (MP .ae-hero padding-top space-8 + .ae-card padding space-4): the balance sits 128 rpx under the title.
                .padding(.top, VFTP.rpx(96))
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("wallet.earnings.overview")
            }
            if balanceShown { quickActions }
            // MP scene-asset-earnings: the 还没有收益 empty (去发布路线) sits under the action row, not inside the hero.
            // vf 12-11 (MP cy-empty fill): the empty state lies on the page, not in a card.
            if showsZeroBalanceOnly { WalletEarningsEmptyNote() }
            if !showsZeroBalanceOnly {
                if visibility.income { monthIncomeSection }
                if visibility.assets { assetsSection }
            }
        }
            .walletLiquidCanvas()
            .cyLargePageTitle("wallet.title") // PC-D-5-5
            .cyHideTabBar()
            .task(id: reader.scope) {
                isVisible = true
                earnings.clear()
                funds.clear()
                monthModel.reset()
                await loadEarnings()
                await loadFunds()
                await loadMonth()
            }
            // pp8 (MP scene-asset-earnings 更多 = a bottom menu sheet with no title): tier-2 layered sheet of plain rows.
            // A row closes the menu and its page then pushes on the wallet's stack (no stack inside the sheet).
            .cyLayeredSheet(isPresented: $showsMore, detents: [.medium], onDismiss: openPendingMore) { moreSheet }
            .navigationDestination(item: $moreOpened) { item in moreDestination(item) }
            .onDisappear { isVisible = false; earnings.clear(); funds.clear(); monthModel.cancel() }
            .onChange(of: scenePhase) { _, phase in
                if phase != .active { earnings.clear(); funds.clear() }
                else if isVisible { Task { await loadEarnings(); await loadFunds(); await loadMonth() } }
            }
            .refreshable { await loadEarnings(); await loadFunds(); monthModel.reset(); await loadMonth() }
            .onChange(of: earnings.loading) { _, isLoading in
                if WalletLoadAnnouncement.shouldAnnounce(wasLoading: true, isLoading: isLoading, hasValue: earnings.value != nil) {
                    AccessibilityNotification.Announcement(WalletLoadAnnouncement.text(locale: locale)).post()
                }
            }
            .appSwitcherPrivacyShield()
    }
    /// Four quick actions (system bordered buttons, symbol over label): the first available one is the single
    /// prominent action (withdraw), the last opens More.
    @ViewBuilder private var quickActions: some View {
        let items = quickItems
        if !items.isEmpty || hasMoreRows {
            // AX sizes: four quarter-width buttons would wrap their labels letter by letter, so they stack full width.
            quickActionLayout {
                // MP ae-action__ic--primary: only 提现 is the filled circle; with withdrawal off no circle is primary.
                ForEach(items) { item in
                    item.primary(item.id.hasSuffix("withdrawalSupport.open"))
                }
                WalletQuickAction(title: appLocalized("wallet.more", locale: locale), icon: "ellipsis", id: "wallet.more.open") { showsMore = true }
            }.frame(maxWidth: .infinity)
            // vf 12-11 (MP .ae-actions margin-top space-6, .ae-hero padding-bottom space-8): 64 rpx above the circles,
            // 96 rpx below them before 本月收入明细 (the scroll adds 48 rpx on each side).
            .padding(.top, CYDS.Space.x2)
            .padding(.bottom, CYDS.Space.x6)
        }
    }
    private var quickActionLayout: AnyLayout {
        // vf 12-11 (MP .ae-actions): the circles sit centred, 60 rpx apart (not spread across the width).
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 8))
            : AnyLayout(HStackLayout(alignment: .top, spacing: VFTP.rpx(60)))
    }
    private var quickItems: [WalletQuickAction] {
        var out: [WalletQuickAction] = []
        if visibility.withdrawalRecords {
            // R11-PC-D-1 / R9-PC-D5-1 MP-first: 提现 always runs the 暂无提现权限 gate, then the platform CS popup, whether
            // payout is on or off. MP removed the bank form (PG-033; subpackageA/pages/assetcenter/earnings/index.js:61-76).
            // Owner 2026-12-01 (v1 without IAP): withdrawals are off, so 提现 (and its 联系客服提现 sheet) is not built.
            if showsWithdrawalSupport, WalletPayoutCapability.isOn {
                out.append(.init(title: "withdrawal.support.title", icon: "arrow.up.right", id: "wallet.withdrawalSupport.open", destination: { AnyView(WalletWithdrawPermissionGate()) }))
            }
            // FIN-19-2: 提现记录 is a read; only the apply entry follows the withdrawal switch.
            // pp8: MP's round row is 提现 / 明细 / 分析 / 更多; 提现记录 lives in the 更多 menu only.
        }
        if visibility.income { out.append(.init(title: "pp8.wallet.action.detail", icon: "list.bullet", id: "wallet.income.open", destination: { AnyView(incomeDestination) })) }
        // Source assetcenter/earnings quick row: 提现 / 明细 / 分析 / 更多. Points history moves into 更多.
        if visibility.income { out.append(.init(title: "wallet.analysis.title", icon: "chart.bar.xaxis", id: "wallet.analysis.quick", destination: { AnyView(WalletIncomeAnalysisView(reader: reader)) })) }
        return out
    }
    private var incomeDestination: WalletIncomeView {
        WalletIncomeView(reader: reader, onCooperationFinance: onCooperationFinance, showsCooperationFinance: showsCooperationFinance, organizerFinance: organizerFinance)
    }
    private var calendar: Calendar { WalletIncomeDay.serverCalendar }
    private var monthPrefix: String {
        let c = calendar.dateComponents([.year, .month], from: Date())
        return String(format: "%04d-%02d", c.year ?? 0, c.month ?? 0)
    }
    private var monthTitle: String {
        // 「12月」 / "Dec" in the app's chosen language (LocaleDisplay rule), on the server calendar.
        let formatLocale = LocaleDisplay.isChinese(locale) ? Locale(identifier: "zh_Hans_CN") : locale
        let style = Date.FormatStyle(locale: formatLocale, calendar: calendar, timeZone: calendar.timeZone).month(.abbreviated)
        return Date().formatted(style)
    }
    private var monthRows: [WalletLedgerRow] {
        monthModel.pager.rows.filter { $0.incomeDirection == .income && ($0.createTime ?? "").hasPrefix(monthPrefix) }
    }
    /// 本月收入明细: this month's income rows, or the empty card. "All" opens the full income detail.
    private var monthIncomeSection: some View {
        // vf 12-11 (MP earnings-overview .eo-sec / .eo-card): section-title 700 heading with the tertiary
        // 「{月} 全部 ›」 link, then one surface card (radius-xl, 32 rpx sides) of hairline-separated rows.
        VStack(alignment: .leading, spacing: 0) {
            WalletEarningsVFHeading(title: Text("wallet.monthIncome.title")) {
                NavigationLink { incomeDestination } label: {
                    HStack(spacing: 0) {
                        Text(verbatim: monthTitle + " ") + Text("wallet.all")
                        Image(systemName: "chevron.forward").imageScale(.small).accessibilityHidden(true)
                    }
                    .cyText(.label)
                    .foregroundStyle(CYColor.textTertiary)
                    .frame(minHeight: CYDS.Size.touch)
                    .contentShape(Rectangle())
                }.buttonStyle(.cyPressable).accessibilityIdentifier("wallet.month.all")
            }
            VStack(alignment: .leading, spacing: 0) {
            if monthModel.pager.hasLoadedPage, monthModel.pager.loadedScope == reader.scope {
                if monthRows.isEmpty {
                    // MP .eo-none 这个月还没有收入: one centred tertiary line, 72 rpx above and below.
                    WalletEarningsVFNone(text: Text("wallet.monthIncome.empty"))
                        .accessibilityIdentifier("wallet.month.empty")
                } else {
                    // MP .eo-row: 48 rpx vertical padding, a 1 rpx --cy-color-border-subtle line between rows.
                    VStack(spacing: 0) {
                        ForEach(Array(monthRows.prefix(3).enumerated()), id: \.element.id) { index, row in
                            // pp8 (MP earnings-overview eo-row): source icon, title, then 「来源 · 日期」, amount right.
                            let source = WalletEarningsMonthSource(row)
                            if index > 0 { Divider().overlay(CYColor.borderSubtle) }
                            HStack(alignment: .center, spacing: VFTP.rpx(28)) {
                                Image(systemName: source.icon)
                                    .font(.body.weight(.medium))
                                    .foregroundStyle(CYColor.textPrimary)
                                    .frame(width: VFTP.rpx(80), height: VFTP.rpx(80))
                                    .background(CYColor.actionSecondary, in: Circle())
                                    .accessibilityHidden(true)
                                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                                    Text(verbatim: row.changeReason ?? appLocalized(String.LocalizationValue(stringLiteral: source.titleKey), locale: locale))
                                        .cyText(.body).foregroundStyle(CYColor.textPrimary)
                                        .fixedSize(horizontal: false, vertical: true)
                                    HStack(spacing: CYDS.Space.x2) {
                                        // MP .eo-row__tag: 2 × 14 rpx padding, 10 rpx radius, secondary action fill.
                                        Text(LocalizedStringKey(source.titleKey))
                                            .padding(.horizontal, VFTP.rpx(14))
                                            .padding(.vertical, VFTP.rpx(2))
                                            .background(CYColor.actionSecondary, in: RoundedRectangle(cornerRadius: VFTP.rpx(10), style: .continuous))
                                        if let day = WalletIncomeDay.make(row.createTime) { WalletIncomeDayText(day: day) }
                                    }
                                    .cyText(.caption).foregroundStyle(CYColor.textTertiary)
                                }
                                Spacer(minLength: 8)
                                Text(verbatim: format.signed(row, points: false, income: true) + " " + (row.currency.flatMap { WalletCurrencySymbol.symbol($0, locale: format.locale) } ?? ""))
                                    .cyText(.body, weight: .semibold, monospacedDigit: true)
                                    .foregroundStyle(CYColor.successText)
                                    .privacySensitive()
                            }.padding(.vertical, CYDS.Space.x6)
                                .accessibilityElement(children: .combine)
                        }
                    }.accessibilityIdentifier("wallet.month.rows")
                }
            } else if monthModel.pager.isLoading {
                CYSkeleton(variant: .row, label: "wallet.monthIncome.loading")  // P42
            } else if monthModel.pager.failed {
                // MP earnings-overview eo-none: 没加载出来，点这里重试 (retryMonth) — the same tertiary line, tappable.
                Button { monthModel.reset(); Task { await loadMonth() } } label: {
                    WalletEarningsVFNone(text: Text("wallet.monthIncome.retry"))
                }
                    .buttonStyle(.cyPressable)
                    .accessibilityIdentifier("wallet.monthIncome.retry")
            } else {
                Text(verbatim: WalletIncomeDetailPageModel.unknownMoney).foregroundStyle(.secondary).frame(maxWidth: .infinity)
            }
            }
            .modifier(WalletEarningsVFCard())
        }
    }
    /// 我的资产: icon rows with trailing amounts. Known rows open the existing assets screen.
    /// MP earnings-overview: 待结算 adds the complaint-period amounts; 客诉处理中 appears only when disputed > 0;
    /// amountsKnown false draws 可提现 / 待结算 as 金额待确认, never an em dash and never 0.
    private var assetsSection: some View {
        let phase = WalletFundsStageClassifier.phase(WalletFundsStageClassifier.input(reader: reader, funds: funds))
        // vf 12-11 (MP .eo-sec--gap): 96 rpx above 我的资产 (the scroll gives 48 rpx), then the same heading and card.
        return VStack(alignment: .leading, spacing: 0) {
            WalletEarningsVFHeading(title: Text("wallet.assets")) { EmptyView() }
            VStack(alignment: .leading, spacing: 0) {
            if phase == .unknown {
                VStack(spacing: 0) {
                    assetRow("creditcard", "wallet.assets.withdrawableLabel", nil)
                    Divider().overlay(CYColor.borderSubtle)
                    assetRow("clock.arrow.circlepath", "wallet.pendingSettlement", nil)
                }
                .accessibilityIdentifier("wallet.assets.unknown")
            } else if WalletFundsStageClassifier.showsAmounts(phase), let stages = funds.value {
            NavigationLink { WalletAssetsView(reader: reader) } label: {
                VStack(spacing: 0) {
                    assetRow("creditcard", "wallet.assets.withdrawableLabel", assetAmount(stages.withdrawable, stages.currency))
                    Divider().overlay(CYColor.borderSubtle)
                    assetRow("clock.arrow.circlepath", "wallet.pendingSettlement", pendingAmountText(stages))
                    if stages.disputed.value > 0 {
                        Divider().overlay(CYColor.borderSubtle)
                        assetRow("exclamationmark.bubble", "wallet.disputed", assetAmount(stages.disputed, stages.currency))
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(CYPressScaleStyle())
            .accessibilityIdentifier("wallet.assets.open")
            } else if phase == .failed {
                // MP earnings-overview assets error is the same tappable line as the month row.
                Button { Task { await loadFunds() } } label: {
                    WalletEarningsVFNone(text: Text("wallet.monthIncome.retry"))
                }
                    .buttonStyle(.cyPressable)
                    .accessibilityIdentifier("wallet.assets.retry")
            } else {
                WalletFundsStagesInline(reader: reader, funds: funds) { Task { await loadFunds() } }
            }
            }
            .modifier(WalletEarningsVFCard())
        }
        .padding(.top, CYDS.Space.x6)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("wallet.earnings.stages.home")
    }
    private func assetAmount(_ amount: WalletAmount, _ currency: String?) -> String {
        guard let symbol = WalletCurrencySymbol.symbol(currency, locale: locale) else { return format.amount(amount, currency: currency) }
        return symbol + WalletNumberLocalization.money(amount.text, locale: locale)
    }
    /// MP `assetRows`: 待结算 is pending settlement plus every complaint-period amount. A sum that cannot be formed is 金额待确认, not a partial total and not 0.
    private func pendingAmountText(_ stages: WalletFundsStages) -> String? {
        var total = stages.pendingSettlement.value
        for item in stages.complaintPeriod {
            var next = Decimal()
            var part = item.amount.value
            guard NSDecimalAdd(&next, &total, &part, .plain) == .noError else { return nil }
            total = next
        }
        return assetAmount(WalletAmount(total), stages.currency)
    }
    private func assetRow(_ icon: String, _ title: LocalizedStringKey, _ value: String?) -> some View {
        // vf 12-11 (MP .eo-row--asset): 44 rpx vertical padding, 80 rpx icon circle, body label, 600 tabular amount.
        LabeledContent {
            // MP earnings-overview/index.wxml:25 item.unknown paints 金额待确认, not — and not 0.
            Group {
                if let value { Text(verbatim: value) }
                else { Text("wallet.assets.amountUnconfirmed") }
            }
            .cyText(.body, weight: .semibold, monospacedDigit: true).privacySensitive()
            .foregroundStyle(CYColor.textPrimary)
        } label: {
            HStack(spacing: VFTP.rpx(28)) {
                Image(systemName: icon)
                    .font(.body.weight(.medium))
                    .frame(width: VFTP.rpx(80), height: VFTP.rpx(80))
                    .background(CYColor.actionSecondary, in: Circle())
                    .accessibilityHidden(true)
                Text(title).cyText(.body)
            }
            .foregroundStyle(CYColor.textPrimary)
        }
        .padding(.vertical, VFTP.rpx(44))
    }
    /// 更多: the navigation rows that are not quick actions (destinations and gates unchanged).
    /// pp8 (MP scene-asset-earnings 更多 cy-sheet, index.wxml:28-39): the menu has no title; rows in MP order
    /// 本人俱乐部结算 · 个人收款 · 提现记录 · 邀请记录, then the native 积分明细 / 积分商城 entries. Gates unchanged.
    private var moreItems: [WalletEarningsMoreItem] {
        var out: [WalletEarningsMoreItem] = []
        // Owner 2026-12-01 (v1 without IAP): settlement and payout-receiver rows follow the payout switch.
        if clubSettlement != nil, ReleaseMoneyWriteSwitch.payoutEnabled { out.append(.clubSettlement) }
        if personalPayout != nil, ReleaseMoneyWriteSwitch.payoutEnabled { out.append(.personalPayout) }
        if visibility.withdrawalRecords { out.append(.withdrawals) }
        if visibility.income, invitationHistory != nil { out.append(.inviteHistory) }
        // FIN-18-1: one 积分明细 contract on every entry, the MP points-history read (`api/points/list`).
        if visibility.points { out.append(.points) }
        if visibility.mall { out.append(.mall) }
        return out
    }
    private var hasMoreRows: Bool { !moreItems.isEmpty }
    private var moreSheet: some View {
        ScrollView {
            CYGroupedCard {
                // The same accessibility identifiers the pushed rows had.
                let items = moreItems
                if items.contains(.clubSettlement) { moreRow(.clubSettlement, identifier: "wallet.clubSettlement.open") }
                if items.contains(.personalPayout) { moreRow(.personalPayout, identifier: "wallet.personalPayout.open") }
                if items.contains(.withdrawals) { moreRow(.withdrawals, identifier: "wallet.withdrawals.open") }
                if items.contains(.inviteHistory) { moreRow(.inviteHistory, identifier: "wallet.inviteHistory") }
                if items.contains(.points) { moreRow(.points, identifier: "wallet.points.open") }
                if items.contains(.mall) { moreRow(.mall, identifier: "wallet.mall.open") }
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.vertical, 16)
        }
        .accessibilityIdentifier("wallet.more.menu")
    }
    private func moreRow(_ item: WalletEarningsMoreItem, identifier: String) -> some View {
        CYCardRow(systemImage: item.icon, title: item.titleKey, action: { chooseMore(item) })
            .accessibilityIdentifier(identifier)
    }
    private func chooseMore(_ item: WalletEarningsMoreItem) {
        morePending = item
        showsMore = false
    }
    private func openPendingMore() {
        guard let item = morePending else { return }
        morePending = nil
        moreOpened = item
    }
    @ViewBuilder private func moreDestination(_ item: WalletEarningsMoreItem) -> some View {
        switch item {
        case .clubSettlement:
            if let clubSettlement { clubSettlement() }
        case .personalPayout:
            if let personalPayout { personalPayout() }
        case .withdrawals:
            WithdrawalHistoryView(reader: reader)
        case .inviteHistory:
            if let invitationHistory {
                SocialInviteHistoryView(reader: invitationHistory.reader,
                    squareReader: invitationHistory.squareReader, actions: invitationHistory.actions)
                    .id(invitationHistory.reader.identity)
            }
        case .points:
            WalletLedgerView(reader: reader, kind: .assetPoints)
        case .mall:
            WalletProductsView(reader: reader)
        }
    }
    private func loadMonth() async {
        guard visibility.income, isVisible, scenePhase == .active else { return }
        await monthModel.load(reader, kind: .income(.all))
    }
    private func loadEarnings() async {
        guard visibility.income, isVisible, scenePhase == .active else { return }
        await earnings.loadEarnings(reader)
    }
    private func loadFunds() async {
        guard visibility.assets, isVisible, scenePhase == .active else { return }
        await funds.load(reader) { try await $0.stages(token: $1) }
    }
}
@MainActor struct WalletAssetsView: View {
    @Environment(\.locale) private var locale
    private var format: WalletFormatting { .init(locale: locale) }
    let reader: WalletCommerceReader
    @StateObject private var funds = WalletScreen<WalletFundsStages>()
    var body: some View {
        WalletCardScroll {
            VStack(alignment: .leading, spacing: 8) {
            WalletGroupHeading(Text("wallet.fundStages"))
            CYGroupedCard {
                if funds.loading { CYSkeleton(variant: .row, label: "wallet.loading").accessibilityIdentifier("wallet.assets.loading") }
                else if let value = funds.value, funds.loadedScope == reader.scope {
                    if !value.amountsKnown {
                        Text("wallet.amountsUnknown").accessibilityIdentifier("wallet.assets.unknown")
                    } else {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(verbatim: appLocalized("wallet.assets.availableBalanceLabel", locale: locale))
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            Text(verbatim: format.amount(value.withdrawable, currency: value.currency))
                                .cyText(.data2XL, monospacedDigit: true)
                                .privacySensitive()
                        }
                        .padding(.vertical, 4)
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("wallet.assets.revolutCard")
                        if value.pendingSettlement.value > 0 { LabeledContent("wallet.pendingSettlement", value: format.amount(value.pendingSettlement, currency: value.currency)) }
                        ForEach(Array(value.complaintPeriod.enumerated()), id: \.offset) { _, item in
                            LabeledContent { Text(format.amount(item.amount, currency: value.currency)) } label: {
                                Text("wallet.complaintPeriod"); Text(verbatim: WalletCivilDateLocalization.text(item.availableDate, locale: locale))
                            }
                        }
                        if value.disputed.value > 0 { LabeledContent("wallet.disputed", value: format.amount(value.disputed, currency: value.currency)) }
                        LabeledContent("wallet.available", value: format.amount(value.withdrawable, currency: value.currency))
                            .accessibilityIdentifier("wallet.assets.available")
                    }
                    Text("wallet.notPayout").foregroundStyle(.secondary)
                } else { WalletIssueView(reader: reader, requiresLogin: funds.requiresLogin, unavailable: funds.unavailable) { Task { await load() } } }
            }
            }
            CYGroupedCard {
                // R11-PC-D-1: same 暂无提现权限 gate + CS popup as the quick row (MP earnings/index.js:61-76).
                // v1 (no IAP): `WalletPayoutCapability.isOn` is off, so the withdraw row is not built.
                if WalletPayoutCapability.isOn {
                    NavigationLink { WalletWithdrawPermissionGate() } label: { WalletLinkRow(systemImage: "arrow.up.right", title: "withdrawal.support.title") }
                        .buttonStyle(CYPressScaleStyle())
                        .accessibilityIdentifier("wallet.assets.withdraw")
                }
                NavigationLink { WalletLedgerView(reader: reader, kind: .balance) } label: { WalletLinkRow(systemImage: "list.bullet.rectangle", title: "wallet.balanceLedger") }
                    .buttonStyle(CYPressScaleStyle())
                    .accessibilityIdentifier("wallet.assets.balanceLedger")
                NavigationLink { WalletLedgerView(reader: reader, kind: .assetPoints) } label: { WalletLinkRow(systemImage: "star.circle", title: "wallet.pointsLedger") }
                    .buttonStyle(CYPressScaleStyle())
                    .accessibilityIdentifier("wallet.assets.pointsLedger")
            }
        }
            .walletLiquidCanvas()
            .appNavigationTitle("wallet.assets").navigationBarTitleDisplayMode(.inline).cyHideTabBar().task(id: reader.scope) { funds.clear(); await load() }
            .onChange(of: funds.loading) { _, isLoading in
                if WalletLoadAnnouncement.shouldAnnounce(wasLoading: true, isLoading: isLoading, hasValue: funds.value != nil) {
                    AccessibilityNotification.Announcement(WalletLoadAnnouncement.text(locale: locale)).post()
                }
            }
            .onDisappear { funds.cancel() }.refreshable { await load() }
            .appSwitcherPrivacyShield()
            .cyDomainScreen(.player)
    }
    private func load() async { await funds.load(reader) { try await $0.stages(token: $1) } }
}
@MainActor private final class WalletPagerScreen: ObservableObject {
    @Published var revision = 0
    private(set) var pager = WalletLedgerPager()
    func reset() { pager.reset(); revision += 1 }
    func cancel() { pager.cancel(); revision += 1 }
    func load(_ reader: WalletCommerceReader, kind: WalletLedgerKind) async {
        revision += 1; await pager.load(reader: reader, kind: kind); revision += 1
    }
    /// FIN-18-2: MP points-history load(fromPull) reads into a fresh page and swaps it in on success. A retryable
    /// failure over loaded rows keeps them and returns false (the page toasts 刷新失败，稍后再试); a sign-in or
    /// availability failure still retires the rows, as the pager does.
    func refresh(_ reader: WalletCommerceReader, kind: WalletLedgerKind) async -> Bool {
        guard pager.hasLoadedPage, !pager.rows.isEmpty else { reset(); await load(reader, kind: kind); return true }
        let fresh = WalletLedgerPager()
        revision += 1
        await fresh.load(reader: reader, kind: kind)
        if Task.isCancelled { return true }
        if fresh.hasLoadedPage && !fresh.failed || fresh.requiresLogin || fresh.unavailable {
            pager.cancel(); pager = fresh; revision += 1
            return true
        }
        revision += 1
        return !fresh.failed
    }
}
/// Continuity r1 (10): true when the ledger was pushed with a zoom out of a balance card, so the balance header arrives
/// with the zoom and the history fades in after its midpoint. Default false: every other entry is unchanged.
private struct WalletLedgerZoomArrivalKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    var walletLedgerZoomArrival: Bool {
        get { self[WalletLedgerZoomArrivalKey.self] }
        set { self[WalletLedgerZoomArrivalKey.self] = newValue }
    }
}
/// Liquid Dark: true when the ledger sits inside a host that already paints `walletLiquidCanvas` (no second glow).
private struct WalletLedgerEmbeddedKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    var walletLedgerEmbedded: Bool {
        get { self[WalletLedgerEmbeddedKey.self] }
        set { self[WalletLedgerEmbeddedKey.self] = newValue }
    }
}

@MainActor struct WalletLedgerView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.walletLedgerZoomArrival) private var zoomArrival
    @QuestifyReduceMotion private var reduceMotion
    @State private var historyArrived = false
    /// The zoom only runs on iOS 18 without Reduce Motion; anywhere else the history is there from the first frame.
    private var historyWaitsForZoom: Bool {
        guard zoomArrival, !reduceMotion else { return false }
        if #available(iOS 18.0, *) { return true } else { return false }
    }
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize
    private var format: WalletFormatting { .init(locale: locale) }
    let reader: WalletCommerceReader
    let kind: WalletLedgerKind
    /// True when embedded in a page that already paints the Liquid Dark canvas (the income tabs).
    @Environment(\.walletLedgerEmbedded) private var embedded
    @StateObject private var model = WalletPagerScreen()
    @State private var direction = "all"
    @State private var incomeDetail: WalletIncomeDetailSelection?
    /// FIN-18-8: MP points-history reveals the full list 20 rows at a time (rows.js PAGE_SIZE).
    @State private var shownCount = WalletLedgerView.pointsPageSize
    @State private var refreshToast: LocalizedStringKey?
    static let pointsPageSize = 20
    private var points: Bool { kind == .points || kind == .assetPoints }
    private var shownRows: [WalletLedgerRow] { points ? Array(filtered.prefix(shownCount)) : filtered }
    private var hasLocalMore: Bool { points && shownCount < filtered.count }
    private var income: Bool { if case .income = kind { return true }; return false }
    /// R11-PC-D-2: the income filter names the empty copy.
    private var incomeFilter: WalletIncomeFilter { if case .income(let filter) = kind { return filter }; return .all }
    /// A nil point change makes the whole list untrusted (rows.js normalizeRows returns null → 积分明细加载失败).
    private var pointsLedgerUntrusted: Bool {
        points && model.pager.hasLoadedPage && model.pager.rows.contains { $0.changePoints == nil }
    }
    /// Non-zero point changes. Zeros are hidden, including the empty-state decision (visibleRows).
    private var pointsHasVisibleRows: Bool {
        model.pager.rows.contains { pointsDelta($0).map { $0 != 0 } == true }
    }
    private var filtered: [WalletLedgerRow] {
        let base = model.pager.rows.filter { row in
            if points {
                // rows.js visibleRows + filterRows: drop a 0 change; 获得 / 使用 follow the signed delta, not a raw type.
                guard let delta = pointsDelta(row), delta != 0 else { return false }
                if direction == "income" { return delta > 0 }
                if direction == "expense" { return delta < 0 }
                return true
            }
            return direction == "all" || (income ? row.incomeDirection : row.assetDirection).rawValue == direction
        }
        return points ? pointsHistorySorted(base) : base
    }
    var body: some View {
        WalletCardScroll {
            if !points { balanceHero }
            // Everything below the balance header exists only at the end of the zoom: it fades in from about 50% of it.
            Group {
            // R7-PC-D4-3: 收益明细 has one filter row (全部 / 创作 / 品牌); no second 收入 / 支出 picker.
            if !income && !(points && model.pager.hasLoadedPage && (pointsLedgerUntrusted || !pointsHasVisibleRows)) {
            Picker("wallet.direction", selection: $direction) {
                // Source points-history chips read 全部 / 获得 / 使用; money ledgers keep 收入 / 支出.
                Text("wallet.all").tag("all")
                Text(points ? "u9cde.points.earned" : "wallet.inflow").tag("income")
                Text(points ? "u9cde.points.used" : "wallet.outflow").tag("expense")
            }.cyAdaptiveSegmented()
            .sensoryFeedback(.selection, trigger: direction)
            }
            // MP points-history has no 积分任务 row; 如何获取积分 lives on 我的 → 成就 (MemberAchievementMetricsSection).
            if !pointsLedgerUntrusted, model.pager.hasLoadedPage, model.pager.loadedScope == reader.scope {
                if filtered.isEmpty && !model.pager.isLoading && !model.pager.failed {
                    if income || points || kind == .balance {
                        // mp-mine r3: 余额流水 uses the one empty pattern too (OWNER RULE 2), same key and id.
                        CYEmptyState(systemImage: "tray", LocalizedStringKey(WalletPointsLedgerEmptyState.key(direction: direction, isIncomeLedger: income, isPointsLedger: points, incomeFilter: incomeFilter)))
                            .accessibilityIdentifier("wallet.ledger.empty")
                    } else {
                        Text(LocalizedStringKey(WalletPointsLedgerEmptyState.key(direction: direction, isIncomeLedger: income, isPointsLedger: points, incomeFilter: incomeFilter))).accessibilityIdentifier("wallet.ledger.empty")
                    }
                }
                // Liquid Dark: each month / day is a heading over one grouped card of rows (no dividers).
                if points || kind == .balance {
                    ForEach(WalletPointsMonthGroup.group(shownRows)) { group in
                        VStack(alignment: .leading, spacing: 8) {
                            WalletGroupHeading(Text(verbatim: group.headerText(isEnglish: locale.language.languageCode?.identifier == "en")))
                                .accessibilityIdentifier("wallet.ledger.monthGroup.\(group.id)")
                            CYGroupedCard { ForEach(group.rows) { row in ledgerRowButton(row) } }
                        }
                    }
                } else if !filtered.isEmpty {
                    // vf 12-11 (MP scene-asset-income-detail .id-list): one flat card — 16 rpx padding, radius-lg,
                    // the surface-strong fill, rows 8 rpx apart — and each row carries its own date (no day headings).
                    VStack(spacing: CYDS.Space.x1) {
                        ForEach(filtered) { row in ledgerRowButton(row) }
                    }
                    .padding(CYDS.Space.x2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(CYColor.bgSurfaceStrong, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                    .accessibilityIdentifier("wallet.ledger.incomeList")
                }
                // FIN-18-8: 已经到底了 only once the list was paged (more than one page of 20), as MP `paged`.
                if points && filtered.count > Self.pointsPageSize && !hasLocalMore && !model.pager.hasMore && !model.pager.isLoading && !model.pager.failed {
                    Text("wallet.points.endOfList").font(.footnote).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity).accessibilityIdentifier("wallet.ledger.endOfList")
                }
            }
            if model.pager.failed || pointsLedgerUntrusted || !reader.isConfigured || reader.scope == nil {
                // MP cy-access-gate kind=login paints 登录后查看 + 登录 when there is no session.
                // A failed or unreadable points list, once signed in, is 积分明细加载失败 + 重试.
                WalletIssueView(reader: reader, requiresLogin: model.pager.requiresLogin, unavailable: model.pager.unavailable,
                                failedKey: points ? "wallet.points.failed" : income ? "wallet.income.loadFailed" : "wallet.failed",
                                loginKey: income ? "wallet.income.signInRequired" : (points ? "nearby.mine.signInTitle" : nil),
                                deniedKey: income ? "wallet.income.denied" : nil) { Task { await model.load(reader, kind: kind) } }
            }
            if model.pager.isLoading {
                // MP points-history first load: cy-skeleton type=list count=3, aria 正在加载内容, no visible amount.
                // k60 #29: every ledger's first page loads as row skeletons; the spinner stays only for the next page.
                if !model.pager.hasLoadedPage {
                    CYSkeleton(variant: .row, label: points ? "passLibrary.loading" : "wallet.loading")
                } else if !points {
                    ProgressView { Text("wallet.loading") }.frame(maxWidth: .infinity)
                }
            }
            else if !pointsLedgerUntrusted, hasLocalMore, model.pager.hasLoadedPage, reader.isConfigured, reader.scope != nil {
                Button("wallet.loadMore") { shownCount += Self.pointsPageSize }.buttonStyle(.cy(.secondary))
                    .accessibilityIdentifier("wallet.ledger.loadMore")
            }
            else if !pointsLedgerUntrusted, model.pager.hasLoadedPage, model.pager.hasMore, !model.pager.failed, reader.isConfigured, reader.scope != nil {
                Button("wallet.loadMore") { Task { await model.load(reader, kind: kind) } }.buttonStyle(.cy(.secondary))
                    .accessibilityIdentifier("wallet.ledger.loadMore")
                    // R7-PC-D4-4 (MP income-detail.js:39-42 onReachBottom): the next page loads when the end scrolls in;
                    // the button stays as the fallback.
                    .onAppear { if income, !model.pager.isLoading { Task { await model.load(reader, kind: kind) } } }
            }
            }
            .opacity(historyArrived || !historyWaitsForZoom ? 1 : 0)
        }
            .walletLiquidCanvas(!embedded)
            .onAppear {
                guard historyWaitsForZoom, !historyArrived else { return }
                withAnimation(CYMotion.enter.delay(CYMotion.Delay.afterEnter)) { historyArrived = true }
            }
            // vf 12-11: embedded in 收益明细 the host's large title stands (automatic); standalone ledgers stay inline.
            .appNavigationTitle(key: income ? "wallet.income" : points ? "wallet.pointsLedger" : "wallet.balanceLedger").navigationBarTitleDisplayMode(embedded ? .automatic : .inline)
            .cyHideTabBar()
            .task(id: reader.scope) { model.reset(); await model.load(reader, kind: kind) }
            .onDisappear { if incomeDetail == nil { model.cancel() } }
            .refreshable {
                incomeDetail = nil
                if await model.refresh(reader, kind: kind) { shownCount = Self.pointsPageSize }
                else { refreshToast = "profile.refreshFailed" }
            }
            .cyToast(message: $refreshToast, tone: .warning)
            .onChange(of: reader.scope) { _, _ in incomeDetail = nil; shownCount = Self.pointsPageSize }
            .onChange(of: direction) { _, _ in incomeDetail = nil; shownCount = Self.pointsPageSize }
            .onChange(of: scenePhase) { _, phase in if phase != .active { incomeDetail = nil } }
            .appSwitcherPrivacyShield()
            .cySheet(item: $incomeDetail) { selection in
                NavigationStack {
                    WalletCardScroll {
                        if let row = (income ? model.pager.incomeDetailRow(selection, reader: reader) : model.pager.ledgerTransactionDetailRow(selection, reader: reader)) {
                            CYGroupedCard { ledgerRow(row) }
                            CYGroupedCard {
                                LabeledContent {
                                    Text(verbatim: "#\(row.id)")
                                } label: {
                                    Text(verbatim: appLocalized("wallet.ledger.referenceID", locale: locale))
                                }
                                if let createTime = row.createTime, !createTime.isEmpty {
                                    LabeledContent {
                                        Text(verbatim: LocaleDisplay.civil(createTime, locale: locale))
                                    } label: {
                                        Text(verbatim: appLocalized("wallet.ledger.timestamp", locale: locale))
                                    }
                                }
                            }
                        } else {
                            Text(LocalizedStringKey(reader.scope == nil ? "wallet.login" : "wallet.failed"))
                                .accessibilityIdentifier("wallet.income.detail.retired")
                        }
                    }
                    .walletLiquidCanvas()
                    .privacySensitive()
                    .appNavigationTitle("wallet.income").navigationBarTitleDisplayMode(.inline)
                    .toolbar { ToolbarItem(placement: .confirmationAction) {
                        CYTextPill("action.close") { incomeDetail = nil }
                            .accessibilityIdentifier("wallet.income.detail.close")
                    } }
                    .accessibilityIdentifier("wallet.income.detail")
                }
                .cySheet(detents: [.medium, .large])
            }
    }
    /// Large balance hero (points or money). Unknown stays an em dash, never zero.
    @ViewBuilder private var balanceHero: some View {
        if !income, model.pager.hasLoadedPage, model.pager.loadedScope == reader.scope {
            let first = model.pager.rows.first
            let value = points ? first?.afterPoints : first?.afterBalance
            let unit = points ? format.pointsUnit(for: value) : (first?.currency ?? "")
            let glyph: String? = points ? nil : WalletCurrencySymbol.symbol(first?.currency, locale: locale).flatMap { WalletCurrencySymbol.isGlyph($0) ? $0 : nil }
            let shown: String? = value.map { points ? WalletNumberLocalization.text($0.text, locale: locale) : WalletNumberLocalization.money($0.text, locale: locale) }
            VStack(alignment: .leading, spacing: 4) {
                Text(points ? "wallet.pointsBalance" : "wallet.balanceHero") // MP 我的资产 label 账户余额; the nav title already says 余额流水
                    .font(.subheadline).foregroundStyle(.secondary)
                HStack(alignment: .firstTextBaseline, spacing: glyph == nil ? 8 : 2) {
                    if value != nil, let glyph { Text(verbatim: glyph).font(.title.bold()) }
                    Text(verbatim: shown ?? "—").accessibilityLabel(PageTemplateVoiceOver.spoken(optional: shown))
                        .cyText(.data2XL, monospacedDigit: true)
                        .fixedSize(horizontal: false, vertical: true)
                        // a11y-dt r3: an unknown balance shows "—" but is spoken "Unknown" / "未知", not "dash".
                        .accessibilityLabel(shown.map { Text(verbatim: $0) } ?? Text("growth.unknownValue"))
                    if value != nil, glyph == nil { Text(verbatim: unit).font(.headline).foregroundStyle(.secondary) }
                }
                .accessibilityElement(children: .combine)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 4)
            .accessibilityIdentifier("wallet.ledger.hero")
        }
    }
    @ViewBuilder private func ledgerRowButton(_ row: WalletLedgerRow) -> some View {
        if points {
            // FIN-18-4: MP 积分明细 rows are plain records, with no detail sheet.
            ledgerRow(row).accessibilityElement(children: .combine)
                .accessibilityIdentifier("wallet.ledger.row.\(row.id)")
        } else {
        Button {
            incomeDetail = income ? model.pager.incomeDetail(rowID: row.id, reader: reader)
                                  : model.pager.ledgerTransactionDetail(rowID: row.id, reader: reader)
        } label: {
            HStack {
                ledgerRow(row)
                Spacer()
                // vf 12-11 (MP .id-item): income rows have no chevron.
                if !income {
                    Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary).accessibilityHidden(true)
                }
            }
            // vf 12-11 (MP .id-item): 152 rpx rows, 24 rpx sides.
            .padding(.horizontal, income ? CYDS.Space.x3 : 0)
            .frame(minHeight: income ? VFTP.rpx(152) : nil)
            .contentShape(Rectangle())
        }
        .foregroundStyle(.primary)
        .accessibilityIdentifier(income ? "wallet.income.detail.open.\(row.id)" : "wallet.ledger.detail.open.\(row.id)")
        }
    }
    /// Mini-program 积分明细 row: reason and time on the left, signed amount on the right.
    @ViewBuilder private func ledgerRow(_ row: WalletLedgerRow) -> some View {
        let direction = income ? row.incomeDirection : row.assetDirection
        let stacked = dynamicTypeSize.isAccessibilitySize
        // vf 12-11 (MP .id-item): income rows centre the 80 rpx badge, 32 rpx before the text.
        let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(alignment: income ? .center : .firstTextBaseline, spacing: income ? CYDS.Space.x4 : 12))
        let pointsChange = points ? pointsDelta(row) : nil
        let isIn = points ? (pointsChange ?? 0) >= 0 : direction.rawValue == "income"
        // MP .id-item-amount--in / --out: income green, expense red, an unknown direction stays the neutral text.
        let incomeTint: Color = direction == .income ? CYColor.successText : (direction == .expense ? CYColor.dangerText : CYColor.textPrimary)
        let painted = layout {
            if !stacked {
                if income {
                    incomeBadge(row)
                } else {
                Image(systemName: isIn ? "arrow.down.left.circle.fill" : "arrow.up.right.circle.fill")
                    .font(.title2)
                    .foregroundStyle(isIn ? CYColor.successText : Color.secondary)
                    .accessibilityHidden(true)
                }
            }
            VStack(alignment: .leading, spacing: income ? CYDS.Space.x2 : 4) {
                HStack(spacing: 6) {
                    if income, stacked, let badge = WalletReadFailurePresentation.incomeSourceBadge(for: row) {
                        Text(LocalizedStringKey(badge))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .accessibilityIdentifier("wallet.income.badge.\(row.id)")
                    }
                    Text(verbatim: points ? pointsReason(row) : (row.changeReason ?? appLocalized("wallet.entry", locale: locale)))
                        // MP .id-item-title: body 600, primary.
                        .fontWeight(income ? .semibold : nil)
                }
                if income {
                    // MP .id-item-meta: 「日期 · 收入 / 支出」 in the label size, 500, --cy-text-secondary.
                    HStack(spacing: CYDS.Space.x2) {
                        if let day = WalletIncomeDay.make(row.createTime) { WalletIncomeDayText(day: day) } else { Text(verbatim: "—") }
                        Circle().fill(CYColor.bgSurfaceSubtle).frame(width: VFTP.rpx(4), height: VFTP.rpx(4)).accessibilityHidden(true)
                        if direction == .unknown { Text(verbatim: "—") }
                        else { Text(LocalizedStringKey("wallet.direction." + direction.rawValue)) }
                    }
                    .cyText(.label, weight: .medium)
                    .foregroundStyle(CYColor.textTertiary)
                }
                else if let date = row.createTime {
                    // FIN-18-6: MP rows.js shortTimeText (10月27日 10:30); the month is already the group title.
                    Text(verbatim: points ? WalletPointsShortTime.text(date, locale: locale) : LocaleDisplay.civil(date, locale: locale))
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 8)
            VStack(alignment: stacked ? .leading : .trailing, spacing: 4) {
                HStack(spacing: 4) {
                    if let pointsChange {
                        // rows.js deltaText stays +N or -N. index.wxml aria-label is 获得 N 积分 or 消耗 N 积分 (N absolute).
                        Text(verbatim: pointsDeltaText(pointsChange))
                            .accessibilityLabel(Text(verbatim: pointsDeltaSpeech(pointsChange, unit: format.pointsUnit(for: row.changePoints))))
                    } else {
                        let signed = format.signed(row, points: points, income: income)
                        let symbolDelta: String? = (points || row.changeBalance == nil) ? nil : format.symbolMoney(signed, currency: row.currency)
                        if let symbolDelta {
                            Text(verbatim: symbolDelta)
                        } else {
                            Text(verbatim: signed)
                            if !points { Text(verbatim: row.currency ?? appLocalized("wallet.currencyUnknown", locale: locale)) }
                        }
                    }
                }
                .font(.body.weight(income ? .semibold : .medium)).monospacedDigit()
                // FIN-18-8: MP `.is-income` uses the brand colour on 积分明细 (the system accent).
                .foregroundStyle(income ? incomeTint : (isIn ? (points ? CYColor.brand : Color.green) : Color.primary))
                // vf 12-11 (MP .id-item-right): the income row shows the amount only, no running balance.
                if !points, !income, let balance = row.afterBalance {
                    Text(verbatim: format.symbolMoney(WalletNumberLocalization.money(balance.text, locale: locale), currency: row.currency) ?? format.amount(balance, currency: row.currency)).font(.footnote).foregroundStyle(.secondary).monospacedDigit()
                }
                // rows.js afterText is "余额 N" only when afterPoints is a number. A missing balance is omitted, not — and not 金额待确认.
                if points, !income, let after = row.afterPoints {
                    Text(verbatim: appLocalized("wallet.points.balanceAfter", locale: locale) + " " + String(pointsWhole(after)))
                        .font(.footnote).foregroundStyle(.secondary).monospacedDigit()
                }
            }
            // ADA e4-wallet-balance: the amount column keeps its own width, so the reason wraps in the rest of the row.
            .fixedSize(horizontal: !stacked, vertical: false)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("wallet.ledger.\(row.id)")
        if points {
            painted
        } else {
            painted.accessibilityValue(Text(LocalizedStringKey("wallet.direction." + direction.rawValue)))
        }
    }
    /// vf 12-11 (MP .id-item-badge): 80 rpx --cy-bg-elevated circle with one body-700 character — 创 (creation),
    /// 品 (brand), else the reason's first character, else ¥ (scene-asset-income-detail/index.js badgeText).
    private func incomeBadge(_ row: WalletLedgerRow) -> some View {
        let key = WalletReadFailurePresentation.incomeSourceBadge(for: row)
        let reason = row.changeReason?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let yen = (WalletCurrencySymbol.symbol("CNY", locale: locale)?.last).map { String($0) } ?? "" // ¥ (CN¥ in some locales)
        let word = key.map { appLocalized(String.LocalizationValue(stringLiteral: $0), locale: locale) } ?? (reason.isEmpty ? yen : reason)
        return Text(verbatim: word.first.map { String($0) } ?? yen)
            .cyText(.body, weight: .bold)
            .foregroundStyle(CYColor.textPrimary)
            .frame(width: VFTP.rpx(80), height: VFTP.rpx(80))
            .background(CYColor.bgElevated, in: Circle())
            .accessibilityLabel(Text(verbatim: word))
            // Only 创 / 品 carry meaning beyond the title; a reason's first character would repeat it.
            .accessibilityHidden(key == nil)
            .accessibilityIdentifier("wallet.income.badge.\(row.id)")
    }
    /// rows.js normalizeRow: changeType 2 is a spend of the absolute value; otherwise the number itself, truncated.
    private func pointsDelta(_ row: WalletLedgerRow) -> Int? {
        guard let amount = row.changePoints else { return nil }
        let whole = pointsWhole(amount)
        if row.changeType == 2 { return -abs(whole) }
        return whole
    }
    private func pointsDeltaText(_ delta: Int) -> String { delta > 0 ? "+\(delta)" : String(delta) }
    /// index.wxml: income speaks 获得 N 积分; a spend speaks 消耗 N 积分. Not 收入 or 支出.
    private func pointsDeltaSpeech(_ delta: Int, unit: String) -> String {
        let verb = appLocalized(delta >= 0 ? "u9cde.points.earned" : "cloud06.actionBudget.spent", locale: locale)
        return verb + " " + String(abs(delta)) + " " + unit
    }
    private func pointsWhole(_ amount: WalletAmount) -> Int { NSDecimalNumber(decimal: amount.value).intValue }
    /// Blank or missing reason is 积分变动 (rows.js normalizeRow).
    private func pointsReason(_ row: WalletLedgerRow) -> String {
        let text = row.changeReason?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return text.isEmpty ? appLocalized("wallet.points.entryFallback", locale: locale) : text
    }
    /// rows.js sortByTime: newest first; equal timestamps keep API order; unreadable times sort last.
    private func pointsHistorySorted(_ rows: [WalletLedgerRow]) -> [WalletLedgerRow] {
        rows.enumerated().sorted { lhs, rhs in
            let left = pointsHistorySortKey(lhs.element.createTime)
            let right = pointsHistorySortKey(rhs.element.createTime)
            if left != right {
                if left.isEmpty { return false }
                if right.isEmpty { return true }
                return left > right
            }
            return lhs.offset < rhs.offset
        }.map(\.element)
    }
    private func pointsHistorySortKey(_ value: String?) -> String {
        let text = value?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let chars = Array(text)
        guard chars.count >= 16, chars[4] == "-", chars[7] == "-", chars[10] == " " || chars[10] == "T", chars[13] == ":",
              chars[0...3].allSatisfy(\.isNumber), chars[5...6].allSatisfy(\.isNumber), chars[8...9].allSatisfy(\.isNumber),
              chars[11...12].allSatisfy(\.isNumber), chars[14...15].allSatisfy(\.isNumber) else { return "" }
        let seconds: String
        if chars.count >= 19, chars[16] == ":", chars[17].isNumber, chars[18].isNumber { seconds = String(chars[17...18]) }
        else { seconds = "00" }
        return String(chars[0...9]) + " " + String(chars[11...15]) + ":" + seconds
    }
}

/// R9-PC-D4-1: App-side income segments. Core `WalletIncomeFilter` rawValues stay the API `eventType`.
enum WalletIncomeSegment: Hashable {
    case all, create, brand, organizer
    var apiFilter: WalletIncomeFilter? {
        switch self {
        case .all: return .all
        case .create: return .create
        case .brand: return .brand
        case .organizer: return nil
        }
    }
}

@MainActor struct WalletIncomeView: View {
    @Environment(\.scenePhase) private var scenePhase
    let reader: WalletCommerceReader
    let onCooperationFinance: () -> Void
    var showsCooperationFinance = true
    var organizerFinance: WalletOrganizerFinanceAccess? = nil
    /// R7-PC-D4-5 (MP income-detail.js:15-18 `theme=merchant`): merchant chrome, and no 分佣 tabs.
    var merchantView = false
    @State private var filter = WalletIncomeFilter.all
    @State private var segment = WalletIncomeSegment.all
    @State private var hold = WalletEarningsTabHold()
    /// R7-PC-D4-2 (MP income-detail.wxml:14-18): 收益 / 分佣 tabs while the server has an own allocation projection.
    @Environment(\.g6Capabilities) private var g6
    @State private var revenue = G6RevenueAllocationsModel()
    @State private var showsAllocations = false
    #if DEBUG
    @StateObject private var debugFinance = WalletEarningsDebugFinance()
    @StateObject private var debugStages = WalletScreen<WalletFundsStages>()
    #endif
    private var financeAccess: WalletOrganizerFinanceAccess? {
        #if DEBUG
        if WalletEarningsDebugFinance.enabled { return debugFinance.access }
        #endif
        // R7-PC-D4-1 (P1): no coop-finance read grant means no 主办分润 tab at all, never a tab that can only show "—".
        guard let organizerFinance, organizerFinance.allowsRead() else { return nil }
        return organizerFinance
    }
    /// R9-PC-D4-1: 主办分润 is the 4th filter segment, shown in place of the ledger (MP scene-asset-income-detail/index.js:31-39, 59-75).
    private var organizerShown: Bool { financeAccess != nil && hold.tab == .organizer }
    var body: some View {
        VStack(spacing: 0) {
            #if DEBUG
            if financeAccess != nil, WalletEarningsDebugFinance.enabled {
                Text(verbatim: String(debugFinance.financeReads))
                    .accessibilityIdentifier("wallet.earnings.finance.reads")
                WalletFundsStagesInline(reader: reader, funds: debugStages) { Task { await loadDebugStages() } }
            }
            #endif
            incomeBody
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .walletLiquidCanvas() // merchant chrome (MP theme=merchant) keeps its light page
        // vf 12-11 (MP income-detail cy-page-title 收益明细): the large left page title, not a small bar title.
        .cyLargePageTitle("wallet.income").themeDomain(merchantView ? .merchant : .player).cyHideTabBar()
            .onChange(of: scenePhase) { _, phase in
                guard financeAccess != nil else { return }
                if phase != .active { hold.background() } else { hold.foreground() }
            }
            #if DEBUG
            .task(id: reader.scope) {
                guard WalletEarningsDebugFinance.enabled else { return }
                debugStages.clear(); await loadDebugStages()
            }
            #endif
            .appSwitcherPrivacyShield()
    }
    private var showsRevenueTabs: Bool {
        if merchantView { return false }
        if case .hidden = revenue.state { return false }
        return true
    }
    private var incomeBody: some View {
        VStack(alignment: .leading, spacing: 12) {
            if showsRevenueTabs {
                Picker("wallet.income", selection: $showsAllocations) {
                    Text("wallet.income.tab.income").tag(false)
                    Text("g6.revenue.tab").tag(true)
                }
                .cyAdaptiveSegmented().padding(.horizontal).padding(.top)
                .sensoryFeedback(.selection, trigger: showsAllocations)
                .accessibilityIdentifier("wallet.income.revenueTabs")
            }
            ZStack(alignment: .top) {
                // MP L09-121: the income list stays mounted while 分佣 is shown, so switching back keeps its pages.
                incomeLedger
                    .opacity(showsAllocations && showsRevenueTabs ? 0 : 1)
                    .allowsHitTesting(!(showsAllocations && showsRevenueTabs))
                    .accessibilityHidden(showsAllocations && showsRevenueTabs)
                if showsAllocations && showsRevenueTabs { allocationsPane }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .task(id: merchantView) { if !merchantView { await revenue.load(g6) } }
    }
    @ViewBuilder private var allocationsPane: some View {
        switch revenue.state {
        case .ready(let rows): G6RevenueAllocationsView(rows: rows)
        case .error:
            CYEmptyState(systemImage: "exclamationmark.circle", "g6.revenue.unavailable",
                         actionTitle: "action.retry", actionIdentifier: "g6.revenue.retry", action: retryRevenue)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        default: EmptyView()
        }
    }
    private func retryRevenue() { Task { await revenue.load(g6) } }
    private var incomeLedger: some View {
        VStack(alignment: .leading, spacing: 12) {
            // PC-D-4-3 (MC-41): 收益明细 is drawn once, by the bar; no second in-content title.
            incomeSegments
            if financeAccess == nil, showsCooperationFinance {
                Button(action: onCooperationFinance) {
                    Text("wallet.clubFinance").frame(maxWidth: .infinity)
                }
                .buttonStyle(.cy(.secondary))
                .padding(.horizontal)
            }
            ZStack(alignment: .top) {
                incomeLedgerList
                // ponytail: finance stays mounted across segment switches so the finance task does not restart; background drops it.
                if let access = financeAccess, hold.mounted {
                    WalletOrganizerFinancePane(access: access, mounted: hold.mounted)
                        .opacity(organizerShown ? 1 : 0)
                        .allowsHitTesting(organizerShown)
                        .accessibilityHidden(!organizerShown)
                        .zIndex(organizerShown ? 1 : 0)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
    /// R9-PC-D4-1: MP filterTabs 全部 / 创作收益 / 品牌收益 / 主办分润 (scene-asset-income-detail/index.js:31-39; index.wxml:9-11).
    private var incomeSegments: some View {
        Picker("wallet.income", selection: $segment) {
            Text("wallet.all").tag(WalletIncomeSegment.all)
            Text("wallet.creationIncome").tag(WalletIncomeSegment.create)
            Text("wallet.brandIncome").tag(WalletIncomeSegment.brand)
            if financeAccess != nil {
                Text("wallet.earnings.tab.organizer", tableName: "WalletEarningsOverview")
                    .accessibilityIdentifier("wallet.earnings.tab.organizer")
                    .tag(WalletIncomeSegment.organizer)
            }
        }
        .cyAdaptiveSegmented()
        .sensoryFeedback(.selection, trigger: segment)
        .padding()
        .accessibilityIdentifier("wallet.income.filter")
        .onChange(of: segment) { _, next in selectSegment(next) }
    }
    private var incomeLedgerList: some View {
        WalletLedgerView(reader: reader, kind: .income(filter)).id(filter.rawValue)
            .environment(\.walletLedgerEmbedded, true) // the income host already paints the canvas
            .opacity(organizerShown ? 0 : 1)
            .allowsHitTesting(!organizerShown)
            .accessibilityHidden(organizerShown)
            .zIndex(organizerShown ? 0 : 1)
    }
    /// MP onFilterChange (index.js:61-75): `club` does not reload the ledger; the other keys pick the API filter.
    private func selectSegment(_ next: WalletIncomeSegment) {
        if let apiFilter = next.apiFilter { filter = apiFilter }
        guard financeAccess != nil else { return }
        hold.select(next == .organizer ? .organizer : .income)
    }
    #if DEBUG
    private func loadDebugStages() async {
        guard WalletEarningsDebugFinance.enabled else { return }
        await debugStages.load(reader) { try await $0.stages(token: $1) }
    }
    #endif
}
@MainActor struct WalletProductsView: View {
    @Environment(\.locale) private var locale
    private var format: WalletFormatting { .init(locale: locale) }
    let reader: WalletCommerceReader
    @StateObject private var model = WalletScreen<WalletPage<WalletProduct>>()
    @State private var keyword = ""
    @State private var submittedKeyword = ""
    @State private var sort = 0
    @State private var showsSort = false
    @State private var isVisible = false
    @State private var pendingLoad: Task<Void, Never>?
    /// The five catalogue orders (`wallet.sort.0` … `wallet.sort.4`) as picker options.
    private var sortOptions: [(id: Int, title: String, detail: String?)] {
        var out: [(id: Int, title: String, detail: String?)] = []
        for value in 0..<5 {
            out.append((id: value, title: appLocalized(String.LocalizationValue(stringLiteral: "wallet.sort." + String(value)), locale: locale), detail: nil))
        }
        return out
    }
    private var sortSelection: Binding<Int?> {
        Binding(get: { sort }, set: { next in
            if let next { sort = next }
            showsSort = false
        })
    }
    var body: some View {
        WalletCardScroll {
            CYGroupedCard {
                NavigationLink { WalletCartView(reader: reader) } label: { WalletLinkRow(systemImage: "cart", title: "wallet.cart") }
                    .buttonStyle(CYPressScaleStyle())
                // Liquid Dark: the single-choice sort opens the picker sheet instead of an inline menu picker.
                CYCardRow(systemImage: "arrow.up.arrow.down", title: "wallet.sort",
                          subtitle: LocalizedStringKey("wallet.sort." + String(sort)), action: { showsSort = true })
                    .accessibilityIdentifier("wallet.sort.open")
            }
            if model.loading { CYSkeleton(variant: .card, label: "wallet.loading") }
            else if let page = model.value, model.loadedScope == reader.scope {
                if page.rows.isEmpty { ContentUnavailableView("wallet.empty", systemImage: "gift") }
                if !page.rows.isEmpty {
                    CYGroupedCard {
                        ForEach(page.rows) { item in
                            NavigationLink { WalletProductView(reader: reader, productID: item.id) } label: {
                                HStack {
                                    VStack(alignment: .leading) {
                                        Text(verbatim: item.productName ?? appLocalized("wallet.product", locale: locale))
                                        Text(format.points(item.price)).font(.subheadline).foregroundStyle(.secondary)
                                    }.accessibilityElement(children: .combine)
                                    Spacer(minLength: 8)
                                    Image(systemName: "chevron.forward").imageScale(.small).foregroundStyle(.tertiary).accessibilityHidden(true)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(CYPressScaleStyle())
                        }
                    }
                }
                if let total = page.total, total > page.rows.count { Text("wallet.sourceLimited").foregroundStyle(.secondary) }
            } else if model.failed || !reader.isConfigured || reader.scope == nil {
                WalletIssueView(reader: reader, requiresLogin: model.requiresLogin, unavailable: model.unavailable) { scheduleLoad() }
            } else {
                // An interrupted read is retryable, not a reported business failure.
                Button("wallet.retry") { scheduleLoad() }.frame(minHeight: 44)
                    .buttonStyle(.cy(.secondary))
            }
        }
        .onChange(of: sort) { _, _ in scheduleLoad() }
        .cySheet(isPresented: $showsSort) {
            CYPickerSheet(title: "wallet.sort", options: sortOptions, selection: sortSelection, onClose: { showsSort = false })
                .cySheet(detents: [.medium, .large])
        }
        .walletLiquidCanvas()
        .appNavigationTitle("wallet.mall").navigationBarTitleDisplayMode(.inline).cyHideTabBar().searchable(text: $keyword)
            .onSubmit(of: .search) { submitSearch() }
            .onChange(of: keyword) { _, value in
                // Clearing or cancelling search must restore the unfiltered catalogue.
                guard value.isEmpty, !submittedKeyword.isEmpty else { return }
                submitSearch()
            }
            .task(id: reader.scope) {
                guard !Task.isCancelled else { return }
                pendingLoad?.cancel()
                isVisible = true
                model.clear()
                await load()
            }
            .onDisappear {
                isVisible = false
                pendingLoad?.cancel()
                model.cancel()
            }.refreshable {
                guard isVisible, !Task.isCancelled else { return }
                pendingLoad?.cancel()
                await load()
            }
        .cyDomainScreen(.player)
    }
    private func submitSearch() {
        submittedKeyword = keyword
        scheduleLoad()
    }
    private func scheduleLoad() {
        guard isVisible else { return }
        pendingLoad?.cancel()
        // Retire old results synchronously, without painting an interim failure.
        model.clear()
        model.markLoading()
        let scope = reader.scope
        pendingLoad = Task {
            guard !Task.isCancelled, isVisible, scope == reader.scope else { return }
            await load()
        }
    }
    private func load() async {
        guard isVisible, !Task.isCancelled else { return }
        // Draft edits do not change refresh, retry, or sorting until submitted.
        let search = submittedKeyword; let order = sort
        await model.load(reader) { try await $0.products(sortType: order, keyword: search, token: $1) }
    }
}
@MainActor struct WalletProductView: View {
    @Environment(\.locale) private var locale
    private var format: WalletFormatting { .init(locale: locale) }
    let reader: WalletCommerceReader
    let productID: Int
    @StateObject private var model = WalletScreen<WalletProduct>()
    var body: some View {
        WalletCardScroll {
            if model.loading { CYSkeleton(variant: .detail, label: "wallet.loading") }
            else if let item = model.value, model.loadedScope == reader.scope {
                Text(verbatim: item.productName ?? appLocalized("wallet.product", locale: locale)).font(.title3.bold())
                CYGroupedCard {
                    LabeledContent("wallet.price", value: format.points(item.price))
                    LabeledContent("wallet.stock", value: format.count(item.stock))
                }
                if let skus = item.skuList, !skus.isEmpty {
                    CYGroupedCard {
                        ForEach(skus) { sku in
                            VStack(alignment: .leading) {
                                Text(verbatim: sku.skuName ?? appLocalized("wallet.sku", locale: locale))
                                Text(format.points(sku.price))
                                LabeledContent("wallet.stock", value: format.count(sku.stock))
                            }.accessibilityElement(children: .combine)
                        }
                    }
                }
                if let html = item.detailHtml {
                    // Plain accessible text only: never execute HTML or load remote resources.
                    Text(verbatim: html.replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression))
                }
                Text("wallet.dormant").foregroundStyle(.secondary).accessibilityIdentifier("wallet.dormant")
            } else { WalletIssueView(reader: reader, requiresLogin: model.requiresLogin) { Task { await load() } } }
        }
        .walletLiquidCanvas()
        .appNavigationTitle("wallet.product").navigationBarTitleDisplayMode(.inline).cyHideTabBar().task(id: reader.scope) { model.clear(); await load() }.onDisappear { model.cancel() }
        .cyDomainScreen(.player)
    }
    private func load() async { await model.load(reader) { try await $0.product(id: productID, token: $1) } }
}
@MainActor struct WalletCartView: View {
    @Environment(\.locale) private var locale
    private var format: WalletFormatting { .init(locale: locale) }
    let reader: WalletCommerceReader
    @StateObject private var model = WalletScreen<WalletPage<WalletCartItem>>()
    @State private var selected = Set<Int>()
    var body: some View {
        WalletCardScroll {
            if model.loading { CYSkeleton(variant: .row, label: "wallet.loading") }
            else if let page = model.value, model.loadedScope == reader.scope {
                if page.rows.isEmpty { CYEmptyState(systemImage: "cart", "wallet.empty") }
                if !page.rows.isEmpty {
                CYGroupedCard {
                ForEach(page.rows) { item in
                    Toggle(isOn: Binding(get: { selected.contains(item.id) }, set: { yes in
                        if yes { selected.insert(item.id) } else { selected.remove(item.id) }
                    })) {
                        VStack(alignment: .leading) {
                            Text(verbatim: item.productName ?? appLocalized("wallet.product", locale: locale))
                            Text(format.points(item.price))
                            LabeledContent("wallet.quantity", value: format.count(item.quantity))
                            LabeledContent("wallet.subtotal", value: format.points(item.subtotalPoints.map(WalletAmount.init)))
                        }
                    }.accessibilityIdentifier("wallet.cart.\(item.id)")
                }
                }
                }
                if let total = page.total, total > page.rows.count { Text("wallet.sourceLimited").foregroundStyle(.secondary) }
                Text("wallet.dormant").foregroundStyle(.secondary)
            } else { WalletIssueView(reader: reader, requiresLogin: model.requiresLogin) { Task { await load() } } }
        }
        // Liquid Dark: the one primary (preview the selection) floats above the safe area, only while rows are selected.
        .cyBottomCTA {
            if !selected.isEmpty, model.value != nil, model.loadedScope == reader.scope {
                NavigationLink { WalletCheckoutView(reader: reader, cartIDs: selected.sorted()) } label: {
                    Text("wallet.preview").frame(maxWidth: .infinity)
                }
                .buttonStyle(.cy(.primary))
                .accessibilityIdentifier("wallet.cart.preview")
            }
        }
        .walletLiquidCanvas()
        .appNavigationTitle("wallet.cart").navigationBarTitleDisplayMode(.inline).cyHideTabBar().task(id: reader.scope) { selected = []; model.clear(); await load() }
            .onDisappear { model.cancel() }.refreshable { selected = []; await load() }
        .cyDomainScreen(.player)
    }
    private func load() async { await model.load(reader) { try await $0.cart(token: $1) } }
}
@MainActor struct WalletCheckoutView: View {
    @Environment(\.locale) private var locale
    private var format: WalletFormatting { .init(locale: locale) }
    let reader: WalletCommerceReader
    let cartIDs: [Int]
    @StateObject private var model = WalletScreen<WalletCheckoutPreview>()
    var body: some View {
        WalletCardScroll {
            if model.loading { CYSkeleton(variant: .formSection, label: "wallet.loading") }
            else if let preview = model.value, model.loadedScope == reader.scope {
                CYGroupedCard {
                LabeledContent("wallet.productAmount", value: format.points(preview.productAmount))
                LabeledContent("wallet.deliveryFee", value: format.points(preview.deliveryFee))
                LabeledContent("wallet.taxFee", value: format.points(preview.taxFee))
                LabeledContent("wallet.total", value: format.points(preview.totalAmount))
                LabeledContent("wallet.requiredPoints", value: format.points(preview.requiredPoints.map(WalletAmount.init)))
                LabeledContent("wallet.pointsBalance", value: format.points(preview.pointBalance))
                if let enough = preview.hasEnoughPoints { Text(LocalizedStringKey(enough ? "wallet.sufficient" : "wallet.insufficient")) }
                else { Text("wallet.balanceUnknown") }
                }
                CYGroupedCard {
                if let address = preview.address {
                    LabeledContent("wallet.addressReference", value: String(address.id))
                    if let phone = address.maskedPhone { Text(verbatim: phone) }
                } else { Text("wallet.addressMissing") }
                }
                Text("wallet.previewOnly").foregroundStyle(.secondary).accessibilityIdentifier("wallet.previewOnly")
                Text("wallet.dormant").foregroundStyle(.secondary)
            } else { WalletIssueView(reader: reader, requiresLogin: model.requiresLogin) { Task { await load() } } }
        }
        .walletLiquidCanvas()
        .appNavigationTitle("wallet.preview").navigationBarTitleDisplayMode(.inline).cyHideTabBar().task(id: reader.scope) { model.clear(); await load() }.onDisappear { model.cancel() }
        .cyDomainScreen(.player)
    }
    private func load() async { await model.load(reader) { try await $0.checkout(cartIDs: cartIDs, token: $1) } }
}
@MainActor struct WalletWithdrawalsView: View {
    @Environment(\.locale) private var locale
    private var format: WalletFormatting { .init(locale: locale) }
    let reader: WalletCommerceReader
    var showsSupportContact = true
    @StateObject private var model = WalletScreen<WalletPage<WalletWithdrawalRecord>>()
    @State private var showContact = false
    var body: some View {
        WalletCardScroll {
            CYGroupedCard {
                Label("bank.withdrawal.historyNotice", systemImage: "info.circle")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if model.loading { CYSkeleton(variant: .row, label: "wallet.loading") }
            else if let page = model.value, model.loadedScope == reader.scope {
                if page.rows.isEmpty { CYEmptyState(systemImage: "tray", "wallet.withdrawals.emptyTitle").accessibilityIdentifier("wallet.withdrawals.empty") }
                if !page.rows.isEmpty {
                CYGroupedCard {
                ForEach(page.rows) { item in
                    VStack(alignment: .leading, spacing: 4) {
                        Text("wallet.withdrawal.rowTitle").font(.headline)
                        Text(format.amount(item.amount, currency: item.currency)).monospacedDigit()
                        Text(LocalizedStringKey(item.statusKey)).font(.subheadline).foregroundStyle(.secondary)
                        if let received = item.receivedAmount {
                            LabeledContent { Text(verbatim: format.amount(received, currency: item.currency)) } label: {
                                Text("member.wallet.received", tableName: "MemberProfile")
                            }
                        }
                        if let date = item.createTime { Text(verbatim: LocaleDisplay.civil(date, locale: locale)).font(.footnote).foregroundStyle(.secondary) }
                        // a11y-dt r3: "•••• 1234" was read as four bullets; speak "Account ending in 1, 2, 3, 4".
                        if let account = item.maskedAccount {
                            Text(verbatim: account).font(.footnote).foregroundStyle(.secondary)
                                .accessibilityLabel(WalletMaskedAccountSpeech.label(account))
                        }
                    }.accessibilityElement(children: .combine).accessibilityIdentifier("wallet.withdrawal.\(item.id)")
                }
                }
                }
                if let total = page.total, total > page.rows.count { Text("wallet.sourceLimited").foregroundStyle(.secondary) }
            } else {
                // MP scene-member-withdraw-history wxml:18: 提现记录加载失败 / 当前身份不能查看提现记录.
                WalletIssueView(reader: reader, requiresLogin: model.requiresLogin, unavailable: model.unavailable,
                                failedKey: "withdrawal.history.failed.title", deniedKey: "withdrawal.history.denied.title") { Task { await load() } }
            }
            // v1 (no IAP): payout is off, so the support contact entry is not built.
            if showsSupportContact, WalletPayoutCapability.isOn {
                Button("withdrawal.support.contact") { showContact = true }
                    .buttonStyle(.cy(.secondary))
                    .accessibilityIdentifier("wallet.withdrawals.support")
            }
        }
        .walletLiquidCanvas()
        .appNavigationTitle("wallet.withdrawals").navigationBarTitleDisplayMode(.inline).cyHideTabBar().task(id: reader.scope) { showContact = false; model.clear(); await load() }
            .onDisappear { model.cancel() }.refreshable { await load() }
            // Uses the inherited, independently reviewed support reader. History access
            // does not supply a contact or authorize support configuration/copying.
            .cySheet(isPresented: $showContact) {
                WithdrawalSupportContactView()
                    .cySheet(detents: [.medium, .large])
            }
            .appSwitcherPrivacyShield()
            .cyDomainScreen(.player)
    }
    private func load() async { await model.load(reader) { try await $0.withdrawals(token: $1) } }
}

/// a11y-dt r3: VoiceOver text for a masked account (`•••• 1234` → "Account ending in 1 2 3 4"; `••••` → "Account number hidden").
enum WalletMaskedAccountSpeech {
    static func tail(_ masked: String) -> String {
        let digits = masked.filter { $0 != "•" && $0 != " " }
        return digits.map { String($0) }.joined(separator: " ")
    }
    static func label(_ masked: String) -> Text {
        let spoken = tail(masked)
        if spoken.isEmpty { return Text("a11y.label.accountHidden") }
        return Text("a11y.label.accountEnding \(spoken)")
    }
}

@MainActor struct WalletPointsTasksView: View {
    @Environment(\.locale) private var locale
    private var format: WalletFormatting { .init(locale: locale) }
    let reader: WalletCommerceReader
    @StateObject private var model = WalletScreen<[WalletPointsTask]>()
    var body: some View {
        WalletCardScroll {
            if model.loading { CYSkeleton(variant: .row, label: "wallet.loading").accessibilityIdentifier("wallet.tasks.loading") }
            else if let rows = model.value, model.loadedScope == reader.scope {
                // OWN-D-01.a: earn rules, then eventType 14 as 「积分消耗」 (`mp:subpackageMember/components/cy/profile/index.wxml:658-686`).
                let rules = WalletPointsRules(rows)
                // mp-states r3: MP profile wxml:660 cy-empty 暂无积分任务.
                if rules.earn.isEmpty && rules.spend.isEmpty { CYEmptyState(systemImage: "list.bullet", "wallet.tasks.empty").accessibilityIdentifier("wallet.tasks.empty") }
                if !rules.earn.isEmpty {
                CYGroupedCard {
                ForEach(rules.earn) { item in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(verbatim: item.title ?? appLocalized("wallet.entry", locale: locale))
                        if let description = item.description { Text(verbatim: description) }
                        Text(verbatim: item.value.map { format.points($0) } ?? PointsHistoryPageModel.unknownMark)
                            .accessibilityLabel(item.value == nil ? Text("growth.unknownValue") : Text(verbatim: item.value.map { format.points($0) } ?? PointsHistoryPageModel.unknownMark))
                        LabeledContent("wallet.doneCount") { Text(verbatim: item.pointsNum == nil ? PointsHistoryPageModel.unknownMark : format.count(item.pointsNum)).accessibilityLabel(item.pointsNum == nil ? Text("growth.unknownValue") : Text(verbatim: item.pointsNum == nil ? PointsHistoryPageModel.unknownMark : format.count(item.pointsNum))) }
                    }.accessibilityElement(children: .combine)
                }
                }
                }
                if !rules.spend.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        WalletGroupHeading(Text("wallet.points.spendRules"))
                        CYGroupedCard {
                        ForEach(rules.spend) { item in
                            VStack(alignment: .leading, spacing: 6) {
                                Text(verbatim: item.title ?? appLocalized("wallet.entry", locale: locale))
                                if let description = item.description { Text(verbatim: description) }
                                // The value is the server rule, per use; the client never writes in a number.
                                Text(verbatim: item.value.map { "−" + format.points($0) } ?? PointsHistoryPageModel.unknownMark)
                                    .accessibilityLabel(item.value == nil ? Text("growth.unknownValue") : Text(verbatim: item.value.map { "−" + format.points($0) } ?? PointsHistoryPageModel.unknownMark))
                                LabeledContent("wallet.points.spendUsedCount") { Text(verbatim: item.pointsNum == nil ? PointsHistoryPageModel.unknownMark : format.count(item.pointsNum)).accessibilityLabel(item.pointsNum == nil ? Text("growth.unknownValue") : Text(verbatim: item.pointsNum == nil ? PointsHistoryPageModel.unknownMark : format.count(item.pointsNum))) }
                            }
                            .accessibilityElement(children: .combine)
                            .accessibilityIdentifier("wallet.points.spendRule")
                        }
                        }
                    }
                }
            } else { WalletIssueView(reader: reader, requiresLogin: model.requiresLogin, unavailable: model.unavailable) { Task { await load() } } }
        }
        .walletLiquidCanvas()
        .appNavigationTitle("wallet.tasks").navigationBarTitleDisplayMode(.inline).cyHideTabBar().task(id: reader.scope) { model.clear(); await load() }.onDisappear { model.cancel() }
        .cyDomainScreen(.player)
    }
    private func load() async { await model.load(reader) { try await $0.pointsTasks(token: $1) } }
    @ViewBuilder private func pointsRuleRow(_ item: WalletPointsTask) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(verbatim: item.title ?? appLocalized("wallet.entry", locale: locale))
            if let description = item.description { Text(verbatim: description) }
            Text(verbatim: item.value.map { format.points($0) } ?? PointsHistoryPageModel.unknownMark)
                .accessibilityLabel(item.value == nil ? Text("growth.unknownValue") : Text(verbatim: item.value.map { format.points($0) } ?? PointsHistoryPageModel.unknownMark))
            LabeledContent("wallet.doneCount") { Text(verbatim: item.pointsNum == nil ? PointsHistoryPageModel.unknownMark : format.count(item.pointsNum)).accessibilityLabel(item.pointsNum == nil ? Text("growth.unknownValue") : Text(verbatim: item.pointsNum == nil ? PointsHistoryPageModel.unknownMark : format.count(item.pointsNum))) }
        }.accessibilityElement(children: .combine)
    }
}

/// Author revenue tab (OWN-D-10). Empty and non-participants hide the tab.
/// A failed read says 「收益暂不可用」 and never draws 0.
enum WalletAuthorRevenueTab {
    static let unavailable = OwnerDecisionRevenueGate.unavailable
    static func phase(readFailed: Bool, participant: Bool, isEmpty: Bool) -> OwnerDecisionRevenueGate.Phase {
        OwnerDecisionRevenueGate.phase(readFailed: readFailed, participant: participant, isEmpty: isEmpty)
    }
}

/// Wallet figures appear after a spinner; VoiceOver users get one generic announcement (never the amount, which is privacy sensitive).
enum WalletLoadAnnouncement {
    static func shouldAnnounce(wasLoading: Bool, isLoading: Bool, hasValue: Bool) -> Bool {
        wasLoading && !isLoading && hasValue
    }
    static func text(locale: Locale) -> String {
        appLocalized("wallet.loadAnnouncement.updated", locale: locale)
    }
}

/// Quick action (pp8, MP scene-asset-earnings ae-action): a round icon button with its short label under it, the
/// Revolut balance row. The primary action (提现) is the filled circle; the rest are the dark glass circle.
private struct WalletQuickAction: View {
    let title: LocalizedStringKey
    let icon: String
    let id: String
    var isPrimary = false
    var destination: (() -> AnyView)?
    var action: (() -> Void)?
    /// vf 12-11 (MP .ae-action__ic): 112 rpx circles.
    @ScaledMetric(relativeTo: .body) private var side: CGFloat = VFTP.rpx(112)
    init(title: LocalizedStringKey, icon: String, id: String, destination: @escaping () -> AnyView) {
        self.title = title; self.icon = icon; self.id = id; self.destination = destination
    }
    init(title: String, icon: String, id: String, action: @escaping () -> Void) {
        self.title = LocalizedStringKey(title); self.icon = icon; self.id = id; self.action = action
    }
    func primary(_ on: Bool) -> Self { var copy = self; copy.isPrimary = on; return copy }
    private var label: some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.title3.weight(.medium))
                .foregroundStyle(isPrimary ? CYColor.actionPrimaryFg : CYColor.textPrimary)
                .frame(width: side, height: side)
                // vf 12-11 (MP .ae-action__ic / --primary): primary fill for 提现, the secondary action fill
                // (no outline) for the rest.
                .background(isPrimary ? CYColor.actionPrimaryBg : CYColor.actionSecondary, in: Circle())
                .accessibilityHidden(true)
            // MP .ae-action: caption, primary text, 16 rpx under the circle.
            Text(title).cyText(.caption)
                .foregroundStyle(CYColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(minWidth: side)
        .contentShape(Rectangle())
    }
    @ViewBuilder private var control: some View {
        if let destination { NavigationLink { destination() } label: { label }.questifyHidesLinkIndicator() }
        else { Button { action?() } label: { label } }
    }
    var body: some View {
        control
            .buttonStyle(CYLiquidPressStyle())
            .accessibilityIdentifier(id)
    }
}
extension WalletQuickAction: Identifiable {}

/// A navigation row inside a grouped card (Liquid Dark): the card row with a trailing chevron. The enclosing
/// `NavigationLink` stays the control, so destinations, gates and identifiers are unchanged.
private struct WalletLinkRow: View {
    let systemImage: String?
    let title: LocalizedStringKey
    var subtitle: LocalizedStringKey? = nil
    var body: some View {
        CYCardRow(systemImage: systemImage, title: title, subtitle: subtitle, action: nil, trailing: {
            Image(systemName: "chevron.forward")
                .imageScale(.small)
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        })
        .contentShape(Rectangle())
    }
}

/// pp8: the 更多 menu rows (MP scene-asset-earnings 更多), with the identifiers the pushed rows used before.
private enum WalletEarningsMoreItem: String, Hashable, Identifiable {
    case clubSettlement, personalPayout, withdrawals, inviteHistory, points, mall
    var id: String { rawValue }
    var titleKey: LocalizedStringKey {
        switch self {
        case .clubSettlement: return "wallet.more.clubSettlement"
        case .personalPayout: return "wallet.more.personalPayout"
        case .withdrawals: return "wallet.withdrawals"
        case .inviteHistory: return "social.invites.title"
        case .points: return "wallet.points"
        case .mall: return "wallet.mall"
        }
    }
    var icon: String {
        switch self {
        case .clubSettlement: return "list.bullet"
        case .personalPayout: return "creditcard"
        case .withdrawals: return "clock"
        case .inviteHistory: return "gift"
        case .points: return "star.circle"
        case .mall: return "bag"
        }
    }
}

/// pp8: MP earnings-view `sourceOf` for the 本月收入明细 rows: eventType 1 主题售卖, 2 (and a 3 income) 活动分润,
/// 4 提现退回, 5 邀请奖励, anything else 其他收入.
private struct WalletEarningsMonthSource {
    let titleKey: String
    let icon: String
    init(_ row: WalletLedgerRow) {
        switch row.eventType {
        case 1: titleKey = "pp8.wallet.source.topic"; icon = "map"
        case 2: titleKey = "wallet.event.activityShare"; icon = "flag"
        case 3 where row.changeType == 1: titleKey = "wallet.event.activityShare"; icon = "flag"
        case 4: titleKey = "pp8.wallet.source.refund"; icon = "yensign.circle"
        case 5: titleKey = "pp8.wallet.source.invite"; icon = "gift"
        default: titleKey = "pp8.wallet.source.other"; icon = "yensign.circle"
        }
    }
}

enum WalletCurrencySymbol {
    /// nil only when the currency is truly unknown (nil/blank); a known code without a glyph shows the code.
    static func symbol(_ currency: String?) -> String? {
        guard let code = currency?.trimmingCharacters(in: .whitespacesAndNewlines).uppercased(), !code.isEmpty else { return nil }
        switch code {
        case "CNY", "RMB": return "¥"
        case "USD": return "$"
        case "EUR": return "€"
        case "GBP": return "£"
        default: return code
        }
    }

    /// ds-consistency r3: one money label app-wide, the shared `LocaleDisplay.money` rule — the narrow `¥`
    /// in every language (US r2), the same glyph as Me balance, orders, passes and registration.
    static func symbol(_ currency: String?, locale: Locale) -> String? {
        guard let base = symbol(currency) else { return nil }
        guard base == symbol("CNY"), !LocaleDisplay.isChinese(locale) else { return base }
        return LocaleDisplay.currencySymbol(currencyCode: "CNY", locale: locale)
    }

    /// A drawn symbol (`¥`, `CN¥`, `$`), not a bare ISO code (`JPY`), so it can sit before the number.
    static func isGlyph(_ symbol: String) -> Bool {
        symbol.unicodeScalars.contains { !CharacterSet.letters.contains($0) }
    }
}

/// Centered earnings hero: grey label above a large tabular amount. An unknown currency shows a small grey dash in the symbol slot.
private struct WalletEarningsHero: View {
    let label: String
    let number: String
    let symbol: String?
    var body: some View {
        // vf 12-11 (MP .ae-card): label 500 tertiary, 16 rpx above the amount, the pair 32 rpx inside.
        VStack(spacing: CYDS.Space.x2) {
            Text(label).cyText(.label, weight: .medium).foregroundStyle(CYColor.textTertiary).multilineTextAlignment(.center)
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                if let symbol {
                    Text(symbol).font(.title.bold())
                } else {
                    Text("—").font(.subheadline).foregroundStyle(.secondary).padding(.trailing, 4)
                        .accessibilityLabel(Text(verbatim: ""))
                }
                Text(number).cyText(.data2XL, monospacedDigit: true)
            }
            .foregroundStyle(CYColor.textPrimary)
            .multilineTextAlignment(.center)
        }
        .padding(.vertical, CYDS.Space.x4)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// FIN-18-6: MP points-history rows.js `shortTimeText`: `YYYY-MM-DD HH:MM…` → `M月D日 HH:MM`; anything else verbatim.
/// Other locales get the localized month-day-time (`Nov 6, 6:20 PM`) from `LocaleDisplay.monthDay`.
enum WalletPointsShortTime {
    static func text(_ value: String, locale: Locale? = nil) -> String {
        let text = value.trimmingCharacters(in: .whitespacesAndNewlines)
        let chars = Array(text)
        guard chars.count >= 16, chars[4] == "-", chars[7] == "-", chars[10] == " " || chars[10] == "T", chars[13] == ":",
              let month = Int(String(chars[5...6])), let day = Int(String(chars[8...9])),
              (1...12).contains(month), (1...31).contains(day),
              chars[11...12].allSatisfy(\.isNumber), chars[14...15].allSatisfy(\.isNumber) else { return text }
        // Chinese (or no locale) keeps the MP `M月D日 HH:MM`; LocaleDisplay prints both shapes from the wall-clock parts.
        let shown = locale ?? Locale(identifier: "zh_Hans_CN")
        guard let year = Int(String(chars[0...3])), let hour = Int(String(chars[11...12])), let minute = Int(String(chars[14...15])),
              let localized = LocaleDisplay.monthDay(month: month, day: day, year: year, hour: hour, minute: minute, locale: shown)
        else { return text }
        return localized
    }
}

/// R9-PC-D5-1: MP assetcenter/earnings/index.js:61-76 opens the 提现 customer-service popup only when role/info
/// `permission.withdrawable` is true; otherwise it says 暂无提现权限. No write either way.
private struct WalletWithdrawPermissionKey: EnvironmentKey {
    static let defaultValue: (@MainActor () async throws -> Bool?)? = nil
}
extension EnvironmentValues {
    /// nil result: role/info is not readable here, so the page keeps the plain contact view.
    var walletWithdrawPermission: (@MainActor () async throws -> Bool?)? {
        get { self[WalletWithdrawPermissionKey.self] }
        set { self[WalletWithdrawPermissionKey.self] = newValue }
    }
}

@MainActor struct WalletWithdrawPermissionGate: View {
    @Environment(\.walletWithdrawPermission) private var readPermission
    private enum Phase: Equatable { case loading, allowed, denied, failed }
    @State private var phase: Phase = .loading
    var body: some View {
        Group {
            switch phase {
            case .loading: CYSkeleton(variant: .formSection, label: "wallet.loading").padding(.horizontal).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            case .allowed: WithdrawalSupportContactView()
            case .denied:
                CYEmptyState(systemImage: "lock", "wallet.withdraw.noPermission")
                    .accessibilityIdentifier("wallet.withdraw.noPermission")
            case .failed:
                CYEmptyState(systemImage: "exclamationmark.triangle", "wallet.withdraw.permissionFailed",
                             actionTitle: "action.retry", action: retry)
            }
        }
        .walletLiquidCanvas()
        .task { await load() }
    }
    private func retry() { Task { await load() } }
    private func load() async {
        guard let readPermission else { phase = .allowed; return }
        phase = .loading
        do {
            switch try await readPermission() {
            case .some(true), .none: phase = .allowed
            case .some(false): phase = .denied
            }
        } catch is CancellationError {
            return
        } catch {
            phase = .failed
        }
    }
}

/// vf 12-11 (MP earnings-overview .eo-sec): section-title 700 heading, a trailing link, 8 rpx sides, 24 rpx under it.
private struct WalletEarningsVFHeading<Trailing: View>: View {
    let title: Text
    @ViewBuilder var trailing: () -> Trailing
    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            title.cyText(.sectionTitle, weight: .bold)
                .foregroundStyle(CYColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: CYDS.Space.x2)
            trailing()
        }
        .padding(.horizontal, CYDS.Space.x1)
        .padding(.bottom, CYDS.Space.x3)
    }
}

/// vf 12-11 (MP earnings-overview .eo-card): --cy-color-bg-surface, --cy-radius-xl (40 rpx), 32 rpx sides.
private struct WalletEarningsVFCard: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(.horizontal, CYDS.Space.x4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CYColor.bgSurface, in: RoundedRectangle(cornerRadius: VFTP.rpx(40), style: .continuous))
    }
}

/// vf 12-11 (MP earnings-overview .eo-none): one centred label line in the tertiary text, 72 rpx above and below.
private struct WalletEarningsVFNone: View {
    let text: Text
    var body: some View {
        text.cyText(.label)
            .foregroundStyle(CYColor.textTertiary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.vertical, VFTP.rpx(72))
            .contentShape(Rectangle())
    }
}
