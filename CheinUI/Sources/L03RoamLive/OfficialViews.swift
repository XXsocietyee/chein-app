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
    /// Live routes (nil = sample data: previews, CheinHost, tests).
    @State private var liveRoutes: [L03Official]?
    /// Live ids that are platform city topics (they open the topic page).
    @State private var liveTopics: Set<String> = []
    @State private var liveSeq = 0

    private var shown: String { mode ?? state }
    private var routes: [L03Official] { liveRoutes ?? L03Data.officials }

    var body: some View {
        Group {
            if shown == "loading" {
                L03Skeleton(rows: 3)
            } else if shown == "error" {
                L03StateBox(symbol: "exclamationmark.triangle", title: L03Text.routeFail.text(lang), actionTitle: L03Text.retry.text(lang)) {
                    mode = "loading"
                    Task {
                        if L03Live.data != nil {
                            await loadLive()
                        } else {
                            try? await Task.sleep(for: .milliseconds(700))
                            mode = "normal"
                        }
                    }
                }
            } else if shown == "empty" {
                L03StateBox(symbol: "tray", title: L03Text.noRoutes.text(lang))
            } else {
                list
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(L03Ambient())
        .navigationTitle(L03Text.routes.text(lang))
        .l03LargeNav()
        .l03Back(isRoot: isRoot)
        .l03EdgeBack(enabled: !isRoot)
        .task {
            // Loaded once per visit (MP onLoad): popping back from a route keeps the list.
            guard L03Live.data != nil, liveRoutes == nil else { return }
            await loadLive()
        }
        .refreshable {
            if L03Live.data != nil { await loadLive(refreshing: true) }
        }
    }

    private func loadLive(refreshing: Bool = false) async {
        guard let data = L03Live.data else { return }
        liveSeq += 1
        let seq = liveSeq
        if !refreshing { mode = "loading" }
        let result: CheinLoad<[L03LiveRoute]> = await data.officialRoutes()
        guard seq == liveSeq else { return }
        switch result {
        case .loading:
            mode = "loading"
        case .loaded(let rows):
            liveTopics = Set(rows.filter { $0.isTopic }.map { $0.id })
            liveRoutes = rows.map { L03Live.official($0) }
            mode = rows.isEmpty ? "empty" : "normal"
        case .empty:
            liveTopics = []
            liveRoutes = []
            mode = "empty"
        case .failed:
            mode = "error"
        }
    }

    private var list: some View {
        ScrollView {
            VStack(spacing: CheinRadius.s) {
                Button { chrome.go(CheinLink.to("journey-xmas")) } label: {
                    card(picture: "fe-night.jpg", snowing: true, festive: true, title: L03Text.xmas.text(lang), line: L03Text.xmasSub.text(lang))
                }
                .buttonStyle(L03OfficialPressStyle())
                .l03Settle()
                .accessibilityLabel(L03Text.xmas.text(lang))
                ForEach(Array(routes.enumerated()), id: \.element.id) { index, route in
                    Button {
                        if liveTopics.contains(route.id) {
                            chrome.go(CheinLink.to("topic-detail"), params: ["id": route.id])
                        } else {
                            chrome.routeID = route.id
                            chrome.go(CheinLink.to("official-route"), params: ["id": route.id])
                        }
                    } label: {
                        // Prototype: the first route card is text-only; later cards lead with their own cover.
                        // Live routes always lead with their cover when they have one.
                        card(
                            picture: (index > 0 || liveRoutes != nil) ? route.cover : nil,
                            snowing: false,
                            title: route.name.text(lang),
                            line: L03Live.routeLine(route, lang: lang)
                        )
                    }
                    .buttonStyle(L03OfficialPressStyle())
                    .l03Settle(stagger: Double(index + 1) * 0.06)
                    .accessibilityLabel(viewLabel(route))
                }
            }
            .padding(CheinSpace.side)
        }
    }

    /// Prototype `.§orl`: picture edge to edge (686:320, aspect-fill), text block 12/16/16 below,
    /// the whole card clipped to a 16 pt continuous corner.
    private func card(picture: String?, snowing: Bool, festive: Bool = false, title: String, line: String) -> some View {
        return VStack(alignment: .leading, spacing: 0) {
            if let picture, !picture.isEmpty {
                L03Picture(picture)
                    .aspectRatio(686.0 / 320.0, contentMode: .fit)
                    .frame(maxWidth: .infinity)
                    .overlay { if snowing { snow } }
                    .clipped()
            }
            VStack(alignment: .leading, spacing: L03Measure.tight / 2) {
                Text(title)
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l03Fit()
                Text(line)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l03Fit()
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.s)
            .padding(.bottom, CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            // Prototype `.§xm`: the 圣诞寻树 card sits on a deep night-blue gradient instead of the plain card fill.
            if festive {
                LinearGradient(colors: [CheinColor.accent.opacity(0.22), CheinColor.ground], startPoint: UnitPoint(x: 0.33, y: 0), endPoint: UnitPoint(x: 0.67, y: 1))
                    .background(CheinColor.ground)
            } else {
                CheinColor.surface
            }
        }
        .clipShape(CheinRadius.continuous(CheinRadius.m))
        .contentShape(CheinRadius.continuous(CheinRadius.m))
    }

    /// Falling snow over the 圣诞寻树 card: 14 flakes, 4–8 s each, staggered by 0.7 s (prototype .§snow).
    private var snow: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            GeometryReader { geo in
                ForEach(0..<14, id: \.self) { index in
                    let duration = 4.0 + Double(index % 5)
                    // Prototype keyframe rjsnow: straight down 900 pt from top −10, linear, no sway.
                    let phase: Double = reduceMotion
                        ? Double((index * 17) % 80 + 10) / 100 * Double(geo.size.height) / 900
                        : ((t + Double(index) * 0.7) / duration).truncatingRemainder(dividingBy: 1)
                    let flake: CGFloat = CheinRadius.xs * 5 / 8
                    Circle()
                        .fill(CheinColor.textPrimary.opacity(0.8))
                        .frame(width: flake, height: flake)
                        .position(
                            x: geo.size.width * CGFloat((index * 37) % 100) / 100 + flake / 2,
                            y: -CheinRadius.xs - CheinRadius.xs / 4 + flake / 2 + 900 * CGFloat(phase)
                        )
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func viewLabel(_ route: L03Official) -> String {
        let lead = lang == .en ? "View route " : "查看线路 "
        return lead + route.name.text(lang)
    }
}

private enum RouteSheet: Identifiable {
    case node(Int), pin(String), share
    var id: String {
        switch self {
        case .node(let id): "node-\(id)"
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
    @State private var menu: L03Menu?
    @State private var route = L03Data.officials[0]
    /// Live stops by row index (for real map navigation); empty with sample data.
    @State private var liveStops: [Int: L03LiveStop] = [:]
    @State private var isLive = false
    @Environment(\.openURL) private var openURL

    private var shown: String { mode ?? state }
    private var nodes: [L03Node] { shown == "no-nodes" ? [] : route.nodes }
    private var pageTitle: String {
        switch shown {
        case "loading", "error", "notfound": L03Text.routeDetail.text(lang)
        default: route.name.text(lang)
        }
    }

    var body: some View {
        Group {
            if shown == "loading" {
                L03Skeleton()
            } else if shown == "error" {
                L03StateBox(symbol: "exclamationmark.triangle", title: L03Text.routeFail.text(lang), actionTitle: L03Text.retry.text(lang)) {
                    mode = "loading"
                    Task {
                        if L03Live.data != nil {
                            await loadLive()
                        } else {
                            try? await Task.sleep(for: .milliseconds(700))
                            mode = "normal"
                        }
                    }
                }
            } else if shown == "notfound" {
                L03StateBox(symbol: "tray", title: L03Text.gone.text(lang))
            } else {
                detail
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(L03Ambient())
        .navigationTitle(pageTitle)
        .l03LargeNav()
        .l03Back(isRoot: isRoot)
        .toolbar {
            ToolbarItem(placement: .l03Trail) {
                Button { more() } label: {
                    Image(systemName: "ellipsis")
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .foregroundStyle(CheinColor.textPrimary)
                }
                .accessibilityLabel(L03Text.more.text(lang))
            }
        }
        .overlay {
            L03SheetStack(items: routeStack, tall: { _ in false }, onPop: popTop) { item in
                sheetBody(item)
            }
        }
        .overlay {
            if let menu {
                L03PopMenuBox(menu: menu) { self.menu = nil }
            }
        }
        .l03EdgeBack(enabled: !isRoot)
        .safeAreaInset(edge: .bottom) {
            if shown == "normal", !nodes.isEmpty { alongButton }
        }
        .onAppear {
            guard L03Live.data == nil else { return }
            if let id = routeParam ?? chrome.routeID {
                route = L03Data.official(id)
            }
        }
        .task {
            guard L03Live.data != nil, !isLive else { return }
            await loadLive()
        }
    }

    private func loadLive() async {
        guard let data = L03Live.data else { return }
        guard let id = routeParam ?? chrome.routeID, !id.isEmpty else {
            mode = "notfound"
            return
        }
        mode = "loading"
        let result: CheinLoad<L03LiveRouteDetail> = await data.officialRoute(id: id)
        switch result {
        case .loading:
            mode = "loading"
        case .loaded(let detail):
            route = L03Live.official(detail)
            var stops: [Int: L03LiveStop] = [:]
            for (index, stop) in detail.stops.enumerated() { stops[index] = stop }
            liveStops = stops
            isLive = true
            mode = detail.stops.isEmpty ? "no-nodes" : "normal"
        case .empty:
            mode = "notfound"
        case .failed:
            mode = "error"
        }
    }

    private var alongButton: some View {
        CheinButton(L03Text.along.text(lang)) {
            chrome.routeID = route.id
            chrome.go(CheinLink.to("roam-start"), params: ["id": route.id])
        }
        // Prototype `.cta`: 18 / 16 / 30 padding over a fade from clear to the page ground at 40 %.
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side + 2)
        .padding(.bottom, L03Measure.tight)
        .background {
            LinearGradient(
                stops: [
                    .init(color: CheinColor.ground.opacity(0), location: 0),
                    .init(color: CheinColor.ground, location: 0.4)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea(edges: .bottom)
            .allowsHitTesting(false)
        }
    }

    private var detail: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text(subtitle)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l03Fit()
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, CheinRadius.s + 2)
                L03Map(
                    lit: L03Data.litLive,
                    showLabels: false,
                    showRoute: true,
                    routeProgress: 1,
                    pins: isLive ? [] : L03Data.livePOIs.map(L03Data.poi),
                    viewport: L03Viewport(
                        x: L03Data.routeViewport.x,
                        y: L03Data.routeViewport.y,
                        w: L03Data.routeViewport.w,
                        h: L03Data.routeViewport.h
                    ),
                    onPin: { present(.pin($0.id)) }
                )
                // Prototype map card: 180 high, 16 corner, margin 0 16 16.
                .frame(height: CheinSpace.sectionTop * 6)
                .clipShape(CheinRadius.continuous(CheinRadius.m))
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinSpace.side)
                // Prototype: 600 15 ink2, margin 0 20 10.
                Text(stopsTitle)
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l03Fit()
                    .padding(.horizontal, CheinSpace.side + L03Measure.tight / 2)
                    .padding(.bottom, L03Measure.tight * 1.25)
                if nodes.isEmpty {
                    // Prototype `.pad.small.muted`: 13 pt, 16 pt padding.
                    Text(CheinCopy(zh: "这条线路还没有节点", en: "This route has no nodes yet").text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .l03Fit()
                        .padding(CheinSpace.side)
                    alongButton.padding(.top, CheinSpace.sectionTop)
                }
                VStack(spacing: L03Measure.tight * 1.25) {
                    ForEach(nodes) { stop in
                        nodeRow(stop)
                    }
                }
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
    }

    private var subtitle: String {
        if isLive { return L03Live.routeLine(route, lang: lang) }
        let km = route.km.rounded() == route.km ? String(format: "%.0f", route.km) : String(format: "%.1f", route.km)
        return "\(route.city.text(lang)) · \(km) km"
    }

    private var stopsTitle: String {
        if lang == .en { return "Stop (\(nodes.count))" }
        return "节点（\(nodes.count)）"
    }

    private func nodeRow(_ stop: L03Node) -> some View {
        let row = HStack(alignment: .center, spacing: CheinSpace.cardGap) {
            Text("\(stop.id + 1)")
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                // Prototype `.§no`: 29 pt ring, 1.5 pt ink2 stroke.
                .frame(width: CheinSpace.sectionTop - 1, height: CheinSpace.sectionTop - 1)
                .overlay(Circle().strokeBorder(CheinColor.textSecondary, lineWidth: L03Measure.tight * 3 / 16))
            VStack(alignment: .leading, spacing: L03Measure.tight / 2) {
                Text(stop.name.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l03Fit()
                Text(stop.address.text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l03Fit()
                if stop.stay > 0 || !isLive {
                    Text(stayLine(stop.stay))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textSecondary)
                        .l03Fit()
                }
            }
            Spacer(minLength: L03Measure.tight)
            if !stop.image.isEmpty {
                L03Picture(stop.image)
                    .frame(width: CheinSpace.fieldHeight, height: CheinSpace.fieldHeight)
                    .clipShape(CheinRadius.continuous(CheinRadius.xs))
            }
        }
        .padding(.vertical, CheinRadius.s)
        .padding(.horizontal, CheinRadius.s + 2)
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
        .contentShape(CheinRadius.continuous(CheinRadius.s))
        .padding(.horizontal, CheinSpace.side)

        return Group {
            if stop.located {
                Button {
                    sheet = .node(stop.id)
                } label: { row }
                .buttonStyle(L03OfficialPressStyle())
                .accessibilityLabel(stopLabel(stop))
            } else {
                row.accessibilityElement(children: .combine)
                    .accessibilityLabel(stopLabel(stop))
            }
        }
    }

    private func sheetStay(_ minutes: Int) -> String {
        let phrase: CheinCopy
        switch minutes {
        case 15: phrase = CheinCopy(zh: " · 参考停留 15 分钟", en: " · Suggested stay 15 min")
        case 20: phrase = CheinCopy(zh: " · 参考停留 20 分钟", en: " · Suggested stay 20 min")
        case 25: phrase = CheinCopy(zh: " · 参考停留 25 分钟", en: " · Suggested stay 25 min")
        case 30: phrase = CheinCopy(zh: " · 参考停留 30 分钟", en: " · Suggested stay 30 min")
        default: phrase = CheinCopy(zh: " · 参考停留 \(minutes) 分钟", en: " · Suggested stay \(minutes) min")
        }
        return phrase.text(lang)
    }

    private func stayLine(_ minutes: Int) -> String {
        let phrase: CheinCopy
        switch minutes {
        case 15: phrase = CheinCopy(zh: "参考停留 15 分钟", en: "Suggested stay 15 min")
        case 20: phrase = CheinCopy(zh: "参考停留 20 分钟", en: "Suggested stay 20 min")
        case 25: phrase = CheinCopy(zh: "参考停留 25 分钟", en: "Suggested stay 25 min")
        case 30: phrase = CheinCopy(zh: "参考停留 30 分钟", en: "Suggested stay 30 min")
        default: phrase = CheinCopy(zh: "参考停留 \(minutes) 分钟", en: "Suggested stay \(minutes) min")
        }
        return phrase.text(lang)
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

    private func more() {
        menu = L03Menu(title: nil, items: [
            .init(title: L03Text.share, destructive: false) { present(.share) },
            .init(title: L03Text.copyName, destructive: false) { chrome.say(L03Text.copied, lang) }
        ])
    }

    @ViewBuilder private func sheetBody(_ item: RouteSheet) -> some View {
        switch item {
        case .share:
            L03ShareSheet { popTop() }
        case .pin(let id):
            L03RoamPinSheet(poi: L03Data.poi(id)) { popTop() }
        case .node(let index):
            nodeSheet(index)
        }
    }

    private func nodeSheet(_ index: Int) -> some View {
        let stop = route.nodes.first { $0.id == index } ?? route.nodes[0]
        let title = (lang == .en ? "Stop \(index + 1) · " : "第\(index + 1)站 · ") + stop.name.text(lang)
        return VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L03SheetHeader(title: title) { popTop() }
                .l03HeaderDrag()
            L03Map(
                pins: isLive ? [] : [L03Data.poi("p2")],
                pinLabels: true,
                viewport: L03Viewport(x: 0.5, y: 0.475, w: 0.5, h: 0.275),
                onPin: { picked in
                    cover = .pin(picked.id)
                }
            )
            // Prototype node sheet map: 180 high, 16 corner, 12 to the address line.
            .frame(height: CheinSpace.sectionTop * 6)
            .clipShape(CheinRadius.continuous(CheinRadius.m))
            .padding(.bottom, -L03Measure.tight / 2)
            Text(stop.address.text(lang) + (stop.stay > 0 || !isLive ? sheetStay(stop.stay) : ""))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .l03Fit()
            CheinButton(L03Text.navigate.text(lang)) {
                maps(CheinCopy(zh: "导航到\(stop.name.zh)", en: "Navigate to \(stop.name.en)"), live: liveStops[index])
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.ground.ignoresSafeArea())
    }

    private func maps(_ title: CheinCopy, live: L03LiveStop? = nil) {
        if let live, let lat = live.latitude, let lng = live.longitude {
            let apple: URL? = L03RouteMaps.apple(lat: lat, lng: lng, name: live.name)
            let amap: URL? = L03RouteMaps.amap(lat: lat, lng: lng, name: live.name)
            menu = L03Menu(title: title, items: [
                .init(title: L03Text.apple, destructive: false) {
                    if let apple { openURL(apple) }
                },
                .init(title: L03Text.amap, destructive: false) {
                    if let amap { openURL(amap) }
                }
            ])
            return
        }
        menu = L03Menu(title: title, items: [
            .init(title: L03Text.apple, destructive: false) { chrome.say(L03Text.openApple, lang) },
            .init(title: L03Text.amap, destructive: false) { chrome.say(L03Text.openAmap, lang) }
        ])
    }
}

/// Prototype `.§orl:active` / `.§node.loc:active`: scale .97 on the spring press curve.
fileprivate struct L03OfficialPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

/// Map hand-offs for a live route stop (GCJ-02 coordinates, as the route read returns them).
enum L03RouteMaps {
    static func apple(lat: Double, lng: Double, name: String) -> URL? {
        var parts = URLComponents(string: "https://maps.apple.com/")
        parts?.queryItems = [URLQueryItem(name: "ll", value: "\(lat),\(lng)"), URLQueryItem(name: "q", value: name)]
        return parts?.url
    }

    static func amap(lat: Double, lng: Double, name: String) -> URL? {
        var parts = URLComponents(string: "https://uri.amap.com/marker")
        parts?.queryItems = [URLQueryItem(name: "position", value: "\(lng),\(lat)"), URLQueryItem(name: "name", value: name), URLQueryItem(name: "coordinate", value: "gaode")]
        return parts?.url
    }
}
