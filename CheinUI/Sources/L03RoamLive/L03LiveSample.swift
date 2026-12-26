import Foundation
import SwiftUI
import CheinDesign
import CheinRoute

/// Every live read of this lane goes through here: the provider the app registered, or (DEBUG only, the `@live`
/// picture states) the scripted one installed by `L03LiveSampleRoot`.
@MainActor func l03Live<T>(_ type: T.Type) -> T? {
    #if DEBUG
    if let scripted = L03LiveSampleStore.providers[ObjectIdentifier(type)] as? T { return scripted }
    #endif
    return CheinData.resolve(type)
}

#if DEBUG
/// The scripted providers of a `<page>@live` state. Empty outside it; never used in Release.
enum L03LiveSampleStore {
    nonisolated(unsafe) static var providers: [ObjectIdentifier: Any] = [:]

    static func install<T>(_ type: T.Type, _ provider: T) { providers[ObjectIdentifier(type)] = provider }
    /// The page opens at its last part (`poi-detail@live-review`).
    nonisolated(unsafe) static var opensAtEnd = false

    static func reset() {
        providers.removeAll()
        opensAtEnd = false
    }
}

/// `roam-session@live`, `poi-detail@live`, `place-card@live` (PAGE-STANDARD "Pictures for 27"): the live page of the
/// signed-in app with scripted, real-looking answers (public places, no player data). CheinHost and previews only.
@MainActor struct L03LiveSampleRoot: View {
    let pageID: String
    let params: [String: String]

    /// `poi-detail@live-shop`: opened by a shop id whose shop has no place (std-poi-parts-1224, part 5).
    let shop: Bool

    /// `review`: `poi-detail@live-review`, the review list answers one made-up review (std-poi-parts-1224).
    /// `route`: `@live-route` (#1057).
    init(pageID: String, params: [String: String], route: Bool = false, review: Bool = false, shop: Bool = false, oneStop: Bool = false) {
        self.pageID = pageID
        self.params = params
        self.shop = shop
        L03LiveSampleStore.reset()
        L03LiveSampleStore.opensAtEnd = review
        L03LiveSampleStore.install(L03RoamWalkData.self, L03LiveSampleWalk(route: route ? L03LiveSampleData.route : nil) as L03RoamWalkData)
        L03LiveSampleStore.install(L03PlaceDetailData.self, L03PlaceDetailLive(read: { id in
            try? await Task.sleep(nanoseconds: 400_000_000)
            return id == L03LiveSampleData.place.id ? .loaded(L03LiveSampleData.place) : .notFound
        }, shop: { _ in
            // A public shop without a place, answering after the skeleton.
            try? await Task.sleep(nanoseconds: 600_000_000)
            return .shopOnly(L03LiveSampleData.shop)
        }) as L03PlaceDetailData)
        // std-poi-detail-1223: the merchant, 我的进度 and reviews answer after the node, so each part loads while empty.
        L03LiveSampleStore.install(L03PlaceDetailParts.self, L03LiveSampleParts(review: review) as L03PlaceDetailParts)
        L03LiveSampleStore.install(PlaceCardFavouriteData.self, PlaceCardFavouriteLive(available: { true }, toggle: { _ in
            try? await Task.sleep(nanoseconds: 300_000_000)
            return true
        }) as PlaceCardFavouriteData)
        // `roam-nearby@live`: only there, so the other `@live` pages keep reading as before.
        if pageID == "roam-nearby" { L03LiveSampleStore.install(L03RoamLiveData.self, L03LiveSampleNearby() as L03RoamLiveData) }
        // `official-route@live` / `@live-one-stop`: the route's own stops; one located stop draws no line.
        if pageID == "official-route" {
            L03LiveSampleStore.install(L03RoamLiveData.self, L03LiveSampleNearby(stops: oneStop ? 1 : 3) as L03RoamLiveData)
        }
        // 谁来过 answers well after the card is up: the row must load while it is still empty.
        L03LiveSampleStore.install(PlaceCardVisitorsData.self, PlaceCardVisitorsLive { _ in
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            return PlaceCardVisitors(faces: [], total: 12, names: ["阿柚", "林野", "小满"])
        } as PlaceCardVisitorsData)
    }

    var body: some View {
        L03Root(pageID: pageID, state: "normal", params: liveParams)
    }

    private var liveParams: [String: String] {
        switch pageID {
        case "poi-detail": return shop ? ["merchantId": L03LiveSampleData.shopID] : ["id": L03LiveSampleData.poiID]
        case "place-card": return L03LiveSampleData.placeCardParams
        case "official-route": return ["id": "61"]
        default: return params
        }
    }
}

