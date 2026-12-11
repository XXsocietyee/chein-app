import SwiftUI

/// Adapts the existing session reader; it never constructs another endpoint or transport.
@MainActor private final class CoopSettlementJourneyAdapter: CoopSettlementJourneyReading {
    private let reader: any CoopFlowReading
    private var observed: CoopFlowSession?
    private var stamp = UUID()
    private var active = true
    init(_ reader: any CoopFlowReading) { self.reader = reader; observed = reader.session }
    var scope: UUID? {
        guard active else { return nil }
        let session = reader.session
        if session != observed { observed = session; stamp = UUID() }
        return session == nil ? nil : stamp
    }
    func matches(_ reader: any CoopFlowReading) -> Bool { active && ObjectIdentifier(self.reader) == ObjectIdentifier(reader) }
    func invalidate() { active = false; observed = nil; stamp = UUID() }
    func data(source: CoopFlowSettlement.Source) async throws -> CoopFlowJSON {
        guard let captured = scope else { throw APIError.unauthorized }
        let payload = try await reader.read(source == .finance ? .finance : .myBusiness, isCurrent: { self.scope == captured })
        guard scope == captured, !Task.isCancelled else { throw CoopFlowFailure.stale }
        return payload
    }
}

@MainActor private final class CoopSettlementJourneyViewModel: ObservableObject {
    @Published private(set) var revision = 0
    let journey = CoopSettlementReadJourney()
    private var adapter: CoopSettlementJourneyAdapter?
    func detail(reader: any CoopFlowReading, source: CoopFlowSettlement.Source, id: Int) -> CoopSettlementDetailModel? {
        guard let adapter, adapter.matches(reader) else { return nil }
        return journey.detail(reader: adapter, source: source, id: id)
    }
    func issue(reader: any CoopFlowReading, source: CoopFlowSettlement.Source, id: Int) -> CoopSettlementReadJourney.Issue? {
        guard let adapter, adapter.matches(reader) else { return nil }
        return journey.issue(reader: adapter, source: source, id: id)
    }
    func invalidate() { adapter?.invalidate(); adapter = nil; journey.invalidate(); revision += 1 }
    func load(reader: any CoopFlowReading, source: CoopFlowSettlement.Source, id: Int) async {
        if adapter?.matches(reader) != true { invalidate(); adapter = .init(reader) }
        guard let adapter else { return }
        revision += 1
        await journey.load(reader: adapter, source: source, id: id)
        revision += 1
    }
}

/// Source `pages/coop/settlement-detail` for `source=finance` (organizer) and `source=ledger` (merchant `mybiz`).
/// One read per load; the row is found client-side after the whole payload validates. A failed refresh keeps
/// the last detail visible with an inline notice, as the source `stale-error` state does.
@MainActor struct CoopSettlementDetailView: View {
    let reader: any CoopFlowReading
    let source: CoopFlowSettlement.Source
    let id: Int
    @Environment(\.locale) private var locale
    @Environment(\.dismiss) private var dismiss
    private typealias Issue = CoopSettlementReadJourney.Issue
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var model = CoopSettlementJourneyViewModel()
    @State private var refresh = UUID()
    private struct ReadTask: Equatable {
        let reader: ObjectIdentifier
        let account: Int?
        let epoch: UInt64?
        let source: String
        let recordID: Int
        let refresh: UUID
    }
    private var detail: CoopSettlementDetailModel? { model.detail(reader: reader, source: source, id: id) }
    private var issue: Issue? { model.issue(reader: reader, source: source, id: id) }
    private var loading: Bool { model.journey.isLoading }

