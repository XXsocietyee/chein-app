import SwiftUI

// MC7-06-11 (pages/merchant/ledger/index.wxml:16-63): the 账本 核销 segment shows the redemption ledger itself —
// 合作分润 entry (finance), the 全部/待结算/已结算/零现金 filter (finance), the 本月核销 · 待结算 · 已入账 strip, then the
// day rows (verifiers see no amounts) — instead of the settlement entries, which now sit under 结算.
// MC7-06-5: rows append on reaching the last one, with 正在加载更多… / 已经到底了 rows instead of a pager.
// G2 pages-ops (ledger/index.js:306-400, UI-06 / PG-031 / L07-032): for an aftercare reader on the store-wide ledger,
// refund and 人工退款工单 rows from the three aftercare buckets merge into the same list (待处理 = PENDING + PROCESSING,
// 已处理 = COMPLETED, none under 不结现金), newest first; a filter switch reuses the refund rows already read.
// Without a topic the read stays `.redemptions(filter:page:)`, which omits `topicId`. A ledger link that
// carried one uses `MerchantFinanceRedemptionList` so the body includes `topicId`. Nothing here writes.

@MainActor final class MerchantLedgerRedemptionsModel: ObservableObject {
    enum Phase: Equatable { case idle, loading, loaded, failed(String) }
    let reader: any MerchantBusinessReading
    let topicID: Int?
    @Published private(set) var phase: Phase = .idle
    @Published private(set) var rows: [MerchantBusinessRecord] = []
    @Published private(set) var summary: MerchantBusinessObject = [:]
    @Published private(set) var access: MerchantBusinessAccess?
    @Published private(set) var hasMore = false
    @Published private(set) var loadingMore = false
    @Published private(set) var filter: MerchantRedemptionFilter = .all
    @Published private(set) var refunds: [MerchantLedgerRefundEntry] = []
    private var refundsScope: MerchantBusinessScope?
    private var reuseRefundsOnce = false
    private var page = 1
    private var generation = 0
    private var scope: MerchantBusinessScope?

    init(reader: any MerchantBusinessReading, topicID: Int? = nil) { self.reader = reader; self.topicID = topicID }

    var canReadFinance: Bool { access?.allows(MerchantAccess.Permission.finance.rawValue) == true }
    var canReadAftercare: Bool { access?.allows("merchant:aftercare:read") == true }

    /// Redemption rows plus the refund rows the current filter admits, newest first (stable for equal keys).
    var items: [MerchantLedgerItem] {
        let admitted: [MerchantLedgerRefundEntry] = refunds.filter { entry in
            switch filter {
            case .noCash: return false
            case .pending: return entry.bucket != .completed
            case .handled: return entry.bucket == .completed
            case .all: return true
            }
        }
        let merged = rows.map { MerchantLedgerItem(record: $0, isRefund: false) } + admitted.map { MerchantLedgerItem(record: $0.record, isRefund: true) }
        return merged.enumerated().sorted { lhs, rhs in
            lhs.element.sortKey != rhs.element.sortKey ? lhs.element.sortKey > rhs.element.sortKey : lhs.offset < rhs.offset
        }.map(\.element)
    }

    func appear() {
        guard phase == .idle || scope != reader.scope else { return }
        Task { await reload() }
    }

    func select(_ next: MerchantRedemptionFilter) {
        guard next != filter, canReadFinance else { return }
        filter = next
        reuseRefundsOnce = true
        Task { await reload() }
    }

    func reload() async {
        generation += 1
        let ticket = generation
        scope = reader.scope
        let reuseRefunds = reuseRefundsOnce && refundsScope == reader.scope
        reuseRefundsOnce = false
        page = 1; loadingMore = false
        if rows.isEmpty { phase = .loading }
        do {
            let snapshot = try await pageSnapshot(1, ticket: ticket)
            guard generation == ticket else { return }
            rows = snapshot.document.rows; summary = snapshot.document.summary
            access = snapshot.access; hasMore = snapshot.document.hasMore
            if !reuseRefunds { refunds = []; refundsScope = nil }
            phase = .loaded
            // 售后退款列表是全店的、不带主题: a topic ledger never mixes refunds in.
            if topicID == nil, canReadAftercare, filter != .noCash, !reuseRefunds {
                try await loadRefunds(ticket: ticket)
            }
        } catch {
            guard generation == ticket, !(error is CancellationError) else { return }
            rows = []; hasMore = false
            phase = .failed(MerchantLedgerSettlementFailure.key(error))
        }
    }

