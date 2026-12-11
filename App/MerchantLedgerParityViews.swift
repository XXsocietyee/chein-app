import SwiftUI

/// Source pages/merchant/ledger/index.wxml `.fin-row`: leading status dot, title, "who · HH:mm" + state chip, right-aligned amount.
struct MerchantLedgerRowLabel: View {
    let line: MerchantLedgerParity.Line
    let identifier: String
    @Environment(\.cyPalette) private var palette
    private func copy(_ text: String?, _ key: String?) -> String? { text ?? key.map { MerchantOpsCopy.text($0) } }
    /// Redemption directory rows only. Batch rows share the identifier prefix but always use the public-transfer subtitle.
    private var usesKit: Bool {
        identifier.hasPrefix("merchantOps.ledger.row.") && line.subtitleKey != "merchantOps.ledger.batch.publicTransfer"
    }
    var body: some View {
        row
            .padding(.vertical, usesKit ? 0 : CYSpacing.xs)
            .frame(minHeight: CYSpacing.minTouchTarget)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier(identifier)
    }
    @ViewBuilder private var row: some View {
        if usesKit { kitRow } else { legacyRow }
    }
    /// Settlement entries / public-transfer batches (ledger/index.wxml:120-150 `.fin-row`): vf 12-11 — a 14 rpx status dot,
    /// 32 rpx 600 title, a 24 rpx secondary line with the status badge, and the 32 rpx 600 amount on the right.
    private var legacyRow: some View {
        HStack(alignment: .center, spacing: MerchantMP.rpx(20)) {
            Circle().fill(dotColor).frame(width: MerchantMP.rpx(14), height: MerchantMP.rpx(14)).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: MerchantMP.rpx(8)) {
                if let title = copy(line.title, line.titleKey) {
                    Text(verbatim: title).cyText(.cardTitle).foregroundStyle(MerchantMP.Palette.text)
                }
                HStack(spacing: MerchantMP.rpx(8)) {
                    let detail = [copy(line.subtitle, line.subtitleKey), line.timeText].compactMap { $0 }.joined(separator: " · ")
                    if !detail.isEmpty { Text(verbatim: detail) }
                    switch line.state {
                    case .key(let key): CYStatusChip(verbatim: MerchantOpsCopy.text(key), tone: chipTone)
                    case .server(let text): CYStatusChip(verbatim: text, tone: chipTone)
                    }
                    if let extra = line.extraKey { Text(verbatim: MerchantOpsCopy.text(extra)) }
                }
                .cyText(.meta)
                .foregroundStyle(MerchantMP.Palette.text2)
            }
            Spacer(minLength: MerchantMP.rpx(16))
            if let amount = copy(line.amount, line.amountKey) {
                Text(verbatim: amount).cyText(.cardTitle).monospacedDigit().foregroundStyle(kitAmountColor)
            }
        }
    }
    /// `.fin-row__dot--{variant}`: warning / success / danger, neutral = placeholder.
    private var dotColor: Color {
        switch line.variant { case .warning: return MerchantMP.Palette.warning; case .success: return MerchantMP.Palette.success; case .danger: return MerchantMP.Palette.danger; case .neutral: return MerchantMP.Palette.placeholder }
    }
    /// vf 12-11 (ledger/index.wxml:41-52 `.fin-row`, merchant-finance.wxss): no status dot (M-27), a 32 rpx 600 title,
    /// one 24 rpx secondary line "name  time  [chip]" (8 rpx gaps), right column = 32 rpx 600 amount only.
    /// The day's white `.fin-card` is drawn by the host list section, not per row.
    private var kitRow: some View {
        HStack(alignment: .center, spacing: MerchantMP.rpx(20)) {
            VStack(alignment: .leading, spacing: MerchantMP.rpx(8)) {
                Text(verbatim: copy(line.title, line.titleKey) ?? "—").cyText(.cardTitle).foregroundStyle(MerchantMP.Palette.text)
                HStack(spacing: MerchantMP.rpx(8)) {
                    if let subtitle = copy(line.subtitle, line.subtitleKey) { Text(verbatim: subtitle) }
                    if let time = line.timeText { Text(verbatim: time) }
                    switch line.state {
                    case .key(let key): CYStatusChip(verbatim: MerchantOpsCopy.text(key), tone: chipTone)
                    case .server(let text): CYStatusChip(verbatim: text, tone: chipTone)
                    }
                    if let extra = line.extraKey { Text(verbatim: MerchantOpsCopy.text(extra)) }
                }
                .cyText(.meta)
                .foregroundStyle(MerchantMP.Palette.text2)
            }
            Spacer(minLength: MerchantMP.rpx(16))
            if let amount = copy(line.amount, line.amountKey) {
                Text(verbatim: amount).cyText(.cardTitle).monospacedDigit().foregroundStyle(kitAmountColor)
            }
        }
    }
    private var kitAmountColor: Color {
        switch line.tone { case .positive: return MerchantMP.Palette.success; case .negative: return MerchantMP.Palette.danger; case .muted: return MerchantMP.Palette.placeholder }
    }
    private var chipTone: CYStatusTone {
        switch line.variant { case .warning: return .warning; case .success: return .success; case .danger: return .danger; case .neutral: return .neutral }
    }
}

