import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute

struct OfficialRoutesPage: View {
    var state: String
    var isRoot: Bool
    @EnvironmentObject private var chrome: L03Chrome
    @Environment(\.cheinLang) private var lang
    @State private var mode: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Live city routes (nil = sample data: previews, CheinHost, tests).
    @State private var liveRoutes: [L03Official]?
    /// Live platform city topics (they open the topic page). Kept apart from the routes: both count their own ids, so a
    /// route and a topic can carry the same number.
    @State private var liveTopics: [L03Official] = []
    /// Live: the server lists a 圣诞寻树 topic (`L03OfficialHunt`). Samples always draw the stamp, as the HTML does.
    @State private var liveHunt = false
    @State private var liveSeq = 0
    @Environment(\.dynamicTypeSize) private var typeSize

    /// F10: live starts on the skeleton so the sample catalog never flashes before the first read.
    private var shown: String { mode ?? (L03Wire.data != nil && liveRoutes == nil ? "loading" : state) }
    private var routes: [L03Official] { liveRoutes ?? L03Data.officials }

    var body: some View {
        Group {
            if shown == "loading" {
                L03Skeleton(rows: 3, kind: .routeCards)
            } else if shown == "error" {
                L03StatePage {
                    L03StateBox(symbol: "exclamationmark.triangle", title: L03Text.routeFail.text(lang), detail: L03Text.network.text(lang), actionTitle: L03Text.retry.text(lang), icon: false, pill: true) {
                        mode = "loading"
                        Task {
                            if L03Wire.data != nil {
                                await loadLive()
                            } else {
                                try? await Task.sleep(for: .milliseconds(700))
                                mode = "normal"
                            }
                        }
                    }
                }
            } else if shown == "empty" {
                // roam.js 395 `xcxArt`: the empty drawing and one line; a pull reads the list again.
                L03StatePage { CheinEmptyArt(L03Text.noRoutes.text(lang)) }
            } else {
                list
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(L03Ambient())
        .navigationTitle(L03Text.routes.text(lang))
        .l03LargeNav()
        .l03Back(isRoot: isRoot)
        .task {
            // Loaded once per visit (MP onLoad): popping back from a route keeps the list.
            guard L03Wire.data != nil, liveRoutes == nil else { return }
            await loadLive()
        }
        .refreshable {
            if L03Wire.data != nil { await loadLive(refreshing: true) }
        }
    }

    private func loadLive(refreshing: Bool = false) async {
        guard let data = L03Wire.data else { return }
        liveSeq += 1
        let seq = liveSeq
        if !refreshing { mode = "loading" }
        let result: CheinLoad<[L03LiveRoute]> = await data.officialRoutes()
        guard seq == liveSeq else { return }
        switch result {
        case .loading:
            // A pull that was cut off keeps the list: with routes on screen nothing would read them again.
            if liveRoutes == nil { mode = L03CutRead.mode(left: Task.isCancelled) }
        case .loaded(let rows):
            let plan = L03OfficialHunt.plan(rows)
            liveHunt = plan.showsHunt
            liveTopics = plan.topics.map { L03Wire.official($0) }
            liveRoutes = plan.routes.map { L03Wire.official($0) }
            mode = plan.isEmpty ? "empty" : "normal"
        case .empty:
            liveHunt = false
            liveTopics = []
            liveRoutes = []
            mode = "empty"
        case .failed:
            // Native behaviour 7: a failed pull keeps the routes on screen and says so once.
            if refreshing && liveRoutes != nil && (mode == "normal" || mode == "empty") {
                chrome.say(CheinCopy(zh: "刷新失败，请重试", en: "Couldn't refresh. Try again"), lang)
            } else {
                mode = "error"
            }
        }
    }

    /// The 圣诞寻树 stamp: always in the samples; live only while the server lists a hunt topic.
    private var showsHunt: Bool { liveRoutes == nil || liveHunt }

    /// Platform city topics (open `topic-detail`) and city routes (open `official-route`).
    private var topics: [L03Official] {
        liveRoutes == nil ? L03OfficialFixture.topics : liveTopics
    }

    /// R4 rebuild: perforated stamp carousel (圣诞寻树 + the first three topics), 城市线路 seal list, 更多主题 list.
    private var list: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if showsHunt || !topics.isEmpty { stamps }
                if !routes.isEmpty {
                    L03R4Header(text: L03OfficialFixture.cityRoutes.text(lang))
                    L03R4Group {
                        ForEach(Array(routes.enumerated()), id: \.element.id) { index, route in
                            Button { open(route) } label: {
                                L03R4Row(
                                    lead: .seal(L03OfficialFixture.glyph(route), .todo),
                                    title: route.name.text(lang),
                                    subtitle: L03Wire.routeLine(route, lang: lang),
                                    tall: true,
                                    divider: index > 0
                                )
                            }
                            .buttonStyle(L03R4RowStyle())
                            .accessibilityLabel(viewLabel(route))
                        }
                    }
                }
                let more = Array(topics.dropFirst(3))
                if !more.isEmpty {
                    L03R4Header(text: L03OfficialFixture.moreTopics.text(lang))
                    L03R4Group {
                        ForEach(Array(more.enumerated()), id: \.element.id) { index, route in
                            Button { openTopic(route) } label: {
                                L03R4Row(
                                    lead: .image(route.cover),
                                    title: route.name.text(lang),
                                    subtitle: L03OfficialFixture.topicLine(route.city.text(lang), lang),
                                    tall: true,
                                    divider: index > 0
                                )
                            }
                            .buttonStyle(L03R4RowStyle())
                            .accessibilityLabel(route.name.text(lang))
                        }
                    }
                }
            }
            .padding(.bottom, CheinSpace.sectionTop + CheinSpace.side)
        }
    }

    /// `.r4-stamps`: 150 × 188 perforated stamps, tilted ±1°, title 17 semibold and a grey line under each.
    private var stamps: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 14) {
                if showsHunt {
                    Button { chrome.go(CheinLink.to("journey-xmas")) } label: {
                        stamp(picture: "fe-night.jpg", title: L03Text.xmas.text(lang), line: (L03Wire.data == nil ? L03OfficialFixture.xmasLine : L03OfficialFixture.xmasLiveLine).text(lang), tilt: -1)
                    }
                    .buttonStyle(L03OfficialPressStyle())
                    .accessibilityLabel(L03Text.xmas.text(lang))
                }
                ForEach(Array(topics.prefix(3).enumerated()), id: \.element.id) { index, route in
                    Button { openTopic(route) } label: {
                        stamp(picture: route.cover, title: route.name.text(lang), line: route.city.text(lang), tilt: index % 2 == 0 ? 1 : -1)
                    }
                    .buttonStyle(L03OfficialPressStyle())
                    .accessibilityLabel(route.name.text(lang))
                }
            }
            .scrollTargetLayout()
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, L03Measure.tight)
            .padding(.bottom, 6)
        }
        .scrollTargetBehavior(.viewAligned)
    }

    private func stamp(picture: String, title: String, line: String, tilt: Double) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            CheinStamp(width: 150, height: 188) {
                L03Picture(picture, title: title)
            }
            .rotationEffect(.degrees(tilt))
            Text(title)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                .padding(.top, 10)
            Text(line)
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
        }
        // The picture keeps its size; a word like "Christmas" needs more room than 150 pt at the accessibility sizes.
        .frame(width: typeSize.isAccessibilitySize ? 264 : 150, alignment: .leading)
        .contentShape(Rectangle())
    }

    private func open(_ route: L03Official) {
        chrome.routeID = route.id
        chrome.go(CheinLink.to("official-route"), params: ["id": route.id])
    }

    private func openTopic(_ route: L03Official) {
        chrome.go(CheinLink.to("topic-detail"), params: ["id": route.id])
    }

    private func viewLabel(_ route: L03Official) -> String {
        let lead = lang == .en ? "View route " : "查看线路 "
        return lead + route.name.text(lang)
    }
}

