import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute

enum MapSheet: Identifiable, Equatable {
    case layers, list, pin(String), place(String)
    var id: String {
        switch self {
        case .layers: "layers"
        case .list: "list"
        case .pin(let id): "pin-\(id)"
        case .place(let id): "place-\(id)"
        }
    }
}

struct RoamMapPage: View {
    var state: String
    var isRoot: Bool
    /// lane-back-1224: this lane was pushed by another lane (the frame), so the first page can be swiped back too.
    @Environment(\.cheinPushedPage) private var pushed
    @EnvironmentObject private var chrome: L03Chrome
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var mode: String?
    @Namespace private var mapTabs
    @State private var segment = 0
    @State private var sheet: MapSheet?
    @State private var fog = true
    @AppStorage(L03FogDisplay.fogKey) private var liveFog = true
    @State private var pinsOn = true
    @State private var labels = true
    @State private var routeOn = true
    @State private var dimDot = false
    @State private var segmentTaps = 0
    @State private var startTaps = 0
    @State private var cover: MapSheet?
    @State private var confirm: L03Confirm?
    /// Live official routes / finished roams (nil = sample data: previews, CheinHost, tests).
    @State private var liveRoutes: [L03Official]?
    /// Platform city topics (they open the topic page). Kept apart from the routes: both count their own ids, so a route
    /// and a topic can carry the same number.
    @State private var liveTopics: [L03Official] = []
    @State private var livePast: [L03Past]?
    @State private var liveSeq = 0
    /// A read that failed is said in its own list with 重试, never as "no routes" / "no roams".
    @State private var routesFailed = false
    @State private var pastsFailed = false
    /// Live places around the roam area for the 地图内容 list (nil = not read yet).
    @State private var livePlaces: CheinLoad<[L03LivePlace]>?
    @State private var liveArea: String?
    /// 定位 on the real map.
    @State private var recenter = 0
    /// zz-invite-1219d.js: the received team invitation, a system sheet over the map (opened from the pin).
    @State private var inviteOpen = false
    @State private var inviteSeeded = false
    /// `map-display` (CheinHost): the walk map's 地图图层 sheet (L03FogMemory.swift) already up over the map.
    @State private var displayOpen = false
    @State private var displaySeeded = false

    private var isLive: Bool { L03Wire.data != nil }
    private var realMap: Bool { isLive && L03WalkWire.map != nil }
    private var routes: [L03Official] { liveRoutes ?? (isLive ? [] : L03Data.officials) }
    private var pasts: [L03Past] { livePast ?? (isLive ? [] : L03Data.recent) }
    private var largeText: Bool { dynamicTypeSize.isAccessibilitySize }
    private var shown: String { mode ?? state }
    /// Live: the drawing is a sample city, so no district is shown lit (the passport owns real coverage).
    private var lit: Set<String> { shown == "empty" || isLive ? [] : L03Data.litCity }
    private var percent: Int { Int((Double(lit.count) / Double(L03Data.cityCount) * 100).rounded()) }
    /// `team-invite` / `team-invite-open`: the inviter's pin where the team meets (sample invitation, fixture path only).
    private var showsInvitePin: Bool {
        (state == "team-invite" || state == "team-invite-open") && !isLive && shown != "zoomed-out"
    }
    private var mapPins: [L03POI] {
        guard pinsOn, shown != "zoomed-out", !isLive else { return [] }
        return L03Data.pois
    }