/// vf 12-11 (.fin-summary): the redemption ledger's summary is one white 32 rpx card with 32 rpx padding.
private struct MerchantLedgerKitCard: ViewModifier {
    let enabled: Bool
    func body(content: Content) -> some View {
        if enabled { content.merchantMPCard() } else { content.padding(.vertical, CYSpacing.xs) }
    }
}

/// Source ledger `.fin-summary`: three key/value cells (this month's redemptions, pending, arrived), server totals only.
struct MerchantLedgerSummaryStrip: View {
    let summary: MerchantLedgerParity.Summary
    /// Settlement overview keeps the previous strip. The redemption ledger uses the kit card.
    var usesKit = true
    @Environment(\.cyPalette) private var palette
    var body: some View {
        HStack(alignment: .top, spacing: usesKit ? MerchantMP.rpx(24) : CYSpacing.md) {
            cell("merchantOps.ledger.summary.count", shown(MerchantOpsCopy.text("merchantOps.ledger.summary.countValue %lld", summary.count)), usesKit ? MerchantMP.Palette.text : CYColor.textPrimary)
            if let pending = summary.pending { cell("merchantOps.ledger.summary.pending", shown(pending), usesKit ? MerchantMP.Palette.warning : CYColor.warningText) }
            if let arrived = summary.arrived { cell("merchantOps.ledger.summary.arrived", shown(arrived), usesKit ? MerchantMP.Palette.success : CYColor.successText) }
        }
        .modifier(MerchantLedgerKitCard(enabled: usesKit))
        .accessibilityElement(children: .combine).accessibilityIdentifier("merchantOps.ledger.summary")
    }
    private func shown(_ value: String) -> String {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return usesKit && trimmed.isEmpty ? "—" : value
    }
    /// vf 12-11 (.fin-summary__k / __v): 24 rpx secondary key, 8 rpx, 32 rpx 700 tabular value.
    @ViewBuilder private func cell(_ key: String, _ value: String, _ tone: Color) -> some View {
        if usesKit {
            VStack(alignment: .leading, spacing: MerchantMP.rpx(8)) {
                Text(verbatim: MerchantOpsCopy.text(key)).cyText(.meta).foregroundStyle(MerchantMP.Palette.text2)
                Text(verbatim: value).cyText(.cardTitle, weight: .bold).monospacedDigit().foregroundStyle(tone)
            }.frame(maxWidth: .infinity, alignment: .leading)
        } else {
            VStack(alignment: .leading, spacing: CYSpacing.xs) {
                Text(verbatim: MerchantOpsCopy.text(key)).cyText(.meta).foregroundStyle(CYColor.textTertiary)
                Text(verbatim: value).cyText(.numericBody).monospacedDigit().foregroundStyle(tone)
            }.frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// Source ledger/order-detail hero card. vf 12-11 (order-detail/index.wxml:15-33, merchant-finance.wxss `.fin-hero`):
/// 22 rpx secondary label, 80 rpx 700 amount, status badge, then 24 rpx key-value rows 24 rpx apart (no dividers).
struct MerchantLedgerRedemptionHero: View {
    let hero: MerchantLedgerParity.RedemptionHero
    /// order-detail/index.wxml:27 核销时间 sits inside the hero card, between 计提规则 and 退款状态.
    var redeemedAt: String? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            let title = hero.title ?? hero.titleKey.map { MerchantOpsCopy.text($0) } ?? ""
            Text(verbatim: hero.showsIncome ? MerchantOpsCopy.text("merchantOps.ledger.detail.income %@", title) : title)
                .cyText(.caption).foregroundStyle(MerchantMP.Palette.text2)
            if hero.showsIncome, let amount = hero.amount ?? hero.amountKey.map({ MerchantOpsCopy.text($0) }) {
                Text(verbatim: amount).cyText(.data2XL).monospacedDigit()
                    .foregroundStyle(hero.amount == nil ? MerchantMP.Palette.placeholder : MerchantMP.Palette.text)
                    .padding(.top, MerchantMP.rpx(8))
                    .padding(.bottom, MerchantMP.rpx(12))
            }
            if let state = stateText, !state.isEmpty {
                CYStatusChip(verbatim: state, tone: MerchantLedgerHeroTone.tone(hero.variant))
                    .padding(.bottom, MerchantMP.rpx(8))
            }
            MerchantLedgerKeyValue(key: MerchantOpsCopy.text("merchantOps.ledger.detail.store"),
                                   value: Text(verbatim: hero.store ?? MerchantOpsCopy.text("merchantOps.ledger.detail.storeMissing")))
            if let accrual = hero.accrual {
                MerchantLedgerKeyValue(key: MerchantOpsCopy.text("merchantOps.ledger.detail.accrual"), value: Text(verbatim: accrual))
            }
            if let redeemedAt {
                HStack(alignment: .firstTextBaseline, spacing: MerchantMP.rpx(16)) {
                    Text("merchant.ledger.detail.redeemedAt").foregroundStyle(MerchantMP.Palette.text2)
                    Spacer(minLength: MerchantMP.rpx(16))
                    MerchantSettlementTimestampText(raw: redeemedAt).foregroundStyle(MerchantMP.Palette.text).monospacedDigit()
                }
                .cyText(.meta)
                .padding(.top, MerchantMP.rpx(24))
            }
            if let refund = hero.refundKey {
                MerchantLedgerKeyValue(key: MerchantOpsCopy.text("merchantOps.ledger.detail.refund"), value: Text(verbatim: MerchantOpsCopy.text(refund)))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine).accessibilityIdentifier("merchantOps.ledger.redemptionHero")
    }
    private var stateText: String? {
        switch hero.state {
        case .key(let key): return MerchantOpsCopy.text(key)
        case .server(let text): return text
        }
    }
}

/// vf 12-11 `.fin-kv`: key (24 rpx secondary) left, value (24 rpx primary, tabular) right, 24 rpx above.
struct MerchantLedgerKeyValue: View {
    let key: String
    let value: Text
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: MerchantMP.rpx(16)) {
            Text(verbatim: key).foregroundStyle(MerchantMP.Palette.text2)
            Spacer(minLength: MerchantMP.rpx(16))
            value.foregroundStyle(MerchantMP.Palette.text).monospacedDigit().multilineTextAlignment(.trailing)
        }
        .cyText(.meta)
        .padding(.top, MerchantMP.rpx(24))
        .accessibilityElement(children: .combine)
    }
}

