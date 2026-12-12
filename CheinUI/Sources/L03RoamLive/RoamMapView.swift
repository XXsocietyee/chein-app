import SwiftUI
import CheinDesign

enum MapSheet: Identifiable, Equatable {
    case layers, list, pin(String)
    var id: String {
        switch self {
        case .layers: "layers"
        case .list: "list"
        case .pin(let id): "pin-\(id)"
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
    @State private var route = false

    private var shown: String { mode ?? state }
    private var lit: Set<String> { shown == "empty" ? [] : L03Data.litCity }
    private var percent: Int { Int((Double(lit.count) / Double(L03Data.cityCount) * 100).rounded()) }

    var body: some View {
        ZStack(alignment: .top) {
            if shown == "loading" {
                L03Skeleton(rows: 3)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(CheinColor.ground.ignoresSafeArea())
            } else {
                map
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
                        L03Banner(text: L03Text.offlineCache.text(lang))
                    }
                    Spacer()
                    dock
                }
                .padding(.top, L03Measure.hudDrop)
                .padding(.bottom, CheinSpace.side)
                side
            }
        }
        .background(CheinColor.surface.ignoresSafeArea())
        .l03HideBar()
        .l03HideSystemBack()
        .sheet(item: $sheet) { item in
            sheetBody(item).l03DetentLarge(item == .list)
        }
    }

    private var map: some View {
        L03Map(
            lit: lit,
            showFog: fog,
            showLabels: labels,
            showRoute: route,
            routeProgress: route ? 1 : 0,
            pins: pinsOn && shown != "zoomed-out" ? L03Data.pois : [],
            showPins: pinsOn,
            pinLabels: shown != "zoomed-out",
            dot: shown == "no-permission" ? nil : L03Data.cityDot,
            clusters: shown == "zoomed-out" ? L03Data.clusters : [],
            onPin: { sheet = .pin($0.id) },
            onCluster: { _ in mode = "normal" }
        )
        .ignoresSafeArea()
    }

    private var topPills: some View {
        HStack(spacing: L03Measure.tight) {
            Button { chrome.go("city-picker") } label: { pill(L03Text.shanghai.text(lang)) }
            Button { chrome.go("roam-passport") } label: {
                pill(L03Text.litPct.text(lang) + " \(percent)%")
            }
            Spacer(minLength: L03Measure.tight)
            Button { mode = shown == "zoomed-out" ? "normal" : "zoomed-out" } label: {
                pill(shown == "zoomed-out" ? L03Text.zoomIn.text(lang) : L03Text.zoomOut.text(lang))
            }
            .accessibilityLabel(shown == "zoomed-out" ? L03Text.zoomIn.text(lang) : L03Text.zoomOut.text(lang))
            Button { sheet = .list } label: { pill(L03Text.list.text(lang)) }
        }
        .buttonStyle(.plain)
        .padding(.horizontal, CheinSpace.side)
    }

