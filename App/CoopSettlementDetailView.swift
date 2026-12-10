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
        List {
            CYHeroHeader("cooperation.settlement.title").listRowBackground(Color.clear).listRowSeparator(.hidden)
            if id <= 0 { missingParameter }
            else if reader.session == nil {
                Section {
                    CYEmptyState(systemImage: "person.crop.circle.badge.questionmark", "merchantCoop.nearby.signIn",
                                 messageIdentifier: "cooperation.settlement.login")
                }
            }
            else if let detail {
                if loading { notice("cooperation.settlement.refreshing", "cooperation.settlement.refreshing.detail", id: "refreshing") }
                if case .failed(let message)? = issue {
                    Section {
                        notice("cooperation.settlement.staleError", nil, verbatim: message, id: "stale")
                        CYPillButton("action.retry", style: .secondary) { refresh = UUID() }.accessibilityIdentifier("cooperation.settlement.retry")
                    }
                }
                content(detail)
            } else if let issue, !loading { failure(issue) }
            else { CYSkeleton(variant: .detail).accessibilityIdentifier("cooperation.settlement.loading") }
        }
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
        Section {
            // Mini `.sd__hero`: perspective + title with the status badge on the right, then label + big tabular amount.
            VStack(alignment: .leading, spacing: CYSpacing.sm) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: CYSpacing.xs) {
                        Text(LocalizedStringKey("cooperation.settlement.perspective." + detail.perspective.rawValue)).cyText(.meta).foregroundStyle(CYColor.textTertiary)
                        Text(verbatim: title(detail)).cyText(.cardTitle).foregroundStyle(CYColor.textPrimary)
                    }
                    Spacer(minLength: CYSpacing.sm)
                    CoopSettlementToneBadge(status: detail.status, tone: detail.tone)
                }
                Text("cooperation.settlement.line.income").cyText(.label).foregroundStyle(CYColor.textSecondary).padding(.top, CYSpacing.md)
                Text(verbatim: detail.amount.map { LocaleDisplay.money($0, negative: false, locale: locale) } ?? appLocalized("merchantCoop.settlement.pendingNet", locale: locale)).cyText(.dataXL).monospacedDigit().foregroundStyle(CYColor.textPrimary)
                    .cyWrapText()
                    .accessibilityLabel(detail.amount.map { Text(verbatim: LocaleDisplay.money($0, negative: false, locale: locale)) } ?? Text("coopflow.amount.unknown"))
                    .accessibilityIdentifier("cooperation.settlement.amount")
            }.padding(.vertical, CYSpacing.xs)
        }
        if !detail.lines.isEmpty {
        Section("cooperation.settlement.breakdown") {
            ForEach(Array(detail.lines.enumerated()), id: \.offset) { _, line in
                LabeledContent { Text(verbatim: valueText(line.value)).monospacedDigit().cyText(line.strong ? .bodyMedium : .label).foregroundStyle(CYColor.textPrimary) } label: {
                    Text(LocalizedStringKey("cooperation.settlement.line." + line.key)).cyText(.label).foregroundStyle(CYColor.textSecondary)
                }.accessibilityIdentifier("cooperation.settlement.line.\(line.key)")
            }
        }
        }
        if !detail.timeline.isEmpty {
        Section("cooperation.settlement.progress") {
            ForEach(Array(detail.timeline.enumerated()), id: \.offset) { _, step in
                LabeledContent { Text(verbatim: valueText(step.value)).cyText(.meta).monospacedDigit().foregroundStyle(CYColor.textSecondary) } label: {
                    // Mini `.sd__timeline`: dot + label (600) with the time beneath on the trailing side.
                    HStack(spacing: CYSpacing.sm) {
                        Circle()
                            .fill(CYColor.textPrimary)
                            .frame(width: 7, height: 7)
                            .accessibilityHidden(true)
                        Text(LocalizedStringKey("cooperation.settlement.step." + step.key))
                            .cyText(.label, weight: .semibold)
                            .foregroundStyle(CYColor.textPrimary)
                    }
                }.accessibilityIdentifier("cooperation.settlement.step.\(step.key)")
            }
        }
        }
        Section { CoopFlowSafetyNotice() }
    }

    /// MP settlement-detail wxml:29-30: cy-empty kind=missing-param, cta 返回 (one state, the action inside it).
    private var missingParameter: some View {
        Section {
            CYEmptyState(systemImage: "questionmark.folder", "cooperation.settlement.missingParam",
                         detail: "cooperation.settlement.missingParam.detail",
                         messageIdentifier: "cooperation.settlement.state.missingParam",
                         actionTitle: "cooperation.settlement.back") { dismiss() }
        }
    }
    /// MP settlement-detail wxml:31-35: 结算记录不可见 + 返回结算列表, and cy-error 结算详情加载失败 · sub · 重试
    /// (the MP error state offers 重试 for a refused read too).
    @ViewBuilder private func failure(_ issue: Issue) -> some View {
        Section {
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
            List {
                Section {
                    // MP `cy-settlement-detail` hero: perspective over the title, status badge trailing, then amount label + amount.
                    VStack(alignment: .leading, spacing: CYSpacing.sm) {
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: CYSpacing.xs) {
                                Text("merchantCoop.settlement.clubPerspective").cyText(.meta).foregroundStyle(CYColor.textTertiary)
                                Text(verbatim: detail.name).cyText(.cardTitle).foregroundStyle(CYColor.textPrimary)
                            }
                            Spacer(minLength: CYSpacing.sm)
                            CYMiniBadge(Text(LocalizedStringKey(Self.statusKey(detail.statusText))), tone: Self.statusTone(detail.statusText))
                                .accessibilityIdentifier("cooperation.settlement.club.status")
                        }
                        Text(LocalizedStringKey(Self.amountLabelKey(detail.amountLabel))).cyText(.label).foregroundStyle(CYColor.textSecondary).padding(.top, CYSpacing.md)
                        Text(verbatim: heroAmount(detail.amountText)).cyText(.dataXL).monospacedDigit().foregroundStyle(CYColor.textPrimary).cyWrapText()
                    }
                    .padding(.vertical, CYSpacing.xs)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("cooperation.settlement.club.hero")
                }
                if !(detail.lineTypeText + detail.originalAmountText + detail.executedAdjustmentText + detail.netAmountText).isEmpty {
                    Section("cooperation.settlement.breakdown") {
                        if let lineType = Self.lineTypeKey(detail.lineTypeText) {
                            LabeledContent { Text(LocalizedStringKey(lineType)) } label: { Text("merchantCoop.settlement.lineType") }
                        }
                        line("merchantCoop.settlement.original", detail.originalAmountText)
                        line("merchantCoop.settlement.adjustment", detail.executedAdjustmentText)
                        line("merchantCoop.settlement.net", detail.netAmountText).fontWeight(.semibold)
                    }
                }
                if !(detail.arrivedText + detail.paidText).isEmpty {
                    Section("cooperation.settlement.progress") {
                        line("merchantCoop.settlement.arrived", detail.arrivedText)
                        line("merchantCoop.settlement.paid", detail.paidText)
                    }
                }
            }
            .cyGroupedSurface()
            .accessibilityIdentifier("cooperation.settlement.club.detail")
        }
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

    @ViewBuilder private func line(_ label: LocalizedStringKey, _ value: String) -> some View {
        if !value.isEmpty {
            LabeledContent { Text(verbatim: LocaleDisplay.yuanAmounts(in: value, locale: locale)).monospacedDigit() } label: { Text(label) }
        }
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