/// The MP `cy-badge type="status"` variants as CY status tones.
enum MerchantLedgerHeroTone {
    static func tone(_ variant: MerchantLedgerParity.Variant) -> CYStatusTone {
        switch variant { case .warning: return .warning; case .success: return .success; case .danger: return .danger; case .neutral: return .neutral }
    }
}

/// Source ledger/batch-detail hero card. vf 12-11 (batch-detail/index.wxml:4-15): "{period} 批次净额" 22 rpx secondary,
/// 80 rpx 700 amount, then the payment badge and the neutral invoice badge side by side.
struct MerchantLedgerBatchHero: View {
    let hero: MerchantLedgerParity.BatchHero
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: MerchantOpsCopy.text("merchantOps.ledger.batch.net %@", hero.period ?? "")).cyText(.caption).foregroundStyle(MerchantMP.Palette.text2)
            Text(verbatim: hero.amount ?? MerchantOpsCopy.text("merchantOps.ledger.amount.pending")).cyText(.data2XL).monospacedDigit()
                .foregroundStyle(hero.amount == nil ? MerchantMP.Palette.placeholder : MerchantMP.Palette.text)
                .padding(.top, MerchantMP.rpx(8))
                .padding(.bottom, MerchantMP.rpx(12))
            HStack(spacing: MerchantMP.rpx(8)) {
                CYStatusChip(verbatim: MerchantOpsCopy.text(hero.stateKey), tone: MerchantLedgerHeroTone.tone(hero.variant))
                CYStatusChip(verbatim: MerchantOpsCopy.text(hero.invoiceKey), tone: .neutral)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine).accessibilityIdentifier("merchantOps.ledger.batchHero")
    }
}