    var body: some View {
        // vf 12-11 (MP coop/settlement-detail, theme-merchant): `cy-page-title` 结算详情 as the large left title, then the
        // refresh / stale line and the `cy-settlement-detail` cards (hero, 金额分解, 结算进度) 48rpx apart on the flat
        // page ground. No grouped list.
        CYLargeTitleScroll(title: Text("cooperation.settlement.title")) {
            VStack(alignment: .leading, spacing: SettlementMP.stateGap) {
                if id <= 0 { missingParameter }
                else if reader.session == nil {
                    CYEmptyState(systemImage: "person.crop.circle.badge.questionmark", "merchantCoop.nearby.signIn",
                                 messageIdentifier: "cooperation.settlement.login")
                }
                else if let detail {
                    if loading {
                        // MP `cy-progress-status` 正在更新结算详情 above the detail.
                        notice("cooperation.settlement.refreshing", "cooperation.settlement.refreshing.detail", id: "refreshing")
                            .modifier(SettlementMPCard())
                    }
                    if case .failed(let message)? = issue {
                        // MP `cy-inline-error` 结算详情没有更新 · sub · 重试 above the detail.
                        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                            notice("cooperation.settlement.staleError", nil, verbatim: message, id: "stale")
                            CYPillButton("action.retry", style: .secondary) { refresh = UUID() }.accessibilityIdentifier("cooperation.settlement.retry")
                        }
                        .modifier(SettlementMPCard())
                    }
                    content(detail)
                } else if let issue, !loading { failure(issue) }
                else { CYSkeleton(variant: .detail).accessibilityIdentifier("cooperation.settlement.loading") }
            }
            .padding(.bottom, CYDS.Space.x6)
        }
        .cyPageBackground()
        .cyGroupedSurface()
        .cyMiniListScreen()
        .cyHeroScreen()
        .themeDomain(.merchant)
        .cyHideTabBar(true)
        .task(id: ReadTask(reader: ObjectIdentifier(reader), account: reader.session?.accountID, epoch: reader.session?.epoch, source: source.rawValue, recordID: id, refresh: refresh)) { await load() }
        .refreshable { await load() }
        .onDisappear { model.invalidate() }
        .onChange(of: reader.session) { _, _ in model.invalidate(); refresh = UUID() }
        .onChange(of: scenePhase) { _, phase in
            model.invalidate()
            if phase == .active { refresh = UUID() }
        }
        .accessibilityIdentifier("cooperation.settlement.\(source.rawValue).\(id)")
        .cyDomainScreen(.merchant)
    }

    @ViewBuilder private func content(_ detail: CoopSettlementDetailModel) -> some View {
        // MP `cy-settlement-detail` `.sd`: hero, 金额分解 and 结算进度 cards, 48rpx apart.
        VStack(alignment: .leading, spacing: SettlementMP.sectionGap) {
            // Mini `.sd__hero`: perspective + title with the status badge on the right, then label + big tabular amount.
            SettlementMPHero(
                perspective: Text(LocalizedStringKey("cooperation.settlement.perspective." + detail.perspective.rawValue)),
                title: Text(verbatim: title(detail)),
                amountLabel: Text("cooperation.settlement.line.income")
            ) {
                CoopSettlementToneBadge(status: detail.status, tone: detail.tone)
            } amount: {
                Text(verbatim: detail.amount.map { LocaleDisplay.money($0, negative: false, locale: locale) } ?? appLocalized("merchantCoop.settlement.pendingNet", locale: locale))
                    .accessibilityLabel(detail.amount.map { Text(verbatim: LocaleDisplay.money($0, negative: false, locale: locale)) } ?? Text("coopflow.amount.unknown"))
                    .accessibilityIdentifier("cooperation.settlement.amount")
            }
            if !detail.lines.isEmpty {
                SettlementMPSection(title: "cooperation.settlement.breakdown") {
                    ForEach(Array(detail.lines.enumerated()), id: \.offset) { index, line in
                        if index > 0 { Divider() }
                        SettlementMPRow(label: Text(LocalizedStringKey("cooperation.settlement.line." + line.key)),
                                        value: Text(verbatim: valueText(line.value)), strong: line.strong)
                            .accessibilityIdentifier("cooperation.settlement.line.\(line.key)")
                    }
                }
            }
            if !detail.timeline.isEmpty {
                SettlementMPSection(title: "cooperation.settlement.progress") {
                    ForEach(Array(detail.timeline.enumerated()), id: \.offset) { index, step in
                        // Mini `.sd__timeline`: dot on a rail, label (600) with the time beneath.
                        SettlementMPEvent(label: Text(LocalizedStringKey("cooperation.settlement.step." + step.key)),
                                          time: valueText(step.value), last: index == detail.timeline.count - 1)
                            .accessibilityIdentifier("cooperation.settlement.step.\(step.key)")
                    }
                }
            }
            CoopFlowSafetyNotice()
        }
    }

    /// MP settlement-detail wxml:29-30: cy-empty kind=missing-param, cta 返回 (one state, the action inside it).
    private var missingParameter: some View {
        CYEmptyState(systemImage: "questionmark.folder", "cooperation.settlement.missingParam",
                     detail: "cooperation.settlement.missingParam.detail",
                     messageIdentifier: "cooperation.settlement.state.missingParam",
                     actionTitle: "cooperation.settlement.back") { dismiss() }
    }
    /// MP settlement-detail wxml:31-35: 结算记录不可见 + 返回结算列表, and cy-error 结算详情加载失败 · sub · 重试
    /// (the MP error state offers 重试 for a refused read too).
    @ViewBuilder private func failure(_ issue: Issue) -> some View {
        Group {
            switch issue {
            case .missingRecord:
                CYEmptyState(systemImage: "doc.text.magnifyingglass", "cooperation.settlement.missingRecord",
                             detail: "cooperation.settlement.missingRecord.detail",
                             messageIdentifier: "cooperation.settlement.state.missingRecord",
                             actionTitle: "cooperation.settlement.backToList",
                             actionIdentifier: "cooperation.settlement.backToList") { dismiss() }
            case .permission(let message):
                CYEmptyState(systemImage: "lock", "cooperation.settlement.failed",
                             detail: message == nil ? LocalizedStringKey("cooperation.settlement.reload") : nil, detailVerbatim: message,
                             messageIdentifier: "cooperation.settlement.state.permission",
                             actionTitle: "action.retry", actionIdentifier: "cooperation.settlement.retry",
                             kind: .failure) { refresh = UUID() }
            case .failed(let message):
                CYEmptyState(systemImage: "exclamationmark.triangle", "cooperation.settlement.failed",
                             detail: message == nil ? LocalizedStringKey("cooperation.settlement.failed.detail") : nil, detailVerbatim: message,
                             messageIdentifier: "cooperation.settlement.state.failed",
                             actionTitle: "action.retry", actionIdentifier: "cooperation.settlement.retry",
                             kind: .failure) { refresh = UUID() }
            }
        }
    }
    private func notice(_ title: String, _ detail: String?, verbatim: String? = nil, id: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(LocalizedStringKey(title)).cyText(.cardTitle).foregroundStyle(CYColor.textPrimary)
            if let verbatim { Text(verbatim: verbatim).cyText(.meta).foregroundStyle(CYColor.textSecondary) }
            else if let detail { Text(LocalizedStringKey(detail)).cyText(.meta).foregroundStyle(CYColor.textSecondary) }
        }.accessibilityElement(children: .combine).accessibilityIdentifier("cooperation.settlement.state.\(id)")
    }
    private func title(_ detail: CoopSettlementDetailModel) -> String {
        if let name = detail.topicName { return name }
        if let topic = detail.topicID, topic != 0 { return appLocalized("cooperation.finance.topicFallback \(topic)", locale: locale) }
        return appLocalized("cooperation.unnamedTopic", locale: locale)
    }
    private func valueText(_ value: CoopSettlementDetailModel.Value) -> String {
        switch value {
        case .money(let amount): return LocaleDisplay.money(amount, negative: false, locale: locale)
        case .heads(let count): return appLocalized("cooperation.settlement.value.heads \(count)", locale: locale)
        case .key(let key): return appLocalized(String.LocalizationValue(stringLiteral: "cooperation.settlement.value." + key), locale: locale)
        case .shareRate(let rate): return appLocalized("cooperation.settlement.value.shareRate \(NSDecimalNumber(decimal: rate).stringValue)", locale: locale)
        case .fixedFee(let fee): return appLocalized("cooperation.settlement.value.fixedFee \(CoopFinanceProfit.plainText(fee))", locale: locale)
        case .date(let text): return text
        case .unavailable: return "—"
        }
    }
    private func load() async {
        guard scenePhase == .active else { return }
        await model.load(reader: reader, source: source, id: id)
    }
}

