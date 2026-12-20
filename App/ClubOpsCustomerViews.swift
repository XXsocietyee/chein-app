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
                .foregroundStyle(CYColor.textPlaceholder)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("clubOps.customers.count")
        }
    }
}

/// vf 12-11: MP customers `.cus-chips` — a horizontal row of pill chips (68rpx visual, 88rpx hit, 28rpx side padding,
/// 20rpx apart, page-x inset). Off = `--cy-color-bg-interactive` + primary text; on = action-primary fill + ink.
/// Label size 500. Drop-in for the host's segmented `Picker` (same keys, same identifiers, same binding).
struct ClubOpsCustomerFilterChips: View {
    @Binding var selection: String
    static let filters = ["all", "repeat", "new", "remark"]
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: ClubMP.rpx(20)) {
                ForEach(Self.filters, id: \.self) { value in
                    let on = selection == value
                    Button {
                        guard selection != value else { return }
                        selection = value
                        CYHaptics.selection.play()
                    } label: {
                        Text(LocalizedStringKey("club.gov.filter." + value))
                            .cyText(.label, weight: .medium)
                            .foregroundStyle(on ? CYColor.actionPrimaryFg : CYColor.textPrimary)
                            .padding(.horizontal, ClubMP.rpx(28))
                            .frame(minHeight: ClubMP.rpx(68))
                            .background(on ? CYColor.actionPrimaryBg : CYColor.bgInteractive, in: Capsule())
                            .frame(minHeight: max(CYDS.Size.touch, ClubMP.rpx(88)))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(CYListRowButtonStyle())
                    .accessibilityAddTraits(on ? .isSelected : [])
                    .accessibilityIdentifier("club.gov.customers.filter." + value)
                }
            }
            .padding(.horizontal, CYDS.Space.pageX)
        }
    }
}

