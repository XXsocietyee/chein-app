import SwiftUI

/// k60-states row 410: copy from the `ModSettlement` table (`modCreatorIncome.*`, en + zh-Hans).
func modCreatorIncomeText(_ key: String, locale: Locale) -> String {
    modSettlementText("modCreatorIncome." + key, locale: locale)
}

/// Amounts arrive in the currency's minor units (CNY / USD for income, any ISO code for settlements). The currency's
/// own fraction digits turn them into a localized amount (¥12.50, $12.50); never "CNY 1250 minor units".
func modCreatorIncomeAmount(_ minorUnits: Int64, currency: String, locale: Locale) -> String {
    let formatter = NumberFormatter()
    formatter.numberStyle = .currency
    formatter.locale = locale
    formatter.currencyCode = currency
    let major = Decimal(minorUnits) / pow(Decimal(10), formatter.maximumFractionDigits)
    return formatter.string(from: major as NSDecimalNumber) ?? (currency + " " + String(describing: major))
}

@MainActor struct ModCreatorIncomeListView: View {
    @State private var model: ModCreatorIncomeBrowser
    @State private var selection: ModCreatorIncomeSelection?
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var phase
    @EnvironmentObject private var session: AppSession
    @ScaledMetric(relativeTo: .largeTitle) private var heroArtHeight: CGFloat = 132
    init(reader: ModSettlementReader) { _model = State(initialValue: ModCreatorIncomeBrowser(reader: reader)) }
    private func text(_ key: String) -> String { modCreatorIncomeText(key, locale: locale) }
    private var payoutOpen: Bool { ReviewedAreaSwitch.payoutOpen(session: session) }
    private func shown(_ raw: String) -> String {
        raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "—" : raw
    }
    var body: some View {
        List {
            Section {
                CYHeroHeader(verbatim: text("title")) {
                    CYCoverArt(seed: "mod-creator-income", symbol: "chart.bar.doc.horizontal", showsDebugLabel: false, cornerRadius: CYRadius.lg)
                        .frame(height: heroArtHeight)
                        .frame(maxWidth: .infinity)
                        .accessibilityHidden(true)
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }
            ModCreatorIncomeBoundary()
            if !payoutOpen {
                Section {
                    Text(verbatim: text("off"))
                        .cyText(.label)
                }
            }
            if model.loading { CYSkeleton(label: "uiCloud24.income.loading") }
            if let issue = model.issue {
                Section {
                    CYEmptyState(
                        systemImage: "exclamationmark.triangle",
                        LocalizedStringKey(stringLiteral: modSettlementText(issue.localizationKey, locale: locale)),
                        detail: LocalizedStringKey(stringLiteral: text("failedDetail")),
                        actionTitle: LocalizedStringKey(stringLiteral: text("retry")),
                        actionStyle: .secondary,
                        kind: .failure
                    ) { if payoutOpen { Task { await model.refresh() } } }
                    .disabled(model.loading)
                }
            }
            if model.hasCurrentPage {
                Section {
                    if model.visibleFacts.isEmpty {
                        CYEmptyState(
                            systemImage: "tray",
                            LocalizedStringKey(stringLiteral: text("empty")),
                            kind: .orders
                        )
                    }
                    ForEach(model.visibleFacts) { fact in
                        Button { selection = model.select(fact) } label: {
                            incomeRow(fact)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("modCreatorIncome.order." + fact.orderKey)
                    }
                    if model.nextCursor != nil {
                        CYPillButton(verbatim: text("more"), style: .secondary) { if payoutOpen { Task { await model.more() } } }
                            .disabled(model.loading || model.loadingMore)
                            .listRowBackground(Color.clear)
                    }
                    if model.loadingMore { ProgressView { Text(verbatim: modSettlementText("modSettlement.loading", locale: locale)) } }
                    if let at = model.readAt {
                        LabeledContent(text("updated")) { Text(at, style: .time) }
                    }
                } header: {
                    Text(verbatim: text("listHeader"))
                        .accessibilityAddTraits(.isHeader)
                }
            }
        }
        .walletContentList()
        .cyGroupedSurface()
        .cyHeroScreen()
        .privacySensitive()
        .task { if payoutOpen { await model.refresh() } }
        .refreshable { if payoutOpen { await model.refresh() } }
        .toolbar { ToolbarItem(placement: .topBarTrailing) {
            Button { if payoutOpen { Task { await model.refresh() } } } label: {
                Image(systemName: "arrow.clockwise")
            }
            .accessibilityLabel(text("refresh"))
            .disabled(model.loading)
        } }
        .navigationDestination(item: $selection) { selected in
            ModCreatorIncomeDetailView(reader: model.reader, selection: selected).id(selected.id)
        }
        .onDisappear { model.invalidate() }
        .onChange(of: phase) { _, next in if next == .active { if payoutOpen { Task { await model.refresh() } } } else { model.invalidate() } }
        .onChange(of: selection?.id) { _, id in if id == nil, payoutOpen { Task { await model.refresh() } } }
        .cyDomainScreen(.topicEditor)
    }

    private func incomeRow(_ fact: ModCreatorIncomeFact) -> some View {
        VStack(alignment: .leading, spacing: CYSpacing.sm) {
            HStack(alignment: .center, spacing: CYSpacing.md) {
                CYCoverArt(seed: fact.orderKey, symbol: "doc.text", showsDebugLabel: false, cornerRadius: CYRadius.sm)
                    .frame(width: 44, height: 44)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: CYSpacing.xxs) {
                    Text(verbatim: shown(fact.modReleaseId))
                        .cyText(.cardTitle)
                        .foregroundStyle(CYColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(verbatim: shown(fact.orderKey))
                        .cyText(.meta)
                        .foregroundStyle(CYColor.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: CYSpacing.sm)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(CYColor.textTertiary)
                    .accessibilityHidden(true)
            }
            Text(verbatim: String(format: text("share"), modCreatorIncomeAmount(fact.creatorAmount, currency: fact.currency, locale: locale)))
                .cyText(.numericBody)
                .foregroundStyle(CYColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(verbatim: String(format: text("version"), String(fact.revision)))
                .cyText(.meta)
                .foregroundStyle(CYColor.textSecondary)
                .monospacedDigit()
                .fixedSize(horizontal: false, vertical: true)
            if fact.disputed {
                CYStatusChip(verbatim: text("disputed"), tone: .warning, systemImage: "exclamationmark.shield")
            }
        }
        .frame(maxWidth: .infinity, minHeight: CYSpacing.minTouchTarget, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

@MainActor private struct ModCreatorIncomeDetailView: View {
    @State private var model: ModCreatorIncomeDetailModel
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var phase
    @EnvironmentObject private var session: AppSession
    @ScaledMetric(relativeTo: .largeTitle) private var heroArtHeight: CGFloat = 132
    init(reader: ModSettlementReader, selection: ModCreatorIncomeSelection) {
        _model = State(initialValue: ModCreatorIncomeDetailModel(reader: reader, selection: selection))
    }
    private func text(_ key: String) -> String { modCreatorIncomeText(key, locale: locale) }
    private var payoutOpen: Bool { ReviewedAreaSwitch.payoutOpen(session: session) }
    var body: some View {
        List {
            Section {
                CYHeroHeader(verbatim: text("detailTitle")) {
                    CYCoverArt(seed: model.selection.orderKey, symbol: "doc.text.magnifyingglass", showsDebugLabel: false, cornerRadius: CYRadius.lg)
                        .frame(height: heroArtHeight)
                        .frame(maxWidth: .infinity)
                        .accessibilityHidden(true)
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }
            ModCreatorIncomeBoundary()
            if model.loading { CYSkeleton(label: "uiCloud24.incomeDetail.loading") }
            if !model.isCurrentScope {
                Text(verbatim: modSettlementText(ModSettlementIssue.stale.localizationKey, locale: locale))
                    .cyText(.body)
                    .foregroundStyle(CYColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                if let issue = model.issue {
                    Section {
                        CYEmptyState(
                            systemImage: "exclamationmark.triangle",
                            LocalizedStringKey(stringLiteral: modSettlementText(issue.localizationKey, locale: locale)),
                            detail: LocalizedStringKey(stringLiteral: text("detailFailed")),
                            kind: .failure
                        )
                    }
                }
                if let current = model.visibleCurrent {
                    Section {
                        ModCreatorIncomeFactView(fact: current)
                        if let at = model.readAt { LabeledContent(text("updated")) { Text(at, format: .dateTime) } }
                    } header: {
                        Text(verbatim: text("currentHeader"))
                            .accessibilityAddTraits(.isHeader)
                    }
                    Section {
                        Text(verbatim: String(format: text("version"), String(current.revision)))
                            .cyText(.meta)
                            .foregroundStyle(CYColor.textSecondary)
                            .monospacedDigit()
                            .fixedSize(horizontal: false, vertical: true)
                        if let issue = model.historyIssue {
                            CYEmptyState(
                                systemImage: "exclamationmark.triangle",
                                LocalizedStringKey(stringLiteral: modSettlementText(issue.localizationKey, locale: locale)),
                                detail: LocalizedStringKey(stringLiteral: text("historyFailed")),
                                actionTitle: LocalizedStringKey(stringLiteral: text("retry")),
                                actionStyle: .secondary,
                                kind: .failure
                            ) { if payoutOpen { Task { await model.retryHistory() } } }
                            .disabled(model.loading || model.loadingMore)
                        }
                        ForEach(model.revisions, id: \.revision) { fact in
                            DisclosureGroup(String(format: text("version"), String(fact.revision))) { ModCreatorIncomeFactView(fact: fact) }
                        }
                        if model.nextBeforeRevision != nil {
                            CYPillButton(verbatim: text("earlier"), style: .secondary) { if payoutOpen { Task { await model.moreHistory() } } }
                                .disabled(model.loading || model.loadingMore)
                                .listRowBackground(Color.clear)
                        }
                        if model.loadingMore { ProgressView { Text(verbatim: modSettlementText("modSettlement.loading", locale: locale)) } }
                        Text(verbatim: text("historyNote"))
                        .cyText(.meta)
                        .foregroundStyle(CYColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    } header: {
                        Text(verbatim: text("historyHeader"))
                            .accessibilityAddTraits(.isHeader)
                    }
                }
                CYPillButton(verbatim: text("refreshSale"), style: .primary) { if payoutOpen { Task { await model.refresh() } } }
                    .disabled(model.loading)
                    .listRowBackground(Color.clear)
            }
        }
        .walletContentList()
        .cyGroupedSurface()
        .cyHeroScreen()
        .privacySensitive()
        .task { if payoutOpen { await model.refresh() } }
        .refreshable { if payoutOpen { await model.refresh() } }
        .onDisappear { model.invalidate() }
        .onChange(of: phase) { _, next in if next == .active { if payoutOpen { Task { await model.refresh() } } } else { model.invalidate() } }
        .cyDomainScreen(.topicEditor)
    }
}

private struct ModCreatorIncomeBoundary: View {
    @Environment(\.locale) private var locale
    var body: some View {
        Section {
            boundary("boundary.share")
            boundary("boundary.refunds")
            boundary("boundary.settlement")
        }
    }
    private func boundary(_ key: String) -> some View {
        Text(verbatim: modCreatorIncomeText(key, locale: locale))
            .cyText(.meta)
            .foregroundStyle(CYColor.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}
private struct ModCreatorIncomeFactView: View {
    let fact: ModCreatorIncomeFact
    @Environment(\.locale) private var locale
    private func text(_ key: String) -> String { modCreatorIncomeText(key, locale: locale) }
    private func shown(_ raw: String) -> String {
        raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "—" : raw
    }
    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.md) {
            Text(verbatim: text("shareLabel"))
                .cyText(.meta)
                .foregroundStyle(CYColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Text(verbatim: modCreatorIncomeAmount(fact.creatorAmount, currency: fact.currency, locale: locale))
                .cyText(.dataXL)
                .foregroundStyle(CYColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            value(text("order"), fact.orderKey)
            value(text("release"), fact.modReleaseId)
            value(text("source"), fact.source == "MOD_PURCHASE" ? text("sourcePurchase") : fact.source)
            value(text("recordVersion"), String(fact.revision))
            value(text("refunded"), modCreatorIncomeAmount(fact.refundedAmount, currency: fact.currency, locale: locale))
            value(text("chargeback"), modCreatorIncomeAmount(fact.chargebackAmount, currency: fact.currency, locale: locale))
            Text(verbatim: text(fact.disputed ? "disputedLine" : "notDisputed"))
            .cyText(.body)
            .foregroundStyle(CYColor.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
            LabeledContent(text("paidAt")) { Text(fact.paidAt, format: .dateTime) }
        }
        .textSelection(.enabled)
    }
    private func value(_ title: String, _ content: String) -> some View {
        VStack(alignment: .leading, spacing: CYSpacing.xxs) {
            Text(verbatim: title)
                .cyText(.meta)
                .foregroundStyle(CYColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Text(verbatim: shown(content))
                .cyText(.body, monospacedDigit: true)
                .foregroundStyle(CYColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
