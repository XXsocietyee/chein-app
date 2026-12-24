import SwiftUI
import MapKit
import CheinRoute
import CheinDesign
#if os(iOS)
import UIKit
#endif

// search-map with live data (proto home-search/search.js 111-170 + zz-discover.js 搜索这片区域 / 图层): the same top
// bar, layer switch, locate button, caption and sheets as the sample page, over a real MapKit map. The sample page
// (`L02SearchMap` without live data) keeps its drawing for the approved picture pair.
//
// Coordinates: the server sends GCJ-02 inside mainland China, the datum MapKit itself draws there, so places go onto
// the map unchanged (the solution of `L03NearbyMap`, RoamNearbyView.swift QA-241). The player's fix is converted to
// GCJ-02 once by the app (`RoamDeviceFixGCJ`) and only sent as the search centre; the dot is the system's own.

/// One result on the live map.
struct L02SMPlace: Identifiable, Equatable {
    enum Kind: Equatable {
        case event
        case shop
        case place
    }

    /// Unique across kinds (`a-` events, `m-` shops, `p-` places).
    let id: String
    /// The server id: the event id, or the city node id (`poiId`) of a shop or place.
    let serverID: String
    let kind: Kind
    let name: String
    let tags: [String]
    let address: String
    let start: String
    let end: String
    let latitude: Double
    let longitude: Double
    let topicID: String
    let cover: String?
    /// Host states only: the bundled picture that stands in where no live data is registered.
    var sample: String = ""

    var coordinate: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: latitude, longitude: longitude) }
}

/// Where a result card leads.
enum L02SMDestination: Equatable {
    /// `activity-detail` with the event id.
    case event(String)
    /// The live `place-card` (L03RoamLive) with its page params; it takes the city node id as `poi`.
    case placeCard([String: String])
}

