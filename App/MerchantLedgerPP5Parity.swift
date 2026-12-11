import SwiftUI

// pp5 page-structure parity for the three ledger pages, drawn with the existing merchant (light) components.
// - pages/merchant/ledger/index (view=redemptions): 合作分润 entry (finance) → 全部/待处理/已处理/不结现金 chips (finance)
//   → skeleton / load-failed / no-permission → 本月核销 · 待结算 · 已入账 strip → day groups ("MM 月 DD 日") holding redemption
//   and merged refund rows → 还没有记录 → 正在加载更多… / 已经到底了. Reuses MerchantLedgerRedemptionsModel (same reads).
// - pages/merchant/ledger/order-detail: one hero card (title · 我的收入, amount, state, 核销门店, 计提规则, 核销时间, 退款状态,
//   结算去向) then the 结算进度 timeline (CHAPTER_OFFER only). No raw field rows.
// - pages/merchant/ledger/batch-detail: hero (period 批次净额, amount, payment + invoice chips, 打款日期, 打款凭证 · 复制)
//   → 批次对账单 (earning + adjustment lines, empty line, 批次净额 total) → 打款进度 (platform-pays-merchant only).
// Nothing here writes; every read is an existing reader call.

/// Store-wide 核销与退款 ledger hosted by `MerchantBusinessPage` for `.redemptions`.
@MainActor struct PP5LedgerRedemptionsPage: View {
    let reader: any MerchantBusinessReading
    let journal: any MerchantBusinessIntentStore
    @StateObject private var model: MerchantLedgerRedemptionsModel
    @Environment(\.merchantCoopProfitDestination) private var coopProfitDestination
    @Environment(\.locale) private var locale

    init(reader: any MerchantBusinessReading, journal: any MerchantBusinessIntentStore) {
        self.reader = reader
        self.journal = journal
        _model = StateObject(wrappedValue: MerchantLedgerRedemptionsModel(reader: reader))
    }

    private var signedOut: Bool { reader.isConfigured && !reader.isOfflineExample && reader.scope == nil }

    var body: some View {
        Group {
            if signedOut || model.phase == .failed("auth.expired") {
                MerchantSignInState(title: "merchant.gate.signIn", identifier: "merchant.ledger.redemptions.signIn")
            } else if model.phase == .failed(MerchantBusinessFailure.denied.key) {
                // ledger/index.wxml:11 当前身份不能查看这份商家账本 replaces the whole page.
                MerchantDeniedState(title: "merchant.gate.ledger.denied", identifier: "merchant.ledger.redemptions.denied")
            } else {
                list
            }
        }
        .task(id: reader.scope) {
            guard !signedOut else { return }
            await model.reload()
        }
    }

