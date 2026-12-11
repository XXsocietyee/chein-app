import SwiftUI

/// Signed-in order support for one order opened from the existing list.
/// The page calls SupportLookupEntry. It does not own an audit store.
struct ProfileOrderSupportLookup {
    var entry: SupportLookupEntry
    var currentProjection: SupportCurrentProjection?
}

@MainActor
struct ProfileOrdersView: View {
    let reader: any ProfileReading
    var lifecycleCoordinator: OrderLifecycleCoordinator? = nil
    var mediaScope: UUID = UUID()
    var makeExternalMaps: (@MainActor () -> PlatformExternalMaps)? = nil
    var ticketReader: (any TicketWalletReading)? = nil
    /// Source 去发现城市路线 CTA. Nil (the default) renders no CTA and never navigates.
    var discoverRoutes: (@MainActor () -> Void)? = nil
    /// Inert unless the root TabView installed it; mirrors the source switchTab to the home page.
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    var orderSupport: ProfileOrderSupportLookup? = nil
    /// MP 登录 on the signed-out state. Nil keeps the state without a button.
    var onSignIn: (() -> Void)? = nil
    @State private var filterSelection = ProfileOrderFilterSelection()
    /// G-052: local search text; matches only rows already read, never sends a request.
    @State private var orderQuery = ""
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var payButtonsTypeSize
    @Environment(\.locale) private var rowLocale
    @Environment(\.openURL) private var rowOpenURL
    private var payButtonsLayout: AnyLayout {
        payButtonsTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .trailing, spacing: 8)) : AnyLayout(HStackLayout(spacing: 12))
    }
    @State private var orderEntry: SupportLookupEntry?
    @State private var lookedUpOrderID: Int64?
    /// Pages after the first `orderHistory` page. The first page stays on `ProfileReadScreen`.
    @State private var appendedOrders: [ProfileOrder] = []
    @State private var nextHistoryPage = 2
    @State private var historyMore = false
    @State private var historyLoading = false
    /// The last next-page read failed. The page number stays, and the sentinel does not fire again by itself.
    @State private var historyPageFailed = false
    @State private var historyGeneration = 0
    /// R7-MEM-16-1: the order whose card 取消订单 / 取消报名 opened the cancel sheet.
    @State private var cardExit: ProfileOrderCardExit?
    /// Gap #28: bumped when the order card sheet closes, so cancel / cancel-refund / re-pay show at once.
    @State private var ordersReloadToken = 0
    /// R7-MEM-16-1: MP index.wxml:84-90 shows 取消订单 on unpaid cards and 取消报名 on free registered cards.
    /// fix-r10: money is on in Release, so the card also shows 立即支付 (unpaid) and 取消并退款 (paid, refundable)
    /// like the MP, each while its own money switch is on. Both open the same lifecycle sheet, which owns the pay
    /// section and the reviewed refund confirm.
    @ViewBuilder private func cardExitButton(_ order: ProfileOrder) -> some View {
        if let lifecycleCoordinator,
           lifecycleCoordinator.hasReviewedWriter || lifecycleCoordinator.canDispatch || lifecycleCoordinator.canSimulate {
            if order.cardPayNowShown {
                Button { cardExit = ProfileOrderCardExit(id: order.id) } label: {
                    Label("profile.orderExit.payNow", systemImage: "creditcard")
                }
                .tint(CYColor.brand)
                .accessibilityIdentifier("profile.order.cardPay.\(order.id)")
            }
            if let key = order.cardExitKey {
                Button(role: .destructive) { cardExit = ProfileOrderCardExit(id: order.id) } label: {
                    Label(LocalizedStringKey(key), systemImage: "xmark.circle")
                }
                .accessibilityIdentifier("profile.order.cardExit.\(order.id)")
            }
        }
    }
    /// One history row: the card link, the NIT-R11-1 visible menu, and the R7-MEM-16-1 swipe / context actions.
    @ViewBuilder private func orderListRow(_ order: ProfileOrder, now: Date) -> some View {
        VStack(alignment: .trailing, spacing: 8) {
        HStack {
            NavigationLink { ProfileOrderDetailView(id: order.id, reader: reader, lifecycleCoordinator: lifecycleCoordinator, mediaScope: mediaScope, makeExternalMaps: makeExternalMaps, ticketReader: ticketReader, orderSupport: orderSupport, lookedUpOrderID: lookedUpOrderID, onOpenedOrder: { [owner = filterOwner] in lookupOpenedOrder($0, expectedOwner: owner) }) } label: {
                ProfileOrderRow(order: order, historyState: order.historyState(now: now), statusKey: order.historyTagKey(now: now), showsPayButtons: showsPayButtons(order))
            }
            .buttonStyle(.plain)
            // G6-a11y: the card's address button sits inside the link label, which VoiceOver reads as one element;
            // the map hand-off stays reachable as a named action on the card.
            .accessibilityActions { orderRowMapAction(order) }
            .accessibilityIdentifier("profile.order.\(order.id)")
            // vf 12-11: MP `.orderbox_li_bot_right` (scene-member-order-history wxml:83-95) sits on the card's
            // 实付款 row, right-aligned: 取消订单 · 立即支付, or 取消报名 / 取消并退款 · 查看详情.
            .overlay(alignment: .bottomTrailing) {
                if hasCardAction(order), !payButtonsTypeSize.isAccessibilitySize {
                    cardBottomActions(order, now: now)
                }
            }
        }
        // pp10 (12-10): MP order-history card bottom row (index.wxml:83-95) draws its buttons on the card, never in a
        // menu: pending → 取消订单 then 立即支付; registered and refundable → 取消报名 / 取消并退款 beside the card's
        // 查看详情. They open the same reviewed lifecycle sheet, which owns the gated pay section and the refund confirm.
        // vf 12-11: at accessibility sizes the row has no room, so the buttons stack under the card instead.
        if hasCardAction(order), payButtonsTypeSize.isAccessibilitySize {
            payButtonsLayout {
                if let key = order.cardExitKey {
                    Button(role: .destructive) { cardExit = ProfileOrderCardExit(id: order.id) } label: {
                        Text(LocalizedStringKey(key))
                    }
                    .buttonStyle(.cy(.destructive))
                    .accessibilityIdentifier("profile.order.rowCancel.\(order.id)")
                }
                if order.cardPayNowShown {
                    Button { cardExit = ProfileOrderCardExit(id: order.id) } label: {
                        Text("profile.orderExit.payNow")
                    }
                    .buttonStyle(.cy(.primary))
                    .accessibilityIdentifier("profile.order.rowPay.\(order.id)")
                }
            }
        }
        }
        // R7-MEM-16-1: MP order-history card 取消订单 / 取消报名 (index.wxml:84-90) as the context menu
        // alongside the visible card buttons; it opens the reviewed cancel flow (MP confirm + 处理中).
        .contextMenu { cardExitButton(order) }
    }
    @ViewBuilder private func orderRowMapAction(_ order: ProfileOrder) -> some View {
        if let location = order.addressName?.trimmingCharacters(in: .whitespaces), !location.isEmpty,
           location.lowercased() != "null", let url = ProfileOrderRow.mapURL(location) {
            Button { rowOpenURL(url) } label: {
                Text(verbatim: CoreLoopCopy(locale: rowLocale).t("在地图中打开", "Open in Maps"))
            }
        }
    }
    /// The card's own footer drops its right-hand label while the list draws the action row (`cardBottomActions`).
    private func showsPayButtons(_ order: ProfileOrder) -> Bool {
        hasCardAction(order) && (order.cardPayNowShown || !payButtonsTypeSize.isAccessibilitySize)
    }
    /// vf 12-11: MP `.orderbut1` (outlined 148 rpx, 56 rpx visual pill in an 88 rpx hit box, radius-lg) and `.orderbut2`
    /// (solid white 160 rpx); on a registered card the secondary `.orderbut-play` 查看详情 pill stays a label, so its tap
    /// falls through to the card link underneath.
    @ViewBuilder private func cardBottomActions(_ order: ProfileOrder, now: Date) -> some View {
        HStack(spacing: vfOrdersRpx(16)) {
            if let key = order.cardExitKey {
                Button(role: .destructive) { cardExit = ProfileOrderCardExit(id: order.id) } label: {
                    VFOrderCardButtonLabel(title: Text(LocalizedStringKey(key)), solid: false, minWidth: vfOrdersRpx(148))
                }
                .buttonStyle(CYPressableStyle(scale: CYMotion.Scale.press))
                .accessibilityIdentifier("profile.order.rowCancel.\(order.id)")
            }
            if order.cardPayNowShown {
                Button { cardExit = ProfileOrderCardExit(id: order.id) } label: {
                    VFOrderCardButtonLabel(title: Text("profile.orderExit.payNow"), solid: true, minWidth: vfOrdersRpx(160))
                }
                .buttonStyle(CYPressableStyle(scale: CYMotion.Scale.press))
                .accessibilityIdentifier("profile.order.rowPay.\(order.id)")
            } else if let title = ProfileOrderRow.detailPillTitle(order: order, state: order.historyState(now: now), locale: rowLocale) {
                VFOrderDetailPill(title: title)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .padding(.bottom, vfOrdersRpx(8))
    }
    private func hasCardAction(_ order: ProfileOrder) -> Bool {
        guard let lifecycleCoordinator,
              lifecycleCoordinator.hasReviewedWriter || lifecycleCoordinator.canDispatch || lifecycleCoordinator.canSimulate else { return false }
        return order.cardPayNowShown || order.cardExitKey != nil
    }
    /// 去发现: the injected discover route, else the root Home tab, else no action.
    private var discoverAction: (() -> Void)? {
        if let discoverRoutes { return { discoverRoutes() } }
        guard rootTabSwitch.isAvailable else { return nil }
        let tabs = rootTabSwitch
        return { tabs(.home) }
    }
    private var filterOwner: ProfileOrderFilterOwner {
        .init(readerID: ObjectIdentifier(reader), identity: reader.identity, isConfigured: reader.isConfigured)
    }
    var body: some View {
        ordersOuter
    }
    private var ordersScreen: some View {
        ProfileReadScreen(reader: reader, accessibilityPrefix: "profile.orders", issueCopy: .orders, onSignIn: onSignIn, load: loadFirstOrders, content: ordersContent)
    }
    private func loadFirstOrders() async throws -> [ProfileOrder] {
            if let paged = reader as? ProfileOrderPageReading {
                let page = try await paged.profileOrderHistory(pageNum: 1)
                await MainActor.run {
                    appendedOrders = []
                    nextHistoryPage = 2
                    historyMore = page.hasMore
                    historyPageFailed = false
                    historyGeneration += 1
                }
                return page.rows
            }
            await MainActor.run {
                appendedOrders = []
                historyMore = false
                historyPageFailed = false
                historyGeneration += 1
            }
            return try await reader.profileOrders()
            }
    @ViewBuilder private func ordersContent(_ loaded: [ProfileOrder]) -> some View {
            let orders = displayedOrders(loaded)
            if orders.isEmpty {
                // G-052: ScrollView keeps ProfileReadScreen's pull-to-refresh on the empty state too.
                // mp-mine r3: MP scene-member-order-history keeps the filter tabs above the body, so they show here too.
                let owner = filterOwner
                ScrollView {
                    VStack(spacing: CYDS.Space.x4) {
                        // Liquid Dark empty state (std-refs §10, ref 1685): outlined card, one secondary capsule.
                        CYLiquidEmptyState(systemImage: "tray", title: "profile.orders.sourceEmpty",
                                           actionTitle: "profile.orderParity.discover", showsOr: false,
                                           actionIdentifier: "profile.orders.discover", action: discoverAction)
                        .frame(minHeight: 360)
                        .padding(.horizontal, CYDS.Space.pageX)
                        .padding(.top, CYDS.Space.x6)
                        .accessibilityIdentifier("profile.orders.empty")
                        .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                    }
                    .padding(.top, CYDS.Space.x3)
                    .padding(.bottom, CYDS.Space.x8)
                }
                .background(CYDS.Tone.bg)
                // pp10 (12-10): MP scene-member-order-history keeps its 9 chip tabs (cy-tabs variant=chip sticky) on top.
                .safeAreaInset(edge: .top, spacing: 0) {
                    ProfileOrderChipTabs(selection: Binding(
                        get: { filterSelection.value(for: filterOwner) },
                        set: { filterSelection.choose($0, rendered: owner, current: filterOwner) }))
                }
            } else {
                // Local time may move an already-loaded order between categories.
                // No timer-triggered read or financial action is performed here.
                TimelineView(.periodic(from: .now, by: 60)) { clock in
                    let owner = filterOwner
                    let filter = filterSelection.value(for: owner)
                    let visible = filter.orders(in: orders, now: clock.date)
                    // G-052: local search over the rows already on screen (no request); filter first, then search.
                    let matches = ProfileOrderSearch.matches(visible, query: orderQuery)
                    ScrollView {
                        // vf 12-11: MP card gap `--cy-scene-card-gap` fallback `--cy-space-5` (48 rpx).
                        LazyVStack(spacing: CYDS.Space.x6) {
                            // MP 当前筛选暂无订单 under the chips (scene-member-order-history wxml:24-25).
                            ProfileOrderFilteredEmpty(selection: Binding(
                                get: { filterSelection.value(for: filterOwner) },
                                set: { filterSelection.choose($0, rendered: owner, current: filterOwner) }),
                                isEmpty: visible.isEmpty)
                            if !visible.isEmpty, matches.isEmpty {
                                ContentUnavailableView.search(text: orderQuery)
                                    .padding(.top, CYDS.Space.x6)
                                    .accessibilityIdentifier("profile.orders.search.empty")
                                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                            }
                            ForEach(matches) { order in
                                VFOrderHistoryCard {
                                    orderListRow(order, now: clock.date)
                                }
                            }
                            if historyMore, ProfileOrderSearch.isIdle(orderQuery) {
                                Group {
                                    if historyLoading {
                                        CYGroupedSectionCard {
                                            ProgressView { Text("profile.loading") }
                                                .frame(maxWidth: .infinity, minHeight: 44)
                                        }
                                    } else if historyPageFailed {
                                        CYGroupedSectionCard {
                                            CYSectionFailure {
                                                Text("profile.orders.more.failed")
                                            } actions: {
                                                Button("action.retry") { loadNextHistoryPage() }
                                                    .accessibilityIdentifier("profile.orders.more.retry")
                                            }
                                        }
                                    } else {
                                        Color.clear.frame(height: 1).onAppear { loadNextHistoryPage() }
                                    }
                                }
                                .accessibilityIdentifier("profile.orders.more")
                            }
                        }
                        // vf 12-11: MP `.order-tabs-wrap` padding-bottom space-4 between the chips and the first card.
                        .padding(.top, CYDS.Space.x4)
                        .padding(.bottom, CYDS.Space.x8)
                    }
                    .background(CYDS.Tone.bg)
                    .safeAreaInset(edge: .top, spacing: 0) {
                        ProfileOrderChipTabs(selection: Binding(
                            get: { filterSelection.value(for: filterOwner) },
                            set: { filterSelection.choose($0, rendered: owner, current: filterOwner) }))
                    }
                    .cyMotion(.smooth, value: matches.map(\.id))
                    .searchable(text: $orderQuery, placement: .navigationBarDrawer(displayMode: .automatic),
                                prompt: Text("profile.orders.search.prompt"))
                    .accessibilityIdentifier("profile.orders.list")
                }
            }
            }

    private var ordersChrome: some View {
        ordersScreen

        .environment(\.profileReadShowsRefreshButton, false)
        .environment(\.profileReadReloadToken, ordersReloadToken)
        .cySheet(item: $cardExit, onDismiss: { ordersReloadToken += 1 }) { exit in
            if let lifecycleCoordinator {
                NavigationStack {
                    OrderLifecycleView(id: exit.id, coordinator: lifecycleCoordinator).id(lifecycleCoordinator.scope)
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                CYTextPill("action.done") { cardExit = nil }
                            }
                        }
                }
                .cySheet(detents: [.medium, .large])
            }
        }
        .appNavigationTitle("profile.orders.title").navigationBarTitleDisplayMode(.inline)
    }
    private var ordersOuter: some View {
        ordersChrome
        .cyPushedChrome(domain: .player)
        .onAppear { appearOrderSupport() }
        .onChange(of: filterOwner) { _, _ in
            filterSelection.retire(); orderEntry = nil; lookedUpOrderID = nil; orderQuery = ""
        }
        .onChange(of: filterOwner) { _, _ in
            appendedOrders = []; nextHistoryPage = 2; historyMore = false; historyLoading = false; historyPageFailed = false; historyGeneration += 1
        }
    }
    /// First page plus later `orderHistory` pages, in server order, without repeating an id.
    private func displayedOrders(_ first: [ProfileOrder]) -> [ProfileOrder] {
        var seen = Set(first.map(\.id))
        var rows = first
        for row in appendedOrders where row.id > 0 && seen.insert(row.id).inserted { rows.append(row) }
        return rows
    }
    /// Bottom sentinel. The unpaged `orders()` path never sets `historyMore`.
    private func loadNextHistoryPage() {
        guard historyMore, !historyLoading, let paged = reader as? ProfileOrderPageReading else { return }
        let owner = filterOwner
        let page = nextHistoryPage
        let generation = historyGeneration
        historyLoading = true
        historyPageFailed = false
        Task {
            defer { historyLoading = false }
            await appendHistoryPage(page, owner: owner, reader: paged, generation: generation)
        }
    }
    private func appendHistoryPage(_ page: Int, owner: ProfileOrderFilterOwner, reader: any ProfileOrderPageReading, generation: Int) async {
        guard owner == filterOwner, generation == historyGeneration, historyMore else { return }
        do {
            let next = try await reader.profileOrderHistory(pageNum: page)
            guard owner == filterOwner, generation == historyGeneration else { return }
            var seen = Set(appendedOrders.map(\.id))
            appendedOrders.append(contentsOf: next.rows.filter { $0.id > 0 && seen.insert($0.id).inserted })
            nextHistoryPage = page + 1
            historyMore = next.hasMore
            historyPageFailed = false
        } catch {
            // Keep the rows on screen and ask for this same page again. Do not advance nextHistoryPage.
            guard owner == filterOwner, generation == historyGeneration else { return }
            historyPageFailed = true
        }
    }
    /// Appearance records the entry only. It does not look up and does not send.
    private func appearOrderSupport() {
        guard orderEntry == nil, var entry = orderSupport?.entry else { return }
        entry.appear()
        orderEntry = entry
    }
    /// The request's first ORDER id must equal the order the user opened.
    /// A different id is original-missing and is not shown as this order.
    private func lookupOpenedOrder(_ openedID: Int, expectedOwner: ProfileOrderFilterOwner) {
        guard expectedOwner == filterOwner, reader.identity != nil, reader.isConfigured else { return }
        appearOrderSupport()
        guard openedID > 0, var entry = orderEntry else {
            lookedUpOrderID = nil
            return
        }
        let requested = Int64(openedID)
        guard requested > 0 else {
            lookedUpOrderID = nil
            return
        }
        do {
            let composition = try entry.lookupByOrderId(
                requested,
                currentProjection: orderSupport?.currentProjection,
                withdrawal: nil,
                orderRead: .detail(openedID))
            guard expectedOwner == filterOwner else { return }
            orderEntry = entry
            guard let composition, composition.located.orderId == requested,
                  Self.firstOrderID(composition.located.originalEvents) == requested,
                  OrderPageReadback.openedID(requested: requested, events: composition.located.originalEvents) == requested else {
                lookedUpOrderID = nil
                return
            }
            lookedUpOrderID = requested
        } catch {
            guard expectedOwner == filterOwner else { return }
            orderEntry = entry
            lookedUpOrderID = nil
        }
    }
    private static func firstOrderID(_ events: [OriginalAuditEvent]) -> Int64? {
        for event in events {
            guard event.targetType == "ORDER" else { continue }
            return event.targetId
        }
        return nil
    }
}