    func loadMore() async {
        guard phase == .loaded, hasMore, !loadingMore else { return }
        let ticket = generation, next = page + 1
        loadingMore = true
        defer { if generation == ticket { loadingMore = false } }
        guard let snapshot = try? await pageSnapshot(next, ticket: ticket), generation == ticket else { return }
        let known = Set(rows.map(\.id))
        rows += snapshot.document.rows.filter { !known.contains($0.id) }
        hasMore = snapshot.document.hasMore
        page = next
    }

    /// All three buckets are read before the list re-sorts once, so rows do not jump bucket by bucket.
    private func loadRefunds(ticket: Int) async throws {
        var entries: [MerchantLedgerRefundEntry] = []
        for bucket in MerchantAftercareBucket.allCases {
            let snapshot = try await reader.snapshot(.aftercare(bucket, page: 1), isCurrent: { [weak self] in
                self?.generation == ticket && !Task.isCancelled
            })
            guard generation == ticket else { throw CancellationError() }
            for row in snapshot.document.rows where row.kind == .refund && (row.isManualCase || row.destination != nil)
                && !entries.contains(where: { $0.record.id == row.id }) {
                entries.append(MerchantLedgerRefundEntry(bucket: bucket, record: row))
            }
        }
        guard generation == ticket else { throw CancellationError() }
        refunds = entries
        refundsScope = reader.scope
    }

    /// `topicId` is sent only when this ledger was opened with one. Otherwise the query omits it.
    private func pageSnapshot(_ page: Int, ticket: Int) async throws -> MerchantBusinessSnapshot {
        if let topicID {
            let snapshot = try await reader.redemptions(filter: filter.rawValue, page: page, topicID: topicID)
            guard generation == ticket, !Task.isCancelled else { throw CancellationError() }
            return snapshot
        }
        return try await reader.snapshot(.redemptions(filter: filter.rawValue, page: page), isCurrent: { [weak self] in
            self?.generation == ticket && !Task.isCancelled
        })
    }
}

struct MerchantLedgerRedemptionsSections: View {
    @ObservedObject var model: MerchantLedgerRedemptionsModel
    let journal: (any MerchantBusinessIntentStore)?
    @Environment(\.merchantCoopProfitDestination) private var coopProfitDestination

    var body: some View {
        if model.canReadFinance, let coopProfitDestination {
            // MC7-06-3 (ledger/index.wxml:17-18): 合作分润 for finance roles.
            Section {
                NavigationLink { coopProfitDestination() } label: {
                    Label("merchant.ledger.coopShare", systemImage: "person.2.wave.2")
                }
                .accessibilityIdentifier("merchant.ledger.coopShare")
            }
        }
        if model.canReadFinance {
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
                                    .lineLimit(1)
                                    .fixedSize(horizontal: true, vertical: false)
                                    .padding(.horizontal, CYDS.Space.x3)
                                    .padding(.vertical, CYDS.Space.x2)
                                    .background(selected ? CYDS.Tone.accent : CYDS.Tone.card, in: Capsule())
                                    .overlay(
                                        Capsule()
                                            .strokeBorder(selected ? Color.clear : CYDS.Tone.hairline, lineWidth: 1)
                                    )
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(selected ? .isSelected : [])
                        }
                    }
                    .padding(.vertical, 2)
                }
                .accessibilityIdentifier("merchant.ledger.redemptions.filter")
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())
        }
        Section {
            switch model.phase {
            case .idle, .loading:
                CYSkeleton(variant: .row).accessibilityIdentifier("merchant.ledger.redemptions.loading")
            case .failed(let key):
                MerchantLoadFailedState(title: "merchant.ledger.redemptions.loadFailed",
                                        message: Bundle.main.localizedString(forKey: key, value: nil, table: nil),
                                        identifier: "merchant.ledger.redemptions.failed") { Task { await model.reload() } }
            case .loaded:
                if let strip = MerchantLedgerParity.summary(model.summary, canReadFinance: model.canReadFinance) {
                    MerchantLedgerSummaryStrip(summary: strip)
                }
                let items = model.items
                if items.isEmpty {
                    CYEmptyState(systemImage: "tray", "merchant.ledger.redemptions.empty", messageIdentifier: "merchant.ledger.redemptions.empty")
                }
                ForEach(items) { item in
                    Group {
                        if item.isRefund { refundRowView(item.record) } else { rowView(item.record) }
                    }
                    .onAppear { if item.id == items.last?.id { Task { await model.loadMore() } } }
                }
                if model.loadingMore {
                    HStack(spacing: CYSpacing.sm) {
                        ProgressView()
                        Text("merchant.list.loadingMore").cyText(.meta).foregroundStyle(CYColor.textSecondary)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .combine)
                } else if !model.hasMore, !model.rows.isEmpty {
                    Text("merchant.list.end").cyText(.meta).foregroundStyle(CYColor.textTertiary)
                        .frame(maxWidth: .infinity)
                        .accessibilityIdentifier("merchant.ledger.redemptions.end")
                }
            }
        } header: { Text("merchant.ledger.redemptions.header") }
    }

    /// Refund rows reuse the aftercare list label; a refund opens the aftercare detail, a 人工退款工单 its read-only case view.
    @ViewBuilder private func refundRowView(_ row: MerchantBusinessRecord) -> some View {
        if let line = MerchantAftercareParity.ListRow(row) {
            if row.isManualCase {
                let reader = model.reader
                NavigationLink {
                    MerchantManualCaseDetailView(row: line, loadDetail: { try await reader.manualCaseDetail(id: Int(line.title.drop(while: { !$0.isNumber })) ?? 0) })
                } label: { MerchantAftercareRowLabel(row: line) }
                    .accessibilityIdentifier("merchant.ledger.refund.manualCase.\(row.id)")
            } else if let journal, let destination = row.destination {
                NavigationLink {
                    MerchantBusinessPage(reader: model.reader, journal: journal, query: destination)
                        .cyPushedChrome(domain: .merchant)
                } label: { MerchantAftercareRowLabel(row: line) }
                    .accessibilityIdentifier("merchant.ledger.refund.\(row.id)")
            } else {
                MerchantAftercareRowLabel(row: line)
            }
        }
    }

    @ViewBuilder private func rowView(_ row: MerchantBusinessRecord) -> some View {
        let label = MerchantLedgerRowLabel(line: MerchantLedgerParity.redemption(row.fields, canReadFinance: model.canReadFinance),
                                           identifier: "merchant.ledger.redemption.\(row.id)")
        if let journal, let destination = row.destination {
            NavigationLink {
                MerchantBusinessPage(reader: model.reader, journal: journal, query: destination)
                    .cyPushedChrome(domain: .merchant)
            } label: { label }
        } else {
            label
        }
    }
}