    private var list: some View {
        List {
            if reader.isOfflineExample {
                Text("merchant.business.synthetic").cyText(.meta).foregroundStyle(CYColor.textSecondary)
            }
            if model.canReadFinance, let coopProfitDestination {
                // ledger/index.wxml:17-18 合作分润 (finance only).
                // vf 12-11 (.ledger-action): a white 88 rpx row, 28 rpx bold title, trailing arrow, no leading icon.
                Section {
                    NavigationLink { coopProfitDestination() } label: {
                        Text("merchant.ledger.coopShare")
                            .cyText(.bodyCompact, weight: .bold)
                            .foregroundStyle(MerchantMP.Palette.text)
                            .frame(maxWidth: .infinity, minHeight: MerchantMP.Metric.buttonHeight, alignment: .leading)
                    }
                    .accessibilityIdentifier("merchant.ledger.coopShare")
                    .merchantMPListRow()
                }
            }
            if model.canReadFinance { filterChips }
            content
        }
        // vf 12-11 (ledger/index.wxss .ledger): flat --cy-color-bg-page canvas behind the cards.
        .merchantMPPage()
        .refreshable { await model.reload() }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { Task { await model.reload() } } label: {
                    Label("merchant.business.refresh", systemImage: "arrow.clockwise")
                }
                .disabled(model.phase == .loading)
                .accessibilityIdentifier("merchant.business.refresh")
            }
        }
    }

    /// vf 12-11 (ledger/index.wxml:23 `cy-tabs variant="chip" shared-slab`): one 88 rpx pill on
    /// --cy-bg-card-2, four equal items, the selected one a solid --cy-color-action-primary-bg slab.
    private var filterChips: some View {
        Section {
            HStack(spacing: 0) {
                ForEach(MerchantRedemptionFilter.allCases, id: \.rawValue) { option in
                    let selected = model.filter == option
                    Button {
                        model.select(option)
                    } label: {
                        Text(LocalizedStringKey(option.titleKey))
                            .cyText(.meta, weight: selected ? .medium : .regular)
                            .foregroundStyle(selected ? MerchantMP.Palette.onPrimary : MerchantMP.Palette.text)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, MerchantMP.rpx(8))
                            .frame(maxWidth: .infinity, minHeight: MerchantMP.rpx(76))
                            .background(selected ? MerchantMP.Palette.primary : Color.clear, in: Capsule())
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            .padding(MerchantMP.rpx(6))
            .frame(minHeight: MerchantMP.rpx(88))
            .background(MerchantMP.Palette.subtle, in: Capsule())
            .accessibilityIdentifier("merchant.business.redemptions.filter")
        }
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets())
    }

    @ViewBuilder private var content: some View {
        switch model.phase {
        case .idle, .loading:
            Section { CYSkeleton(variant: .row).accessibilityIdentifier("merchant.ledger.redemptions.loading") }
                .listRowBackground(Color.clear)
        case .failed(let key):
            Section {
                MerchantLoadFailedState(title: "merchant.ledger.redemptions.loadFailed",
                                        message: Bundle.main.localizedString(forKey: key, value: nil, table: nil),
                                        identifier: "merchant.ledger.redemptions.failed") { Task { await model.reload() } }
            }
            .listRowBackground(Color.clear)
        case .loaded:
            let items = model.items
            let lastID = items.last?.id
            if let strip = MerchantLedgerParity.summary(model.summary, canReadFinance: model.canReadFinance) {
                // vf 12-11 (.fin-summary): the strip draws its own white card edge to edge with the group cards.
                Section { MerchantLedgerSummaryStrip(summary: strip) }
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
            }
            if items.isEmpty {
                Section {
                    CYEmptyState(systemImage: "tray", "merchant.ledger.redemptions.empty", messageIdentifier: "merchant.business.empty")
                }
                .listRowBackground(Color.clear)
            }
            // vf 12-11 (.fin-group / .fin-card): a 24 rpx secondary day label over ONE white card per day;
            // rows 40 rpx apart inside 32 rpx padding, no dividers (merchant-finance.wxss).
            ForEach(dayGroups(items)) { group in
                Section {
                    ForEach(group.items) { item in
                        Group {
                            if item.isRefund { refundRow(item.record) } else { redemptionRow(item.record) }
                        }
                        .onAppear { if item.id == lastID { Task { await model.loadMore() } } }
                        .listRowInsets(EdgeInsets(top: MerchantMP.rpx(20), leading: MerchantMP.Metric.cardPad,
                                                  bottom: MerchantMP.rpx(20), trailing: MerchantMP.Metric.cardPad))
                        .listRowSeparator(.hidden)
                        .merchantMPListRow()
                    }
                } header: {
                    Text(verbatim: group.label)
                        .cyText(.meta)
                        .foregroundStyle(MerchantMP.Palette.text2)
                        .textCase(nil)
                }
            }
            if model.loadingMore {
                HStack(spacing: CYSpacing.sm) {
                    ProgressView()
                    Text("merchant.list.loadingMore").cyText(.caption).foregroundStyle(MerchantMP.Palette.text2)
                }
                .frame(maxWidth: .infinity, minHeight: CYSpacing.minTouchTarget)
                .accessibilityElement(children: .combine)
                .listRowBackground(Color.clear)
            } else if !model.hasMore, !items.isEmpty {
                Text("merchant.list.end").cyText(.caption).foregroundStyle(MerchantMP.Palette.text2)
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
                    .accessibilityIdentifier("merchant.ledger.redemptions.end")
            }
        }
    }

    /// Source groupByDay/dayLabel: rows are already newest first, so one pass groups consecutive days.
    private func dayGroups(_ items: [MerchantLedgerItem]) -> [PP5LedgerDayGroup] {
        var groups: [PP5LedgerDayGroup] = []
        for item in items {
            let key = String(item.sortKey.prefix(10))
            if let last = groups.last, last.id == key {
                groups[groups.count - 1].items.append(item)
            } else {
                groups.append(PP5LedgerDayGroup(id: key, label: dayLabel(key), items: [item]))
            }
        }
        return groups
    }

    private func dayLabel(_ key: String) -> String {
        if let parts = MerchantLedgerParity.dayParts(key), let month = Int(parts.month), let day = Int(parts.day),
           let text = LocaleDisplay.monthDay(month: month, day: day, locale: locale) {
            return text
        }
        return appLocalized("merchant.ledger.redemptions.undated", locale: locale)
    }

    @ViewBuilder private func redemptionRow(_ row: MerchantBusinessRecord) -> some View {
        let label = MerchantLedgerRowLabel(line: MerchantLedgerParity.redemption(row.fields, canReadFinance: model.canReadFinance),
                                           identifier: "merchantOps.ledger.row.\(row.id)")
        if let destination = row.destination {
            NavigationLink {
                MerchantBusinessPage(reader: reader, journal: journal, query: destination)
            } label: { label }
            .accessibilityIdentifier("merchant.business.row.redemption.\(row.id)")
        } else {
            label
        }
    }

    /// UI-06: refund rows open the aftercare detail; 人工退款工单 rows open the read-only case view.
    @ViewBuilder private func refundRow(_ row: MerchantBusinessRecord) -> some View {
        if let line = MerchantAftercareParity.ListRow(row) {
            if row.isManualCase {
                let reader = self.reader
                NavigationLink {
                    MerchantManualCaseDetailView(row: line, loadDetail: { try await reader.manualCaseDetail(id: Int(line.title.drop(while: { !$0.isNumber })) ?? 0) })
                } label: { MerchantAftercareRowLabel(row: line) }
                    .accessibilityIdentifier("merchant.ledger.refund.manualCase.\(row.id)")
            } else if let destination = row.destination {
                NavigationLink {
                    MerchantBusinessPage(reader: reader, journal: journal, query: destination)
                } label: { MerchantAftercareRowLabel(row: line) }
                    .accessibilityIdentifier("merchant.ledger.refund.\(row.id)")
            } else {
                MerchantAftercareRowLabel(row: line)
            }
        }
    }
}

