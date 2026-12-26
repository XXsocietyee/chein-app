import SwiftUI
import CoreLocation
#if canImport(QuestifyCore)
import QuestifyCore
#endif

// 圣诞寻树 entry (wave-2 default: same place as the mini-program — the 官方线路 list — plus a 继续 row).
// MP `subpackageRoam/official-routes` folds the 31 topics into ONE 圣诞寻树 card that appears once any of them is
// published; the card opens the city list (`subpackageJourney/pages/xmas`), whose top row 继续 goes back to the last
// run. Here: `XmasHuntEntrySection` in `RoamMapHomeRoutesList` → `XmasHuntHomeView` (cities → route map) → the
// route's `TopicDetailView` (bought for ¥9.9 and played there).

// MARK: - Map datum

/// Which datum MapKit draws in a place. Apple Maps' mainland-China data is GCJ-02, so a WGS-84 point lands a few
/// hundred metres off on the map there; Hong Kong and Macau are WGS-84. The app already draws server (GCJ-02)
/// coordinates as they are (`RoamMapHomePin`, `PlayHUD`), so the catalogue is projected once, on load, into the
/// same display datum. Conversion is `RuntimeLocationProjection` (the one source algorithm, Flutter `coord.dart`).
enum XmasMapDatum {
    /// Cities drawn in WGS-84 by MapKit (outside the mainland GCJ-02 shift).
    static let wgsCities: Set<String> = ["hk", "mo"]

    /// One WGS-84 coordinate in the display datum of `cityID`.
    static func display(latitude: Double, longitude: Double, cityID: String) -> CLLocationCoordinate2D {
        let plain = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
        guard !wgsCities.contains(cityID.lowercased()), let input = RoamCoordinate(latitude: latitude, longitude: longitude),
              let gcj = try? RuntimeLocationProjection.gcj02MapCenter(.init(coordinate: input, datum: .wgs84)) else { return plain }
        return CLLocationCoordinate2D(latitude: gcj.coordinate.latitude, longitude: gcj.coordinate.longitude)
    }

    /// The catalogue in display coordinates. A `gcj02` catalogue (mini-program generator) is already there.
    static func forDisplay(_ catalog: XmasHuntCatalog) -> XmasHuntCatalog {
        guard (catalog.datum ?? "wgs84").lowercased() == "wgs84" else { return catalog }
        var next = catalog
        next.datum = "gcj02"
        next.cities = catalog.cities.map { city in
            var city = city
            func move(_ lat: Double, _ lng: Double) -> (Double, Double) {
                let c = display(latitude: lat, longitude: lng, cityID: city.id)
                return (c.latitude, c.longitude)
            }
            city.trees = city.trees.map { tree in
                let (lat, lng) = move(tree.lat, tree.lng)
                return XmasTree(id: tree.id, name: tree.name, lat: lat, lng: lng, kind: tree.kind, free: tree.free, fee: tree.fee,
                                image: tree.image, address: tree.address, en: tree.en, sourceName: tree.sourceName)
            }
            city.routes = city.routes.map { route in
                let (lat, lng) = move(route.start.lat, route.start.lng)
                var moved = XmasRoute(id: route.id, name: route.name, km: route.km, mins: route.mins, storyMins: route.storyMins,
                                      fit: route.fit, start: .init(name: route.start.name, lat: lat, lng: lng, how: route.start.how,
                                                                   en: route.start.en),
                                      stops: route.stops, path: nil, topicId: route.topicId, en: route.en)
                moved.path = route.path?.map { point in
                    guard point.count >= 2 else { return point }
                    let (lat, lng) = move(point[1], point[0])
                    return [lng, lat]
                }
                return moved
            }
            return city
        }
        return next
    }
}

// MARK: - Topics

/// The hunt's topics as the server has them since 2026-12-13 (MP `xmas-tree-hunt.js`, `xmas-entry.js`: 17 areas in 10
/// cities). The catalogue of 12-10 numbers 31 older routes with the same ids, so its 上海 B names the ticket of 香港 · 中环.
enum XmasHuntTopics {
    static let all: Set<Int> = Set((0...16).map { 9_920_001 + $0 * 100 })

