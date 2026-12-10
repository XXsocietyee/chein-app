import SwiftUI

struct ClubOpsFailureSection: View {
    let copy: ClubOpsFailureCopy
    /// X3 (parity r2): the one reason line under the page title when the page copy has no detail of its own.
    var reason: Text? = nil
    let retry: () -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    var body: some View {
        Section {
            ContentUnavailableView {
                if let literal = copy.literalTitle {
                    Text(verbatim: literal)
                        .accessibilityIdentifier("clubOps.failure.title")
                } else {
                    Label {
                        Text(LocalizedStringKey(copy.titleKey), tableName: "ClubOpsCustomer")
                            .accessibilityIdentifier("clubOps.failure.title")
                    } icon: { Image(systemName: "exclamationmark.triangle") }
                }
            } description: {
                if let detail = copy.detailKey {
                    Text(LocalizedStringKey(detail), tableName: "ClubOpsCustomer")
                        .accessibilityIdentifier("club.gov.error")
                } else if let reason {
                    reason
                        .accessibilityIdentifier("club.gov.error")
                }
            } actions: { CYStateActions {
                if copy.backTitle != nil {
                    Button { dismiss() } label: { Text("action.back") }
                        .buttonStyle(.cy(.secondary))
                        .accessibilityIdentifier("clubOps.failure.back")
                } else if let key = copy.retryKey {
                    Button(action: retry) {
                        Label { Text(LocalizedStringKey(key), tableName: "ClubOpsCustomer") } icon: { Image(systemName: "arrow.clockwise") }
                    }
                    .buttonStyle(.cy(.secondary))
                    .accessibilityIdentifier("clubOps.failure.retry")
                }
            } }
        }
    }
}

/// CLB-customers-01: appends server pages under the first read (MP customers onReachBottom).
/// The first page stays owned by the read view; the pager only holds what came after it.
@MainActor final class ClubOpsCustomerPager: ObservableObject {
    @Published private(set) var list: ClubOpsCustomerListPresentation?
    @Published private(set) var loadingMore = false
    @Published private(set) var failed = false
    private(set) var hasMore = false
    private var base: ClubOpsCustomerListPresentation?
    private var page = 1
    private var epoch = 0
    private var filterKey: String?
    /// Rows to load back to after a same-filter re-read (MP wave2 9bbbb769 `restoreTail`); nil = nothing to restore.
    private(set) var restoreTarget: Int?
    func adopt(_ first: ClubOpsCustomerListPresentation, filterKey key: String? = nil) {
        guard first != base else { return }
        let previous = list?.rows.count ?? 0
        let sameFilter = key != nil && key == filterKey && base != nil
        epoch &+= 1; base = first; list = first; page = 1; hasMore = first.hasMoreAfterFirstPage; loadingMore = false; failed = false
        filterKey = key
        restoreTarget = sameFilter && previous > first.rows.count ? previous : nil
    }
    /// MP wave2 9bbbb769: after a save brings the owner back, a re-read of the same filter loads pages again until the
    /// list is as deep as before (or there is no more, or a page fails). The rows on screen stay while it does.
    func restoreDepth(_ read: @escaping (Int) async throws -> ClubGovernanceValue) async {
        guard let target = restoreTarget else { return }
        restoreTarget = nil
        let ticket = epoch
        while ticket == epoch, hasMore, !failed, (list?.rows.count ?? 0) < target, !Task.isCancelled {
            await loadMore(read)
        }
    }
    func loadMore(_ read: @escaping (Int) async throws -> ClubGovernanceValue) async {
        guard hasMore, !loadingMore, let current = list else { return }
        let ticket = epoch, next = page + 1
        loadingMore = true; failed = false
        defer { if ticket == epoch { loadingMore = false } }
        do {
            let value = try await read(next)
            guard ticket == epoch else { return }
            let result = current.appending(try ClubOpsCustomerListPresentation(value: value))
            list = result.list; hasMore = result.hasMore; page = next
        } catch {
            guard ticket == epoch, !(error is CancellationError) else { return }
            failed = true
        }
    }
}

