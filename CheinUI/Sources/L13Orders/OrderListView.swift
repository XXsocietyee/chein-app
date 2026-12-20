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
    @State private var payingID: String?
    @State private var retrying = false

    init(state: String) {
        self.state = state
        _live = State(initialValue: state)
    }

    private var filters: [(CheinCopy, L13OrderStatus?)] {
        [
            (L13Copy.all, nil),
            (L13Copy.awaitingPayment, .pendingPayment),
            (L13Copy.notStarted, .notStarted),
            (L13Copy.inProgress, .inProgress),
            (L13Copy.completed, .completed),
            (L13Copy.refunding, .refunding),
            (L13Copy.refunded, .refunded),
            (L13Copy.nonRefundable, .nonRefundable),
            (L13Copy.manual, .manualRefund)
        ]
    }

    private var visible: [L13Order] {
        let key = (live == "normal" || live == "partial") ? filters[tab].1 : nil
        return session.orders.filter { key == nil || $0.status == key }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                L13ScrollProbe()
                L13LargeTitle(copy: L13Copy.orders)
                if live != "no-permission" {
                    chipRow
                }
                bodyContent
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .coordinateSpace(name: "l13scroll")
        .refreshable { await pullRefresh() }
        .padding(.top, -16)
        .background { CheinAmbientGround() }
        .modifier(L13Chrome(title: L13Copy.orders, showsHeading: false, clear: !hasScrolled, trailing: .orderListMenu))
        .onPreferenceChange(L13ScrollMinY.self) { y in
            hasScrolled = y < -1
        }
        .task { await reloadLive() }
    }

    /// Live: read the owner's orders and show the page's loading / empty / error / signed-out state from them.
    private func reloadLive() async {
        guard state == "normal", let data = session.data else { return }
        live = "loading"
        live = await session.l13LoadOrders(data)
    }

    /// Live pull-to-refresh: keeps the shown orders; a failed re-read over them is `partial` (订单刷新失败).
    private func pullRefresh() async {
        guard state == "normal", let data = session.data else { return }
        let had: Bool = (live == "normal" || live == "partial") && !session.orders.isEmpty
        let next: String = await session.l13LoadOrders(data)
        live = (next == "error" && had) ? "partial" : next
    }

    private var chipRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(filters.indices, id: \.self) { index in
                    L13FilterChip(title: filters[index].0.text(lang), isOn: tab == index) {
                        select(index)
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, 2)
        }
    }

    @ViewBuilder
    private var bodyContent: some View {
        switch live {
        case "signed-out":
            L13StatusBlock(title: L13Copy.signedOutTitle, detail: L13Copy.signedOutDetail, symbol: "person", actionTitle: L13Copy.logIn) {
                session.go("login")
            }
        case "no-permission":
            L13StatusBlock(title: L13Copy.noPermTitle, detail: L13Copy.noPermDetail, symbol: "lock", actionTitle: L13Copy.myProjects) {
                session.go("my-projects")
            }
        case "loading":
            L13Skeleton(rows: 5, thumbs: true)
        case "error":
            L13StatusBlock(title: L13Copy.loadFailed, detail: L13Copy.loadFailedDetail, symbol: "exclamationmark.triangle", actionTitle: L13Copy.retry) {
                recover()
            }
        case "empty":
            L13StatusBlock(title: L13Copy.emptyTitle, detail: L13Copy.emptyDetail, symbol: "ticket", actionTitle: L13Copy.discover) {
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
                VStack(spacing: CheinRadius.s) {
                    ForEach(Array(visible.enumerated()), id: \.element.id) { index, order in
                        L13SwipeRow(
                            onRead: { session.toast(L13Copy.markedRead, haptic: .selection) },
                            onPin: { session.pinOrder(order.id) },
                            onMute: { session.toast(L13Copy.muted, haptic: .selection) },
                            onDelete: { session.deleteOrder(order.id) }
                        ) {
                            L13OrderCard(order: order, paying: payingID == order.id, offersPay: session.data == nil) { action in
                                handle(action, order)
                            }
                        }
                        .l13Rise(index)
                        .transition(.asymmetric(
                            insertion: .opacity.combined(with: .scale(scale: 0.98)),
                            removal: .opacity.combined(with: .move(edge: .leading))
                        ))
                    }
                }
                .animation(CheinMotion.push, value: visible.map(\.id))
                .padding(.horizontal, CheinSpace.side)
                // chips, then `<div style="height:8px">` before the first card.
                .padding(.top, CheinRadius.xs)
                L13Text(copy: L13Copy.noMoreOrders, style: .caption, color: CheinColor.textTertiary, alignment: .center)
                    .frame(maxWidth: .infinity)
                    .padding(.top, CheinSpace.side)
            }
        }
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
        if live != "normal" && live != "partial" {
            session.toast(L13Copy.filterAfterLogin, haptic: .warning)
            return
        }
        tab = index
        session.pulse(.selection)
    }

    private func handle(_ action: L13OrderAction, _ order: L13Order) {
        switch action {
        case .open:
            session.orderID = order.id
            session.go("order-detail")
        case .pay:
            pay(order)
        case .cancel:
            session.ask(L13Dialog(
                title: L13Copy.cancelOrderTitle,
                message: L13Copy.cancelOrderMessage,
                confirm: L13Copy.cancelOrder,
                cancel: L13Copy.notNow,
                destructive: true,
                onConfirm: {
                    if let data = session.data {
                        Task { _ = await session.l13Finish(await data.cancelOrder(id: order.id), orderID: order.id, success: L13Copy.cancelledToast, data: data) }
                        return
                    }
                    session.updateOrder(order.id) { $0.status = .cancelled }
                    session.toast(L13Copy.cancelledToast, haptic: .success)
                }
            ))
        case .cancelFree:
            session.ask(L13Dialog(
                title: L13Copy.cancelSignupTitle,
                message: L13Copy.cancelSignupMessage,
                confirm: L13Copy.cancelSignup,
                cancel: L13Copy.notNow,
                destructive: true,
                onConfirm: {
                    if let data = session.data {
                        // A free signup is paid (0 元): the server cancels it through cancel-refund.
                        Task { _ = await session.l13Finish(await data.refundOrder(id: order.id), orderID: order.id, success: L13Copy.signupCancelled, data: data) }
                        return
                    }
                    session.updateOrder(order.id) { $0.status = .cancelled }
                    session.toast(L13Copy.signupCancelled, haptic: .success)
                }
            ))
        case .refund:
            session.orderID = order.id
            session.go("refund")
        case .map:
            if let address = order.address { session.openMap(address) }
        }
    }

    private func pay(_ order: L13Order) {
        guard payingID == nil else { return }
        if session.data != nil {
            // The pay control is not built for a live order. Never mark one paid here.
            return
        }
        payingID = order.id
        session.pulse(.medium)
        Task {
            try? await Task.sleep(nanoseconds: 1_100_000_000)
            payingID = nil
            session.updateOrder(order.id) { $0.status = .notStarted }
            session.dialog = L13Dialog(
                title: L13Copy.paySuccess,
                message: L13Copy.paySuccessDetail,
                confirm: L13Copy.goTickets,
                cancel: L13Copy.stay,
                destructive: false,
                onConfirm: { session.go("ticket-wallet") }
            )
            session.pulse(.success)
        }
    }
}