    /// The routes of the 12-10 catalogue that lie in an area sold now, by route id. The others are not sold any more.
    static let ofOldRoute: [String: Int] = [
        "sh-a": 9_920_001, "hk-a": 9_920_101, "hk-b": 9_920_201, "hk-c": 9_920_301, "hk-d": 9_920_401,
        "mo-c": 9_920_501, "mo-d": 9_920_601, "bj-c": 9_920_801, "sz-b": 9_920_901, "sz-d": 9_921_001,
        "gz-a": 9_921_101, "tj-a": 9_921_401, "xa-a": 9_921_501
    ]

    /// Known by its topic 9920101, which it gives to 上海. A newer catalogue has its own topics and stays as it is.
    static func isOld(_ catalog: XmasHuntCatalog) -> Bool {
        catalog.route(topicID: 9_920_101)?.city.id == "sh"
    }

    /// Every route opens the topic of its own area, or none.
    static func current(_ catalog: XmasHuntCatalog) -> XmasHuntCatalog {
        guard isOld(catalog) else { return catalog }
        var next = catalog
        for city in next.cities.indices {
            for route in next.cities[city].routes.indices {
                next.cities[city].routes[route].topicId = ofOldRoute[next.cities[city].routes[route].id]
            }
        }
        return next
    }
}

// MARK: - Catalogue

/// The OSS catalogue when reachable, else the copy bundled with the app (`Resources/XmasHuntCatalog.json`,
/// generated by `tools/xfer_xmas_catalog.py` from the mini-program data). Always in display coordinates.
enum XmasHuntCatalogSource {
    static func bundledURL(_ bundle: Bundle = .main) -> URL? {
        bundle.url(forResource: "XmasHuntCatalog", withExtension: "json", subdirectory: "Story")
            ?? bundle.url(forResource: "XmasHuntCatalog", withExtension: "json")
    }

    static func bundled(_ bundle: Bundle = .main) -> XmasHuntCatalog? {
        guard let url = bundledURL(bundle), let data = try? Data(contentsOf: url), let catalog = try? XmasHuntCatalog.decode(data) else { return nil }
        return XmasMapDatum.forDisplay(XmasHuntTopics.current(catalog))
    }

    static func load(session: URLSession = .shared) async -> XmasHuntCatalog? {
        var request = URLRequest(url: XmasHuntCatalog.remoteURL, cachePolicy: .reloadRevalidatingCacheData, timeoutInterval: 6)
        request.httpMethod = "GET"
        if let (data, response) = try? await session.data(for: request),
           (response as? HTTPURLResponse)?.statusCode == 200,
           let remote = try? XmasHuntCatalog.decode(data), !remote.cities.isEmpty {
            // An online copy from before 12-13 lists other stops than its tickets hold: the app's own list is newer.
            if XmasHuntTopics.isOld(remote), let own = bundled() { return own }
            return XmasMapDatum.forDisplay(XmasHuntTopics.current(remote))
        }
        return bundled()
    }

    /// Topic ids of the hunt (the mini-program `xmas-entry.js` id list), with any a newer bundled catalogue adds.
    static let topicIDs: Set<Int> = XmasHuntTopics.all.union(bundled()?.topicIDs ?? [])
}

// MARK: - 继续

/// The last 圣诞寻树 run on this device for one account (MP `cy_xmas_last_run`): which topic, how far, done or not.
struct XmasResumeRecord: Codable, Equatable {
    let topicID: Int
    var chapter: String?
    var done: Bool
    var at: Date
}

struct XmasResumeStore {
    let defaults: UserDefaults
    let account: String

    init(account: String, defaults: UserDefaults = .standard) {
        self.account = account.isEmpty ? "guest" : account
        self.defaults = defaults
    }

    private var key: String { "cy_xmas_last_run_v1_" + account }