/// History-screen opt-in. Readers without it keep unpaged `profileOrders()`.
@MainActor protocol ProfileOrderPageReading: AnyObject {
    func profileOrderHistory(pageNum: Int) async throws -> ProfileOrderPage
}

extension ProfileSessionReader: ProfileOrderPageReading {}
extension OwnedOrderSessionReader: ProfileOrderPageReading {}

/// R7-MEM-16-1: sheet item for the card cancel action.
private struct ProfileOrderCardExit: Identifiable {
    let id: Int
}

/// pp10 (12-10): MP `cy-tabs variant="chip" sticky` with the nine order tabs (全部 / 待支付 / 未开始 / 进行中 / 已完成 /
/// 退款中 / 退款成功 / 不可退款 / 人工售后), always on screen above the list. Choosing a tab only filters rows already read.
private struct ProfileOrderChipTabs: View {
    @Binding var selection: ProfileOrderHistoryFilter
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            // vf 12-11: MP `.cy-tabs--chip`: item gap 16 rpx, 14 rpx above and below for the 88 rpx hit box.
            HStack(spacing: vfOrdersRpx(16)) {
                ForEach(ProfileOrderHistoryFilter.allCases) { filter in
                    CYFilterChip(LocalizedStringKey(filter.chipTitleKey), systemImage: "", isSelected: selection == filter) {
                        selection = filter
                    }
                    .accessibilityIdentifier("profile.orderFilter.chip.\(filter.rawValue)")
                }
            }
            .padding(.horizontal, CYDS.Space.pageX)
        }
        .padding(.vertical, vfOrdersRpx(14))
        .background(CYDS.Tone.bg)
        .sensoryFeedback(.selection, trigger: selection)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("profile.orderFilter.title"))
        .accessibilityValue(Text(LocalizedStringKey(selection.chipTitleKey)))
        .accessibilityIdentifier("profile.orderFilter.picker")
    }
}