enum L13OrderAction {
    case open, pay, cancel, cancelFree, refund, map
}

struct L13OrderCard: View {
    let order: L13Order
    var paying: Bool
    /// Previews still simulate a payment. A registered live reader does not offer one.
    var offersPay: Bool = true
    var onAction: (L13OrderAction) -> Void
    @Environment(\.cheinLang) private var lang
    @State private var pressed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // `.con`: 88×88 r8 cover, 14 pt gap, `.inf` column (head · name +6 · time +5 · addr +5).
            HStack(alignment: .top, spacing: CheinSpace.side - 2) {
                Button { onAction(.open) } label: { cover }
                    .buttonStyle(L13CardPressStyle(pressed: $pressed))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                    Button { onAction(.open) } label: {
                        VStack(alignment: .leading, spacing: 0) {
                            head
                            Text(order.title.text(lang))
                                .font(.chein(.body, weight: .bold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.top, 6)
                            HStack(spacing: 4) {
                                Image(systemName: "clock")
                                    .font(.chein(.caption))
                                Text(order.when.text(lang))
                                    .font(.chein(.caption))
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .foregroundStyle(CheinColor.textTertiary)
                            .padding(.top, 5)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(L13CardPressStyle(pressed: $pressed))
                    if let address = order.address {
                        Button { onAction(.map) } label: {
                            HStack(alignment: .firstTextBaseline, spacing: 4) {
                                Image(systemName: "mappin.and.ellipse")
                                    .font(.chein(.caption))
                                Text(address.text(lang))
                                    .font(.chein(.caption))
                                    .multilineTextAlignment(.leading)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .foregroundStyle(CheinColor.textSecondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            // Keep a 44 pt target without pushing the divider down.
                            .padding(.vertical, 12)
                            .contentShape(Rectangle())
                            .padding(.vertical, -12)
                        }
                        .buttonStyle(L13PressButtonStyle())
                        .padding(.top, 5)
                        .accessibilityLabel(Text(L13Copy.openMap(address.text(lang)).text(lang)))
                    }
                }
            }
            // `.bot`: margin-top 12, .5 px rgba(255,255,255,.08) rule, padding-top 10, min-height 40.
            Rectangle()
                .fill(CheinColor.textPrimary.opacity(0.08))
                .frame(height: 0.5)
                .padding(.top, CheinRadius.s)
            // .bot: padding-top 10, min-height 40, gap 10.
            HStack(alignment: .center, spacing: 10) {
                Button { onAction(.open) } label: {
                    amount
                        .frame(minHeight: 36, alignment: .leading)
                        .padding(.vertical, 4)
                        .contentShape(Rectangle())
                        .padding(.vertical, -4)
                }
                .buttonStyle(L13CardPressStyle(pressed: $pressed))
                Spacer(minLength: CheinSpace.side)
                actions
            }
            .padding(.top, 10)
        }
        // `.ticketing-b-ob`: 16 pt radius, 14/14/12 padding, near-black fill with an 8 % hairline.
        .padding(.horizontal, CheinSpace.side - 2)
        .padding(.top, CheinSpace.side - 2)
        .padding(.bottom, CheinRadius.s)
        .background(CheinColor.textPrimary.opacity(0.03), in: CheinRadius.continuous(CheinRadius.m))
        .overlay {
            CheinRadius.continuous(CheinRadius.m)
                .stroke(CheinColor.textPrimary.opacity(0.08), lineWidth: 0.5)
        }
        .scaleEffect(pressed ? 0.985 : 1)
        .animation(CheinMotion.pop, value: pressed)
        .accessibilityElement(children: .contain)
    }

    private var cover: some View {
        L13Thumb(path: L13Pictures.order(order.id), width: 88, height: 88, radius: CheinRadius.xs, url: order.coverURL)
    }

    /// `.head`: mode capsule (800 12/17, 0 6 padding) left, status right, min-height 18.
    private var head: some View {
        HStack(alignment: .center, spacing: 6) {
            Text(order.mode.text(lang))
                .font(.chein(.caption, weight: .heavy))
                .foregroundStyle(modeInk)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 6)
                .padding(.vertical, 1)
                .background(modeFill, in: Capsule())
            Spacer(minLength: 6)
            Text(order.status.text.text(lang))
                .font(.chein(.caption))
                .foregroundStyle(L13ToneColor.ink(order.status.tone))
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(minHeight: 18)
    }

    /// `.mode` blue on white 8 % (城市定向), `.green` on green 14 % (自由探索), `.plain` ink2 on white 10 % (活动).
    private var modeInk: Color {
        switch order.modeTone {
        case .ok: CheinColor.success
        case .mute: CheinColor.textSecondary
        default: CheinColor.accent
        }
    }

    private var modeFill: Color {
        switch order.modeTone {
        case .ok: CheinColor.success.opacity(0.14)
        case .mute: CheinColor.textPrimary.opacity(0.10)
        default: CheinColor.textPrimary.opacity(0.08)
        }
    }

    private var amount: some View {
        let label = (order.status == .pendingPayment ? L13Copy.due : L13Copy.paidLabel).text(lang)
        let colon = lang == .en ? ": " : "："
        return (
            Text(label + colon)
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textSecondary)
            + Text(L13Money.compact(order.wechat))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
        )
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder
    private var actions: some View {
        switch order.status {
        case .pendingPayment:
            HStack(spacing: CheinRadius.xs) {
                cardButton(L13Copy.cancel, access: L13Copy.cancelOrder, primary: false) { onAction(.cancel) }
                if offersPay {
                    cardButton(paying ? L13Copy.paying : L13Copy.pay, access: L13Copy.pay, primary: true, disabled: paying) { onAction(.pay) }
                }
            }
        case .notStarted:
            HStack(spacing: CheinRadius.xs) {
                if order.free {
                    cardButton(L13Copy.cancel, access: L13Copy.cancelSignup, primary: false) { onAction(.cancelFree) }
                } else {
                    cardButton(L13Copy.refund, access: L13Copy.refundTitle, primary: false) { onAction(.refund) }
                }
                cardButton(L13Copy.details, access: L13Copy.viewDetails, primary: false) { onAction(.open) }
            }
        case .inProgress:
            cardButton(L13Copy.details, access: L13Copy.viewDetails, primary: false) { onAction(.open) }
        case .manualRefund:
            cardButton(L13Copy.progress, access: L13Copy.viewProgress, primary: false) { onAction(.open) }
        case .refunding, .refunded:
            cardButton(L13Copy.refundDetails, access: L13Copy.viewRefundDetails, primary: false) { onAction(.open) }
        default:
            cardButton(L13Copy.details, access: L13Copy.viewDetails, primary: false) { onAction(.open) }
        }
    }

    private func cardButton(_ title: CheinCopy, access: CheinCopy, primary: Bool, disabled: Bool = false, _ run: @escaping () -> Void) -> some View {
        Button(action: run) {
            Text(title.text(lang))
                // .acts button: 600 12px, min-height 36, padding 0 14, rgba(255,255,255,.14) / #F8F8F8.
                .font(.chein(.caption, weight: .semibold))
                .foregroundStyle(primary ? CheinColor.primaryText : CheinColor.textPrimary)
                .lineLimit(1)
                .fixedSize()
                .padding(.horizontal, CheinSpace.side - 2)
                .frame(minHeight: 36)
                .background(primary ? CheinColor.primaryFill : CheinColor.textPrimary.opacity(0.14), in: Capsule())
                .padding(.vertical, 4)
                .contentShape(Capsule())
                .padding(.vertical, -4)
        }
        .buttonStyle(L13PressButtonStyle())
        .disabled(disabled)
        .opacity(disabled ? 0.6 : 1)
        .accessibilityLabel(Text(access.text(lang)))
    }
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
