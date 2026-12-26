import SwiftUI
import CheinDesign
import CheinRoute
import CheinAssets

// MARK: - Lane value types (no Core types: the app maps its Core readers into these)

/// One official route card (preset route, or a platform city topic that opens the topic page).
public struct L03LiveRoute: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let city: String
    /// Remote cover URL; empty when the route has no picture.
    public let cover: String
    public let km: Double
    public let mins: Int
    /// True for a platform city topic: it opens `topic-detail`, not `official-route`.
    public let isTopic: Bool
    /// A topic of the 圣诞寻树 hunt (mini-program `subpackageRoam/official-routes/index.js`): folded into the hunt's
    /// stamp on 官方路线, not drawn on its own.
    public let isChristmasHunt: Bool

    public init(id: String, name: String, city: String, cover: String, km: Double, mins: Int, isTopic: Bool, isChristmasHunt: Bool = false) {
        self.id = id
        self.name = name
        self.city = city
        self.cover = cover
        self.km = km
        self.mins = mins
        self.isTopic = isTopic
        self.isChristmasHunt = isChristmasHunt
    }
}

/// 官方路线 on live data: the 圣诞寻树 stamp shows only while the server lists a hunt topic (the mini-program's rule,
/// no fixed dates); the hunt's topics are folded into that stamp. Pure, so the choice is tested without a view.
enum L03OfficialHunt {
    struct Plan: Equatable {
        /// Draw the 圣诞寻树 stamp.
        let showsHunt: Bool
        /// The rows left for the stamps, 城市线路 and 更多主题.
        let rows: [L03LiveRoute]
        /// Nothing at all to show: the page's empty state.
        var isEmpty: Bool { !showsHunt && rows.isEmpty }
        /// Platform city topics: they open `topic-detail`.
        var topics: [L03LiveRoute] { rows.filter { $0.isTopic } }
        /// City routes: they open `official-route`.
        var routes: [L03LiveRoute] { rows.filter { !$0.isTopic } }
    }

    static func plan(_ rows: [L03LiveRoute]) -> Plan {
        Plan(showsHunt: rows.contains { $0.isChristmasHunt }, rows: rows.filter { !$0.isChristmasHunt })
    }
}

/// One stop of an official route.
public struct L03LiveStop: Identifiable, Equatable, Sendable {
    public let id: String
    public let order: Int
    public let name: String
    public let address: String
    /// Remote image URL; empty when the stop has no photo.
    public let image: String
    public let stay: Int
    public let latitude: Double?
    public let longitude: Double?

    public init(id: String, order: Int, name: String, address: String, image: String, stay: Int, latitude: Double?, longitude: Double?) {
        self.id = id
        self.order = order
        self.name = name
        self.address = address
        self.image = image
        self.stay = stay
        self.latitude = latitude
        self.longitude = longitude
    }

    public var located: Bool { latitude != nil && longitude != nil }
}

public struct L03LiveRouteDetail: Equatable, Sendable {
    public let route: L03LiveRoute
    public let stops: [L03LiveStop]

    public init(route: L03LiveRoute, stops: [L03LiveStop]) {
        self.route = route
        self.stops = stops
    }
}

/// One finished roam in the local history (newest first).
public struct L03LivePast: Identifiable, Equatable, Sendable {
    /// The record timestamp (ms), as text: `roam-record?ts=`.
    public let id: String
    public let title: String
    public let when: String
    /// Distance in km, already formatted (`3.2`).
    public let km: String

    public init(id: String, title: String, when: String, km: String) {
        self.id = id
        self.title = title
        self.when = when
        self.km = km
    }
}

/// What a row of roam-nearby is: a place of `/roam/pois`, or a theme or event of `/roam/hangout/nearby`.
public enum L03LivePlaceKind: Equatable, Sendable {
    case place
    /// A theme with a point: 自由探索 (`free`) or 城市定向.
    case theme(free: Bool)
    case event
}

/// One roam place (据点 or 商户) around the roam area, as the old roam map's place layer reads it.
public struct L03LivePlace: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    /// True for a merchant (商户), false for a city place (据点).
    public let isShop: Bool
    public let address: String
    /// Already found on an earlier walk.
    public let found: Bool
    /// Found, but its reward is waiting to be redeemed.
    public let pendingRedeem: Bool
    /// GCJ-02 in mainland China, as the teams; nil when the server sent no usable point.
    public let latitude: Double?
    public let longitude: Double?
    /// Remote cover (https); empty when the place has none.
    public let photo: String
    public let tags: [String]
    /// The place's own description; empty when the server sent none.
    public let summary: String
    /// Themes and events only come from `nearbyEvents`; they open their own page, not the place card.
    public let kind: L03LivePlaceKind

    public init(id: String, name: String, isShop: Bool, address: String, found: Bool, pendingRedeem: Bool,
                latitude: Double? = nil, longitude: Double? = nil, photo: String = "", tags: [String] = [], summary: String = "",
                kind: L03LivePlaceKind = .place) {
        self.id = id
        self.name = name
        self.isShop = isShop
        self.address = address
        self.found = found
        self.pendingRedeem = pendingRedeem
        self.latitude = latitude
        self.longitude = longitude
        self.photo = photo
        self.tags = tags
        self.summary = summary
        self.kind = kind
    }
}