    var body: some View {
        ZStack(alignment: .top) {
            if shown == "loading" {
                CheinColor.ground.ignoresSafeArea()
                VStack {
                    Spacer()
                    VStack(spacing: CheinRadius.s) {
                        ForEach(0..<3, id: \.self) { _ in
                            Capsule()
                                .fill(CheinColor.textPrimary.opacity(0.06))
                                .frame(height: 22)
                        }
                    }
                    .padding(14)
                    .background(CheinColor.ground.opacity(0.66), in: CheinRadius.continuous(CheinRadius.l))
                    .padding(.horizontal, CheinRadius.s)
                    .padding(.bottom, 26)
                }
                .ignoresSafeArea(.container, edges: .bottom)
                zoomList
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            } else {
                cityMap
                if showsInvitePin {
                    // `.ivA-pin` at 226 × 292 in the 402 pt frame: 25 pt right of centre, the label ~100 pt under the bar.
                    L03TeamInvitePin(invite: .sample, meet: L03TeamInvite.sampleMeet) { inviteOpen = true }
                        .offset(x: 25)
                        .padding(.top, 101)
                        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                        .transition(.opacity)
                }
                VStack(spacing: largeText ? CheinSpace.cardGap : 0) {
                    topPills
                        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                    if largeText {
                        sideButtons
                    } else {
                        banners
                        Spacer()
                    }
                    dock
                }
                .padding(.top, CheinHit.minimum)
                .ignoresSafeArea(.container, edges: largeText ? [] : .bottom)
                if !largeText {
                    VStack {
                        sideButtons
                        Spacer()
                    }
                    // The side rail starts at 260 pt in the prototype, below the 62 pt navigation inset.
                    .padding(.top, 198)
                }
            }
            navBar
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        }
        .background(CheinColor.surface.ignoresSafeArea())
        .l03HideBar()
        .l03HideSystemBack()
        .cheinSystemSwipeBack(L03Back.swipe(isRoot: isRoot, pushed: pushed))
        .overlay {
            L03SheetStack(items: stack, tall: { if case .list = $0 { return true }; return false }, onPop: popTop) { item in
                sheetBody(item)
            } above: {
                if let confirm {
                    L03ConfirmBox(confirm: confirm) { self.confirm = nil }
                }
            }
        }
        .overlay {
            L03InviteCardLayer(
                invite: .sample,
                isPresented: $inviteOpen,
                onDecline: { chrome.say(CheinCopy(zh: "已婉拒", en: "Declined"), lang) },
                onViewTeam: { chrome.go(CheinLink.to("team-detail"), state: "member", params: ["teamId": "31"]) },
                onProfile: { chrome.go(CheinLink.to("user-profile"), params: ["name": L03TeamInvite.sample.inviterName.zh]) },
                onMute: { chrome.say(CheinCopy(zh: "已静音", en: "Muted"), lang) },
                onReport: { chrome.go(CheinLink.to("report")) }
            )
        }
        .background {
            Color.clear.sheet(isPresented: $displayOpen) { L03MapDisplaySheet() }
        }
        .cheinHaptic(.selection, trigger: segmentTaps)
        .cheinHaptic(.medium, trigger: startTaps)
        .task {
            guard state == "map-display", !displaySeeded, !isLive else { return }
            displaySeeded = true
            displayOpen = true
        }
        .task {
            // Reference roam-map@team-invite-open: the invite sheet is already up over the map (no scripted delay).
            guard state == "team-invite-open", !inviteSeeded, !isLive else { return }
            inviteSeeded = true
            inviteOpen = true
        }
        .onChange(of: scenePhase) { _, phase in
            // Back from Settings: 开启定位后 goes away once the permission is on.
            guard phase == .active, mode == "no-permission", let data = L03Wire.data, data.locationAllowed else { return }
            mode = "normal"
        }
        .task {
            // Runs again when the page comes back on screen; the routes are nil until a read has ended there.
            guard isLive, liveRoutes == nil else { return }
            await loadLive()
        }
    }

    /// Live: the app's real map with the spots around, each opening the pin sheet. The drawing of the sample city stays for
    /// previews and the review host.
    @ViewBuilder private var cityMap: some View {
        if isLive, let surface = L03WalkWire.map {
            surface.walkMap(L03WalkMapScene(track: [], fix: nil, places: pinsOn ? livePins : [], free: largeText ? .card : .cityMap, recenter: recenter, names: true)) { id in
                present(.pin(id))
            }
            .ignoresSafeArea()
            // The spots need the player's area: without the permission this would ask for it unasked.
            .task(id: shown) {
                guard livePlaces == nil, L03Wire.data?.locationAllowed == true else { return }
                await loadPlaces()
            }
        } else {
            L03Map(
                lit: lit,
                showFog: fog,
                showLabels: labels,
                showRoute: false,
                pins: mapPins,
                showPins: pinsOn,
                pinLabels: shown != "zoomed-out",
                dot: shown == "no-permission" || isLive ? nil : L03Data.cityDot,
                dimDot: dimDot,
                clusters: shown == "zoomed-out" && !isLive ? L03Data.clusters : [],
                mist: shown != "no-permission",
                // K4: names clear of the side column (the chips and the card are kept clear by the pin places).
                free: largeText ? nil : L03MapFreeArea.roamMap,
                onPin: { present(.pin($0.id)) },
                onCluster: { _ in mode = "normal" }
            )
            .ignoresSafeArea()
            .dynamicTypeSize(...DynamicTypeSize.large)
        }
    }

