import SwiftUI
import CheinDesign

struct L13OrderListView: View {
    let state: String
    @EnvironmentObject private var session: L13Session
    @Environment(\.cheinLang) private var lang
    @State private var live: String
    @State private var tab = 0
    @State private var payingID: String?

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
                L13LargeTitle(copy: L13Copy.orders)
                if live != "no-permission" {
                    chipRow
                        .padding(.top, CheinSpace.side)
                }
                bodyContent
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .modifier(L13Chrome(title: L13Copy.orders, showsHeading: false, trailing: .orderListMenu))
    }

    private var chipRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: CheinSpace.side) {
                ForEach(filters.indices, id: \.self) { index in
                    CheinChip(filters[index].0.text(lang), isOn: tab == index) {
                        select(index)
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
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
            L13Skeleton()
        case "error":
            L13StatusBlock(title: L13Copy.loadFailed, detail: L13Copy.loadFailedDetail, symbol: "exclamationmark.triangle", actionTitle: L13Copy.retry) {
                live = "normal"
                session.pulse(.success)
            }
        case "empty":
            L13StatusBlock(title: L13Copy.emptyTitle, detail: L13Copy.emptyDetail, symbol: "ticket", actionTitle: L13Copy.discover) {
                session.go("topic-list")
            }
        default:
            if live == "partial" {
                L13Banner(copy: L13Copy.refreshFailed, actionTitle: L13Copy.retry) {
                    live = "normal"
                    session.pulse(.success)
                }
                .padding(.top, CheinSpace.side)
            }
            if visible.isEmpty {
                L13StatusBlock(title: L13Copy.filterEmptyTitle, symbol: "tray", actionTitle: L13Copy.viewAllOrders, primary: false) {
                    tab = 0
                    session.pulse(.selection)
                }
            } else {
                VStack(spacing: CheinSpace.cardGap) {
                    ForEach(visible) { order in
                        L13SwipeRow(
                            onRead: { session.toast(L13Copy.markedRead, haptic: .selection) },
                            onPin: { session.pinOrder(order.id) },
                            onMute: { session.toast(L13Copy.muted, haptic: .selection) },
                            onDelete: { session.deleteOrder(order.id) }
                        ) {
                            L13OrderCard(order: order, paying: payingID == order.id) { action in
                                handle(action, order)
                            }
                        }
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.side)
                L13Text(copy: L13Copy.noMoreOrders, style: .caption, color: CheinColor.textTertiary, alignment: .center)
                    .frame(maxWidth: .infinity)
                    .padding(.top, CheinSpace.side)
            }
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
    var onAction: (L13OrderAction) -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            HStack(alignment: .top, spacing: CheinSpace.side) {
                RoundedRectangle(cornerRadius: CheinRadius.s, style: .continuous)
                    .fill(L13ToneColor.ink(order.modeTone).opacity(0.35))
                    .frame(width: CheinSpace.rowHeight * 2, height: CheinSpace.rowHeight)
                    .overlay {
                        Image(systemName: "map")
                            .font(.chein(.title3))
                            .foregroundStyle(CheinColor.textPrimary)
                    }
                VStack(alignment: .leading, spacing: CheinRadius.s) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(order.mode.text(lang))
                            .font(.chein(.caption, weight: .semibold))
                            .foregroundStyle(L13ToneColor.ink(order.modeTone))
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: CheinSpace.side)
                        Text(order.status.text.text(lang))
                            .font(.chein(.caption, weight: .semibold))
                            .foregroundStyle(L13ToneColor.ink(order.status.tone))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Text(order.title.text(lang))
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Label(order.when.text(lang), systemImage: "clock")
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let address = order.address {
                        Button {
                            onAction(.map)
                        } label: {
                            Label(address.text(lang), systemImage: "mappin")
                                .font(.chein(.caption))
                                .foregroundStyle(CheinColor.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(minHeight: CheinHit.minimum, alignment: .leading)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text(L13Copy.openMap(address.text(lang)).text(lang)))
                    }
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { onAction(.open) }
            HStack(alignment: .center, spacing: CheinSpace.side) {
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    Text((order.status == .pendingPayment ? L13Copy.due : L13Copy.paidLabel).text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textSecondary)
                    Text(L13Money.compact(order.wechat))
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                }
                .onTapGesture { onAction(.open) }
                Spacer(minLength: CheinSpace.side)
                actions
            }
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
    }

    @ViewBuilder
    private var actions: some View {
        switch order.status {
        case .pendingPayment:
            HStack(spacing: CheinSpace.side) {
                L13Pill(title: L13Copy.cancel.text(lang), role: .secondary, fills: false, tall: false) { onAction(.cancel) }
                L13Pill(title: (paying ? L13Copy.paying : L13Copy.pay).text(lang), fills: false, tall: false) { onAction(.pay) }
                    .disabled(paying)
            }
        case .notStarted:
            HStack(spacing: CheinSpace.side) {
                if order.free {
                    L13Pill(title: L13Copy.cancel.text(lang), role: .secondary, fills: false, tall: false) { onAction(.cancelFree) }
                } else {
                    L13Pill(title: L13Copy.refund.text(lang), role: .secondary, fills: false, tall: false) { onAction(.refund) }
                }
                L13Pill(title: L13Copy.details.text(lang), role: .secondary, fills: false, tall: false) { onAction(.open) }
            }
        case .manualRefund:
            L13Pill(title: L13Copy.progress.text(lang), role: .secondary, fills: false, tall: false) { onAction(.open) }
        case .refunding, .refunded:
            L13Pill(title: L13Copy.refundDetails.text(lang), role: .secondary, fills: false, tall: false) { onAction(.open) }
        default:
            L13Pill(title: L13Copy.details.text(lang), role: .secondary, fills: false, tall: false) { onAction(.open) }
        }
    }
}
