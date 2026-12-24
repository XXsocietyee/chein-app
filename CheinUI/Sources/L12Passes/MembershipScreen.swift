import CheinDesign
import CheinRoute
import SwiftUI

struct MarketMembershipScreen: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L12Session
    let state: String
    let showsBack: Bool
    @State private var live: String
    @State private var retrying = false
    @State private var settled = 0
    @State private var grown = false

    /// Live pass overview; nil keeps the sample pass (previews, CheinHost, tests).
    @State private var feed: L12LiveMembership?
    /// Made-up plans and prices for the `apple…` page states; never set while live data is registered.
    @State private var sampleShop: L12PassShop?

    init(state: String, showsBack: Bool) {
        self.state = state
        self.showsBack = showsBack
        // Live: loading until the first read lands, so no sample row renders first.
        _live = State(initialValue: L12Live.data != nil && state == "normal" ? "loading" : state)
        _sampleShop = State(initialValue: L12Live.data == nil ? L12PassShop.sample(state) : nil)
    }

    private var active: Bool { live == "active" || live == "apple-owned" }

    /// The pass sold through Apple, US App Store only. Nil everywhere else: the page then has no plans, no price and
    /// no bottom bar.
    private var shop: L12PassShop? {
        guard let feed else { return sampleShop }
        return feed.soldThroughApple ? L12Live.data?.passShop : nil
    }
    private var selectedPrice: String {
        if let plan = livePlan(session.plan) { return plan.price }
        return session.plan == "YEAR" ? L12Data.priceYear : L12Data.priceMonth
    }

    private func livePlan(_ code: String) -> L12LivePlan? {
        feed?.plans.first { $0.code == code }
    }

    private var themesLine: CheinCopy {
        guard let feed else { return L12Copy.twelveThemes }
        guard let count = feed.libraryCount else { return L12Live.copy("") }
        return CheinCopy(zh: "\(count) 个主题", en: "\(count) themes")
    }

    private var validLine: CheinCopy {
        guard let feed else { return L12Copy.validDec29 }
        guard let validTo = feed.validTo, !validTo.isEmpty else { return L12Live.copy("") }
        return CheinCopy(zh: "有效期至 \(validTo)", en: "Valid until \(validTo)")
    }

    private var daysLine: CheinCopy {
        guard let feed else { return L12Copy.daysLeft }
        guard let left = feed.daysRemaining, let total = feed.daysTotal, total > 0 else { return L12Live.copy("") }
        return CheinCopy(zh: "剩余 \(left) 天 / 共 \(total) 天", en: "\(left) of \(total) days left")
    }

    private var daysFraction: CGFloat {
        guard let feed else { return CGFloat(18) / CGFloat(30) }
        guard let left = feed.daysRemaining, let total = feed.daysTotal, total > 0 else { return 0 }
        return CGFloat(min(max(left, 0), total)) / CGFloat(total)
    }

    /// False only when the read failed. A quiet read keeps a pass already on screen (`feed`).
    @discardableResult
    private func loadLive(quiet: Bool) async -> Bool {
        guard let data = L12Live.data else { return true }
        if !quiet { live = "loading" }
        let result = await data.membership()
        // Left the page during the read: no state change and no message.
        guard !Task.isCancelled else { return true }
        switch result {
        case .loaded(let value):
            feed = value
            session.membershipActive = value.active
            if livePlan(session.plan) == nil, let first = value.plans.first {
                session.plan = first.code
            }
            live = value.pageState
        case .empty:
            live = "not-open"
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

    var body: some View {
        L12Nav(title: "", showsBack: showsBack, clear: true) {
            Group {
                switch live {
                case "loading":
                    ScrollView { L12PaperSkeleton(kind: .detail) }
                        .scrollDisabled(true)
                case "error":
                    L12Unavailable(
                        symbol: "wifi.slash",
                        title: L12Copy.r2MembershipFailed.text(lang),
                        detail: L12Copy.r2CheckNetwork.text(lang),
                        actionTitle: L12Copy.r2TryAgain.text(lang),
                        busy: retrying
                    ) { retryLoad() }
                case "merchant":
                    L12Unavailable(
                        symbol: "lock",
                        title: L12Copy.merchantNone.text(lang),
                        actionTitle: L12Copy.aboutMerchants.text(lang)
                    ) { session.open(CheinLink.to("merchant-intro")) }
                case "not-open":
                    L12Unavailable(seal: "证", title: L12Copy.notOpen.text(lang), detail: L12Copy.notifyOpen.text(lang))
                default:
                    content
                }
            }
        }
        .animation(CheinMotion.push, value: live)
        .cheinHaptic(.success, trigger: settled)
        .onChange(of: shop?.phase) { _, phase in shopChanged(phase) }
        .task { await loadLive(quiet: false) }
    }

    /// Bought, restored, refunded or closed while the page is open: read the pass again.
    private func shopChanged(_ phase: L12PassShop.Phase?) {
        guard let feed, feed.soldThroughApple, let phase else { return }
        switch phase {
        case .owned:
            guard !feed.active else { return }
            settled += 1
        case .ready, .closed:
            guard feed.active else { return }
        default:
            return
        }
        Task { await loadLive(quiet: true) }
    }

    /// The pass is shown. It is sold only through Apple in the US (`shop`): plans, price and the bottom bar appear there
    /// and nowhere else.
    @ViewBuilder private var content: some View {
        if let shop {
            page.safeAreaInset(edge: .bottom, spacing: 0) {
                L12PassShopDock(
                    shop: shop, planCode: session.plan,
                    openTerms: { session.open(CheinLink.to("legal"), params: ["type": "service"]) },
                    openPrivacy: { session.open(CheinLink.to("legal"), params: ["type": "privacy"]) },
                    openSupport: { session.open(CheinLink.to("complaint")) }
                )
            }
            .onChange(of: shop.plans, initial: true) { _, plans in
                if !plans.contains(where: { $0.code == session.plan }), let first = plans.first { session.plan = first.code }
            }
        } else {
            page
        }
    }

    private var page: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                L12PaperHero(
                    title: (shop == nil ? L12Copy.memberName : L12PassShopCopy.pass).text(lang),
                    sub: active ? validLine.text(lang) : L12Copy.selectedThemes.text(lang),
                    seal: active ? "证" : nil,
                    aspect: 5 / 4
                ) {
                    ZStack {
                        CheinPaper.ground
                        L12KeyArt(mode: .spin, size: 160)
                    }
                } kicker: {
                    L12Kicker(dot: active ? CheinPaper.jade : CheinPaper.ink3, parts: [(active ? L12Copy.activated : L12Copy.notEnabled).text(lang)])
                }
                if active {
                    L12PaperStats(items: activeStats)
                        .padding(.top, 24)
                    if daysFraction > 0 {
                        L12Progress(fraction: grown ? daysFraction : 0, fill: CheinPaper.jade)
                            .padding(.horizontal, L12Paper.side)
                            .padding(.top, 14)
                            .onAppear { withAnimation(CheinMotion.push) { grown = true } }
                    }
                }
                if let shop, shop.showsPlans {
                    L12PaperSection(title: L12PassShopCopy.plans.text(lang))
                    L12PassPlanPicker(plans: shop.plans, selection: $session.plan, locked: shop.phase == .buying || shop.restoring)
                }
                L12PaperSection(title: L12Copy.includes.text(lang))
                L12PaperList {
                    if let shop {
                        appleRows(shop)
                    } else {
                        if let period {
                            L12KVRow(label: L12Copy.validity.text(lang), value: period.text(lang))
                        }
                        L12KVRow(label: L12Copy.playableThemes.text(lang), value: themesLine.text(lang), divider: period != nil) {
                            session.open(CheinLink.to("market-library"))
                        }
                        L12KVRow(label: L12Copy.scope.text(lang), value: L12Copy.memberOnly.text(lang), divider: true)
                        L12KVRow(label: L12Copy.renewKey.text(lang), value: L12Copy.renewOff.text(lang), divider: true)
                        L12KVRow(label: L12PassShopCopy.refunds.text(lang), value: L12Copy.wholeOrderRefund.text(lang), divider: true)
                    }
                }
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .refreshable { await pull() }
    }

    /// The same rows for a pass from Apple: no renewal, refunds through Apple's own sheet. The themes row has
    /// no number: the server counts the themes of all countries.
    @ViewBuilder private func appleRows(_ shop: L12PassShop) -> some View {
        L12KVRow(label: L12Copy.playableThemes.text(lang), value: "") {
            session.open(CheinLink.to("market-library"))
        }
        if let days = appleDays(shop) {
            L12KVRow(label: L12PassShopCopy.period.text(lang), value: L12PassShopCopy.days(days).text(lang), divider: true)
        }
        L12KVRow(label: L12Copy.scope.text(lang), value: L12Copy.memberOnly.text(lang), divider: true)
        L12KVRow(label: L12PassShopCopy.renewal.text(lang), value: L12PassShopCopy.none.text(lang), divider: true)
        L12KVRow(label: L12PassShopCopy.refunds.text(lang), value: L12PassShopCopy.throughApple.text(lang), divider: true,
                 action: active && shop.refundable ? { refund(shop) } : nil)
    }

    /// The held pass's length, else the chosen plan's. Unknown leaves the row out.
    private func appleDays(_ shop: L12PassShop) -> Int? {
        if active { return feed == nil ? 30 : feed?.daysTotal }
        guard shop.showsPlans else { return nil }
        return shop.plans.first { $0.code == session.plan }?.validDays
    }

    private func refund(_ shop: L12PassShop) {
        Task {
            guard let open = shop.onRefund, await !open() else { return }
            session.report(L12PassShopCopy.refundFailed, lang: lang, haptic: .warning)
        }
    }

    /// `R.stats` for an active pass: days left and playable themes. Unread numbers are left out, and so is
    /// the theme count of a pass from Apple: it counts the themes of all countries.
    private var activeStats: [CheinPaperStat] {
        var items: [CheinPaperStat] = []
        let left: Int? = feed == nil ? 18 : feed?.daysRemaining
        if let left { items.append(CheinPaperStat(L12Copy.leftLabel.text(lang), value: "\(left)", unit: L12Copy.dayUnit.text(lang))) }
        let count: Int? = feed == nil ? 12 : feed?.libraryCount
        if shop == nil, let count { items.append(CheinPaperStat(L12Copy.playableThemes.text(lang), value: "\(count)")) }
        return items
    }

    /// 有效期: live, the held pass's length or the chosen plan's as the server sent it, else no row.
    /// The fixed 30 / 365 days are the sample's.
    private var period: CheinCopy? {
        guard let feed else { return session.plan == "YEAR" ? L12Copy.days365 : L12Copy.days30 }
        let days: Int? = feed.active ? feed.daysTotal : livePlan(session.plan)?.validDays
        guard let days, days > 0 else { return nil }
        return CheinCopy(zh: "\(days) 天", en: "\(days) days")
    }

    private func retryLoad() {
        guard !retrying else { return }
        if L12Live.data != nil {
            retrying = true
            Task { @MainActor in
                await loadLive(quiet: true)
                retrying = false
                if live != "error" { settled += 1 }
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