@MainActor struct ClubOpsCustomerListContent: View {
    let first: ClubOpsCustomerListPresentation
    let filtered: Bool
    /// The filter + keyword this first page was read with; a re-read of the same key restores the loaded depth.
    var filterKey: String? = nil
    @ObservedObject var pager: ClubOpsCustomerPager
    let readPage: (Int) async throws -> ClubGovernanceValue
    let destination: (Int) -> AnyView
    private var list: ClubOpsCustomerListPresentation { pager.list ?? first }
    var body: some View {
        content
            .padding(.horizontal, CYDS.Space.pageX)
            .onAppear {
                pager.adopt(first, filterKey: filterKey)
                Task { await pager.restoreDepth(readPage) }
            }
            .onChange(of: first) { _, value in
                pager.adopt(value, filterKey: filterKey)
                Task { await pager.restoreDepth(readPage) }
            }
    }
    @ViewBuilder private var content: some View {
        // MP customers wxml:13: the count is a label line that follows the filter, not a page subtitle.
        Section {
            if list.rows.isEmpty {
                Group {
                    if filtered {
                        // MP wxml:40 cy-empty with no kind: title only (no glyph, no subtitle). 查看全部客户 stays with the host.
                        ContentUnavailableView {
                            Text("clubOps.customers.filteredEmpty", tableName: "ClubOpsCustomer")
                                .accessibilityAddTraits(.isHeader)
                        } description: {
                            EmptyView()
                        }
                    } else {
                        // MP wxml:42 cy-empty kind="empty": the two-layer illustration and 还没有客户, no subtitle.
                        ClubMPEmptyState(title: Text("clubOps.customers.empty", tableName: "ClubOpsCustomer"))
                    }
                }
                .accessibilityIdentifier("clubOps.customers.empty")
            }
            ForEach(list.rows) { row in
                NavigationLink { destination(row.id) } label: {
                    ClubOpsCustomerRowView(row: row, showsSeparator: row.id != list.rows.last?.id)
                }
                    .accessibilityIdentifier("club.gov.route.customer")
                    .onAppear {
                        guard row.id == list.rows.last?.id, pager.hasMore, !pager.failed else { return }
                        Task { await pager.loadMore(readPage) }
                    }
            }
            if pager.loadingMore {
                ProgressView { Text("cy.state.loading") }.frame(maxWidth: .infinity).accessibilityIdentifier("clubOps.customers.loadingMore")
            } else if pager.failed {
                Button { Task { await pager.loadMore(readPage) } } label: {
                    Text("clubOps.customers.loadMoreFailed", tableName: "ClubOpsCustomer").frame(maxWidth: .infinity)
                }
                .buttonStyle(.cy(.text))
                .accessibilityIdentifier("clubOps.customers.loadMoreRetry")
            }
        } header: {
            // MP .cus-count: a statistic in label size, not a section heading (`N 位 · 本月新增 N`).
            Text("clubOps.customers.count \(list.total) \(list.monthNew)", tableName: "ClubOpsCustomer")
                .cyText(.label, monospacedDigit: true)
                .foregroundStyle(CYDS.Tone.text3)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("clubOps.customers.count")
        }
    }
}

