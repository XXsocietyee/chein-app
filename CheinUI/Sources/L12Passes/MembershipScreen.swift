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

    init(state: String, showsBack: Bool) {
        self.state = state
        self.showsBack = showsBack
        // Live: loading until the first read lands, so no sample row renders first.
        _live = State(initialValue: L12Live.data != nil && state == "normal" ? "loading" : state)
    }

    private var active: Bool { live == "active" }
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

    private func loadLive(quiet: Bool) async {
        guard let data = L12Live.data else { return }
        if !quiet { live = "loading" }
        let result = await data.membership()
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
            live = "error"
        case .loading:
            break
        }
    }

    var body: some View {
        L12Nav(title: "", showsBack: showsBack, clear: true) {
            Group {
                switch live {
                case "loading":
                    ScrollView { L12PaperSkeleton(hero: true, rows: 3) }
                        .scrollDisabled(true)
                case "error":
                    CheinPaperUnavailable(
                        symbol: "exclamationmark.triangle",
                        title: L12Copy.loadFailed.text(lang),
                        detail: L12Copy.networkBlip.text(lang),
                        actionTitle: retrying ? L12Copy.processing.text(lang) : L12Copy.retry.text(lang)
                    ) { retryLoad() }
                case "merchant":
                    CheinPaperUnavailable(
                        symbol: "lock",
                        title: L12Copy.merchantNone.text(lang),
                        actionTitle: L12Copy.aboutMerchants.text(lang)
                    ) { session.open(CheinLink.to("merchant-intro")) }
                case "not-open":
                    CheinPaperUnavailable(symbol: "clock", title: L12Copy.notOpen.text(lang), detail: L12Copy.notifyOpen.text(lang))
                default:
                    content
                }
            }
        }
        .animation(CheinMotion.push, value: live)
        .cheinHaptic(.success, trigger: settled)
        .task { await loadLive(quiet: false) }
    }

    /// The pass is shown, never sold: no all-access pass offer in the app (plans and the 开通 dock are gone).
    private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                L12PaperHero(
                    title: L12Copy.memberName.text(lang),
                    sub: active ? validLine.text(lang) : L12Copy.holdPassShort.text(lang),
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
                L12PaperSection(title: L12Copy.includes.text(lang))
                L12PaperList {
                    L12KVRow(label: L12Copy.validity.text(lang), value: period.text(lang))
                    L12KVRow(label: L12Copy.playableThemes.text(lang), value: themesLine.text(lang), divider: true) {
                        session.open(CheinLink.to("market-library"))
                    }
                    L12KVRow(label: L12Copy.scope.text(lang), value: L12Copy.youAndOne.text(lang), divider: true)
                    L12KVRow(label: L12Copy.renewKey.text(lang), value: L12Copy.renewOff.text(lang), divider: true)
                    L12KVRow(label: L12Copy.refundRules.text(lang), value: L12Copy.wholeRefund.text(lang), divider: true)
                }
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
    }

    /// `R.stats` for an active pass: days left, playable themes, guests. Unread numbers are left out.
    private var activeStats: [CheinPaperStat] {
        var items: [CheinPaperStat] = []
        let left: Int? = feed == nil ? 18 : feed?.daysRemaining
        if let left { items.append(CheinPaperStat(L12Copy.leftLabel.text(lang), value: "\(left)", unit: L12Copy.dayUnit.text(lang))) }
        let count: Int? = feed == nil ? 12 : feed?.libraryCount
        if let count { items.append(CheinPaperStat(L12Copy.playableThemes.text(lang), value: "\(count)")) }
        items.append(CheinPaperStat(L12Copy.guestLabel.text(lang), value: "1", unit: L12Copy.personUnit.text(lang)))
        return items
    }

    private var period: CheinCopy {
        if let days = livePlan(session.plan)?.validDays { return CheinCopy(zh: "\(days) 天", en: "\(days) days") }
        return session.plan == "YEAR" ? L12Copy.days365 : L12Copy.days30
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
