#if DEBUG
import Foundation
import CheinRoute
import CheinDesign

/// Fixture-world provider for the L03 roam pages (`handoff/fixtures/fixture-roam-1224.json`). Debug only: reads come
/// from the fixture document (public landmarks or synthetic points only), writes succeed in memory and never reach a
/// server, Core, the location service or the disk. Only `L03RoamLiveData`; the walk and map surfaces stay as they are.
@MainActor
public final class L03RoamLiveFixtureData: L03RoamLiveData {
    private let signedIn: Bool
    private let allowed: Bool
    private let locationAnswer: Bool
    private let area: String?
    private let walk: L03LiveWalk
    private let gate: L03NearbyGate
    private let routes: [L03LiveRoute]
    private let stops: [String: [L03LiveStop]]
    private let recent: [L03LivePast]
    private let places: [L03LivePlace]
    private let center: (latitude: Double, longitude: Double, radius: Int, hint: String?)
    private var teams: [L03LiveTeam]

    public init(_ doc: CheinFixtureNode) {
        signedIn = doc.bool("signedIn", true)
        allowed = doc.bool("locationAllowed", true)
        locationAnswer = doc.bool("requestLocation", true)
        area = doc.optStr("areaLabel")
        walk = L03RoamLiveFixtureData.walkCase(doc.str("walkStatus", "none"))
        gate = L03RoamLiveFixtureData.gateCase(doc.str("nearbyGate", "ready"))

        var routeList: [L03LiveRoute] = []
        var stopMap: [String: [L03LiveStop]] = [:]
        for r in doc.list("routes") {
            let id = r.str("id")
            routeList.append(L03LiveRoute(id: id, name: r.str("name"), city: r.str("city"), cover: r.str("cover"),
                                          km: r.double("km"), mins: r.int("mins"), isTopic: r.bool("isTopic")))
            stopMap[id] = r.list("stops").enumerated().map { index, s in
                L03LiveStop(id: s.str("id"), order: s.int("order", index + 1), name: s.str("name"), address: s.str("address"),
                            image: s.str("image"), stay: s.int("stay"),
                            latitude: s["latitude"]?.doubleValue, longitude: s["longitude"]?.doubleValue)
            }
        }
        routes = routeList
        stops = stopMap

        recent = doc.list("recent").map { p in
            L03LivePast(id: p.str("id"), title: p.str("title"), when: p.str("when"), km: p.str("km"))
        }

        places = doc.list("places").map { p in
            L03LivePlace(id: p.str("id"), name: p.str("name"), isShop: p.bool("isShop"), address: p.str("address"),
                         found: p.bool("found"), pendingRedeem: p.bool("pendingRedeem"))
        }

        let n = doc["nearby"] ?? .null
        center = (n.double("latitude", 31.2400), n.double("longitude", 121.4903), n.int("radiusMeters", 3000), n.optStr("locationHint"))
        teams = n.list("teams").map { t in
            L03LiveTeam(id: t.str("id"), name: t.str("name"), sub: t.copy("sub"), blurb: t.str("blurb"),
                        faces: Array(t.strings("faces").prefix(3)),
                        latitude: t["latitude"]?.doubleValue, longitude: t["longitude"]?.doubleValue,
                        status: L03RoamLiveFixtureData.teamStatus(t.str("status")))
        }
    }

    static func walkCase(_ raw: String) -> L03LiveWalk {
        switch raw {
        case "unfinished": return .unfinished
        case "finishPending": return .finishPending
        default: return .none
        }
    }

    static func gateCase(_ raw: String) -> L03NearbyGate {
        switch raw {
        case "signedOut": return .signedOut
        case "noLocation": return .noLocation
        default: return .ready
        }
    }

    static func teamStatus(_ raw: String) -> L03LiveTeamStatus {
        switch raw {
        case "open": return .open
        case "needsTicket": return .needsTicket
        case "pending": return .pending
        case "joined": return .joined
        case "leader": return .leader
        case "rejected": return .rejected
        default: return .unknown
        }
    }

    // MARK: L03RoamLiveData

    public var isSignedIn: Bool { signedIn }
    public var locationAllowed: Bool { allowed }
    public func requestLocation() async -> Bool { locationAnswer }

    public func officialRoutes() async -> CheinLoad<[L03LiveRoute]> {
        routes.isEmpty ? .empty : .loaded(routes)
    }

    /// `.empty` for an id the fixture does not list (the protocol's "route missing or delisted").
    public func officialRoute(id: String) async -> CheinLoad<L03LiveRouteDetail> {
        guard let route = routes.first(where: { $0.id == id }) else { return .empty }
        return .loaded(L03LiveRouteDetail(route: route, stops: stops[id] ?? []))
    }

    public func recentRoams() async -> CheinLoad<[L03LivePast]> {
        recent.isEmpty ? .empty : .loaded(recent)
    }

    public func walkStatus() -> L03LiveWalk { walk }

    public func unfinishedWalkMeters() -> Double? { nil }

    public var areaLabel: String? { area }

    public func nearbyPlaces(radiusMeters: Int) async -> CheinLoad<[L03LivePlace]> {
        places.isEmpty ? .empty : .loaded(places)
    }

    public func nearbyGate() -> L03NearbyGate { gate }

    public func nearbyTeams(radiusMeters: Int) async -> CheinLoad<L03LiveNearby> {
        .loaded(L03LiveNearby(latitude: center.latitude, longitude: center.longitude,
                              radiusMeters: radiusMeters > 0 ? radiusMeters : center.radius,
                              teams: teams, locationHint: center.hint))
    }

    /// Succeeds locally: the team turns 待审核 so the sheet shows the applied state.
    public func applyToTeam(id: String) async -> L03JoinResult {
        guard let index = teams.firstIndex(where: { $0.id == id }) else { return .failed(message: CheinFixtureCopy.refused.zh) }
        let team = teams[index]
        teams[index] = L03LiveTeam(id: team.id, name: team.name, sub: team.sub, blurb: team.blurb, faces: team.faces,
                                   latitude: team.latitude, longitude: team.longitude, status: .pending)
        return .applied
    }
}
#endif
