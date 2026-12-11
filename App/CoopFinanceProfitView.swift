import SwiftUI

private struct CoopWalletReaderKey: EnvironmentKey {
    static let defaultValue: WalletCommerceReader? = nil
}
extension EnvironmentValues {
    /// Wallet session used for owner-only funds stages and withdrawal records on coop pages.
    var coopWalletReader: WalletCommerceReader? {
        get { self[CoopWalletReaderKey.self] }
        set { self[CoopWalletReaderKey.self] = newValue }
    }
}

/// Source `pages/coop/finance` deep-link shell around `components/cy/scene-merchant-profit`.
/// Read-only: the only action opens platform withdrawal support; nothing here moves money.
@MainActor struct CoopFinanceProfitView: View {
    let reader: any CoopFlowReading
    @Environment(\.coopWalletReader) private var walletReader
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var profit: CoopFinanceProfit?
    @State private var issue: CoopFinanceProfit.ReadIssue?
    @State private var loadedSession: CoopFlowSession?
    @State private var generation = UUID()
    @State private var refresh = UUID()
    @State private var showsSupport = false

    var body: some View {
        // vf 12-11 (MP coop/finance shell + subpackageA scene-merchant-profit): `cy-page-title` 分润明细 as the large
        // left title, then the profit content on the flat page ground — stat cards, funds stages, the centred withdraw
        // entry, 各主题结算 and one `.fc-card` per topic. No grouped list.
        CYLargeTitleScroll(title: Text("cooperation.finance.title")) {
            VStack(alignment: .leading, spacing: FinanceMP.cardGap) {
                if reader.session == nil { failure(.authRequired) }
                else if loadedSession != reader.session { loadingRow.accessibilityIdentifier("cooperation.finance.loading") }
                else if let issue { failure(issue) }
                else if let profit { content(profit) }
                else { loadingRow }
            }
            .padding(.bottom, FinanceMP.pageBottom)
        }
        .cyPageBackground()
        .cyGroupedSurface()
        .cyHeroScreen()
        .themeDomain(.merchant)
        .cyHideTabBar(true)
        .modifier(CoopOperationListPresentation())
        .labeledContentStyle(CoopFinancialRowStyle())
        .cyMiniListScreen()
        .task(id: "\(reader.session?.accountID ?? 0):\(reader.session?.epoch ?? 0):\(refresh)") { await load() }
        .refreshable { await load() }
        .onDisappear { generation = UUID() }
        .onChange(of: reader.session) { _, _ in showsSupport = false }
        .cySheet(isPresented: $showsSupport) {
            WithdrawalSupportContactView()
                .cyDomainSheet(detents: [.half, .full])
                .themeDomain(.merchant)
        }
        .accessibilityIdentifier("cooperation.finance")
    }

    private var loadingRow: some View {
        CYSkeleton()
            .padding(.vertical, CYSpacing.md)
            .accessibilityLabel(Text("cooperation.loading"))
    }

    @ViewBuilder private func content(_ profit: CoopFinanceProfit) -> some View {
        // Parity coop/finance P1 (source k6 N-4): with no settlements the page is the empty state only — no
        // zero hero, no hand-off card, no disabled 提现.
        if profit.topics.isEmpty {
            CYEmptyState(systemImage: "tray", "cooperation.finance.empty", messageIdentifier: "cooperation.finance.empty")
        } else {
            settledContent(profit)
        }
        CoopFlowSafetyNotice()
    }