/// Pure parts of the live search map: conversion, filters, region, selection, pin spacing and paging.
enum L02SMLogic {
    /// Server points to map results. Coordinates stay as they are (see the file note); unusable ones are dropped.
    static func places(_ map: L02LiveMap) -> [L02SMPlace] {
        var seen = Set<String>()
        return map.points.compactMap { point in
            guard usable(latitude: point.latitude, longitude: point.longitude) else { return nil }
            let kind: L02SMPlace.Kind = point.merchant ? .shop : (point.place ? .place : .event)
            let prefix: String
            switch kind {
            case .event: prefix = "a-"
            case .shop: prefix = "m-"
            case .place: prefix = "p-"
            }
            let id = prefix + point.id
            guard seen.insert(id).inserted else { return nil }
            return L02SMPlace(
                id: id,
                serverID: point.id,
                kind: kind,
                name: point.name.trimmingCharacters(in: .whitespacesAndNewlines),
                tags: point.tags.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty },
                address: point.address.trimmingCharacters(in: .whitespacesAndNewlines),
                start: point.start.trimmingCharacters(in: .whitespacesAndNewlines),
                end: point.end.trimmingCharacters(in: .whitespacesAndNewlines),
                latitude: point.latitude,
                longitude: point.longitude,
                topicID: point.topicID,
                cover: point.cover
            )
        }
    }

    static func usable(latitude: Double, longitude: Double) -> Bool {
        guard latitude.isFinite, longitude.isFinite, (-90...90).contains(latitude), (-180...180).contains(longitude) else { return false }
        // 0, 0 is what an empty server field decodes to, never a real place here.
        return !(latitude == 0 && longitude == 0)
    }

    /// 加载更多: the next page's results after the current ones, without repeats.
    static func appending(_ more: [L02SMPlace], to current: [L02SMPlace]) -> [L02SMPlace] {
        var seen = Set(current.map(\.id))
        return current + more.filter { seen.insert($0.id).inserted }
    }

    /// The layer switch (全部 · 活动 · 店铺, zz-discover.js `data-sm-l`): 活动 shows events, 店铺 shows shops.
    static func visible(_ places: [L02SMPlace], layer: Int) -> [L02SMPlace] {
        switch layer {
        case 1: return places.filter { $0.kind == .event }
        case 2: return places.filter { $0.kind == .shop }
        default: return places
        }
    }

    /// The selection after new results: kept while its place is still there.
    static func selection(_ id: String?, in places: [L02SMPlace]) -> String? {
        guard let id, places.contains(where: { $0.id == id }) else { return nil }
        return id
    }

    /// The card next to the current one in the pager (VoiceOver adjust), clamped to the ends.
    static func step(_ id: String?, by delta: Int, in places: [L02SMPlace]) -> String? {
        guard !places.isEmpty else { return nil }
        let index = places.firstIndex { $0.id == id } ?? 0
        return places[min(places.count - 1, max(0, index + delta))].id
    }

    /// The opening region: every result in view; without results the searched centre (the city chosen on
    /// city-picker, else the roam area or 上海); nil leaves the map where it is.
    static func region(_ places: [L02SMPlace], centre: L02LiveArea?) -> MKCoordinateRegion? {
        guard !places.isEmpty else {
            guard let centre, usable(latitude: centre.latitude, longitude: centre.longitude) else { return nil }
            return MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: centre.latitude, longitude: centre.longitude),
                                      latitudinalMeters: cityMeters, longitudinalMeters: cityMeters)
        }
        let lats = places.map(\.latitude)
        let lngs = places.map(\.longitude)
        let minLat = lats.min() ?? 0, maxLat = lats.max() ?? 0
        let minLng = lngs.min() ?? 0, maxLng = lngs.max() ?? 0
        let centre = CLLocationCoordinate2D(latitude: (minLat + maxLat) / 2, longitude: (minLng + maxLng) / 2)
        // Room for the pins' bodies and the bars above and below; never closer than a few streets.
        let span = MKCoordinateSpan(latitudeDelta: max((maxLat - minLat) * 1.6, minimumDelta),
                                    longitudeDelta: max((maxLng - minLng) * 1.4, minimumDelta))
        return MKCoordinateRegion(center: centre, span: span)
    }

    /// A region around one point (the player's fix, a selected pin) that keeps the current zoom when there is one.
    static func region(around point: CLLocationCoordinate2D, span: MKCoordinateSpan?) -> MKCoordinateRegion {
        if let span, span.latitudeDelta > 0, span.longitudeDelta > 0 {
            return MKCoordinateRegion(center: point, span: span)
        }
        return MKCoordinateRegion(center: point, latitudinalMeters: nearMeters, longitudinalMeters: nearMeters)
    }

    /// What one settled camera does. `byUser`: `MapCameraPosition.positionedByUser`. After the app's own move
    /// (`settling`) the region the map really shows becomes what was searched, never the region the app asked for (a
    /// phone shows a square request about twice as tall). A player's move ends the settling: it is compared with what
    /// was searched, or, when nothing is stored yet (the first load was interrupted), becomes the base for the next pan.
    static func settle(byUser: Bool, settling: Bool, searched: MKCoordinateRegion?,
                       now: MKCoordinateRegion) -> (searched: MKCoordinateRegion?, settling: Bool, showsArea: Bool) {
        guard byUser else {
            let base: MKCoordinateRegion? = settling ? Optional(now) : searched
            return (base, false, false)
        }
        guard let searched else { return (now, false, false) }
        return (searched, false, movedAway(from: searched, to: now))
    }

    /// The map was moved a quarter of the view away from `searched`, or zoomed out to more than twice its area.
    static func movedAway(from searched: MKCoordinateRegion?, to now: MKCoordinateRegion) -> Bool {
        guard let searched else { return false }
        let dLat = abs(now.center.latitude - searched.center.latitude)
        let dLng = abs(now.center.longitude - searched.center.longitude)
        let span = max(searched.span.latitudeDelta, minimumDelta)
        if dLat > span / 4 || dLng > max(searched.span.longitudeDelta, minimumDelta) / 4 { return true }
        return now.span.latitudeDelta > span * 2
    }

    /// Pins closer than `minimum` points on screen are fanned out around the first of them, so each keeps a
    /// target of its own (44 pt). `span` and `size` are the camera's visible region and the map's size.
    static func offsets(_ places: [L02SMPlace], span: MKCoordinateSpan?, size: CGSize, minimum: CGFloat = CheinHit.minimum) -> [String: CGSize] {
        guard let span, span.latitudeDelta > 0, span.longitudeDelta > 0, size.width > 0, size.height > 0, places.count > 1 else { return [:] }
        let perLat = size.height / span.latitudeDelta
        let perLng = size.width / span.longitudeDelta
        func screen(_ place: L02SMPlace) -> CGPoint {
            CGPoint(x: place.longitude * perLng, y: -place.latitude * perLat)
        }
        var groups: [(anchor: CGPoint, members: [L02SMPlace])] = []
        for place in places {
            let point = screen(place)
            if let index = groups.firstIndex(where: { hypot($0.anchor.x - point.x, $0.anchor.y - point.y) < minimum }) {
                groups[index].members.append(place)
            } else {
                groups.append((point, [place]))
            }
        }
        var out: [String: CGSize] = [:]
        for group in groups where group.members.count > 1 {
            let count = group.members.count
            // Members on a circle whose neighbours are `minimum` apart.
            let radius = minimum / (2 * sin(.pi / CGFloat(count)))
            for (index, place) in group.members.enumerated() {
                let angle = -CGFloat.pi / 2 + 2 * .pi * CGFloat(index) / CGFloat(count)
                let target = CGPoint(x: group.anchor.x + radius * cos(angle), y: group.anchor.y + radius * sin(angle))
                let own = screen(place)
                out[place.id] = CGSize(width: target.x - own.x, height: target.y - own.y)
            }
        }
        return out
    }

    /// The live `place-card` gets its params from another lane: `CheinLane.screen` (CheinApp/CheinAppRoot.swift) hands
    /// the roam lane exactly the keys of `PlaceCardPlace.Key` (`L03RootParams.placeCardKeys`), and the card reads them
    /// with `PlaceCardPlace(params:)`.
    static let placeCardTakesParams = true

    /// `PlaceCardPlace.Key` (L03RoamLive/PlaceCardModel.swift); lanes cannot import that module.
    enum PlaceCardKey {
        static let name = "name"
        static let latitude = "lat"
        static let longitude = "lng"
        static let address = "addr"
        static let photo = "photo"
        static let poi = "poi"
    }

    /// What `PlaceCardPlace(params:)` accepts: a name after trimming and a coordinate with neither part 0. A place it
    /// would refuse gets no link, so a tap never opens 没有这个地点.
    static func placeCardCan(name: String, latitude: Double, longitude: Double) -> Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && latitude.isFinite && longitude.isFinite && latitude != 0 && longitude != 0
            && abs(latitude) <= 90 && abs(longitude) <= 180
    }

    /// Where a card leads: events open `activity-detail`; shops and places open the live `place-card` with the city
    /// node id as `poi` (the map reads every shop and place from `api/city/nodes`, `L02LiveMapPoint.id` = `poiId`).
    /// Nothing the page can show: the card is no button.
    static func destination(_ place: L02SMPlace, placeCard: Bool = L02SMLogic.placeCardTakesParams) -> L02SMDestination? {
        let serverID = place.serverID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !serverID.isEmpty else { return nil }
        switch place.kind {
        case .event:
            return .event(serverID)
        case .shop, .place:
            guard placeCard, placeCardCan(name: place.name, latitude: place.latitude, longitude: place.longitude),
                  let poi = Int(serverID), poi > 0 else { return nil }
            var params = [
                PlaceCardKey.name: place.name.trimmingCharacters(in: .whitespacesAndNewlines),
                PlaceCardKey.latitude: String(place.latitude), PlaceCardKey.longitude: String(place.longitude),
                PlaceCardKey.poi: String(poi)
            ]
            let address = place.address.trimmingCharacters(in: .whitespacesAndNewlines)
            if !address.isEmpty { params[PlaceCardKey.address] = address }
            if let cover = place.cover?.trimmingCharacters(in: .whitespacesAndNewlines), cover.hasPrefix("https://"),
               URL(string: cover)?.scheme == "https" {
                params[PlaceCardKey.photo] = cover
            }
            return .placeCard(params)
        }
    }

    /// The card's time row, only from what the server sent.
    static func time(_ place: L02SMPlace) -> String? {
        switch (place.start.isEmpty, place.end.isEmpty) {
        case (false, false): return place.start == place.end ? place.start : "\(place.start) - \(place.end)"
        case (false, true): return place.start
        case (true, false): return place.end
        case (true, true): return nil
        }
    }

    /// The live query of the map: keyword, 筛选 (date, price, 品类, 探索标签, 城市角色) and the area to search.
    @MainActor
    static func query(keyword: String, filter: L02Filter, city: String, area: L02LiveArea?, nearMe: Bool) -> L02LiveSearchQuery {
        var query = L02Live.query(keyword: keyword, categoryID: nil, filter: filter)
        query.merchantCategory = filter.category.trimmingCharacters(in: .whitespacesAndNewlines)
        query.tag = filter.tag.trimmingCharacters(in: .whitespacesAndNewlines)
        query.cityRole = filter.role.trimmingCharacters(in: .whitespacesAndNewlines)
        query.city = city.trimmingCharacters(in: .whitespacesAndNewlines)
        query.area = area
        query.nearMe = area == nil && nearMe
        return query
    }

    /// A failure the adapter marks as no connection.
    static func offline(_ message: String) -> Bool { message == "offline" }

    /// 20 km around a city centre: the radius the city search reads.
    static let cityMeters: CLLocationDistance = 16_000
    static let nearMeters: CLLocationDistance = 3_000
    static let minimumDelta: CLLocationDegrees = 0.008
}

