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
    @State private var retrying = false
    @State private var codeTaps = 0

    init(state: String, showsBack: Bool) {
        self.state = state
        self.showsBack = showsBack
        _live = State(initialValue: state)
    }

    var body: some View {
        L12Nav(
            title: "",
            showsBack: showsBack,
            hidesBar: !showsBack,
            trailingSymbol: showsBack ? "qrcode" : nil,
            trailingLabel: L12Copy.redeemCode.text(lang),
            trailingAction: codeAction
        ) {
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
            if !showsBack {
                Button {
                    openCode()
                } label: {
                    Image(systemName: "qrcode")
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .background(.ultraThinMaterial, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L12Copy.redeemCode.text(lang))
                .cheinHaptic(.selection, trigger: codeTaps)
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var codeAction: (() -> Void)? {
        guard showsBack else { return nil }
        return { openCode() }
    }

    private func openCode() {
        codeTaps += 1
        session.open("market-gift", state: "code", params: ["mode": "code"])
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
                        .monospacedDigit()
                        .foregroundStyle(CheinColor.textPrimary)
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
            .background {
                LinearGradient(
                    colors: [CheinColor.warning.opacity(0.28), CheinColor.surface],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
            .clipShape(CheinRadius.continuous(CheinRadius.card))
        }
        .buttonStyle(.plain)
        .padding(.horizontal, CheinSpace.side)
        .accessibilityLabel("\(L12Copy.points.text(lang)) \(session.points), \(L12Copy.pointsLog.text(lang))")
    }

    @ViewBuilder
    private var pane: some View {
        if live == "loading" {
            L12Skeleton()
        } else if live == "error" {
            VStack(spacing: CheinSpace.side) {
                L12Status(
                    symbol: "exclamationmark.triangle",
                    title: L12Copy.loadFailed.text(lang),
                    detail: L12Copy.networkBlip.text(lang),
                    actionTitle: retrying ? nil : L12Copy.retry.text(lang)
                ) { retry() }
                if retrying {
                    L12BusyButton()
                        .padding(.horizontal, CheinSpace.side)
                }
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
                HStack(alignment: .center, spacing: L12Metric.tight) {
                    Text(L12Copy.pass.text(lang))
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: true, vertical: true)
                    Text(session.membershipActive ? L12Copy.memberLeft.text(lang) : L12Copy.memberPitch.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.warning)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                }
                .padding(.leading, CheinSpace.side)
                .padding(.trailing, L12Metric.tight)
                .frame(minHeight: CheinSpace.rowHeight)
                .background {
                    LinearGradient(
                        colors: [CheinColor.warning.opacity(0.55), CheinColor.surface],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                }
                .clipShape(CheinRadius.continuous(CheinRadius.card))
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
            HStack(spacing: L12Metric.tight) {
                Text(product.kind.text(lang))
                Text(product.city.text(lang))
                Spacer(minLength: L12Metric.none)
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
                    .monospacedDigit()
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
                                .monospacedDigit()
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
                    subtitle: L12Copy.awaitingClaim.text(lang),
                    value: L12Copy.dec9.text(lang),
                    chevron: true
                ) {
                    sheet = .giftMenu
                }
                Divider().padding(.leading, CheinSpace.side)
                L12Cell(title: L12Copy.riverside.text(lang), subtitle: L12Copy.claimed.text(lang), value: L12Copy.nov20.text(lang), chevron: true) {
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
        VStack(spacing: CheinSpace.side) {
            Text(L12Copy.nightPass.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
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
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                    .background(CheinColor.secondaryFill, in: Capsule())
            }
            .buttonStyle(.plain)
            Button {
                sheet = nil
            } label: {
                Text(L12Copy.cancel.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                    .background(CheinColor.secondaryFill.opacity(0.35), in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(CheinSpace.side)
        .l12Sheet(false)
    }

    private func retry() {
        guard !retrying else { return }
        retrying = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            retrying = false
            live = "normal"
        }
    }
}

private enum MarketDialog: Identifiable {
    case revoke
    var id: String { "revoke" }
}