    @ViewBuilder private func settledContent(_ profit: CoopFinanceProfit) -> some View {
        // MP `cy-stat-card` columns=1 (`.stat-grid`): one card per stat, 16rpx apart — label (12 pt secondary) over a
        // bold tabular amount; radius `--cy-radius-lg` (16 pt), padding 28rpx, no border.
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            ForEach(profit.stats, id: \.key) { stat in
                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    Text(LocalizedStringKey("cooperation.finance.stat." + stat.key.rawValue))
                        .cyText(.meta).foregroundStyle(CYColor.textSecondary)
                    Text(verbatim: statText(stat)).cyText(.dataXL).monospacedDigit()
                        .foregroundStyle(stat.amount == nil ? CYColor.textTertiary : CYColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .modifier(FinanceMPCard(padding: FinanceMP.statPadding))
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("cooperation.finance.stat.\(stat.key.rawValue)")
            }
        }
        // MP scene-merchant-profit order: stat card → owner funds stages → adjust reason → withdraw entry.
        if profit.isOwner, let walletReader { CoopFinanceFundsStagesSection(reader: walletReader) }
        if let reason = profit.adjustReason {
            // MP `.adjust-reason`: caption, secondary, 6 pt under the cards.
            Text(verbatim: reason).cyText(.caption).foregroundStyle(CYColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        // HANDOFF-R1 MR-38 / MR-07 (owner Q-A): the support hand-off is named, with the next steps.
        MerchantR1WithdrawalHandOff()
        // MP `.withdraw-entry` (centred, 48rpx below): one `cy-btn` 联系平台客服提现 — primary when there is credited
        // profit share, secondary (and disabled) otherwise. It only opens support; it does not pay out.
        VStack(spacing: CYDS.Space.x2) {
            Button {
                if profit.canWithdraw, loadedSession == reader.session { showsSupport = true }
            } label: {
                Text("cooperation.finance.withdraw").frame(maxWidth: .infinity)
            }
            .buttonStyle(CYDSButtonStyle(kind: profit.canWithdraw ? .primary : .secondary))
            .disabled(!profit.canWithdraw)
            .accessibilityLabel(Text(LocalizedStringKey(withdrawAccessibilityKey(profit.withdrawState))))
            .accessibilityIdentifier("cooperation.finance.withdraw")
            // MP `.withdraw-reason`: centred caption under the button.
            if profit.withdrawState == .unknown { Text("cooperation.finance.withdraw.unknown").cyText(.caption).foregroundStyle(CYColor.textSecondary).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true) }
            else if profit.withdrawState == .zero { Text("cooperation.finance.withdraw.zero").cyText(.caption).foregroundStyle(CYColor.textSecondary).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true) }
        }
        .frame(maxWidth: .infinity)
        // MP `.sec-title.cy-h2` 各主题结算 (18 pt 800; 28rpx above, 16rpx below) over the `.fc-list` (16rpx apart).
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            Text("cooperation.finance.topics")
                .cyText(.sectionTitle, weight: .heavy).foregroundStyle(CYColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
            ForEach(Array(profit.topics.enumerated()), id: \.offset) { index, topic in
                if let id = topic.topicID, topic.canOpenDetail {
                    NavigationLink { CoopSettlementDetailView(reader: reader, source: .finance, id: id) } label: { row(topic) }
                        .buttonStyle(.cyPressable)
                        .accessibilityIdentifier("coopflow.settlement.finance.\(id)")
                } else { row(topic).accessibilityIdentifier("cooperation.finance.topic.unavailable.\(index)") }
            }
            Text("cooperation.finance.explainer")
                .cyText(.caption).foregroundStyle(CYColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, FinanceMP.sectionTop)
    }

    /// MP `.fc-card`: name + income on top, the arrived status / merchant status with the status badge below, a chevron
    /// on the right; `--cy-bg-card`, `--cy-radius-lg` (16 pt), padding 24rpx, min-height 88rpx.
    private func row(_ topic: CoopFinanceProfit.Topic) -> some View {
        let settled = topic.status != .unsettled && topic.status != .settlementUnknown
        return HStack(alignment: .center, spacing: CYDS.Space.x2) {
            VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                if dynamicTypeSize.isAccessibilitySize {
                    Text(verbatim: topicName(topic)).cyText(.bodyCompact, weight: .semibold).foregroundStyle(CYColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    topicAmount(topic)
                    topicStatus(topic, settled: settled)
                    CoopFinanceBadge(settled: settled, status: topic.status)
                } else {
                    HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x2) {
                        Text(verbatim: topicName(topic)).cyText(.bodyCompact, weight: .semibold).foregroundStyle(CYColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        topicAmount(topic)
                    }
                    HStack(alignment: .center, spacing: CYDS.Space.x2) {
                        topicStatus(topic, settled: settled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        CoopFinanceBadge(settled: settled, status: topic.status)
                    }
                }
            }
            Image(systemName: "chevron.right")
                .cyText(.meta, weight: .semibold)
                .foregroundStyle(CYColor.textSecondary)
                .accessibilityHidden(true)
        }
        .frame(minHeight: FinanceMP.rowMinHeight)
        .modifier(FinanceMPCard(padding: CYDS.Space.x3))
        .contentShape(Rectangle())
        // One stop per topic (name, status, amount, badge), also when the row is not a link.
        .accessibilityElement(children: .combine)
    }
    private func topicAmount(_ topic: CoopFinanceProfit.Topic) -> some View {
        // MP `.fc-income`: 14 pt 700 tabular, `—` until settled.
        Text(verbatim: topic.status != .unsettled && topic.status != .settlementUnknown ? topic.income.map { LocaleDisplay.money($0, negative: false, locale: locale) } ?? "—" : "—")
            .cyText(.bodyCompact, weight: .bold).monospacedDigit().foregroundStyle(CYColor.textPrimary).fixedSize(horizontal: false, vertical: true)
    }
    private func topicStatus(_ topic: CoopFinanceProfit.Topic, settled: Bool) -> some View {
        // MP `.fc-state-copy`: `.fc-arrived-date` (the status, only once settled — the badge carries it before) over
        // `.fc-meta` (merchant status), both 11 pt.
        VStack(alignment: .leading, spacing: CYSpacing.xs) {
            if settled {
                Text(LocalizedStringKey("cooperation.finance.status." + topic.status.rawValue)).cyText(.caption).foregroundStyle(CYColor.textSecondary)
            }
            Text(LocalizedStringKey("cooperation.finance.merchant." + topic.merchantStatus.rawValue))
                .cyText(.caption).foregroundStyle(CYColor.textTertiary)
        }.fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private func failure(_ issue: CoopFinanceProfit.ReadIssue) -> some View {
        let key: String = issue == .authRequired ? "auth" : issue == .accessDenied ? "denied" : "failed"
        // Sign-in is owned by the account entry; this page never presents credentials itself.
        let canRetry = issue != .authRequired || reader.session != nil
        Group {
            if canRetry {
                CYEmptyState(
                    systemImage: issue == .accessDenied ? "lock" : "exclamationmark.triangle",
                    LocalizedStringKey("cooperation.finance.issue." + key + ".title"),
                    detail: LocalizedStringKey("cooperation.finance.issue." + key + ".detail"),
                    messageIdentifier: "cooperation.finance.issue.\(key)",
                    actionTitle: "action.retry",
                    actionIdentifier: "cooperation.finance.retry",
                    actionStyle: .primary,
                    kind: .failure
                ) { refresh = UUID() }
            } else {
                CYEmptyState(
                    systemImage: "exclamationmark.triangle",
                    LocalizedStringKey("cooperation.finance.issue." + key + ".title"),
                    detail: LocalizedStringKey("cooperation.finance.issue." + key + ".detail"),
                    messageIdentifier: "cooperation.finance.issue.\(key)",
                    kind: .failure
                )
            }
        }
    }

    private func topicName(_ topic: CoopFinanceProfit.Topic) -> String {
        if let name = topic.topicName { return name }
        if let id = topic.topicID, id != 0 { return appLocalized("cooperation.finance.topicFallback \(id)", locale: locale) }
        return appLocalized("cooperation.unnamedTopic", locale: locale)
    }
    private func statText(_ stat: CoopFinanceProfit.Stat) -> String {
        guard let amount = stat.amount else { return "—" }
        return LocaleDisplay.money(amount, negative: stat.key == .adjustExecuted, locale: locale)
    }
    private func withdrawAccessibilityKey(_ state: CoopFinanceProfit.WithdrawState) -> String {
        switch state { case .positive: return "cooperation.finance.withdraw"; case .unknown: return "cooperation.finance.withdraw.a11y.unknown"; case .zero: return "cooperation.finance.withdraw.a11y.zero" }
    }
    private func load() async {
        let stamp = UUID(); generation = stamp; profit = nil; issue = nil; loadedSession = nil
        guard let session = reader.session else { return }
        do {
            let value = try await reader.read(.finance)
            let parsed = try CoopFinanceProfit(value)
            guard !Task.isCancelled, generation == stamp, reader.session == session else { return }
            profit = parsed; loadedSession = session
        } catch {
            guard !Task.isCancelled, generation == stamp, reader.session == session else { return }
            issue = CoopFinanceProfit.issue(for: error); loadedSession = session
        }
    }
}

struct CoopFinanceBadge: View {
    let settled: Bool
    let status: CoopFinanceProfit.TopicStatus
    var body: some View {
        let badge: CoopFinanceProfit.Badge = settled ? .success : status.badge
        let key = settled ? "cooperation.finance.settled" : "cooperation.finance.status." + status.rawValue
        let tone: CYStatusTone = badge == .success ? .success : badge == .warning ? .warning : .neutral
        let symbol = badge == .success ? "checkmark.circle" : badge == .warning ? "clock" : "minus.circle"
        CYStatusChip(LocalizedStringKey(key), tone: tone, systemImage: symbol)
            .accessibilityLabel(Text(LocalizedStringKey(key)))
    }
}

/// Owner-only "not yet received" breakdown, read with the wallet session; unknown amounts are labelled, not zeroed.
@MainActor struct CoopFinanceFundsStagesSection: View {
    let reader: WalletCommerceReader
    @Environment(\.locale) private var locale
    @State private var stages: WalletFundsStages?
    @State private var failed = false
    @State private var loadedScope: WalletCommerceScope?
    @State private var generation = 0
    /// The card only shows when it has a row (a loaded read with nothing pending draws nothing, like the MP stages).
    private var hasContent: Bool {
        if let stages, loadedScope == reader.scope {
            return stages.pendingSettlement.value > 0 || !stages.complaintPeriod.isEmpty || stages.disputed.value > 0 || !stages.amountsKnown
        }
        return failed || reader.scope != nil
    }
    var body: some View {
        // MP `cy-funds-stages` (`.funds`, 24rpx below): one card on the page ground, not a grouped-list section.
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            if let stages, loadedScope == reader.scope {
                if stages.pendingSettlement.value > 0 { LabeledContent("cooperation.finance.stages.pending", value: amount(stages.pendingSettlement, stages.currency)) }
                ForEach(Array(stages.complaintPeriod.enumerated()), id: \.offset) { _, item in
                    LabeledContent { Text(verbatim: amount(item.amount, stages.currency)).monospacedDigit() } label: { Text("wallet.complaintPeriod"); Text(verbatim: item.availableDate) }
                }
                if stages.disputed.value > 0 { LabeledContent("cooperation.finance.stages.disputed", value: amount(stages.disputed, stages.currency)) }
                if !stages.amountsKnown {
                    Text("cooperation.finance.stages.unknown")
                        .cyText(.meta)
                        .foregroundStyle(CYColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else if failed {
                Text("cooperation.finance.stages.failed")
                    .cyText(.body)
                    .foregroundStyle(CYColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                CYPillButton("cooperation.refresh", style: .secondary, fullWidth: false) { Task { await load() } }
                    .accessibilityLabel(Text("cooperation.refresh"))
                    .accessibilityIdentifier("cooperation.finance.stages.retry")
            } else if reader.scope != nil {
                CYSkeleton()
                    .padding(.vertical, CYSpacing.sm)
                    .accessibilityLabel(Text("cooperation.loading"))
            }
        }
        .modifier(FinanceMPCard(padding: FinanceMP.statPadding))
        .opacity(hasContent ? 1 : 0)
        .frame(height: hasContent ? nil : 0)
        .task(id: reader.scope) { await load() }
        .accessibilityIdentifier("cooperation.finance.stages")
    }
    private func amount(_ value: WalletAmount, _ currency: String?) -> String {
        value.text + " " + (currency ?? appLocalized("wallet.currencyUnknown", locale: locale))
    }
    private func load() async {
        generation += 1; let ticket = generation; let scope = reader.scope
        stages = nil; failed = false; loadedScope = nil
        guard scope != nil else { return }
        do {
            let result = try await reader.read { try await $0.stages(token: $1) }
            guard ticket == generation, reader.scope == scope, !Task.isCancelled else { return }
            stages = result; loadedScope = scope
        } catch { guard ticket == generation, reader.scope == scope, !Task.isCancelled else { return }; failed = true }
    }
}

/// vf 12-11: mini-program `scene-merchant-profit` / `cy-stat-card` metrics at 375 pt (rpx ÷ 2).
private enum FinanceMP {
    /// `.stat-grid` / `.funds` margin-bottom `--cy-space-3` (24rpx).
    static let cardGap: CGFloat = CYDS.Space.x3
    /// `.sc__card` padding `--cy-space-3-5` (28rpx).
    static let statPadding: CGFloat = 14
    /// `.sec-title` 28rpx above (after the 48rpx under `.withdraw-entry`), less the stack gap.
    static let sectionTop: CGFloat = 26
    /// `.fc-card` min-height `--cy-btn-h` (88rpx).
    static let rowMinHeight: CGFloat = 44
    /// `.mp` padding-bottom `--cy-space-5` (48rpx), less the scroll's own 24 pt.
    static let pageBottom: CGFloat = CYDS.Space.x6
}

/// MP `.sc__card` / `.fc-card`: `--cy-bg-card` (white on the merchant page), `--cy-radius-lg` (16 pt = `CYDS.Radius.card`), no border.
private struct FinanceMPCard: ViewModifier {
    let padding: CGFloat
    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(padding)
            .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
    }
}