/// What the page shows.
enum L02SMPhase: Equatable {
    case loading
    case ready
    case empty
    case failed
    /// No connection and nothing kept to show.
    case offline
}

/// Scripted results for the host states `search-map@live` and `@live-empty`; never built in Release.
struct L02SMScript {
    let zh: [L02LiveMapPoint]
    let en: [L02LiveMapPoint]
    let samples: [String: String]
    let centre: L02LiveArea

    func map(_ lang: CheinLang) -> L02LiveMap {
        L02LiveMap(points: lang == .en ? en : zh, centre: centre)
    }
}

/// `place-card` params as a sheet item.
private struct L02SMPlaceCard: Identifiable {
    let id = UUID()
    let params: [String: String]
}

private enum L02SMCopy {
    static let copied = CheinCopy(zh: "地址已复制", en: "Address copied")
    static let appleMaps = CheinCopy(zh: "苹果地图", en: "Apple Maps")
    static let copyAddress = CheinCopy(zh: "复制地址", en: "Copy address")
    static let event = CheinCopy(zh: "活动节点", en: "Event stops")
    static let shop = CheinCopy(zh: "商家据点", en: "Merchant bases")
    static let place = CheinCopy(zh: "城市据点", en: "City spots")
    static let offline = CheinCopy(zh: "网络异常，请稍后重试", en: "Network error. Please try again later.")

    static func label(_ kind: L02SMPlace.Kind) -> CheinCopy {
        switch kind {
        case .event: return event
        case .shop: return shop
        case .place: return place
        }
    }
}