private enum RouteSheet: Identifiable {
    case pin(String), share
    var id: String {
        switch self {
        case .pin(let id): "pin-\(id)"
        case .share: "share"
        }
    }
}

struct OfficialRoutePage: View {
    var state: String
    var isRoot: Bool
    /// Prototype `params.id` (falls back to the lane's last picked route, then r1).
    var routeParam: String? = nil
    @EnvironmentObject private var chrome: L03Chrome
    @Environment(\.cheinLang) private var lang
    @State private var mode: String?
    @State private var sheet: RouteSheet?
    @State private var cover: RouteSheet?
    @State private var route = L03Data.officials[0]
    /// Live stops by row index (for real map navigation); empty with sample data.
    @State private var liveStops: [Int: L03LiveStop] = [:]
    @State private var isLive = false
    @State private var liveSeq = 0
    /// Live: the route has two located stops or more, so the walk can draw its line (`L03WalkRoute.drawsLine`).
    @State private var liveLine = false
    /// The live route as the walk draws it: its located stops and the line through them.
    @State private var liveWalk: L03WalkRoute?

    /// F10: live starts on the skeleton so the fixture route never shows for a frame before the read.
    private var shown: String { mode ?? (L03Wire.data != nil && !isLive ? "loading" : state) }
    private var isDetail: Bool { shown == "normal" || shown == "no-nodes" }
    private var nodes: [L03Node] { shown == "no-nodes" ? [] : route.nodes }
    /// Prototype official-route@loading / @error keep the route's name and 城市 · 公里 · 小时 line above the
    /// skeleton or retry box. Live pages show them only once the route itself is known (never the fixture's).
    private var keepsHead: Bool {
        (shown == "loading" || shown == "error") && (L03Wire.data == nil || isLive)
    }
    private var pageTitle: String {
        switch shown {
        case "loading", "error": keepsHead ? route.name.text(lang) : L03Text.routeDetail.text(lang)
        case "notfound": L03Text.routeDetail.text(lang)
        default: route.name.text(lang)
        }
    }
    private var headLine: String {
        let km = route.km.rounded() == route.km ? String(format: "%.0f", route.km) : String(format: "%.1f", route.km)
        let hours = route.mins / 60, minutes = route.mins % 60
        if lang == .en {
            let dur = [hours > 0 ? "\(hours) h" : nil, minutes > 0 ? "\(minutes) min" : nil].compactMap { $0 }.joined(separator: " ")
            return "\(route.city.text(lang)) · \(km) km · \(dur)"
        }
        let dur = [hours > 0 ? "\(hours) 小时" : nil, minutes > 0 ? "\(minutes) 分" : nil].compactMap { $0 }.joined(separator: " ")
        return "\(route.city.text(lang)) · \(km) 公里 · \(dur)"
    }
    @ViewBuilder private var head: some View {
        if keepsHead {
            Text(headLine)
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinSpace.side)
        }
    }

    var body: some View {
        Group {
            if shown == "loading" {
                VStack(spacing: 0) {
                    head
                    L03Skeleton(rows: 2, kind: .routeCards)
                }
            } else if shown == "error" {
                L03StatePage {
                    VStack(spacing: 0) {
                        head
                        L03StateBox(symbol: "exclamationmark.triangle", title: L03Text.routeFail.text(lang), detail: L03Text.network.text(lang), actionTitle: L03Text.retry.text(lang), icon: false, pill: true) {
                            mode = "loading"
                            Task {
                                if L03Wire.data != nil {
                                    await loadLive()
                                } else {
                                    try? await Task.sleep(for: .milliseconds(700))
                                    mode = "normal"
                                }
                            }
                        }
                    }
                }
            } else if shown == "notfound" {
                // roam.js 418 `xcxArt` with the R4 page's way on: 看看其他线路.
                L03StatePage {
                    CheinEmptyArt(L03Text.gone.text(lang), actionTitle: L03OfficialFixture.otherRoutes.text(lang)) { others() }
                }
            } else {
                detail
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(L03Ambient())
        // R4 `nav.title: ''`: the route name is the page's own headline (kicker + 32 pt title).
        .navigationTitle(isDetail ? "" : pageTitle)
        .l03TitleMode(large: !isDetail)
        .l03Back(isRoot: isRoot)
        .toolbar {
            // R4: the share button sits top-right (nav `right: share`).
            // F10: the share sheet has no real target for a live route (needs a route share link); live hides it.
            // Pictures 27: no share while the route is still loading or failed (the kept head is only its name).
            // A share must carry the route: without a route link only the preview shares (its prototype sheet), and
            // Release draws no 分享.
            if isDetail && L03Wire.data == nil && CheinData.samplesAllowed {
                ToolbarItem(placement: .l03Trail) {
                    Button { present(.share) } label: {
                        Image(systemName: "square.and.arrow.up")
                            .foregroundStyle(CheinColor.textPrimary)
                    }
                    .accessibilityLabel(L03Text.share.text(lang))
                }
            }
        }
        .overlay {
            L03SheetStack(items: routeStack, tall: { _ in false }, onPop: popTop) { item in
                sheetBody(item)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if isDetail { alongButton }
        }
        .onAppear {
            guard L03Wire.data == nil else { return }
            if let id = routeParam ?? chrome.routeID {
                route = L03Data.official(id)
            }
        }
        .task {
            guard L03Wire.data != nil, !isLive else { return }
            await loadLive()
        }
    }

    private func loadLive() async {
        guard let data = L03Wire.data else { return }
        guard let id = routeParam ?? chrome.routeID, !id.isEmpty else {
            mode = "notfound"
            return
        }
        liveSeq += 1
        let seq = liveSeq
        mode = "loading"
        let result: CheinLoad<L03LiveRouteDetail> = await data.officialRoute(id: id)
        // Back on the page before the cut-off read ended: only the newer read may answer.
        guard seq == liveSeq else { return }
        switch result {
        case .loading:
            mode = L03CutRead.mode(left: Task.isCancelled)
        case .loaded(let detail):
            route = L03Wire.official(detail)
            var stops: [Int: L03LiveStop] = [:]
            for (index, stop) in detail.stops.enumerated() { stops[index] = stop }
            liveStops = stops
            let walk = L03WalkRoute(detail: detail)
            liveWalk = walk
            liveLine = walk.drawsLine
            isLive = true
            mode = detail.stops.isEmpty ? "no-nodes" : "normal"
        case .empty:
            mode = "notfound"
        case .failed:
            mode = "error"
        }
    }

    /// 看看其他线路: back to the list this page came from; opened by a link, the list itself.
    private func others() {
        if isRoot { chrome.go(CheinLink.to("official-routes")) } else { chrome.pop() }
    }

    private var alongButton: some View {
        L03R4Dock {
            // The HTML's 沿这条线路漫游 whenever the walk can draw this route (its line from the stops' coordinates); a live
            // route without two located stops has no line, so the button only promises the walk (开始漫游).
            CheinButton(L03OfficialAlong.title(isLive: L03Wire.data != nil, drawsLine: liveLine).text(lang)) {
                chrome.routeID = route.id
                chrome.go(CheinLink.to("roam-start"), params: ["id": route.id])
            }
        }
    }

    /// R4 rebuild: kicker + title, small map, 距离 / 时长 / 站点 stats, 站点 seal list (tap → maps), dock.
    private var detail: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 4) {
                    L03R4Kick(text: L03OfficialFixture.kickerLine(route.city.text(lang), lang))
                    // `.r4-moment`: the 32 pt serif at 900, as roam-record's title (`CheinPlayMoment`), pictures 27.
                    Text(route.name.text(lang))
                        .font(.cheinSerif(32, relativeTo: .largeTitle))
                        .tracking(CheinPaperMetric.serifTracking)
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, 6)
                // `.r4-map.sm`: 180 high, 20 corner; route drawn but not walked.
                // Live: the street map with this route's own stops; without two located ones the drawing stays plain (the
                // sample lit districts and the sample line are not this route's).
                routeMap
                    .frame(height: 180)
                    .clipShape(CheinRadius.continuous(CheinRadius.card))
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, 18)
                L03R4Stats(items: stats)
                    .padding(.top, 22)
                if nodes.isEmpty {
                    L03R4Header(text: L03OfficialFixture.stops.text(lang))
                    L03StateBox(symbol: "mappin", title: L03OfficialFixture.noStops.text(lang))
                } else {
                    L03R4Header(text: L03OfficialFixture.stops.text(lang))
                    L03R4Group {
                        ForEach(Array(nodes.enumerated()), id: \.element.id) { index, stop in
                            nodeRow(stop, divider: index > 0)
                        }
                    }
                }
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
    }

    @ViewBuilder private var routeMap: some View {
        if isLive, let liveWalk, liveWalk.drawsLine {
            L03RouteStopsMap(route: liveWalk)
        } else {
            L03Map(
                lit: isLive ? [] : L03Data.litLive,
                // The drawing's street names are Shanghai's; a live route can be in any city.
                showLabels: !isLive,
                showRoute: !isLive,
                routeProgress: 0,
                pins: isLive ? [] : ["p1", "p2", "p3"].map(L03Data.poi),
                viewport: L03Viewport(
                    x: L03Data.routeViewport.x,
                    y: L03Data.routeViewport.y,
                    w: L03Data.routeViewport.w,
                    h: L03Data.routeViewport.h
                ),
                onPin: { present(.pin($0.id)) }
            )
        }
    }

    private var stats: [L03R4Stat] {
        let km = route.km.rounded() == route.km ? String(format: "%.0f", route.km) : String(format: "%.1f", route.km)
        var items: [L03R4Stat] = []
        if route.km > 0 { items.append(L03R4Stat(value: km, unit: "km", label: L03OfficialFixture.distance.text(lang))) }
        if route.mins > 0 {
            items.append(L03R4Stat(value: "\(route.mins / 60):" + String(format: "%02d", route.mins % 60), label: L03OfficialFixture.duration.text(lang)))
        }
        // `nodes.length || '—'`: the column stays, so the figures keep their thirds.
        items.append(L03R4Stat(value: nodes.isEmpty ? "—" : "\(nodes.count)", label: L03OfficialFixture.stops.text(lang)))
        return items
    }

    private func nodeRow(_ stop: L03Node, divider: Bool) -> some View {
        let row = L03R4Row(
            lead: .seal(String(stop.name.zh.prefix(1)), .todo),
            title: stop.name.text(lang),
            subtitle: stop.address.text(lang).isEmpty ? nil : stop.address.text(lang),
            value: stop.stay > 0 ? L03Data.stay(stop.stay, lang) : nil,
            chevron: stop.located,
            divider: divider
        )
        return Group {
            if stop.located {
                Button {
                    maps(stop, live: liveStops[stop.id])
                } label: { row }
                .buttonStyle(L03R4RowStyle())
                .accessibilityLabel(stopLabel(stop))
                .cheinMenuSource()
            } else {
                row.accessibilityElement(children: .combine)
                    .accessibilityLabel(stopLabel(stop))
            }
        }
    }

    private func stopLabel(_ stop: L03Node) -> String {
        if lang == .en {
            let base = "Stop \(stop.id + 1), \(stop.name.text(lang))"
            return stop.located ? base + ". Tap to view location" : base
        }
        let base = "第\(stop.id + 1)站 \(stop.name.text(lang))"
        return stop.located ? base + "，点击查看位置" : base
    }

    private var routeStack: [RouteSheet] {
        var items: [RouteSheet] = []
        if let sheet { items.append(sheet) }
        if let cover { items.append(cover) }
        return items
    }

    private func popTop() {
        if cover != nil { cover = nil }
        else { sheet = nil }
    }

    private func present(_ item: RouteSheet) {
        if sheet == nil { sheet = item }
        else { cover = item }
    }

    @ViewBuilder private func sheetBody(_ item: RouteSheet) -> some View {
        switch item {
        case .share:
            L03ShareSheet { popTop() }
        case .pin(let id):
            L03RoamPinSheet(poi: L03Data.poi(id)) { popTop() }
        }
    }

    /// 导航 (row tap): the kit's map-app rows through `L03Chrome.maps`, as poi-detail does. A live stop with a point
    /// opens that point in every app (#1062); otherwise the apps search the stop's address (or its name).
    private func maps(_ stop: L03Node, live: L03LiveStop? = nil) {
        let name: String = live?.name ?? stop.name.text(lang)
        chrome.maps(for: name, address: stop.address.text(lang), point: L03RouteStopPoint.of(live), lang: lang)
    }
}

