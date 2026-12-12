import SwiftUI
import CheinDesign

struct OfficialRoutesPage: View {
    var state: String
    var isRoot: Bool
    @EnvironmentObject private var chrome: L03Chrome
    @Environment(\.cheinLang) private var lang
    @State private var mode: String?

    private var shown: String { mode ?? state }

    var body: some View {
        Group {
            if shown == "loading" {
                L03Skeleton(rows: 3)
            } else if shown == "error" {
                L03StateBox(symbol: "exclamationmark.triangle", title: L03Text.routeFail.text(lang), detail: L03Text.network.text(lang), actionTitle: L03Text.retry.text(lang)) {
                    mode = "normal"
                }
            } else if shown == "empty" {
                L03StateBox(symbol: "flag", title: L03Text.noRoutes.text(lang))
            } else {
                list
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinColor.ground.ignoresSafeArea())
        .navigationTitle(L03Text.routes.text(lang))
        .l03LargeNav()
        .l03Back(isRoot: isRoot)
    }

    private var list: some View {
        ScrollView {
            VStack(spacing: CheinSpace.cardGap) {
                Button { chrome.go("journey-xmas") } label: {
                    VStack(alignment: .leading, spacing: L03Measure.tight) {
                        CheinRadius.continuous(CheinRadius.m)
                            .fill(CheinColor.accent.opacity(0.45))
                            .frame(height: CheinSpace.rowHeight * 2)
                            .overlay(alignment: .bottomLeading) {
                                Image(systemName: "snowflake")
                                    .font(.chein(.title2))
                                    .foregroundStyle(CheinColor.textPrimary)
                                    .padding(CheinSpace.side)
                            }
                        Text(L03Text.xmas.text(lang)).font(.chein(.body, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                        Text(L03Text.xmasSub.text(lang)).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(CheinSpace.side)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L03Text.xmas.text(lang))
                ForEach(Array(L03Data.officials.enumerated()), id: \.element.id) { index, route in
                    Button {
                        chrome.routeID = route.id
                        chrome.preferredPick = route.id == "r1" ? 2 : nil
                        chrome.go("official-route")
                    } label: {
                        VStack(alignment: .leading, spacing: L03Measure.tight) {
                            if index > 0 {
                                CheinRadius.continuous(CheinRadius.m)
                                    .fill(CheinColor.warning.opacity(0.35))
                                    .frame(height: CheinSpace.rowHeight * 2)
                            }
                            Text(route.name.text(lang)).font(.chein(.body, weight: .bold)).foregroundStyle(CheinColor.textPrimary).fixedSize(horizontal: false, vertical: true)
                            Text(L03Data.routeLine(city: route.city.text(lang), km: route.km, mins: route.mins, lang: lang))
                                .font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(CheinSpace.side)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel((lang == .en ? "View route " : "查看线路 ") + route.name.text(lang))
                }
            }
            .padding(CheinSpace.side)
        }
    }
}

struct OfficialRoutePage: View {
    var state: String
    var isRoot: Bool
    @EnvironmentObject private var chrome: L03Chrome
    @Environment(\.cheinLang) private var lang
    @State private var mode: String?
    @State private var node: NodePick?
    @State private var pin: PinID?
    @State private var more = false
    @State private var route = L03Data.officials[0]

    private var shown: String { mode ?? state }

    var body: some View {
        Group {
            if shown == "loading" {
                L03Skeleton()
            } else if shown == "error" {
                L03StateBox(symbol: "exclamationmark.triangle", title: L03Text.routeFail.text(lang), detail: L03Text.network.text(lang), actionTitle: L03Text.retry.text(lang)) { mode = "normal" }
            } else if shown == "notfound" {
                L03StateBox(symbol: "flag.slash", title: L03Text.gone.text(lang))
            } else {
                detail
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinColor.ground.ignoresSafeArea())
        .navigationTitle(route.name.text(lang))
        .l03LargeNav()
        .l03Back(isRoot: isRoot)
        .toolbar {
            ToolbarItem(placement: .l03Trail) {
                Button { more = true } label: {
                    Image(systemName: "ellipsis")
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .foregroundStyle(CheinColor.textPrimary)
                }
                .accessibilityLabel(L03Text.more.text(lang))
            }
        }
        .sheet(isPresented: $more) { moreSheet.l03DetentLarge(false) }
        .sheet(item: $node) { pick in
            nodeSheet(pick.id).l03DetentLarge(false)
        }
        .sheet(item: $pin) { picked in
            L03SpotSheet(poi: L03Data.poi(picked.id)).l03DetentLarge(false)
        }
        .onAppear {
            if let id = chrome.routeID {
                route = L03Data.official(id)
            }
        }
    }

    private var nodes: [L03Node] { shown == "no-nodes" ? [] : route.nodes }

    private var detail: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                Text(L03Data.routeLine(city: route.city.text(lang), km: route.km, mins: route.mins, lang: lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CheinSpace.side)
                L03Map(
                    lit: L03Data.litLive,
                    showLabels: false,
                    showRoute: true,
                    routeProgress: 1,
                    pins: L03Data.livePOIs.map(L03Data.poi),
                    viewport: L03Viewport(x: L03Data.routeViewport.x, y: L03Data.routeViewport.y, w: L03Data.routeViewport.w, h: L03Data.routeViewport.h),
                    onPin: { pin = PinID(id: $0.id) }
                )
                .frame(height: L03Measure.mapBand)
                .clipShape(CheinRadius.continuous(CheinRadius.m))
                .padding(.horizontal, CheinSpace.side)
                Text("\(L03Text.stops.text(lang))（\(nodes.count)）")
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
                    .padding(.horizontal, CheinSpace.side)
                if nodes.isEmpty {
                    Text(L03Text.noStops.text(lang))
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textSecondary)
                        .padding(.horizontal, CheinSpace.side)
                }
                ForEach(nodes) { stop in
                    nodeRow(stop)
                }
                CheinButton(L03Text.along.text(lang)) {
                    chrome.preferredPick = route.id == "r1" ? 2 : 0
                    chrome.go("roam-start")
                }
                .padding(CheinSpace.side)
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
    }

    private func nodeRow(_ stop: L03Node) -> some View {
        Button {
            guard stop.located else { return }
            node = NodePick(id: stop.id)
        } label: {
            HStack(alignment: .top, spacing: CheinSpace.cardGap) {
                Text("\(stop.id + 1)")
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.primaryText)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .background(stop.located ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Circle())
                VStack(alignment: .leading, spacing: L03Measure.tight / 2) {
                    Text(stop.name.text(lang)).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary).fixedSize(horizontal: false, vertical: true)
                    Text(stop.address.text(lang)).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
                    Text(L03Text.suggested.text(lang) + " " + L03Data.stay(stop.stay, lang))
                        .font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                }
                Spacer(minLength: L03Measure.tight)
                if stop.located {
                    Image(systemName: "chevron.right").foregroundStyle(CheinColor.textTertiary)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinSpace.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!stop.located)
        .accessibilityLabel(stopLabel(stop))
    }

    private func stopLabel(_ stop: L03Node) -> String {
        let base = lang == .en ? "Stop \(stop.id + 1) \(stop.name.text(lang))" : "第\(stop.id + 1)站 \(stop.name.text(lang))"
        if stop.located {
            return base + (lang == .en ? ", tap to view the location" : "，点击查看位置")
        }
        return base
    }

    private var moreSheet: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L03SheetHeader(title: L03Text.more.text(lang)) { more = false }
            L03ShareButton(title: L03Text.share.text(lang), item: route.name.text(lang))
            CheinButton(L03Text.copyName.text(lang), kind: .secondary) {
                more = false
                chrome.say(L03Text.copied, lang)
            }
            CheinButton(L03Text.cancel.text(lang), kind: .secondary, haptic: .light) { more = false }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.ground.ignoresSafeArea())
    }

    private func nodeSheet(_ index: Int) -> some View {
        let stop = route.nodes.first { $0.id == index } ?? route.nodes[0]
        return VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L03SheetHeader(title: (lang == .en ? "Stop \(index + 1) · " : "第\(index + 1)站 · ") + stop.name.text(lang)) { node = nil }
            L03Map(pins: [L03Data.poi("p2")], pinLabels: true, onPin: { _ in chrome.go("poi-detail") })
                .frame(height: L03Measure.mapBand)
                .clipShape(CheinRadius.continuous(CheinRadius.m))
            Text(stop.address.text(lang) + " · " + L03Text.suggested.text(lang) + " " + L03Data.stay(stop.stay, lang))
                .font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
            CheinButton(L03Text.navigate.text(lang)) {
                chrome.maps(for: stop.name.text(lang), lang: lang)
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.ground.ignoresSafeArea())
    }
}

struct NodePick: Identifiable {
    let id: Int
}

struct PinID: Identifiable {
    let id: String
}