/// `pages/coop/settlement-detail`. Club reads `POST api/club/settlement/summary` with `{clubId}`.
/// `personal: true` is sent only when the link asked for it. Finance and ledger keep their existing reads.
@MainActor struct CoopSettlementDetailRoute: View {
    let reader: any CoopFlowReading
    let query: [String: String]

    var body: some View {
        if let link = MerchantSettlementDetailLink.resolve(query) {
            switch link.source {
            case .finance: existing(.finance, link.recordID)
            case .ledger: existing(.mybiz, link.recordID)
            case .club:
                if let clubID = link.clubID {
                    CoopClubSettlementScreen(reader: reader, clubID: clubID, recordID: link.recordID, personal: link.personal,
                                             recordKey: link.recordKey)
                } else { missing }
            }
        } else { missing }
    }

    @ViewBuilder private func existing(_ source: CoopFlowSettlement.Source, _ recordID: String) -> some View {
        if let id = Self.positive(recordID) {
            CoopSettlementDetailView(reader: reader, source: source, id: id)
        } else { missing }
    }

    private var missing: some View {
        MerchantMissingParamState(title: LocalizedStringKey(MerchantSettlementDetailLink.missing))
    }

    private static func positive(_ raw: String) -> Int? {
        guard let id = Int(raw), id > 0, String(id) == raw else { return nil }
        return id
    }
}