/// MP filtered-empty (`当前筛选暂无订单`, title only). The reset is kept as the one quiet secondary capsule.
private struct ProfileOrderFilteredEmpty: View {
    @Binding var selection: ProfileOrderHistoryFilter
    let isEmpty: Bool
    var body: some View {
        if isEmpty {
            CYLiquidEmptyState(systemImage: "line.3.horizontal.decrease.circle", title: "profile.orderFilter.empty",
                               actionTitle: "profile.orderFilter.clear", showsOr: false,
                               titleIdentifier: "profile.orderFilter.empty", actionIdentifier: "profile.orderFilter.clear",
                               action: { selection = .all })
                .frame(minHeight: 320)
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.top, CYDS.Space.x4)
        }
    }
}

/// G-052: case- and diacritic-insensitive match on the order's own text facts (title, registration and order number,
/// place, ticket, organizer). Pure; the list stays in server order.
enum ProfileOrderSearch {
    static func isIdle(_ query: String) -> Bool {
        query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    static func matches(_ orders: [ProfileOrder], query: String) -> [ProfileOrder] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return orders }
        return orders.filter { order in
            let fields: [String?] = [order.title, order.registrationNo, order.orderNum.map { String($0) },
                                     order.addressName, order.ticketName, order.organizerName]
            return fields.contains { $0?.localizedStandardContains(needle) == true }
        }
    }
}