struct ClubOpsCustomerRowView: View {
    let row: ClubOpsCustomerRow
    /// MP `.cus-row:last-child .cus-body` drops the hairline on the last row.
    var showsSeparator = false
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        // MP .cus-row: 40pt avatar, name + plain 备注 chip, meta, sub, then the thin › (cy-icon slide-arrow).
        let stack = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYDS.Space.x2))
            : AnyLayout(HStackLayout(alignment: .top, spacing: CYDS.Space.x3))
        stack {
            // cy-avatar size 80: initial when a name exists, images/d_profile.png only with no name.
            ClubMPAvatar(url: row.avatar.flatMap(URL.init(string:)), name: row.displayName ?? "", size: .md, usesDefaultFace: false)
                .padding(.top, CYDS.Space.x1)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x1) {
                    if let name = row.displayName {
                        Text(verbatim: name)
                            .cyText(.cardTitle, weight: .bold)
                            .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("club.gov.fact.displayName")
                    } else {
                        Text("clubOps.customers.noName", tableName: "ClubOpsCustomer")
                            .cyText(.cardTitle, weight: .bold)
                            .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if row.hasRemark {
                        Text("clubOps.customers.remarkBadge", tableName: "ClubOpsCustomer")
                            .cyText(.micro)
                            .foregroundStyle(CYDS.Tone.text3)
                            .padding(.horizontal, CYDS.Space.x1)
                            .padding(.vertical, CYDS.Space.x1)
                            .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
                    }
                }
                meta
                    .cyText(.label, monospacedDigit: true)
                    .foregroundStyle(CYDS.Tone.text3)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                    .fixedSize(horizontal: false, vertical: true)
                if let sub = row.subText {
                    Text(verbatim: sub)
                        .cyText(.label)
                        .foregroundStyle(CYDS.Tone.text3)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.right")
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.text3)
                .padding(.top, typeSize.isAccessibilitySize ? 0 : CYDS.Space.x3)
                .accessibilityHidden(true)
        }
        .padding(.vertical, CYDS.Space.x2)
        .overlay(alignment: .bottom) {
            if showsSeparator {
                    Rectangle()
                    .fill(CYDS.Tone.hairline)
                    .frame(height: CYDS.Size.hairline)
                    .padding(.leading, typeSize.isAccessibilitySize ? 0 : CYAvatarSize.md.rawValue + CYDS.Space.x3)
            }
        }
        .accessibilityElement(children: .combine)
    }
    @ViewBuilder private var meta: some View {
        switch row.meta {
        case .pending(let count, let topic):
            if let topic { Text("clubOps.customers.metaPendingTopic \(count) \(topic)", tableName: "ClubOpsCustomer") }
            else { Text("clubOps.customers.metaPending \(count)", tableName: "ClubOpsCustomer") }
        case .verified(let count, let day):
            if let day { Text("clubOps.customers.metaVerifiedDay \(count) \(day)", tableName: "ClubOpsCustomer") }
            else { Text("clubOps.customers.metaVerified \(count)", tableName: "ClubOpsCustomer") }
        }
    }
}

