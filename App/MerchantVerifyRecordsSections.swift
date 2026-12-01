import SwiftUI

/// Source pages/merchant/verify-records (M-03 / BL-76): 已核销 / 已撤销 chip tabs with counts, day groups with an
/// "N 条" total, rows = station or store name, "HH:mm · status", topic. Reads finance/redemptions rows only.
enum MerchantVerifyRecordsParity {
    enum Bucket: String, CaseIterable, Hashable { case verified = "VERIFIED", reversed = "REVERSED" }
    struct Row: Identifiable, Equatable {
        let id: String
        let name: String?
        let topic: String?
        let bucket: Bucket
        let dateKey: String?
        let time: String?
    }
    struct Group: Identifiable, Equatable {
        let id: String
        let label: String?
        let rows: [Row]
    }
    static func row(_ record: MerchantBusinessRecord) -> Row {
        let fields = record.fields
        let occurred = fields.mbText("occurredAt")
        let name = fields.mbText("chapterName") ?? fields.mbText("storeName")
        return Row(id: record.id, name: name, topic: fields.mbText("topicName"),
                   bucket: fields.mbText("fulfillmentState") == "REVERSED" ? .reversed : .verified,
                   dateKey: occurred.flatMap { $0.count >= 10 ? String($0.prefix(10)) : nil },
                   time: occurred.flatMap { $0.count >= 16 ? String($0.dropFirst(11).prefix(5)) : nil })
    }
    static func groups(_ rows: [Row], bucket: Bucket) -> [Group] {
        var order: [String] = [], byKey: [String: [Row]] = [:]
        for row in rows where row.bucket == bucket {
            let key = row.dateKey ?? "unknown"
            if byKey[key] == nil { order.append(key) }
            byKey[key, default: []].append(row)
        }
        return order.map { Group(id: $0, label: $0 == "unknown" ? nil : $0, rows: byKey[$0] ?? []) }
    }
}

struct MerchantVerifyRecordsSections: View {
    let records: [MerchantBusinessRecord]
    /// Server total; when it exceeds the loaded rows the counts read "n+" (MP `+` when truncated).
    let total: Int?
    /// Called when the loaded page is still short of `total`. Nil keeps the first page as it is.
    var onNeedMore: (() -> Void)? = nil
    var loadingMore = false
    /// MC7-04-3 (round 3 re-apply): the last append failed; the footer becomes 重新加载.
    var loadFailed = false
    var onRetry: (() -> Void)? = nil
    /// No further page exists even though `total` says otherwise (server stopped short).
    var exhausted = false
    @State private var bucket: MerchantVerifyRecordsParity.Bucket = .verified
    @Environment(\.locale) private var locale

    private var rows: [MerchantVerifyRecordsParity.Row] { records.filter { $0.kind == .verification }.map(MerchantVerifyRecordsParity.row) }
    private var truncated: Bool { (total ?? 0) > records.count }