/// One club settlement row (MC7-35-1 / MP `pages/coop/settlement-detail?source=club`): `POST api/club/settlement/summary`
/// (`CoopFlowRead.clubSettlementSummary`), rendered as the MP `buildClubSettlementDetail`. Amounts stay the server
/// strings from `CoopClubSettlementDetail`; nothing is computed here, and this read does not withdraw.
/// Round 3: the F-agent states (missing + 返回, failed + 重试, pull to refresh) and localized labels live here now;
/// the separate `CoopClubSettlementDetailView` is gone.
@MainActor struct CoopClubSettlementScreen: View {
    let reader: any CoopFlowReading
    let clubID: Int
    let recordID: String
    /// True only when the screen query is `personal=1`.
    let personal: Bool
    @Environment(\.locale) private var locale
    /// `MerchantSettlementDetailLink.recordKey`: `id` when the link named a club row id, else `topicId` (MP onLoad).
    var recordKey: String = "topicId"
    private enum Phase: Equatable { case loading, ready(CoopClubSettlementDetail), missing, failed(String?) }
    @State private var phase: Phase = .loading
    @State private var attempt = 0
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        content
            .navigationTitle(Text("merchantCoop.settlement.title")).navigationBarTitleDisplayMode(.inline)
            .cyDomainScreen(.merchant)
            .task(id: "\(clubID)|\(recordID)|\(personal)|\(attempt)") { await load() }
            .refreshable { await load() }
            .accessibilityIdentifier("cooperation.settlement.club.\(clubID)")
    }

    @ViewBuilder private var content: some View {
        switch phase {
        case .loading:
            CYSkeleton(variant: .detail).padding(CYSpacing.pageHorizontal)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .accessibilityIdentifier("cooperation.settlement.club.loading")
        case .missing:
            // MP settlement-detail wxml:31: cy-empty kind="empty" 结算记录不可见 + 返回结算列表.
            MerchantCoopActionState(systemImage: "doc.text.magnifyingglass", title: "merchantCoop.settlement.missing",
                                    actionTitle: "merchantCoop.settlement.backToList", action: { dismiss() },
                                    identifier: "cooperation.settlement.club.missing", emptyArt: true)
        case .failed(let message):
            MerchantCoopActionState(systemImage: "exclamationmark.triangle", title: "merchantCoop.settlement.failed",
                                    message: message.map { LocalizedStringKey(stringLiteral: $0) },
                                    actionTitle: "action.retry", action: { attempt += 1 },
                                    identifier: "cooperation.settlement.club.failed")
        case .ready(let detail):
            clubReady(detail)
        }
    }

    /// vf 12-11: the MP `cy-settlement-detail` cards (hero, 金额分解, 结算进度) under the 结算详情 large title.
    private func clubReady(_ detail: CoopClubSettlementDetail) -> some View {
        let breakdown = clubBreakdown(detail)
        let progress = clubProgress(detail)
        return CYLargeTitleScroll(title: Text("merchantCoop.settlement.title")) {
            VStack(alignment: .leading, spacing: SettlementMP.sectionGap) {
                // MP `cy-settlement-detail` hero: perspective over the title, status badge trailing, then amount label + amount.
                SettlementMPHero(
                    perspective: Text("merchantCoop.settlement.clubPerspective"),
                    title: Text(verbatim: detail.name),
                    amountLabel: Text(LocalizedStringKey(Self.amountLabelKey(detail.amountLabel)))
                ) {
                    CYMiniBadge(Text(LocalizedStringKey(Self.statusKey(detail.statusText))), tone: Self.statusTone(detail.statusText))
                        .accessibilityIdentifier("cooperation.settlement.club.status")
                } amount: {
                    Text(verbatim: heroAmount(detail.amountText))
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("cooperation.settlement.club.hero")
                if !breakdown.isEmpty {
                    SettlementMPSection(title: "cooperation.settlement.breakdown") {
                        ForEach(Array(breakdown.enumerated()), id: \.offset) { index, row in
                            if index > 0 { Divider() }
                            SettlementMPRow(label: row.label, value: row.value, strong: row.strong)
                        }
                    }
                }
                if !progress.isEmpty {
                    SettlementMPSection(title: "cooperation.settlement.progress") {
                        ForEach(Array(progress.enumerated()), id: \.offset) { index, row in
                            SettlementMPEvent(label: row.label, time: row.time, last: index == progress.count - 1)
                        }
                    }
                }
            }
            .padding(.bottom, CYDS.Space.x6)
        }
        .cyPageBackground()
        .accessibilityIdentifier("cooperation.settlement.club.detail")
    }

    /// 金额分解 rows the server sent (an empty value is left out, as before).
    private func clubBreakdown(_ detail: CoopClubSettlementDetail) -> [(label: Text, value: Text, strong: Bool)] {
        var rows: [(label: Text, value: Text, strong: Bool)] = []
        if let lineType = Self.lineTypeKey(detail.lineTypeText) {
            rows.append((Text("merchantCoop.settlement.lineType"), Text(LocalizedStringKey(lineType)), false))
        }
        let amounts: [(LocalizedStringKey, String, Bool)] = [
            ("merchantCoop.settlement.original", detail.originalAmountText, false),
            ("merchantCoop.settlement.adjustment", detail.executedAdjustmentText, false),
            ("merchantCoop.settlement.net", detail.netAmountText, true),
        ]
        for (label, value, strong) in amounts where !value.isEmpty {
            rows.append((Text(label), Text(verbatim: LocaleDisplay.yuanAmounts(in: value, locale: locale)), strong))
        }
        return rows
    }

    /// 结算进度 events the server sent (到账 / 打款), each with its server text beneath.
    private func clubProgress(_ detail: CoopClubSettlementDetail) -> [(label: Text, time: String)] {
        let events: [(LocalizedStringKey, String)] = [
            ("merchantCoop.settlement.arrived", detail.arrivedText),
            ("merchantCoop.settlement.paid", detail.paidText),
        ]
        return events.filter { !$0.1.isEmpty }.map { (label: Text($0.0), time: LocaleDisplay.yuanAmounts(in: $0.1, locale: locale)) }
    }

    private func heroAmount(_ text: String) -> String {
        if text == CoopClubSettlementDetail.pendingNet { return appLocalized("merchantCoop.settlement.pendingNet", locale: locale) }
        return LocaleDisplay.yuanAmounts(in: text, locale: locale)
    }

    /// `CoopClubSettlementDetail` keeps the MP's Chinese status / label words; these map them to catalog keys so en reads English.
    private static let statusKeys: [String: String] = [
        "已作废": "club.settlementDetail.status.void",
        "待入账": "club.settlementDetail.status.pending",
        "待核验": "club.settlementDetail.status.unverified",
        "已入账": "club.settlementDetail.status.credited",
    ]

    private static let amountLabelKeys: [String: String] = [
        "待入账金额": "club.settlementDetail.amount.pending",
        "作废前核算净额": "club.settlementDetail.amount.void",
    ]

    private static let lineTypeKeys: [String: String] = [
        "主办保底": "merchantCoop.settlement.lineType.guarantee",
        "主办分成": "merchantCoop.settlement.lineType.margin",
    ]

    static func statusKey(_ text: String) -> String {
        statusKeys[text] ?? "cooperation.settlement.status.unknown"
    }

    static func statusTone(_ text: String) -> CYMiniBadgeTone {
        switch statusKeys[text] ?? "" {
        case "club.settlementDetail.status.void": return .rejected
        case "club.settlementDetail.status.pending": return .pending
        case "club.settlementDetail.status.credited": return .accepted
        default: return .muted
        }
    }

    static func amountLabelKey(_ text: String) -> String {
        amountLabelKeys[text] ?? "club.settlementDetail.amount.credited"
    }

    static func lineTypeKey(_ text: String) -> String? {
        lineTypeKeys[text]
    }

    private func load() async {
        if case .ready = phase {} else { phase = .loading }
        do {
            let value = try await reader.read(.clubSettlementSummary(clubID: clubID, personal: personal))
            let match = (value["topics"].rows ?? []).first { row in
                let raw = row[recordKey]
                return (raw.integer.map(String.init) ?? raw.text) == recordID
            }
            guard let match else { phase = .missing; return }
            guard let detail = CoopClubSettlementDetail.resolve(match) else { phase = .failed(nil); return }
            phase = .ready(detail)
        } catch CoopFlowFailure.server(_, let message) {
            phase = .failed(message)
        } catch {
            phase = .failed(nil)
        }
    }
}

