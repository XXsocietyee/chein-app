import SwiftUI
import CheinDesign
import CheinRoute
import CheinAssets
#if canImport(UIKit)
import UIKit
#endif

/// Walk copy that the prototype walk does not carry (it uses fixture lines like "昨天 21:40").
enum L03WalkText {
    static let tiles = CheinCopy(zh: "点亮地块", en: "Tiles lit")
    static let explored = CheinCopy(zh: "探索度", en: "Explored")
    static let purposeTitle = CheinCopy(zh: "开始前确认", en: "Before you start")
    static let purposeMsg = CheinCopy(
        zh: "漫游时城瘾会使用你的位置记录轨迹、点亮地块和到店打卡。结束漫游后停止使用。",
        en: "While you roam, Chein uses your location to record your route, light up tiles and check in at places. It stops when the roam ends."
    )
    static let presence = CheinCopy(zh: "让附近的人看到我", en: "Let people nearby see me")
    static let presenceSub = CheinCopy(zh: "只显示大概位置，结束漫游后自动关闭", en: "Only an approximate spot. Turns off when the roam ends")
    static let acceptGo = CheinCopy(zh: "同意并开始", en: "Agree and start")
    static let locating = CheinCopy(zh: "正在定位…", en: "Finding your location…")
    static let recovering = CheinCopy(zh: "正在核对上次的漫游…", en: "Checking your last roam…")
    static let finishing = CheinCopy(zh: "正在结算…", en: "Getting results…")
    static let paused = CheinCopy(zh: "已暂停", en: "Paused")
    static let recoverMsg = CheinCopy(
        zh: "本机有一次未结束的漫游，核对后可继续或结束。",
        en: "An unfinished roam is on this device. Check it to continue or end it."
    )
    static let check = CheinCopy(zh: "核对", en: "Check")
    static let keepLocal = CheinCopy(zh: "保留并继续", en: "Keep and continue")
    static let unavailableTitle = CheinCopy(zh: "漫游暂不可用", en: "Roaming isn't available")
    static let unavailableMsg = CheinCopy(zh: "当前账号或地区暂不支持。", en: "Not available for this account or region.")
    static let locationTitle = CheinCopy(zh: "无法获取准确位置", en: "Couldn't get a precise location")
    static let locationMsg = CheinCopy(zh: "请在设置中允许精确位置，到开阔处再试。", en: "Allow precise location in Settings, then try in the open.")
    static let tryAgain = CheinCopy(zh: "再试一次", en: "Try again")
    static let places = CheinCopy(zh: "附近据点", en: "Spots nearby")
    static let noPlaces = CheinCopy(zh: "附近还没有据点", en: "No spots nearby yet")
    static let placesFailed = CheinCopy(zh: "附近据点加载失败", en: "Couldn't load spots nearby")
    static let checkIn = CheinCopy(zh: "打卡", en: "Check in")
    static let checked = CheinCopy(zh: "已打卡", en: "Checked in")
    static let pending = CheinCopy(zh: "待确认", en: "Pending")
    static let shop = CheinCopy(zh: "商户", en: "Shop")
    static let spot = CheinCopy(zh: "据点", en: "Spot")
    static let stampDone = CheinCopy(zh: "打卡成功", en: "Checked in")
    static let unresolvedMsg = CheinCopy(zh: "打卡待确认，结算时核对", en: "Check-in pending. Confirmed with your results")
    static let failedMsg = CheinCopy(zh: "打卡失败，请稍后重试", en: "Check-in failed. Try again later")
    static let presenceFailed = CheinCopy(zh: "附近的人位置未同步", en: "Your location for people nearby isn't syncing")
    static let presenceSaveFailed = CheinCopy(zh: "设置未保存，请稍后重试", en: "Not saved. Try again later")
    static let foreground = CheinCopy(zh: "回到城瘾才能继续记录", en: "Come back to Chein to keep recording")
    static let consentFailed = CheinCopy(zh: "位置授权未保存，请重新开始", en: "Location consent not saved. Tap start again")
    static let endMsg = CheinCopy(
        zh: "足迹和打卡都会保存，本次漫游立即结算，结束后不能继续这一次。",
        en: "Your route and check-ins are saved. You'll see results now, and this roam can't be continued."
    )
    static let endClosedMsg = CheinCopy(
        zh: "服务器无法继续这次漫游，本机未同步的足迹会清除。",
        en: "The server can't continue this roam. Footprints on this device that haven't synced will be removed."
    )
    static let firstFind = CheinCopy(zh: "首次发现", en: "First discovery")
    static let coupon = CheinCopy(zh: "领优惠券", en: "Get a coupon")
    static let couponHint = CheinCopy(zh: "到店有礼", en: "In-store gift")
    static let walkOn = CheinCopy(zh: "先继续走", en: "Keep walking")
    static let settled = CheinCopy(zh: "已结算", en: "Results in")
    static let xp = CheinCopy(zh: "经验", en: "XP")
    static let newTiles = CheinCopy(zh: "新地块", en: "New tiles")
    static let newPlaces = CheinCopy(zh: "新据点", en: "New spots")
    static let shops = CheinCopy(zh: "探店", en: "Shops")
    static let medal = CheinCopy(zh: "本次勋章", en: "Badge")
    static let background = CheinCopy(zh: "后台持续记录中", en: "Recording in the background")