private struct MerchantCoopProfitDestinationKey: EnvironmentKey {
    static let defaultValue: (@MainActor () -> AnyView)? = nil
}

extension EnvironmentValues {
    /// The coop finance list (pages/coop/finance), injected at the root with the session's coop reader.
    var merchantCoopProfitDestination: (@MainActor () -> AnyView)? {
        get { self[MerchantCoopProfitDestinationKey.self] }
        set { self[MerchantCoopProfitDestinationKey.self] = newValue }
    }
}

/// MC7-06-9 (ledger/index.js:641-643, 652-656): a 收入明细 COOP_SHARE row whose `refKind` is `coop_settlement`, whose
/// payee is the merchant or a club (or unset), and whose `refId` is a positive safe integer opens
/// `pages/coop/settlement-detail/index?source=ledger&id=refId`. Every other entry stays a plain row.
enum MerchantLedgerCoopDetail {
    static func settlementID(_ fields: MerchantBusinessObject) -> Int? {
        guard fields.mbText("source") == "COOP_SHARE", fields.mbText("refKind") == "coop_settlement" else { return nil }
        if let payee = fields["payeeType"]?.string, payee != "merchant", payee != "club" { return nil }
        guard let id = fields["refId"]?.integer, id > 0, id <= 9_007_199_254_740_991 else { return nil }
        return id
    }
}

private struct MerchantCoopSettlementDetailDestinationKey: EnvironmentKey {
    static let defaultValue: (@MainActor (Int) -> AnyView)? = nil
}

extension EnvironmentValues {
    /// The ledger-source settlement detail (CoopSettlementDetailRoute, source ledger), injected at the root with the
    /// session's coop reader. Nil keeps 收入明细 rows read-only.
    var merchantCoopSettlementDetailDestination: (@MainActor (Int) -> AnyView)? {
        get { self[MerchantCoopSettlementDetailDestinationKey.self] }
        set { self[MerchantCoopSettlementDetailDestinationKey.self] = newValue }
    }
}

/// One aftercare row merged into the 核销与退款 ledger, tagged with the bucket it was read from.
struct MerchantLedgerRefundEntry: Equatable {
    let bucket: MerchantAftercareBucket
    let record: MerchantBusinessRecord
}

/// A ledger list item: a redemption row or a merged refund row. Ids are prefixed so the two kinds never collide.
struct MerchantLedgerItem: Identifiable, Equatable {
    let record: MerchantBusinessRecord
    let isRefund: Bool
    var id: String { (isRefund ? "refund:" : "redemption:") + record.id }
    /// ledger/index.js L07-035: redemption keys may carry 'T', refund keys a space; normalise before comparing.
    var sortKey: String {
        let raw = record.fields.mbText(isRefund ? "createTime" : "occurredAt") ?? ""
        return raw.replacingOccurrences(of: "T", with: " ")
    }
}