    var body: some View {
        let all = rows
        let groups = MerchantVerifyRecordsParity.groups(all, bucket: bucket)
        // MC8-04-1: the manual-code block is not in the verify-records list any more. Its client is built `gate: .off`
        // (QuestifyApp), so it was a dead control in production; manual entry belongs on the workbench 更多 · 手输码
        // row once the gate is ruled on (MC8-01-3, owner decision). `MerchantDeskManualCodeRow` stays for that re-home.
        // G2 pages-ops (verify-records/index.wxml:18-46): 今天 — today's redemptions by topic and session, read on its own.
        MerchantVerifyTodaySection()
        Section {
            CYTabs(items: MerchantVerifyRecordsParity.Bucket.allCases.map { item in
                let count = all.filter { $0.bucket == item }.count
                let title = appLocalized(String.LocalizationValue("merchant.verifyRecords.tab." + item.rawValue), locale: locale)
                return CYTabItem(id: item, title: "\(title) \(count)\(truncated ? "+" : "")")
            }, selection: $bucket, variant: .chip)
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
            .accessibilityIdentifier("merchant.verifyRecords.tabs")
        }
        if groups.isEmpty {
            Section {
                CYEmptyState(systemImage: "tray",
                             bucket == .verified ? "merchant.verifyRecords.empty.VERIFIED" : "merchant.verifyRecords.empty.REVERSED")
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
                    .accessibilityIdentifier("merchant.verifyRecords.empty")
            }
        } else {
            ForEach(groups) { group in
                Section {
                    ForEach(group.rows) { row in rowView(row) }
                } header: {
                    HStack {
                        if let label = group.label { Text(verbatim: label) } else { Text("merchant.verifyRecords.unknownDay") }
                        Spacer()
                        Text("merchant.verifyRecords.dayTotal \(group.rows.count)")
                    }
                    .cyText(.meta)
                    .foregroundStyle(CYColor.textSecondary)
                }
            }
            // MC7-04-3: a full page still short of total asks for the next `MerchantVerificationRecordPage`.
            // Stop when that page says there is nothing further. 已经到底了 once every record is loaded.
            if loadFailed, let onRetry {
                Section {
                    Button(action: onRetry) {
                        Text("merchant.gate.reload").frame(maxWidth: .infinity, minHeight: CYSpacing.minTouchTarget)
                    }
                    .accessibilityIdentifier("merchant.verifyRecords.loadMoreRetry")
                }
            } else if truncated, !exhausted, let onNeedMore {
                Section {
                    HStack(spacing: CYSpacing.sm) {
                        ProgressView()
                        Text("merchant.list.loadingMore").cyText(.meta).foregroundStyle(CYColor.textSecondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: CYSpacing.minTouchTarget)
                    .listRowBackground(Color.clear)
                    // Re-asks after each appended page while the row stays visible (onAppear fires only once).
                    .task(id: records.count) { if !loadingMore { onNeedMore() } }
                    .accessibilityIdentifier("merchant.verifyRecords.loadingMore")
                }
            } else if !truncated || exhausted {
                Section {
                    Text("merchant.list.end")
                        .cyText(.meta)
                        .foregroundStyle(CYColor.textTertiary)
                        .frame(maxWidth: .infinity)
                        .listRowBackground(Color.clear)
                        .accessibilityIdentifier("merchant.verifyRecords.listEnd")
                }
            }
        }
    }

    private func rowView(_ row: MerchantVerifyRecordsParity.Row) -> some View {
        HStack(alignment: .top, spacing: CYSpacing.md) {
            Image(systemName: row.bucket == .verified ? "checkmark.circle.fill" : "arrow.uturn.backward.circle")
                .foregroundStyle(row.bucket == .verified ? CYColor.successText : CYColor.textTertiary)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: CYSpacing.xs) {
                if let name = row.name { Text(verbatim: name).cyText(.bodyMedium).foregroundStyle(CYColor.textPrimary) }
                else { Text("merchant.verifyRecords.defaultName").cyText(.bodyMedium).foregroundStyle(CYColor.textPrimary) }
                if let topic = row.topic { Text(verbatim: topic).cyText(.meta).foregroundStyle(CYColor.textTertiary) }
            }
            Spacer(minLength: CYSpacing.sm)
            VStack(alignment: .trailing, spacing: CYSpacing.xs) {
                CYStatusChip(row.bucket == .verified ? "merchant.verifyRecords.tab.VERIFIED" : "merchant.verifyRecords.tab.REVERSED",
                             tone: row.bucket == .verified ? .success : .neutral)
                Text(verbatim: row.time ?? "—").cyText(.meta).monospacedDigit().foregroundStyle(CYColor.textTertiary)
            }
        }
        .frame(minHeight: CYSpacing.minTouchTarget)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("merchant.verifyRecords.row.\(row.id)")
    }
}

/// Appends verify-records pages. Page 1 is the snapshot from `.verificationRecords`. Later pages use
/// `verificationPage`. A reader that has not implemented paging leaves the first page in place.
@MainActor struct MerchantVerificationAppendList: View {
    let reader: any MerchantBusinessReading
    let snapshot: MerchantBusinessSnapshot
    @State private var extra: [MerchantBusinessRecord] = []
    @State private var page = 1
    @State private var hasMore: Bool
    @State private var loading = false
    @State private var stopped = false
    @State private var failed = false