/// The map point of a live route stop, unchanged from the route read (GCJ-02); nil without a usable one.
enum L03RouteStopPoint {
    static func of(_ stop: L03LiveStop?) -> CheinMapPoint? {
        CheinMapPoint(latitude: stop?.latitude, longitude: stop?.longitude)
    }
}

/// The words of official-route's dock button.
enum L03OfficialAlong {
    static func title(isLive: Bool, drawsLine: Bool) -> CheinCopy {
        !isLive || drawsLine ? L03Text.along : L03Text.start
    }
}

/// official-routes copy and catalog fixtures (`ROUTES` in zzzz-r4-1219f.js); fixtures show only without live data.
enum L03OfficialFixture {
    static let cityRoutes = CheinCopy(zh: "城市线路", en: "City routes")
    static let moreTopics = CheinCopy(zh: "更多主题", en: "More themes")
    static let topicWord = CheinCopy(zh: "主题", en: "Theme")
    /// 上海 · 主题; a topic without a city is only 主题.
    static func topicLine(_ city: String, _ lang: CheinLang) -> String {
        city.isEmpty ? topicWord.text(lang) : city + " · " + topicWord.text(lang)
    }
    static let xmasLine = CheinCopy(zh: "10 座城 · 88 棵树", en: "10 cities · 88 trees")
    /// F10: live has no city/tree counts for the xmas hunt, so the stamp names the event instead.
    static let xmasLiveLine = CheinCopy(zh: "节日活动", en: "Holiday event")
    static let stops = CheinCopy(zh: "站点", en: "Stops")
    static let otherRoutes = CheinCopy(zh: "看看其他线路", en: "See other routes")
    static let noStops = CheinCopy(zh: "这条线路还没有站点", en: "This route has no stops yet")
    static let kicker = CheinCopy(zh: "官方线路", en: "Official route")
    static func kickerLine(_ city: String, _ lang: CheinLang) -> String {
        city.isEmpty ? kicker.text(lang) : kicker.text(lang) + " · " + city
    }
    static let distance = CheinCopy(zh: "距离", en: "Distance")
    static let duration = CheinCopy(zh: "时长", en: "Duration")
    static let navigateTo = CheinCopy(zh: "导航到", en: "Directions to ")