struct L02SearchMapLive: View {
    /// Host states only (no live data registered); nil reads the server.
    let script: L02SMScript?
    @EnvironmentObject private var session: L02Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.openURL) private var openURL
    @AppStorage("homeIndex.manualCity") private var manualCity = ""

    @State private var phase: L02SMPhase = .loading
    @State private var places: [L02SMPlace] = []
    /// A re-read failed without connection while the last results stay on the map.
    @State private var offlineKept = false
    @State private var centre: L02LiveArea?
    @State private var hasMore = false
    @State private var page = 1
    @State private var loadingMore = false
    @State private var moreFailed = false
    @State private var query = ""
    @State private var word = ""
    @State private var area: L02LiveArea?
    @State private var nearMe = false
    @State private var token = 0
    @State private var layer = 0
    @State private var selectedID: String?
    @State private var listID: String?
    @State private var showList = false
    @State private var showFilter = false
    @State private var address: L02SMPlace?
    @State private var placeCard: L02SMPlaceCard?
    @State private var position: MapCameraPosition = .automatic
    @State private var camera: MKCoordinateRegion?
    @State private var searched: MKCoordinateRegion?
    /// The app moved the camera after a search: the next settled region becomes `searched`.
    @State private var settling = false
    @State private var showArea = false
    @State private var searchingArea = false
    @State private var showsMe = false
    @State private var denied = false
    @State private var locating = false
    @State private var retrying = false
    @State private var dropToken = 0
    @State private var layerTaps = 0
    @State private var areaTaps = 0
    @State private var areaDone = 0
    @State private var captionTaps = 0
    @State private var cardTurns = 0
    @Namespace private var layerLens

    private var shown: [L02SMPlace] { L02SMLogic.visible(places, layer: layer) }
    private var motion: Animation? { reduceMotion ? nil : CheinMotion.sheet }

    var body: some View {
        ZStack {
            mapLayer
            chrome
            sheets
        }
        .animation(reduceMotion ? nil : CheinMotion.pop, value: showArea)
        .animation(reduceMotion ? nil : CheinMotion.glass, value: phase)
        .l02Screen()
        .cheinHaptic(.selection, trigger: layerTaps)
        .cheinHaptic(.selection, trigger: cardTurns)
        .background { placeCardHost }
        .task {
            showsMe = script == nil && (L02Live.data?.l02LocationAllowed ?? false)
            await load(moveCamera: true)
        }
        .onChange(of: listID) { _, id in
            // Turning the cards centres the card's pin.
            guard showList, let id, let place = places.first(where: { $0.id == id }) else { return }
            cardTurns += 1
            focus(on: place)
        }
    }

    // MARK: map

    private var mapLayer: some View {
        GeometryReader { geo in
            let offsets = L02SMLogic.offsets(shown, span: camera?.span, size: geo.size)
            Map(position: $position, interactionModes: [.pan, .zoom]) {
                ForEach(Array(shown.enumerated()), id: \.element.id) { index, place in
                    Annotation(place.name, coordinate: place.coordinate, anchor: .bottom) {
                        pin(place, index: index)
                            .offset(offsets[place.id] ?? .zero)
                    }
                    .annotationTitles(.hidden)
                }
                if showsMe {
                    UserAnnotation()
                }
            }
            // QA-184 (player side always dark): the muted dark street map, without the map's own places.
            .mapStyle(.standard(emphasis: .muted, pointsOfInterest: .excludingAll))
            .environment(\.colorScheme, .dark)
            .onMapCameraChange(frequency: .onEnd) { context in
                camera = context.region
                let next = L02SMLogic.settle(byUser: position.positionedByUser, settling: settling, searched: searched, now: context.region)
                searched = next.searched
                settling = next.settling
                if next.showsArea, phase == .ready || phase == .empty, script == nil, !showArea {
                    showArea = true
                }
            }
            .accessibilityElement(children: .contain)
        }
        .ignoresSafeArea()
    }

    private func pin(_ place: L02SMPlace, index: Int) -> some View {
        G1DMapPin(
            merchant: place.kind == .shop,
            selected: selectedID == place.id,
            index: index,
            stagger: L02MCTiming.drop,
            token: dropToken,
            label: "\(L02SMCopy.label(place.kind).l02(lang))：\(place.name)",
            symbol: place.kind == .place ? "mappin" : nil
        ) {
            select(place)
        }
    }

    // MARK: chrome

    private var chrome: some View {
        VStack(spacing: CheinRadius.s) {
            topBar
            if offlineKept {
                offlineBanner
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
            if showArea {
                areaButton
                    .transition(.scale(scale: 0.6).combined(with: .opacity))
            }
            Spacer(minLength: 0)
            bottomControls
        }
        .overlay(alignment: .topTrailing) {
            layers
                .padding(.trailing, CheinRadius.s)
                .padding(.top, CheinHit.minimum + CheinSpace.fieldHeight + (offlineKept ? CheinSpace.rowHeight + CheinRadius.s : 0))
        }
    }

    private var topBar: some View {
        HStack(spacing: CheinRadius.xs) {
            L02Back { session.pop() }
                .background(.ultraThinMaterial, in: Circle())
                .accessibilityLabel(Text(L02Copy.back.l02(lang)))
            HStack(spacing: CheinRadius.xs - 2) {
                Image(systemName: "magnifyingglass")
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .accessibilityHidden(true)
                TextField(
                    "",
                    text: $query,
                    prompt: Text(L02MCCopy.mapSearch.l02(lang)).foregroundStyle(CheinColor.textSecondary)
                )
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textPrimary)
                    .tint(CheinColor.accent)
                    .submitLabel(.search)
                    .onSubmit(runSearch)
                    .accessibilityLabel(Text(L02MCCopy.mapSearchLabel.l02(lang)))
            }
            .padding(.horizontal, CheinRadius.s + 2)
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum + 2)
            // zzz-a1-1219f.js `.mtop .searchf{background:rgba(118,104,88,.32)}` over the blur.
            .background(CheinPaper.searchFillDeep, in: Capsule())
            .background(.ultraThinMaterial, in: Capsule())
            .overlay(Capsule().stroke(CheinColor.separator, lineWidth: 0.5))
            L02IconButton(system: "line.3.horizontal.decrease", label: L02MCCopy.filterMap, haptic: .light) {
                showFilter = true
            }
            .background(.ultraThinMaterial, in: Circle())
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.xs - 2)
    }

    /// `P.ui.offline()` with 重试连接: a re-read failed without connection; the last results stay.
    private var offlineBanner: some View {
        HStack(spacing: CheinRadius.xs) {
            Image(systemName: "wifi.slash")
                .font(.chein(.subhead))
                .accessibilityHidden(true)
            Text(L02Copy.offline.l02(lang))
                .font(.chein(.footnote))
                .l02Wrap()
                .frame(maxWidth: .infinity, alignment: .leading)
            pill(L02MCCopy.retryConn.l02(lang), busy: phase == .loading, small: true) {
                Task { @MainActor in await load(moveCamera: false) }
            }
        }
        .foregroundStyle(CheinColor.destructive)
        .padding(.leading, CheinRadius.s + 2)
        .padding(.trailing, CheinRadius.xs / 2)
        .padding(.vertical, CheinRadius.xs / 2)
        .frame(minHeight: CheinSpace.rowHeight)
        .background {
            ZStack {
                CheinRadius.continuous(CheinRadius.s).fill(.ultraThinMaterial)
                CheinRadius.continuous(CheinRadius.s).fill(CheinColor.destructive.opacity(0.14))
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .contain)
    }

    private var areaButton: some View {
        Button(action: searchArea) {
            HStack(spacing: CheinRadius.xs - 2) {
                if searchingArea {
                    ProgressView()
                        .controlSize(.mini)
                        .tint(CheinColor.primaryText)
                } else {
                    Image(systemName: "magnifyingglass")
                        .accessibilityHidden(true)
                }
                Text((searchingArea ? L02MCCopy.searching : L02MCCopy.searchArea).l02(lang))
                    .lineLimit(1)
            }
            .font(.chein(.footnote, weight: .semibold))
            .foregroundStyle(CheinColor.primaryText)
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinSpace.sectionTop + CheinRadius.xs - 2)
            .background(CheinColor.primaryFill, in: Capsule())
            .shadow(color: CheinColor.ground.opacity(0.35), radius: CheinRadius.s, y: CheinRadius.xs - 2)
            .frame(minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L02PressStyle())
        .cheinHaptic(.medium, trigger: areaTaps)
        .cheinHaptic(.success, trigger: areaDone)
    }

    private var layers: some View {
        let titles = [L02Copy.all, L02Copy.events, L02Copy.shops]
        return VStack(spacing: 2) {
            ForEach(Array(titles.enumerated()), id: \.offset) { index, title in
                Button {
                    guard layer != index else { return }
                    layerTaps += 1
                    withAnimation(reduceMotion ? nil : CheinMotion.pop) { layer = index }
                    selectedID = L02SMLogic.selection(selectedID, in: L02SMLogic.visible(places, layer: index))
                } label: {
                    Text(title.l02(lang))
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(layer == index ? CheinColor.textPrimary : CheinColor.textSecondary)
                        .lineLimit(1)
                        .padding(.horizontal, CheinRadius.s - 2)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum - CheinRadius.xs)
                        .background {
                            if layer == index {
                                CheinRadius.continuous(CheinRadius.s)
                                    .fill(CheinColor.secondaryFill)
                                    .matchedGeometryEffect(id: "lens", in: layerLens)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(L02PressStyle(scale: 0.94))
                .accessibilityAddTraits(layer == index ? [.isSelected, .isButton] : .isButton)
            }
        }
        .padding(3)
        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.s))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(L02MCCopy.layers.l02(lang)))
    }

    private var bottomControls: some View {
        VStack(spacing: CheinRadius.s) {
            if denied {
                permissionCard
            } else {
                HStack {
                    Spacer(minLength: 0)
                    locateButton
                }
            }
            caption
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinSpace.side)
    }

    private var locateButton: some View {
        ZStack {
            if locating {
                ProgressView()
                    .controlSize(.small)
                    .tint(CheinColor.textPrimary)
                    .frame(width: CheinSpace.cta - 4, height: CheinSpace.cta - 4)
                    .accessibilityLabel(Text(L02MCCopy.locating.l02(lang)))
            } else {
                L02IconButton(system: "location", label: L02MCCopy.locate, haptic: .light, action: locate)
                    .frame(width: CheinSpace.cta - 4, height: CheinSpace.cta - 4)
            }
        }
        .background(.ultraThinMaterial, in: Circle())
    }

    /// search.js `locerr`: 定位权限未开启 and 去设置, which opens this app's page in Settings.
    private var permissionCard: some View {
        HStack(spacing: CheinRadius.s - 2) {
            Image(systemName: "mappin")
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .accessibilityHidden(true)
            Text(L02MCCopy.permOff.l02(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textPrimary)
                .l02Wrap()
                .frame(maxWidth: .infinity, alignment: .leading)
            L02MCSmallPill(title: L02Copy.settings.l02(lang), primary: true, action: openSettings)
                .accessibilityLabel(Text(L02MCCopy.permAccess.l02(lang)))
        }
        .padding(.leading, CheinSpace.side)
        .padding(.trailing, CheinRadius.s)
        .padding(.vertical, CheinRadius.xs / 2)
        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.card))
        .l02Rise()
    }

    private var caption: some View {
        Button(action: captionTap) {
            HStack(spacing: CheinRadius.xs) {
                captionContent
            }
            .font(.chein(.subhead, weight: .semibold))
            .foregroundStyle(failedPhase && !retrying ? CheinColor.destructive : CheinColor.textPrimary)
            .lineLimit(2)
            .multilineTextAlignment(.center)
            .padding(.horizontal, CheinSpace.side + 4)
            .padding(.vertical, CheinRadius.xs)
            .frame(minHeight: CheinSpace.cta - 4)
            .background(.ultraThinMaterial, in: Capsule())
            .overlay(Capsule().stroke(CheinColor.textTertiary, lineWidth: 0.5))
            .contentShape(Capsule())
        }
        .buttonStyle(L02PressStyle())
        .cheinHaptic(.light, trigger: captionTaps)
        .accessibilityLabel(Text(failedPhase ? captionText : L02MCCopy.openList.l02(lang)))
        .accessibilityValue(Text(failedPhase ? "" : captionText))
    }

    private var failedPhase: Bool { phase == .failed || phase == .offline }

    @ViewBuilder
    private var captionContent: some View {
        if retrying || phase == .loading {
            ProgressView().controlSize(.small).tint(CheinColor.textPrimary)
            Text(captionText)
        } else if failedPhase {
            Image(systemName: phase == .offline ? "wifi.slash" : "exclamationmark.triangle.fill")
                .font(.chein(.footnote))
                .accessibilityHidden(true)
            Text(captionText)
        } else {
            Text(captionText)
        }
    }

    private var captionText: String {
        if retrying { return L02MCCopy.retrying.l02(lang) }
        switch phase {
        case .loading: return L02MCCopy.nearby.l02(lang)
        case .failed: return L02MCCopy.loadFailTap.l02(lang)
        case .offline: return L02SMCopy.offline.l02(lang)
        case .empty: return L02MCCopy.emptyArea.l02(lang)
        case .ready: return CheinCopy(zh: "查看全部 \(places.count) 个结果", en: "View all \(places.count) results").l02(lang)
        }
    }

    // MARK: sheets

    /// Each layer presents the next one from inside itself, so a sheet opened over another stacks.
    @ViewBuilder
    private var sheets: some View {
        if showList {
            L02MCSheet(title: listTitle, detent: .full, onClose: { showList = false }) {
                listBody.overlay { pinLayer }
            }
        } else {
            pinLayer
        }
    }

    @ViewBuilder
    private var pinLayer: some View {
        if let id = selectedID, let place = places.first(where: { $0.id == id }) {
            L02MCSheet(title: place.name, detent: .medium, onClose: { selectedID = nil }) {
                selectedBody(place).overlay { filterLayer }
            }
            .id(id)
        } else {
            filterLayer
        }
    }

    @ViewBuilder
    private var filterLayer: some View {
        if showFilter {
            L02FilterSheet(map: true, onClose: { showFilter = false }) {
                showFilter = false
                Task { @MainActor in await load(moveCamera: true) }
            }
        }
        addressLayer
    }

    @ViewBuilder
    private var addressLayer: some View {
        if let address {
            L02SMAddressSheet(place: address, onClose: { self.address = nil }) { outcome in
                session.say(outcome, lang)
            }
        }
    }

    /// The live `place-card` sheet. It presents itself from this hidden host and closes through `cheinLocalBack`.
    @ViewBuilder
    private var placeCardHost: some View {
        if let placeCard, let card = CheinRoute.view("place-card", params: placeCard.params) {
            card
                .environment(\.cheinLocalBack, { self.placeCard = nil })
                .frame(width: 0, height: 0)
                .opacity(0)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                .id(placeCard.id)
        }
    }

    private var listTitle: String {
        if phase == .ready {
            return CheinCopy(zh: "全部 \(places.count) 个结果", en: "All \(places.count) results").l02(lang)
        }
        return L02MCCopy.results.l02(lang)
    }

    @ViewBuilder
    private var listBody: some View {
        switch phase {
        case .failed:
            L02StateBox(title: L02MCCopy.loadFail.l02(lang), symbol: "exclamationmark.triangle", action: retry, actionTitle: L02Copy.retry.l02(lang))
        case .offline:
            L02StateBox(title: L02SMCopy.offline.l02(lang), symbol: "wifi.slash", action: retry, actionTitle: L02Copy.retry.l02(lang))
        case .empty:
            L02StateBox(title: L02MCCopy.emptyArea.l02(lang), detail: L02MCCopy.emptyHint.l02(lang), symbol: "mappin")
        case .loading:
            ProgressView()
                .controlSize(.large)
                .tint(CheinColor.textPrimary)
                .frame(maxWidth: .infinity)
                .frame(height: L02MCMetric.skeleton)
                .accessibilityLabel(Text(L02MCCopy.nearby.l02(lang)))
        case .ready:
            pager
        }
    }

    private var pager: some View {
        VStack(spacing: 0) {
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: CheinRadius.s) {
                    ForEach(places) { place in
                        card(place)
                            .containerRelativeFrame(.horizontal)
                            .id(place.id)
                    }
                }
                .scrollTargetLayout()
            }
            .contentMargins(.horizontal, CheinSpace.side, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $listID)
            dots
            // 加载更多 only while the server has another page; a failed page offers the retry in its place.
            if hasMore {
                pill((moreFailed ? L02MCCopy.loadFailTap : L02MCCopy.loadMore).l02(lang), busy: loadingMore, wide: true) {
                    Task { @MainActor in await loadMore() }
                }
                .padding(.horizontal, CheinSpace.side + 2)
                .padding(.top, CheinRadius.xs)
                .padding(.bottom, CheinSpace.side + 4)
            }
        }
    }

    /// `.dots`: follows the card pager; VoiceOver turns the cards with swipe up / down.
    private var dots: some View {
        let current = listID ?? places.first?.id
        let index = places.firstIndex { $0.id == current } ?? 0
        return HStack(spacing: CheinRadius.xs - 3) {
            ForEach(places) { place in
                let on = current == place.id
                Capsule()
                    .fill(on ? CheinColor.primaryFill : CheinColor.textTertiary)
                    .frame(width: on ? CheinSpace.side : CheinRadius.xs * 0.75, height: CheinRadius.xs * 0.75)
            }
        }
        .animation(reduceMotion ? nil : CheinMotion.pop, value: listID)
        .padding(.top, CheinRadius.s - 2)
        .padding(.bottom, CheinRadius.xs / 2)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(L02MCCopy.page.l02(lang)))
        .accessibilityValue(Text("\(index + 1) / \(places.count)"))
        .accessibilityAdjustableAction { direction in
            let delta: Int
            switch direction {
            case .increment: delta = 1
            case .decrement: delta = -1
            @unknown default: delta = 0
            }
            withAnimation(reduceMotion ? nil : CheinMotion.push) { listID = L02SMLogic.step(current, by: delta, in: places) }
        }
    }

    private func card(_ place: L02SMPlace) -> some View {
        var onOpen: (() -> Void)?
        if let destination = L02SMLogic.destination(place) {
            onOpen = { open(destination) }
        }
        var onAddress: (() -> Void)?
        if !place.address.isEmpty {
            onAddress = { address = place }
        }
        return L02SMCard(place: place, onOpen: onOpen, onAddress: onAddress)
    }

    @ViewBuilder
    private func selectedBody(_ place: L02SMPlace) -> some View {
        VStack(spacing: CheinRadius.xs) {
            card(place)
                .padding(.bottom, CheinRadius.xs - 2)
            if let destination = L02SMLogic.destination(place) {
                CheinButton((place.kind == .event ? L02MCCopy.eventDetail : L02MCCopy.poiDetail).l02(lang)) {
                    open(destination)
                }
            }
            if !place.topicID.isEmpty {
                CheinButton(L02MCCopy.linkedTheme.l02(lang), kind: .secondary, haptic: .light) {
                    selectedID = nil
                    session.open(CheinLink.to("topic-detail"), item: place.topicID)
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinSpace.side)
    }

    private func pill(_ title: String, busy: Bool, small: Bool = false, wide: Bool = false, action: @escaping () -> Void) -> some View {
        Button {
            guard !busy else { return }
            action()
        } label: {
            ZStack {
                Text(title)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                    .opacity(busy ? 0 : 1)
                if busy {
                    ProgressView()
                        .tint(CheinColor.textPrimary)
                        .controlSize(.small)
                }
            }
            .font(.chein(small ? .footnote : .body, weight: .semibold))
            .foregroundStyle(CheinColor.textPrimary)
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinRadius.xs / 2)
            .frame(maxWidth: wide ? .infinity : nil, minHeight: small ? CheinSpace.sectionTop + 2 : CheinSpace.cta)
            .background(CheinColor.secondaryFill, in: Capsule())
            .frame(minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L02PressStyle())
        .accessibilityLabel(Text(title))
    }

    // MARK: actions

    private func select(_ place: L02SMPlace) {
        selectedID = place.id
        listID = place.id
        focus(on: place)
    }

    private func focus(on place: L02SMPlace) {
        withAnimation(motion) {
            position = .region(L02SMLogic.region(around: place.coordinate, span: camera?.span))
        }
    }

    private func open(_ destination: L02SMDestination) {
        switch destination {
        case .event(let id):
            selectedID = nil
            showList = false
            session.open(CheinLink.to("activity-detail"), item: id)
        case .placeCard(let params):
            placeCard = L02SMPlaceCard(params: params)
        }
    }

    private func currentQuery(area: L02LiveArea?) -> L02LiveSearchQuery {
        L02SMLogic.query(keyword: word, filter: session.filter, city: manualCity, area: area, nearMe: nearMe)
    }

    /// One read of the map. `moveCamera`: fit the results (or the searched centre) afterwards.
    private func load(moveCamera: Bool) async {
        token += 1
        let current = token
        phase = .loading
        let result: CheinLoad<L02LiveMap>
        if let script {
            result = .loaded(script.map(lang))
        } else if let data = L02Live.data {
            result = await data.l02SearchMap(currentQuery(area: area))
        } else {
            result = .failed(message: "notConfigured")
        }
        guard current == token, !Task.isCancelled else { return }
        switch result {
        case .loaded(let value):
            var next = L02SMLogic.places(value)
            if let script {
                next = next.map { place in
                    var copy = place
                    copy.sample = script.samples[place.serverID] ?? ""
                    return copy
                }
            }
            places = next
            centre = value.centre ?? centre
            hasMore = value.hasMore && script == nil
            page = 1
            moreFailed = false
            offlineKept = false
            phase = next.isEmpty ? .empty : .ready
        case .empty:
            places = []
            hasMore = false
            offlineKept = false
            phase = .empty
        case .failed(let message):
            if L02SMLogic.offline(message), !places.isEmpty {
                // A failed re-read without connection keeps the last results under the 重试连接 banner.
                offlineKept = true
                phase = .ready
            } else {
                places = []
                hasMore = false
                phase = L02SMLogic.offline(message) ? .offline : .failed
            }
        case .loading:
            return
        }
        selectedID = L02SMLogic.selection(selectedID, in: places)
        listID = places.first?.id
        dropToken += 1
        if moveCamera, let region = L02SMLogic.region(places, centre: centre) {
            // If the camera does not move (the same region again), what it shows now stays what was searched.
            settling = true
            searched = camera
            withAnimation(motion) { position = .region(region) }
        } else if let camera {
            searched = camera
        }
        showArea = false
    }

    private func loadMore() async {
        guard hasMore, !loadingMore, script == nil, let data = L02Live.data else { return }
        loadingMore = true
        let current = token
        let next = page + 1
        // The same search around the same centre the first page read.
        let result = await data.l02SearchMapMore(currentQuery(area: area ?? centre), page: next)
        loadingMore = false
        guard current == token else { return }
        switch result {
        case .loaded(let value):
            places = L02SMLogic.appending(L02SMLogic.places(value), to: places)
            page = next
            hasMore = value.hasMore
            moreFailed = false
        case .empty:
            hasMore = false
            moreFailed = false
        case .failed:
            moreFailed = true
        case .loading:
            break
        }
    }

    private func retry() {
        Task { @MainActor in await load(moveCamera: true) }
    }

    private func captionTap() {
        captionTaps += 1
        if failedPhase {
            guard !retrying else { return }
            retrying = true
            Task { @MainActor in
                await load(moveCamera: true)
                retrying = false
            }
        } else if phase != .loading {
            listID = selectedID ?? places.first?.id
            showList = true
        }
    }

    /// 搜索这片区域: the same search around the centre of the map as it is now.
    private func searchArea() {
        guard !searchingArea, let camera else { return }
        areaTaps += 1
        searchingArea = true
        area = L02LiveArea(latitude: camera.center.latitude, longitude: camera.center.longitude)
        nearMe = false
        Task { @MainActor in
            await load(moveCamera: false)
            searchingArea = false
            showArea = false
            if phase == .ready || phase == .empty {
                areaDone += 1
                // zz-discover.js: the count of the area's results.
                let count = places.count
                session.say(CheinCopy(zh: "这片区域有 \(count) 个结果", en: "This area has \(count) results"), lang)
            }
        }
    }

    private func runSearch() {
        word = query.trimmingCharacters(in: .whitespacesAndNewlines)
        session.say(word.isEmpty ? L02MCCopy.showAll : CheinCopy(zh: "搜索「\(word)」", en: "Search “\(word)”"), lang)
        Task { @MainActor in await load(moveCamera: true) }
    }

    /// 定位: asks for location only from this tap; the fix becomes the search centre and the system dot shows.
    private func locate() {
        guard !locating else { return }
        if script != nil {
            withAnimation(motion) { position = .region(L02SMLogic.region(around: L02SMShanghai.centre, span: nil)) }
            return
        }
        guard let data = L02Live.data else { return }
        locating = true
        Task { @MainActor in
            let answer = await data.l02Locate()
            locating = false
            switch answer {
            case .located(let fix):
                denied = false
                showsMe = true
                nearMe = true
                area = nil
                let point = CLLocationCoordinate2D(latitude: fix.latitude, longitude: fix.longitude)
                settling = true
                searched = camera
                withAnimation(motion) { position = .region(L02SMLogic.region(around: point, span: nil)) }
                await load(moveCamera: false)
            case .denied:
                showsMe = false
                denied = true
            case .failed:
                session.say(L02MCCopy.locateFail, lang)
            }
        }
    }

    private func openSettings() {
        #if os(iOS)
        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
        #endif
    }
}

/// The scripted states' city centre (人民广场).
private enum L02SMShanghai {
    static let centre = CLLocationCoordinate2D(latitude: 31.2304, longitude: 121.4737)
}

// MARK: - Card (H.actItem)

/// H.actItem with live values: the server's picture or the shared placeholder, the kind and tags, the name, the
/// linked-route note, the address (opens the address sheet; no address, no button) and the time when there is one.
/// Without a page to open, the card is no button.
private struct L02SMCard: View {
    let place: L02SMPlace
    let onOpen: (() -> Void)?
    let onAddress: (() -> Void)?
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            opener { picture }
            VStack(alignment: .leading, spacing: 0) {
                opener {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(place.name)
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .l02Wrap()
                            .multilineTextAlignment(.leading)
                        if !place.topicID.isEmpty {
                            Text(L02MCCopy.linkedRoute.l02(lang))
                                .font(.chein(.caption))
                                .foregroundStyle(CheinColor.accent)
                                .l02Wrap()
                                .padding(.top, CheinRadius.xs / 2)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                if let onAddress {
                    Button(action: onAddress) {
                        meta("mappin", place.address)
                            .frame(minHeight: CheinHit.minimum)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(L02PressStyle(scale: 0.98))
                    .accessibilityHint(Text(CheinCopy(zh: "在地图中打开", en: "Open in map").l02(lang)))
                }
                if let time = L02SMLogic.time(place) {
                    meta("clock", time)
                }
            }
            .padding(.horizontal, CheinRadius.s + 2)
            .padding(.top, CheinRadius.s)
            .padding(.bottom, CheinRadius.s + 2)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .clipShape(CheinRadius.continuous(CheinRadius.m))
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder
    private func opener<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        if let onOpen {
            Button(action: onOpen) { content().contentShape(Rectangle()) }
                .buttonStyle(L02PressStyle(scale: 0.98))
        } else {
            content()
        }
    }

    private var picture: some View {
        ZStack(alignment: .topLeading) {
            L02LivePicture(url: place.cover, fallback: place.sample, title: place.name)
                .accessibilityHidden(true)
            chip(L02SMCopy.label(place.kind).l02(lang))
                .padding(CheinRadius.s - 2)
            HStack(spacing: CheinRadius.xs - 2) {
                ForEach(place.tags, id: \.self) { tag in chip(tag) }
            }
            .padding(CheinRadius.s - 2)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
        }
        .frame(maxWidth: .infinity)
        .frame(height: L02MCMetric.picture)
        .clipped()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(([L02SMCopy.label(place.kind).l02(lang), place.name] + place.tags).joined(separator: "，")))
    }

    /// `.chip`: 500 12 pt, 3 × 9 pt, white 12 % pill over the picture.
    private func chip(_ text: String) -> some View {
        Text(text)
            .font(.chein(.caption, weight: .medium))
            .foregroundStyle(CheinColor.textPrimary)
            .lineLimit(1)
            .padding(.horizontal, CheinRadius.xs + 1)
            .padding(.vertical, CheinRadius.xs / 2 - 1)
            .background(.ultraThinMaterial, in: Capsule())
    }

    private func meta(_ icon: String, _ text: String) -> some View {
        HStack(spacing: CheinRadius.xs - 2) {
            Image(systemName: icon)
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .accessibilityHidden(true)
            Text(text)
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .l02Wrap()
                .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
        }
        .padding(.top, CheinRadius.xs)
    }
}

// MARK: - Address sheet (00-shared.js `hs-addr`)

/// `hs-addr` with live values (no small map in the sheet, ui-3 12-24): the place as title, the address, then 苹果地图 (opens
/// Apple Maps at the place with `MKMapItem`) and 复制地址 (the real address on the pasteboard; 地址已复制 only after
/// the pasteboard holds it). Only opened for a place with an address.
private struct L02SMAddressSheet: View {
    let place: L02SMPlace
    let onClose: () -> Void
    let onOutcome: (CheinCopy) -> Void
    @Environment(\.cheinLang) private var lang
    @State private var taps = 0
    @State private var copied = 0

    var body: some View {
        L02MCSheet(title: place.name, detent: .medium, onClose: onClose) {
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs / 2) {
                    Image(systemName: "mappin")
                        .font(.chein(.caption))
                        .accessibilityHidden(true)
                    Text(place.address)
                        .l02Wrap()
                        .textSelection(.enabled)
                }
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                VStack(spacing: 0) {
                    cell("map", L02SMCopy.appleMaps, action: openMaps)
                    cell("doc.on.doc", L02SMCopy.copyAddress, action: copy)
                }
                .padding(.vertical, CheinRadius.xs - 2)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            }
            .padding(.horizontal, CheinSpace.side + 2)
        }
        .cheinHaptic(.light, trigger: taps)
        .cheinHaptic(.success, trigger: copied)
    }

    private func openMaps() {
        let item = MKMapItem(placemark: MKPlacemark(coordinate: place.coordinate))
        item.name = place.name
        item.openInMaps(launchOptions: nil)
    }

    private func copy() {
        #if os(iOS)
        UIPasteboard.general.string = place.address
        if UIPasteboard.general.string == place.address {
            copied += 1
            onOutcome(L02SMCopy.copied)
        }
        #endif
    }

    private func cell(_ icon: String, _ title: CheinCopy, action: @escaping () -> Void) -> some View {
        Button {
            taps += 1
            action()
        } label: {
            HStack(spacing: CheinSpace.side) {
                Image(systemName: icon)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinSpace.titleToContent + CheinSpace.side, height: CheinSpace.titleToContent + CheinSpace.side)
                    .background(CheinColor.textPrimary.opacity(0.08), in: Circle())
                    .accessibilityHidden(true)
                Text(title.l02(lang))
                    .font(.chein(.body, weight: .medium))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l02Wrap()
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, CheinSpace.side + 2)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(L02PressStyle(scale: 0.97))
    }
}

