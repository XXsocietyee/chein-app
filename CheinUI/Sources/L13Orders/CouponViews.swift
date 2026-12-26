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
    /// Live data reads them in every state (the picture states seed samples only). Coming back to a list that is
    /// already shown keeps it while the read runs (no skeleton); a failed read over it keeps it and says 刷新失败.
    private func reloadLive() async {
        guard let data = session.data else { return }
        let shown: Bool = live == "normal" && session.liveCoupons != nil
        if !shown { live = "loading" }
        let next: String = await session.l13LoadCoupons(data)
        // Leaving the page during the read says nothing and changes nothing.
        guard !Task.isCancelled else { return }
        if shown && next == "error" {
            session.toast(L13Copy.refreshFailedRetry, haptic: .error)
            return
        }
        live = next
    }

    /// Live pull-to-refresh: the same read without the skeleton; a failed pull keeps the list and says 刷新失败 once.
    private func pullRefresh() async {
        guard let data = session.data else { return }
        let next: String = await session.l13LoadCoupons(data)
        // Leaving the page during the read says nothing and changes nothing.
        guard !Task.isCancelled else { return }
        guard next != "error" else {
            session.toast(L13Copy.refreshFailedRetry, haptic: .error)
            return
        }
        live = next
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                L13LargeTitle(copy: L13Copy.coupons)
                if showsTabs {
                    L13SegmentBar(tabs: tabs, selected: shownTab) { index in
                        guard live == "normal", tab != index else { return }
                        tab = index
                        session.pulse(.selection)
                    }
                }
                content
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .refreshable { await pullRefresh() }
        .modifier(L13Chrome(title: L13Copy.coupons, showsHeading: false, trailing: nil))
        .modifier(L13EdgeBack(blocked: !covers.isEmpty))
        .overlay { L13CoverHost(stack: $covers) }
        .task { await reloadLive() }
    }

    private var showsTabs: Bool {
        live == "loading" || live == "error" || live == "empty" || live == "normal"
    }

    @ViewBuilder
    private var content: some View {
        switch live {
        // `zzz-r2-1219f.js` coupon-wallet: R2.signedOut / noPerm / skeleton('list') / error / empty (seal 券).
        case "signed-out":
            L13BusyStatus(title: L13StateCopy.signedOutTitle, symbol: "person.fill", actionTitle: L13StateCopy.signIn, waits: false) {
                session.go(CheinLink.to("login"))
            }
        case "no-permission":
            L13BusyStatus(title: L13StateCopy.couponsNoPerm, detail: L13StateCopy.noPermDetail, symbol: "lock.fill")
        case "loading":
            // The skeleton says 加载中 itself; a label of 优惠券 here read the page as loaded.
            L13Skeleton(rows: 5)
                .padding(.top, CheinRadius.xs)
        case "error":
            L13BusyStatus(title: L13StateCopy.couponsError, detail: L13StateCopy.errorDetail, symbol: "wifi.slash", actionTitle: L13StateCopy.tryAgain) {
                if session.data != nil {
                    Task { await reloadLive() }
                } else {
                    live = "normal"
                    session.pulse(.success)
                }
            }
        case "empty":
            L13BusyStatus(title: L13StateCopy.couponsEmpty, detail: L13StateCopy.couponsEmptyDetail, seal: "券")
        case "normal":
            if visible.isEmpty {
                L13BusyStatus(title: L13Copy.couponFilterEmpty, symbol: "gift", actionTitle: L13Copy.seeAll, waits: false, kind: .secondary) {
                    tab = 0
                    session.pulse(.selection)
                }
            } else {
                // `coupon-wallet` (zzz-r2-1219f.js): one `.r2-list` — gift tile (accent while usable), name, shop,
                // status dot, chevron.
                L13ListCard {
                    ForEach(Array(visible.enumerated()), id: \.element.id) { index, coupon in
                        couponRow(coupon, divider: index > 0)
                    }
                }
                .padding(.top, CheinRadius.xs)
                .animation(CheinMotion.push, value: tab)
            }
        default:
            EmptyView()
        }
    }

    private func couponRow(_ coupon: L13Coupon, divider: Bool) -> some View {
        let usable = coupon.status == .ready
        // `c.merchant` is the shop name; the address part of `shop` stays on the coupon page.
        let shopName: String = coupon.merchant.text(lang)
        return Button {
            session.couponID = coupon.id
            session.go(CheinLink.to("coupon-detail"), state: coupon.screenState, params: ["id": coupon.id])
        } label: {
            L13RowLabel(
                title: coupon.name.text(lang),
                subtitle: shopName,
                lead: .icon("gift.fill", tint: usable ? CheinColor.accent : CheinColor.textTertiary),
                divider: divider
            ) {
                // A solid dot: the wallet rows draw no live halo.
                L13ValueColumn(dot: L13StatusDot(title: coupon.label.text(lang), color: L13DotTone.coupon(coupon), live: false))
            }
        }
        .buttonStyle(L13RowPressStyle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("\(coupon.name.text(lang))，\(shopName)，\(coupon.label.text(lang))"))
        .accessibilityAddTraits(.isButton)
        .contextMenu {
            if let shop = coupon.shop {
                Button {
                    session.openMap(shop)
                } label: {
                    Label(L13Copy.directions.text(lang), systemImage: "mappin")
                }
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

struct L13CouponDetailView: View {
    let state: String
    @EnvironmentObject private var session: L13Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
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

    /// This coupon. QA-384: live only the pushed one once it is read, else nil (never a sample or another coupon);
    /// samples keep their fallback for the review pictures.
    private var coupon: L13Coupon? { session.coupon(ref ?? session.couponID) }

    /// Live: read this coupon of the owner and open in its state (used / expired / void / not started / not mine).
    /// Live data reads it in every state the wallet opens it in; the server's state wins.
    private func reloadLive() async {
        guard let data = session.data else { return }
        guard let id = ref, !id.isEmpty else {
            live = "missing-param"
            return
        }
        // A coupon the wallet opened as used / expired / … keeps that page while the read runs, then the server's.
        if state == "normal" || coupon == nil { live = "loading" }
        let next: String = await session.l13LoadCoupon(data, id: id)
        // Leaving the page during the read says nothing and changes nothing.
        guard !Task.isCancelled else { return }
        live = next
        // Only a usable coupon of the owner asks for a code (used / expired / void / not-mine stay results).
        guard live == "normal" else { return }
        guard let made = data.couponCode(id: id) else {
            code = .off
            return
        }
        codeSession = made
        code = .loading
        await made.start()
        guard !Task.isCancelled else { return }
        apply(made.snapshot)
    }

    /// Live pull-to-refresh: reads the coupon again without the loading reset. A running code session gets a fresh
    /// code as 刷新 does (no toast); without one the code starts as on the first read. A failed pull keeps the page
    /// and says 刷新失败 once.
    private func pullRefresh() async {
        guard let data = session.data, let id = ref, !id.isEmpty else { return }
        let next: String = await session.l13LoadCoupon(data, id: id)
        // Leaving the page during the read says nothing and changes nothing.
        guard !Task.isCancelled else { return }
        guard next != "error" else {
            session.toast(L13Copy.refreshFailedRetry, haptic: .error)
            return
        }
        if next == "normal", let running = codeSession {
            await running.retry()
            guard !Task.isCancelled else { return }
            apply(running.snapshot)
            return
        }
        codeSession?.end()
        codeSession = nil
        live = next
        guard live == "normal" else { return }
        guard let made = data.couponCode(id: id) else {
            code = .off
            return
        }
        codeSession = made
        code = .loading
        await made.start()
        guard !Task.isCancelled else { return }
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
        case .needsSignIn: live = "login-pending"
        case .revoked: live = "revoked"
        // The server switched code issuance off (source 503): the prototype's `disabled` block, not a retry.
        case .serviceDisabled: live = "disabled"
        case .failed: live = "error"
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

    /// Live, codes are off for this build or market (`.off`, no request sent): the page shows the coupon's facts
    /// only, with no code well, countdown or line that promises a way to redeem (ui-3, 12-24).
    private var codesOff: Bool { Self.showsNoCode(phase: code.phase, live: session.data != nil) }

    static func showsNoCode(phase: L13CouponCodePhase, live: Bool) -> Bool {
        live && phase == .off
    }

    var body: some View {
        Group {
            switch live {
            case "missing-param":
                L13BusyStatus(title: L13Copy.missingCoupon, detail: L13Copy.missingCouponDetail, symbol: "info.circle", actionTitle: L13Copy.back, waits: false) {
                    session.back()
                }
            case "not-mine":
                L13BusyStatus(title: L13Copy.notMine, detail: L13Copy.notMineDetail, symbol: "lock", actionTitle: L13Copy.back, waits: false) {
                    session.back()
                }
            case "not-started":
                // Live without a code session: read the coupon again and show what the server answers (no fixed wait).
                L13BusyStatus(title: L13Copy.notYet, detail: notYetLine, symbol: "clock", actionTitle: L13Copy.fetchAgain,
                              waits: codeSession == nil && session.data == nil) {
                    if codeSession != nil {
                        liveRetry()
                    } else if session.data != nil {
                        session.pulse(.light)
                        live = "loading"
                        Task { @MainActor in await reloadLive() }
                    } else {
                        session.toast(L13Copy.notYet, haptic: .warning)
                    }
                }
            case "login-pending":
                // `R.empty({ icon: 'person', title: 登录状态待确认, action: 登录 })`.
                L13BusyStatus(title: L13StateCopy.couponLoginPending, symbol: "person.fill", actionTitle: L13StateCopy.signIn, waits: false) {
                    session.go("login")
                }
            case "revoked":
                // `R.empty({ seal: '撤', title: 优惠券已撤销, sub: 商家已撤回这张券 })`: a result, no action.
                L13BusyStatus(title: L13StateCopy.couponRevoked, detail: L13StateCopy.couponRevokedDetail, seal: "撤", waits: false)
            case "disabled":
                // `R.empty({ icon: 'qr', title: 核销码暂不可用, sub: 请联系客服, action: 联系客服 })`.
                L13BusyStatus(title: L13StateCopy.couponDisabled, detail: L13StateCopy.couponDisabledDetail, symbol: "qrcode", actionTitle: L13Copy.contact, waits: false) {
                    session.sheet = .customerService
                }
            case "loading":
                // `coupon-detail` loading: the coupon ticket with a pulsing code well and 生成中…. A live coupon not
                // read yet has nothing honest to draw, so it keeps the plain card-shaped block (`absent`).
                present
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
                    // A voided coupon is a state, not an error: the 已过期 ring (red is for errors only).
                    tint: CheinColor.textSecondary,
                    fill: CheinColor.surface,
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
        // `coupon-detail` is `large: false`: 核销码 inline (优惠券 once the coupon is used, expired or void).
        .modifier(L13Chrome(title: endedTitle ? L13Copy.coupons : L13ParityCopy.couponCode, trailing: nil, inline: true))
        .modifier(L13EdgeBack(blocked: !covers.isEmpty))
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
        return coupon?.date ?? L13Copy.notYetDetail
    }

    /// 核销时间 · 商家. Live without a redeemed time only the shop (the sample time is the samples' only).
    private var usedLine: CheinCopy? {
        guard let coupon else { return nil }
        let liveUsed: CheinCopy? = code.usedAt.map { L13LiveCopy.couponUsedAt($0) }
        guard let used = liveUsed ?? coupon.used ?? (session.data == nil ? L13Copy.usedOnDec11 : nil) else { return coupon.merchant }
        return CheinCopy(zh: "\(used.zh) · \(coupon.merchant.zh)", en: "\(used.en) · \(coupon.merchant.en)")
    }

    /// Live, no coupon to draw: the card-shaped block while it is read, or the failed read with 重试.
    @ViewBuilder
    private var absent: some View {
        if live == "error" {
            L13BusyStatus(title: L13Copy.couponError, detail: L13StateCopy.errorDetail, symbol: "wifi.slash", actionTitle: L13StateCopy.tryAgain, waits: false) {
                retry()
            }
        } else {
            L13Bone(radius: 22)
                .frame(maxWidth: L13PresentMetrics.cardWidth)
                .frame(height: L13PresentMetrics.couponLoadHeight)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .padding(.top, CheinSpace.side)
                .padding(.horizontal, CheinSpace.side)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(L13StateCopy.loading.text(lang)))
        }
    }

    private var endedTitle: Bool { live == "used" || live == "expired" || live == "unavailable" }

    /// `.tb2-td` (zzz-r2-1219f.js coupon-detail): the `c7.ticket` — kicker merchant, title, terms, 有效期, dashed
    /// perforation with notches, the 208 pt code with 出示给店员扫码 — then the countdown with its bar and the tinted
    /// 刷新, then the shop row (opens the map menu).
    @ViewBuilder
    private var present: some View {
        if let coupon {
            presentCard(coupon)
        } else {
            absent
        }
    }

    private func presentCard(_ coupon: L13Coupon) -> some View {
        ScrollView {
            VStack(spacing: 0) {
                if live == "poll-error" {
                    L13ErrBanner(copy: L13Copy.pollError, actionTitle: L13Copy.retry) {
                        if codeSession != nil {
                            liveRetry()
                        } else {
                            live = "normal"
                            session.pulse(.success)
                        }
                    }
                    .padding(.bottom, CheinRadius.s)
                }
                // Large text stays upright so a rotated card cannot clip the controls.
                let rotateCard = land && typeSize <= .large
                couponTicket(coupon)
                    .rotationEffect(.degrees(rotateCard ? 90 : 0))
                    .scaleEffect(rotateCard ? 0.8 : 1)
                    .padding(.vertical, rotateCard ? L13PresentMetrics.landMargin : 0)
                    .animation(CheinMotion.push, value: land)
                    .padding(.top, 4)
                if counting && !codesOff {
                    countdown
                        .padding(.top, 14)
                }
                if let shop = coupon.shop {
                    shopRow(shop)
                        .padding(.top, CheinSpace.side)
                }
                if session.data == nil && counting {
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
                    .padding(.top, CheinRadius.xs)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, L13PresentMetrics.landMargin)
        }
        .refreshable { await pullRefresh() }
        .background(CheinPaper.ground.ignoresSafeArea())
    }

    /// `有效期至 12月31日` → `12月31日` for the 有效期 fact; nil when the date line is not a validity line.
    private func validUntil(_ coupon: L13Coupon) -> String? {
        let zh = coupon.date.zh
        guard let mark = zh.range(of: "有效期至") else { return nil }
        let zhValue = zh[mark.upperBound...].trimmingCharacters(in: .whitespaces)
        guard !zhValue.isEmpty else { return nil }
        if lang == .en, let until = coupon.date.en.range(of: "until ") {
            return String(coupon.date.en[until.upperBound...])
        }
        return zhValue
    }

    private func couponTicket(_ coupon: L13Coupon) -> some View {
        let until: String? = validUntil(coupon)
        return VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                Text(coupon.merchant.text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                Text(coupon.name.text(lang))
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(CheinPaper.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text(coupon.detail.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinPaper.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                if until != nil || coupon.number != nil {
                    // 有效期 · 券号 side by side, as the ticket's 票种 · 有效期; stacked at largest text.
                    let facts = typeSize.isAccessibilitySize
                        ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
                        : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
                    facts {
                        if let until { couponFact(L13ParityCopy.validUntil, until) }
                        if let number = coupon.number { couponFact(L13ParityCopy.couponNumber, number) }
                    }
                    .padding(.top, CheinRadius.s)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 30)
            .padding(.horizontal, 22)
            .padding(.bottom, 18)
            if !codesOff {
                codeStub
            }
        }
        .background(CheinPaper.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    /// The perforation and the code well under the coupon's facts.
    @ViewBuilder
    private var codeStub: some View {
        L13Dash(color: CheinPaper.ink.opacity(0.14))
            .padding(.horizontal, 18)
            .overlay {
                HStack {
                    Circle().fill(CheinPaper.ground).frame(width: 24, height: 24).offset(x: -12)
                    Spacer()
                    Circle().fill(CheinPaper.ground).frame(width: 24, height: 24).offset(x: 12)
                }
                .accessibilityHidden(true)
            }
        VStack(spacing: 10) {
            qrBlock
            if live == "loading" {
                Text(L13Copy.generating.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinPaper.ink2)
                    .multilineTextAlignment(.center)
            } else if live != "error" {
                Text(L13ParityCopy.showStaff.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinPaper.ink2)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 250)
        .padding(.top, 18)
        .padding(.horizontal, 22)
        .padding(.bottom, 22)
    }

    private func couponFact(_ label: CheinCopy, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label.text(lang))
                .font(.chein(.caption))
                .foregroundStyle(CheinPaper.ink3)
            // Largest text: the whole value, no shrink (as `ticketFact`).
            Text(value)
                .font(.callout.weight(.semibold))
                .foregroundStyle(CheinPaper.ink)
                .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                .minimumScaleFactor(typeSize.isAccessibilitySize ? 1 : 0.8)
                .fixedSize(horizontal: false, vertical: typeSize.isAccessibilitySize)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    /// `R.list([{ icon: 'pin', title: shop name, sub: address }])`.
    private func shopRow(_ shop: CheinCopy) -> some View {
        let parts = shop.text(lang).components(separatedBy: " · ")
        let name = parts.first ?? shop.text(lang)
        let address = parts.count > 1 ? parts.dropFirst().joined(separator: " · ") : nil
        return CheinPlayGroup {
            Button {
                session.openMap(shop)
            } label: {
                CheinPaperRowLabel(lead: .icon("mappin.and.ellipse"), title: name, subtitle: address)
            }
            .buttonStyle(CheinPaperRowStyle())
            .accessibilityLabel(Text(L13Copy.openMap(shop.text(lang)).text(lang)))
            .cheinMenuSource()
        }
    }

    /// `.tb2-qrph.lg`: a 236 pt well — pulsing while the code is made, ink 6 % with the orange warn glyph, the
    /// line and a tinted 重试 when it failed; otherwise the white code box.
    @ViewBuilder
    private var qrBlock: some View {
        if live == "loading" {
            L13Bone(radius: 18)
                .aspectRatio(1, contentMode: .fit)
                .frame(maxWidth: L13PresentMetrics.codeWell)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(L13Copy.generating.text(lang)))
        } else if live == "error" {
            retryPrompt
                .frame(maxWidth: .infinity, minHeight: typeSize.isAccessibilitySize ? nil : L13PresentMetrics.codeWell)
                .frame(maxWidth: L13PresentMetrics.codeWell)
                .background(CheinPaper.ink.opacity(0.06), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        } else {
            squareCode
        }
    }

    private var squareCode: some View {
        VStack(spacing: CheinSpace.side) {
            squareWell
            // AX sizes: the live line (loading / paused / service off) sits under the well, never clipped inside it.
            if liveLineBelow {
                L13Text(copy: liveCodeLine, style: .footnote, color: CheinColor.primaryText, alignment: .center)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    /// Live, no code drawn, and accessibility text: the line leaves the 230 pt well.
    private var liveLineBelow: Bool {
        guard session.data != nil, typeSize.isAccessibilitySize else { return false }
        return !liveCodeDrawn
    }

    private var liveCodeDrawn: Bool {
        guard code.phase == .ready else { return false }
        if code.token != nil { return true }
        guard let bytes = code.image else { return false }
        return UIImage(data: bytes) != nil
    }

    private var squareWell: some View {
        ZStack {
            if session.data != nil {
                liveCode
            } else {
                Button(action: refresh) {
                    L13QRCode(seed: (coupon?.id ?? "") + "\(seed)", couponMark: true)
                        .padding((L13PresentMetrics.codeBox - L13PresentMetrics.code) / 2)
                        .overlay { L13ScanBand() }
                        .rotationEffect(.degrees(land && typeSize > .large ? 90 : 0))
                }
                .buttonStyle(L13PressStyle())
                .accessibilityLabel(Text(L13Copy.refreshCode.text(lang)))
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
            if !typeSize.isAccessibilitySize {
                L13Text(copy: liveCodeLine, style: .footnote, color: CheinColor.primaryText, alignment: .center)
                    .padding(CheinSpace.side)
            }
        }
    }

    private var liveCodeLine: CheinCopy {
        switch code.phase {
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

    /// `.tb2-qrph.err` (`zzz-r2-1219f.js:548`, 核销码加载失败 · 重试) drawn by the module's state view: 检查网络后重试,
    /// wifi.slash and the one tinted 重试. A code the server switched off keeps the server's sentence, without the
    /// network line, under the page's `qr` mark (`disabled`, :538).
    private var retryPrompt: some View {
        let refused = code.phase == .serviceDisabled && session.data != nil
        return L13Unavailable(
            title: refused ? L13LiveCopy.couponServiceOff : L13StateCopy.couponCodeError,
            detail: refused ? nil : L13StateCopy.errorDetail,
            symbol: refused ? "qrcode" : "wifi.slash",
            actionTitle: L13StateCopy.tryAgain,
            busy: retrying,
            compact: true,
            action: retry
        )
    }

    /// `.tb2-cd`: `N 秒后自动刷新` (13 pt ink2) over the 120 × 4 accent bar, then the tinted 刷新 capsule.
    private var countdown: some View {
        VStack(spacing: 8) {
            Text(L13ParityCopy.refreshesIn(leftText).text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinPaper.ink2)
                .monospacedDigit()
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Capsule()
                .fill(CheinPaper.fill)
                .frame(width: 120, height: 4)
                .overlay(alignment: .leading) {
                    Capsule()
                        .fill(CheinPaper.accent)
                        .frame(width: 120 * CGFloat(max(0, min(barLeft, 60))) / 60, height: 4)
                        .animation(.linear(duration: 1), value: barLeft)
                }
                .accessibilityHidden(true)
            Button(action: refresh) {
                Label(L13ParityCopy.refresh.text(lang), systemImage: "arrow.clockwise")
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinPaper.accent)
                    .padding(.horizontal, 20)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinPaper.accent.opacity(0.16), in: Capsule())
                    .contentShape(Capsule())
            }
            .buttonStyle(L13PressStyle())
            .padding(.top, 6)
            .accessibilityLabel(Text(L13Copy.refreshCode.text(lang)))
        }
        .frame(maxWidth: .infinity)
    }

    /// Seconds left for the bar (live: only while a code is shown).
    private var barLeft: Int {
        if session.data == nil { return left }
        return code.phase == .ready ? (code.seconds ?? left) : 0
    }

    @ViewBuilder
    private func ended(
        ring: String,
        tint: Color,
        fill: Color,
        title: CheinCopy,
        detail: CheinCopy?,
        showDate: Bool,
        contact: Bool
    ) -> some View {
        if let coupon {
            endedCard(coupon, ring: ring, tint: tint, fill: fill, title: title, detail: detail, showDate: showDate, contact: contact)
        } else {
            absent
        }
    }

    private func endedCard(
        _ coupon: L13Coupon,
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
        // Live without a code session: read the coupon again instead of the sample retry.
        if session.data != nil {
            Task { @MainActor in await reloadLive() }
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

#Preview("coupon-detail · login-pending") {
    L13OrdersRoot(pageID: "coupon-detail", state: "login-pending")
}

#Preview("coupon-detail · revoked") {
    L13OrdersRoot(pageID: "coupon-detail", state: "revoked")
}

#Preview("coupon-detail · disabled") {
    L13OrdersRoot(pageID: "coupon-detail", state: "disabled")
}