/// The local walk journal: is a roam still open on this device?
public enum L03LiveWalk: Equatable, Sendable {
    case none
    case unfinished
    /// The end was requested but not confirmed by the server yet.
    case finishPending
}

/// The viewer's relation to a nearby team.
public enum L03LiveTeamStatus: Equatable, Sendable {
    /// Can apply now (has a ticket).
    case open
    /// Needs a ticket for the activity first.
    case needsTicket
    case pending
    case joined
    case leader
    case rejected
    case unknown
}

/// One recruiting team around the search point.
public struct L03LiveTeam: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    /// Start time · place · joined/max line, already formatted for the viewer's language.
    public let sub: CheinCopy
    public let blurb: String
    /// Remote face URLs (leader first), at most 3.
    public let faces: [String]
    public let latitude: Double?
    public let longitude: Double?
    public let status: L03LiveTeamStatus
    /// The activity the team plays (`activityId` of `/api/team/nearby`); nil when the server sends none or 0.
    /// 去买这场的票 / 去买票 open `activity-detail` with it and are left out without it.
    public let activityID: String?
    /// Members and seats as the server counts them (`joinedCount`, `maxMembers`); nil when it sends none.
    public let joined: Int?
    public let seats: Int?

    public init(id: String, name: String, sub: CheinCopy, blurb: String, faces: [String], latitude: Double?, longitude: Double?, status: L03LiveTeamStatus, activityID: String? = nil, joined: Int? = nil, seats: Int? = nil) {
        self.id = id
        self.name = name
        self.sub = sub
        self.blurb = blurb
        self.faces = faces
        self.latitude = latitude
        self.longitude = longitude
        self.status = status
        self.activityID = activityID.flatMap { (raw: String) -> String? in
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty || trimmed == "0" ? nil : trimmed
        }
        self.joined = joined.flatMap { $0 > 0 ? $0 : nil }
        self.seats = seats.flatMap { $0 > 0 ? $0 : nil }
    }
}

/// Teams around one point (the point is the map centre).
public struct L03LiveNearby: Equatable, Sendable {
    public let latitude: Double
    public let longitude: Double
    public let radiusMeters: Int
    public let teams: [L03LiveTeam]
    /// Set when no location fix was available and the read ran around a fallback point (MP `lastLocation.resolve` hint).
    public let locationHint: String?

    public init(latitude: Double, longitude: Double, radiusMeters: Int, teams: [L03LiveTeam], locationHint: String? = nil) {
        self.latitude = latitude
        self.longitude = longitude
        self.radiusMeters = radiusMeters
        self.teams = teams
        self.locationHint = locationHint
    }
}

/// Why the nearby read could not run (each maps to a prototype state).
public enum L03NearbyGate: Equatable, Sendable {
    case ready
    case signedOut
    /// Location is off or was refused.
    case noLocation
}

public enum L03JoinResult: Equatable, Sendable {
    /// Application sent; the team now shows 待审核.
    case applied
    case needsTicket
    case signIn
    case failed(message: String)
}

/// 撤回申请 on a pending team: the server's answer to the reviewed nearby withdraw (the call team pages use).
public enum L03WithdrawResult: Equatable, Sendable {
    /// The server confirmed the withdrawal.
    case withdrawn
    case signIn
    case failed(message: String)
}

// MARK: - Lane protocol

/// Live data for the L03 roam pages (roam-start, roam-map, roam-nearby, official-routes, official-route).
/// The app registers `L03RoamLiveLive`; previews, CheinHost and tests have none and keep the sample data.
@MainActor
public protocol L03RoamLiveData: AnyObject {
    var isSignedIn: Bool { get }
    /// Location permission granted (when-in-use or better). Never prompts.
    var locationAllowed: Bool { get }
    /// One foreground fix through the standard permission flow. False when refused or failed.
    func requestLocation() async -> Bool

    func officialRoutes() async -> CheinLoad<[L03LiveRoute]>
    /// `.empty` = route missing or delisted.
    func officialRoute(id: String) async -> CheinLoad<L03LiveRouteDetail>

    /// Finished roams in the local history, newest first. `.empty` when none (or signed out).
    func recentRoams() async -> CheinLoad<[L03LivePast]>
    func walkStatus() -> L03LiveWalk
    /// QA-154: the open walk's distance as saved in the local journal (meters); nil when unknown.
    func unfinishedWalkMeters() -> Double?

    /// The roam area's name (city picker label); nil when the area is the device fix or unknown.
    var areaLabel: String? { get }
    /// Places around the roam area (`/roam/pois`). `.empty` when none; `.failed` without an area or on a read error.
    func nearbyPlaces(radiusMeters: Int) async -> CheinLoad<[L03LivePlace]>
    /// Themes and events around the same point (`/roam/hangout/nearby`). `.empty` when none, or where this account has
    /// no such read.
    func nearbyEvents(radiusMeters: Int) async -> CheinLoad<[L03LivePlace]>