struct ClubOpsCustomerRowView: View {
    let row: ClubOpsCustomerRow
    /// MP `.cus-row:last-child .cus-body` drops the hairline on the last row.
    var showsSeparator = false
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        // MP .cus-row: 80rpx avatar, name + plain 备注 chip, meta, sub, then the thin › (cy-icon slide-arrow).
        // vf 12-11: the row carries no vertical padding of its own; the host stack's 32rpx gap is the MP
        // body bottom pad (space-3) + the next row's top inset (space-1), and the hairline sits space-3 under the text.
        let stack = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYDS.Space.x2))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 0))
        stack {
            // cy-avatar size 80: initial when a name exists, images/d_profile.png only with no name.
            // MP .cus-body margin-left space-3.
            ClubMPAvatar(url: row.avatar.flatMap(URL.init(string:)), name: row.displayName ?? "", size: .md, usesDefaultFace: false)
                .padding(.trailing, typeSize.isAccessibilitySize ? 0 : CYDS.Space.x3)
                .accessibilityHidden(true)
            // MP .cus-meta / .cus-sub: margin-top space-1-5 (12rpx) under the name line.
            VStack(alignment: .leading, spacing: ClubMP.rpx(12)) {
                // MP .cus-nameline: gap space-1-5 between the name and 备注.
                HStack(alignment: .center, spacing: ClubMP.rpx(12)) {
                    if let name = row.displayName {
                        Text(verbatim: name)
                            .cyText(.cardTitle, weight: .bold)
                            .foregroundStyle(CYColor.textPrimary)
                            .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("club.gov.fact.displayName")
                    } else {
                        Text("clubOps.customers.noName", tableName: "ClubOpsCustomer")
                            .cyText(.cardTitle, weight: .bold)
                            .foregroundStyle(CYColor.textPrimary)
                            .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if row.hasRemark {
                        // MP .cus-remarktag: 2rpx × space-1 padding, radius-sm (16rpx), bg-raised, tertiary micro text.
                        Text("clubOps.customers.remarkBadge", tableName: "ClubOpsCustomer")
                            .cyText(.micro, weight: .regular)
                            .foregroundStyle(CYColor.textTertiary)
                            .padding(.horizontal, CYDS.Space.x1)
                            .padding(.vertical, ClubMP.rpx(2))
                            .background(CYColor.bgRaised, in: RoundedRectangle(cornerRadius: ClubMP.rpx(16), style: .continuous))
                    }
                }
                meta
                    .cyText(.label, weight: .regular, monospacedDigit: true)
                    .foregroundStyle(CYColor.textPlaceholder)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                    .fixedSize(horizontal: false, vertical: true)
                if let sub = row.subText {
                    Text(verbatim: sub)
                        .cyText(.label, weight: .regular)
                        .foregroundStyle(CYColor.textPlaceholder)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            // MP .cus-chevron: 28rpx, margin space-2-5 top / space-2 left, placeholder colour.
            Image(systemName: "chevron.right")
                .cyText(.caption)
                .foregroundStyle(CYColor.textPlaceholder)
                .padding(.top, typeSize.isAccessibilitySize ? 0 : ClubMP.rpx(20))
                .padding(.leading, typeSize.isAccessibilitySize ? 0 : CYDS.Space.x2)
                .accessibilityHidden(true)
        }
        .contentShape(Rectangle())
        .overlay(alignment: .bottom) {
            if showsSeparator {
                // MP .cus-body border-bottom: 2rpx border-subtle from the avatar's right edge, space-3 under the text.
                Rectangle()
                    .fill(CYColor.borderSubtle)
                    .frame(height: max(CYDS.Size.hairline, ClubMP.rpx(2)))
                    .padding(.leading, typeSize.isAccessibilitySize ? 0 : CYAvatarSize.md.rawValue + CYDS.Space.x3)
                    .offset(y: CYDS.Space.x3)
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
    /// Owner decision #30 / #43: roster phone is owner-only.
    var showsPersonalData: Bool = false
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
                // vf 12-11: one block so the MP offsets (amount space-4, phone 12rpx) are not widened by the host stack gap.
                VStack(alignment: .leading, spacing: 0) {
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
                        // MP .cd-last: label size, placeholder colour.
                        interaction
                            .cyText(.label, weight: .regular)
                            .foregroundStyle(CYColor.textPlaceholder)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if !typeSize.isAccessibilitySize { avatarView }
                }
                // MP wxml:30-34: 累计实付 sits above the data-xl amount. A withheld amount is 无查看权限, never ¥0.
                // MP .cd-amount-label (label, placeholder) then .cd-amount-value 12rpx below (data-xl 64rpx, 700).
                VStack(alignment: .leading, spacing: ClubMP.rpx(12)) {
                    Text("clubOps.customer.paidAmount", tableName: "ClubOpsCustomer")
                        .cyText(.label, weight: .regular)
                        .foregroundStyle(CYColor.textPlaceholder)
                    if let text = paidText {
                        Text(verbatim: text)
                            .cyText(.dataXL, weight: .bold)
                            .foregroundStyle(CYColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    } else {
                        // MP .cd-amount-value--locked: font-title (36rpx), placeholder colour.
                        Text("clubOps.customer.amountHidden", tableName: "ClubOpsCustomer")
                            .cyText(.sectionTitle, weight: .bold)
                            .foregroundStyle(CYColor.textPlaceholder)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.top, CYDS.Space.x4)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("clubOps.customer.paidAmount")
                if showsPersonalData, let phone = detail.phoneText {
                    HStack(spacing: CYDS.Space.x2) {
                        // MP .cd-phone: label, placeholder colour, 12rpx under the amount.
                        Text(verbatim: phone)
                            .cyText(.label, weight: .regular, monospacedDigit: true)
                            .foregroundStyle(CYColor.textPlaceholder)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        // Call control only when the server grants phoneCallable.
                        if let url = ClubPhoneCall.url(phoneText: phone, callable: detail.phoneCallable) {
                            ClubPhoneCallButton(url: url, name: detail.displayName)
                        }
                    }
                    .padding(.top, ClubMP.rpx(12))
                }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            ClubOpsCustomerSectionBlock("clubOps.customer.overview") {
                // MP wxml:43-57: three tiles, number above the label (到店次数 / 待核销 / 已退款); .cd-stats gap space-2-5.
                let tiles = typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: ClubMP.rpx(20)))
                    : AnyLayout(HStackLayout(alignment: .top, spacing: ClubMP.rpx(20)))
                tiles {
                    ClubOpsCustomerMetricTile(value: page?.metrics?.arrived ?? .known(detail.arrivedCount), label: "clubOps.customer.arrived")
                    ClubOpsCustomerMetricTile(value: page?.metrics?.pending ?? .known(detail.pendingCount), label: "clubOps.customer.pending")
                    ClubOpsCustomerMetricTile(value: page?.metrics?.refunded ?? .known(detail.refundedCount), label: "clubOps.customer.refunded")
                }
            }
            ClubOpsCustomerSectionBlock("clubOps.customer.records") {
                if detail.records.isEmpty {
                    // MP wxml:80 cy-empty with no kind, plus .cd-record-empty dashed box: title only, no glyph.
                    // cy-empty title: centred body-size line in the 2rpx dashed border-strong box (radius-lg).
                    Text("clubOps.customer.recordsEmpty", tableName: "ClubOpsCustomer")
                        .cyText(.body)
                        .foregroundStyle(CYColor.textSecondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(CYDS.Space.x6)
                        .overlay {
                            RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                                .strokeBorder(CYColor.borderStrong, style: StrokeStyle(lineWidth: max(CYDS.Size.hairline, ClubMP.rpx(2)), dash: [4, 3]))
                        }
                        .accessibilityIdentifier("clubOps.customer.recordsEmpty")
                } else {
                    // MP .cd-record + .cd-record: 20rpx (space-2-5).
                    VStack(spacing: ClubMP.rpx(20)) {
                        ForEach(detail.records) { record in
                            if let action = topicAction(record) {
                                Button(action: action.open) { ClubOpsCustomerRecordRow(record: record) }
                                    .accessibilityIdentifier("club.gov.customer.topic.\(action.id)")
                            } else { ClubOpsCustomerRecordRow(record: record) }
                        }
                    }
                }
            }
            if detail.canEdit, let editSection {
                editSection(AnyView(tagsAndRemarkRows))
            } else {
                ClubOpsCustomerSectionBlock("clubOps.customer.tagsAndRemark") {
                    tagsAndRemarkRows
                }
            }
        }
        .padding(.horizontal, CYDS.Space.pageX)
    }
    @ViewBuilder private var tagsAndRemarkRows: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            if !detail.tags.isEmpty {
                ClubOpsTagFlow(tags: detail.tags)
            }
            // MP .cd-remark: caption, tertiary.
            if let remark = detail.remark {
                Text("clubOps.customer.remark \(remark)", tableName: "ClubOpsCustomer")
                    .cyText(.caption)
                    .foregroundStyle(CYColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("clubOps.customer.noRemark", tableName: "ClubOpsCustomer")
                    .cyText(.caption)
                    .foregroundStyle(CYColor.textTertiary)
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
            .cyText(.label, weight: .medium)
            .foregroundStyle(CYColor.textTertiary)
            .accessibilityAddTraits(.isHeader)
    }
}

/// vf 12-11: MP `.cd-section` block on the customer detail page: the heading sits space-5 (48rpx) under the block
/// above and space-2 (16rpx) over its content. The host lays the page out in a stack with a space-4 gap, so the block
/// adds only the difference on top.
struct ClubOpsCustomerSectionBlock<Content: View>: View {
    let key: String
    let content: Content
    init(_ key: String, @ViewBuilder content: () -> Content) {
        self.key = key
        self.content = content()
    }
    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            ClubOpsCustomerHeading(key)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, max(0, ClubMP.rpx(48) - CYDS.Space.x4))
    }
}

struct ClubOpsCustomerMetricTile: View {
    let value: ClubCustomerDetailCount
    let label: LocalizedStringKey
    var body: some View {
        // MP .cd-stat: number, then the label, on a subtle surface. Unknown stays the em dash; a literal 0 stays 0.
        // vf 12-11: .cd-stat-num sheet-title (44rpx) 700 primary, .cd-stat-label caption placeholder space-1 below;
        // tile padding space-3-5 (28rpx) × space-3, radius-lg, bg surface-subtle.
        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
            Text(verbatim: value.displayText)
                .cyText(.sheetTitle, weight: .bold, monospacedDigit: true)
                .foregroundStyle(CYColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(label, tableName: "ClubOpsCustomer")
                .cyText(.caption)
                .foregroundStyle(CYColor.textPlaceholder)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, ClubMP.rpx(28))
        .padding(.horizontal, CYDS.Space.x3)
        .background(CYColor.bgSurfaceSubtle, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

struct ClubOpsCustomerRecordRow: View {
    let record: ClubOpsCustomerRecord
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        let stack = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYDS.Space.x2))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 0))
        stack {
            // MP .cd-record-date: 92rpx column; day font-title (36rpx) 700, month caption placeholder space-1 below.
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                // MP dayOf / monthOf paint a blank when the date does not parse, not an em dash.
                if let day {
                    Text(day, format: .number)
                        .cyText(.sectionTitle, weight: .bold, monospacedDigit: true)
                        .foregroundStyle(CYColor.textPrimary)
                }
                if let month = record.month {
                    Text("clubOps.customer.month \(month)", tableName: "ClubOpsCustomer")
                        .cyText(.caption)
                        .foregroundStyle(CYColor.textPlaceholder)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(minWidth: ClubMP.rpx(92), alignment: .leading)
            // MP .cd-record-sub: 12rpx under the title.
            VStack(alignment: .leading, spacing: ClubMP.rpx(12)) {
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
                        .foregroundStyle(CYColor.textPlaceholder)
                }
                .cyText(.caption)
                .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            // MP record card uses arrow-right on every row, distinct from the list row's thin chevron.
            // The host wraps a row in a button only when the returned topic is one this app can open.
            // MP .cd-record-arrow: 28rpx, margin-left space-2, placeholder colour.
            Image(systemName: "arrow.right")
                .cyText(.caption)
                .foregroundStyle(CYColor.textPlaceholder)
                .padding(.leading, typeSize.isAccessibilitySize ? 0 : CYDS.Space.x2)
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
        case .cancelled, .registered: return CYColor.textPlaceholder
        }
    }
}

struct ClubOpsTagFlow: View {
    let tags: [String]
    var removable: ((Int) -> Void)? = nil
    var body: some View {
        // MP .cd-tags: plain text chips that wrap (gap space-1-5). An editable chip shows × and removes that tag.
        // .cd-tag: padding space-1 × space-2-5, radius-sm (16rpx), bg-raised, caption tertiary; × at label size.
        ClubR1WrapLayout(spacing: ClubMP.rpx(12)) {
            ForEach(Array(tags.enumerated()), id: \.offset) { index, tag in
                if let removable {
                    Button { removable(index) } label: {
                        HStack(spacing: CYDS.Space.x1) {
                            Text(verbatim: tag).cyText(.caption)
                            Text(verbatim: "×").cyText(.label, weight: .regular).accessibilityHidden(true)
                        }
                        .foregroundStyle(CYColor.textTertiary)
                        .padding(.horizontal, ClubMP.rpx(20))
                        .padding(.vertical, CYDS.Space.x1)
                        .background(CYColor.bgRaised, in: RoundedRectangle(cornerRadius: ClubMP.rpx(16), style: .continuous))
                        .frame(minWidth: CYDS.Size.touch, minHeight: CYDS.Size.touch)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("clubOps.customer.removeTag \(tag)", tableName: "ClubOpsCustomer"))
                    .accessibilityIdentifier("clubOps.customer.removeTag.\(index)")
                } else {
                    Text(verbatim: tag)
                        .cyText(.caption)
                        .foregroundStyle(CYColor.textTertiary)
                        .padding(.horizontal, ClubMP.rpx(20))
                        .padding(.vertical, CYDS.Space.x1)
                        .background(CYColor.bgRaised, in: RoundedRectangle(cornerRadius: ClubMP.rpx(16), style: .continuous))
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
                // MP .cd-input: btn-h-sm (64rpx) high, space-3 side padding, radius-md, bg-raised, body text.
                TextField(text: $input) { Text("clubOps.customer.tagPlaceholder", tableName: "ClubOpsCustomer") }
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .onSubmit(add)
                    .submitLabel(.done)
                    .modifier(ClubMPFieldChrome(minHeight: ClubMP.rpx(64), horizontal: CYDS.Space.x3, vertical: 0,
                                                radius: CYDS.Radius.inner, fill: CYColor.bgRaised))
                    .accessibilityIdentifier("club.gov.input.tags")
                // MP .cd-add-btn: 64rpx pill (88rpx hit) — the shared small text pill.
                CYTextPill("clubOps.customer.addTag", action: add)
                    .disabled(input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .accessibilityIdentifier("clubOps.customer.addTag")
            }
            // MP .cd-textarea: 160rpx high, space-3 padding, radius-md, bg-raised, body text.
            TextField(text: $remark, axis: .vertical) { Text("clubOps.customer.remarkPlaceholder", tableName: "ClubOpsCustomer") }
                .lineLimit(3...6)
                .modifier(ClubMPFieldChrome(minHeight: ClubMP.rpx(160), horizontal: CYDS.Space.x3, vertical: CYDS.Space.x3,
                                            radius: CYDS.Radius.inner, fill: CYColor.bgRaised, multiline: true))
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