struct CoopSettlementToneBadge: View {
    let status: CoopSettlementDetailModel.Status
    let tone: CoopSettlementDetailModel.Tone
    var body: some View {
        let mapped: CYMiniBadgeTone = tone == .success ? .accepted : tone == .warning ? .pending : tone == .danger ? .rejected : .muted
        CYMiniBadge(Text(LocalizedStringKey("cooperation.settlement.status." + status.rawValue)), tone: mapped)
            .accessibilityIdentifier("cooperation.settlement.status")
    }
}

/// vf 12-11: mini-program `coop/settlement-detail` + `pages/coop/components/settlement-detail` metrics (rpx ÷ 2).
private enum SettlementMP {
    /// `.refresh-state` margin-bottom `--cy-space-3` (24rpx).
    static let stateGap: CGFloat = CYDS.Space.x3
    /// `.sd` gap `--cy-space-5` (48rpx).
    static let sectionGap: CGFloat = 24
    /// `.sd__hero` / `.sd__section` padding `--cy-space-4` (32rpx).
    static let cardPadding: CGFloat = CYDS.Space.x4
    /// `.sd__amount-label` margin-top `--cy-space-5` (48rpx); `.sd__amount` margin-top `--cy-space-1-5` (12rpx).
    static let amountTop: CGFloat = 24
    static let amountGap: CGFloat = 6
    /// `.sd__row` / `.sd__event` min-height `--cy-btn-h` (88rpx).
    static let rowMinHeight: CGFloat = 44
    /// `.sd__event` rail column `--cy-space-3` (24rpx), dot `--cy-space-2` (16rpx) 16rpx from the top, copy 24rpx bottom.
    static let rail: CGFloat = CYDS.Space.x3
    static let dot: CGFloat = CYDS.Space.x2
    static let dotTop: CGFloat = CYDS.Space.x2
    static let eventBottom: CGFloat = CYDS.Space.x3
    /// `--cy-color-border-subtle` on the merchant card (black 9 % on white).
    static let lineOpacity: Double = 0.09
}