#if DEBUG
// MARK: - Host states (CheinHost pictures only)

extension L02SMScript {
    /// `search-map@live` and `@live-empty`: scripted places around 人民广场, Shanghai (GCJ-02), zh and en.
    static func state(_ state: String) -> L02SMScript? {
        let centre = L02LiveArea(latitude: 31.2304, longitude: 121.4737)
        switch state {
        case "live":
            return L02SMScript(zh: zhPlaces, en: enPlaces, samples: samples, centre: centre)
        case "live-empty":
            return L02SMScript(zh: [], en: [], samples: [:], centre: centre)
        default:
            return nil
        }
    }

    private static let samples: [String: String] = [
        "1201": L02Pic.mapPoint("a1"),
        "1202": L02Pic.mapPoint("a2"),
        "1203": L02Pic.mapPoint("a3"),
        "3301": L02Pic.mapPoint("m1"),
        "4410": L02Pic.topic("t2")
    ]

    private static let zhPlaces: [L02LiveMapPoint] = [
        L02LiveMapPoint(id: "1201", merchant: false, name: "外滩夜行", tags: ["夜游", "城市定向"], address: "黄浦区中山东一路 外滩观景平台",
                        start: "12月27日 19:30", end: "22:00", latitude: 31.2397, longitude: 121.4905, topicID: "t1"),
        L02LiveMapPoint(id: "1202", merchant: false, name: "武康路光影漫步", tags: ["摄影"], address: "徐汇区武康路 393 号",
                        start: "12月28日 14:00", end: "17:00", latitude: 31.2079, longitude: 121.4398),
        L02LiveMapPoint(id: "1203", merchant: false, name: "豫园寻宝", tags: ["亲子", "寻物"], address: "黄浦区豫园路 85 号",
                        start: "12月29日 10:00", end: "16:00", latitude: 31.2272, longitude: 121.4921),
        L02LiveMapPoint(id: "3301", merchant: true, name: "河畔咖啡", tags: ["咖啡"], address: "静安区南苏州路 1247 号",
                        latitude: 31.2446, longitude: 121.4589),
        L02LiveMapPoint(id: "4410", merchant: false, name: "苏州河华东政法步道", tags: ["步行"], address: "长宁区万航渡路 1575 号",
                        latitude: 31.2283, longitude: 121.4257, place: true)
    ]

