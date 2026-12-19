import CheinDesign
import CheinRoute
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
    @State private var settled = 0
    /// Live market snapshot; nil keeps the sample data (previews, CheinHost, tests).
    @State private var feed: L12LiveMarket?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(state: String, showsBack: Bool) {
        self.state = state
        self.showsBack = showsBack
        // Live: loading until the first read lands, so no sample product or gift renders first.
        _live = State(initialValue: L12Live.data != nil && state == "normal" ? "loading" : state)
    }

    var body: some View {
        L12Nav(
            title: "",
            showsBack: showsBack,
            trailingSymbol: "qrcode",
            trailingLabel: L12Copy.redeemCode.text(lang),
            trailingAction: { openCode() }
        ) {
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    titleRow
                    if live == "signed-out" {
                        L12Status(
                            symbol: "person",
                            title: L12Copy.signInTitle.text(lang),
                            detail: (L12Live.data == nil ? L12Copy.marketSigned : L12Copy.marketSignedHeld).text(lang),
                            actionTitle: L12Copy.login.text(lang)
                        ) { session.signIn() }
                    } else {
                        if live != "loading" && live != "error" {
                            balance
                        }
                        L12Tabs(
                            titles: [(selling ? L12Copy.tabBuy : L12Copy.tabHeld).text(lang), L12Copy.tabOrders.text(lang), L12Copy.tabGifts.text(lang)],
                            selection: $tab
                        )
                        pane
                            .id("\(tab)-\(live)")
                            .transition(.opacity)
                    }
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
        }
        .animation(reduceMotion ? nil : CheinMotion.glass, value: tab)
        .animation(reduceMotion ? nil : CheinMotion.push, value: live)
        .task { await loadLive(quiet: false) }
        .overlay {
            if sheet == .giftMenu || sheet == .share {
                L12MenuLayer(recessed: sheet == .share, showsScrim: sheet != .share, onDismiss: { sheet = nil }) {
                    giftMenu
                }
                .transition(.scale(scale: 0.6, anchor: .bottom).combined(with: .opacity))
            }
            if sheet == .share {
                L12DragSheet(onDismiss: { sheet = .giftMenu }) { dismiss in
                    L12ShareSheet(dismiss: dismiss)
                }
                .transition(.move(edge: .bottom))
            }
        }
        .animation(CheinMotion.pop, value: sheet == .giftMenu)
        .animation(CheinMotion.sheet, value: sheet == .share)
        .cheinHaptic(.success, trigger: settled)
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
        L12LargeTitle(text: L12Copy.pass.text(lang))
            .padding(.horizontal, CheinSpace.side)
    }

    private var pointsText: String {
        guard let feed else { return "\(session.points)" }
        return feed.points.map { "\($0)" } ?? "—"
    }

    private var products: [L12Product] {
        guard let feed else { return L12Data.products }
        return feed.purchasesEnabled ? feed.products.map(L12Live.product) : []
    }

    /// Previews still sell sample passes. A registered live reader does not (v1 has no in-app purchase).
    private var selling: Bool {
        if let feed { return feed.purchasesEnabled }
        return L12Live.data == nil
    }

    private var memberActive: Bool { feed?.memberActive ?? session.membershipActive }

    /// Live: the current tab has nothing to list.
    private var liveTabEmpty: Bool {
        guard let feed else { return false }
        if tab == 1 { return feed.orders.isEmpty }
        if tab == 2 { return feed.giftsSent.isEmpty && feed.giftsReceived.isEmpty }
        return false
    }

    private func loadLive(quiet: Bool) async {
        guard let data = L12Live.data else { return }
        guard data.isSignedIn else {
            feed = nil
            live = "signed-out"
            return
        }
        if !quiet { live = "loading" }
        let result = await data.market()
        switch result {
        case .loaded(let value):
            feed = value
            session.points = value.points ?? session.points
            session.membershipActive = value.memberActive
            live = "normal"
        case .empty:
            live = "empty"
        case .failed:
            if !(quiet && feed != nil) { live = "error" }
        case .loading:
            break
        }
    }

    private func openCode() {
        session.open(CheinLink.to("market-gift"), state: "code", params: ["mode": "code"])
    }

    private var balance: some View {
        Button {
            session.open(CheinLink.to("points-history"))
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: L12Metric.hair) {
                    Text(L12Copy.points.text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                    Text(pointsText)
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
                    colors: [CheinColor.warning.opacity(0.16), CheinColor.surface],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
            .clipShape(CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(L12PressStyle())
        .padding(.horizontal, CheinSpace.side)
        .accessibilityLabel(feed == nil && session.points == 320 ? L12Copy.pointsAria.text(lang) : L12Copy.pointsAccess(feed?.points ?? session.points).text(lang))
    }

    @ViewBuilder
    private var pane: some View {
        if live == "loading" {
            L12Skeleton(list: true)
        } else if live == "error" {
            L12Status(
                symbol: "exclamationmark.triangle",
                title: L12Copy.loadFailed.text(lang),
                detail: L12Copy.networkBlip.text(lang),
                actionTitle: L12Copy.retry.text(lang),
                busy: retrying
            ) { retry() }
        } else if live == "empty" {
            L12Status(symbol: emptySymbol, title: emptyTitle)
        } else if liveTabEmpty {
            L12Status(symbol: emptySymbol, title: emptyTitle)
        } else if live == "normal" {
            listed
        } else {
            listed
        }
    }

    @ViewBuilder
    private var listed: some View {
        if tab == 0 {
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
            // v1 sells no 通行证: the row stays only for an account that already holds one.
            if selling || memberActive {
                Button {
                    session.open(CheinLink.to("market-membership"))
                } label: {
                    HStack(alignment: .center, spacing: L12Metric.tight) {
                        Text(L12Copy.pass.text(lang))
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .fixedSize(horizontal: true, vertical: true)
                        Text(memberActive ? (feed?.memberLine.map(L12Live.copy) ?? L12Copy.memberLeft).text(lang) : L12Copy.memberPitch.text(lang))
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
                            colors: [CheinColor.warning.opacity(0.32), CheinColor.surface],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    }
                    .clipShape(CheinRadius.continuous(CheinRadius.m))
                }
                .buttonStyle(L12PressStyle())
                .padding(.horizontal, CheinSpace.side)
                .accessibilityIdentifier("market.membership")
            }
            ForEach(Array(products.enumerated()), id: \.element.id) { index, product in
                Button {
                    session.open(CheinLink.to("market-pass"), params: ["id": product.id])
                } label: {
                    productCard(product)
                }
                .buttonStyle(L12PressStyle())
                .padding(.horizontal, CheinSpace.side)
                .modifier(L12Rise(index: index, reduceMotion: reduceMotion))
            }
            L12Group {
                L12Cell(title: L12Copy.themeLibrary.text(lang), chevron: true) {
                    session.open(CheinLink.to("market-library"))
                }
                Divider().padding(.leading, CheinSpace.side)
                if feed?.redeemEnabled ?? true {
                    L12Cell(title: L12Copy.redeemCode.text(lang), chevron: true) {
                        session.open(CheinLink.to("market-gift"), state: "code", params: ["mode": "code"])
                    }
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
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(product.validity.text(lang))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Text(product.footer.text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: CheinSpace.side)
                Text(product.price)
                    .font(.chein(.subhead, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(CheinColor.textPrimary)
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .accessibilityLabel(product.name.text(lang))
    }

    @ViewBuilder
    private var orderList: some View {
        if let feed {
            liveOrderList(feed.orders)
        } else {
            sampleOrderList
        }
    }

    private func liveOrderList(_ orders: [L12LiveOrder]) -> some View {
        L12Group {
            ForEach(Array(orders.enumerated()), id: \.element.orderNo) { index, order in
                if index > 0 {
                    Divider().padding(.leading, CheinSpace.side)
                }
                Button {
                    if order.opensPassOrder {
                        session.open(CheinLink.to("market-pass-order"), params: ["no": order.orderNo])
                    } else {
                        session.report(L12Live.copy(order.status), lang: lang, haptic: .selection)
                    }
                } label: {
                    orderRow(name: order.name, status: order.status, amount: order.amount, date: order.date)
                }
                .buttonStyle(L12PressStyle())
            }
        }
    }

    private func orderRow(name: String, status: String, amount: String, date: String) -> some View {
        HStack(alignment: .center, spacing: CheinSpace.side) {
            VStack(alignment: .leading, spacing: L12Metric.hair) {
                Text(name)
                    .font(.chein(.body, weight: .medium))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(status)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: CheinSpace.side)
            VStack(alignment: .trailing, spacing: L12Metric.hair) {
                Text(amount)
                    .font(.chein(.body))
                    .monospacedDigit()
                    .foregroundStyle(CheinColor.textPrimary)
                Text(date)
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
            }
        }
        .padding(CheinSpace.side)
        .frame(minHeight: CheinSpace.rowHeight)
        .contentShape(Rectangle())
    }

    private var sampleOrderList: some View {
        L12Group {
            ForEach(Array(L12Data.orders.enumerated()), id: \.element.id) { index, order in
                if index > 0 {
                    Divider().padding(.leading, CheinSpace.side)
                }
                Button {
                    session.open(CheinLink.to("market-pass-order"), state: order.pageState, params: ["no": order.id])
                } label: {
                    HStack(alignment: .center, spacing: CheinSpace.side) {
                        VStack(alignment: .leading, spacing: L12Metric.hair) {
                            Text(order.name.text(lang))
                                .font(.chein(.body, weight: .medium))
                                .foregroundStyle(CheinColor.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(order.status.text(lang))
                                .font(.chein(.subhead))
                                .foregroundStyle(CheinColor.textTertiary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: CheinSpace.side)
                        VStack(alignment: .trailing, spacing: L12Metric.hair) {
                            Text(order.amount)
                                .font(.chein(.body))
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
                .buttonStyle(L12PressStyle())
            }
        }
    }

    @ViewBuilder
    private var giftList: some View {
        if let feed {
            liveGiftList(feed)
        } else {
            sampleGiftList
        }
    }

    /// Live gifts are read only: resend / revoke have no app write yet.
    private func liveGiftList(_ feed: L12LiveMarket) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.sectionTop) {
            if !feed.giftsSent.isEmpty {
                L12Group(title: L12Copy.sentTitle.text(lang)) {
                    ForEach(Array(feed.giftsSent.enumerated()), id: \.element.id) { index, gift in
                        if index > 0 { Divider().padding(.leading, CheinSpace.side) }
                        L12Cell(title: gift.name, subtitle: gift.status, value: gift.date, chevron: false) {
                            session.report(L12Live.copy(gift.status), lang: lang, haptic: .selection)
                        }
                    }
                }
            }
            if !feed.giftsReceived.isEmpty {
                L12Group(title: L12Copy.receivedTitle.text(lang)) {
                    ForEach(Array(feed.giftsReceived.enumerated()), id: \.element.id) { index, gift in
                        if index > 0 { Divider().padding(.leading, CheinSpace.side) }
                        L12Cell(title: gift.name, subtitle: gift.status, value: gift.date, chevron: true) {
                            session.open(CheinLink.to("market-library"))
                        }
                    }
                }
            }
        }
    }

    private var sampleGiftList: some View {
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
                    session.open(CheinLink.to("market-library"))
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
            .buttonStyle(L12PressStyle())
            Button {
                sheet = nil
            } label: {
                Text(L12Copy.cancel.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                    .background(CheinColor.secondaryFill.opacity(0.35), in: Capsule())
            }
            .buttonStyle(L12PressStyle())
        }
        .padding(CheinSpace.side)
        .l12Sheet(false)
    }

    private func retry() {
        guard !retrying else { return }
        if L12Live.data != nil {
            retrying = true
            Task { @MainActor in
                await loadLive(quiet: true)
                retrying = false
                if live == "normal" { settled += 1 }
            }
            return
        }
        retrying = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            retrying = false
            live = "normal"
            settled += 1
        }
    }
}

private enum MarketDialog: Identifiable {
    case revoke
    var id: String { "revoke" }
}
