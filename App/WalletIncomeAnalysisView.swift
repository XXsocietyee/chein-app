import SwiftUI
import Charts
import Accessibility

/// Original income-table analysis: at most ten approved 20-row reads, not an atomic snapshot.
@MainActor struct WalletIncomeAnalysisView: View {
    let reader: WalletCommerceReader
    /// PC-D-6-5: the signed-out state names its next step (MP 登录). Nil (in-app, already signed in) keeps the text only.
    var onSignIn: (() -> Void)? = nil
    @StateObject private var model = WalletIncomeAnalysisReader()
    @Environment(\.scenePhase) private var phase
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.themeDomain) private var domain
    @State private var visible = false
    @State private var mode = WalletIncomeAnalysisPresentation.Mode.income
    @State private var selectedCurrency: String?
    @State private var measuredAt = Date()
    private func text(_ key: String) -> Text { Text(LocalizedStringKey("wallet.analysis." + key), tableName: "WalletIncomeAnalysis") }
    private func readText(_ key: String) -> Text { Text(LocalizedStringKey("wallet.analysis.read." + key), tableName: "WalletIncomeAnalysisRead") }
    var body: some View {
        WalletCardScroll {
            // PC-D-6-3: the page title is drawn once, by the bar (no in-content hero header).
            // pp8 (MP analysis wxml): the 收入 / 提现 `an-seg` sits under the title, above every state.
            // vf 12-11 (MP analysis.wxss .an-seg): two 64 rpx pills, 16 rpx apart — the selected one is the solid
            // primary (600), the other the secondary fill — not a system segmented control.
            if reader.isConfigured { modePicker }
            if !reader.isConfigured { text("unavailable") }
            else if reader.scope == nil || model.requiresLogin {
                // vf 12-11 (MP cy-empty kind="no-permission" size="lg"): the page state look, title 登录后查看 + cta 登录.
                ContentUnavailableView {
                    Label { text("login") } icon: { Image(systemName: "lock") }
                } actions: {
                    if let onSignIn {
                        CYStateActions {
                            Button(action: onSignIn) { Text("mp.common.signIn") }
                                .buttonStyle(.cy(.primary))
                                .accessibilityIdentifier("wallet.analysis.signIn")
                        }
                    }
                }
            }
            else if model.loading {
                CYSkeleton(variant: .merchantMetric, label: "wallet.loading")
                    .accessibilityIdentifier("wallet.analysis.loading")
            }
            else if model.unavailable { text("unavailable") }
            else if model.failed {
                // ds-consistency r3 run 68: the page-level failure is the page state look (run 63), not a headline row.
                ContentUnavailableView {
                    Label { text("failed") } icon: { Image(systemName: "exclamationmark.circle") }
                } actions: { CYStateActions {
                    // One white primary per page (std-refs §5): the failure retry is the secondary capsule.
                    Button { Task { await load() } } label: { text("retry") }
                        .buttonStyle(.cy(.secondary))
                } }
            } else if let slice = model.displayedResult(for: reader) {
                content(slice)
            } else {
                // mp-mine r3 (P42): the frame before the first read starts is the same skeleton as the read itself,
                // so the page never swaps a spinner for a skeleton.
                CYSkeleton(variant: .merchantMetric, label: "wallet.loading")
                    .accessibilityIdentifier("wallet.analysis.loading")
            }
        }
        // vf 12-11 (MP analysis.wxss .an): flat --cy-color-bg-page.
        .walletLiquidCanvas()
        // vf 12-11 (MP cy-page-title 分析): the large left page title, not a small bar title.
        .cyLargePageTitle("wallet.analysis.title")
        .cyHideTabBar()
        .themeDomain(domain)
        .privacySensitive()
        .task(id: WalletIncomeAnalysisReadIdentity(reader)) { visible = true; await load() }
        .refreshable { await load() }
        .onDisappear { visible = false; model.cancel() }
        .disabled(phase != .active)
        .onChange(of: phase) { _, value in
            if value != .active { model.cancel() }
            else if visible { Task { await load() } }
        }
        .accessibilityIdentifier("wallet.analysis")
        .cyDomainScreen(.player)
    }
    /// `yyyy-MM` → the locale's short month (zh 「11月」, en 「Nov」), as the MP month label.
    private func monthLabel(_ id: String) -> String {
        let parts = id.split(separator: "-")
        guard parts.count == 2, let year = Int(parts[0]), let month = Int(parts[1]) else { return id }
        var components = DateComponents(); components.year = year; components.month = month; components.day = 15
        guard let date = Calendar(identifier: .gregorian).date(from: components) else { return id }
        return date.formatted(Date.FormatStyle(locale: locale).month(.abbreviated))
    }
    @ViewBuilder private func content(_ slice: WalletIncomeAnalysisSlice) -> some View {
        let currencies = WalletIncomeAnalysisPresentation.currencies(slice.rows)
        let currency = selectedCurrency.flatMap { currencies.contains($0) ? $0 : nil } ?? currencies.first
        let summary = WalletIncomeAnalysisPresentation(rows: slice.rows, mode: mode, currency: currency, now: measuredAt)
        // Read notes, currency and unknown-row count; the mode switch is drawn above the page states (pp8).
        if slice.isPartial || slice.stop == .budget || currencies.count > 1 || summary.unknownCount > 0 {
        CYGroupedCard {
            if slice.isPartial {
                CYSectionFailure {
                    readText("partial")
                } actions: {
                    Button { Task { await load() } } label: { text("retry") }
                        .accessibilityIdentifier("wallet.analysis.partial.retry")
                }
            } else if slice.stop == .budget {
                readText("budget").font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            if currencies.count > 1 {
                Picker(selection: Binding(get: { currency ?? "" }, set: { selectedCurrency = $0 })) {
                    ForEach(currencies, id: \.self) { Text(verbatim: $0).tag($0) }
                } label: { text("currency") }
            }
            if summary.unknownCount > 0 {
                LabeledContent { Text(verbatim: String(summary.unknownCount)) } label: { text("unknown") }
            }
        }
        }
        if model.pageModel.phase == .unknown {
            // A partial read has no trustworthy total. Empty is a real zero on the month card below, not this dash.
            Text(verbatim: model.pageModel.moneyText)
                .font(.headline).monospacedDigit()
                .accessibilityIdentifier("wallet.analysis.page")
        }
        // MP analysis always draws the six-month card after a successful read. An empty ledger is a real zero
        // sum (¥0 / 0.00), not 「还没有收支记录」 and not an unknown amount. No row means no currency, so the
        // card uses CNY, the only unit money.wxs draws on this page.
        let drawnCurrency = currency ?? ((slice.rows.isEmpty && !slice.isPartial) ? "CNY" : nil)
        if slice.rows.isEmpty, slice.isPartial {
            readText("noVerifiedRecords")
        } else if let drawnCurrency {
            // vf 12-11 (MP .an-card): no heading above the card; the card is --cy-color-bg-surface, radius-xl,
            // 48 rpx × 32 rpx padding: key (label, tertiary), the 64 rpx amount, then the six bars 64 rpx below.
            VStack(alignment: .leading, spacing: 0) {
                if let current = summary.months.last {
                    VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                        // MP an-card__k: 「{月}收入」 / 「{月}提现」 (was the raw yyyy-MM id).
                        Group {
                            if mode == .income { Text("mp.analysis.monthIncome \(monthLabel(current.id))") }
                            else { Text("mp.analysis.monthWithdraw \(monthLabel(current.id))") }
                        }
                        .cyText(.label).foregroundStyle(CYColor.textTertiary)
                        if summary.unknownCount > 0, current.count == 0 {
                            monthAmount(current, summary: summary, currency: drawnCurrency)
                                .cyText(.dataXL)
                                .fixedSize(horizontal: false, vertical: true)
                        } else {
                            // Headline amount rolls when the month figure changes (reload, currency switch).
                            Text(verbatim: WalletIncomeAnalysisPresentation.text(current.amount, currency: drawnCurrency, locale: locale))
                                .cyText(.dataXL).contentTransition(.numericText())
                        }
                        if summary.unknownCount > 0 { text("knownSubtotal").cyText(.label).foregroundStyle(CYColor.textTertiary) }
                    }
                }
                if !dynamicTypeSize.isAccessibilitySize {
                    // R7-PC-D6-2: VoiceOver reads the month values from the chart itself (Audio Graph + data table).
                    // vf 12-11: the MP card has no month-row disclosure under the bars; it is gone.
                    monthChart(summary)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(text("months"))
                        .accessibilityChartDescriptor(WalletIncomeMonthChartDescriptor(
                            months: summary.months.map { (label: $0.id, value: NSDecimalNumber(decimal: $0.amount).doubleValue,
                                                          spoken: WalletIncomeAnalysisPresentation.text($0.amount, currency: drawnCurrency, locale: locale)) },
                            title: String(localized: LocalizedStringResource("wallet.analysis.months", table: "WalletIncomeAnalysis", locale: locale))))
                        .padding(.top, CYDS.Space.x8)
                } else { monthRows(summary, currency: drawnCurrency) }
            }
            .modifier(WalletAnalysisVFCard())
            if mode == .income {
                // vf 12-11 (MP .an-card + .an-sec): 收入来源 is the card's own title (card-title 700), then one
                // .an-src per source — body label, 600 tabular amount, a 12 rpx pill track with the success fill.
                VStack(alignment: .leading, spacing: 0) {
                    text("sources")
                        .cyText(.cardTitle, weight: .bold)
                        .foregroundStyle(CYColor.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                        .padding(.bottom, CYDS.Space.x2)
                    ForEach(summary.sources) { source in
                        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                            LabeledContent { Text(verbatim: WalletIncomeAnalysisPresentation.text(source.amount, currency: drawnCurrency, locale: locale)).cyText(.body, weight: .semibold, monospacedDigit: true) } label: { text("source." + source.id).cyText(.body) }
                                .foregroundStyle(CYColor.textPrimary)
                            Capsule()
                                .fill(CYColor.actionSecondary)
                                .frame(height: VFTP.rpx(12))
                                .overlay(alignment: .leading) {
                                    GeometryReader { proxy in
                                        Capsule()
                                            .fill(CYColor.successText)
                                            .frame(width: proxy.size.width * sourceFraction(source, summary: summary))
                                    }
                                }
                                .clipShape(Capsule())
                                .accessibilityHidden(true)
                        }
                        .padding(.vertical, CYDS.Space.x4)
                        .accessibilityElement(children: .combine)
                    }
                    if summary.sources.isEmpty {
                        // MP .an-none: centred label, tertiary, 64 rpx above / 16 rpx below.
                        text("noSources")
                            .cyText(.label).foregroundStyle(CYColor.textTertiary)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                            .padding(.top, CYDS.Space.x8)
                            .padding(.bottom, CYDS.Space.x2)
                    }
                }
                .modifier(WalletAnalysisVFCard())
            }
        } else { text("currencyUnknown") }
    }
    @ViewBuilder private func monthAmount(_ month: WalletIncomeAnalysisPresentation.Month,
                                          summary: WalletIncomeAnalysisPresentation, currency: String) -> some View {
        if summary.unknownCount > 0, month.count == 0 { text("unverified") }
        else { Text(verbatim: WalletIncomeAnalysisPresentation.text(month.amount, currency: currency, locale: locale)) }
    }
    private func monthRows(_ summary: WalletIncomeAnalysisPresentation, currency: String) -> some View {
        ForEach(summary.months) { month in
            VStack(alignment: .leading, spacing: 2) {
                LabeledContent { monthAmount(month, summary: summary, currency: currency).monospacedDigit() }
                    label: { Text(verbatim: month.id) }
                if summary.unknownCount > 0, month.count > 0 { text("knownSubtotal").font(.footnote).foregroundStyle(.secondary) }
            }.fixedSize(horizontal: false, vertical: true).accessibilityElement(children: .combine)
        }
    }
    private func monthChart(_ summary: WalletIncomeAnalysisPresentation) -> some View {
        // Swift Charts bar chart (system); unverified months plot as zero, the current month is tinted.
        // vf 12-11 (MP .an-bars): 52 rpx bars (radius-sm) on a 240 rpx track, 24 rpx apart; the current month is
        // --cy-color-text-primary, the others the secondary action fill; month labels caption tertiary (current 600 primary).
        let currentID = summary.months.last?.id
        return Chart(summary.months) { month in
            BarMark(x: .value(month.id, month.id),
                    y: .value(month.id, (summary.unknownCount == 0 || month.count > 0) ? summary.fraction(month.amount) : 0),
                    width: .fixed(VFTP.rpx(52)))
                .cornerRadius(VFTP.rpx(16))
                .foregroundStyle(month.id == currentID ? CYColor.textPrimary : CYColor.actionSecondary)
        }
        .chartYAxis(.hidden)
        .chartXAxis {
            AxisMarks { value in
                AxisValueLabel {
                    let id = value.as(String.self) ?? ""
                    Text(verbatim: monthLabel(id))
                        .cyText(.caption, weight: id == currentID ? .semibold : nil)
                        .foregroundStyle(id == currentID ? CYColor.textPrimary : CYColor.textTertiary)
                }
            }
        }
        .frame(height: VFTP.rpx(240))
    }
    private func sourceFraction(_ source: WalletIncomeAnalysisPresentation.Source,
                                summary: WalletIncomeAnalysisPresentation) -> Double {
        guard let maximum = summary.sources.map(\.amount).max(), maximum > 0 else { return 0 }
        let fraction = NSDecimalNumber(decimal: source.amount / maximum).doubleValue
        return fraction.isFinite ? min(1, max(0, fraction)) : 0
    }
    private var modePicker: some View {
        HStack(spacing: CYDS.Space.x2) {
            modePill(text("income"), value: .income)
            modePill(text("withdrawal"), value: .withdrawal)
        }
        .padding(.bottom, CYDS.Space.x2)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(text("mode"))
    }
    /// MP `.an-seg__b` (`.on`): 64 rpx pill, 48 rpx sides, label size; on = primary fill 600, off = secondary fill.
    private func modePill(_ title: Text, value: WalletIncomeAnalysisPresentation.Mode) -> some View {
        let on = mode == value
        return Button { mode = value } label: {
            title
                .cyText(.label, weight: on ? .semibold : .regular)
                .foregroundStyle(on ? CYColor.actionPrimaryFg : CYColor.textSecondary)
                .padding(.horizontal, CYDS.Space.x6)
                .frame(minHeight: VFTP.rpx(64))
                .background(on ? CYColor.actionPrimaryBg : CYColor.actionSecondary, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.cyPressable)
        .accessibilityAddTraits(on ? [.isSelected] : [])
    }
    private func load() async {
        guard visible, phase == .active, !Task.isCancelled else { return }
        measuredAt = Date()
        await model.load(reader)
    }
}


