import CheinDesign
import SwiftUI

struct MarketScreen: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L12Session
    let state: String
    let showsBack: Bool
    @State private var live: String
    @State private var tab = 0
    @State private var sheet: L12Sheet?
    @State private var dialog: MarketDialog?

    init(state: String, showsBack: Bool) {
        self.state = state
        self.showsBack = showsBack
        _live = State(initialValue: state)
    }

    var body: some View {
        L12Nav(title: "", showsBack: showsBack) {
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    titleRow
                    if live == "signed-out" {
                        L12Status(
                            symbol: "person",
                            title: L12Copy.signInTitle.text(lang),
                            detail: L12Copy.marketSigned.text(lang),
                            actionTitle: L12Copy.login.text(lang)
                        ) { session.open("login") }
                    } else {
                        if live != "loading" && live != "error" {
                            balance
                        }
                        L12Tabs(
                            titles: [L12Copy.tabBuy.text(lang), L12Copy.tabOrders.text(lang), L12Copy.tabGifts.text(lang)],
                            selection: $tab
                        )
                        pane
                    }
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
        }
        .sheet(item: $sheet) { item in
            switch item {
            case .giftMenu:
                giftMenu
            case .share:
                L12ShareSheet { sheet = nil }
            default:
                EmptyView()
            }
        }
        .overlay {
            if dialog != nil {
                L12DialogCover(
                    title: L12Copy.revokeTitle.text(lang),
                    message: L12Copy.revokeBody.text(lang),
                    confirm: L12Copy.revokeOk.text(lang),
                    cancel: L12Copy.cancel.text(lang),
                    danger: true,
                    onConfirm: {
                        self.dialog = nil
                        session.giftRevoked = true
                        session.report(L12Copy.revoked, lang: lang, haptic: .success)
                    },
                    onCancel: { self.dialog = nil }
                )
            }
        }
    }

    private var titleRow: some View {
        HStack(alignment: .center, spacing: CheinSpace.side) {
            L12LargeTitle(text: L12Copy.pass.text(lang))
            Button {
                session.open("market-gift", state: "code", params: ["mode": "code"])
            } label: {
                Image(systemName: "qrcode")
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L12Copy.redeemCode.text(lang))
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var balance: some View {
        Button {
            session.open("points-history")
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: L12Metric.hair) {
                    Text(L12Copy.points.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                    Text("\(session.points)")
                        .font(.chein(.title1, weight: .bold))
                        .foregroundStyle(CheinColor.warning)
                }
                Spacer(minLength: CheinSpace.side)
                HStack(spacing: L12Metric.hair) {
                    Text(L12Copy.pointsLog.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                }
            }
            .padding(CheinSpace.side)
            .frame(minHeight: CheinSpace.rowHeight)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        }
        .buttonStyle(.plain)
        .padding(.horizontal, CheinSpace.side)
        .accessibilityLabel("\(L12Copy.points.text(lang)) \(session.points)")
    }

    @ViewBuilder
    private var pane: some View {
        if live == "loading" {
            L12Skeleton()
        } else if live == "error" {
            L12Status(symbol: "exclamationmark.triangle", title: L12Copy.loadFailed.text(lang), detail: L12Copy.networkBlip.text(lang), actionTitle: L12Copy.retry.text(lang)) {
                live = "normal"
            }
        } else if live == "empty" {
            L12Status(symbol: emptySymbol, title: emptyTitle)
        } else if tab == 0 {
            buyList
        } else if tab == 1 {
            orderList
        } else {
            giftList
        }
    }

    private var emptySymbol: String {
        tab == 1 ? "tray" : tab == 2 ? "gift" : "ticket"
    }

    private var emptyTitle: String {
        if tab == 1 { return L12Copy.emptyOrders.text(lang) }
        if tab == 2 { return L12Copy.emptyGifts.text(lang) }
        return L12Copy.emptyPasses.text(lang)
    }

    private var buyList: some View {
        VStack(spacing: CheinSpace.cardGap) {
            Button {
                session.open("market-membership")
            } label: {
                HStack(spacing: L12Metric.tight) {
                    Text(L12Copy.pass.text(lang))
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                    Text(session.membershipActive ? L12Copy.memberLeft.text(lang) : L12Copy.memberPitch.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.warning)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: L12Metric.tight)
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                }
                .padding(CheinSpace.side)
                .frame(minHeight: CheinSpace.rowHeight)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            }
            .buttonStyle(.plain)
            .padding(.horizontal, CheinSpace.side)
            ForEach(L12Data.products) { product in
                Button {
                    session.open("market-pass", params: ["id": product.id])
                } label: {
                    productCard(product)
                }
                .buttonStyle(.plain)
                .padding(.horizontal, CheinSpace.side)
            }
            L12Group {
                L12Cell(title: L12Copy.themeLibrary.text(lang), chevron: true) {
                    session.open("market-library")
                }
                Divider().padding(.leading, CheinSpace.side)
                L12Cell(title: L12Copy.redeemCode.text(lang), chevron: true) {
                    session.open("market-gift", state: "code", params: ["mode": "code"])
                }
            }
        }
    }

    private func productCard(_ product: L12Product) -> some View {
        VStack(alignment: .leading, spacing: L12Metric.tight) {
            HStack {
                Text(product.kind.text(lang))
                Spacer()
                Text(product.city.text(lang))
            }
            .font(.chein(.caption))
            .foregroundStyle(CheinColor.textTertiary)
            Text(product.name.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(product.validity.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Text(product.included.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: CheinSpace.side)
                Text(product.price)
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .accessibilityLabel(product.name.text(lang))
    }

    private var orderList: some View {
        L12Group {
            ForEach(Array(L12Data.orders.enumerated()), id: \.element.id) { index, order in
                if index > 0 {
                    Divider().padding(.leading, CheinSpace.side)
                }
                Button {
                    session.open("market-pass-order", state: order.pageState)
                } label: {
                    HStack(alignment: .center, spacing: CheinSpace.side) {
                        VStack(alignment: .leading, spacing: L12Metric.hair) {
                            Text(order.name.text(lang))
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(order.status.text(lang))
                                .font(.chein(.footnote))
                                .foregroundStyle(CheinColor.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: CheinSpace.side)
                        VStack(alignment: .trailing, spacing: L12Metric.hair) {
                            Text(order.amount)
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                            Text(order.date.text(lang))
                                .font(.chein(.caption))
                                .foregroundStyle(CheinColor.textTertiary)
                        }
                    }
                    .padding(CheinSpace.side)
                    .frame(minHeight: CheinSpace.rowHeight)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var giftList: some View {
        VStack(alignment: .leading, spacing: CheinSpace.sectionTop) {
            L12Group(title: L12Copy.sentTitle.text(lang)) {
                L12Cell(
                    title: L12Copy.nightPass.text(lang),
                    subtitle: session.giftRevoked ? L12Copy.revoked.text(lang) : L12Copy.awaitingClaim.text(lang),
                    value: L12Copy.dec9.text(lang),
                    chevron: !session.giftRevoked
                ) {
                    if session.giftRevoked {
                        session.report(L12Copy.revoked, lang: lang, haptic: .success)
                    } else {
                        sheet = .giftMenu
                    }
                }
                Divider().padding(.leading, CheinSpace.side)
                L12Cell(title: L12Copy.riverside.text(lang), subtitle: L12Copy.claimed.text(lang), value: L12Copy.nov20.text(lang), chevron: false) {
                    session.report(L12Copy.friendClaimed, lang: lang, haptic: .success)
                }
            }
            L12Group(title: L12Copy.receivedTitle.text(lang)) {
                L12Cell(title: L12Copy.cameraPass.text(lang), subtitle: L12Copy.claimed.text(lang), value: L12Copy.nov11.text(lang), chevron: true) {
                    session.open("market-library")
                }
            }
        }
    }

    private var giftMenu: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            HStack {
                Text(L12Copy.nightPass.text(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer()
                CheinGlassClose { sheet = nil }
            }
            CheinButton(L12Copy.resend.text(lang), kind: .secondary) {
                sheet = .share
            }
            Button {
                sheet = nil
                dialog = .revoke
            } label: {
                Text(L12Copy.revoke.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.destructive)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                    .background(CheinColor.secondaryFill, in: Capsule())
            }
            .buttonStyle(.plain)
            CheinButton(L12Copy.cancel.text(lang), kind: .secondary) { sheet = nil }
        }
        .padding(CheinSpace.side)
        .l12Sheet(false)
    }
}

private enum MarketDialog: Identifiable {
    case revoke
    var id: String { "revoke" }
}