@MainActor struct ClubOpsCustomerDetailContent: View {
    let detail: ClubOpsCustomerDetailPresentation
    /// Core page projection. Nil keeps the presentation integers. Unknown counts are an em dash.
    var page: ClubCustomerDetailPage? = nil
    /// Non-nil only when the existing history-topic route accepts this exact returned record.
    let topicAction: (ClubOpsCustomerRecord) -> (id: Int, open: () -> Void)?
    /// CLB-customer-detail-04 (MP wxml:82-118): owns the 标签与备注 section when the viewer can edit, so the editor can
    /// replace the card in place and the heading can read 编辑标签与备注 with 取消 beside it. Receives the read-only rows.
    let editSection: ((AnyView) -> AnyView)?
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .headline) private var avatarSide: CGFloat = 56
    @ViewBuilder private var avatarView: some View {
        // CLB-customer-detail-02 (parity r2): the customer's own avatar; the generated art is only the fallback.
        if let url = detail.avatar.flatMap(URL.init(string:)), url.scheme?.lowercased() == "https" {
            CYAvatarView(url: url, name: detail.displayName ?? "—", size: .lg)
                .accessibilityHidden(true)
        } else {
            // Round 2 MP asset: MP cy-avatar shows the initial for a named customer and images/d_profile.png
            // otherwise; the generated cover art is gone.
            ClubMPAvatar(url: nil, name: detail.displayName ?? "", size: .lg, usesDefaultFace: false)
                .accessibilityHidden(true)
        }
    }
    var body: some View {
        Group {
            Section {
                let stack = typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYDS.Space.x2))
                    : AnyLayout(HStackLayout(alignment: .top, spacing: CYDS.Space.x3))
                stack {
                    if typeSize.isAccessibilitySize { avatarView }
                    VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                        // MP wxml:22-27: the customer's name is the L1 title; the 112rpx avatar sits at the top right.
                        // The navigation bar keeps the short page-type title 客户. The interaction line is not part of that title.
                        if let name = detail.displayName {
                            Text(verbatim: name)
                                .cyText(.pageTitle)
                                .fixedSize(horizontal: false, vertical: true)
                                .accessibilityAddTraits(.isHeader)
                                .accessibilityIdentifier("club.gov.fact.displayName")
                        } else {
                            Text("clubOps.customers.noName", tableName: "ClubOpsCustomer")
                                .cyText(.pageTitle)
                                .fixedSize(horizontal: false, vertical: true)
                                .accessibilityAddTraits(.isHeader)
                        }
                        interaction
                            .cyText(.label)
                            .foregroundStyle(CYDS.Tone.text3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if !typeSize.isAccessibilitySize { avatarView }
                }
                // MP wxml:30-34: 累计实付 sits above the data-xl amount. A withheld amount is 无查看权限, never ¥0.
                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                    Text("clubOps.customer.paidAmount", tableName: "ClubOpsCustomer")
                        .cyText(.label)
                        .foregroundStyle(CYDS.Tone.text3)
                    if let text = paidText {
                        Text(verbatim: text)
                            .cyText(.dataXL)
                            .foregroundStyle(CYDS.Tone.text)
                            .fixedSize(horizontal: false, vertical: true)
                    } else {
                        Text("clubOps.customer.amountHidden", tableName: "ClubOpsCustomer")
                            .cyText(.sectionTitle, weight: .bold)
                            .foregroundStyle(CYDS.Tone.text3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.top, CYDS.Space.x4)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("clubOps.customer.paidAmount")
                if let phone = detail.phoneText {
                    HStack(spacing: CYDS.Space.x2) {
                        Text(verbatim: phone)
                            .cyText(.label, monospacedDigit: true)
                            .foregroundStyle(CYDS.Tone.text3)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        // Call control only when the server grants phoneCallable.
                        if let url = ClubPhoneCall.url(phoneText: phone, callable: detail.phoneCallable) {
                            ClubPhoneCallButton(url: url, name: detail.displayName)
                        }
                    }
                    .padding(.top, CYDS.Space.x2)
                }
            }
            Section {
                // MP wxml:43-57: three tiles, number above the label (到店次数 / 待核销 / 已退款).
                let tiles = typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYDS.Space.x3))
                    : AnyLayout(HStackLayout(alignment: .top, spacing: CYDS.Space.x3))
                tiles {
                    ClubOpsCustomerMetricTile(value: page?.metrics?.arrived ?? .known(detail.arrivedCount), label: "clubOps.customer.arrived")
                    ClubOpsCustomerMetricTile(value: page?.metrics?.pending ?? .known(detail.pendingCount), label: "clubOps.customer.pending")
                    ClubOpsCustomerMetricTile(value: page?.metrics?.refunded ?? .known(detail.refundedCount), label: "clubOps.customer.refunded")
                }
            } header: { ClubOpsCustomerHeading("clubOps.customer.overview") }
            Section {
                if detail.records.isEmpty {
                    // MP wxml:80 cy-empty with no kind, plus .cd-record-empty dashed box: title only, no glyph.
                    Text("clubOps.customer.recordsEmpty", tableName: "ClubOpsCustomer")
                        .cyText(.body)
                        .foregroundStyle(CYDS.Tone.text2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(CYDS.Space.x4)
                        .overlay {
                            RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                                .strokeBorder(CYColor.borderStrong, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                        }
                        .accessibilityIdentifier("clubOps.customer.recordsEmpty")
                } else {
                    VStack(spacing: CYDS.Space.x3) {
                        ForEach(detail.records) { record in
                            if let action = topicAction(record) {
                                Button(action: action.open) { ClubOpsCustomerRecordRow(record: record) }
                                    .accessibilityIdentifier("club.gov.customer.topic.\(action.id)")
                            } else { ClubOpsCustomerRecordRow(record: record) }
                        }
                    }
                }
            } header: { ClubOpsCustomerHeading("clubOps.customer.records") }
            if detail.canEdit, let editSection {
                editSection(AnyView(tagsAndRemarkRows))
            } else {
                Section {
                    tagsAndRemarkRows
                } header: { ClubOpsCustomerHeading("clubOps.customer.tagsAndRemark") }
            }
        }
        .padding(.horizontal, CYDS.Space.pageX)
    }
    @ViewBuilder private var tagsAndRemarkRows: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            if !detail.tags.isEmpty {
                ClubOpsTagFlow(tags: detail.tags)
            }
            if let remark = detail.remark {
                Text("clubOps.customer.remark \(remark)", tableName: "ClubOpsCustomer")
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text3)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("clubOps.customer.noRemark", tableName: "ClubOpsCustomer")
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, CYDS.Space.x3)
        .padding(.horizontal, CYDS.Space.x4)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
    }
    /// Withheld stays the permission sentence. Unknown is the page model's em dash, never 0.
    /// The presentation already applied trimMoney (whole yuan, two decimals only when the amount is not whole).
    private var paidText: String? {
        if let paid = page?.paidAmount { return paid.displayText }
        return detail.paidAmountText
    }
    @ViewBuilder private var interaction: some View {
        // MP view-model interactionText: 最近互动 M月D日, plus · remark when one exists. No day paints 尚未发生互动.
        if let day = detail.lastInteraction {
            if let remark = detail.remark {
                Text("clubOps.customer.interactionRemark \(day.month) \(day.day) \(remark)", tableName: "ClubOpsCustomer")
            } else {
                Text("clubOps.customer.interaction \(day.month) \(day.day)", tableName: "ClubOpsCustomer")
            }
        } else { Text("clubOps.customer.noInteraction", tableName: "ClubOpsCustomer") }
    }
}