    init(reader: any MerchantBusinessReading, snapshot: MerchantBusinessSnapshot) {
        self.reader = reader
        self.snapshot = snapshot
        _hasMore = State(initialValue: snapshot.document.hasMore)
    }

    private var records: [MerchantBusinessRecord] { snapshot.document.rows + extra }

    var body: some View {
        // MP verify-records 「今天」: read on its own; a failure stays inside this section.
        MerchantVerifyRecordsTodaySection(reader: reader, refreshKey: snapshot)
        MerchantVerifyRecordsSections(records: records, total: snapshot.document.total,
                                      onNeedMore: hasMore && !stopped ? { Task { await more() } } : nil,
                                      loadingMore: loading,
                                      loadFailed: failed,
                                      onRetry: { failed = false; Task { await more() } },
                                      exhausted: !hasMore)
            .onChange(of: snapshot) { _, next in
                extra = []; page = 1; stopped = false; failed = false; loading = false; hasMore = next.document.hasMore
            }
    }

    private func more() async {
        guard hasMore, !loading, !stopped else { return }
        loading = true
        failed = false
        defer { loading = false }
        let next = page + 1
        do {
            let loaded = try await reader.verificationPage(next)
            let known = Set(records.map(\.id))
            extra += loaded.document.rows.filter { !known.contains($0.id) }
            page = next
            let collected = snapshot.document.rows.count + extra.count
            let total = loaded.document.total ?? snapshot.document.total
            hasMore = MerchantVerificationRecordPage.hasMore(pageRowCount: loaded.document.rows.count, collected: collected, total: total)
        } catch let failure as MerchantBusinessFailure where failure == .disabled {
            stopped = true
            hasMore = false
        } catch is CancellationError {
            // Left the screen; the row asks again when it reappears.
        } catch {
            // Round 3 re-apply of MC7-04-3: a transient failure offers 重新加载 instead of silently stopping.
            failed = true
        }
    }
}

/// MP pages/merchant/verify-records/index.wxml:20-47 「今天」: total, then topic → session → rows. Hidden when the
/// read is not offered here (`.disabled`); a failed read shows 今天的核销加载失败 + 重新加载 without touching the list.
@MainActor struct MerchantVerifyRecordsTodaySection: View {
    let reader: any MerchantBusinessReading
    /// A pull-to-refresh of the page delivers a new snapshot; 「今天」 re-reads in place (MP `loadToday(keep)`).
    let refreshKey: MerchantBusinessSnapshot
    private enum Phase: Equatable { case hidden, loading, failed, ready(MerchantDeskArrivalsToday) }
    @State private var phase: Phase = .loading
    @State private var generation = 0

    var body: some View {
        Group {
            switch phase {
            case .hidden: EmptyView()
            case .loading:
                Section { CYSkeleton(variant: .row, label: "cy.state.loading").listRowBackground(Color.clear) } header: { header(nil) }
            case .failed:
                Section {
                    Text("merchant.verifyRecords.today.failed").cyText(.body).foregroundStyle(CYColor.textSecondary)
                    Button { Task { await load(keep: false) } } label: {
                        Text("merchant.gate.reload").frame(maxWidth: .infinity, minHeight: CYSpacing.minTouchTarget)
                    }.accessibilityIdentifier("merchant.verifyRecords.today.retry")
                } header: { header(nil) }
                .accessibilityIdentifier("merchant.verifyRecords.today.error")
            case .ready(let today):
                Section { EmptyView() } header: { header(today.total) }
                ForEach(today.topics) { topic in
                    Section {
                        ForEach(topic.sessions) { session in
                            if let title = session.title {
                                HStack {
                                    Text(verbatim: title).cyText(.bodyMedium)
                                    Spacer()
                                    Text("merchant.verifyRecords.orderTotal \(session.items.count)").cyText(.meta).foregroundStyle(CYColor.textSecondary)
                                }
                            }
                            ForEach(session.items) { item in itemRow(item) }
                        }
                    } header: {
                        HStack {
                            if let title = topic.title { Text(verbatim: title) } else { Text("merchant.verifyRecords.today.freeExplore") }
                            Spacer()
                            Text("merchant.verifyRecords.orderTotal \(topic.count)")
                        }
                        .cyText(.meta).foregroundStyle(CYColor.textSecondary)
                    }
                }
            }
        }
        .task(id: refreshKey) { await load(keep: generation > 0) }
    }