/// MP `.sd__hero` / `.sd__section`: `--cy-color-bg-elevated` (white), 1rpx `--cy-color-border-subtle`, `--cy-radius-md`
/// (12 pt), padding 32rpx.
private struct SettlementMPCard: ViewModifier {
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous)
        return content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(SettlementMP.cardPadding)
            .background(CYDS.Tone.card, in: shape)
            .overlay(shape.strokeBorder(CYDS.Tone.text.opacity(SettlementMP.lineOpacity), lineWidth: CYDS.Size.hairline))
    }
}

/// MP `.sd__hero`: perspective (11 pt tertiary) over the title (14 pt 700) with the status badge on the right, then the
/// amount label (12 pt secondary, 24 pt below) over the 32 pt bold tabular amount.
private struct SettlementMPHero<Badge: View, Amount: View>: View {
    let perspective: Text
    let title: Text
    let amountLabel: Text
    @ViewBuilder let badge: () -> Badge
    @ViewBuilder let amount: () -> Amount

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: CYDS.Space.x3) {
                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                    perspective.cyText(.caption).foregroundStyle(CYColor.textTertiary)
                    title.cyText(.bodyCompact, weight: .bold).foregroundStyle(CYColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: CYDS.Space.x2)
                badge()
            }
            amountLabel.cyText(.meta).foregroundStyle(CYColor.textSecondary)
                .padding(.top, SettlementMP.amountTop)
            amount()
                .cyText(.dataXL)
                .monospacedDigit()
                .foregroundStyle(CYColor.textPrimary)
                .cyWrapText()
                .padding(.top, SettlementMP.amountGap)
        }
        .modifier(SettlementMPCard())
    }
}