private struct ProfileOrderRow: View {
    let order: ProfileOrder
    let historyState: OrderLifecycleState
    let statusKey: String
    /// mp-mine r3: the list draws 取消订单 / 立即支付 under the card, so the card drops its 查看详情 pill.
    var showsPayButtons: Bool = false
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize
    /// a11y-dt r3: the MP order-card icons grow with the text beside them. vf 12-11: MP `.moh-ico` 24 rpx.
    @ScaledMetric(relativeTo: .footnote) private var metaIconSide: CGFloat = 12
    @Environment(\.openURL) private var openURL
    private var c: CoreLoopCopy { CoreLoopCopy(locale: locale) }
    static func spokenTimeRange(start: String?, end: String?) -> Text? {
        guard let ends = ProfileOrderTimeRangeText.moments(start: start, end: end) else { return nil }
        func spoken(_ moment: ProfileOrderTimeRangeText.Moment) -> String {
            PageTemplateVoiceOver.monthDay(month: moment.month, day: moment.day)
                + " " + String(format: "%02d:%02d", moment.hour, moment.minute)
        }
        return Text("official.w206.window.range.spoken \(spoken(ends.start)) \(spoken(ends.end))")
    }
    static func mapURL(_ address: String) -> URL? {
        var parts = URLComponents(string: "https://maps.apple.com/")
        parts?.queryItems = [URLQueryItem(name: "q", value: address)]
        return parts?.url
    }
    var body: some View {
        // Source V3-22 card: cover | mode tag + state / name / time / place, then the 实付款 (待付款) line and its action.
        // The order number lives on the detail page only.
        // vf 12-11: MP `.orderbox_li_con` (margin-bottom space-3), then `.orderbox_li_bot` (2 rpx top border,
        // space-1 vertical padding) under it.
        VStack(alignment: .leading, spacing: 0) {
            content
            if let explanation = UnknownPaymentState.explanation(payment: order.paymentStatus, registration: order.registrationStatus) {
                Text(verbatim: explanation).cyText(.meta).foregroundStyle(CYDS.Tone.text3)
                    .padding(.top, vfOrdersRpx(16))
                    .accessibilityIdentifier("profile.orders.history.unknownPayment")
            }
            Rectangle().fill(CYDS.Tone.hairline).frame(height: vfOrdersRpx(2))
                .padding(.top, vfOrdersRpx(24))
                .accessibilityHidden(true)
            footer.padding(.vertical, vfOrdersRpx(8))
        }
    }
    /// vf 12-11: MP `.moh-state`: the state word in its colour only, no chip (caption, 600).
    private var stateChip: some View {
        Text(LocalizedStringKey(statusKey))
            .cyText(.caption, weight: .semibold)
            .foregroundStyle(Self.stateColor(historyState))
            .fixedSize(horizontal: false, vertical: true)
            .layoutPriority(1)
    }
    /// MP `.moh-state.order-state-*` colours.
    private static func stateColor(_ state: OrderLifecycleState) -> Color {
        switch state {
        case .pendingPayment: return CYDS.Tone.danger
        case .notStarted: return CYDS.Tone.info
        case .inProgress, .refunded: return CYDS.Tone.success
        case .completed: return CYDS.Tone.text2
        case .refunding: return CYColor.rare
        case .nonRefundable: return CYDS.Tone.text3
        default: return CYDS.Tone.text
        }
    }
    private var content: some View {
        HStack(alignment: .top, spacing: vfOrdersRpx(24)) {
            if !typeSize.isAccessibilitySize {
                // vf 12-11: MP `.orderbox_li_con_tu` 176 rpx square, radius-md, `--cy-bg-subtle` under the image.
                OrderCoverTile(systemImage: order.sourceMode == .freeExplore ? "figure.walk" : "map",
                               url: QuestifyCardArtwork.safeURL(order.coverURL), size: vfOrdersRpx(176), seed: order.title ?? "")
                    .background(Color.white.opacity(0.04))
                    .clipShape(RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
            }
            VStack(alignment: .leading, spacing: 0) {
                // Source moh-head: mode tag on the left, order state on the right (min-height 40 rpx).
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .center, spacing: vfOrdersRpx(16)) { modeTag; Spacer(minLength: 4); stateChip }
                    VStack(alignment: .leading, spacing: 4) { modeTag; stateChip }
                }
                .frame(minHeight: vfOrdersRpx(40))
                Group {
                    if let title = order.title, !title.isEmpty { Text(verbatim: title) }
                    // FIN-16-7: MP OR-034 writes 已下架 when neither the activity nor the topic reads back.
                    else if order.title == nil { Text(verbatim: c.t("已下架", "No longer available")) }
                    else { Text("profile.orders.untitled") }
                }
                // vf 12-11: MP `.orderbox_li_con_info_name`: font-title (36 rpx), bold, margin-top space-2.
                .cyText(.sectionTitle, weight: .bold).foregroundStyle(CYDS.Tone.text)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, vfOrdersRpx(16))
                // Source row shows the owner's MM.dd HH:mm range; otherwise keep the literal date.
                if let range = ProfileOrderTimeRangeText.text(start: order.startDate, end: order.endDate) {
                    meta(Text(verbatim: range).monospacedDigit(), mp: MPAsset.FeatureIcon.dOrderIcon).accessibilityIdentifier("profile.orderRow.timeRange")
                        // G6-a11y: "05.01 10:00 - 05.03 18:00" is spoken with month-day names ("… to …"), not as decimals.
                        .accessibilityLabel(Self.spokenTimeRange(start: order.startDate, end: order.endDate) ?? Text(verbatim: range))
                        .padding(.top, vfOrdersRpx(12))
                } else if let date = order.participateDate ?? order.startDate, !date.isEmpty {
                    meta(Text(verbatim: LocaleDisplay.civil(date, locale: locale)), mp: MPAsset.FeatureIcon.dOrderIcon)
                        .padding(.top, vfOrdersRpx(12))
                }
                if let location = order.addressName?.trimmingCharacters(in: .whitespaces), !location.isEmpty, location.lowercased() != "null" {
                    // FIN-16-7: MP onAddressTap opens the address in the map app; the card tap still opens the detail.
                    if let mapURL = Self.mapURL(location) {
                        Button { openURL(mapURL) } label: { meta(Text(verbatim: location), mp: MPAsset.FeatureIcon.dOrderIcon2) }
                            .buttonStyle(.plain)
                            .frame(minHeight: 44, alignment: .leading)
                            .accessibilityLabel(Text(verbatim: c.t("在地图中打开 ", "Open in Maps: ") + location))
                            .accessibilityIdentifier("profile.orderRow.address")
                    } else {
                        meta(Text(verbatim: location), mp: MPAsset.FeatureIcon.dOrderIcon2)
                            .padding(.top, vfOrdersRpx(8))
                    }
                }
                // Owner 2026-12-01 (v1 without IAP): the 待付款 status stands alone; no payment note or pointer is added.
            }
        }
    }
    @ViewBuilder private var modeTag: some View {
        switch order.sourceMode {
        // vf 12-11: MP `.order-mode-tag`: 34 rpx pill on `--cy-bg-subtle`, caption 800, info blue (城市定向) or
        // success green (`.green`, 自由探索).
        case .cityOrienteering?:
            modePill(Text("profile.orders.mode.city"), color: CYDS.Tone.info)
        case .freeExplore?:
            modePill(Text("profile.orders.mode.free"), color: CYDS.Tone.success)
        case nil: EmptyView()
        }
    }
    private func modePill(_ title: Text, color: Color) -> some View {
        title.cyText(.caption, weight: .heavy)
            .foregroundStyle(color)
            .padding(.horizontal, vfOrdersRpx(12))
            .frame(minHeight: vfOrdersRpx(34))
            .background(Color.white.opacity(0.04), in: Capsule())
    }
    private func meta(_ text: Text, _ symbol: String) -> some View {
        Label { text.fixedSize(horizontal: false, vertical: true) } icon: { Image(systemName: symbol).accessibilityHidden(true) }
            .font(.subheadline).foregroundStyle(.secondary)
    }
    /// MP order card icons (`d_orderIcon.png` time, `d_orderIcon2.png` address), drawn as shipped.
    /// vf 12-11: MP `.orderbox_li_con_info_time` / `_txt`: font-label (24 rpx), `--cy-text-secondary`, 6 rpx icon gap.
    private func meta(_ text: Text, mp icon: Image) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: vfOrdersRpx(6)) {
            icon.resizable().scaledToFit().frame(width: metaIconSide, height: metaIconSide).accessibilityHidden(true)
            text.fixedSize(horizontal: false, vertical: true)
        }
        .cyText(.meta).foregroundStyle(CYDS.Tone.text3)
    }
    /// Paid line uses `money.amount(actualPaidAmount)`. Pending uses it only when a payable amount exists.
    private var footerShownAmount: Decimal? {
        order.registrationStatus == 1 ? order.pendingPayAmount : order.actualPaidAmount
    }
    private var footerAmountText: String { profileOrderLiveAmount(footerShownAmount, locale: locale) }
    private var footer: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
                                                  : AnyLayout(HStackLayout(alignment: .center, spacing: 12))
        return layout {
            // D-119: 实付款 paints ¥0 when the amount is missing or a real 0.
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                // Source: 待付款 while registrationStatus == 1, otherwise 实付款.
                // MP OR-021: 待付款 reads pendingPayAmount and hides the whole line when it is missing.
                // vf 12-11: MP `.orderbox_li_bot_left`: label font-label `--cy-text-body`; amount font-display bold white.
                if order.registrationStatus != 1 || order.pendingPayAmount != nil {
                Text(order.registrationStatus == 1 ? "u9cde.orders.payable" : "profile.orders.paid").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                Text(verbatim: LocaleDisplay.yuanAmounts(in: footerAmountText, locale: locale))
                    .cyText(.numericTitle, weight: .bold).foregroundStyle(CYDS.Tone.text)
                    .cyWrapText()
                    .accessibilityLabel(Text(verbatim: LocaleDisplay.yuanAmounts(in: footerAmountText, locale: locale)))
                }
            }
            if !typeSize.isAccessibilitySize { Spacer(minLength: 8) }
            // Visual label only: the whole card is the NavigationLink, so there is a single control.
            // Source shows 查看详情 for pending/registered orders, 查看退款详情 for refunds, and nothing on closed orders.
            // mp-mine r3: with payment on, the pending card's 取消订单 / 立即支付 are drawn by the list under the card.
            if showsPayButtons {
                EmptyView()
            } else if let title = Self.detailPillTitle(order: order, state: historyState, locale: locale) {
                VFOrderDetailPill(title: title)
            }
        }
        .frame(minHeight: CYDS.Size.touch)
    }
    /// Source shows 查看详情 for pending/registered orders, 查看退款详情 for refunds (FIN-16-7: 查看处理进度 for
    /// manual_refund), and nothing on closed orders.
    static func detailPillTitle(order: ProfileOrder, state: OrderLifecycleState, locale: Locale) -> Text? {
        let c = CoreLoopCopy(locale: locale)
        if state == .refunding || state == .refunded { return Text(verbatim: c.t("查看退款详情", "View refund details")) }
        if state == .manualRefund { return Text(verbatim: c.t("查看处理进度", "View progress")) }
        if order.registrationStatus == 1 || order.registrationStatus == 2 { return Text(verbatim: c.t("查看详情", "View details")) }
        return nil
    }
    /// The symbol and label carry the state together, never colour alone.
    private static func symbol(_ state: OrderLifecycleState) -> String {
        switch state {
        case .pendingPayment: return "creditcard"
        case .notStarted: return "ticket"
        case .inProgress: return "figure.walk"
        case .completed: return "checkmark.seal"
        case .cancelled: return "xmark.circle"
        case .expired: return "calendar.badge.exclamationmark"
        case .refunding, .manualRefund: return "arrow.uturn.backward.circle"
        case .refunded: return "arrow.uturn.backward"
        case .nonRefundable: return "lock"
        case .unknown: return "questionmark.circle"
        }
    }
}

@MainActor
struct ProfileOrderDetailView: View {
    let id: Int
    let reader: any ProfileReading
    @Environment(\.locale) private var detailLocale
    var lifecycleCoordinator: OrderLifecycleCoordinator? = nil
    var mediaScope: UUID = UUID()
    var makeExternalMaps: (@MainActor () -> PlatformExternalMaps)? = nil
    var ticketReader: (any TicketWalletReading)? = nil
    /// Existing locator only. Nil stays quiet and does not invent an order id.
    var orderLocator: SupportEventLocator? = nil
    var orderSupport: ProfileOrderSupportLookup? = nil
    var lookedUpOrderID: Int64? = nil
    var onOpenedOrder: ((Int) -> Void)? = nil
    @State private var ticketTarget: ProfileOrderTicketTarget?
    @State private var ticketEntryVisible = false
    @State private var ticketPresentationID = UUID()
    @State private var readBackForID: Int?
    @State private var openedOrderID: Int64?
    @State private var copyToast: LocalizedStringKey?
    @State private var copyTone: CYToastTone = .success
    var body: some View {
        orderDetailOuter
    }
    private var orderDetailScreen: some View {
        ProfileReadScreen(reader: reader, accessibilityPrefix: "profile.order.detail", issueCopy: .orderDetail, load: { try await reader.profileOrder(id: id) }, content: orderDetailContent)
    }
    private var orderDetailChrome: some View {
        orderDetailScreen

        .environment(\.profileReadShowsRefreshButton, false)
        .appNavigationTitle("profile.orders.detail")
        .navigationBarTitleDisplayMode(.inline)
        .cyPushedChrome(domain: .player)
        .background {
            if orderLocator != nil {
                Color.clear.frame(width: 0, height: 0)
                    .accessibilityIdentifier(openedOrderID == Int64(id) ? "profile.order.readback.opened.\(id)" : "profile.order.readback.closed")
            }
        }
        .task(id: id) {
            readBackHeldOrder()
            if orderLocator == nil { onOpenedOrder?(id) }
        }
    }
    private var orderDetailWatch: some View {
        orderDetailChrome
        .navigationDestination(item: $ticketTarget) { target in
            if let ticketReader, target.registrationID == id, target.matches(origin: reader, tickets: ticketReader) {
                ProfileOrderTicketDestination(target: target, origin: reader, tickets: ticketReader)
                    .id(target.id)
            } else { ProfileOrderTicketUnavailableView() }
        }
        .onAppear { ticketEntryVisible = true; ticketPresentationID = UUID() }
        // A push must not remove its destination. Retire only activation callbacks here.
        .onDisappear { ticketEntryVisible = false; ticketPresentationID = UUID() }
        .onChange(of: reader.identity) { _, _ in retireTicketEntry() }
        .onChange(of: reader.isConfigured) { _, _ in retireTicketEntry() }
        .onChange(of: ObjectIdentifier(reader)) { _, _ in retireTicketEntry() }
    }
    private var orderDetailOuter: some View {
        orderDetailWatch
        .onChange(of: ticketReader.map { ObjectIdentifier($0) }) { _, _ in retireTicketEntry() }
        .onChange(of: ticketReader?.scope) { _, _ in retireTicketEntry() }
        .onChange(of: ticketReader?.isAuthenticated) { _, _ in retireTicketEntry() }
        .onChange(of: ticketReader?.isConfigured) { _, _ in retireTicketEntry() }
        .onChange(of: id) { _, _ in retireTicketEntry() }
        .cyToast(message: $copyToast, tone: copyTone)
    }
    @ViewBuilder private func orderDetailContent(_ order: ProfileOrder) -> some View {
            ProfileOrderMeetingPointHost(order: order, requestedID: id, reader: reader) { meetingPointEntry in
            ScrollView {
                VStack(spacing: CYDS.Space.x4) {
                    ProfileOrderHeroSection(order: order)
                    ProfileOrderStateNoticeSection(order: order)
                    orderDetailsCard(order, meetingPointEntry: meetingPointEntry)
                    orderPaymentCard(order)
                    orderSettlementCard(order)
                    // mp-mine r3: team, merchant-message consent and invoice sit where the MP order detail puts them.
                    ProfileOrderSourceDetailSections(order: order)
                        .mpSlots(beforeTimeline: AnyView(ProfileOrderTeamSeatClubSection(order: order)),
                                 beforePaymentInfo: AnyView(ProfileOrderConsentSection(order: order)),
                                 beforeRegistrant: AnyView(ProfileOrderInvoiceSection(order: order)))
                        .padding(.horizontal, CYDS.Space.pageX)
                    ExploreCompletionEntry(order: order, requestedID: id, origin: reader)
                        .padding(.horizontal, CYDS.Space.pageX)
                    ProfileOrderRecordSection(order: order)
                        .padding(.horizontal, CYDS.Space.pageX)
                    FreeExploreBundleReadEntry(order: order, requestedID: id, origin: reader)
                        .padding(.horizontal, CYDS.Space.pageX)
                    BundleCommerceOrderEntry(order: order, requestedID: id, origin: reader)
                        .padding(.horizontal, CYDS.Space.pageX)
                    orderSupportCard(order)
                    // pp10 (12-10): MP secondary-actions (取消订单 / 取消报名 / 取消并退款) sit at the foot, after 退款与客服.
                    orderActionCards(order)
                }
                .padding(.bottom, CYDS.Space.x8)
            }
            .ignoresSafeArea(edges: .top)
            .background(CYDS.Tone.bg)
            }
            }

