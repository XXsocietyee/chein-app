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
                Section {
                    NavigationLink { coopProfitDestination() } label: {
                        Label("merchant.ledger.coopShare", systemImage: "person.2.wave.2")
                    }
                    .accessibilityIdentifier("merchant.ledger.coopShare")
                }
            }
            if model.canReadFinance { filterChips }
            content
        }
        .scrollContentBackground(.hidden)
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

    private var filterChips: some View {
        Section {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: CYDS.Space.x2) {
                    ForEach(MerchantRedemptionFilter.allCases, id: \.rawValue) { option in
                        let selected = model.filter == option
                        Button {
                            model.select(option)
                        } label: {
                            Text(LocalizedStringKey(option.titleKey))
                                .cyText(.meta, weight: selected ? .semibold : .regular)
                                .foregroundStyle(selected ? CYDS.Tone.onAccent : CYDS.Tone.text)
                                .fixedSize(horizontal: true, vertical: false)
                                .padding(.horizontal, CYDS.Space.x3)
                                .padding(.vertical, CYDS.Space.x2)
                                .background(selected ? CYDS.Tone.accent : CYDS.Tone.card, in: Capsule())
                                .overlay(Capsule().strokeBorder(selected ? Color.clear : CYDS.Tone.hairline, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
                .padding(.vertical, 2)
            }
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
                Section { MerchantLedgerSummaryStrip(summary: strip) }
                    .listRowBackground(Color.clear)
            }
            if items.isEmpty {
                Section {
                    CYEmptyState(systemImage: "tray", "merchant.ledger.redemptions.empty", messageIdentifier: "merchant.business.empty")
                }
                .listRowBackground(Color.clear)
            }
            ForEach(dayGroups(items)) { group in
                Section {
                    ForEach(group.items) { item in
                        Group {
                            if item.isRefund { refundRow(item.record) } else { redemptionRow(item.record) }
                        }
                        .onAppear { if item.id == lastID { Task { await model.loadMore() } } }
                    }
                } header: {
                    Text(verbatim: group.label)
                }
            }
            if model.loadingMore {
                HStack(spacing: CYSpacing.sm) {
                    ProgressView()
                    Text("merchant.list.loadingMore").cyText(.meta).foregroundStyle(CYColor.textSecondary)
                }
                .frame(maxWidth: .infinity, minHeight: CYSpacing.minTouchTarget)
                .accessibilityElement(children: .combine)
                .listRowBackground(Color.clear)
            } else if !model.hasMore, !items.isEmpty {
                Text("merchant.list.end").cyText(.meta).foregroundStyle(CYColor.textTertiary)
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
@MainActor struct PP5LedgerRedemptionDetail: View {
    let row: MerchantBusinessRecord
    let access: MerchantBusinessAccess
    let reader: any MerchantBusinessReading
    let currentSnapshot: () -> MerchantBusinessSnapshot?

    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.s2_5) {
            MerchantLedgerRedemptionHero(hero: MerchantLedgerParity.redemptionHero(row.fields), redeemedAt: row.fields.mbText("occurredAt"))
            MerchantPersonalIncomeEntry(row: row, reader: reader, currentSnapshot: currentSnapshot)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("merchant.business.row.\(row.kind.rawValue).\(row.id)")
        if let progress = MerchantRedemptionProgress(record: row, access: access) {
            MerchantRedemptionProgressView(progress: progress)
        }
    }
}

/// ledger/batch-detail/index.wxml — hero, 批次对账单, 打款进度, used by both batch-detail hosts.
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
                VStack(alignment: .leading, spacing: CYSpacing.s2_5) {
                    MerchantLedgerBatchHero(hero: hero)
                    if let progress, progress.isPaid {
                        LabeledContent {
                            MerchantSettlementTimestampText(raw: progress.paidAt).cyText(.body).monospacedDigit()
                        } label: {
                            Text("merchant.business.field.paidAt").cyText(.body).foregroundStyle(CYColor.textSecondary)
                        }
                    }
                }
                if let progress, progress.voucherForCopy != nil {
                    MerchantSettlementProgressView(progress: progress, reader: reader, currentSnapshot: currentSnapshot, parts: .voucher)
                }
            }
            Section {
                if lines.isEmpty {
                    Text("merchant.settlementOverview.statementEmpty", tableName: "MerchantSettlementOverview")
                        .cyText(.body).foregroundStyle(CYColor.textSecondary)
                }
                ForEach(lines) { line in
                    PP5LedgerStatementLine(fields: line.fields)
                }
                LabeledContent {
                    Text(verbatim: hero.amount ?? MerchantLedgerParity.yuan(0)).cyText(.numericBody).monospacedDigit()
                        .foregroundStyle(CYColor.textPrimary)
                } label: {
                    Text("merchant.settlementOverview.serverTotal", tableName: "MerchantSettlementOverview")
                        .cyText(.bodyMedium).foregroundStyle(CYColor.textPrimary)
                }
                .accessibilityIdentifier("merchant.settlementOverview.batchStatement")
            } header: {
                Text("merchant.settlementOverview.statement", tableName: "MerchantSettlementOverview")
            }
            if let progress, !progress.steps.isEmpty {
                Section {
                    MerchantSettlementProgressView(progress: progress, reader: reader, currentSnapshot: currentSnapshot, parts: .steps)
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
        HStack(alignment: .firstTextBaseline, spacing: CYSpacing.sm) {
            Text(LocalizedStringKey(entry.sourceKey)).cyText(.body).foregroundStyle(CYColor.textPrimary)
            Spacer(minLength: CYSpacing.sm)
            Text(verbatim: value.map { MerchantLedgerParity.yuan($0, signed: $0 > 0) } ?? MerchantLedgerParity.yuan(0))
                .cyText(.numericBody).monospacedDigit()
                .foregroundStyle(tone(value))
        }
        .frame(minHeight: CYSpacing.minTouchTarget)
        .accessibilityElement(children: .combine)
    }
    private func tone(_ value: Decimal?) -> Color {
        guard let value, value != 0 else { return CYColor.textTertiary }
        return value < 0 ? CYColor.dangerText : CYColor.successText
    }
}