    private func header(_ total: Int?) -> some View {
        HStack {
            Text("merchant.verifyRecords.today")
            Spacer()
            if let total { Text("merchant.verifyRecords.orderTotal \(total)").monospacedDigit() }
        }
        .cyText(.meta).foregroundStyle(CYColor.textSecondary)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("merchant.verifyRecords.today")
    }

    private func itemRow(_ item: MerchantDeskArrivalsToday.Item) -> some View {
        HStack(spacing: CYSpacing.md) {
            Image(systemName: "checkmark.circle.fill").foregroundStyle(CYColor.successText).accessibilityHidden(true)
            if let name = item.name { Text(verbatim: name).cyText(.bodyMedium) }
            else { Text("merchant.verifyRecords.defaultName").cyText(.bodyMedium) }
            Spacer(minLength: CYSpacing.sm)
            if let time = item.time { Text(verbatim: time).cyText(.meta).monospacedDigit().foregroundStyle(CYColor.textTertiary) }
        }
        .frame(minHeight: CYSpacing.minTouchTarget)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("merchant.verifyRecords.today.row.\(item.id)")
    }

    /// MP `loadToday(keep)`: the first read shows loading; a refresh keeps the shown block until the answer arrives.
    private func load(keep: Bool) async {
        generation += 1
        let mine = generation
        if !keep { phase = phase == .hidden ? .hidden : .loading }
        do {
            let today = try await reader.arrivalsToday()
            guard mine == generation, !Task.isCancelled else { return }
            phase = .ready(today)
        } catch let failure as MerchantBusinessFailure where failure == .disabled {
            guard mine == generation else { return }
            phase = .hidden
        } catch is CancellationError {
        } catch {
            guard mine == generation, !Task.isCancelled else { return }
            phase = .failed
        }
    }
}

/// Classify-only manual code. The client is constructed with the gate off, so a valid code does not redeem.
struct MerchantDeskManualCodeAction {
    var resolve: @MainActor (String) async throws -> MerchantDeskManualRoute
}

private struct MerchantDeskManualCodeActionKey: EnvironmentKey {
    static let defaultValue: MerchantDeskManualCodeAction? = nil
}

extension EnvironmentValues {
    var merchantDeskManualCode: MerchantDeskManualCodeAction? {
        get { self[MerchantDeskManualCodeActionKey.self] }
        set { self[MerchantDeskManualCodeActionKey.self] = newValue }
    }
}

private struct MerchantDeskManualCodeRow: View {
    @Environment(\.merchantDeskManualCode) private var action
    @State private var code = ""
    @State private var note: String?

    var body: some View {
        if action != nil {
            Section {
                TextField(text: $code) { Text(verbatim: "核销码").cyText(.body) }
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .accessibilityIdentifier("merchant.desk.manualCode")
                Button { Task { await submit() } } label: {
                    Text(verbatim: "识别核销码").cyText(.body).frame(maxWidth: .infinity, alignment: .leading)
                }
                .accessibilityIdentifier("merchant.desk.manualCode.classify")
                if let note {
                    Text(verbatim: note).cyText(.meta).foregroundStyle(CYColor.textSecondary)
                        .accessibilityIdentifier("merchant.desk.manualCode.note")
                }
            }
        }
    }

    private func submit() async {
        if let error = MerchantDeskManualCode.validationError(code) { note = error; return }
        guard let action else { return }
        do {
            switch try await action.resolve(code) {
            case .rejected(let message): note = message
            case .redirect(let message, _): note = message
            case .route: note = "已识别，未提交核销"
            }
        } catch let failure as MerchantBusinessFailure where failure == .disabled {
            note = "手动核销未开启"
        } catch {
            note = "未能识别核销码，请重试"
        }
    }
}

/// Reads `api/merchant/desk/arrivals/today` with the session token; injected at the root. Nil hides 今天.
struct MerchantDeskTodayArrivalsAction {
    var read: @MainActor () async throws -> MerchantDeskTodayArrivals
}