    #if DEBUG
    static let topics: [L03Official] = [
        L03Official(id: "winter", name: CheinCopy(zh: "末日寒冬", en: "Doomsday Winter"), city: CheinCopy(zh: "上海", en: "Shanghai"), km: 0, mins: 0, nodes: [], cover: "heat-escape.jpg"),
        L03Official(id: "grad", name: CheinCopy(zh: "毕业清仓", en: "Graduation Clear-out"), city: CheinCopy(zh: "厦门", en: "Xiamen"), km: 0, mins: 0, nodes: [], cover: "midlife-day.jpg"),
        L03Official(id: "band", name: CheinCopy(zh: "乐队重聚", en: "Band Reunion"), city: CheinCopy(zh: "西安", en: "Xi'an"), km: 0, mins: 0, nodes: [], cover: "city-camera.jpg"),
        L03Official(id: "cat", name: CheinCopy(zh: "一猫三主", en: "One Cat, Three Owners"), city: CheinCopy(zh: "上海", en: "Shanghai"), km: 0, mins: 0, nodes: [], cover: "flavor-tour.jpg"),
        L03Official(id: "mask", name: CheinCopy(zh: "冒牌货", en: "The Impostor"), city: CheinCopy(zh: "上海", en: "Shanghai"), km: 0, mins: 0, nodes: [], cover: "treasure-hunter.jpg")
    ]
    #else
    static let topics: [L03Official] = []
    #endif

    /// The seal carved for a route or stop: its first character.
    static func glyph(_ route: L03Official) -> String {
        String(route.name.zh.prefix(1))
    }
}

/// Prototype `.§orl:active` / `.§node.loc:active`: scale .97 on the spring press curve.
fileprivate struct L03OfficialPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}