    /// G8 wallet-orders: MP 订单明细 is four rows (scene-member-order-detail wxml:66-87): 订单号 / 票种 × 数量 /
    /// 日期与时间 / 集合点 · 查看. Title and status are on the hero, the hint is on the state card, the amount is 合计
    /// under 支付明细, the organizer is in 退款与客服, and 复制订单号 sits with 联系客服 at the foot.
    private func orderDetailsCard<MeetingEntry: View>(_ order: ProfileOrder, meetingPointEntry: MeetingEntry) -> some View {
        VFOrderDetailSection(LocalizedStringKey("profile.orderParity.section.order")) {
            ProfileOptionalRow(key: "profile.orders.number", value: order.registrationNo)
            ProfileOptionalRow(key: "profile.orders.ticket", value: order.sourceTicketQuantityText)
            if !order.isSelfPlayPass { ProfileOrderTicketScheduleRows(order: order) }
            if let makeExternalMaps {
                PlatformExternalMapHost(destination: .init(name: order.meetingPoint ?? "", address: order.meetingPoint, latitude: order.gatherLatitude, longitude: order.gatherLongitude), scope: mediaScope, makeModel: makeExternalMaps)
            } else {
                meetingPointEntry
            }
            // Keep status dimensions distinct; never infer settlement/refund from registration.
            if let explanation = UnknownPaymentState.explanation(payment: order.paymentStatus, registration: order.registrationStatus) {
                Text(verbatim: explanation).cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                    .accessibilityIdentifier("profile.order.detail.unknownPayment")
            }
        }
    }

    /// G8 wallet-orders: MP 支付明细 / 费用明细 (wxml:92-117): 积分抵扣（N 积分）, 微信实付 / 微信待付, 合计, and 退款
    /// only while no 退款进度 block carries the amount.
    private func orderPaymentCard(_ order: ProfileOrder) -> some View {
        VFOrderDetailSection(LocalizedStringKey(order.paymentSectionTitleKey)) {
            // V-20 / D-119: 票价 is always on the card. A missing snapshot, including a free signup, paints ¥0.
            LabeledContent {
                Text(verbatim: order.sourceTicketPriceLine(locale: detailLocale)).monospacedDigit()
            } label: {
                Text(verbatim: CoreLoopCopy(locale: detailLocale).t("票价", "Ticket price"))
            }
            .accessibilityIdentifier("profile.order.detail.ticketPrice")
            Divider().overlay(CYDS.Tone.hairline)
            if order.showsSourcePointPay, let amount = order.pointPaymentAmount {
                LabeledContent {
                    Text(verbatim: "-" + ProfileOrderYuan.text(amount)).monospacedDigit()
                } label: {
                    if let used = order.pointUsed, used > 0 { Text("g8.wo.order.pointDeduction.count \(used)") }
                    else { Text("g8.wo.order.pointDeduction") }
                }
                Divider().overlay(CYDS.Tone.hairline)
            }
            if order.showsSourceWechatPay, let amount = order.wechatPaymentAmount {
                LabeledContent(LocalizedStringKey(order.paymentStatus == 2 || order.isRefundStateForPaidLabel ? "profile.orderParity.wechatPaid" : "g8.wo.order.wechatPending")) {
                    ProfileOrderAmountLabel(amount: amount)
                }
                Divider().overlay(CYDS.Tone.hairline)
            }
            LabeledContent("g8.wo.order.total") { ProfileOrderAmountLabel(amount: order.payableAmount) }
                .cyText(.cardTitle, weight: .semibold)
                .accessibilityIdentifier("profile.order.detail.total")
            if let amount = order.refundAmount, amount > .zero, !order.settlementView.show {
                Divider().overlay(CYDS.Tone.hairline)
                LabeledContent("g8.wo.order.refund") { ProfileOrderAmountLabel(amount: amount) }
            }
        }
    }

    /// G8 wallet-orders: MP 退款进度 (wxml:120-133) follows 支付明细 directly, before team and the timeline.
    @ViewBuilder private func orderSettlementCard(_ order: ProfileOrder) -> some View {
        if order.settlementView.show {
            VFOrderDetailSection("profile.order.settlement") {
                if !order.settlementView.stage.isEmpty {
                    ProfileOrderSettlementCopy.stage(order.settlementView.stage)
                        .accessibilityIdentifier("profile.order.settlement.stage")
                }
                ForEach(Array(order.settlementView.rows.enumerated()), id: \.offset) { index, row in
                    if index > 0 || !order.settlementView.stage.isEmpty { Divider().overlay(CYDS.Tone.hairline) }
                    LabeledContent { ProfileOrderSettlementCopy.value(row) } label: { ProfileOrderSettlementCopy.label(row) }
                }
            }
            .accessibilityIdentifier("profile.order.settlement")
        }
    }