private struct MerchantDeskTodayArrivalsActionKey: EnvironmentKey {
    static let defaultValue: MerchantDeskTodayArrivalsAction? = nil
}

extension EnvironmentValues {
    var merchantDeskTodayArrivals: MerchantDeskTodayArrivalsAction? {
        get { self[MerchantDeskTodayArrivalsActionKey.self] }
        set { self[MerchantDeskTodayArrivalsActionKey.self] = newValue }
    }
}

/// Source verify-records 「今天」: head 今天 · N 单, then per topic (N 单) and per session (N 单) rows of
/// chapter name + HH:mm. A failure stays inside this block (今天的核销加载失败 · 重新加载) and never touches the list below.
struct MerchantVerifyTodaySection: View {
    @Environment(\.merchantDeskTodayArrivals) private var action
    @Environment(\.scenePhase) private var scenePhase
    private enum Phase: Equatable { case loading, failed, ready(MerchantDeskTodayArrivals) }
    @State private var phase: Phase = .loading
    @State private var generation = 0

    var body: some View {
        if action != nil {
            Section {
                switch phase {
                case .loading:
                    CYSkeleton(variant: .row).accessibilityIdentifier("merchant.verifyToday.loading")
                case .failed:
                    VStack(alignment: .leading, spacing: CYSpacing.sm) {
                        Text("merchant.verifyToday.failed").cyText(.body).foregroundStyle(CYColor.textPrimary)
                        Button("action.reload") { Task { await load(keep: false) } }
                            .accessibilityIdentifier("merchant.verifyToday.retry")
                    }
                    .accessibilityIdentifier("merchant.verifyToday.failed")
                case .ready(let today):
                    ForEach(today.topics) { topic in
                        HStack {
                            if let title = topic.title { Text(verbatim: title) } else { Text("merchant.verifyToday.freeExplore") }
                            Spacer()
                            Text("merchant.verifyToday.count \(topic.count)").monospacedDigit()
                        }
                        .cyText(.bodyMedium).foregroundStyle(CYColor.textPrimary)
                        .accessibilityElement(children: .combine)
                        ForEach(topic.sessions) { session in
                            if let title = session.title {
                                HStack {
                                    Text(verbatim: title)
                                    Spacer()
                                    Text("merchant.verifyToday.count \(session.count)").monospacedDigit()
                                }
                                .cyText(.meta).foregroundStyle(CYColor.textSecondary)
                                .accessibilityElement(children: .combine)
                            }
                            ForEach(session.items) { item in
                                HStack(spacing: CYSpacing.md) {
                                    Image(systemName: "checkmark.circle.fill").foregroundStyle(CYColor.successText).accessibilityHidden(true)
                                    if let name = item.name { Text(verbatim: name).cyText(.body) } else { Text("merchant.verifyToday.store").cyText(.body) }
                                    Spacer(minLength: CYSpacing.sm)
                                    if let time = item.time { Text(verbatim: time).cyText(.meta).monospacedDigit().foregroundStyle(CYColor.textTertiary) }
                                }
                                .accessibilityElement(children: .combine)
                                .accessibilityIdentifier("merchant.verifyToday.row.\(item.id)")
                            }
                        }
                    }
                }
            } header: {
                HStack {
                    Text("merchant.verifyToday.title")
                    Spacer()
                    if case .ready(let today) = phase { Text("merchant.verifyToday.count \(today.total)").monospacedDigit() }
                }
                .cyText(.meta).foregroundStyle(CYColor.textSecondary)
            }
            .task { await load(keep: false) }
            .onChange(of: scenePhase) { _, next in if next == .active, phase != .loading { Task { await load(keep: true) } } }
        }
    }

    /// `keep` re-reads in place (MP pull-down) without falling back to the loading row.
    private func load(keep: Bool) async {
        guard let action else { return }
        generation += 1
        let ticket = generation
        if !keep { phase = .loading }
        do {
            let today = try await action.read()
            guard ticket == generation else { return }
            phase = .ready(today)
        } catch is CancellationError {
        } catch {
            guard ticket == generation else { return }
            phase = .failed
        }
    }
}