struct MerchantLedgerBatchStatementCard: View {
    let statement: MerchantLedgerParity.BatchStatementSummary
    /// MC7-08-3: the batch detail shows the stamps in the 打款进度 timeline instead.
    var showsTimestamps = true
    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.s1_5) {
            Text("merchant.settlementOverview.statement", tableName: "MerchantSettlementOverview")
                .cyText(.cardTitle)
                .foregroundStyle(CYColor.textPrimary)
            if let total = statement.totalText {
                LabeledContent {
                    Text(verbatim: total).cyText(.numericBody).monospacedDigit().foregroundStyle(CYColor.textPrimary)
                } label: {
                    Text("merchant.settlementOverview.serverTotal", tableName: "MerchantSettlementOverview")
                        .cyText(.body)
                        .foregroundStyle(CYColor.textSecondary)
                }
            } else if statement.emptyText != nil {
                Text("merchant.settlementOverview.statementEmpty", tableName: "MerchantSettlementOverview")
                    .cyText(.meta).foregroundStyle(CYColor.textSecondary)
            }
            ForEach(Array((showsTimestamps ? statement.stepTimestamps : []).enumerated()), id: \.offset) { _, stamp in
                Text(verbatim: stamp).cyText(.meta).monospacedDigit().foregroundStyle(CYColor.textSecondary)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("merchantOps.ledger.batchStatement")
    }
}

/// 对账单 card for one batch-detail response. It reports only the server
/// batch total and how many detail lines this response actually returned;
/// the detail contract has no complete-line total, and that gap is shown.
struct MerchantSettlementStatementCard: View {
    let statement: MerchantSettlementStatement
    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.s1_5) {
            Text("merchant.settlementOverview.statement", tableName: "MerchantSettlementOverview")
                .cyText(.cardTitle)
                .foregroundStyle(CYColor.textPrimary)
            LabeledContent {
                if let total = statement.serverTotalDisplay {
                    Text(verbatim: total).cyText(.numericBody).monospacedDigit().foregroundStyle(CYColor.textPrimary)
                } else {
                    Text("merchant.settlementOverview.totalUnknown", tableName: "MerchantSettlementOverview")
                        .cyText(.meta)
                        .foregroundStyle(CYColor.textSecondary)
                }
            } label: {
                Text("merchant.settlementOverview.serverTotal", tableName: "MerchantSettlementOverview")
                    .cyText(.body)
                    .foregroundStyle(CYColor.textSecondary)
            }
            if statement.returnedDetailCount == 0 {
                Text("merchant.settlementOverview.statementEmpty", tableName: "MerchantSettlementOverview")
                    .cyText(.meta).foregroundStyle(CYColor.textSecondary)
            }
            if !statement.hasCompleteDetailContract {
                Text("merchant.settlementOverview.detailIncomplete", tableName: "MerchantSettlementOverview")
                    .cyText(.meta).foregroundStyle(CYColor.textSecondary)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("merchant.settlementOverview.batchStatement")
    }
}