    func nearbyGate() -> L03NearbyGate
    func nearbyTeams(radiusMeters: Int) async -> CheinLoad<L03LiveNearby>
    func applyToTeam(id: String) async -> L03JoinResult
    /// 提交申请 with 给队长的话 (`message` of `api/team/apply`, at most 200 characters; empty for none).
    func applyToTeam(id: String, note: String) async -> L03JoinResult
    /// True when `withdrawApplication` reaches the server; false hides 撤回申请 (the pending note stays).
    var canWithdrawApplications: Bool { get }
    /// 撤回申请 for a pending application to team `teamID`.
    func withdrawApplication(teamID: String) async -> L03WithdrawResult
    /// True when `reportTeam` reaches the server; false hides 举报队伍.
    var canReportTeams: Bool { get }
    /// 举报队伍 (`api/team/report`): `reason` is the reason the player picked with their note, at most 200 characters.
    func reportTeam(id: String, reason: String) async -> CheinSafetyResult
}

// MARK: - Page helpers

/// A read that ended without an answer (`CheinLoad.loading`).
enum L03CutRead {
    /// The page left (its task is cancelled): it stays on loading and reads again when it is back. Still on screen,
    /// nothing would read again, so it is the error state with 重试.
    static func mode(left: Bool) -> String { left ? "loading" : "error" }
}

enum L03Wire {
    @MainActor static var data: L03RoamLiveData? { l03Live(L03RoamLiveData.self) }

    /// Live route → the lane's card model (covers stay remote; nodes come from the detail read).
    static func official(_ route: L03LiveRoute) -> L03Official {
        L03Official(
            id: route.id,
            name: CheinCopy(zh: route.name, en: route.name),
            city: CheinCopy(zh: route.city, en: route.city),
            km: route.km,
            mins: route.mins,
            nodes: [],
            cover: route.cover
        )
    }

    static func official(_ detail: L03LiveRouteDetail) -> L03Official {
        var base = official(detail.route)
        base = L03Official(
            id: base.id, name: base.name, city: base.city, km: base.km, mins: base.mins,
            nodes: detail.stops.enumerated().map { index, stop in
                L03Node(
                    id: index,
                    name: CheinCopy(zh: stop.name, en: stop.name),
                    address: CheinCopy(zh: stop.address, en: stop.address),
                    stay: stop.stay,
                    located: stop.located,
                    image: stop.image
                )
            },
            cover: base.cover
        )
        return base
    }

    static func past(_ past: L03LivePast) -> L03Past {
        L03Past(id: past.id, title: CheinCopy(zh: past.title, en: past.title), when: CheinCopy(zh: past.when, en: past.when), km: past.km)
    }

    /// Route meta line; parts that are unknown (0) are dropped, like the mini-program `metaText`.
    static func routeLine(_ route: L03Official, lang: CheinLang, zhUnit: String = "公里") -> String {
        if route.km > 0 && route.mins > 0 {
            return L03Data.routeLine(city: route.city.text(lang), km: route.km, mins: route.mins, lang: lang, zhUnit: zhUnit)
        }
        var parts: [String] = []
        let city = route.city.text(lang)
        if !city.isEmpty { parts.append(city) }
        if route.km > 0 {
            let kmText = route.km.rounded() == route.km ? String(format: "%.0f", route.km) : String(format: "%.1f", route.km)
            parts.append("\(kmText) \(lang == .en ? "km" : zhUnit)")
        }
        if route.mins > 0 { parts.append(L03Data.stay(route.mins, lang)) }
        return parts.joined(separator: " · ")
    }

    static func isRemote(_ path: String) -> Bool {
        path.hasPrefix("http://") || path.hasPrefix("https://")
    }
}

/// A bundled prototype picture, or a remote one for live data (same frame and fill as `CheinPicture`).
struct L03Picture: View {
    let path: String
    let title: String

    init(_ path: String, title: String = "") {
        self.path = path
        self.title = title
    }

    var body: some View {
        if L03Wire.isRemote(path), let url = URL(string: path) {
            CheinRemotePicture(url: url, title: title, fill: CheinColor.raised, ink: CheinColor.textSecondary)
        } else {
            CheinPicture(path)
        }
    }
}

extension L03RoamLiveData {
    public func unfinishedWalkMeters() -> Double? { nil }
    /// A provider without themes and events shows the places alone.
    public func nearbyEvents(radiusMeters: Int) async -> CheinLoad<[L03LivePlace]> { .empty }
    /// A provider without notes sends the plain application.
    public func applyToTeam(id: String, note: String) async -> L03JoinResult { await applyToTeam(id: id) }
    public var canWithdrawApplications: Bool { false }
    public func withdrawApplication(teamID: String) async -> L03WithdrawResult { .failed(message: "") }
    public var canReportTeams: Bool { false }
    public func reportTeam(id: String, reason: String) async -> CheinSafetyResult { .failed(message: nil) }
}
