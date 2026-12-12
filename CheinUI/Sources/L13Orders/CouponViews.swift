import SwiftUI
import CheinDesign

struct L13CouponWalletView: View {
    let state: String
    @EnvironmentObject private var session: L13Session
    @Environment(\.cheinLang) private var lang
    @State private var live: String
    @State private var tab = 0

    init(state: String) {
        self.state = state
        _live = State(initialValue: state)
    }

    private var tabs: [CheinCopy] {
        [L13Copy.all, L13Copy.ready, L13Copy.used, L13Copy.expired]
    }

    private var visible: [L13Coupon] {
        L13Fixtures.coupons.filter { matches($0, tab) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                L13LargeTitle(copy: L13Copy.coupons)
                if live == "loading" || live == "error" || live == "empty" || live == "normal" {
                    chipRow.padding(.top, CheinSpace.side)
                }
                content
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .modifier(L13Chrome(title: L13Copy.coupons, showsHeading: false, trailing: .couponWalletMenu))
    }

    private var chipRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: CheinSpace.side) {
                ForEach(tabs.indices, id: \.self) { index in
                    CheinChip(tabs[index].text(lang), isOn: tab == index && live == "normal") {
                        guard live == "normal" else { return }
                        tab = index
                        session.pulse(.selection)
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    @ViewBuilder
    private var content: some View {
        switch live {
        case "signed-out":
            L13StatusBlock(title: L13Copy.couponLogin, detail: L13Copy.couponLoginDetail, symbol: "person", actionTitle: L13Copy.logIn) {
                session.go("login")
            }
        case "no-permission":
            L13StatusBlock(title: L13Copy.couponNoPerm, detail: L13Copy.switchPlayer, symbol: "lock", actionTitle: L13Copy.retry) {
                live = "normal"
                session.pulse(.success)
            }
        case "loading":
            L13Skeleton(rows: 3)
        case "error":
            L13StatusBlock(title: L13Copy.couponError, detail: L13Copy.walletErrorDetail, symbol: "exclamationmark.triangle", actionTitle: L13Copy.retry) {
                live = "normal"
                session.pulse(.success)
            }
        case "empty":
            L13StatusBlock(title: L13Copy.noCoupons, detail: L13Copy.noCouponsDetail, symbol: "gift", actionTitle: L13Copy.seeEvents) {
                session.go("activity-list")
            }
        default:
            if visible.isEmpty {
                L13StatusBlock(title: L13Copy.couponFilterEmpty, symbol: "gift", actionTitle: L13Copy.seeAll, primary: false) {
                    tab = 0
                    session.pulse(.selection)
                }
            } else {
                VStack(spacing: CheinSpace.cardGap) {
                    ForEach(visible) { coupon in
                        L13CouponCard(coupon: coupon) {
                            session.couponID = coupon.id
                            session.go("coupon-detail", state: coupon.screenState)
                        } map: {
                            if let shop = coupon.shop { session.openMap(shop) }
                        }
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.side)
            }
        }
    }

    private func matches(_ coupon: L13Coupon, _ tab: Int) -> Bool {
        tab == 0
            || (tab == 1 && coupon.status == .ready)
            || (tab == 2 && coupon.status == .used)
            || (tab == 3 && (coupon.status == .expired || coupon.status == .voided))
    }
}

struct L13CouponCard: View {
    let coupon: L13Coupon
    var open: () -> Void
    var map: () -> Void
    @Environment(\.cheinLang) private var lang

    private var usable: Bool { coupon.status == .ready }

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            HStack(alignment: .firstTextBaseline, spacing: CheinSpace.side) {
                Text(coupon.name.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: CheinSpace.side)
                Text(coupon.label.text(lang))
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(L13ToneColor.ink(coupon.tone))
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.secondaryFill, in: Capsule())
            }
            Text(coupon.detail.text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            if let shop = coupon.shop {
                HStack(spacing: CheinSpace.side) {
                    Button(action: map) {
                        Label(shop.text(lang), systemImage: "storefront")
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                    Button(action: map) {
                        Label(L13Copy.directions.text(lang), systemImage: "mappin")
                            .font(.chein(.caption, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minHeight: CheinHit.minimum)
                            .background(CheinColor.secondaryFill, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            HStack {
                Text(coupon.date.text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: CheinSpace.side)
                Text(foot.text(lang))
                    .font(.chein(.caption, weight: usable ? .semibold : .regular))
                    .foregroundStyle(usable ? CheinColor.textPrimary : CheinColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
                if usable {
                    Image(systemName: "chevron.right")
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                }
            }
            .frame(minHeight: CheinHit.minimum)
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .opacity(usable ? 1 : 0.72)
        .contentShape(Rectangle())
        .onTapGesture(perform: open)
    }

    private var foot: CheinCopy {
        if coupon.notStarted { return L13Copy.seeTimes }
        if usable { return L13Copy.showCoupon }
        if coupon.status == .used { return coupon.used ?? L13Copy.redeemed }
        return L13Copy.viewDetails
    }
}

struct L13CouponDetailView: View {
    let state: String
    @EnvironmentObject private var session: L13Session
    @Environment(\.cheinLang) private var lang
    @State private var bright = true
    @State private var land = false
    @State private var seed = 0
    @State private var left = 60
    @State private var retrying = false
    @State private var live: String

    init(state: String) {
        self.state = state
        _live = State(initialValue: state)
    }

    private var coupon: L13Coupon { L13Fixtures.coupon(session.couponID) }

    var body: some View {
        Group {
            switch live {
            case "missing-param":
                L13StatusBlock(title: L13Copy.missingCoupon, detail: L13Copy.missingCouponDetail, symbol: "exclamationmark.triangle", actionTitle: L13Copy.back) {
                    session.back()
                }
            case "not-mine":
                L13StatusBlock(title: L13Copy.notMine, detail: L13Copy.notMineDetail, symbol: "lock", actionTitle: L13Copy.back) {
                    session.back()
                }
            case "not-started":
                L13StatusBlock(title: L13Copy.notYet, detail: L13Copy.notYetDetail, symbol: "clock", actionTitle: L13Copy.fetchAgain) {
                    session.toast(L13Copy.notYet, haptic: .warning)
                }
            case "loading":
                L13Skeleton(rows: 5)
            case "used":
                ended(symbol: "checkmark", tint: CheinColor.success, title: L13Copy.redeemed, detail: coupon.used ?? L13Copy.usedOnDec11)
            case "expired":
                ended(symbol: "clock", tint: CheinColor.textSecondary, title: L13Copy.couponExpired, detail: coupon.date)
            case "unavailable":
                VStack(spacing: CheinSpace.side) {
                    couponSummary
                    ended(symbol: "xmark", tint: CheinColor.destructive, title: L13Copy.couponVoid, detail: L13Copy.couponVoidDetail)
                    L13Pill(title: L13Copy.contact.text(lang), role: .secondary) { session.sheet = .customerService }
                }
                .padding(CheinSpace.side)
            default:
                present
            }
        }
        .modifier(L13Chrome(title: L13Copy.showCoupon, trailing: .couponInfo, info: true))
        .onAppear { if live == "landscape" { land = true } }
        .task(id: live) {
            guard live == "normal" || live == "landscape" || live == "poll-error" else { return }
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                left -= 1
                if left <= 0 {
                    left = 60
                    seed += 1
                }
            }
        }
    }

    private var present: some View {
        ScrollView {
            VStack(spacing: CheinSpace.side) {
                if live == "poll-error" {
                    L13Banner(copy: L13Copy.pollError, symbol: "wifi.slash", actionTitle: L13Copy.retry) {
                        live = "normal"
                        session.pulse(.success)
                    }
                }
                VStack(spacing: CheinSpace.side) {
                    Text(coupon.name.text(lang))
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinColor.primaryText)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("\(coupon.merchant.text(lang)) · \(coupon.date.text(lang))")
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.primaryText.opacity(0.6))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    qr
                    HStack(spacing: CheinSpace.side) {
                        if live != "error" {
                            Text(L13Copy.couponSeconds(left).text(lang))
                                .font(.chein(.caption))
                                .foregroundStyle(CheinColor.primaryText.opacity(0.6))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Button(action: refresh) {
                            Label(L13Copy.refreshCode.text(lang), systemImage: "arrow.clockwise")
                                .font(.chein(.caption, weight: .semibold))
                                .foregroundStyle(CheinColor.primaryText)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(minHeight: CheinHit.minimum)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(CheinSpace.side)
                .frame(maxWidth: .infinity)
                .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.l))
                .rotationEffect(.degrees(land ? 90 : 0))
                .animation(CheinMotion.push, value: land)
                .opacity(bright ? 1 : 0.85)
                HStack(spacing: CheinSpace.side) {
                    couponTool(L13Copy.brighten, "sun.max", bright) {
                        bright.toggle()
                        session.toast(bright ? L13Copy.maxBright : L13Copy.brightRestored, haptic: .light)
                    }
                    couponTool(L13Copy.landscape, "rotate.right", land) {
                        land.toggle()
                        session.pulse(.selection)
                    }
                    couponTool(L13Copy.wallet, "wallet.pass", false) {
                        session.sheet = .walletPass
                    }
                }
                L13Text(copy: L13Copy.showStaff, style: .caption, color: CheinColor.textTertiary, alignment: .center)
            }
            .padding(CheinSpace.side)
        }
    }

    @ViewBuilder
    private var qr: some View {
        if live == "error" {
            ZStack {
                L13QRCode(seed: "coupon-error", dimmed: true)
                VStack(spacing: CheinSpace.side) {
                    Text(L13Copy.codeMissing.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.primaryText)
                    Button {
                        retrying = true
                        Task {
                            try? await Task.sleep(nanoseconds: 700_000_000)
                            retrying = false
                            live = "normal"
                            session.pulse(.success)
                        }
                    } label: {
                        Text((retrying ? L13Copy.generating : L13Copy.tapRetry).text(lang))
                            .font(.chein(.subhead, weight: .semibold))
                            .foregroundStyle(CheinColor.primaryFill)
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minHeight: CheinHit.minimum)
                            .background(CheinColor.primaryText, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        } else {
            Button(action: refresh) {
                L13QRCode(seed: coupon.id + "\(seed)")
            }
            .buttonStyle(.plain)
        }
    }

    private func couponTool(_ title: CheinCopy, _ symbol: String, _ on: Bool, _ run: @escaping () -> Void) -> some View {
        Button(action: run) {
            VStack(spacing: CheinRadius.s) {
                Image(systemName: symbol).font(.chein(.body))
                Text(title.text(lang))
                    .font(.chein(.caption, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(on ? CheinColor.primaryText : CheinColor.textPrimary)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
            .padding(CheinRadius.s)
            .background(on ? CheinColor.primaryFill : CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(.plain)
    }

    private var couponSummary: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            L13Text(copy: coupon.name, style: .body, weight: .semibold)
            L13Text(copy: coupon.detail, style: .footnote, color: CheinColor.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
    }

    private func ended(symbol: String, tint: Color, title: CheinCopy, detail: CheinCopy) -> some View {
        VStack(spacing: CheinSpace.side) {
            if live == "used" || live == "expired" { couponSummary }
            Image(systemName: symbol)
                .font(.chein(.title1, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
            L13Text(copy: title, style: .title2, weight: .bold, alignment: .center)
            L13Text(copy: detail, style: .subhead, color: CheinColor.textSecondary, alignment: .center)
            if live != "unavailable" {
                L13Pill(title: L13Copy.backCoupons.text(lang), role: .secondary) { session.back() }
            } else {
                L13Pill(title: L13Copy.backCoupons.text(lang), role: .secondary) { session.back() }
            }
        }
    }

    private func refresh() {
        seed += 1
        left = 60
        session.toast(L13Copy.codeRefreshed, haptic: .light)
    }
}