    func read() -> XmasResumeRecord? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(XmasResumeRecord.self, from: data)
    }

    /// Picking a route, opening its play or finishing it all write here; a finished run keeps its row (改天再看).
    func note(topicID: Int, chapter: String? = nil, done: Bool = false, now: Date = Date()) {
        var record = read().flatMap { $0.topicID == topicID ? $0 : nil } ?? XmasResumeRecord(topicID: topicID, chapter: nil, done: false, at: now)
        if let chapter, !chapter.isEmpty { record.chapter = chapter }
        record.done = record.done || done
        record.at = now
        if let data = try? JSONEncoder().encode(record) { defaults.set(data, forKey: key) }
    }

    /// The row text: city · route, or nil when the topic is not in the catalogue.
    func row(in catalog: XmasHuntCatalog?) -> (record: XmasResumeRecord, city: String, route: String)? {
        guard let record = read(), let found = catalog?.route(topicID: record.topicID) else { return nil }
        return (record, found.city.name, found.route.name)
    }
}

// MARK: - 领取码

/// Issues the card's 领取码. Wave-2 default: server-issued and verifiable — backend lane (chengyin `xfer/backend`
/// 260b9e96, `docs/handoff/xfer-20261207-backend-design-notes.md` A2): `POST /api/xmas-card/claim-code` with the form
/// field `routeSessionId`, only for the player's own finished run of a 圣诞 topic; the same run always gets the same
/// code. The card's No. stays client-made. Offline, before that backend is deployed, or on any failure the client keeps
/// a well-formed local code (`XmasCardSerial.make()`), marked unverified (离线码).
protocol XmasCardIssuing: Sendable {
    func claimCode(routeSessionID: Int) async throws -> String
}

/// The backend contract, kept pure so it is tested here and the live transport only has to send it.
enum XmasCardClaimContract {
    static let path = "api/xmas-card/claim-code"
    static func form(routeSessionID: Int) -> [String: String] { ["routeSessionId": String(routeSessionID)] }

    struct Claim: Equatable {
        let code: String
        let topicID: Int?
        let redeemed: Bool
    }
    enum Failure: Error, Equatable { case rejected(String), malformed }

    /// `AjaxResult`: `{"code":200,"msg":…,"data":{"code":"F3K-HM3X-9PZA","topicId":…,"redeemed":false,…}}`.
    static func parse(_ data: Data) throws -> Claim {
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw Failure.malformed }
        let status = (root["code"] as? NSNumber)?.intValue ?? Int(root["code"] as? String ?? "") ?? 0
        guard status == 200 else { throw Failure.rejected(root["msg"] as? String ?? "") }
        guard let body = root["data"] as? [String: Any], let code = body["code"] as? String, isServerCode(code) else { throw Failure.malformed }
        return Claim(code: code, topicID: (body["topicId"] as? NSNumber)?.intValue, redeemed: (body["redeemed"] as? Bool) ?? false)
    }

    /// Groups of the card alphabet joined by hyphens (`F3K-HM3X-9PZA`; the local form is `ABCD-EFGH`).
    static func isServerCode(_ code: String) -> Bool {
        let groups = code.split(separator: "-", omittingEmptySubsequences: false)
        guard groups.count >= 2, groups.allSatisfy({ (1...8).contains($0.count) }) else { return false }
        return groups.joined().allSatisfy { XmasCardSerial.alphabet.contains($0) }
    }
}

enum XmasCardIssue {
    /// Server first, local fallback. `verified` says whether the code can be checked at the counter.
    static func serial(routeSessionID: Int?, issuer: (any XmasCardIssuing)?) async -> (serial: XmasCardSerial, verified: Bool) {
        let local = XmasCardSerial.make()
        if let issuer, let routeSessionID, routeSessionID > 0,
           let code = try? await issuer.claimCode(routeSessionID: routeSessionID), XmasCardClaimContract.isServerCode(code) {
            return (XmasCardSerial(number: local.number, code: code), true)
        }
        return (local, false)
    }
}

// MARK: - Entry rows