    @ViewBuilder private func orderActionCards(_ order: ProfileOrder) -> some View {
        // FIN-16-1 / FIN-17-1: the MP's only self-service money exit. The lifecycle screen (fresh read +
        // reviewed confirm sheet) opens when a reviewed writer is mounted for this reader; payment stays gated
        // inside it. Without a writer the support section says where to go instead of staying silent.
        if let lifecycleCoordinator, lifecycleCoordinator.hasReviewedWriter || lifecycleCoordinator.canDispatch || lifecycleCoordinator.canSimulate {
            VFOrderDetailSection {
                NavigationLink { OrderLifecycleView(id: id, coordinator: lifecycleCoordinator).id(lifecycleCoordinator.scope) } label: {
                    HStack {
                        if let key = order.selfServiceExitKey {
                            Label(LocalizedStringKey(key), systemImage: "xmark.circle").foregroundStyle(CYColor.dangerText)
                        } else {
                            Label("orderLifecycle.title", systemImage: "list.bullet.rectangle").foregroundStyle(CYDS.Tone.text)
                        }
                        Spacer(minLength: 8)
                        Image(systemName: "chevron.right").cyText(.caption, weight: .semibold).foregroundStyle(CYDS.Tone.text3)
                            .accessibilityHidden(true)
                    }
                    .frame(minHeight: CYDS.Size.touch)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("profile.order.lifecycle")
            }
        }
        if let ticketReader {
            VFOrderDetailSection { ticketEntry(order: order, tickets: ticketReader) }
        }
    }

    @ViewBuilder private func orderSupportCard(_ order: ProfileOrder) -> some View {
        // Source 退款与客服 (报名与客服 when free): 联系客服 opens the read-only support page.
        VFOrderDetailSection(LocalizedStringKey(order.isSourceFreeOrder ? "profile.orderP2.supportSection.free" : "profile.orderP2.supportSection"), titleInside: true) {
            // R7-MEM-17-2: MP refund-main / refund-sub text (D:328-329) instead of a bare 退款截止 row.
            ProfileOrderRefundPolicyText(order: order)
            Divider().overlay(CYDS.Tone.hairline)
            NavigationLink { ParticipationSupportView() } label: {
                HStack {
                    Label("profile.orderP2.contactSupport", systemImage: "message")
                        .foregroundStyle(CYDS.Tone.text)
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.right").cyText(.caption, weight: .semibold).foregroundStyle(CYDS.Tone.text3)
                        .accessibilityHidden(true)
                }
                .frame(minHeight: CYDS.Size.touch)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("profile.order.detail.support")
            Divider().overlay(CYDS.Tone.hairline)
            // G8 wallet-orders: MP sec-pair (wxml:339-343) 联系客服 · 复制订单号 at the foot, not inside 订单明细.
            ProfileOrderNumberCopySection(order: order, requestedID: id, reader: reader) { ok in
                copyTone = ok ? .success : .warning
                copyToast = ok ? "localCopy.copied" : "localCopy.failed"
            }
            if order.selfServiceExitKey != nil, lifecycleCoordinator?.hasReviewedWriter != true {
                Text("profile.orderExit.viaSupport").cyText(.caption).foregroundStyle(CYDS.Tone.text2)
                    .accessibilityIdentifier("profile.order.detail.exitViaSupport")
            }
        }
        if orderSupport != nil, order.id == id {
            VFOrderDetailSection {
                LabeledContent("profile.orders.number") {
                    if let lookedUpOrderID, lookedUpOrderID == Int64(id) {
                        Text(verbatim: String(lookedUpOrderID))
                    } else { Text("profile.orders.unknown") }
                }.accessibilityIdentifier("profile.orders.supportLookup")
            }
        }
    }

    /// One locateByOrderId for the id this page already holds. The returned first
    /// ORDER id must equal that id. A different id is not opened.
    private func readBackHeldOrder() {
        guard readBackForID != id else { return }
        readBackForID = id
        openedOrderID = nil
        guard let locator = orderLocator else { return }
        let requested: Int64? = id > 0 ? Int64(id) : nil
        do {
            let located = try locator.locateByOrderId(requested, currentProjection: nil)
            guard let requested, let located, located.orderId == requested else { return }
            openedOrderID = OrderPageReadback.openedID(requested: requested, events: located.originalEvents)
        } catch {
            openedOrderID = nil
        }
    }
    @ViewBuilder private func ticketEntry(order: ProfileOrder, tickets: any TicketWalletReading) -> some View {
        let renderedPresentation = ticketPresentationID
        let target = ProfileOrderTicketTarget(order: order, requestedID: id, origin: reader, tickets: tickets)
        Button {
            guard ticketEntryVisible, ticketTarget == nil, renderedPresentation == ticketPresentationID,
                  let target, target.matches(origin: reader, tickets: tickets) else { return }
            ticketTarget = target
        } label: { Label("orderTicketEntry.open", systemImage: "ticket") }
            .disabled(target == nil || !ticketEntryVisible)
            .accessibilityIdentifier("orderTicketEntry.open")
        Text(target == nil ? "orderTicketEntry.unavailable" : "orderTicketEntry.freshRead")
            .font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
    }
    private func retireTicketEntry() { ticketTarget = nil; ticketPresentationID = UUID() }
}

/// Presentation only; the enclosing ProfileReadScreen owns the existing reader/scope lifetime.
struct ProfileOrderTicketScheduleRows: View {
    let order: ProfileOrder
    var body: some View {
        let schedule = ProfileOrderSchedulePresentation(order)
        if schedule.isTicket {
            Text("profileTicketSchedule.title").font(.body.weight(.medium))
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("profile.order.ticketSchedule")
            ProfileOrderTicketTimeRow(label: "profile.orders.start", value: schedule.start)
            ProfileOrderTicketTimeRow(label: "profile.orders.end", value: schedule.end)
        } else {
            if schedule.start != .absent || schedule.end != .absent {
                Text("profileTicketSchedule.ownerTimes").font(.footnote).foregroundStyle(.secondary)
                    .accessibilityIdentifier("profile.order.ownerSchedule")
            }
            if schedule.start != .absent { ProfileOrderTicketTimeRow(label: "profile.orders.start", value: schedule.start) }
            if schedule.end != .absent { ProfileOrderTicketTimeRow(label: "profile.orders.end", value: schedule.end) }
        }
    }
}
struct ProfileOrderSchedulePresentation {
    let isTicket: Bool
    let start: ProfileOrderTicketTime
    let end: ProfileOrderTicketTime
    init(_ order: ProfileOrder) {
        if let schedule = order.ticketSchedule {
            isTicket = true; start = schedule.start; end = schedule.end
        } else {
            func source(_ value: String?) -> ProfileOrderTicketTime {
                guard let value, !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return .absent }
                return .source(value)
            }
            isTicket = false; start = source(order.startDate); end = source(order.endDate)
        }
    }
}
struct ProfileOrderTicketTimeRow: View {
    let label: LocalizedStringKey
    let value: ProfileOrderTicketTime
    @Environment(\.timeZone) private var phoneTimeZone
    var body: some View {
        LabeledContent(label) {
            if let display = value.display(phoneTimeZone: phoneTimeZone) {
                Text(verbatim: display).textSelection(.enabled).monospacedDigit()
            } else if case .source(let raw) = value {
                VStack(alignment: .trailing, spacing: 4) {
                    Text(verbatim: raw).textSelection(.enabled)
                    Text("profileTicketSchedule.unparsed").font(.footnote).foregroundStyle(.secondary)
                }.fixedSize(horizontal: false, vertical: true)
            } else { Text("profile.orders.unknown") }
        }
    }
}

/// FIN-17-5 (handoff MC-35, MP hero 578:2298): paid amount, then the order name and a status chip, before any row.
private struct ProfileOrderHeroSection: View {
    let order: ProfileOrder
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.locale) private var heroLocale
    private var title: String? {
        let value = order.title?.trimmingCharacters(in: .whitespacesAndNewlines)
        return value?.isEmpty == false ? value : nil
    }
    private var statusText: String? {
        let value = order.statusText?.trimmingCharacters(in: .whitespacesAndNewlines)
        return value?.isEmpty == false ? value : nil
    }
    private var stateKey: LocalizedStringKey {
        switch order.registrationState {
        case .awaitingPayment: return "profile.orders.awaitingPayment"
        case .registered: return "profile.orders.registered"
        case .cancelled: return "profile.orders.cancelled"
        case .expired: return "profile.orders.expired"
        case .unknown: return "profile.orders.unknown"
        }
    }
    var body: some View {
        // vf 12-11: MP `.hero` 474 rpx tall.
        CYFullBleedHero(height: typeSize.isAccessibilitySize ? 310 : vfOrdersRpx(474), blurStart: 0.36) {
            heroCover
        } caption: {
            // vf 12-11: MP `.hero-text`: amount (80 rpx, 600), route name (font-title, 600, 8 rpx above), then the
            // status pill 16 rpx below, all constant white over the photo.
            VStack(alignment: .leading, spacing: vfOrdersRpx(8)) {
                // D-119: hero amount is money.amount(actualPaidAmount). Missing and 0 paint ¥0.
                // Whole yuan has no fraction. A missing time is not painted as money.
                Text(verbatim: profileOrderHeroAmount(order.actualPaidAmount, locale: heroLocale))
                    .cyText(.dataXL, weight: .semibold).foregroundStyle(CYDS.Tone.onMedia)
                if let title {
                    Text(verbatim: title).cyText(.sectionTitle, weight: .semibold).foregroundStyle(CYDS.Tone.onMedia)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 2).fixedSize(horizontal: false, vertical: true)
                }
                // G8 wallet-orders: MP hero pill is `info.statusText = summary.text` (index.js:1019), the same
                // utils/order-status word as the list card (待支付 / 未开始 / 正在退款 / 退款成功 …), not the raw registration state.
                // vf 12-11: MP `.hero-pill`: micro 600 on rgba(0,0,0,.55), min-height 56 rpx, side padding space-2-5.
                Text(LocalizedStringKey(order.historyTagKey()))
                    .cyText(.micro, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.onMedia)
                    .padding(.horizontal, vfOrdersRpx(20))
                    .frame(minHeight: vfOrdersRpx(56))
                    .background(Color.black.opacity(0.55), in: Capsule())
                    .padding(.top, vfOrdersRpx(8))
                    .accessibilityIdentifier("profile.order.detail.statusPill")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, max(0, vfOrdersRpx(40) - CYDS.Space.pageX))
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("profile.order.detail.hero")
        }
    }

    @ViewBuilder private var heroCover: some View {
        if let url = QuestifyCardArtwork.safeURL(order.coverURL) {
            CYCachedAsyncImage(url.absoluteString, role: .cover)
        } else {
            MPAsset.BannerCover.routeCityCover
                .resizable()
                .scaledToFill()
        }
    }
}

private struct ProfileOrderStatus: View {
    let order: ProfileOrder
    private var stateKey: LocalizedStringKey {
        switch order.registrationState {
        case .awaitingPayment: return "profile.orders.awaitingPayment"
        case .registered: return "profile.orders.registered"
        case .cancelled: return "profile.orders.cancelled"
        case .expired: return "profile.orders.expired"
        case .unknown: return "profile.orders.unknown"
        }
    }
    var body: some View {
        if let status = order.statusText, !status.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { Text(verbatim: status) }
        else { Text(stateKey) }
    }
}
private struct ProfileRefundStatus: View {
    let code: Int
    var body: some View {
        switch code {
        case 0: Text("profile.orders.refunding")
        case 1, 4: Text("profile.orders.refunded")
        case 2: Text("profile.orders.refundManualPending")
        case 3: Text("profile.orders.refundManualReview")
        case 5: Text("profile.orders.refundQueued")
        case 6: Text("profile.orders.refundDispatching")
        default: Text("profile.orders.unknown")
        }
    }
}