private struct PP5LedgerDayGroup: Identifiable {
    let id: String
    let label: String
    var items: [MerchantLedgerItem]
}

/// ledger/order-detail/index.wxml:15-49 — card 1 (hero + record facts + 结算去向), card 2 (结算进度).
/// vf 12-11: hosted straight in the page list (no section heading), so each card is its own white section and the
/// 结算进度 group label sits above its card as in the MP (`.fin-group__title`, 24 rpx secondary).
@MainActor struct PP5LedgerRedemptionDetail: View {
    let row: MerchantBusinessRecord
    let access: MerchantBusinessAccess
    let reader: any MerchantBusinessReading
    let currentSnapshot: () -> MerchantBusinessSnapshot?

    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: MerchantMP.rpx(16)) {
                MerchantLedgerRedemptionHero(hero: MerchantLedgerParity.redemptionHero(row.fields), redeemedAt: row.fields.mbText("occurredAt"))
                MerchantPersonalIncomeEntry(row: row, reader: reader, currentSnapshot: currentSnapshot)
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("merchant.business.row.\(row.kind.rawValue).\(row.id)")
            .pp5LedgerCardRow()
        }
        if let progress = MerchantRedemptionProgress(record: row, access: access) {
            Section {
                PP5LedgerTimeline(steps: progress.steps.map { step in
                    PP5LedgerTimeline.Step(id: step.id, titleKey: "merchant.redemptionProgress.step." + step.id,
                                           stateKey: "merchant.settlementProgress.stepState." + step.state.rawValue,
                                           phase: step.state == .done ? PP5LedgerTimeline.Phase.done : (step.state == .current ? PP5LedgerTimeline.Phase.now : PP5LedgerTimeline.Phase.todo),
                                           timestamp: step.timestamp)
                }, identifierPrefix: "merchant.redemptionProgress.step.")
                .accessibilityIdentifier("merchant.redemptionProgress")
                .pp5LedgerCardRow()
            } header: {
                PP5LedgerGroupTitle(key: "merchant.redemptionProgress.title")
            }
        }
    }
}