    private func livePlace(_ id: String) -> L03LivePlace? {
        guard case .loaded(let rows)? = livePlaces else { return nil }
        return rows.first { $0.id == id }
    }

    /// The pin sheet's words: name, kind and address of the real place.
    private func livePOI(_ place: L03LivePlace) -> L03POI {
        L03POI(id: place.id, name: CheinCopy(zh: place.name, en: place.name), kind: place.isShop ? L03RoamMapLive.shop : L03Text.pins,
               sub: CheinCopy(zh: place.address, en: place.address), tone: place.isShop ? .accent : .success, x: 0, y: 0, along: 0)
    }

    private func livePoint(_ place: L03LivePlace) -> CheinMapPoint? {
        CheinMapPoint(latitude: place.latitude, longitude: place.longitude)
    }

    private var livePins: [L03WalkPlace] {
        guard case .loaded(let rows)? = livePlaces else { return [] }
        return rows.compactMap { (row: L03LivePlace) -> L03WalkPlace? in
            guard let latitude = row.latitude, let longitude = row.longitude else { return nil }
            return L03WalkPlace(id: row.id, name: row.name, isShop: row.isShop, point: L03WalkPoint(latitude: latitude, longitude: longitude),
                                gapMeters: nil, confirmed: row.found, unresolved: false, detailID: row.id)
        }
    }

    /// Official routes (推荐) and the local finished-roam history (最近), plus the real location permission.
    private func loadLive() async {
        guard let data = L03Wire.data else { return }
        liveSeq += 1
        let seq = liveSeq
        // Prototype `loading`: skeleton dock while the routes and the history are read.
        mode = "loading"
        liveArea = data.areaLabel
        let routeResult: CheinLoad<[L03LiveRoute]> = await data.officialRoutes()
        let pastResult: CheinLoad<[L03LivePast]> = await data.recentRoams()
        // Another page opened before the answer: this read ends here, the next one starts when the page is back (also
        // when it is back before this one has ended).
        guard !Task.isCancelled, seq == liveSeq else { return }
        routesFailed = L03StartLive.routesFailed(routeResult)
        switch routeResult {
        case .loaded(let rows):
            liveTopics = rows.filter { $0.isTopic }.map { L03Wire.official($0) }
            liveRoutes = rows.filter { !$0.isTopic }.map { L03Wire.official($0) }
        case .empty, .failed, .loading:
            liveTopics = []
            liveRoutes = []
        }
        switch pastResult {
        case .loaded(let rows):
            livePast = rows.map { L03Wire.past($0) }
            pastsFailed = false
        case .empty:
            livePast = []
            pastsFailed = false
        case .failed, .loading:
            livePast = []
            pastsFailed = true
        }
        // Not the `offline` state: its line promises saved content, and this page keeps none.
        mode = data.locationAllowed ? "normal" : "no-permission"
    }