    private static let enPlaces: [L02LiveMapPoint] = [
        L02LiveMapPoint(id: "1201", merchant: false, name: "Bund Night Walk", tags: ["Night tours", "Orienteering"],
                        address: "Bund viewing deck, Zhongshan East 1st Road, Huangpu", start: "Dec 27 19:30", end: "22:00",
                        latitude: 31.2397, longitude: 121.4905, topicID: "t1"),
        L02LiveMapPoint(id: "1202", merchant: false, name: "Wukang Road Light Walk", tags: ["Photography"],
                        address: "393 Wukang Road, Xuhui", start: "Dec 28 14:00", end: "17:00", latitude: 31.2079, longitude: 121.4398),
        L02LiveMapPoint(id: "1203", merchant: false, name: "Yuyuan Treasure Hunt", tags: ["Family", "Scavenger hunt"],
                        address: "85 Yuyuan Road, Huangpu", start: "Dec 29 10:00", end: "16:00", latitude: 31.2272, longitude: 121.4921),
        L02LiveMapPoint(id: "3301", merchant: true, name: "Riverside Coffee", tags: ["Coffee"], address: "1247 South Suzhou Road, Jing'an",
                        latitude: 31.2446, longitude: 121.4589),
        L02LiveMapPoint(id: "4410", merchant: false, name: "Suzhou Creek Campus Path", tags: ["Walking"],
                        address: "1575 Wanhangdu Road, Changning", latitude: 31.2283, longitude: 121.4257, place: true)
    ]
}
#endif