struct ClubOpsCustomerHeading: View {
    let key: String
    init(_ key: String) { self.key = key }
    var body: some View {
        // MP .cd-section: label size, medium weight, tertiary. Not a page heading.
        Text(LocalizedStringKey(key), tableName: "ClubOpsCustomer")
            .cyText(.label)
            .foregroundStyle(CYDS.Tone.text3)
            .accessibilityAddTraits(.isHeader)
    }
}

struct ClubOpsCustomerMetricTile: View {
    let value: ClubCustomerDetailCount
    let label: LocalizedStringKey
    var body: some View {
        // MP .cd-stat: number, then the label, on a subtle surface. Unknown stays the em dash; a literal 0 stays 0.
        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
            Text(verbatim: value.displayText)
                .cyText(.numericTitle, weight: .bold)
                .foregroundStyle(CYDS.Tone.text)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(label, tableName: "ClubOpsCustomer")
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.text3)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, CYDS.Space.x4)
        .padding(.horizontal, CYDS.Space.x3)
        .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

struct ClubOpsCustomerRecordRow: View {
    let record: ClubOpsCustomerRecord
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        let stack = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYDS.Space.x2))
            : AnyLayout(HStackLayout(alignment: .center, spacing: CYDS.Space.x2))
        stack {
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                // MP dayOf / monthOf paint a blank when the date does not parse, not an em dash.
                if let day {
                    Text(day, format: .number)
                        .cyText(.numericTitle, weight: .bold)
                        .foregroundStyle(CYDS.Tone.text)
                }
                if let month = record.month {
                    Text("clubOps.customer.month \(month)", tableName: "ClubOpsCustomer")
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text3)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(minWidth: 46, alignment: .leading)
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                if let title = record.title {
                    Text(verbatim: title)
                        .cyText(.cardTitle, weight: .medium)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text("clubOps.customer.untitled", tableName: "ClubOpsCustomer")
                        .cyText(.cardTitle, weight: .medium)
                        .fixedSize(horizontal: false, vertical: true)
                }
                // MP wxml:71-73: status and 「 · 查看活动」 share one line on every record. The words carry the status.
                HStack(spacing: 0) {
                    Text(LocalizedStringKey(record.status.localizationKey), tableName: "ClubOpsCustomer")
                        .foregroundStyle(statusColor)
                    Text("clubOps.customer.viewTopic", tableName: "ClubOpsCustomer")
                        .foregroundStyle(CYDS.Tone.text3)
                }
                .cyText(.caption)
                .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            // MP record card uses arrow-right on every row, distinct from the list row's thin chevron.
            // The host wraps a row in a button only when the returned topic is one this app can open.
            Image(systemName: "arrow.right")
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.text3)
                .accessibilityHidden(true)
        }
        .padding(.vertical, CYDS.Space.x3)
        .padding(.horizontal, CYDS.Space.x4)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        .foregroundStyle(CYDS.Tone.text)
        // G6-a11y: one stop per record (day, month, title, status) also when the row is not a link.
        .accessibilityElement(children: .combine)
    }
    private var day: Int? { record.day }
    private var statusColor: Color {
        switch record.status {
        case .verified: return CYDS.Tone.success
        case .pending, .contacted: return CYDS.Tone.warning
        case .refunded: return CYDS.Tone.danger
        case .cancelled, .registered: return CYDS.Tone.text3
        }
    }
}