/// R7-PC-D6-2: month income as an accessible chart (categorical x = month, y = amount).
private struct WalletIncomeMonthChartDescriptor: AXChartDescriptorRepresentable {
    let months: [(label: String, value: Double, spoken: String)]
    let title: String
    func makeChartDescriptor() -> AXChartDescriptor {
        let x = AXCategoricalDataAxisDescriptor(title: title, categoryOrder: months.map { $0.label })
        let maxValue = max(months.map { $0.value }.max() ?? 0, 1)
        let spokenByValue = Dictionary(months.map { ($0.value, $0.spoken) }, uniquingKeysWith: { first, _ in first })
        let y = AXNumericDataAxisDescriptor(title: title, range: 0...maxValue, gridlinePositions: []) { value in
            spokenByValue[value] ?? String(format: "%.2f", value)
        }
        let series = AXDataSeriesDescriptor(name: title, isContinuous: false,
                                            dataPoints: months.map { AXDataPoint(x: $0.label, y: $0.value) })
        return AXChartDescriptor(title: title, summary: nil, xAxis: x, yAxis: y, additionalAxes: [], series: [series])
    }
}

/// vf 12-11 (MP analysis.wxss .an-card): --cy-color-bg-surface, --cy-radius-xl (40 rpx), padding space-5 × space-4.
private struct WalletAnalysisVFCard: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(.vertical, CYDS.Space.x6)
            .padding(.horizontal, CYDS.Space.x4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CYColor.bgSurface, in: RoundedRectangle(cornerRadius: VFTP.rpx(40), style: .continuous))
    }
}