/// Source STATE_TITLE card: title, server orderHint and the projected state tag.
private struct ProfileOrderStateNoticeSection: View {
    let order: ProfileOrder
    @Environment(\.dynamicTypeSize) private var typeSize
    /// a11y-dt r3: title and state tag stack at accessibility sizes instead of squeezing side by side.
    private var headerLayout: AnyLayout {
        typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
    }
    var body: some View {
        // Evaluated on render like the source detail; the card never triggers a read.
        if let notice = order.stateNotice() {
            VFOrderDetailSection {
                // vf 12-11: MP `.state-notice` (稿 578:2313): title font-body 600 primary, the tag caption 600 on the
                // right, the hint caption tertiary space-2 below.
                VStack(alignment: .leading, spacing: vfOrdersRpx(16)) {
                    headerLayout {
                        Text(LocalizedStringKey(notice.titleKey)).cyText(.bodyCompact, weight: .semibold).foregroundStyle(CYDS.Tone.text)
                            .accessibilityAddTraits(.isHeader)
                            .accessibilityIdentifier("profile.order.detail.stateTitle")
                        if !typeSize.isAccessibilitySize { Spacer(minLength: 8) }
                        Text(LocalizedStringKey(notice.tagKey)).cyText(.caption, weight: .semibold).foregroundStyle(CYDS.Tone.text3)
                            .accessibilityIdentifier("profile.order.detail.stateTag")
                    }
                    if let hint = notice.hint { Text(verbatim: hint).cyText(.caption).foregroundStyle(CYDS.Tone.text3) }
                }.accessibilityElement(children: .contain)
            }
        }
    }
}

/// R7-MEM-17-2: MP `refundDeadlineDisplay || 支付成功后将按订单退款截止时间判断是否可原路退款。`, plus
/// 本单未收取费用 for a free order. The settle-stage 退款进度 rows need Core fields (see receipt).
private struct ProfileOrderRefundPolicyText: View {
    let order: ProfileOrder
    @Environment(\.locale) private var locale
    private var c: CoreLoopCopy { CoreLoopCopy(locale: locale) }
    /// MP index.js:1047-1048: a topic order (ownerType 1) names its 主理人, a session its 主办方.
    private var organizerLine: String {
        let topic = order.ownerType == 1
        let label = topic ? c.t("主理人", "Host") : c.t("主办方", "Organizer")
        let named = order.organizerName?.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = named?.isEmpty == false ? named! : (topic ? c.t("主题主理人", "Theme host") : c.t("活动主办方", "Event organizer"))
        return appLocalized("g6a11y.labelValue \(label) \(name)", locale: locale)
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let deadline = order.refundDeadlineDisplay?.trimmingCharacters(in: .whitespacesAndNewlines), !deadline.isEmpty {
                Text(verbatim: deadline).foregroundStyle(.primary)
            } else {
                Text(verbatim: c.t("支付成功后将按订单退款截止时间判断是否可原路退款。", "After payment, the order’s refund deadline decides whether it can be refunded to the original method."))
                    .foregroundStyle(.primary)
            }
            if order.isSourceFreeOrder {
                Text(verbatim: c.t("本单未收取费用。如需咨询报名安排，请联系客服。", "This order was free. For questions about your booking, contact support."))
                    .font(.footnote).foregroundStyle(.secondary)
            }
            // G8 wallet-orders: MP refund-org (wxml:333) 主理人 / 主办方：name, with the source fallback names.
            Text(verbatim: organizerLine).font(.footnote).foregroundStyle(.secondary)
                .accessibilityIdentifier("profile.order.detail.organizer")
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("profile.order.detail.refundPolicy")
    }
}

/// Known source codes are labeled; any other code stays visible as a raw value.
private struct ProfileOrderCodeText: View {
    let label: ProfileOrderCodeLabel
    var body: some View {
        switch label {
        case .key(let key): Text(LocalizedStringKey(key))
        case .raw: Text(verbatim: "—").accessibilityLabel(Text("topic.countUnknown"))
        }
    }
}

/// D-119 (`utils/wxs/money.wxs` `amount`): undefined, null, empty, and a real 0 all paint ¥0.
/// A non-zero amount keeps `ProfileOrderYuan`.
private func profileOrderLiveAmount(_ amount: Decimal?, locale: Locale) -> String {
    guard let amount, amount != .zero else { return profileOrderZeroYuan(locale: locale) }
    return ProfileOrderYuan.text(amount, locale: locale)
}

/// Chinese paints the MP `¥0`; other languages read the shared money label (`¥0.00`).
private func profileOrderZeroYuan(locale: Locale) -> String {
    guard LocaleDisplay.isChinese(locale) else { return LocaleDisplay.money(Decimal.zero, locale: locale) }
    return LocaleDisplay.currencySymbol(locale: locale) + "0"
}

/// Hero `amount()`: missing and 0 are ¥0. Whole yuan drops the fraction (39 → ¥39, 29.90 → ¥29.9, 12.35 stays ¥12.35).
/// Other languages read the shared money label (`LocaleDisplay.money`).
private func profileOrderHeroAmount(_ amount: Decimal?, locale: Locale) -> String {
    guard let amount, !amount.isNaN else { return profileOrderZeroYuan(locale: locale) }
    var rounded = Decimal()
    var value = amount
    NSDecimalRound(&rounded, &value, 2, .plain)
    if rounded == .zero { return profileOrderZeroYuan(locale: locale) }
    guard LocaleDisplay.isChinese(locale) else { return LocaleDisplay.money(rounded, locale: locale) }
    let negative = rounded < 0
    let magnitude = negative ? -rounded : rounded
    let body = profileOrderTrimmedYuan(NSDecimalNumber(decimal: magnitude).stringValue)
    return LocaleDisplay.currencySymbol(locale: locale) + (negative ? "-" : "") + body
}

/// `39`, `39.0`, and `39.00` stay whole. A single trailing tenth zero drops (`29.90` → `29.9`).
private func profileOrderTrimmedYuan(_ raw: String) -> String {
    guard let dot = raw.firstIndex(of: ".") else { return raw }
    var fraction = String(raw[raw.index(after: dot)...])
    while fraction.last == "0" { fraction.removeLast() }
    if fraction.isEmpty { return String(raw[..<dot]) }
    return String(raw[..<dot]) + "." + fraction
}

/// Owner decision #9 (11-24): money shows two decimals (¥12.50) through the one shared formatter.
/// `OwnedOrderMoneyText` keeps the exact decimal digits; `MoneyDisplay.text` pads them lexically (no Double).
enum ProfileOrderYuan {
    static func text(_ amount: Decimal) -> String { text(amount, locale: .current) }
    /// i18n r1: Chinese keeps `¥x`; other languages go through `LocaleDisplay.money` (narrow `¥x`).
    static func text(_ amount: Decimal, locale: Locale) -> String {
        let raw = OwnedOrderMoneyText.string(amount)
        guard LocaleDisplay.isChinese(locale) else { return LocaleDisplay.money(text: raw, locale: locale) }
        return "¥" + MoneyDisplay.text(raw)
    }
}

/// FIN-17-2: real money reads "¥x" like the MP and the list row, with no currency caveat.
private struct ProfileOrderAmountLabel: View {
    let amount: Decimal?
    var body: some View {
        if let amount {
            Text(verbatim: ProfileOrderYuan.text(amount)).monospacedDigit().foregroundStyle(.primary)
        } else { Text("activity.priceUnknown").foregroundStyle(.secondary) }
    }
}

extension ProfileOrder {
    /// V-20: 票价 has no unit or original snapshot on this model, so `amount()` paints ¥0.
    /// A free signup keeps the unit form (`¥0 ×` quantity). Any other missing price is the total form, with no ×.
    func sourceTicketPriceLine(locale: Locale) -> String {
        let zero = profileOrderZeroYuan(locale: locale)
        guard isSourceFreeOrder else { return zero }
        let quantity = (orderNum ?? 0) > 0 ? (orderNum ?? 1) : 1
        return zero + " × " + String(quantity)
    }
    /// G8 wallet-orders: MP 票种 row value `{ticketName} × {orderQty}` (orderQty = orderNum when > 0, else 1). Nil without a name.
    var sourceTicketQuantityText: String? {
        guard let name = ticketName?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty else { return nil }
        let quantity = (orderNum ?? 0) > 0 ? (orderNum ?? 1) : 1
        return name + " × " + String(quantity)
    }
    /// G8 wallet-orders: MP 微信实付 also labels refunding / refunded orders (wxml:103); otherwise 微信待付.
    var isRefundStateForPaidLabel: Bool {
        let state = historyState()
        return state == .refunding || state == .refunded
    }

    /// MP `cancelRegistration` label by state: unpaid → 取消订单, paid free → 取消报名, paid and refundable → 申请退款.
    /// Nil when no self-service exit applies (verified, closed, refund already applied, or unknown state).
    var selfServiceExitKey: String? {
        guard verificationStatus == 0 else { return nil }
        if registrationStatus == 1, paymentStatus == 1 { return "profile.orderExit.cancel" }
        if registrationStatus == 2, paymentStatus == 2 {
            if isSourceFreeOrder { return "profile.orderExit.cancelSignup" }
            return refundable == true ? "profile.orderExit.refund" : nil
        }
        return nil
    }