    /// V54: MP pages/roam/index.wxml `.zc-far` 「还差 N 米才能打卡」 under a too-far (greyed) 打卡.
    static func farHint(_ meters: Int, _ lang: CheinLang) -> String {
        if meters >= 1000 {
            let km = String(format: "%.1f", Double(meters) / 1000)
            return lang == .en ? "\(km) km to go before you can check in" : "还差 \(km) 公里才能打卡"
        }
        return lang == .en ? "\(meters) m to go before you can check in" : "还差 \(meters) 米才能打卡"
    }

    /// V54: the greyed button's spoken label (MP aria-label 「还差 N 米才能打卡，走近后再试」).
    static func farLabel(_ meters: Int, _ lang: CheinLang) -> String {
        farHint(meters, lang) + (lang == .en ? ". Move closer and try again" : "，走近后再试")
    }
}

/// Fits the walk's real coordinates into the art map's drawing (0…1), north up, so the track and places
/// sit on the prototype map. Display only: no distances are read from it.
struct L03WalkProjection {
    let minLat: Double
    let maxLat: Double
    let minLon: Double
    let maxLon: Double

    init(points: [L03WalkPoint]) {
        guard let first = points.first else {
            minLat = 0; maxLat = 1; minLon = 0; maxLon = 1
            return
        }
        var lo = (first.latitude, first.longitude)
        var hi = (first.latitude, first.longitude)
        for point in points {
            lo.0 = min(lo.0, point.latitude)
            lo.1 = min(lo.1, point.longitude)
            hi.0 = max(hi.0, point.latitude)
            hi.1 = max(hi.1, point.longitude)
        }
        // At least ~800 m across, so a fresh walk does not fill the map with one step.
        let span: Double = max(0.008, max(hi.0 - lo.0, hi.1 - lo.1))
        let midLat: Double = (lo.0 + hi.0) / 2
        let midLon: Double = (lo.1 + hi.1) / 2
        minLat = midLat - span / 2
        maxLat = midLat + span / 2
        minLon = midLon - span / 2
        maxLon = midLon + span / 2
    }

    /// Into the map's central band (x 0.15…0.85, y 0.3…0.7 of the 400×800 drawing).
    func unit(_ point: L03WalkPoint) -> (Double, Double) {
        let fx: Double = (point.longitude - minLon) / max(maxLon - minLon, 0.000001)
        let fy: Double = (maxLat - point.latitude) / max(maxLat - minLat, 0.000001)
        return (0.15 + 0.7 * fx, 0.3 + 0.4 * fy)
    }
}

/// Which route the walk page shows: the walk's own (kept with it on this phone); before a walk exists (GO not yet
/// tapped, finding the first fix, or the fix refused) the route picked on roam-start. A walk to check or settle, or
/// a recovered one without a stored route, shows none: never the picked route over another walk.
enum L03WalkRouteRule {
    static func shown(_ snap: L03WalkSnapshot, planned: L03WalkRoute?) -> L03WalkRoute? {
        if let route = snap.route { return route }
        switch snap.phase {
        case .ready, .acquiring, .locationDenied: return planned
        default: return nil
        }
    }
}

/// Which reason the walk page shows above its card. The recorder keeps its last error after the walk goes on, so a walk
/// under way shows only that its tiles wait for the connection; the location card already says why the start was refused.
enum L03WalkNoticeRule {
    static func shown(_ snap: L03WalkSnapshot) -> L03WalkIssue {
        if snap.phase == .active, snap.uploadOffline { return .offline }
        switch snap.issue {
        case .offline, .foregroundRequired, .consentRequired:
            return snap.phase == .active ? .none : snap.issue
        case .locationOff, .locationQuality:
            return snap.phase == .paused ? snap.issue : .none
        case .none, .outOfRange, .unresolvedVisit, .recoveryRequired, .other:
            return .none
        }
    }
}

/// What 附近据点 says without a row: no spots only after the read; a walk restored and not yet continued has read nothing.
enum L03WalkPlacesRule {
    static func emptyLine(_ snap: L03WalkSnapshot) -> CheinCopy {
        if snap.placesFailed { return L03WalkText.placesFailed }
        if snap.placesRead { return L03WalkText.noPlaces }
        return snap.phase == .active ? L03Text.loading : L03WalkText.paused
    }

    /// 商户 · 12 人来过: the count as 地点卡 words it, only when the server sent one.
    static func line(_ place: L03WalkPlace) -> CheinCopy {
        let kind: CheinCopy = place.isShop ? L03WalkText.shop : L03WalkText.spot
        guard let total = place.visitors, let count = PlaceCardVisitors(faces: [], total: total)?.label else { return kind }
        return CheinCopy(zh: kind.zh + " · " + count.zh, en: kind.en + " · " + count.en)
    }

    /// The tapped pin's place while the walk still lists it; without it the sheet shows the whole list.
    static func picked(_ snap: L03WalkSnapshot, id: String?) -> L03WalkPlace? {
        guard let id else { return nil }
        return snap.places.first { $0.id == id }
    }
}

