import SwiftUI
import CheinDesign
import CheinAssets

struct L13OrderListView: View {
    let state: String
    @EnvironmentObject private var session: L13Session
    @Environment(\.cheinLang) private var lang
    @State private var live: String
    @State private var hasScrolled = false
    @State private var tab = 0
    @State private var retrying = false
    /// Live: unpaid orders whose 取消订单 is on its way (one request per order).
    @State private var cancelling: Set<String> = []

    init(state: String) {
        self.state = state
        _live = State(initialValue: state)
    }

    /// `FILTER` (zzz-r2-1219f.js order-list): 全部 · 进行中 · 已完成 · 售后.
    private var tabs: [CheinCopy] {
        [L13Copy.all, L13ParityCopy.activeTab, L13Copy.completed, L13ParityCopy.afterSalesTab]
    }

    private func matches(_ status: L13OrderStatus, _ tab: Int) -> Bool {
        switch tab {
        case 1: return ([.pendingPayment, .notStarted, .inProgress, .nonRefundable] as [L13OrderStatus]).contains(status)
        case 2: return status == .completed
        case 3: return ([.refunding, .refunded, .manualRefund, .cancelled] as [L13OrderStatus]).contains(status)
        default: return true
        }
    }

    private var isLive: Bool { live == "normal" || live == "partial" }

    private var visible: [L13Order] {
        let key = isLive ? tab : 0
        return session.orders.filter { matches($0.status, key) }
    }

    /// Orders of one month share one `.tb2-mh` header and one card, newest month first (a month never repeats);
    /// within a month the list keeps its order. A number without a date gets no header and goes last.
    private var groups: [L13OrderGroup] {
        var out: [L13OrderGroup] = []
        let rank: (L13Order) -> Int = { order in
            L13OrderMonth.key(order.number).map { $0.year * 12 + $0.month } ?? Int.min
        }
        let byMonth = visible.enumerated()
            .sorted { lhs, rhs in
                let (a, b) = (rank(lhs.element), rank(rhs.element))
                return a == b ? lhs.offset < rhs.offset : a > b
            }
            .map(\.element)
        for order in byMonth {
            let month = L13OrderMonth.key(order.number)
            let id = month.map { "\($0.year)-\($0.month)" } ?? "none"
            if out.isEmpty == false, out[out.count - 1].key == id {
                out[out.count - 1].orders.append(order)
            } else {
                let title = month.map { L13OrderMonth.title(year: $0.year, month: $0.month) }
                out.append(L13OrderGroup(id: id + "#\(out.count)", key: id, title: title, orders: [order]))
            }
        }
        return out
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                L13ScrollProbe()
                L13LargeTitle(copy: L13Copy.orders)
                if showsTabs {
                    L13SegmentBar(tabs: tabs, selected: isLive ? tab : 0) { index in
                        select(index)
                    }
                }
                bodyContent
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .coordinateSpace(name: "l13scroll")
        .refreshable { await pullRefresh() }
        .background { CheinAmbientGround() }
        .modifier(L13Chrome(title: L13Copy.orders, showsHeading: false, clear: !hasScrolled, trailing: nil))
        .toolbar {
            // `nav.right: [{ icon: 'doc', label: 发票, push: 'invoice-list' }]`, only where invoices are open for
            // this player (never a way into 发票功能暂未开放).
            if session.invoicesOpen {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { session.go("invoice-list") } label: {
                        Image(systemName: "doc.text")
                            .font(.chein(.body, weight: .semibold))
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(L13PressStyle())
                    .foregroundStyle(CheinColor.textPrimary)
                    .accessibilityLabel(Text(L13ParityCopy.invoices.text(lang)))
                }
            }
        }
        .onPreferenceChange(L13ScrollMinY.self) { y in
            hasScrolled = y < -1
        }
        .task { await reloadLive() }
    }

    /// The prototype draws the segmented control over the list, its skeleton and its error only.
    private var showsTabs: Bool {
        isLive || live == "loading" || live == "error"
    }