    private var navBar: some View {
        HStack(spacing: CheinSpace.cardGap) {
            if !isRoot || chrome.canExit {
                CheinBackButton { chrome.pop() }
            }
            Spacer()
            L03LiveGlass(symbol: "magnifyingglass", label: L03Text.search.text(lang)) {
                chrome.go(CheinLink.to("search-map"))
            }
            L03LiveGlass(symbol: "person.2", label: L03Text.nearbyGames.text(lang)) {
                chrome.go(CheinLink.to("roam-nearby"))
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var zoomList: some View {
        HStack {
            Spacer()
            // Live: no clusters or pins to zoom (sample-only), so 缩小 / 放大 is not offered.
            if !isLive { zoomButton }
            listButton
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinHit.minimum)
    }

    private var zoomButton: some View {
        Button {
            mode = shown == "zoomed-out" ? "normal" : "zoomed-out"
        } label: {
            pill((shown == "zoomed-out" ? CheinCopy(zh: "＋ 放大", en: "＋ Zoom in") : CheinCopy(zh: "－ 缩小", en: "－ Zoom out")).text(lang), dark: true)
        }
        .buttonStyle(L03L03MapPressStyle())
        .accessibilityLabel(shown == "zoomed-out" ? CheinCopy(zh: "放大地图", en: "Zoom map").text(lang) : CheinCopy(zh: "缩小地图", en: "Zoom out").text(lang))
    }

    private var listButton: some View {
        Button { present(.list) } label: {
            pill(L03Text.list.text(lang), symbol: "line.3.horizontal.decrease", dark: true)
        }
        .buttonStyle(L03L03MapPressStyle())
        .accessibilityLabel(CheinCopy(zh: "用列表查看地图内容", en: "View map content as a list").text(lang))
    }

    private var topPills: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 0) {
                // R4 reference: both groups on one row, the city and lit pills at full width.
                cityPills
                Spacer(minLength: L03Measure.tight)
                mapPills
            }
            VStack(spacing: L03Measure.tight) {
                cityPills.frame(maxWidth: .infinity, alignment: .leading)
                mapPills.frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var cityPills: some View {
        HStack(spacing: L03Measure.tight) {
            Button { chrome.go(CheinLink.to("city-picker")) } label: {
                pill(cityName, symbol: "mappin", trailing: "chevron.down")
            }
            if !isLive {
                Button { chrome.go(CheinLink.to("roam-passport")) } label: {
                    pill(L03Text.litPct.text(lang) + " \(percent)%")
                }
            }
        }
        .buttonStyle(L03L03MapPressStyle())
    }

    /// Live: the roam area's own name, or 当前位置 for a device fix (never the sample city).
    private var cityName: String {
        guard isLive else { return L03Text.shanghai.text(lang) }
        if let liveArea, !liveArea.isEmpty { return liveArea }
        return L03RoamMapLive.here.text(lang)
    }

    private var mapPills: some View {
        HStack(spacing: L03Measure.tight) {
            if !isLive { zoomButton }
            listButton
        }
    }

    /// `.ro-chip` (dark, 13 semibold, 12 pt sides) for 缩小 / 列表; the city pills keep the map glass.
    private func pill(_ title: String, symbol: String? = nil, trailing: String? = nil, dark: Bool = false) -> some View {
        HStack(spacing: dark ? 6 : 3) {
            if let symbol {
                L03Glyph(symbol, .caption, weight: .semibold)
            }
            Text(title)
                .font(.chein(.footnote, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            if let trailing {
                Image(systemName: trailing)
                    .font(.chein(.caption, weight: .semibold))
            }
        }
        .foregroundStyle(CheinColor.textPrimary)
        .padding(.horizontal, dark ? 14 : CheinRadius.s)
        // Reference roam-map: 缩小 / 列表 are 42 pt dark rounded rects (radius 14); the city pills stay 32 pt capsules.
        .frame(minHeight: dark ? 42 : 32)
        .background {
            if dark {
                RoundedRectangle(cornerRadius: 14, style: .continuous).fill(CheinColor.ground.opacity(0.72))
            } else {
                Capsule().fill(.ultraThinMaterial)
            }
        }
        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
        .contentShape(Rectangle())
    }

    private var sideButtons: some View {
        HStack {
            Spacer()
            VStack(spacing: CheinSpace.cardGap) {
                L03LiveGlass(symbol: "map", label: CheinCopy(zh: "图层", en: "Layers").text(lang)) { present(.layers) }
                // Live: only on the real map and with the permission; otherwise 定位 would claim a move that never happens.
                if !isLive || (L03WalkWire.map != nil && shown != "no-permission") {
                    L03LiveGlass(symbol: "safari", label: L03Text.locate.text(lang)) { locate() }
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    @ViewBuilder private var banners: some View {
        if shown == "no-permission" {
            L03AdaptiveRow(spacing: CheinRadius.xs) {
                HStack(spacing: CheinRadius.xs) {
                    // U10: a warning is the text colour, semibold, with the warning symbol (it was orange; grey read as a note).
                    Image(systemName: "exclamationmark.triangle.fill")
                    Text(L03Text.turnOnBlocks.text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                Button {
                    confirm = L03Confirm(title: L03Text.allowTitle, message: L03Text.allowCity, confirm: L03Text.allow, destructive: false) {
                        if let data = L03Wire.data {
                            Task {
                                // Allowed, even when the first position did not come in time.
                                let located = await data.requestLocation()
                                if located || data.locationAllowed { mode = "normal" }
                            }
                        } else {
                            mode = "normal"
                        }
                    }
                } label: {
                    Text(L03Text.turnOn.text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.accent)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L03PressStyle())
            }
            .font(.chein(.footnote))
            .foregroundStyle(CheinColor.textPrimary)
            .padding(.horizontal, 14)
            .background(CheinColor.textPrimary.opacity(0.05), in: CheinRadius.continuous(CheinRadius.s))
            .padding(.horizontal, CheinSpace.side)
        }
        if shown == "offline" {
            HStack(spacing: CheinRadius.xs) {
                Image(systemName: "wifi.slash")
                Text(L03Text.offlineCache.text(lang))
                    .l03Fit()
            }
            .font(.chein(.footnote))
            .foregroundStyle(CheinColor.destructive)
            .padding(.horizontal, 14)
            .padding(.vertical, CheinRadius.s)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.destructive.opacity(0.14), in: CheinRadius.continuous(CheinRadius.s))
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private var dock: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            if largeText {
                ScrollView {
                    VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                        banners
                        dockContent
                    }
                }
                .scrollBounceBehavior(.basedOnSize)
            } else {
                dockContent
            }
            Button {
                startTaps += 1
                chrome.go(CheinLink.to("roam-start"))
            } label: {
                HStack(spacing: L03Measure.tight) {
                    Image(systemName: "play.fill")
                    Text(L03Text.start.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .l03Fit()
                }
                .foregroundStyle(CheinColor.primaryText)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .background(CheinColor.primaryFill, in: Capsule())
            }
            .buttonStyle(L03L03MapPressStyle())
            .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        }
        .padding(14)
        .background(.regularMaterial, in: CheinRadius.continuous(32))
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, 24)
    }

    @ViewBuilder private var dockContent: some View {
        if shown == "empty" {
            Text(L03Text.fogCity.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .l03Fit()
        } else {
            segmentControl
            if isLive && !largeText && rowCount > L03RoamMapLive.dockRows {
                // The city's whole list: it scrolls inside the card, so the card never grows over the map and its bar.
                ScrollView {
                    VStack(spacing: 6) { segmentRows }
                }
                .frame(height: L03RoamMapLive.dockHeight)
            } else {
                VStack(spacing: largeText ? CheinSpace.cardGap : 6) {
                    segmentRows
                }
            }
        }
    }

    private var rowCount: Int { segment == 0 ? routes.count + liveTopics.count : pasts.count }

    @ViewBuilder private var segmentRows: some View {
        if segment == 0 {
            if isLive && routes.isEmpty && liveTopics.isEmpty {
                if routesFailed {
                    liveFailedRow(L03Text.routeFail.text(lang))
                } else {
                    liveEmptyRow(L03Text.noRoutes.text(lang))
                }
            }
            ForEach(routes) { route in
                Button {
                    chrome.routeID = route.id
                    chrome.go(CheinLink.to("official-route"), params: ["id": route.id])
                } label: { routeRow(route) }
                .buttonStyle(L03L03MapPressStyle())
            }
            ForEach(liveTopics) { topic in
                Button {
                    chrome.go(CheinLink.to("topic-detail"), params: ["id": topic.id])
                } label: { routeRow(topic) }
                .buttonStyle(L03L03MapPressStyle())
            }
        } else {
            if isLive && pasts.isEmpty {
                if pastsFailed {
                    liveFailedRow(L03RoamMapLive.pastFail.text(lang))
                } else {
                    liveEmptyRow(L03RoamMapLive.noPast.text(lang))
                }
            }
            ForEach(pasts) { past in
                Button {
                    chrome.routeID = past.id
                    chrome.go(CheinLink.to("roam-record"), params: ["ts": past.id])
                } label: { pastRow(past) }
                .buttonStyle(L03L03MapPressStyle())
            }
        }
    }

    /// `ui.seg(['推荐线路', '最近记录'])`: a 3 pt-inset capsule track with a sliding thumb.
    private var segmentControl: some View {
        let layout = largeText
            ? AnyLayout(VStackLayout(spacing: L03Measure.tight))
            : AnyLayout(HStackLayout(spacing: 0))
        return layout {
            segmentButton(0, L03Text.recommended.text(lang))
            segmentButton(1, L03Text.recentTitle.text(lang))
        }
        .padding(3)
        .background(CheinColor.surface.opacity(0.6), in: largeText ? AnyShape(CheinRadius.continuous(CheinRadius.m)) : AnyShape(Capsule()))
        // R4 reference: the track sits 16 pt inside the dock, the selected thumb is the lighter fill.
        .padding(.horizontal, largeText ? 0 : CheinSpace.side)
        .animation(reduceMotion ? nil : .timingCurve(0.3, 1.35, 0.5, 1, duration: 0.34), value: segment)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }

    private func segmentButton(_ index: Int, _ title: String) -> some View {
        Button {
            segment = index
            segmentTaps += 1
        } label: {
            Text(title)
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(segment == index ? CheinColor.textPrimary : CheinColor.textSecondary)
                .multilineTextAlignment(.center)
                .lineLimit(largeText ? nil : 1)
                .minimumScaleFactor(largeText ? 1 : 0.8)
                .l03Fit()
                .frame(maxWidth: .infinity, minHeight: 28)
                .background {
                    if segment == index {
                        Capsule().fill(CheinColor.secondaryFill)
                            .matchedGeometryEffect(id: "mapseg", in: mapTabs)
                    }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(L03L03MapPressStyle())
        // The thumb stays 28 pt; the target is 44 pt.
        .frame(minHeight: CheinHit.minimum)
        .contentShape(Rectangle())
        .accessibilityAddTraits(segment == index ? .isSelected : [])
    }

    private func routeRow(_ route: L03Official) -> some View {
        HStack(alignment: .center, spacing: CheinSpace.cardGap) {
            if !largeText {
                // Prototype: the route's own cover, 56 × 42, radius 8, aspect-fill.
                L03Picture(route.cover)
                    .frame(width: CheinSpace.fieldHeight - 2, height: CheinSpace.side + CheinSpace.titleToContent + 2)
                    .clipShape(CheinRadius.continuous(CheinRadius.xs))
            }
            VStack(alignment: .leading, spacing: L03Measure.tight / 2) {
                Text(route.name.text(lang))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l03Fit()
                Text(L03Wire.routeLine(route, lang: lang, zhUnit: "km"))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l03Fit()
            }
            if !largeText {
                Spacer(minLength: L03Measure.tight)
                Image(systemName: "chevron.right").foregroundStyle(CheinColor.textTertiary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(minHeight: CheinHit.minimum)
        .contentShape(Rectangle())
    }

    private func liveFailedRow(_ text: String) -> some View {
        VStack(alignment: .leading, spacing: L03Measure.tight) {
            liveEmptyRow(text)
            CheinButton(L03Text.retry.text(lang), kind: .secondary) { Task { await loadLive() } }
        }
    }

    private func liveEmptyRow(_ text: String) -> some View {
        Text(text)
            .font(.chein(.footnote))
            .foregroundStyle(CheinColor.textSecondary)
            .l03Fit()
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
    }

    private func pastTitle(_ past: L03Past) -> String {
        if past.id == "s2" && !isLive {
            return CheinCopy(zh: "苏州河胶片计划", en: "Suzhou Creek Film Project").text(lang)
        }
        return past.title.text(lang)
    }

    private func pastRow(_ past: L03Past) -> some View {
        HStack(alignment: .center, spacing: CheinSpace.cardGap) {
            if !largeText {
                L03HexBadge(symbol: "point.topleft.down.to.point.bottomright.curvepath")
            }
            VStack(alignment: .leading, spacing: L03Measure.tight / 2) {
                Text(pastTitle(past))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l03Fit()
                Text("\(past.when.text(lang)) · \(past.km) km")
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l03Fit()
            }
            if !largeText {
                Spacer(minLength: L03Measure.tight)
                Image(systemName: "chevron.right").foregroundStyle(CheinColor.textTertiary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(minHeight: CheinSpace.rowHeight)
        .contentShape(Rectangle())
    }

    @ViewBuilder private func sheetBody(_ item: MapSheet) -> some View {
        switch item {
        case .pin(let id):
            if isLive {
                if let place = livePlace(id) { L03RoamPinSheet(poi: livePOI(place), point: livePoint(place)) { popTop() } }
            } else {
                L03RoamPinSheet(poi: L03Data.poi(id)) { popTop() }
            }
        case .place(let id):
            placeSheet(L03Data.poi(id))
        case .list:
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    if isLive {
                        livePlaceList
                    } else {
                        L03MapList(
                            pois: L03Data.livePOIs.map(L03Data.poi),
                            status: { _ in L03Text.notArrived.text(lang) },
                            done: [],
                            runners: L03Data.runners,
                            lit: []
                        ) { poi in
                            cover = .place(poi.id)
                        }
                    }
                }
                .padding(CheinSpace.side)
            }
            .l03SheetBar(L03Text.mapContent.text(lang)) { popTop() }
        case .layers:
            layersSheet
        }
    }

    /// Live 地图内容: the roam places around the area (old roam map place layer); a row opens 据点详情. Arriving at a
    /// place happens on the walk.
    @ViewBuilder private var livePlaceList: some View {
        Text(L03Text.pins.text(lang))
            .font(.chein(.footnote, weight: .semibold))
            .foregroundStyle(CheinColor.textSecondary)
            .l03Fit()
        switch livePlaces {
        case nil, .loading?:
            ProgressView()
                .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
                .accessibilityLabel(L03Text.loading.text(lang))
                .task { await loadPlaces() }
        case .empty?:
            liveEmptyRow(L03RoamMapLive.noPlaces.text(lang))
        case .failed?:
            VStack(alignment: .leading, spacing: L03Measure.tight) {
                liveEmptyRow(L03RoamMapLive.placesFail.text(lang))
                CheinButton(L03Text.retry.text(lang), kind: .secondary) {
                    livePlaces = .loading
                }
            }
        case .loaded(let rows)?:
            ForEach(rows) { place in
                Button {
                    popTop()
                    chrome.go(CheinLink.to("poi-detail"), params: ["id": place.id])
                } label: { livePlaceRow(place).contentShape(Rectangle()) }
                .buttonStyle(L03PressStyle())
            }
        }
    }

    private func loadPlaces() async {
        guard let data = L03Wire.data else { return }
        let result: CheinLoad<[L03LivePlace]> = await data.nearbyPlaces(radiusMeters: 3_000)
        // Another page came over the map meanwhile: the read starts again when the map is back.
        if Task.isCancelled { return }
        if case .loading = result { return }
        livePlaces = result
        if liveArea == nil { liveArea = data.areaLabel }
    }

    private func livePlaceRow(_ place: L03LivePlace) -> some View {
        let kind: CheinCopy = place.isShop ? L03RoamMapLive.shop : L03Text.pins
        let status: CheinCopy = place.pendingRedeem ? L03RoamMapLive.redeem : (place.found ? L03RoamMapLive.found : L03Text.notArrived)
        var line: String = kind.text(lang) + " · " + status.text(lang)
        if !place.address.isEmpty { line += " · " + place.address }
        return HStack(alignment: .center, spacing: CheinSpace.cardGap) {
            Circle()
                .fill(place.isShop ? CheinColor.accent : CheinColor.success)
                .frame(width: CheinRadius.s, height: CheinRadius.s)
            VStack(alignment: .leading, spacing: L03Measure.tight / 2) {
                Text(place.name)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l03Fit()
                Text(line)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l03Fit()
            }
            Spacer(minLength: L03Measure.tight)
            if place.found {
                Image(systemName: "checkmark")
                    .foregroundStyle(CheinColor.success)
                    .accessibilityHidden(true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(minHeight: CheinSpace.rowHeight)
        .accessibilityElement(children: .combine)
    }

    private func placeSheet(_ poi: L03POI) -> some View {
        let meters = L03Data.meters(progress: 0, along: poi.along)
        return VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            HStack(alignment: .center, spacing: CheinSpace.cardGap) {
                Text(poi.kind.text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(L03Paint.color(poi.tone))
                    .l03Fit()
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.secondaryFill, in: Capsule())
                Text(CheinCopy(zh: "距你约", en: "About").text(lang) + " " + "\(meters)" + L03Text.metersUnit.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l03Fit()
            }
            CheinButton(L03Text.notYet.text(lang), kind: .secondary) {
                chrome.say(L03Text.within, lang)
            }
            HStack(alignment: .top, spacing: CheinSpace.cardGap) {
                CheinButton(L03Text.spot.text(lang), kind: .secondary) {
                    sheet = nil
                    cover = nil
                    chrome.go(CheinLink.to("poi-detail"), params: ["id": poi.id])
                }
                // std-poi-detail-1223: shown with the app's live code source and a real node id (or in previews).
                if L03PlaceDetailPartsWire.codeEntry(poi.id) {
                    CheinButton(L03Text.code.text(lang), kind: .secondary) {
                        sheet = nil
                        cover = nil
                        chrome.go(CheinLink.to("citynode-code"), params: ["poiId": poi.id])
                    }
                }
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .l03SheetBody(poi.name.text(lang)) { popTop() }
    }

    private var layersSheet: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            // The real map draws 迷雾 (the walk map's own switch) and 据点; 街区名 and 路线 are not layers of it.
            if realMap {
                layer(L03Text.fog.text(lang), on: liveFog) { liveFog.toggle(); toast(L03Text.fog.text(lang), liveFog) }
            } else {
                layer(L03Text.fog.text(lang), on: fog) { fog.toggle(); toast(L03Text.fog.text(lang), fog) }
            }
            if !isLive || realMap {
                layer(L03Text.pins.text(lang), on: pinsOn) { pinsOn.toggle(); toast(L03Text.pins.text(lang), pinsOn) }
            }
            if !realMap {
                layer(L03Text.names.text(lang), on: labels) { labels.toggle(); toast(L03Text.names.text(lang), labels) }
            }
            if !isLive {
                layer(L03Text.route.text(lang), on: routeOn) { routeOn.toggle(); toast(L03Text.route.text(lang), routeOn) }
            }
            Text(L03Text.fogFoot.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .l03Fit()
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .l03SheetBody(L03Text.layers.text(lang)) { popTop() }
    }

    private func layer(_ title: String, on: Bool, action: @escaping () -> Void) -> some View {
        Toggle(isOn: Binding(get: { on }, set: { _ in action() })) {
            Text(title)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .l03Fit()
        }
        .toggleStyle(CheinToggleStyle())
        .frame(minHeight: CheinSpace.rowHeight)
    }

    private var stack: [MapSheet] {
        var items: [MapSheet] = []
        if let sheet { items.append(sheet) }
        if let cover { items.append(cover) }
        return items
    }

    private func present(_ item: MapSheet) {
        cover = nil
        sheet = item
    }

    private func popTop() {
        if cover != nil { cover = nil }
        else { sheet = nil }
    }

    private func toast(_ name: String, _ on: Bool) {
        let verb = (on ? L03Text.show : L03Text.hide).text(lang)
        chrome.say(lang == .en ? "\(verb) \(name)" : verb + name)
    }

    private func locate() {
        recenter += 1
        dimDot = true
        chrome.say(L03Text.backHere, lang)
        Task {
            try? await Task.sleep(for: .milliseconds(220))
            dimDot = false
        }
    }
}

enum L03RoamMapLive {
    /// More rows than this scroll inside the dock card; the height shows that there are more below.
    static let dockRows = 3
    static let dockHeight: CGFloat = 176
    static let noPast = CheinCopy(zh: "还没有漫游记录", en: "No roams yet")
    static let pastFail = CheinCopy(zh: "漫游记录加载失败", en: "Couldn't load your roams")
    static let here = CheinCopy(zh: "当前位置", en: "Current area")
    static let noPlaces = CheinCopy(zh: "附近还没有据点", en: "No spots nearby yet")
    static let placesFail = CheinCopy(zh: "据点加载失败，请检查网络或定位", en: "Couldn't load spots. Check your network or location")
    static let shop = CheinCopy(zh: "商户", en: "Shop")
    static let found = CheinCopy(zh: "已发现", en: "Found")
    static let redeem = CheinCopy(zh: "待兑换", en: "Ready to redeem")
}