/// `roam-session` signed in: the live walk on the app's walk recorder, in the prototype's map / HUD / dock layout.
struct L03WalkLivePage: View {
    let data: L03RoamWalkData
    var isRoot: Bool
    /// lane-back-1224: this lane was pushed by another lane (the frame), so the first page can be swiped back too.
    @Environment(\.cheinPushedPage) private var pushed
    /// The official route picked on roam-start (`params.route`, from 沿这条线路漫游); nil for a free walk.
    var routeID: String? = nil
    @EnvironmentObject private var chrome: L03Chrome
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinRootTab) private var rootTab
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.cheinMe) private var me
    @Environment(\.openURL) private var openURL
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @StateObject private var model = L03WalkModel()
    @State private var presenceWanted = false
    @State private var placesShown = false
    /// The place whose pin was tapped: the sheet shows that one, 附近据点 shows all.
    @State private var pickedPlace: String?
    @State private var discovery: L03WalkDiscovery?
    /// 据点详情 was opened from the list: 首次发现 waits for the return to the walk.
    @State private var openingDetail = false
    @State private var visiting: String?
    @State private var stampTaps = 0
    @State private var presenceBusy = false
    @State private var confirmingEnd = false
    @State private var confirmingEndClosed = false
    /// 同意并开始 on a paused walk is being saved.
    @State private var agreeing = false
    /// The picked route as the official-route read returned it, used by GO; nil until read or when the read failed.
    @State private var plannedRoute: L03WalkRoute?
    /// GO was tapped before the route read answered: the route is handed to that walk when it arrives.
    @State private var routeAwaited = false
    /// The route read failed: one line, 线路加载失败 with 重试; the walk meanwhile is a free walk.
    @State private var routeReadFailed = false

    private var snap: L03WalkSnapshot { model.snap }
    /// The walk's own route; before the walk exists, the picked one (`L03WalkRouteRule`).
    private var shownRoute: L03WalkRoute? { L03WalkRouteRule.shown(snap, planned: plannedRoute) }

    var body: some View {
        Group {
            switch snap.phase {
            case .signedOut:
                VStack(spacing: 0) {
                    closeBar
                    ScrollView { RoamStatusPanel().padding(.vertical, 28) }
                }
                .background(CheinAmbientGround())
            case .finished:
                recap
            case .unavailable:
                VStack(spacing: 0) {
                    closeBar
                    ScrollView {
                        L03StateBox(symbol: "location.slash", title: L03WalkText.unavailableTitle.text(lang),
                                    detail: L03WalkText.unavailableMsg.text(lang),
                                    actionTitle: L03Text.back.text(lang)) { leave() }
                    }
                }
                .background(CheinAmbientGround())
            default:
                walkMap
            }
        }
        .l03HideBar()
        .l03HideSystemBack()
        // Its own back leaves without a question (`leave()` = `chrome.pop()`), so the swipe may too.
        .cheinSystemSwipeBack(L03Back.swipe(isRoot: isRoot, pushed: pushed))
        .sheet(isPresented: $placesShown, onDismiss: { showDiscovery() }) { placesSheet }
        .sheet(item: $discovery, onDismiss: { data.discoverySeen() }) { found in discoverySheet(found) }
        .onChange(of: snap.discovery) { _, found in
            guard found != nil else { return }
            // One sheet at a time: the list closes first and hands over in its `onDismiss`.
            if placesShown { placesShown = false } else { showDiscovery() }
        }
        .alert(L03Text.endTitle.text(lang), isPresented: $confirmingEnd) {
            Button(L03Text.end.text(lang), role: .destructive) {
                Task { await data.finish() }
            }
            Button(L03Text.cancel.text(lang), role: .cancel) {}
        } message: {
            Text(L03WalkText.endMsg.text(lang))
        }
        .alert(L03Text.endTitle.text(lang), isPresented: $confirmingEndClosed) {
            Button(L03Text.end.text(lang), role: .destructive) { data.endClosed() }
            Button(L03Text.cancel.text(lang), role: .cancel) {}
        } message: {
            Text(L03WalkText.endClosedMsg.text(lang))
        }
        .cheinHaptic(.heavy, trigger: stampTaps)
        .onAppear {
            model.bind(data, foreground: scenePhase == .active)
            presenceWanted = model.snap.presenceOn
            openingDetail = false
            showDiscovery()
        }
        .onDisappear { model.unbind() }
        // Signed in over this page: it does not appear again, so the new account's recorder is bound here.
        .onChange(of: me != nil) { _, signedIn in
            if signedIn, model.snap.phase == .signedOut { model.bind(data, foreground: scenePhase == .active) }
        }
        .onAppear { NotificationCenter.default.post(name: Notification.Name("chein.appUpdate.hold"), object: nil, userInfo: ["holder": "l03.walk", "on": true]) }
        .onDisappear { NotificationCenter.default.post(name: Notification.Name("chein.appUpdate.hold"), object: nil, userInfo: ["holder": "l03.walk", "on": false]) }
        .onChange(of: scenePhase) { _, value in
            // QA-108: `.inactive` (permission alert, Control Center, app switcher peek) is not leaving the walk;
            // only `.background` is (mini-program onHide). Pausing on `.inactive` stopped the walk seconds after 继续漫游.
            guard value != .inactive else { return }
            data.setForeground(value == .active)
        }
        .task(id: snap.phase == .active) { await pulseWhileActive() }
        .task(id: routeID) { await loadPlannedRoute() }
        .onChange(of: snap.phase) { _, _ in handOverRoute() }
    }

    /// The picked route through the official-route read (the same read official-route shows); no read, no route.
    /// A failed read shows 线路加载失败 with 重试 (one line); the walk meanwhile is a free walk, and a route read on retry
    /// still joins the walk GO started.
    private func loadPlannedRoute() async {
        guard let routeID, !routeID.isEmpty, let live = L03Wire.data else { return }
        routeReadFailed = false
        let result: CheinLoad<L03LiveRouteDetail> = await live.officialRoute(id: routeID)
        guard !Task.isCancelled else { return }
        switch result {
        case .loaded(let detail):
            plannedRoute = L03WalkRoute(detail: detail)
            handOverRoute()
        case .loading:
            break
        case .empty, .failed:
            let beforeGo: Bool = snap.phase == .ready || snap.phase == .acquiring || snap.phase == .locationDenied
            routeReadFailed = L03WalkRouteHandover.saysFailure(awaitingOrBeforeGo: routeAwaited || beforeGo, walkHasRoute: snap.route != nil)
        }
    }

    /// GO: with the route when it is read already; otherwise the route follows the walk once the read answers.
    private func go() {
        routeAwaited = plannedRoute == nil && !(routeID ?? "").isEmpty
        let route: L03WalkRoute? = plannedRoute
        Task { await data.start(presence: presenceWanted, route: route) }
    }

    /// A route read that answered after GO goes to the walk that GO started (`L03WalkRouteHandover`).
    private func handOverRoute() {
        switch L03WalkRouteHandover.step(awaiting: routeAwaited, routeRead: plannedRoute != nil, walkHasRoute: snap.route != nil, phase: snap.phase) {
        case .wait:
            break
        case .handOver:
            if let route = plannedRoute { _ = data.follow(route: route) }
            routeAwaited = false
        case .drop:
            routeAwaited = false
        }
    }

    // MARK: walk map

    private var walkMap: some View {
        let projection = L03WalkProjection(points: projectionPoints)
        return ZStack(alignment: .top) {
            if let surface = L03WalkWire.map {
                surface.walkMap(L03WalkMapScene(track: snap.track, fix: snap.fix, places: snap.places, route: shownRoute)) { id in
                    pickedPlace = id
                    placesShown = true
                }
                    .ignoresSafeArea()
            } else {
                L03Map(showFog: false, showLabels: false, dot: snap.fix.map { projection.unit($0) }, mist: true)
                    .ignoresSafeArea()
                trackLayer(projection).ignoresSafeArea().allowsHitTesting(false)
            }
            L03MistRing(pct: Double(snap.explorationPercent))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, CheinSpace.side)
                .padding(.top, 290)
                .allowsHitTesting(false)
            VStack(spacing: L03Measure.tight) {
                hud
                if typeSize.isAccessibilitySize {
                    // The lines and the card can be taller than the screen there: they scroll, so 开始漫游 is reached.
                    ViewThatFits(in: .vertical) {
                        largePanel
                        ScrollView { largePanel }
                    }
                    .frame(maxHeight: .infinity, alignment: .bottom)
                } else {
                    banners
                    Spacer(minLength: 0)
                    phasePanel
                }
            }
            .padding(.top, 48)
            .padding(.bottom, 26)
            .ignoresSafeArea(.container, edges: .bottom)
            // Pictures 27 (roam-session@live): the top row stands at the safe area's top, as the sample page's
            // `topBar` does, and the HUD 48 pt below it; inside the padded stack it began about 50 pt lower.
            VStack(spacing: 0) {
                topRow
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                Spacer(minLength: 0)
            }
        }
        .background(CheinColor.surface.ignoresSafeArea())
    }

    private var largePanel: some View {
        VStack(spacing: L03Measure.tight) {
            banners
            phasePanel
        }
    }

    /// Track, fix and located places: the box the art map shows.
    private var projectionPoints: [L03WalkPoint] {
        var points: [L03WalkPoint] = snap.track
        if let fix = snap.fix { points.append(fix) }
        if let route = shownRoute { points.append(contentsOf: route.stops.map { $0.point }) }
        for place in snap.places {
            if let point = place.point { points.append(point) }
        }
        return points
    }

    private var retryPlacesAction: (() -> Void)? {
        guard snap.canRetryPlaces else { return nil }
        let data: L03RoamWalkData = self.data
        return { Task { await data.retryPlaces() } }
    }

    private func trackLayer(_ projection: L03WalkProjection) -> some View {
        GeometryReader { geo in
            let fit = L03MapFit(viewport: .full, size: geo.size)
            Canvas { context, _ in
                if let route = shownRoute {
                    // The followed route under the walk: a grey dashed line through its stops, a ring at each stop.
                    if route.drawsLine {
                        var line = Path()
                        for (index, point) in route.line.enumerated() {
                            let unit = projection.unit(point)
                            let at: CGPoint = fit.unit(unit.0, unit.1)
                            if index == 0 { line.move(to: at) } else { line.addLine(to: at) }
                        }
                        context.stroke(line, with: .color(CheinColor.textSecondary), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round, dash: [6, 6]))
                    }
                    for stop in route.stops {
                        let unit = projection.unit(stop.point)
                        let at: CGPoint = fit.unit(unit.0, unit.1)
                        let ring = CGRect(x: at.x - 7, y: at.y - 7, width: 14, height: 14)
                        context.fill(Path(ellipseIn: ring), with: .color(CheinColor.surface))
                        context.stroke(Path(ellipseIn: ring), with: .color(CheinColor.textPrimary), lineWidth: 2)
                    }
                }
                if snap.track.count > 1 {
                    var path = Path()
                    for (index, point) in snap.track.enumerated() {
                        let unit = projection.unit(point)
                        let at: CGPoint = fit.unit(unit.0, unit.1)
                        if index == 0 { path.move(to: at) } else { path.addLine(to: at) }
                    }
                    context.stroke(path, with: .color(CheinColor.accent), style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
                }
                for place in snap.places {
                    guard let point = place.point else { continue }
                    let unit = projection.unit(point)
                    let at: CGPoint = fit.unit(unit.0, unit.1)
                    let rect = CGRect(x: at.x - 6, y: at.y - 6, width: 12, height: 12)
                    let tint: Color = place.confirmed ? CheinColor.success : (place.isShop ? CheinColor.warning : CheinColor.primaryFill)
                    context.fill(Path(ellipseIn: rect), with: .color(tint))
                }
            }
        }
        .accessibilityHidden(true)
    }

    private var topRow: some View {
        HStack {
            if !isRoot || chrome.canExit {
                CheinBackButton { leave() }
            }
            if let route = shownRoute {
                // The walk's title names the route it follows.
                Label(route.name, systemImage: "point.topleft.down.to.point.bottomright.curvepath")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CheinRadius.s)
                    .padding(.vertical, L03Measure.tight / 2)
                    .frame(minHeight: CheinHit.minimum)
                    .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.m))
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("roam.session.route")
            }
            Spacer(minLength: 0)
            if snap.phase == .active || snap.phase == .paused {
                Button {
                    pickedPlace = nil
                    placesShown = true
                } label: {
                    Label(L03WalkText.places.text(lang), systemImage: "mappin.and.ellipse")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .padding(.horizontal, CheinRadius.s)
                        .frame(minHeight: CheinHit.minimum)
                        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.m))
                }
                .buttonStyle(L03PressStyle())
            }
            if L03WalkWire.map != nil { L03FogLayersButton() } // ui-1 fog-memory: 地图图层 (L03FogMemory.swift)
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var hud: some View {
        HStack(spacing: L03Measure.tight) {
            stat(snap.elapsedSeconds.map { L03Data.clock(Double($0)) } ?? "--:--", L03Text.time.text(lang))
            stat(String(format: "%.2f", snap.distanceMeters / 1000), L03Text.km.text(lang))
            stat("\(snap.tiles)", L03WalkText.tiles.text(lang))
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.chein(.title3, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(CheinColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            Text(label)
                .font(.chein(.caption))
                // Labels under the numbers on the glass card: full white, 70 % was too weak over the light map (review 12-22).
                .foregroundStyle(CheinColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(.vertical, 10)
        .padding(.horizontal, CheinRadius.s)
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight + L03Measure.tight / 2)
        .background(CheinColor.surface.opacity(0.28), in: CheinRadius.continuous(CheinRadius.card))
        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.card))
        .overlay(CheinRadius.continuous(CheinRadius.card).strokeBorder(CheinColor.primaryFill.opacity(0.14), lineWidth: 0.5))
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var banners: some View {
        if routeReadFailed && snap.route == nil {
            L03Banner(text: L03Text.routeFail.text(lang), symbol: "exclamationmark.triangle", tone: .warning,
                      actionTitle: L03Text.retry.text(lang), action: { Task { await loadPlannedRoute() } })
        }
        let notice: L03WalkIssue = L03WalkNoticeRule.shown(snap)
        if notice == .offline {
            L03Banner(text: L03Text.offlineTrack.text(lang), symbol: "wifi.slash", tone: .error)
        } else if notice == .foregroundRequired {
            L03Banner(text: L03WalkText.foreground.text(lang), symbol: "arrow.uturn.backward", tone: .warning)
        } else if notice == .consentRequired {
            L03Banner(text: L03WalkText.consentFailed.text(lang), symbol: "hand.raised", tone: .warning)
        } else if notice == .locationOff {
            L03Banner(text: L03Text.turnOnBlocks.text(lang), symbol: "location.slash", tone: .warning,
                      actionTitle: L03Text.goTurnOn.text(lang), action: { openLocationSettings() })
        } else if notice == .locationQuality {
            L03Banner(text: L03WalkText.locationMsg.text(lang), symbol: "location.slash", tone: .warning,
                      actionTitle: L03CaptureCopy.openSettings.text(lang), action: { openLocationSettings() })
        }
        if snap.presenceOn && snap.presenceError {
            L03Banner(text: L03WalkText.presenceFailed.text(lang), symbol: "person.2.slash", tone: .info)
        }
        if snap.phase == .active && snap.continuesInBackground {
            L03Banner(text: L03WalkText.background.text(lang), symbol: "location.fill", tone: .info)
        }
    }

    // MARK: phase panel (bottom)

    @ViewBuilder private var phasePanel: some View {
        switch snap.phase {
        case .ready:
            consentCard
        case .locationDenied:
            deniedCard
        case .acquiring:
            waitCard(L03WalkText.locating)
        case .recovering:
            waitCard(L03WalkText.recovering)
        case .finishing:
            waitCard(L03WalkText.finishing)
        case .recoveryRequired:
            card(title: L03Text.recoverTitle.text(lang), detail: L03WalkText.recoverMsg.text(lang)) {
                HStack(spacing: 10) {
                    if snap.canEndClosed {
                        CheinButton(L03Text.endRoam.text(lang), kind: .secondary, enabled: !snap.busy) { confirmingEndClosed = true }
                    }
                    CheinButton(L03WalkText.check.text(lang), enabled: !snap.busy) {
                        Task { await data.recover() }
                    }
                }
            }
        case .active:
            activeDock
        case .paused:
            pausedCard
        case .signedOut, .finished, .unavailable:
            EmptyView()
        }
    }

    /// The start got no location: the permission is off (去开启 opens this app's Settings), or the position was too poor.
    private var deniedCard: some View {
        let off: Bool = snap.issue == .locationOff
        return card(title: (off ? L03Text.locationOff : L03WalkText.locationTitle).text(lang),
                    detail: (off ? L03Text.locationFollow : L03WalkText.locationMsg).text(lang)) {
            HStack(spacing: 10) {
                CheinButton((off ? L03Text.goTurnOn : L03CaptureCopy.openSettings).text(lang), kind: .secondary) { openLocationSettings() }
                CheinButton(L03WalkText.tryAgain.text(lang), enabled: !snap.busy) { go() }
            }
        }
    }

    private var consentCard: some View {
        card(title: L03WalkText.purposeTitle.text(lang), detail: L03WalkText.purposeMsg.text(lang)) {
            if snap.presenceAvailable {
                presenceRow
            }
            CheinButton((data.purposeAccepted ? L03Text.start : L03WalkText.acceptGo).text(lang), enabled: !snap.busy, haptic: .light) { go() }
        }
    }

    private var presenceRow: some View {
        Toggle(isOn: $presenceWanted) {
            VStack(alignment: .leading, spacing: 2) {
                Text(L03WalkText.presence.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                Text(L03WalkText.presenceSub.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .toggleStyle(CheinToggleStyle())
        .frame(minHeight: CheinSpace.rowHeight)
    }

    private var activeDock: some View {
        VStack(spacing: CheinRadius.s) {
            if snap.placesFailed {
                L03Banner(text: L03WalkText.placesFailed.text(lang), symbol: "exclamationmark.triangle", tone: .warning,
                          actionTitle: snap.canRetryPlaces ? L03Text.retry.text(lang) : nil,
                          action: retryPlacesAction)
            }
            if snap.presenceAvailable {
                Toggle(isOn: Binding(get: { snap.presenceOn }, set: { changePresence($0) })) {
                    Text(L03WalkText.presence.text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                }
                .toggleStyle(CheinToggleStyle())
                .disabled(presenceBusy)
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinHit.minimum)
                .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.m))
            }
            HStack(spacing: 10) {
                CheinButton(L03Text.pause.text(lang), kind: .secondary, enabled: snap.canStop) { data.pause() }
                CheinButton(L03Text.endRoam.text(lang), enabled: snap.canStop) { askEnd() }
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var pausedCard: some View {
        // Without the purpose answer the recorder does not continue, and only GO asked for it: ask here too.
        let asks: Bool = !data.purposeAccepted && !snap.endRequested
        return card(title: L03WalkText.paused.text(lang), detail: (asks ? L03WalkText.purposeMsg : L03Text.endRecap).text(lang)) {
            if snap.canContinueUnstarted {
                CheinButton(L03WalkText.keepLocal.text(lang), kind: .secondary) { data.continueUnstarted() }
            }
            HStack(spacing: 10) {
                // The recorder never continues a walk whose end was confirmed: only the end is offered then.
                CheinButton(L03Text.endRoam.text(lang), kind: snap.endRequested ? .primary : .secondary, enabled: !snap.busy) { askEnd() }
                if !snap.endRequested {
                    CheinButton((asks ? L03WalkText.acceptGo : L03Text.resume).text(lang), enabled: !snap.busy && !agreeing) {
                        guard asks else {
                            Task { await data.resume(presence: presenceWanted) }
                            return
                        }
                        agreeing = true
                        Task {
                            await data.agreeAndResume(presence: presenceWanted)
                            agreeing = false
                        }
                    }
                }
            }
        }
    }

    private func waitCard(_ copy: CheinCopy) -> some View {
        HStack(spacing: CheinRadius.s) {
            ProgressView()
            Text(copy.text(lang))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
        }
        .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinRadius.s)
        .accessibilityElement(children: .combine)
    }

    private func card<Content: View>(title: String, detail: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            VStack(alignment: .leading, spacing: L03Measure.tight / 2) {
                Text(title)
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Text(detail)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
            }
            .fixedSize(horizontal: false, vertical: true)
            content()
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinRadius.s)
        .modifier(L03Rise())
    }

    private var closeBar: some View {
        HStack {
            if !isRoot || chrome.canExit { CheinBackButton { leave() } }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinHit.minimum)
    }

    // MARK: places sheet

    /// 附近据点: the approved prototype has no sheet of its own for this list, so it takes the walk's card rows
    /// (`L03CardGroup` / `L03CardRow`): one card, a hairline between places. Empty and failed are one
    /// grey line in that card; the list follows `snap` (the walk model's refresh), as before.
    private var placesSheet: some View {
        let picked: L03WalkPlace? = L03WalkPlacesRule.picked(snap, id: pickedPlace)
        let listed: [L03WalkPlace] = picked.map { [$0] } ?? snap.places
        return L03SheetNav {
            ScrollView {
                VStack(spacing: 0) {
                    L03CardGroup {
                        if listed.isEmpty {
                            Text(L03WalkPlacesRule.emptyLine(snap).text(lang))
                                .font(.chein(.subhead))
                                .foregroundStyle(CheinColor.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                                .modifier(L03CardRow())
                        }
                        ForEach(Array(listed.enumerated()), id: \.element.id) { index, place in
                            if index > 0 { L03CardDivider() }
                            placeRow(place)
                                .modifier(L03CardRow())
                        }
                    }
                    .padding(.top, CheinRadius.s)
                    if let detail = picked?.detailID {
                        CheinButton(L03Text.spot.text(lang), kind: .secondary) { openDetail(detail) }
                            .padding(.horizontal, CheinSpace.side)
                            .padding(.top, CheinRadius.s)
                    }
                    Color.clear.frame(height: CheinSpace.sectionTop).accessibilityHidden(true)
                }
            }
            .scrollBounceBehavior(.basedOnSize)
            .background(CheinColor.sheet.ignoresSafeArea())
            .l03SheetBar(picked?.name ?? L03WalkText.places.text(lang)) { placesShown = false }
        }
        .cheinPresentation(.tall)
    }

    // MARK: 首次发现

    private func showDiscovery() {
        guard discovery == nil, !openingDetail else { return }
        discovery = snap.discovery
    }

    /// Approved state `reward` (xcx-roam-root.js): picture, name, 领优惠券, 先继续走. 领优惠券 only for a shop that gives one.
    private func discoverySheet(_ found: L03WalkDiscovery) -> some View {
        L03SheetNav {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                if let cover = found.cover {
                    CheinRemotePicture(url: cover) { _ in CheinColor.raised }
                        .frame(height: 160)
                        .frame(maxWidth: .infinity)
                        .clipShape(CheinRadius.continuous(CheinRadius.m))
                        .accessibilityHidden(true)
                }
                Text(found.name)
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                if found.hasCoupon {
                    Button {
                        discovery = nil
                        chrome.go(CheinLink.to("coupon-wallet"))
                    } label: {
                        HStack(spacing: CheinRadius.s) {
                            Text(L03WalkText.coupon.text(lang))
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                            Spacer(minLength: L03Measure.tight)
                            Text(L03WalkText.couponHint.text(lang))
                                .font(.chein(.footnote))
                                .foregroundStyle(CheinColor.textSecondary)
                        }
                        .fixedSize(horizontal: false, vertical: true)
                        .modifier(L03CardRow())
                        .background(CheinColor.raised, in: CheinRadius.continuous(CheinRadius.m))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(L03PressStyle())
                }
                CheinButton(L03WalkText.walkOn.text(lang), kind: .secondary) { discovery = nil }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinRadius.s)
            .l03SheetBody(L03WalkText.firstFind.text(lang)) { discovery = nil }
        }
        .cheinPresentation(.medium)
    }

    private func placeRow(_ place: L03WalkPlace) -> some View {
        HStack(spacing: CheinRadius.s) {
            if let detail = place.detailID {
                Button { openDetail(detail) } label: {
                    placeWords(place)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L03PressStyle())
                .accessibilityHint(L03Text.spot.text(lang))
            } else {
                placeWords(place)
            }
            Spacer(minLength: L03Measure.tight)
            if place.confirmed {
                Label(L03WalkText.checked.text(lang), systemImage: "checkmark.seal.fill")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.success)
            } else if place.unresolved {
                Text(L03WalkText.pending.text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.warning)
            } else if visiting == place.id {
                ProgressView()
            } else {
                // V54: like the MP `_checkinGap`, an unknown distance (no fix yet) does not block — the visit takes a
                // fresh fix and the recorder decides; only a known gap greys the button.
                let far = farGap(place)
                let blocked = snap.phase != .active || snap.busy || far != nil || visiting != nil
                Button { visit(place) } label: {
                    Text(L03WalkText.checkIn.text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.primaryText)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: 32)
                        .background(CheinColor.primaryFill, in: Capsule())
                        .compositingGroup()
                        .opacity(blocked ? CheinButton.disabledOpacity : 1)
                        .frame(minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L03PressStyle())
                .disabled(blocked)
                .accessibilityLabel(far.map { L03WalkText.farLabel($0, lang) } ?? L03WalkText.checkIn.text(lang))
            }
        }
        .frame(minHeight: CheinHit.minimum)
    }

    private func placeWords(_ place: L03WalkPlace) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(place.name)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
            Text(placeLine(place))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
            if let gap = farGap(place) {
                // V54: a too-far 打卡 says how far is left (MP `.zc-far`), never just greys out.
                (Text(Image(systemName: "exclamationmark.triangle.fill")) + Text(" ") + Text(L03WalkText.farHint(gap, lang)))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .multilineTextAlignment(.leading)
    }

    /// 据点详情 with the place's own id: its challenge, code and reviews are there.
    private func openDetail(_ id: String) {
        openingDetail = true
        placesShown = false
        chrome.go(CheinLink.to("poi-detail"), params: ["id": id])
    }

    /// Metres still to walk before this place's 打卡 counts; nil when in range, unknown, or already settled.
    private func farGap(_ place: L03WalkPlace) -> Int? {
        guard !place.confirmed, !place.unresolved, let gap = place.gapMeters, gap > 0 else { return nil }
        return gap
    }

    private func placeLine(_ place: L03WalkPlace) -> String {
        // V54: the distance left is its own 「还差 N 米才能打卡」 line under this one.
        L03WalkPlacesRule.line(place).text(lang)
    }

    // MARK: recap (settled)

    private var recap: some View {
        let result = snap.result
        return ScrollView {
            VStack(spacing: CheinSpace.cardGap) {
                HStack(spacing: L03Measure.tight) {
                    Image(systemName: "checkmark").font(.chein(.caption, weight: .bold))
                    Text(L03WalkText.settled.text(lang)).font(.chein(.footnote, weight: .semibold))
                }
                .foregroundStyle(CheinColor.success)
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinHit.minimum)
                .background(CheinColor.success.opacity(0.16), in: Capsule())
                (Text(String(format: "%.1f", result?.distanceKm ?? 0)).font(.chein(.largeTitle, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                    + Text(" km").font(.chein(.body)).foregroundStyle(CheinColor.textTertiary))
                    .italic()
                HStack(spacing: 0) {
                    recapStat(result?.totalXp, L03WalkText.xp)
                    recapStat(result?.newTiles, L03WalkText.newTiles)
                    recapStat(result?.newPlaces, L03WalkText.newPlaces)
                    recapStat(result?.shops, L03WalkText.shops)
                }
                .padding(.vertical, CheinSpace.side)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                .padding(.horizontal, CheinSpace.side)
                if let medal = result?.medal, !medal.isEmpty {
                    HStack(spacing: CheinSpace.cardGap) {
                        L03HexBadge(symbol: "star.fill", gold: true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L03WalkText.medal.text(lang)).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                            Text(medal).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(CheinSpace.side)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                    .padding(.horizontal, CheinSpace.side)
                }
                if let story = result?.story, !story.isEmpty {
                    Text(story)
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, CheinSpace.side)
                }
            }
            .padding(.top, CheinSpace.sectionTop * 2)
            .padding(.bottom, CheinSpace.sectionTop)
            .modifier(L03Rise())
        }
        .background(CheinColor.ground.ignoresSafeArea())
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 10) {
                if let id = result?.recordID, !id.isEmpty {
                    CheinButton(L03Text.viewRecord.text(lang)) { chrome.go(CheinLink.to("roam-record"), params: ["ts": id]) }
                }
                CheinButton(L03Text.done.text(lang), kind: .secondary) {
                    if let rootTab { rootTab("roam", nil, nil) } else { leave() }
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, 18)
            // The recap's `.cta` bar (roam.js recap): the kit fade instead of a flat ground.
            .cheinBottomFade(overlapping: 18)
        }
    }

    private func recapStat(_ value: Int?, _ label: CheinCopy) -> some View {
        VStack(spacing: L03Measure.tight / 2) {
            Text(value.map { "\($0)" } ?? "—").font(.chein(.title3, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
            Text(label.text(lang)).font(.chein(.caption)).foregroundStyle(CheinColor.textTertiary).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    // MARK: actions

    private func pulseWhileActive() async {
        guard snap.phase == .active else { return }
        while !Task.isCancelled && model.snap.phase == .active {
            // The clock ticks every second; the recorder samples every 3 s (old walk screen cadence).
            for _ in 0..<3 {
                do { try await Task.sleep(for: .seconds(1)) } catch { return }
                model.refresh()
            }
            // A walk holding background location keeps pulsing after Home; otherwise only in the foreground.
            // `.inactive` keeps sampling (the recorder is still in the foreground); `.background` without a hold stops.
            guard !Task.isCancelled, scenePhase != .background || model.snap.continuesInBackground else { return }
            await data.pulse()
            model.refresh()
        }
    }

    private func visit(_ place: L03WalkPlace) {
        guard visiting == nil else { return }
        visiting = place.id
        Task {
            let result: L03WalkVisitResult = await data.visit(placeID: place.id)
            visiting = nil
            model.refresh()
            switch result {
            case .confirmed:
                stampTaps += 1
                chrome.say(L03WalkText.stampDone.text(lang) + " · " + place.name)
            case .tooFar(let meters):
                if let meters { chrome.say(L03WalkText.farLabel(meters, lang)) } else { chrome.say(L03Text.approxMsg, lang) }
            case .unresolved:
                chrome.say(L03WalkText.unresolvedMsg, lang)
            case .failed:
                chrome.say(L03WalkText.failedMsg, lang)
            }
        }
    }

    private func changePresence(_ visible: Bool) {
        guard !presenceBusy else { return }
        presenceBusy = true
        Task {
            let saved: Bool? = await data.setPresence(visible: visible)
            presenceBusy = false
            if let saved { presenceWanted = saved } else { chrome.say(L03WalkText.presenceSaveFailed, lang) }
            model.refresh()
        }
    }

    private func askEnd() {
        confirmingEnd = true
    }

    private func openLocationSettings() {
        #if canImport(UIKit)
        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
        #endif
    }

    private func leave() {
        chrome.pop()
    }
}