enum L03LiveSampleData {
    static let poiID = "3102"
    static let shopID = "7702"
    /// A made-up public shop without a place (`poi-detail@live-shop`).
    static let shop = L03LiveMerchant(
        id: 7702, name: "河岸面包房", business: .open, hours: "08:00–19:00", cityRole: nil, tags: ["面包"],
        categories: ["面包", "咖啡"], charge: .unknown, address: "南苏州路 210 号", photos: [], storyTitle: nil,
        story: "清晨六点开炉，靠窗有四个位置。", featuredName: nil, featured: .nothing
    )

    static let place = L03LivePlaceDetail(
        id: 3102, name: "苏州河书店", merchantName: "苏州河书店", address: "北苏州路 470 号",
        description: "河边的老仓库改成的书店，二楼靠窗能看到外白渡桥。", tags: ["书店", "咖啡"],
        challengeTitle: "找到二楼的河景窗", completed: false, pendingRedeem: false, favourited: false,
        rating: "4.7", latitude: 31.24205, longitude: 121.48455, merchantID: 3102,
        checkIn: L03CheckInRule(method: .plain, photoFirst: false, question: nil, options: [], photoNote: nil, radiusMeters: 50)
    )

    static let placeCardParams: [String: String] = [
        PlaceCardPlace.Key.name: "外白渡桥北堍",
        PlaceCardPlace.Key.subtitle: "集合点 · 上海虹口",
        PlaceCardPlace.Key.latitude: "31.24310",
        PlaceCardPlace.Key.longitude: "121.48660",
        PlaceCardPlace.Key.address: "黄浦路与大名路路口",
        PlaceCardPlace.Key.opening: "全天",
        PlaceCardPlace.Key.poi: "3101",
        PlaceCardPlace.Key.favourited: "0",
        PlaceCardPlace.Key.roam: "88021"
    ]

    /// `roam-session@live-route`: an official route over public landmarks the sample walk passes.
    static let route = L03WalkRoute(id: "9001", name: "外滩到苏州河", stops: [
        L03WalkRoute.Stop(name: "外滩源", point: L03WalkPoint(latitude: 31.24060, longitude: 121.48780)),
        L03WalkRoute.Stop(name: "外白渡桥", point: L03WalkPoint(latitude: 31.24310, longitude: 121.48660)),
        L03WalkRoute.Stop(name: "苏州河书店", point: L03WalkPoint(latitude: 31.24205, longitude: 121.48455))
    ])

    /// A walk along the Bund towards Suzhou Creek: public streets only.
    static let track: [L03WalkPoint] = [
        (31.23525, 121.48533), (31.23610, 121.48590), (31.23755, 121.48640), (31.23890, 121.48662),
        (31.24030, 121.48690), (31.24140, 121.48610)
    ].map { L03WalkPoint(latitude: $0.0, longitude: $0.1) }
}

/// `roam-nearby@live`: one made-up team and public places around the Bund; the places answer after the team.
@MainActor final class L03LiveSampleNearby: L03RoamLiveData {
    /// How many stops the sample route has.
    private let stops: Int

    init(stops: Int = 3) { self.stops = stops }

    var isSignedIn: Bool { true }
    var locationAllowed: Bool { true }
    func requestLocation() async -> Bool { true }
    func officialRoutes() async -> CheinLoad<[L03LiveRoute]> { .empty }
    func officialRoute(id: String) async -> CheinLoad<L03LiveRouteDetail> {
        try? await Task.sleep(nanoseconds: 400_000_000)
        let all = [
            L03LiveStop(id: "1", order: 1, name: "外白渡桥", address: "黄浦路与大名路路口", image: "", stay: 15, latitude: 31.24530, longitude: 121.48660),
            L03LiveStop(id: "2", order: 2, name: "苏州河书店", address: "北苏州路 470 号", image: "", stay: 30, latitude: 31.24480, longitude: 121.48455),
            L03LiveStop(id: "3", order: 3, name: "外滩源", address: "圆明园路", image: "", stay: 20, latitude: 31.24060, longitude: 121.48780)
        ]
        return .loaded(L03LiveRouteDetail(
            route: L03LiveRoute(id: id, name: "苏州河河口漫步", city: "上海", cover: "", km: 2.4, mins: 65, isTopic: false),
            stops: Array(all.prefix(stops))
        ))
    }
    func recentRoams() async -> CheinLoad<[L03LivePast]> { .empty }
    func walkStatus() -> L03LiveWalk { .none }
    var areaLabel: String? { nil }
    func nearbyGate() -> L03NearbyGate { .ready }