    /// R7-MEM-16-1 card label (MP order-history index.wxml:84-90). A refundable paid order reads 取消并退款 and
    /// shows only while the refund switch is on; the other exits keep the detail label.
    var cardExitKey: String? {
        guard let key = selfServiceExitKey else { return nil }
        guard key == "profile.orderExit.refund" else { return key }
        return ReleaseMoneyWriteSwitch.refundEnabled ? "profile.orderExit.cancelRefund" : nil
    }

    /// R7-MEM-16-1: MP index.wxml:84-90 立即支付 on an unpaid card, while the payment switch is on.
    var cardPayNowShown: Bool {
        verificationStatus == 0 && registrationStatus == 1 && paymentStatus == 1 && ReleaseMoneyWriteSwitch.paymentEnabled
    }
}

/// FIN-17-3: opens the invoice pages from an order. Set by the session host; nil hides the links, not the status.
private struct ProfileOrderInvoicePresentationKey: EnvironmentKey {
    static let defaultValue: (@MainActor () -> InvoiceLaunchPresentation?)? = nil
}

extension EnvironmentValues {
    var profileOrderInvoicePresentation: (@MainActor () -> InvoiceLaunchPresentation?)? {
        get { self[ProfileOrderInvoicePresentationKey.self] }
        set { self[ProfileOrderInvoicePresentationKey.self] = newValue }
    }
}

/// FIN-17-3: MP 发票 block (scene-member-order-detail index.wxml:217-237): 开票状态, 发票号 when issued,
/// 申请开票 when not applied, 发票申请 → detail while issuing or issued. Paused keeps only the status row.
@MainActor struct ProfileOrderInvoiceSection: View {
    let order: ProfileOrder
    @Environment(\.profileOrderInvoicePresentation) private var makeInvoice

    var body: some View {
        if let state = order.invoiceState, !order.isSourceFreeOrder {
            // vf 12-11: MP 发票 `.sec-title` + `.ocard` (scene-member-order-detail wxml:217-237).
            VStack(alignment: .leading, spacing: vfOrdersRpx(24)) {
                Text("profile.orderInvoice.section")
                    .cyText(.cardTitle, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, max(0, vfOrdersRpx(48) - CYDS.Space.x4))
                VStack(alignment: .leading, spacing: vfOrdersRpx(28)) {
                    LabeledContent("profile.orderInvoice.state") { Text(stateKey(state)) }
                        .accessibilityIdentifier("profile.order.invoice.state")
                    if state == .issued, let number = order.invoiceNo {
                        Divider().overlay(CYDS.Tone.hairline)
                        LabeledContent("profile.orderInvoice.number") { Text(verbatim: number).monospacedDigit().speechSpellsOutCharacters().textSelection(.enabled) }
                    }
                    if let makeInvoice, let model = makeInvoice() {
                        if state == .notApplied {
                            Divider().overlay(CYDS.Tone.hairline)
                            NavigationLink { InvoiceLaunchApplyView(model: model) } label: {
                                HStack {
                                    Text("profile.orderInvoice.apply").foregroundStyle(CYDS.Tone.link)
                                    Spacer(minLength: 8)
                                    Image(systemName: "chevron.right").cyText(.caption, weight: .semibold).foregroundStyle(CYDS.Tone.text3)
                                        .accessibilityHidden(true)
                                }
                                .frame(minHeight: CYDS.Size.touch)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("profile.order.invoice.apply")
                        } else if state != .paused, let application = order.invoiceApplicationID {
                            Divider().overlay(CYDS.Tone.hairline)
                            NavigationLink { InvoiceLaunchDetailView(model: model, applicationID: application) } label: {
                                HStack {
                                    Text("profile.orderInvoice.application").foregroundStyle(CYDS.Tone.link)
                                    Spacer(minLength: 8)
                                    Image(systemName: "chevron.right").cyText(.caption, weight: .semibold).foregroundStyle(CYDS.Tone.text3)
                                        .accessibilityHidden(true)
                                }
                                .frame(minHeight: CYDS.Size.touch)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("profile.order.invoice.detail")
                        }
                    }
                }
                .cyText(.meta, weight: .medium)
                .labeledContentStyle(VFOrderDetailRowStyle())
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, vfOrdersRpx(32))
                .padding(.vertical, vfOrdersRpx(28))
                .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: vfOrdersRpx(40), style: .continuous))
            }
        }
    }

    private func stateKey(_ state: ProfileOrderInvoiceState) -> LocalizedStringKey {
        switch state {
        case .notApplied: return "profile.orderInvoice.notApplied"
        case .issuing: return "profile.orderInvoice.issuing"
        case .issued: return "profile.orderInvoice.issued"
        case .paused: return "profile.orderInvoice.paused"
        }
    }
}

/// vf 12-11: mini-program rpx to points on the 375 pt design width (rpx × 375 / 750).
fileprivate func vfOrdersRpx(_ v: CGFloat) -> CGFloat { v * 0.5 }

/// vf 12-11: MP `.orderbox_li` (scene-member-order-history index.wxss) on the order page: `--cy-bg-card`
/// (`--cy-color-bg-surface`, a 4 % white lift on the black page), radius-lg 32 rpx, 2 rpx `--cy-border-card`, padding space-4 at
/// the top and sides and none at the foot (the 实付款 row brings its own), page-x from the screen edge.
private struct VFOrderHistoryCard<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: vfOrdersRpx(32), style: .continuous)
        content
            .padding(.top, vfOrdersRpx(32))
            .padding(.horizontal, vfOrdersRpx(32))
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.white.opacity(0.04), in: shape)
            .overlay {
                shape.strokeBorder(CYDS.Tone.hairline, lineWidth: vfOrdersRpx(2))
                    .allowsHitTesting(false)
            }
            .padding(.horizontal, CYDS.Space.pageX)
    }
}

/// vf 12-11: MP `.orderbut1` / `.orderbut2` visual pill: 56 rpx tall, radius-lg, weight 500, inside an 88 rpx hit box.
/// Outlined (`--cy-border-line`, `--cy-text-body`) for 取消订单 / 取消报名 / 取消并退款, solid white for 立即支付.
private struct VFOrderCardButtonLabel: View {
    let title: Text
    let solid: Bool
    let minWidth: CGFloat
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: vfOrdersRpx(32), style: .continuous)
        title
            .cyText(.bodyCompact, weight: .medium)
            .foregroundStyle(solid ? CYDS.Tone.onAccent : CYDS.Tone.text2)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, vfOrdersRpx(16))
            .frame(minWidth: minWidth, minHeight: vfOrdersRpx(56))
            .background(solid ? CYDS.Tone.accent : Color.clear, in: shape)
            .overlay {
                if !solid {
                    shape.strokeBorder(Color.white.opacity(0.16), lineWidth: vfOrdersRpx(2))
                }
            }
            .frame(minHeight: CYDS.Size.touch)
            .contentShape(Rectangle())
    }
}

/// vf 12-11: MP `.orderbut2.orderbut-play` 查看详情 / 查看退款详情 / 查看处理进度: a 52 rpx secondary pill
/// (`--cy-color-bg-surface-strong`, caption 600, space-3 side padding) in the card's 88 rpx row.
private struct VFOrderDetailPill: View {
    let title: Text
    var body: some View {
        title
            .cyText(.caption, weight: .semibold)
            .foregroundStyle(CYDS.Tone.text)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, vfOrdersRpx(24))
            .frame(minHeight: vfOrdersRpx(52))
            .background(CYDS.Tone.fieldFocused, in: Capsule())
            .frame(minHeight: CYDS.Size.touch)
    }
}

/// vf 12-11: MP order detail section (scene-member-order-detail index.wxss, 稿 578:2298 D07): `.sec-title` outside the
/// card (34 rpx, 600, primary; space-5 above, space-3 below), then `.ocard` (`--cy-color-bg-surface`, radius 36 → xl
/// 40 rpx, 32 rpx side padding) whose `.orow` rows are label (font-label 500 secondary) left and value (font-label 500
/// primary) right with 28 rpx above and below. A `cy-card` section (退款与客服) keeps its title inside (font-body 700).
private struct VFOrderDetailSection<Content: View>: View {
    private let title: LocalizedStringKey?
    private let titleInside: Bool
    private let content: Content

    init(_ title: LocalizedStringKey? = nil, titleInside: Bool = false, @ViewBuilder content: () -> Content) {
        self.title = title
        self.titleInside = titleInside
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: vfOrdersRpx(24)) {
            if let title, !titleInside {
                Text(title)
                    .cyText(.cardTitle, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, max(0, vfOrdersRpx(48) - CYDS.Space.x4))
            }
            VStack(alignment: .leading, spacing: vfOrdersRpx(28)) {
                if let title, titleInside {
                    Text(title)
                        .cyText(.bodyCompact, weight: .bold)
                        .foregroundStyle(CYDS.Tone.text)
                        .accessibilityAddTraits(.isHeader)
                }
                content
            }
            .cyText(.meta, weight: .medium)
            .labeledContentStyle(VFOrderDetailRowStyle())
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, vfOrdersRpx(32))
            .padding(.vertical, vfOrdersRpx(28))
            .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: vfOrdersRpx(40), style: .continuous))
        }
        .padding(.horizontal, CYDS.Space.pageX)
    }
}

/// vf 12-11: MP `.orow`: label secondary on the left, value primary and right-aligned (it wraps, never truncates).
private struct VFOrderDetailRowStyle: LabeledContentStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: vfOrdersRpx(24)) {
            configuration.label
                .foregroundStyle(CYDS.Tone.text2)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            configuration.content
                .foregroundStyle(CYDS.Tone.text)
                .multilineTextAlignment(.trailing)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}
