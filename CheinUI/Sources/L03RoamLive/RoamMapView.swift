import SwiftUI
import CheinDesign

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
    @EnvironmentObject private var chrome: L03Chrome
    @Environment(\.cheinLang) private var lang
    @State private var mode: String?
    @State private var segment = 0
    @State private var sheet: MapSheet?
    @State private var fog = true
    @State private var pinsOn = true
    @State private var labels = true
    @State private var routeOn = true
    @State private var dimDot = false
    @State private var segmentTaps = 0
    @State private var startTaps = 0

    private var shown: String { mode ?? state }
    private var lit: Set<String> { shown == "empty" ? [] : L03Data.litCity }
    private var percent: Int { Int((Double(lit.count) / Double(L03Data.cityCount) * 100).rounded()) }
    private var mapPins: [L03POI] {
        guard pinsOn, shown != "zoomed-out" else { return [] }
        return L03Data.pois
    }

    var body: some View {
        ZStack(alignment: .top) {
            if shown == "loading" {
                CheinColor.surface.ignoresSafeArea()
                VStack {
                    Spacer()
                    VStack(spacing: CheinSpace.cardGap) {
                        ForEach(0..<3, id: \.self) { _ in
                            Capsule()
                                .fill(CheinColor.surface)
                                .frame(height: CheinSpace.titleToContent)
                        }
                    }
                    .padding(CheinSpace.side)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.l))
                    .padding(.horizontal, CheinRadius.s)
                    .padding(.bottom, CheinSpace.titleToContent)
                }
                zoomList
            } else {
                L03Map(
                    lit: lit,
                    showFog: fog,
                    showLabels: labels,
                    showRoute: false,
                    pins: mapPins,
                    showPins: pinsOn,
                    pinLabels: shown != "zoomed-out",
                    dot: shown == "no-permission" ? nil : L03Data.cityDot,
                    dimDot: dimDot,
                    clusters: shown == "zoomed-out" ? L03Data.clusters : [],
                    onPin: { sheet = .pin($0.id) },
                    onCluster: { _ in mode = "normal" }
                )
                .ignoresSafeArea()
                VStack(spacing: CheinSpace.cardGap) {
                    topPills
                    if shown == "no-permission" {
                        L03Banner(text: L03Text.turnOnBlocks.text(lang), actionTitle: L03Text.turnOn.text(lang)) {
                            chrome.ask(L03Dialog(title: L03Text.allowTitle, message: L03Text.allowCity, confirm: L03Text.allow, destructive: false) {
                                mode = "normal"
                                chrome.say(L03Text.locationOn, lang)
                            })
                        }
                    }
                    if shown == "offline" {
                        offlineBanner
                    }
                    Spacer()
                    dock
                }
                .padding(.top, L03Measure.hudDrop)
                sideButtons
            }
            navBar
        }
        .background(CheinColor.surface.ignoresSafeArea())
        .l03HideBar()
        .l03HideSystemBack()
        .sheet(item: $sheet) { item in
            sheetBody(item).l03DetentLarge(item == .list)
        }
        .cheinHaptic(.selection, trigger: segmentTaps)
        .cheinHaptic(.medium, trigger: startTaps)
    }

    private var navBar: some View {
        HStack(spacing: CheinSpace.cardGap) {
            if !isRoot {
                CheinBackButton { chrome.pop() }
            }
            Spacer()
            L03GlassButton(symbol: "magnifyingglass", label: L03Text.search.text(lang)) {
                chrome.go(CheinLink.to("search-map"))
            }
            L03GlassButton(symbol: "person.2", label: L03Text.nearbyGames.text(lang)) {
                chrome.go(CheinLink.to("roam-nearby"))
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
    }

    private var zoomList: some View {
        HStack {
            Spacer()
            zoomButton
            listButton
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, L03Measure.hudDrop)
    }

    private var zoomButton: some View {
        Button {
            mode = shown == "zoomed-out" ? "normal" : "zoomed-out"
        } label: {
            pill((shown == "zoomed-out" ? CheinCopy(zh: "＋ 放大", en: "＋ Zoom in") : CheinCopy(zh: "－ 缩小", en: "－ Zoom out")).text(lang))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(shown == "zoomed-out" ? CheinCopy(zh: "放大地图", en: "Zoom map").text(lang) : CheinCopy(zh: "缩小地图", en: "Zoom out").text(lang))
    }

    private var listButton: some View {
        Button { sheet = .list } label: {
            pill(L03Text.list.text(lang), symbol: "line.3.horizontal.decrease")
        }
        .buttonStyle(.plain)
        .accessibilityLabel(CheinCopy(zh: "用列表查看地图内容", en: "View map content as a list").text(lang))
    }

    private var topPills: some View {
        HStack(alignment: .top, spacing: L03Measure.tight) {
            Button { chrome.go(CheinLink.to("city-picker")) } label: {
                pill(L03Text.shanghai.text(lang), symbol: "mappin", trailing: "chevron.down")
            }
            Button { chrome.go(CheinLink.to("roam-passport")) } label: {
                pill(L03Text.litPct.text(lang) + " \(percent)%")
            }
            Spacer(minLength: L03Measure.tight)
            zoomButton
            listButton
        }
        .buttonStyle(.plain)
        .padding(.horizontal, CheinSpace.side)
    }

    private func pill(_ title: String, symbol: String? = nil, trailing: String? = nil) -> some View {
        HStack(spacing: L03Measure.tight) {
            if let symbol {
                Image(systemName: symbol)
                    .font(.chein(.caption, weight: .semibold))
            }
            Text(title)
                .font(.chein(.footnote, weight: .semibold))
                .l03Fit()
            if let trailing {
                Image(systemName: trailing)
                    .font(.chein(.caption, weight: .semibold))
            }
        }
        .foregroundStyle(CheinColor.textPrimary)
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinHit.minimum)
        .background(.ultraThinMaterial, in: Capsule())
    }

    private var sideButtons: some View {
        VStack {
            HStack {
                Spacer()
                VStack(spacing: CheinSpace.cardGap) {
                    L03GlassButton(symbol: "map", label: CheinCopy(zh: "图层", en: "Layers").text(lang)) { sheet = .layers }
                    L03GlassButton(symbol: "location.north.line", label: L03Text.locate.text(lang)) { locate() }
                }
            }
            .padding(.horizontal, CheinSpace.side)
            Spacer()
        }
        .padding(.top, CheinSpace.rowHeight * 4 + CheinSpace.side)
    }

    private var offlineBanner: some View {
        HStack(alignment: .center, spacing: CheinSpace.cardGap) {
            Image(systemName: "wifi.slash")
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.destructive)
            Text(L03Text.offlineCache.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textPrimary)
                .l03Fit()
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
    }

    private var dock: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            if shown == "empty" {
                Text(L03Text.fogCity.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l03Fit()
            } else {
                segmentControl
                if segment == 0 {
                    ForEach(L03Data.officials) { route in
                        Button {
                            chrome.routeID = route.id
                            chrome.go(CheinLink.to("official-route"))
                        } label: { routeRow(route) }
                        .buttonStyle(.plain)
                    }
                } else {
                    ForEach(L03Data.recent) { past in
                        Button {
                            chrome.routeID = past.id
                            chrome.go(CheinLink.to("roam-record"))
                        } label: { pastRow(past) }
                        .buttonStyle(.plain)
                    }
                }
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
            .buttonStyle(.plain)
        }
        .padding(CheinSpace.side)
        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.l))
        .padding(.horizontal, CheinRadius.s)
        .padding(.bottom, CheinSpace.titleToContent)
    }

    private var segmentControl: some View {
        HStack(spacing: L03Measure.tight) {
            segmentButton(0, L03Text.recommended.text(lang))
            segmentButton(1, L03Text.recentTitle.text(lang))
        }
        .padding(L03Measure.tight)
        .background(CheinColor.secondaryFill, in: Capsule())
    }

    private func segmentButton(_ index: Int, _ title: String) -> some View {
        Button {
            segment = index
            segmentTaps += 1
        } label: {
            Text(title)
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(segment == index ? CheinColor.primaryText : CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .l03Fit()
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .padding(.horizontal, L03Measure.tight)
                .background(segment == index ? CheinColor.primaryFill : Color.clear, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private func routeRow(_ route: L03Official) -> some View {
        HStack(alignment: .center, spacing: CheinSpace.cardGap) {
            CheinRadius.continuous(CheinRadius.xs)
                .fill(route.id == "r1" ? CheinColor.warning : CheinColor.accent)
                .frame(width: CheinSpace.fieldHeight, height: CheinSpace.side + CheinSpace.titleToContent)
            VStack(alignment: .leading, spacing: L03Measure.tight / 2) {
                Text(route.name.text(lang))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l03Fit()
                Text(L03Data.routeLine(city: route.city.text(lang), km: route.km, mins: route.mins, lang: lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l03Fit()
            }
            Spacer(minLength: L03Measure.tight)
            Image(systemName: "chevron.right").foregroundStyle(CheinColor.textTertiary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(minHeight: CheinHit.minimum)
        .contentShape(Rectangle())
    }

    private func pastTitle(_ past: L03Past) -> String {
        if past.id == "s2" {
            return CheinCopy(zh: "苏州河胶片计划", en: "Suzhou Creek Film Project").text(lang)
        }
        return past.title.text(lang)
    }

    private func pastRow(_ past: L03Past) -> some View {
        HStack(alignment: .center, spacing: CheinSpace.cardGap) {
            L03HexBadge(symbol: "point.topleft.down.to.point.bottomright.curvepath")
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
            Spacer(minLength: L03Measure.tight)
            Image(systemName: "chevron.right").foregroundStyle(CheinColor.textTertiary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(minHeight: CheinSpace.rowHeight)
        .contentShape(Rectangle())
    }

    @ViewBuilder private func sheetBody(_ item: MapSheet) -> some View {
        switch item {
        case .pin(let id):
            L03RoamPinSheet(poi: L03Data.poi(id)) { sheet = nil }
        case .place(let id):
            placeSheet(L03Data.poi(id))
        case .list:
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    L03SheetHeader(title: L03Text.mapContent.text(lang)) { sheet = nil }
                    L03MapList(
                        pois: L03Data.livePOIs.map(L03Data.poi),
                        status: { _ in L03Text.notArrived.text(lang) },
                        done: [],
                        runners: L03Data.runners,
                        lit: []
                    ) { poi in
                        sheet = .place(poi.id)
                    }
                }
                .padding(CheinSpace.side)
            }
            .background(CheinColor.ground.ignoresSafeArea())
        case .layers:
            layersSheet
        }
    }

    private func placeSheet(_ poi: L03POI) -> some View {
        let meters = L03Data.meters(progress: 0, along: poi.along)
        return VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L03SheetHeader(title: poi.name.text(lang)) { sheet = nil }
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
                    chrome.go(CheinLink.to("poi-detail"))
                }
                CheinButton(L03Text.code.text(lang), kind: .secondary) {
                    sheet = nil
                    chrome.go(CheinLink.to("citynode-code"))
                }
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.ground.ignoresSafeArea())
    }

    private var layersSheet: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L03SheetHeader(title: L03Text.layers.text(lang)) { sheet = nil }
            layer(L03Text.fog.text(lang), on: fog) { fog.toggle(); toast(L03Text.fog.text(lang), fog) }
            layer(L03Text.pins.text(lang), on: pinsOn) { pinsOn.toggle(); toast(L03Text.pins.text(lang), pinsOn) }
            layer(L03Text.names.text(lang), on: labels) { labels.toggle(); toast(L03Text.names.text(lang), labels) }
            layer(L03Text.route.text(lang), on: routeOn) { routeOn.toggle(); toast(L03Text.route.text(lang), routeOn) }
            Text(L03Text.fogFoot.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .l03Fit()
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.ground.ignoresSafeArea())
    }

    private func layer(_ title: String, on: Bool, action: @escaping () -> Void) -> some View {
        Toggle(isOn: Binding(get: { on }, set: { _ in action() })) {
            Text(title)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .l03Fit()
        }
        .tint(CheinColor.accent)
        .frame(minHeight: CheinSpace.rowHeight)
    }

    private func toast(_ name: String, _ on: Bool) {
        let verb = (on ? L03Text.show : L03Text.hide).text(lang)
        chrome.say(lang == .en ? "\(verb) \(name)" : verb + name)
    }

    private func locate() {
        dimDot = true
        chrome.say(L03Text.backHere, lang)
        Task {
            try? await Task.sleep(for: .milliseconds(220))
            dimDot = false
        }
    }
}