/// vf 12-11 `.fin-group__title`: 24 rpx regular secondary label over a group card.
struct PP5LedgerGroupTitle: View {
    let key: LocalizedStringKey
    var tableName: String? = nil
    var body: some View {
        Text(key, tableName: tableName)
            .cyText(.meta)
            .foregroundStyle(MerchantMP.Palette.text2)
            .textCase(nil)
            .accessibilityAddTraits(.isHeader)
    }
}

extension View {
    /// vf 12-11 `.fin-card` / `.fin-hero`: a white list row with the 32 rpx card padding and no separator.
    func pp5LedgerCardRow() -> some View {
        listRowInsets(EdgeInsets(top: MerchantMP.Metric.cardPad, leading: MerchantMP.Metric.cardPad,
                                 bottom: MerchantMP.Metric.cardPad, trailing: MerchantMP.Metric.cardPad))
            .listRowSeparator(.hidden)
            .merchantMPListRow()
    }
}

/// vf 12-11 `.fin-tl` (merchant-finance.wxss): no connecting line; a 16 rpx dot per step (done = solid primary text,
/// now = white with a 3 rpx success ring, todo = white with a 3 rpx subtle ring), a 32 rpx 600 label (todo: placeholder
/// 500) and the real event time under it in 24 rpx secondary. Steps sit 40 rpx apart. The step state is spoken, not shown.
struct PP5LedgerTimeline: View {
    enum Phase { case done, now, todo }
    struct Step: Identifiable {
        let id: String
        let titleKey: String
        let stateKey: String
        let phase: Phase
        let timestamp: String?
    }
    let steps: [Step]
    let identifierPrefix: String

