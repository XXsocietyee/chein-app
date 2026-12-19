import CheinDesign
import CheinRoute
import SwiftUI

private let passGold = Color(red: 242 / 255, green: 207 / 255, blue: 99 / 255)

struct MarketMembershipScreen: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L12Session
    let state: String
    let showsBack: Bool
    @State private var live: String
    @State private var consentTick = 0
    @State private var consentAlert = false
    @State private var busy = false
    @State private var retrying = false
    @State private var planTaps = 0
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
        guard let count = feed.libraryCount else { return L12Live.copy("—") }
        return CheinCopy(zh: "\(count) 个主题", en: "\(count) themes")
    }

    private var validLine: CheinCopy {
        guard let feed else { return L12Copy.validDec29 }
        guard let validTo = feed.validTo, !validTo.isEmpty else { return L12Live.copy("—") }
        return CheinCopy(zh: "有效期至 \(validTo)", en: "Valid until \(validTo)")
    }

    private var daysLine: CheinCopy {
        guard let feed else { return L12Copy.daysLeft }
        guard let left = feed.daysRemaining, let total = feed.daysTotal, total > 0 else { return L12Live.copy("—") }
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
                    L12Skeleton(list: true)
                case "error":
                    L12Status(
                        symbol: "exclamationmark.triangle",
                        title: L12Copy.loadFailed.text(lang),
                        detail: L12Copy.networkBlip.text(lang),
                        actionTitle: L12Copy.retry.text(lang),
                        busy: retrying
                    ) { retryLoad() }
                case "merchant":
                    L12Status(symbol: "lock", title: L12Copy.merchantNone.text(lang))
                        .padding(.top, CheinSpace.side)
                case "not-open":
                    L12Status(symbol: "clock", title: L12Copy.notOpen.text(lang))
                        .padding(.top, CheinSpace.side)
                case "normal", "active":
                    content
                default:
                    content
                }
            }
        }
        .animation(CheinMotion.push, value: live)
        .cheinHaptic(.success, trigger: settled)
        .task { await loadLive(quiet: false) }
    }

    private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                hero
                L12Group {
                    L12Cell(title: L12Copy.viewThemes.text(lang), subtitle: themesLine.text(lang), symbol: "flag", symbolColor: passGold.opacity(0.22), chevron: true) {
                        session.open(CheinLink.to("market-library"))
                    }
                }
                if feed?.purchasesEnabled != false {
                    plans
                }
                facts
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .safeAreaInset(edge: .bottom, spacing: L12Metric.none) {
            if feed?.purchasesEnabled != false {
                pay.padding(.bottom, -CheinSpace.side)
            }
        }
    }

    @ViewBuilder private var badges: some View {
        L12Badge(title: L12Copy.monthCard.text(lang))
        L12Badge(title: L12Copy.companions.text(lang))
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: L12Metric.tight) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: L12Metric.tight) {
                    Text(L12Copy.memberName.text(lang))
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(passGold)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(active ? L12Copy.activated.text(lang) : L12Copy.notEnabled.text(lang))
                        .font(.chein(.title2, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                    if active {
                        Text(validLine.text(lang))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: L12Metric.hair) { badges }
                            VStack(alignment: .leading, spacing: L12Metric.hair) { badges }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                L12KeyArt(mode: .spin, size: CheinSpace.cta)
            }
            if active {
                L12Progress(fraction: grown ? daysFraction : 0, fill: passGold)
                    .animation(CheinMotion.push, value: grown)
                    .onAppear { withAnimation(CheinMotion.push) { grown = true } }
                Text(daysLine.text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(CheinSpace.side)
        .background {
            LinearGradient(
                colors: [Color(red: 42 / 255, green: 30 / 255, blue: 8 / 255), Color(white: 18 / 255)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
        .clipShape(CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
    }

    private var plans: some View {
        HStack(alignment: .top, spacing: 10) {
            if let feed {
                ForEach(Array(feed.plans.enumerated()), id: \.element.code) { index, plan in
                    planCard(code: plan.code, price: L12Live.copy(plan.price), line: L12Live.copy(plan.title), best: index == feed.plans.count - 1 && feed.plans.count > 1)
                }
            } else {
                planCard(code: "MONTH", price: L12Copy.monthPrice, line: L12Copy.monthPlan, best: false)
                planCard(code: "YEAR", price: L12Copy.yearPrice, line: L12Copy.yearPlan, best: true)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, 14)
        .cheinHaptic(.selection, trigger: planTaps)
    }

    private func planCard(code: String, price: CheinCopy, line: CheinCopy, best: Bool) -> some View {
        let on = session.plan == code
        return Button {
            session.plan = code
            planTaps += 1
        } label: {
            VStack(spacing: L12Metric.tight) {
                Text(price.text(lang))
                    .font(.chein(.title3, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Text(line.text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, minHeight: lang == .en ? 98 : 50)
            .padding(.horizontal, CheinRadius.s)
            .padding(.vertical, CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            .overlay {
                RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
                    .stroke(on ? passGold : CheinColor.surface, lineWidth: 1.5)
                    .animation(CheinMotion.glass, value: on)
            }
            .overlay(alignment: .topTrailing) {
                if best {
                    Text(L12Copy.bestValue.text(lang))
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(CheinColor.primaryText)
                        .padding(.horizontal, L12Metric.tight)
                        .padding(.vertical, L12Metric.hair)
                        .background(passGold, in: Capsule())
                        .offset(y: -L12Metric.tight)
                        .padding(.trailing, L12Metric.tight)
                }
            }
        }
        // .ticketing-a-plan:active → scale(.97) on the pass spring
        .buttonStyle(L12LibraryPressStyle(scale: 0.97))
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private var period: CheinCopy {
        if let days = livePlan(session.plan)?.validDays { return CheinCopy(zh: "\(days) 天", en: "\(days) days") }
        return session.plan == "YEAR" ? L12Copy.days365 : L12Copy.days30
    }

    /// Purchases stay off in this release. The price pill is replaced by the closed line so the
    /// entry cannot be read as a checkout.
    private var purchasesClosed: Bool { feed?.purchasesEnabled == false }

    private var buyLabel: CheinCopy {
        if purchasesClosed { return L12Copy.notOpen }
        if active {
            return session.plan == "YEAR" ? L12Copy.renewYear : L12Copy.renewMonth
        }
        return session.plan == "YEAR" ? L12Copy.openYear : L12Copy.openMonth
    }

    private var facts: some View {
        let rows: [(CheinCopy, CheinCopy, CheinCopy)] = [
            (L12Copy.validity, period, session.plan == "YEAR" ? L12Copy.factYear : L12Copy.factMonth),
            (L12Copy.playableThemes, themesLine, L12Copy.factThemes),
            (L12Copy.scope, L12Copy.youAndOne, L12Copy.factScope),
            (L12Copy.renewKey, L12Copy.renewOff, L12Copy.factRenew),
            (L12Copy.refundRules, L12Copy.wholeRefund, L12Copy.factRefund)
        ]
        return L12Group {
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                if index > 0 { Divider().padding(.leading, CheinSpace.side) }
                Button {
                    session.report(row.2, lang: lang, haptic: .selection)
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: L12Metric.hair) {
                            Text(row.1.text(lang))
                                .font(.chein(.body, weight: .medium))
                                .foregroundStyle(CheinColor.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(row.0.text(lang))
                                .font(.chein(.subhead))
                                .foregroundStyle(CheinColor.textTertiary)
                        }
                        Spacer(minLength: CheinSpace.side)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: 70)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L12PressStyle())
            }
        }
    }

    private var pay: some View {
        L12PayDock {
            Button {
                session.agreed.toggle()
                consentAlert = false
            } label: {
                HStack(alignment: .center, spacing: L12Metric.tight) {
                    ZStack {
                        Circle()
                            .stroke(consentAlert && !session.agreed ? CheinColor.destructive : CheinColor.textTertiary)
                        if session.agreed {
                            Circle().fill(CheinColor.success)
                                .transition(.scale(scale: 0.3).combined(with: .opacity))
                            Image(systemName: "checkmark")
                                .font(.chein(.caption, weight: .bold))
                                .foregroundStyle(CheinColor.primaryText)
                                .transition(.scale(scale: 0.3).combined(with: .opacity))
                        }
                    }
                    .animation(CheinMotion.pop, value: session.agreed)
                    .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                    Text(L12Copy.consent.text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
            }
            .buttonStyle(L12PressStyle())
            .modifier(L12Shake(token: consentTick))
            .accessibilityLabel(L12Copy.consent.text(lang))
            .accessibilityAddTraits(session.agreed ? .isSelected : [])
            // .ticketing-a-pill: gold gradient pill, dark ink, scale .96 on press; busy = 处理中… at 70 % opacity
            L12MemberPill(title: busy ? L12Copy.processing.text(lang) : buyLabel.text(lang), busy: busy) { buy() }
                .accessibilityIdentifier(purchasesClosed ? "market.purchases.off" : "market.membership.buy")
                .disabled(purchasesClosed)
        }
    }

    private func buy() {
        guard !busy else { return }
        // Live: opening / renewing is a payment and stays off in this release (MPCommerceGate).
        if let feed, !feed.purchasesEnabled {
            session.report(L12Copy.deviceBlock, lang: lang, haptic: .warning)
            return
        }
        guard session.agreed else {
            consentAlert = true
            consentTick += 1
            session.report(L12Copy.needConsent, lang: lang, haptic: .warning)
            return
        }
        busy = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            session.membershipActive = true
            busy = false
            session.open(CheinLink.to("pass-reveal"), state: "active")
        }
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

/// `.ticketing-a-pill` — the pass purchase pill: gold gradient (#F2CF63 → #D4A72C stands in as the pass gold),
/// dark ink, 52 pt, spring press to .96; while busy it dims to .7 and ignores taps.
fileprivate struct L12MemberPill: View {
    let title: String
    let busy: Bool
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            guard !busy else { return }
            taps += 1
            action()
        } label: {
            Text(title)
                .font(.chein(.subhead, weight: .bold))
                .foregroundStyle(CheinColor.primaryText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .background {
                    Capsule().fill(
                        LinearGradient(
                            colors: [passGold, Color(red: 212 / 255, green: 167 / 255, blue: 44 / 255)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .background(Capsule().fill(CheinColor.primaryFill))
                }
                .clipShape(Capsule())
                .opacity(busy ? 0.7 : 1)
                .animation(CheinMotion.glass, value: busy)
        }
        .buttonStyle(L12MemberPillPress())
        .allowsHitTesting(!busy)
        .cheinHaptic(.medium, trigger: taps)
        .accessibilityLabel(title)
    }
}

fileprivate struct L12MemberPillPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(configuration.isPressed ? CheinMotion.press : CheinMotion.pop, value: configuration.isPressed)
    }
}