struct ClubOpsTagFlow: View {
    let tags: [String]
    var removable: ((Int) -> Void)? = nil
    var body: some View {
        // MP .cd-tags: plain text chips that wrap. An editable chip shows × and removes that tag.
        ClubR1WrapLayout(spacing: CYDS.Space.x2) {
            ForEach(Array(tags.enumerated()), id: \.offset) { index, tag in
                if let removable {
                    Button { removable(index) } label: {
                        HStack(spacing: CYDS.Space.x1) {
                            Text(verbatim: tag)
                            Text(verbatim: "×").accessibilityHidden(true)
                        }
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text3)
                        .padding(.horizontal, CYDS.Space.x2)
                        .padding(.vertical, CYDS.Space.x1)
                        .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
                        .frame(minWidth: CYDS.Size.touch, minHeight: CYDS.Size.touch)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("clubOps.customer.removeTag \(tag)", tableName: "ClubOpsCustomer"))
                    .accessibilityIdentifier("clubOps.customer.removeTag.\(index)")
                } else {
                    Text(verbatim: tag)
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text3)
                        .padding(.horizontal, CYDS.Space.x2)
                        .padding(.vertical, CYDS.Space.x1)
                        .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
                        .accessibilityLabel(Text(verbatim: tag))
                }
            }
        }
    }
}

/// Inline chip editor for saveCustomer. It edits the existing draft text fields only.
struct ClubOpsCustomerTagRemarkEditor: View {
    @Binding var tagsText: String
    @Binding var remark: String
    @State private var input = ""
    @State private var issue: ClubOpsCustomerTagRemarkDraft.Issue?
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        let draft = ClubOpsCustomerTagRemarkDraft(tagsText: tagsText)
        // MP customer-detail wxml:100-117: × chips, the add field, 添加, then the remark field.
        // 保存 and 取消 stay on the host that owns the section heading.
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            if !draft.tags.isEmpty {
                ClubOpsTagFlow(tags: draft.tags) { index in
                    var next = ClubOpsCustomerTagRemarkDraft(tagsText: tagsText)
                    next.remove(at: index)
                    tagsText = next.tagsText
                    issue = nil
                }
            }
            let composer = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYDS.Space.x2))
                : AnyLayout(HStackLayout(alignment: .center, spacing: CYDS.Space.x2))
            composer {
                TextField(text: $input) { Text("clubOps.customer.tagPlaceholder", tableName: "ClubOpsCustomer") }
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .onSubmit(add)
                    .submitLabel(.done)
                    .modifier(ClubPP2FieldChrome())
                    .accessibilityIdentifier("club.gov.input.tags")
                Button(action: add) {
                    Text("clubOps.customer.addTag", tableName: "ClubOpsCustomer")
                        .frame(maxWidth: typeSize.isAccessibilitySize ? .infinity : nil)
                }
                .buttonStyle(.cy(.secondary, fullWidth: typeSize.isAccessibilitySize))
                .disabled(input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .accessibilityIdentifier("clubOps.customer.addTag")
            }
            TextField(text: $remark, axis: .vertical) { Text("clubOps.customer.remarkPlaceholder", tableName: "ClubOpsCustomer") }
                .lineLimit(3...6)
                .modifier(ClubPP2FieldChrome(multiline: true))
                .accessibilityIdentifier("club.gov.input.remark")
            if let current = issue ?? ClubOpsCustomerTagRemarkDraft.issue(tagsText: tagsText, remark: remark) {
                Text(LocalizedStringKey(current.localizationKey), tableName: "ClubOpsCustomer")
                    .cyText(.meta)
                    .foregroundStyle(CYColor.dangerText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("clubOps.customer.draftIssue")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    private func add() {
        var draft = ClubOpsCustomerTagRemarkDraft(tagsText: tagsText)
        if let problem = draft.add(input) { issue = problem; return }
        tagsText = draft.tagsText; input = ""; issue = nil
    }
}

/// 44 pt tel: link shared by customer and check-in detail (CLB-customer-detail-01, CLB-checkin-detail-02).
struct ClubPhoneCallButton: View {
    let url: URL
    let name: String?
    var body: some View {
        Link(destination: url) {
            Image(systemName: "phone.fill")
                .imageScale(.medium)
                .frame(width: CYSpacing.minTouchTarget, height: CYSpacing.minTouchTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("club.phoneCall.label \(name ?? "—")"))
        .accessibilityIdentifier("club.phoneCall")
    }
}
