import SwiftUI
import UIKit
import CheinDesign

struct L13CouponWalletView: View {
    let state: String
    @EnvironmentObject private var session: L13Session
    @Environment(\.cheinLang) private var lang
    @State private var live: String
    @State private var tab = 0
    @State private var covers: [L13Cover] = []

    init(state: String) {
        self.state = state
        _live = State(initialValue: state)
    }

    private var tabs: [CheinCopy] {
        [L13Copy.all, L13Copy.ready, L13Copy.used, L13Copy.expired]
    }

    /// Non-normal renders highlight 全部. The last real tab comes back after a retry.
    private var shownTab: Int { live == "normal" ? tab : 0 }

    private var visible: [L13Coupon] {
        session.coupons.filter { matches($0, tab) }
    }

    /// Live: read the owner's coupons and show the page's loading / empty / error / signed-out state from them.
    private func reloadLive() async {
        guard state == "normal", let data = session.data else { return }
        live = "loading"
        live = await session.l13LoadCoupons(data)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                L13LargeTitle(copy: L13Copy.coupons)
                if showsTabs {
                    L13CouponTabs(tabs: tabs, selected: shownTab) { index in
                        guard live == "normal", tab != index else { return }
                        tab = index
                        session.pulse(.selection)
                    }
                }
                content
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .modifier(L13Chrome(title: L13Copy.coupons, showsHeading: false, trailing: nil))
        .modifier(L13EdgeBack(blocked: !covers.isEmpty))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { covers.append(L13Cover(body: .couponMenu)) } label: {
                    Image(systemName: "ellipsis")
                        .font(.chein(.body, weight: .semibold))
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L13PressStyle())
                .foregroundStyle(CheinColor.textPrimary)
                .accessibilityLabel(Text(L13Copy.more.text(lang)))
            }
        }
        .overlay { L13CoverHost(stack: $covers) }
        .task { await reloadLive() }
    }

    private var showsTabs: Bool {
        live == "loading" || live == "error" || live == "empty" || live == "normal"
    }

    @ViewBuilder
    private var content: some View {
        switch live {
        case "signed-out":
            L13BusyStatus(title: L13Copy.couponLogin, detail: L13Copy.couponLoginDetail, symbol: "person", actionTitle: L13Copy.logIn, waits: false) {
                session.go(CheinLink.to("login"))
            }
        case "no-permission":
            L13BusyStatus(title: L13Copy.couponNoPerm, detail: L13Copy.switchPlayer, symbol: "lock", actionTitle: L13Copy.retry) {
                live = "normal"
                session.pulse(.success)
            }
        case "loading":
            VStack(spacing: CheinRadius.s) {
                ForEach(0..<3, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
                        .fill(CheinColor.surface)
                        .frame(height: CheinSpace.rowHeight * 3)
                        .l13Shimmer(radius: CheinRadius.m)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(L13Copy.coupons.text(lang)))
        case "error":
            L13BusyStatus(title: L13Copy.couponError, detail: L13Copy.walletErrorDetail, actionTitle: L13Copy.retry) {
                if session.data != nil {
                    Task { await reloadLive() }
                } else {
                    live = "normal"
                    session.pulse(.success)
                }
            }
        case "empty":
            L13BusyStatus(title: L13Copy.noCoupons, detail: L13Copy.noCouponsDetail, symbol: "gift", actionTitle: L13Copy.seeEvents, waits: false) {
                session.go(CheinLink.to("activity-list"))
            }
        case "normal":
            if visible.isEmpty {
                L13BusyStatus(title: L13Copy.couponFilterEmpty, symbol: "gift", actionTitle: L13Copy.seeAll, waits: false, kind: .secondary) {
                    tab = 0
                    session.pulse(.selection)
                }
            } else {
                // `.ticketing-b-cp`: 16 pt cards, 12 pt apart.
                VStack(spacing: CheinRadius.s) {
                    ForEach(Array(visible.enumerated()), id: \.element.id) { index, coupon in
                        L13CouponCard(coupon: coupon) {
                            session.couponID = coupon.id
                            session.go(CheinLink.to("coupon-detail"), state: coupon.screenState)
                        } map: {
                            if let shop = coupon.shop { covers.append(L13Cover(body: .map(shop))) }
                        }
                        .l13Rise(index, key: tab)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.side)
                .animation(CheinMotion.push, value: tab)
            }
        default:
            EmptyView()
        }
    }

    private func matches(_ coupon: L13Coupon, _ tab: Int) -> Bool {
        tab == 0
            || (tab == 1 && coupon.status == .ready)
            || (tab == 2 && coupon.status == .used)
            || (tab == 3 && (coupon.status == .expired || coupon.status == .voided))
    }
}

private struct L13CouponTabs: View {
    let tabs: [CheinCopy]
    let selected: Int
    let onSelect: (Int) -> Void
    @Environment(\.cheinLang) private var lang
    @Namespace private var thumb

    var body: some View {
        HStack(spacing: 0) {
            ForEach(tabs.indices, id: \.self) { index in
                Button {
                    onSelect(index)
                } label: {
                    Text(tabs[index].text(lang))
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(selected == index ? CheinColor.primaryText : CheinColor.textSecondary)
                        .multilineTextAlignment(.center)
                        .lineLimit(1)
                        // `.seg button`: 600 15 px, 36 high, pill thumb inset 3.
                        .frame(maxWidth: .infinity, minHeight: 36)
                        .padding(.horizontal, CheinRadius.xs)
                        .background {
                            if selected == index {
                                Capsule()
                                    .fill(CheinColor.primaryFill)
                                    .matchedGeometryEffect(id: "coupon-tab", in: thumb)
                            }
                        }
                }
                .buttonStyle(L13PressStyle())
                .accessibilityAddTraits(selected == index ? .isSelected : AccessibilityTraits())
            }
        }
        .padding(3)
        .background(CheinColor.surface, in: Capsule())
        .animation(CheinMotion.push, value: selected)
        .padding(.horizontal, CheinSpace.side)
    }
}

struct L13CouponCard: View {
    let coupon: L13Coupon
    var open: () -> Void
    var map: () -> Void
    @Environment(\.cheinLang) private var lang
    @State private var pressed = false

    private var usable: Bool { coupon.status == .ready }

    var body: some View {
        // `.ticketing-b-cp`: hd · desc +6 · shop +10 · ft +12 (dashed rule, padding-top 10).
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 10) {
                Text(coupon.name.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .opacity(usable ? 1 : 0.55)
                Spacer(minLength: CheinSpace.side)
                Text(coupon.label.text(lang))
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(pillInk)
                    .multilineTextAlignment(.center)
                    .lineLimit(1)
                    .fixedSize()
                    .padding(.horizontal, 10)
                    .frame(minHeight: 24)
                    .background(pillFill, in: Capsule())
            }
            .allowsHitTesting(false)
            Text(coupon.detail.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .opacity(usable ? 1 : 0.55)
                .allowsHitTesting(false)
                .padding(.top, 6)
            if let shop = coupon.shop {
                HStack(alignment: .center, spacing: 10) {
                    Button(action: map) {
                        HStack(spacing: 4) {
                            Image(systemName: "storefront")
                            Text(shop.text(lang))
                                .lineLimit(1)
                                .truncationMode(.tail)
                        }
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 12)
                        .contentShape(Rectangle())
                        .padding(.vertical, -12)
                    }
                    .buttonStyle(L13PressStyle())
                    .accessibilityLabel(Text(L13Copy.openMap(shop.text(lang)).text(lang)))
                    // `.nv`: 12 px, padding 4/10, gap 3, 8 % pill — hit area grown invisibly.
                    Button(action: map) {
                        HStack(spacing: 3) {
                            Image(systemName: "mappin")
                            Text(L13Copy.directions.text(lang))
                                .lineLimit(1)
                        }
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize()
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(CheinColor.textPrimary.opacity(0.08), in: Capsule())
                        .padding(10)
                        .contentShape(Rectangle())
                        .padding(-10)
                    }
                    .buttonStyle(L13PressStyle())
                }
                .padding(.top, 10)
            }
            VStack(spacing: 10) {
                L13Dash(color: CheinColor.textPrimary.opacity(0.12))
                HStack(alignment: .firstTextBaseline, spacing: CheinSpace.side) {
                    Text(coupon.date.text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: CheinSpace.side)
                    Text(foot.text(lang))
                        .font(.chein(.caption, weight: usable ? .semibold : .regular))
                        .foregroundStyle(usable ? CheinColor.textPrimary : CheinColor.textTertiary)
                        .multilineTextAlignment(.trailing)
                        .fixedSize(horizontal: false, vertical: true)
                    if usable {
                        Image(systemName: "chevron.right")
                            .font(.chein(.caption, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .padding(.leading, -CheinSpace.side + 2)
                    }
                }
            }
            .padding(.top, 12)
            .allowsHitTesting(false)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinSpace.side - 2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            Button(action: open) {
                LinearGradient(
                    colors: usable ? [CheinColor.surface, CheinColor.ground] : [CheinColor.surface, CheinColor.surface],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipShape(CheinRadius.continuous(CheinRadius.m))
            }
            .buttonStyle(L13CardPressStyle(pressed: $pressed))
            .accessibilityLabel(Text(coupon.name.text(lang)))
        }
        .overlay {
            if usable {
                RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
                    .stroke(CheinColor.textPrimary.opacity(0.16), lineWidth: 0.5)
                    .allowsHitTesting(false)
            }
        }
        .scaleEffect(pressed ? 0.98 : 1)
        .animation(CheinMotion.pop, value: pressed)
    }

    private var pillTone: Color {
        if coupon.notStarted { return CheinColor.accent }
        switch coupon.status {
        case .ready: return CheinColor.success
        case .used: return CheinColor.textPrimary
        case .expired, .voided: return CheinColor.destructive
        }
    }

    private var pillFill: Color { pillTone.opacity(coupon.status == .used && !coupon.notStarted ? 0.14 : 0.2) }

    private var pillInk: Color { pillTone }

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
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var bright = true
    @State private var land: Bool
    @State private var seed = 0
    @State private var left = 60
    @State private var retrying = false
    @State private var live: String
    @State private var covers: [L13Cover] = []
    @Environment(\.scenePhase) private var scenePhase
    /// Live: the app's redeem-code session for this coupon (nil in previews / CheinHost / tests).
    @State private var codeSession: L13CouponCodeSession?
    @State private var code: L13CouponCodeSnapshot = .loading

    /// The pushed item (`ctx.params.id`); nil falls back to the session's current one.
    let ref: String?

    init(state: String, ref: String? = nil) {
        self.state = state
        self.ref = ref
        _live = State(initialValue: state)
        _land = State(initialValue: state == "landscape")
    }

    // Live coupons not read yet fall back to a sample only behind the loading state (never shown).
    private var coupon: L13Coupon { session.coupon(ref ?? session.couponID) ?? L13Fixtures.coupon(ref ?? session.couponID) }

    /// Live: read this coupon of the owner and open in its state (used / expired / void / not started / not mine).
    private func reloadLive() async {
        guard state == "normal", let data = session.data else { return }
        guard let id = ref, !id.isEmpty else {
            live = "missing-param"
            return
        }
        live = "loading"
        live = await session.l13LoadCoupon(data, id: id)
        // Only a usable coupon of the owner asks for a code (used / expired / void / not-mine stay results).
        guard live == "normal" else { return }
        guard let made = data.couponCode(id: id) else {
            code = .off
            return
        }
        codeSession = made
        code = .loading
        await made.start()
        apply(made.snapshot)
    }

    /// Live: map the redeem-code session into the page's own states.
    private func apply(_ next: L13CouponCodeSnapshot) {
        code = next
        if let seconds = next.seconds { left = seconds }
        switch next.phase {
        case .used: live = "used"
        case .expired: live = "expired"
        case .void: live = "unavailable"
        case .notMine: live = "not-mine"
        case .waiting: live = "not-started"
        case .needsSignIn: live = "live-login"
        case .failed, .serviceDisabled: live = "error"
        case .ready: live = next.pollDelayed ? "poll-error" : "normal"
        case .loading, .paused, .off: live = "normal"
        }
    }

    /// Live: 1 s ticks while the page is active (countdown, re-issue at expiry, redemption polling every 5 s).
    /// Runs in every phase, so a not-started coupon wakes at its start time.
    private var liveLoopKey: String {
        (codeSession == nil ? "none" : "code") + (scenePhase == .active ? "-active" : "-inactive")
    }

    private func liveLoop() async {
        guard let running = codeSession else { return }
        guard scenePhase == .active else {
            running.pause()
            apply(running.snapshot)
            return
        }
        while !Task.isCancelled {
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            guard !Task.isCancelled else { return }
            await running.tick()
            guard !Task.isCancelled else { return }
            apply(running.snapshot)
        }
    }

    private func liveRetry() {
        guard let running = codeSession else { return }
        session.pulse(.light)
        Task { @MainActor in
            await running.retry()
            apply(running.snapshot)
        }
    }
    private var counting: Bool { live == "normal" || live == "landscape" || live == "poll-error" }

    var body: some View {
        Group {
            switch live {
            case "missing-param":
                L13BusyStatus(title: L13Copy.missingCoupon, detail: L13Copy.missingCouponDetail, actionTitle: L13Copy.back, waits: false) {
                    session.back()
                }
            case "not-mine":
                L13BusyStatus(title: L13Copy.notMine, detail: L13Copy.notMineDetail, symbol: "lock", actionTitle: L13Copy.back, waits: false) {
                    session.back()
                }
            case "not-started":
                L13BusyStatus(title: L13Copy.notYet, detail: notYetLine, symbol: "clock", actionTitle: L13Copy.fetchAgain, waits: codeSession == nil) {
                    if codeSession != nil {
                        liveRetry()
                    } else {
                        session.toast(L13Copy.notYet, haptic: .warning)
                    }
                }
            case "live-login":
                L13BusyStatus(title: L13LiveCopy.couponLogin, symbol: "person.crop.circle", actionTitle: L13LiveCopy.signIn, waits: false) {
                    session.go("login")
                }
            case "loading":
                RoundedRectangle(cornerRadius: CheinRadius.l, style: .continuous)
                    .fill(CheinColor.surface)
                    .frame(width: L13PresentMetrics.cardWidth, height: L13PresentMetrics.couponLoadHeight)
                    .l13Shimmer(radius: CheinRadius.l)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .padding(.top, CheinSpace.side)
            case "used":
                ended(
                    ring: "checkmark",
                    tint: CheinColor.success,
                    fill: CheinColor.success.opacity(0.18),
                    title: L13Copy.redeemed,
                    detail: usedLine,
                    showDate: false,
                    contact: false
                )
            case "expired":
                ended(
                    ring: "clock",
                    tint: CheinColor.textSecondary,
                    fill: CheinColor.surface,
                    title: L13Copy.couponExpired,
                    detail: nil,
                    showDate: true,
                    contact: false
                )
            case "unavailable":
                ended(
                    ring: "xmark",
                    tint: CheinColor.destructive,
                    fill: CheinColor.destructive.opacity(0.18),
                    title: L13Copy.couponVoid,
                    detail: L13Copy.couponVoidDetail,
                    showDate: false,
                    contact: true
                )
            case "normal", "error", "poll-error", "landscape":
                present
            default:
                present
            }
        }
        .modifier(L13Chrome(title: L13Copy.showCoupon, showsHeading: !counting && live != "error", trailing: nil))
        .modifier(L13EdgeBack(blocked: !covers.isEmpty))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { covers.append(L13Cover(body: .couponInfo)) } label: {
                    Image(systemName: "info.circle")
                        .font(.chein(.body, weight: .semibold))
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L13PressStyle())
                .foregroundStyle(CheinColor.textPrimary)
                .accessibilityLabel(Text(L13Copy.instructions.text(lang)))
            }
        }
        .overlay { L13CoverHost(stack: $covers) }
        .task(id: live) { await tick() }
        .task { await reloadLive() }
        .task(id: liveLoopKey) { await liveLoop() }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active, let running = codeSession else { return }
            Task { @MainActor in
                await running.resume()
                apply(running.snapshot)
            }
        }
        .onDisappear {
            codeSession?.end()
            codeSession = nil
        }
    }

    private var notYetLine: CheinCopy {
        if session.data == nil { return L13Copy.notYetDetail }
        if let day = code.startsAt { return L13LiveCopy.couponFrom(day) }
        return coupon.date
    }

    private var usedLine: CheinCopy {
        let liveUsed: CheinCopy? = code.usedAt.map { L13LiveCopy.couponUsedAt($0) }
        let used = liveUsed ?? coupon.used ?? L13Copy.usedOnDec11
        return CheinCopy(zh: "\(used.zh) · \(coupon.merchant.zh)", en: "\(used.en) · \(coupon.merchant.en)")
    }

    private var present: some View {
        ScrollView {
            VStack(spacing: CheinSpace.side) {
                L13LargeTitle(copy: L13Copy.showCoupon)
                    .tracking(lang == .en ? 1 : 0)
                    .padding(.horizontal, -CheinSpace.side)
                    .padding(.bottom, -CheinRadius.s - CheinRadius.xs)
                    .accessibilityAddTraits(.isHeader)
                if live == "poll-error" {
                    L13ErrBanner(copy: L13Copy.pollError, actionTitle: L13Copy.retry) {
                        if codeSession != nil {
                            liveRetry()
                        } else {
                            live = "normal"
                            session.pulse(.success)
                        }
                    }
                    .padding(.bottom, CheinRadius.s - CheinSpace.side)
                }
                // Large text stays upright so a rotated card cannot clip the controls.
                let rotateCard = land && typeSize <= .large
                VStack(spacing: 0) {
                    Text(coupon.name.text(lang))
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinColor.primaryText)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(CheinCopy(
                        zh: "\(coupon.merchant.zh) · \(coupon.date.zh)",
                        en: "\(coupon.merchant.en) · \(coupon.date.en)"
                    ).text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.primaryText.opacity(0.55))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 4)
                    qrBlock
                        .padding(.top, CheinSpace.side + CheinRadius.xs / 2)
                    countdown
                        .padding(.top, CheinSpace.side)
                }
                .padding(.horizontal, 20)
                .padding(.top, CheinSpace.titleToContent)
                .padding(.bottom, CheinSpace.side + CheinRadius.xs / 2)
                .frame(maxWidth: L13PresentMetrics.cardWidth)
                .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.l))
                .compositingGroup()
                .shadow(color: CheinColor.primaryText.opacity(0.55), radius: 26, y: 25)
                .brightness(bright ? 0.08 : 0)
                .shadow(color: CheinColor.textPrimary.opacity(bright ? 0.25 : 0), radius: bright ? 30 : 0)
                .rotationEffect(.degrees(rotateCard ? 90 : 0))
                .scaleEffect(rotateCard ? 0.8 : 1)
                .padding(.vertical, rotateCard ? L13PresentMetrics.landMargin : 0)
                .animation(CheinMotion.push, value: land)
                .animation(CheinMotion.push, value: bright)
                L13PresentTools(bright: bright, land: land, onBright: toggleBright, onLand: toggleLand, onWallet: openWallet, showsWallet: session.data == nil)
                    .frame(maxWidth: typeSize > .large ? .infinity : (lang == .en ? 254 : 160))
                    .padding(.top, 4)
                L13Text(copy: L13Copy.showStaff, style: .caption, color: CheinColor.textSecondary, alignment: .center)
                    .frame(maxWidth: typeSize.isAccessibilitySize ? .infinity : L13PresentMetrics.code)
                    .padding(.top, -2)
                if session.data == nil {
                Button {
                    live = "used"
                    session.pulse(.light)
                } label: {
                    Text(CheinCopy(zh: "模拟：店员扫码核销", en: "Simulate: staff scans and redeems").text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textSecondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .fontDesign(.monospaced)
                        .padding(.horizontal, CheinRadius.s)
                        .padding(.vertical, CheinRadius.s / 2)
                        .overlay {
                            CheinRadius.continuous(CheinRadius.xs)
                                .stroke(CheinColor.textPrimary.opacity(0.25), style: StrokeStyle(lineWidth: 0.5, dash: [2, 2]))
                        }
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L13PressStyle())
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, L13PresentMetrics.landMargin)
        }
        .background { glow }
    }

    private var glow: some View {
        RadialGradient(
            colors: [CheinColor.textPrimary.opacity(bright ? 0.22 : 0), .clear],
            center: UnitPoint(x: 0.5, y: 0.38),
            startRadius: 0,
            endRadius: 280
        )
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private var qrBlock: some View {
        if live == "error" && typeSize.isAccessibilitySize {
            retryPrompt
        } else {
            squareCode
        }
    }

    private var squareCode: some View {
        ZStack {
            if live == "error" {
                L13QRCode(seed: "e", dimmed: true, couponMark: true)
                    .padding((L13PresentMetrics.codeBox - L13PresentMetrics.code) / 2)
                    .blur(radius: CheinRadius.s / 2)
                    .accessibilityHidden(true)
                retryPrompt
            } else {
                if session.data != nil {
                    liveCode
                } else {
                    Button(action: refresh) {
                        L13QRCode(seed: coupon.id + "\(seed)", couponMark: true)
                            .padding((L13PresentMetrics.codeBox - L13PresentMetrics.code) / 2)
                            .overlay { L13ScanBand() }
                            .rotationEffect(.degrees(land && typeSize > .large ? 90 : 0))
                    }
                    .buttonStyle(L13PressStyle())
                    .accessibilityLabel(Text(L13Copy.refreshCode.text(lang)))
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: L13PresentMetrics.codeBox)
        .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.m))
        .clipShape(CheinRadius.continuous(CheinRadius.m))
    }

    /// Live: only a server-issued code is ever drawn; otherwise a blurred placeholder with one line.
    @ViewBuilder
    private var liveCode: some View {
        if code.phase == .ready, let token = code.token {
            Button(action: refresh) {
                L13LiveQR(text: token)
                    .padding((L13PresentMetrics.codeBox - L13PresentMetrics.code) / 2)
                    .rotationEffect(.degrees(land && typeSize > .large ? 90 : 0))
            }
            .buttonStyle(L13PressStyle())
            .accessibilityLabel(Text(L13Copy.refreshCode.text(lang)))
        } else if code.phase == .ready, let bytes = code.image, let picture = UIImage(data: bytes) {
            Image(uiImage: picture)
                .resizable()
                .interpolation(.none)
                .aspectRatio(1, contentMode: .fit)
                .padding((L13PresentMetrics.codeBox - L13PresentMetrics.code) / 2)
                .rotationEffect(.degrees(land && typeSize > .large ? 90 : 0))
                .accessibilityLabel(Text(L13Copy.showCoupon.text(lang)))
        } else {
            L13QRCode(seed: "e", dimmed: true, couponMark: true)
                .padding((L13PresentMetrics.codeBox - L13PresentMetrics.code) / 2)
                .blur(radius: CheinRadius.s / 2)
                .accessibilityHidden(true)
            L13Text(copy: liveCodeLine, style: .footnote, color: CheinColor.primaryText, alignment: .center)
                .padding(CheinSpace.side)
        }
    }

    private var liveCodeLine: CheinCopy {
        switch code.phase {
        case .off: return L13LiveCopy.couponCodeLater
        case .paused: return L13LiveCopy.couponCodePaused
        case .serviceDisabled: return L13LiveCopy.couponServiceOff
        default: return L13LiveCopy.couponCodeLoading
        }
    }

    /// Live countdown: an em dash while no code is shown.
    private var leftText: String {
        if session.data == nil { return "\(left)" }
        return code.phase == .ready ? "\(code.seconds ?? left)" : "—"
    }

    private var retryPrompt: some View {
        VStack(spacing: CheinRadius.xs) {
            Text((code.phase == .serviceDisabled && session.data != nil ? L13LiveCopy.couponServiceOff : L13Copy.codeMissing).text(lang))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.primaryText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: retry) {
                Text((retrying ? CheinCopy(zh: "加载中…", en: "Loading…") : L13Copy.tapRetry).text(lang))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.primaryFill)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.primaryText, in: Capsule())
            }
            .buttonStyle(L13PressStyle())
        }
        .padding(CheinSpace.side)
    }

    private var countdown: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: CheinSpace.side))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 10))
        return layout {
            if live != "error" {
                (
                    Text(lang == .en ? "QR code refreshes in " : "二维码 ")
                    + Text(leftText).fontWeight(.bold)
                    + Text(lang == .en ? " s" : "s 后自动刷新")
                )
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.primaryText.opacity(0.55))
                .multilineTextAlignment(.center)
                .monospacedDigit()
                .fixedSize(horizontal: false, vertical: true)
            }
            Button(action: refresh) {
                Label(L13Copy.refreshCode.text(lang), systemImage: "arrow.clockwise")
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(L13TicketPaint.refreshLink)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, 14)
                    .contentShape(Rectangle())
                    .padding(.vertical, -14)
            }
            .buttonStyle(L13PressStyle())
        }
    }

    private func ended(
        ring: String,
        tint: Color,
        fill: Color,
        title: CheinCopy,
        detail: CheinCopy?,
        showDate: Bool,
        contact: Bool
    ) -> some View {
        ScrollView {
            VStack(spacing: CheinSpace.side) {
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    L13Text(copy: coupon.name, style: .body, weight: .semibold)
                    L13Text(copy: coupon.detail, style: .footnote, color: CheinColor.textSecondary)
                    if showDate {
                        L13Text(copy: coupon.date, style: .footnote, color: CheinColor.textTertiary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(CheinSpace.side)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                L13ResultRing(symbol: ring, tint: tint, fill: fill)
                L13Text(copy: title, style: .title2, weight: .bold, alignment: .center)
                if let detail {
                    L13Text(copy: detail, style: .subhead, color: CheinColor.textSecondary, alignment: .center)
                }
                if contact {
                    CheinButton(L13Copy.contact.text(lang), kind: .secondary, haptic: .light) {
                        covers.append(L13Cover(body: .service))
                    }
                }
                CheinButton(L13Copy.backCoupons.text(lang), kind: .secondary, haptic: .selection) {
                    session.back()
                }
            }
            .padding(CheinSpace.side)
        }
    }

    private func toggleBright() {
        bright.toggle()
        session.toast(bright ? L13Copy.maxBright : L13Copy.brightRestored, haptic: .light)
    }

    private func toggleLand() {
        land.toggle()
        session.pulse(.selection)
    }

    private func openWallet() {
        covers.append(L13Cover(body: .wallet))
        session.pulse(.light)
    }

    private func refresh() {
        if session.data != nil {
            guard codeSession != nil else { return }
            liveRetry()
            session.toast(L13Copy.codeRefreshed, haptic: .light)
            return
        }
        seed += 1
        left = 60
        session.toast(L13Copy.codeRefreshed, haptic: .light)
    }

    private func retry() {
        if codeSession != nil {
            liveRetry()
            return
        }
        guard !retrying else { return }
        retrying = true
        session.pulse(.light)
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 700_000_000)
            retrying = false
            seed += 1
            left = 60
            live = "normal"
        }
    }

    private func tick() async {
        // Live codes count down from the session (`liveLoop`), never from the sample timer.
        guard counting, session.data == nil else { return }
        while !Task.isCancelled {
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            guard !Task.isCancelled else { return }
            left -= 1
            if left <= 0 {
                left = 60
                seed += 1
            }
        }
    }
}