    func nearbyTeams(radiusMeters: Int) async -> CheinLoad<L03LiveNearby> {
        try? await Task.sleep(nanoseconds: 300_000_000)
        let team = L03LiveTeam(
            id: "41", name: "外滩夜行", sub: CheinCopy(zh: "外滩源集合 · 3/4 人", en: "Meet at Rockbund · 3/4 people"), blurb: "",
            faces: [], latitude: 31.24060, longitude: 121.48780, status: .open, activityID: nil, joined: 3, seats: 4
        )
        return .loaded(L03LiveNearby(latitude: 31.24050, longitude: 121.48620, radiusMeters: radiusMeters, teams: [team]))
    }

    func nearbyPlaces(radiusMeters: Int) async -> CheinLoad<[L03LivePlace]> {
        try? await Task.sleep(nanoseconds: 500_000_000)
        return .loaded([
            L03LivePlace(id: "3101", name: "外白渡桥", isShop: false, address: "黄浦路与大名路路口", found: false, pendingRedeem: false,
                         latitude: 31.24310, longitude: 121.48660, tags: ["街巷漫步"], summary: "看苏州河汇入黄浦江的地方。"),
            L03LivePlace(id: "3102", name: "苏州河书店", isShop: true, address: "北苏州路 470 号", found: false, pendingRedeem: false,
                         latitude: 31.24205, longitude: 121.48455, tags: ["书店"], summary: "河边的老仓库改成的书店。")
        ])
    }

    func nearbyEvents(radiusMeters: Int) async -> CheinLoad<[L03LivePlace]> {
        .loaded([
            L03LivePlace(id: "61", name: "苏州河胶片计划", isShop: false, address: "外白渡桥 · 420 m", found: false, pendingRedeem: false,
                         latitude: 31.24280, longitude: 121.48700, kind: .theme(free: true)),
            L03LivePlace(id: "62", name: "外滩夜行", isShop: false, address: "外滩源 · 160 m", found: false, pendingRedeem: false,
                         latitude: 31.24100, longitude: 121.48740, kind: .event)
        ])
    }

    func applyToTeam(id: String) async -> L03JoinResult { .failed(message: "") }
}

/// A walk under way: 25 minutes, 1.8 km, three places around it (one in range).
@MainActor final class L03LiveSampleWalk: L03RoamWalkData {
    private var paused = false
    private let route: L03WalkRoute?

    init(route: L03WalkRoute? = nil) {
        self.route = route
    }
    private var onChange: (@MainActor () -> Void)?

    var purposeAccepted: Bool { true }

    func snapshot() -> L03WalkSnapshot {
        let places: [L03WalkPlace] = [
            L03WalkPlace(id: "3101", name: "外白渡桥", isShop: false, point: L03WalkPoint(latitude: 31.24310, longitude: 121.48660), gapMeters: 0, confirmed: false, unresolved: false),
            L03WalkPlace(id: "3102", name: "苏州河书店", isShop: true, point: L03WalkPoint(latitude: 31.24205, longitude: 121.48455), gapMeters: 160, confirmed: false, unresolved: false),
            L03WalkPlace(id: "3103", name: "外滩源", isShop: false, point: L03WalkPoint(latitude: 31.24060, longitude: 121.48780), gapMeters: nil, confirmed: true, unresolved: false)
        ]
        return L03WalkSnapshot(
            phase: paused ? .paused : .active, elapsedSeconds: 1_500, distanceMeters: 1_840, tiles: 23,
            explorationPercent: 14, track: L03LiveSampleData.track, fix: L03LiveSampleData.track.last, places: places,
            continuesInBackground: true, route: route
        )
    }

    func appear(foreground: Bool, onChange: @escaping @MainActor () -> Void) { self.onChange = onChange }
    func disappear() { onChange = nil }
    func setForeground(_ foreground: Bool) {}
    func start(presence: Bool) async {}
    func pulse() async {}
    func pause() { paused = true; onChange?() }
    func resume(presence: Bool) async { paused = false; onChange?() }
    func recover() async {}
    func continueUnstarted() {}
    func finish() async {}
    func retryPlaces() async {}
    func visit(placeID: String) async -> L03WalkVisitResult { placeID == "3101" ? .confirmed : .tooFar(meters: 160) }
    func setPresence(visible: Bool) async -> Bool? { visible }
}
#endif
