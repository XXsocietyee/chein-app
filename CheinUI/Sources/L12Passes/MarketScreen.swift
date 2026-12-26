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
            // The server can turn redeeming off: then no 兑换码 button (as the 兑换码 row below).
            trailingAction: feed?.redeemEnabled == false ? nil : { openCode() }
        ) {
            ScrollView {
                VStack(alignment: .leading, spacing: L12Metric.none) {
                    L12PaperTitle(text: L12Copy.pass.text(lang))
                    if live == "signed-out" {
                        L12Unavailable(
                            symbol: "person.fill",
                            title: L12Copy.r2SignInTitle.text(lang),
                            actionTitle: L12Copy.r2SignIn.text(lang)
                        ) { session.signIn() }
                    } else {
                        // No tile at all (no points read, no pass to show): no empty row and no gap.
                        if live != "loading" && live != "error" && !statItems.isEmpty {
                            L12PaperStats(items: statItems)
                                .padding(.bottom, 20)
                        }
                        L12Segment(
                            titles: [(selling ? L12Copy.tabBuy : L12Copy.tabHeld).text(lang), L12Copy.tabOrders.text(lang), L12Copy.tabGifts.text(lang)],
                            selection: $tab
                        )
                        pane
                            .id("\(tab)-\(live)")
                            .transition(.opacity)
                            .padding(.top, 14)
                    }
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
            .refreshable { await pull() }
        }
        .animation(reduceMotion ? nil : CheinMotion.glass, value: tab)
        .animation(reduceMotion ? nil : CheinMotion.push, value: live)
        .task { await loadLive(quiet: false) }
        .overlay {
            // The 赠送 menu in the kit host: 撤回's alert (`L12DialogCover`) waits until the menu has left the screen.
            if sheet == .giftMenu {
                CheinActionsHost(
                    L12Copy.nightPass.text(lang),
                    actions: [
                        CheinPopupAction(L12Copy.resend.text(lang)) { sheet = .share },
                        CheinPopupAction(L12Copy.revoke.text(lang), role: .destructive) {
                            sheet = nil
                            dialog = .revoke
                        },
                    ],
                    cancel: L12Copy.cancel.text(lang),
                    onClose: { if sheet == .giftMenu { sheet = nil } }
                )
            }
            if sheet == .share {
                L12DragSheet(onDismiss: { sheet = .giftMenu }) { dismiss in
                    L12ShareSheet(dismiss: dismiss)
                }
            }
        }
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
                        // Sample only: 撤回 has no server call behind it, so Release says nothing was revoked.
                        #if DEBUG
                        session.report(L12Copy.revoked, lang: lang, haptic: .success)
                        #endif
                    },
                    onCancel: { self.dialog = nil }
                )
            }
        }
    }

    /// `R.stats` under the title: 积分 (opens the points log) and the 30-day pass state. An unread balance is
    /// left out instead of showing a placeholder.
    private var statItems: [CheinPaperStat] {
        var items: [CheinPaperStat] = []
        // Live: only the balance the server read; the session sample (320) is for previews.
        let points: Int? = feed?.points ?? (L12Live.data == nil ? session.points : nil)
        if let points {
            items.append(CheinPaperStat(L12Copy.pointsStat.text(lang), value: "\(points)", action: {
                session.open(CheinLink.to("points-history"))
            }))
        }
        if showsPassTile {
            items.append(CheinPaperStat(
                L12Copy.memberName.text(lang),
                value: (memberActive ? L12Copy.activated : L12Copy.notEnabled).text(lang),
                action: { session.open(CheinLink.to("market-membership")) }
            ))
        }
        return items
    }

    /// Review 12-24: live, the 城瘾通行证 tile leads somewhere real only for an owned pass or while the Apple pass is on
    /// sale (`L12PassShop`: not closed, with plans); otherwise 未开通 would open a page that can only fail. Previews
    /// keep the tile.
    private var showsPassTile: Bool {
        L12PassTile.shows(live: L12Live.data != nil, owned: memberActive, shop: L12Live.data?.passShop)
    }

    private var products: [L12Product] {
        guard let feed else { return L12Data.products }
        return feed.purchasesEnabled ? feed.products.map(L12Live.product) : []
    }

    /// Previews still list sample passes. A registered live reader does not (v1 has no in-app purchase).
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

    /// False only when the read failed.
    @discardableResult
    private func loadLive(quiet: Bool) async -> Bool {
        guard let data = L12Live.data else { return true }
        guard data.isSignedIn else {
            feed = nil
            live = "signed-out"
            return true
        }
        if !quiet { live = "loading" }
        let result = await data.market()
        // Left the page during the read: no state change and no message.
        guard !Task.isCancelled else { return true }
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
            return false
        case .loading:
            break
        }
        return true
    }

    /// Pull to refresh (native rule): awaits the real read; what is shown stays while it reads and after a failed
    /// read, which says 刷新失败，请重试 once in the page's toast. No success message.
    private func pull() async {
        guard L12Live.data != nil else { return }
        let read = await loadLive(quiet: true)
        if !read, live != "error" { session.report(L12Copy.refreshFailed, lang: lang, haptic: .error) }
    }

    private func openCode() {
        session.open(CheinLink.to("market-gift"), state: "code", params: ["mode": "code"])
    }

    @ViewBuilder
    private var pane: some View {
        if live == "loading" {
            L12PaperSkeleton(kind: .list)
        } else if live == "error" {
            L12Unavailable(
                symbol: "wifi.slash",
                title: L12Copy.r2MarketFailed.text(lang),
                detail: L12Copy.r2CheckNetwork.text(lang),
                actionTitle: L12Copy.r2TryAgain.text(lang),
                busy: retrying
            ) { retry() }
        } else if live == "empty" || liveTabEmpty {
            L12Unavailable(symbol: emptySymbol, seal: tab == 0 ? "证" : nil, title: emptyTitle)
        } else if tab == 0 {
            buyList
        } else if tab == 1 {
            orderList
        } else {
            giftList
        }
    }

    private var emptySymbol: String {
        tab == 1 ? "doc.text" : tab == 2 ? "gift" : "ticket"
    }

    private var emptyTitle: String {
        if tab == 1 { return L12Copy.emptyOrders.text(lang) }
        if tab == 2 { return L12Copy.r2EmptyGifts.text(lang) }
        return L12Copy.emptyPasses.text(lang)
    }

    /// `可购买`: the held 30-day pass (never offered for sale: no all-access pass in the app), `通票`, `更多`.
    private var buyList: some View {
        VStack(alignment: .leading, spacing: L12Metric.none) {
            if memberActive {
                L12PaperList {
                    CheinPaperA1Row(
                        lead: .seal("证", angle: -4),
                        title: L12Copy.memberName.text(lang),
                        // Live: the server's day count or no line; the fixed 剩余 18 天 is the sample's.
                        sub: feed == nil ? L12Copy.memberLeft.text(lang) : feed?.memberLine.map { L12Live.copy($0).text(lang) },
                        action: { session.open(CheinLink.to("market-membership")) }
                    )
                    .accessibilityIdentifier("market.membership")
                }
            }
            if !products.isEmpty {
                L12PaperSection(title: L12Copy.ticketPasses.text(lang), top: memberActive ? 30 : 0)
                L12PaperList {
                    ForEach(Array(products.enumerated()), id: \.element.id) { index, product in
                        CheinPaperA1Row(
                            lead: .picture(AnyView(L12LeadPicture(path: L12Data.cover(product.id)))),
                            title: product.name.text(lang),
                            sub: "\(product.kind.text(lang)) · \(L12Copy.worksCount(product.cover).text(lang))",
                            divider: index > 0,
                            action: { session.open(CheinLink.to("market-pass"), params: ["id": product.id]) }
                        ) {
                            Text(product.price)
                                .font(.chein(.body, weight: .bold))
                                .monospacedDigit()
                                .foregroundStyle(CheinPaper.ink)
                        }
                        .modifier(L12Rise(index: index, reduceMotion: reduceMotion))
                    }
                }
            }
            L12PaperSection(title: L12Copy.more.text(lang), top: memberActive || !products.isEmpty ? 30 : 0)
            L12PaperList {
                CheinPaperA1Row(lead: .well("flag.fill"), title: L12Copy.themeLibrary.text(lang),
                                action: { session.open(CheinLink.to("market-library")) })
                if feed?.redeemEnabled ?? true {
                    CheinPaperA1Row(lead: .well("qrcode"), title: L12Copy.redeemCode.text(lang), divider: true,
                                    action: { openCode() })
                }
            }
        }
    }

    @ViewBuilder
    private var orderList: some View {
        if let feed {
            L12PaperList {
                ForEach(Array(feed.orders.enumerated()), id: \.element.orderNo) { index, order in
                    // Only a pass order has a page; any other row is plain (its tap would only repeat its status).
                    orderRow(name: order.name, status: order.status, amount: order.amount, date: order.date, divider: index > 0,
                             action: order.opensPassOrder ? {
                                 session.open(CheinLink.to("market-pass-order"), params: ["no": order.orderNo])
                             } : nil)
                }
            }
        } else {
            L12PaperList {
                ForEach(Array(L12Data.orders.enumerated()), id: \.element.id) { index, order in
                    orderRow(name: order.name.text(lang), status: L12Data.orderWord(order.id).text(lang), amount: order.amount, date: order.date.text(lang), divider: index > 0, action: {
                        session.open(CheinLink.to("market-pass-order"), state: order.pageState, params: ["no": order.id])
                    })
                }
            }
        }
    }

    private func orderRow(name: String, status: String, amount: String, date: String, divider: Bool, action: (() -> Void)?) -> some View {
        CheinPaperA1Row(
            lead: .well("ticket"),
            title: name,
            sub: [status, date].filter { !$0.isEmpty }.joined(separator: " · "),
            chevron: action != nil,
            divider: divider,
            action: action
        ) {
            Text(amount)
                .font(.chein(.body, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(CheinPaper.ink)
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

    private func giftRow(_ title: String, status: String, date: String, divider: Bool, action: (() -> Void)?) -> some View {
        CheinPaperA1Row(
            lead: .well("gift"),
            title: title,
            sub: [status, date].filter { !$0.isEmpty }.joined(separator: " · "),
            chevron: action != nil,
            divider: divider,
            action: action
        )
    }

    /// Live gifts are read only: resend / revoke have no app write yet.
    private func liveGiftList(_ feed: L12LiveMarket) -> some View {
        VStack(alignment: .leading, spacing: L12Metric.none) {
            if !feed.giftsSent.isEmpty {
                L12PaperSection(title: L12Copy.sentTitle.text(lang), top: 0)
                L12PaperList {
                    ForEach(Array(feed.giftsSent.enumerated()), id: \.element.id) { index, gift in
                        // A sent gift has no page of its own: a plain row.
                        giftRow(gift.name, status: gift.status, date: gift.date, divider: index > 0, action: nil)
                    }
                }
            }
            if !feed.giftsReceived.isEmpty {
                L12PaperSection(title: L12Copy.receivedTitle.text(lang), top: feed.giftsSent.isEmpty ? 0 : 30)
                L12PaperList {
                    ForEach(Array(feed.giftsReceived.enumerated()), id: \.element.id) { index, gift in
                        giftRow(gift.name, status: gift.status, date: gift.date, divider: index > 0) {
                            session.open(CheinLink.to("market-library"))
                        }
                    }
                }
            }
        }
    }

    private var sampleGiftList: some View {
        VStack(alignment: .leading, spacing: L12Metric.none) {
            L12PaperSection(title: L12Copy.sentTitle.text(lang), top: 0)
            L12PaperList {
                giftRow(L12Copy.nightPass.text(lang), status: L12Copy.notClaimed.text(lang), date: L12Copy.dec9.text(lang), divider: false) {
                    sheet = .giftMenu
                }
                .cheinMenuSource()
                giftRow(L12Copy.riverside.text(lang), status: L12Copy.claimed.text(lang), date: L12Copy.nov20.text(lang), divider: true) {
                    session.report(L12Copy.friendClaimed, lang: lang, haptic: .success)
                }
            }
            L12PaperSection(title: L12Copy.receivedTitle.text(lang))
            L12PaperList {
                giftRow(L12Copy.cameraPass.text(lang), status: L12Copy.claimed.text(lang), date: L12Copy.nov11.text(lang), divider: false) {
                    session.open(CheinLink.to("market-library"))
                }
            }
        }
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

/// The 城瘾通行证 tile of the market (review 12-24): previews always; live only for an owned pass or while the Apple
/// pass is on sale (not closed, with plans). The other tiles then share the row, each as wide as the kit's row gives.
enum L12PassTile {
    @MainActor static func shows(live: Bool, owned: Bool, shop: L12PassShop?) -> Bool {
        guard live else { return true }
        if owned { return true }
        guard let shop else { return false }
        return shop.phase != .closed && !shop.plans.isEmpty
    }
}