/// Owned batch detail reached from the settlement overview's batches section.
/// Reuses the existing `.batch` finance read and settlement progress view;
/// it performs no settlement, payment, refund or payout action.
@MainActor struct MerchantSettlementBatchDetailView: View {
    let reader: any MerchantBusinessReading
    let batchID: Int
    var onReturn: () -> Void = {}
    @State private var snapshot: MerchantBusinessSnapshot?
    @State private var failureKey: String?
    @State private var loading = false
    @State private var generation = 0
    @State private var visible = false
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        List {
            if loading {
                Section { CYSkeleton(variant: .detail) }.listRowBackground(Color.clear)
            }
            if let failureKey {
                Section {
                    VStack(alignment: .leading, spacing: CYSpacing.sm) {
                        Group {
                            if failureKey == MerchantFinanceDetailLoad.batchMissingRecord {
                                Text(verbatim: failureKey).cyText(.body)
                            } else {
                                Text(LocalizedStringKey(failureKey)).cyText(.body)
                            }
                        }.foregroundStyle(CYColor.textSecondary)
                        CYPillButton("action.retry", style: .secondary) { Task { await load() } }
                            .disabled(loading)
                            .accessibilityIdentifier("merchant.settlementOverview.batchDetail.retry")
                    }
                }
            }
            if let snapshot {
                let document = snapshot.document
                if let batch = document.sections.first(where: { $0.id == "batch" })?.rows.first {
                    Section("merchant.business.section.batch") {
                        VStack(alignment: .leading, spacing: CYSpacing.s2_5) {
                            Text(batch.title).cyText(.cardTitle).foregroundStyle(CYColor.textPrimary)
                            MerchantBusinessRecordFields(row: batch, access: snapshot.access, compact: false,
                                                         settlementReader: reader, settlementSnapshot: { self.snapshot })
                        }
                    }
                }
                if let statement = MerchantSettlementStatement(document: document) {
                    Section {
                        MerchantSettlementStatementCard(statement: statement)
                    }
                }
                detailSection(document, id: "earnings", title: "merchant.settlementOverview.earnings", access: snapshot.access)
                detailSection(document, id: "adjustments", title: "merchant.settlementOverview.adjustments", access: snapshot.access)
            }
        }
        .scrollContentBackground(.hidden)
        .cyDomainScreen(.merchant)
        .cyPageTitle("merchant.business.batch")
        .task { visible = true; await load() }
        .onAppear { visible = true }
        .onDisappear {
            visible = false; generation += 1; loading = false; snapshot = nil; failureKey = nil
            onReturn()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { generation += 1; loading = false; snapshot = nil; failureKey = nil }
            else if visible, snapshot == nil { Task { await load() } }
        }
        .onChange(of: reader.scope) { _, _ in generation += 1; snapshot = nil; Task { await load() } }
        .onChange(of: reader.authorizationGeneration) { _, _ in generation += 1; snapshot = nil; Task { await load() } }
        .cyDomainScreen(.merchant)
    }

    @ViewBuilder private func detailSection(_ document: MerchantBusinessDocument, id: String,
                                            title: String, access: MerchantBusinessAccess) -> some View {
        if let rows = document.sections.first(where: { $0.id == id })?.rows, !rows.isEmpty {
            Section {
                ForEach(rows) { row in
                    VStack(alignment: .leading, spacing: CYSpacing.s1_5) {
                        Text(row.title).cyText(.cardTitle).foregroundStyle(CYColor.textPrimary)
                        MerchantBusinessRecordFields(row: row, access: access, compact: false, settlementEntries: true)
                    }
                }
            } header: {
                Text(LocalizedStringKey(title), tableName: "MerchantSettlementOverview")
            }
        }
    }

    private func load() async {
        guard visible, scenePhase == .active, !loading, reader.isConfigured,
              let scope = reader.scope, let id = try? MerchantBatchID(batchID) else { return }
        loading = true; failureKey = nil
        generation += 1
        let ticket = generation, authorization = reader.authorizationGeneration
        defer { if generation == ticket { loading = false } }
        do {
            let result = try await reader.snapshot(.batch(id))
            guard visible, scenePhase == .active, generation == ticket, !Task.isCancelled,
                  reader.scope == scope, reader.authorizationGeneration == authorization,
                  result.access.allows("merchant:finance:read"),
                  MerchantSettlementStatement(document: result.document) != nil else { return }
            snapshot = result
        } catch {
            guard visible, scenePhase == .active, generation == ticket, !Task.isCancelled,
                  reader.scope == scope, reader.authorizationGeneration == authorization else { return }
            failureKey = MerchantBatchMissingRecord.failureKey(error, fallback: MerchantSettlementOverviewModel.failureKey)
        }
    }
}