    /// Live: read the owner's orders and show the page's loading / empty / error / signed-out state from them.
    /// Live data reads them in every state (the picture states seed samples only). Coming back to a list that is
    /// already shown keeps it while the read runs (no skeleton); a failed read over it is `partial`, as a pull.
    private func reloadLive() async {
        guard let data = session.data else { return }
        let shown: Bool = isLive && !session.orders.isEmpty
        if !shown { live = "loading" }
        let next: String = await session.l13LoadOrders(data)
        live = (next == "error" && shown) ? "partial" : next
    }

    /// Live pull-to-refresh: keeps the shown orders; a failed re-read over them is `partial` (订单刷新失败).
    private func pullRefresh() async {
        guard let data = session.data else { return }
        let had: Bool = isLive && !session.orders.isEmpty
        let next: String = await session.l13LoadOrders(data)
        live = (next == "error" && had) ? "partial" : next
    }

    @ViewBuilder
    private var bodyContent: some View {
        switch live {
        // `zzz-r2-1219f.js` order-list: R2.signedOut / noPerm / skeleton('list') / error / empty.
        case "signed-out":
            L13StatusBlock(title: L13StateCopy.signedOutTitle, symbol: "person.fill", actionTitle: L13StateCopy.signIn) {
                session.go("login")
            }
        case "no-permission":
            L13StatusBlock(title: L13StateCopy.ordersNoPerm, detail: L13StateCopy.noPermDetail, symbol: "lock.fill")
        case "loading":
            L13Skeleton(rows: 5)
                .padding(.top, CheinRadius.xs)
        case "error":
            L13StatusBlock(title: L13StateCopy.ordersError, detail: L13StateCopy.errorDetail, symbol: "wifi.slash", actionTitle: L13StateCopy.tryAgain) {
                recover()
            }
        case "empty":
            L13StatusBlock(title: L13StateCopy.ordersEmpty, detail: L13StateCopy.ordersEmptyDetail, symbol: "ticket.fill", actionTitle: L13StateCopy.explore) {
                session.go("topic-list")
            }
        default:
            if live == "partial" {
                L13Banner(copy: L13Copy.refreshFailed, tone: .err, actionTitle: L13Copy.retry) {
                    recover()
                }
                .padding(.top, CheinSpace.side)
            }
            if visible.isEmpty {
                L13StatusBlock(title: L13Copy.filterEmptyTitle, symbol: "tray", actionTitle: L13Copy.viewAllOrders, primary: false) {
                    tab = 0
                    session.pulse(.selection)
                }
            } else {
                // `.tb2-grp`: a month header over one `.r2-list` of compact rows.
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(groups.enumerated()), id: \.element.id) { index, group in
                        if let title = group.title {
                            L13GroupHeader(title: title.text(lang), first: index == 0)
                        } else {
                            Color.clear.frame(height: index == 0 ? 20 : 28)
                                .accessibilityHidden(true)
                        }
                        L13ListCard {
                            ForEach(Array(group.orders.enumerated()), id: \.element.id) { row, order in
                                orderRow(order, divider: row > 0)
                            }
                        }
                    }
                }
                .animation(CheinMotion.push, value: visible.map(\.id))
            }
        }
    }

    /// `olRow`: cover, title, time, then price over the status dot; tap opens the order, long-press offers its actions.
    private func orderRow(_ order: L13Order, divider: Bool) -> some View {
        let tone = L13DotTone.order(order.status)
        let price: String = (order.free || order.wechat <= 0) ? L13ParityCopy.free.text(lang) : L13Money.compact(order.wechat)
        return Button {
            open(order)
        } label: {
            L13RowLabel(
                title: order.title.text(lang),
                subtitle: order.timeLine.text(lang),
                lead: .picture(path: L13Pictures.order(order.id), url: order.coverURL),
                divider: divider
            ) {
                L13ValueColumn(
                    amount: price,
                    dot: L13StatusDot(title: order.statusText.text(lang), color: tone.color, live: tone.live)
                )
            }
        }
        .buttonStyle(L13RowPressStyle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text([order.title.text(lang), order.timeLine.text(lang), price, order.statusText.text(lang)].filter { !$0.isEmpty }.joined(separator: "，")))
        .accessibilityAddTraits(.isButton)
        .contextMenu {
            Button { open(order) } label: {
                Label(L13ParityCopy.viewDetails.text(lang), systemImage: "doc.text")
            }
            if canRequestRefund(order) {
                Button {
                    session.orderID = order.id
                    session.go("refund", params: ["id": order.id])
                } label: {
                    Label(L13ParityCopy.requestRefund.text(lang), systemImage: "arrow.uturn.backward")
                }
            }
            if canCancelUnpaid(order) {
                Button(role: .destructive) { cancelUnpaid(order) } label: {
                    Label(L13Copy.cancelOrder.text(lang), systemImage: "xmark.circle")
                }
            }
            Button {
                session.copyOutcome(order.number, L13Copy.orderCopied)
            } label: {
                Label(L13ParityCopy.copyOrderNumber.text(lang), systemImage: "doc.on.doc")
            }
        }
    }

    /// Owner 12-19 #4 / #40: orders are read-only, plus 申请退款 while the order can still be refunded.
    private func canRequestRefund(_ order: L13Order) -> Bool {
        order.status == .notStarted && !order.free && order.canRefund != false
    }

    /// MP order-history `cancelOrder` (wxml:85): live only, for an unpaid order with no cancel on its way.
    private func canCancelUnpaid(_ order: L13Order) -> Bool {
        session.data != nil && order.status == .pendingPayment && !cancelling.contains(order.id)
    }

    /// The same dialog and request as order-detail's 取消订单; the row then shows the server's state.
    private func cancelUnpaid(_ order: L13Order) {
        guard let data = session.data, !cancelling.contains(order.id) else { return }
        let id = order.id
        session.ask(L13Dialog(
            title: L13Copy.cancelOrderTitle,
            message: L13Copy.cancelOrderMessage,
            confirm: L13Copy.cancelOrder,
            cancel: L13Copy.notNow,
            destructive: true,
            onConfirm: {
                guard !cancelling.contains(id) else { return }
                cancelling.insert(id)
                Task {
                    _ = await session.l13Finish(await data.cancelOrder(id: id), orderID: id, success: L13Copy.cancelledToast, data: data)
                    cancelling.remove(id)
                }
            }
        ))
    }

    private func open(_ order: L13Order) {
        session.orderID = order.id
        session.go("order-detail", params: ["id": order.id])
    }

    private func recover() {
        guard retrying == false else { return }
        retrying = true
        if session.data != nil {
            let fromPartial: Bool = live == "partial"
            Task {
                if fromPartial { await pullRefresh() } else { await reloadLive() }
                retrying = false
                if live == "normal" { session.pulse(.success) }
            }
            return
        }
        Task {
            try? await Task.sleep(nanoseconds: 900_000_000)
            retrying = false
            live = "normal"
            session.pulse(.success)
        }
    }

    private func select(_ index: Int) {
        if live == "loading" || live == "error" {
            session.toast(L13Copy.filterAfterLoad, haptic: .warning)
            return
        }
        guard isLive, tab != index else { return }
        tab = index
        session.pulse(.selection)
    }
}

/// One month of 我的订单.
struct L13OrderGroup: Identifiable {
    let id: String
    let key: String
    let title: CheinCopy?
    var orders: [L13Order]
}

/// `.ticketing-b-ob:active { transform: scale(.985) }`: pressing the card body or its amount presses the whole card.
struct L13CardPressStyle: ButtonStyle {
    @Binding var pressed: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Rectangle())
            .onChange(of: configuration.isPressed) { _, new in pressed = new }
    }
}