    private func pill(_ title: String) -> some View {
        Text(title)
            .font(.chein(.footnote, weight: .semibold))
            .foregroundStyle(CheinColor.textPrimary)
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinHit.minimum)
            .background(.ultraThinMaterial, in: Capsule())
    }

    private var side: some View {
        VStack {
            HStack {
                if !isRoot {
                    CheinBackButton { chrome.pop() }
                }
                Spacer()
                L03GlassButton(symbol: "magnifyingglass", label: L03Text.search.text(lang)) { chrome.go("search-map") }
                L03GlassButton(symbol: "person.2", label: L03Text.nearbyGames.text(lang)) { chrome.go("roam-nearby") }
            }
            .padding(.horizontal, CheinSpace.side)
            Spacer()
            HStack {
                Spacer()
                VStack(spacing: CheinSpace.cardGap) {
                    L03GlassButton(symbol: "map", label: L03Text.layers.text(lang)) { sheet = .layers }
                    L03GlassButton(symbol: "location", label: L03Text.locate.text(lang)) { chrome.say(L03Text.backHere, lang) }
                }
                .padding(.trailing, CheinSpace.side)
                .padding(.bottom, CheinSpace.rowHeight * 3)
            }
        }
        .padding(.top, CheinSpace.side)
    }

    private var dock: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            if shown == "empty" {
                Text(L03Text.fogCity.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                HStack(spacing: L03Measure.tight) {
                    CheinChip(L03Text.recommended.text(lang), isOn: segment == 0) { segment = 0 }
                    CheinChip(L03Text.recentTitle.text(lang), isOn: segment == 1) { segment = 1 }
                }
                if segment == 0 {
                    ForEach(L03Data.officials) { route in
                        Button {
                            chrome.routeID = route.id
                            chrome.go("official-route")
                        } label: { routeRow(route) }
                            .buttonStyle(.plain)
                    }
                } else {
                    ForEach(L03Data.recent) { past in
                        Button { chrome.go("roam-record") } label: { pastRow(past) }
                            .buttonStyle(.plain)
                    }
                }
            }
            CheinButton(L03Text.start.text(lang)) { chrome.go("roam-start") }
        }
        .padding(CheinSpace.side)
        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.l))
        .padding(.horizontal, CheinSpace.side)
    }

    private func routeRow(_ route: L03Official) -> some View {
        HStack(spacing: CheinSpace.cardGap) {
            CheinRadius.continuous(CheinRadius.s)
                .fill(CheinColor.secondaryFill)
                .frame(width: CheinSpace.fieldHeight, height: CheinSpace.cta)
            VStack(alignment: .leading, spacing: L03Measure.tight / 2) {
                Text(route.name.text(lang)).font(.chein(.subhead, weight: .semibold)).foregroundStyle(CheinColor.textPrimary).fixedSize(horizontal: false, vertical: true)
                Text(L03Data.routeLine(city: route.city.text(lang), km: route.km, mins: route.mins, lang: lang))
                    .font(.chein(.caption)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: L03Measure.tight)
            Image(systemName: "chevron.right").foregroundStyle(CheinColor.textTertiary)
        }
        .frame(minHeight: CheinHit.minimum)
        .contentShape(Rectangle())
    }

    private func pastRow(_ past: L03Past) -> some View {
        HStack(spacing: CheinSpace.cardGap) {
            Image(systemName: "point.topleft.down.to.point.bottomright.curvepath")
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(CheinColor.secondaryFill, in: Circle())
                .foregroundStyle(CheinColor.textPrimary)
            VStack(alignment: .leading) {
                Text(past.title.text(lang)).font(.chein(.subhead, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                Text("\(past.when.text(lang)) · \(past.km) km").font(.chein(.caption)).foregroundStyle(CheinColor.textSecondary)
            }
            Spacer()
            Image(systemName: "chevron.right").foregroundStyle(CheinColor.textTertiary)
        }
        .frame(minHeight: CheinSpace.rowHeight)
        .contentShape(Rectangle())
    }

    @ViewBuilder private func sheetBody(_ item: MapSheet) -> some View {
        switch item {
        case .pin(let id):
            L03SpotSheet(poi: L03Data.poi(id))
        case .list:
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    L03SheetHeader(title: L03Text.mapContent.text(lang)) { sheet = nil }
                    L03MapList(pois: L03Data.pois, status: { _ in L03Text.notArrived.text(lang) }, done: [], runners: L03Data.runners, lit: lit) { poi in
                        sheet = .pin(poi.id)
                    }
                }
                .padding(CheinSpace.side)
            }
            .background(CheinColor.ground.ignoresSafeArea())
        case .layers:
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L03SheetHeader(title: L03Text.layers.text(lang)) { sheet = nil }
                layer(L03Text.fog.text(lang), on: fog) { fog.toggle(); toast(L03Text.fog.text(lang), fog) }
                layer(L03Text.pins.text(lang), on: pinsOn) { pinsOn.toggle(); toast(L03Text.pins.text(lang), pinsOn) }
                layer(L03Text.names.text(lang), on: labels) { labels.toggle(); toast(L03Text.names.text(lang), labels) }
                layer(L03Text.route.text(lang), on: route) { route.toggle(); toast(L03Text.route.text(lang), route) }
                Text(L03Text.fogFoot.text(lang)).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.ground.ignoresSafeArea())
        }
    }

    private func layer(_ title: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title).font(.chein(.body)).foregroundStyle(CheinColor.textPrimary)
                Spacer()
                Text(on ? L03Text.on.text(lang) : L03Text.off.text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(on ? CheinColor.primaryText : CheinColor.textPrimary)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                    .background(on ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
            }
            .frame(minHeight: CheinSpace.rowHeight)
        }
        .buttonStyle(.plain)
    }

    private func toast(_ name: String, _ on: Bool) {
        let verb = (on ? L03Text.show : L03Text.hide).text(lang)
        chrome.say(lang == .en ? "\(verb) \(name)" : verb + name)
    }
}