/// The 圣诞寻树 card on top of the 官方线路 list (MP `.orl-xmas`) and the 继续 row under it. Hidden until the hunt is
/// live (any of its topics reads), as the MP shows the card only once a topic is published.
struct XmasHuntEntrySection<Value: Hashable>: View {
    let account: String
    let isLive: (() async -> Bool)?
    let homeValue: Value
    let topicValue: (Int) -> Value
    /// nil until the season check has answered.
    @State private var live: Bool?
    @State private var resume: (record: XmasResumeRecord, city: String, route: String)?
    @Environment(\.locale) private var locale
    private let catalog = XmasHuntCatalogSource.bundled()

    var body: some View {
        if let catalog, let isLive {
            if live == true {
                Section {
                    NavigationLink(value: homeValue) { entryRow(catalog) }
                        .accessibilityIdentifier("xmasHunt.entry")
                        // Read again on the way back from a run, so 继续 / 再看一遍 is current.
                        .onAppear { readResume() }
                    if let resume {
                        NavigationLink(value: topicValue(resume.record.topicID)) {
                            Label {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(resume.record.done ? "xmasHunt.resume.again" : "xmasHunt.resume.continue")
                                    Text(verbatim: resume.city + " · " + resume.route).cyText(.meta).foregroundStyle(.secondary)
                                        .lineLimit(2)
                                }
                            } icon: { Image(systemName: resume.record.done ? "gift" : "play.circle") }
                        }
                        .accessibilityIdentifier("xmasHunt.entry.resume")
                    }
                }
            } else if live == nil {
                // The check hangs on this row: SwiftUI runs no `.task` on a view that draws nothing.
                Section {
                    entryRow(catalog)
                        .redacted(reason: .placeholder)
                        .cySkeletonShimmer()
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text("nativeR2.mapHome.loading"))
                        .accessibilityIdentifier("xmasHunt.entry.loading")
                        .task {
                            let answer = await isLive()
                            guard !Task.isCancelled else { return }
                            live = answer
                        }
                }
            }
        }
    }

    private func readResume() {
        resume = XmasResumeStore(account: account).row(in: catalog?.localized(for: locale))
    }

    private func entryRow(_ catalog: XmasHuntCatalog) -> some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text("xmasHunt.title")
                Text("xmasHunt.entry.meta \(catalog.cities.count) \(catalog.treeCount)").cyText(.meta).foregroundStyle(.secondary)
            }
        } icon: {
            E1CoverArt(seed: "xmas", symbol: "tree", imageURL: catalog.cover ?? "", symbolPoint: nil)
                .frame(width: 44, height: 44)
                .clipShape(RoundedRectangle(cornerRadius: CYRadius.inner, style: .continuous))
                .accessibilityHidden(true)
        }
    }
}

/// Cities → route map → the route's topic. 我的圣诞卡 opens over it.
struct XmasHuntHomeView: View {
    let account: String
    let topicDestination: (Int) -> AnyView
    @State private var catalog: XmasHuntCatalog? = XmasHuntCatalogSource.bundled()
    @State private var city: XmasCity?
    @State private var showsCards = false

    var body: some View {
        Group {
            if let catalog {
                XmasCityListView(catalog: catalog, cardCount: XmasCardStore(account: account).all().count,
                                 onMyCards: { showsCards = true }) { city = $0 }
            } else {
                CYEmptyState(systemImage: "tree", "xmasHunt.unavailable")
            }
        }
        .navigationDestination(item: $city) { city in
            PlayXmasRoutePicker(city: city, topicDestination: topicDestination,
                                onChoose: { route in route.topicId.map { XmasResumeStore(account: account).note(topicID: $0) } })
        }
        .sheet(isPresented: $showsCards) {
            // v3 §7 tier 2: native sheet with grabber + toolbar Done (no ✕).
            NavigationStack {
                XmasMyCardsView(cards: XmasCardStore(account: account).all())
                    .toolbar { ToolbarItem(placement: .confirmationAction) { Button("action.done") { showsCards = false } } }
            }
            .cySheet()
        }
        .task {
            if let remote = await XmasHuntCatalogSource.load(), remote != catalog { catalog = remote }
        }
        .accessibilityIdentifier("xmasHunt.home")
    }
}