/// MP `.sd__section`: an 18 pt bold title inside the card, 16rpx above its rows.
private struct SettlementMPSection<Content: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .cyText(.sectionTitle, weight: .bold)
                .foregroundStyle(CYColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
                .padding(.bottom, CYDS.Space.x2)
            content()
        }
        .modifier(SettlementMPCard())
    }
}

/// MP `.sd__row`: 44 pt row, key (12 pt secondary) left, value (12 pt, or 14 pt bold when strong) right, tabular.
private struct SettlementMPRow: View {
    let label: Text
    let value: Text
    var strong = false

    var body: some View {
        HStack(alignment: .center, spacing: CYDS.Space.x4) {
            label.cyText(.meta).foregroundStyle(CYColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            value.cyText(strong ? .bodyCompact : .meta, weight: strong ? .bold : nil, monospacedDigit: true)
                .foregroundStyle(CYColor.textPrimary)
                .multilineTextAlignment(.trailing)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(minHeight: SettlementMP.rowMinHeight)
        .accessibilityElement(children: .combine)
    }
}

/// MP `.sd__event`: a dot on a thin rail (the rail runs on to the next event), the label (12 pt 600) with the time
/// (11 pt secondary) beneath.
private struct SettlementMPEvent: View {
    let label: Text
    let time: String
    let last: Bool

    var body: some View {
        HStack(alignment: .top, spacing: CYDS.Space.x2) {
            Circle()
                .fill(CYColor.textPrimary)
                .frame(width: SettlementMP.dot, height: SettlementMP.dot)
                .padding(.top, SettlementMP.dotTop)
                .frame(width: SettlementMP.rail)
                .frame(maxHeight: .infinity, alignment: .top)
                .background(alignment: .top) {
                    if !last {
                        Rectangle()
                            .fill(CYDS.Tone.text.opacity(SettlementMP.lineOpacity))
                            .frame(width: CYDS.Size.hairline)
                            .padding(.top, SettlementMP.rail)
                            .padding(.bottom, -SettlementMP.dotTop)
                    }
                }
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                label.cyText(.meta, weight: .semibold).foregroundStyle(CYColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(verbatim: time).cyText(.caption, monospacedDigit: true).foregroundStyle(CYColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.bottom, SettlementMP.eventBottom)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(minHeight: SettlementMP.rowMinHeight, alignment: .top)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }
}