    var body: some View {
        VStack(alignment: .leading, spacing: MerchantMP.rpx(40)) {
            ForEach(steps) { step in
                HStack(alignment: .top, spacing: MerchantMP.rpx(20)) {
                    dot(step.phase)
                        .padding(.top, MerchantMP.rpx(10))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: MerchantMP.rpx(8)) {
                        Text(LocalizedStringKey(step.titleKey))
                            .cyText(.cardTitle, weight: step.phase == .todo ? .medium : .semibold)
                            .foregroundStyle(step.phase == .todo ? MerchantMP.Palette.placeholder : MerchantMP.Palette.text)
                        if let time = step.timestamp {
                            MerchantSettlementTimestampText(raw: time)
                                .cyText(.meta)
                                .monospacedDigit()
                                .foregroundStyle(MerchantMP.Palette.text2)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
                .accessibilityValue(Text(LocalizedStringKey(step.stateKey)))
                .accessibilityIdentifier(identifierPrefix + step.id)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func dot(_ phase: Phase) -> some View {
        let size = MerchantMP.rpx(16)
        let ring: Color = phase == .done ? MerchantMP.Palette.text : phase == .now ? MerchantMP.Palette.success : MerchantMP.Palette.border
        return Circle()
            .fill(phase == .done ? MerchantMP.Palette.text : MerchantMP.Palette.surface)
            .overlay(Circle().strokeBorder(ring, lineWidth: MerchantMP.rpx(3)))
            .frame(width: size, height: size)
    }
}

/// ledger/batch-detail/index.wxml — hero, 批次对账单, 打款进度, used by both batch-detail hosts.
/// vf 12-11: three white cards; 批次对账单 / 打款进度 are group labels above their cards; the statement is
/// `.fin-row`s (32 rpx 600) closed by the 批次净额 total (32 rpx 700, black key), no dividers.
@MainActor struct PP5LedgerBatchDetailSections: View {
    let document: MerchantBusinessDocument
    let access: MerchantBusinessAccess
    let reader: any MerchantBusinessReading
    let currentSnapshot: () -> MerchantBusinessSnapshot?

    private var batch: MerchantBusinessRecord? {
        document.sections.first(where: { $0.id == "batch" })?.rows.first(where: { $0.kind == .batch })
    }
    private var lines: [MerchantBusinessRecord] {
        ["earnings", "adjustments"].flatMap { id in document.sections.first(where: { $0.id == id })?.rows ?? [] }
    }

    var body: some View {
        if let batch {
            let hero = MerchantLedgerParity.batchHero(batch.fields)
            let progress = access.allows("merchant:finance:read") ? (try? MerchantSettlementProgress(record: batch)) : nil
            Section {
                VStack(alignment: .leading, spacing: 0) {
                    MerchantLedgerBatchHero(hero: hero)
                    if let progress, progress.isPaid {
                        HStack(alignment: .firstTextBaseline, spacing: MerchantMP.rpx(16)) {
                            Text("merchant.business.field.paidAt").foregroundStyle(MerchantMP.Palette.text2)
                            Spacer(minLength: MerchantMP.rpx(16))
                            MerchantSettlementTimestampText(raw: progress.paidAt).foregroundStyle(MerchantMP.Palette.text).monospacedDigit()
                        }
                        .cyText(.meta)
                        .padding(.top, MerchantMP.rpx(24))
                        .accessibilityElement(children: .combine)
                    }
                    if let progress, progress.voucherForCopy != nil {
                        MerchantSettlementProgressView(progress: progress, reader: reader, currentSnapshot: currentSnapshot, parts: .voucher)
                            .padding(.top, MerchantMP.rpx(24))
                    }
                }
                .pp5LedgerCardRow()
            }
            Section {
                VStack(alignment: .leading, spacing: MerchantMP.rpx(40)) {
                    if lines.isEmpty {
                        Text("merchant.settlementOverview.statementEmpty", tableName: "MerchantSettlementOverview")
                            .cyText(.cardTitle).foregroundStyle(MerchantMP.Palette.text)
                    }
                    ForEach(lines) { line in
                        PP5LedgerStatementLine(fields: line.fields)
                    }
                    HStack(alignment: .firstTextBaseline, spacing: MerchantMP.rpx(16)) {
                        Text("merchant.settlementOverview.serverTotal", tableName: "MerchantSettlementOverview")
                            .cyText(.cardTitle, weight: .bold).foregroundStyle(MerchantMP.Palette.text)
                        Spacer(minLength: MerchantMP.rpx(16))
                        Text(verbatim: hero.amount ?? MerchantLedgerParity.yuan(0)).cyText(.cardTitle, weight: .bold).monospacedDigit()
                            .foregroundStyle(MerchantMP.Palette.text)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("merchant.settlementOverview.batchStatement")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .pp5LedgerCardRow()
            } header: {
                PP5LedgerGroupTitle(key: "merchant.settlementOverview.statement", tableName: "MerchantSettlementOverview")
            }
            if let progress, !progress.steps.isEmpty {
                Section {
                    MerchantSettlementProgressView(progress: progress, reader: reader, currentSnapshot: currentSnapshot, parts: .steps)
                        .pp5LedgerCardRow()
                } header: {
                    PP5LedgerGroupTitle(key: "merchant.settlementProgress.title")
                }
            }
        }
    }
}

/// batch-detail formatEntry: 冲正 / 扣划 / 核销计酬 / 合作分润 / 活动分润 / 调整项 and the signed amount.
private struct PP5LedgerStatementLine: View {
    let fields: MerchantBusinessObject
    var body: some View {
        let entry = MerchantSettlementEntryPresentation(fields: fields)
        let value = MerchantLedgerParity.money(fields["signedAmount"])
        // vf 12-11 `.fin-row`: 32 rpx 600 source left, 32 rpx 600 signed amount right (+ success, − danger, 0 placeholder).
        HStack(alignment: .firstTextBaseline, spacing: MerchantMP.rpx(20)) {
            Text(LocalizedStringKey(entry.sourceKey)).cyText(.cardTitle).foregroundStyle(MerchantMP.Palette.text)
            Spacer(minLength: MerchantMP.rpx(16))
            Text(verbatim: value.map { MerchantLedgerParity.yuan($0, signed: $0 > 0) } ?? MerchantLedgerParity.yuan(0))
                .cyText(.cardTitle).monospacedDigit()
                .foregroundStyle(tone(value))
        }
        .accessibilityElement(children: .combine)
    }
    private func tone(_ value: Decimal?) -> Color {
        guard let value, value != 0 else { return MerchantMP.Palette.placeholder }
        return value < 0 ? MerchantMP.Palette.danger : MerchantMP.Palette.success
    }
}
