import Foundation
import SwiftUI
import CheinDesign
import CheinRoute

// MARK: - Walk value types (roam-session). No Core types: the app maps `RoamLiveSessionController` into these.

/// The walk's phase, one to one with the app's walk recorder, plus `signedOut`.
public enum L03WalkPhase: Equatable, Sendable {
    case signedOut
    /// No walk yet; GO starts one (consent first).
    case ready
    /// GO tapped: consent recorded, waiting for the first accepted fix.
    case acquiring
    case active
    case paused
    /// An earlier walk (or an uncertain write) is in the local journal: read the server fact first.
    case recoveryRequired
    case recovering
    case finishing
    case finished
    /// No reviewed walk service for this account / region, or the account changed under the walk.
    case unavailable
    /// The fix was refused or too poor to start.
    case locationDenied
}

/// Why the last walk operation stopped (maps the recorder's error; never shows server text).
public enum L03WalkIssue: Equatable, Sendable {
    case none
    case consentRequired
    case foregroundRequired
    case locationQuality
    /// The system's location permission is off (refused, or switched off during the walk).
    case locationOff
    /// Allowed, but only the approximate position (精确位置 is off in Settings).
    case locationApproximate
    case outOfRange
    case unresolvedVisit
    case recoveryRequired
    case offline
    case other
}

public struct L03WalkPoint: Equatable, Sendable {
    public let latitude: Double
    public let longitude: Double

    public init(latitude: Double, longitude: Double) {
        self.latitude = latitude
        self.longitude = longitude
    }
}

/// One place (据点 or 商户) the walk can visit, as the recorder's `/roam/pois` read returned it.
public struct L03WalkPlace: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let isShop: Bool
    public let point: L03WalkPoint?
    /// Metres still to walk before a visit counts; 0 = in range; nil = no fix or no coordinate yet.
    public let gapMeters: Int?
    /// This walk already recorded the visit.
    public let confirmed: Bool
    /// A visit was sent but its receipt is unknown: locked until the settlement reconciles it.
    public let unresolved: Bool
    /// The place id `poi-detail` reads (据点详情, with the challenge); nil for a registered shop, which has no place page.
    public let detailID: String?
    /// How many people checked in at this shop (the server's total); nil without an answer or with none.
    public let visitors: Int?

    public init(id: String, name: String, isShop: Bool, point: L03WalkPoint?, gapMeters: Int?, confirmed: Bool, unresolved: Bool,
                detailID: String? = nil, visitors: Int? = nil) {
        self.id = id
        self.name = name
        self.isShop = isShop
        self.point = point
        self.gapMeters = gapMeters
        self.confirmed = confirmed
        self.unresolved = unresolved
        self.detailID = detailID
        self.visitors = visitors
    }
}

/// The official route a walk follows (沿这条线路漫游), from the official-route read the app already makes. The server walk
/// takes no route, so the route lives on this phone only: its name for the walk's title, its stops and the line between
/// them on the walk map. Stops without coordinates are left out; with fewer than two there is no line (never invented).
public struct L03WalkRoute: Equatable, Sendable {
    public struct Stop: Equatable, Sendable {
        public let name: String
        public let point: L03WalkPoint

        public init(name: String, point: L03WalkPoint) {
            self.name = name
            self.point = point
        }
    }

    public let id: String
    public let name: String
    /// The located stops, in the order the route read lists them (the order official-route shows).
    public let stops: [Stop]

    public init(id: String, name: String, stops: [Stop]) {
        self.id = id
        self.name = name
        self.stops = stops
    }

    /// From the official-route read: the route's id and name, its stops that carry coordinates.
    public init(detail: L03LiveRouteDetail) {
        let located: [Stop] = detail.stops.compactMap { (stop: L03LiveStop) -> Stop? in
            guard let latitude = stop.latitude, let longitude = stop.longitude,
                  latitude.isFinite, longitude.isFinite, (-90...90).contains(latitude), (-180...180).contains(longitude) else { return nil }
            return Stop(name: stop.name, point: L03WalkPoint(latitude: latitude, longitude: longitude))
        }
        self.init(id: detail.route.id, name: detail.route.name, stops: located)
    }

    /// A line can be drawn: two located stops or more.
    public var drawsLine: Bool { stops.count > 1 }
    /// The line through the stops; empty without two of them.
    public var line: [L03WalkPoint] { drawsLine ? stops.map { $0.point } : [] }
}

/// Which stops of a followed route the walked track has passed.
public enum L03WalkRoutePassed {
    /// A stop counts as passed within this distance of the track.
    public static let nearMeters: Double = 60

    public static func stop(_ stop: L03WalkPoint, track: [L03WalkPoint]) -> Bool {
        track.contains { meters($0, stop) <= nearMeters }
    }

    /// False without a stop to pass.
    public static func all(_ route: L03WalkRoute, track: [L03WalkPoint]) -> Bool {
        !route.stops.isEmpty && route.stops.allSatisfy { stop($0.point, track: track) }
    }

    /// Flat distance: good enough for some tens of metres.
    static func meters(_ a: L03WalkPoint, _ b: L03WalkPoint) -> Double {
        let perDegree: Double = 111_320
        let dy: Double = (a.latitude - b.latitude) * perDegree
        let dx: Double = (a.longitude - b.longitude) * perDegree * cos(a.latitude * .pi / 180)
        return (dx * dx + dy * dy).squareRoot()
    }
}

/// A shop this walk found for the first time (首次发现), after the server recorded the visit.
public struct L03WalkDiscovery: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    /// The place's own picture (https); nil leaves it out.
    public let cover: URL?
    /// The shop gives a coupon for the visit: 领优惠券 opens the coupon wallet.
    public let hasCoupon: Bool

    public init(id: String, name: String, cover: URL?, hasCoupon: Bool) {
        self.id = id
        self.name = name
        self.cover = cover?.scheme?.lowercased() == "https" ? cover : nil
        self.hasCoupon = hasCoupon
    }
}

/// 收集的印章: a place this walk checked in at.
public struct L03WalkStamp: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    /// The place id `poi-detail` reads; nil for a registered shop.
    public let detailID: String?

    public init(id: String, name: String, detailID: String?) {
        self.id = id
        self.name = name
        self.detailID = detailID
    }
}

/// The server settlement of a finished walk. Missing facts stay nil (never shown as 0).
public struct L03WalkResult: Equatable, Sendable {
    /// `roam-record?ts=` of the archived record.
    public let recordID: String
    public let distanceKm: Double
    public let totalXp: Int?
    public let newTiles: Int?
    public let newPlaces: Int?
    public let shops: Int?
    public let tilesEver: Int?
    public let medal: String?
    public let story: String?
    /// What this phone kept of the walk before the recorder let it go; nil when it does not know.
    public let startedAt: Date?
    public let elapsedSeconds: Int?
    public let tiles: Int?
    public let stampCount: Int?
    public let stamps: [L03WalkStamp]
    /// The followed route's name; nil for a free walk.
    public let routeName: String?
    /// Every stop of the followed route was passed.
    public let routeDone: Bool

    public init(recordID: String, distanceKm: Double, totalXp: Int?, newTiles: Int?, newPlaces: Int?, shops: Int?, tilesEver: Int?, medal: String?, story: String?,
                startedAt: Date? = nil, elapsedSeconds: Int? = nil, tiles: Int? = nil, stampCount: Int? = nil, stamps: [L03WalkStamp] = [],
                routeName: String? = nil, routeDone: Bool = false) {
        self.recordID = recordID
        self.distanceKm = distanceKm
        self.totalXp = totalXp
        self.newTiles = newTiles
        self.newPlaces = newPlaces
        self.shops = shops
        self.tilesEver = tilesEver
        self.medal = medal
        self.story = story
        self.startedAt = startedAt
        self.elapsedSeconds = elapsedSeconds
        self.tiles = tiles
        self.stampCount = stampCount
        self.stamps = stamps
        self.routeName = routeName
        self.routeDone = routeDone
    }
}

/// Everything the walk page draws, read in one go after each recorder change.
public struct L03WalkSnapshot: Equatable, Sendable {
    public var phase: L03WalkPhase
    public var issue: L03WalkIssue
    /// Display-only foreground time of a walk started on this screen; nil after a recovery (never invented).
    public var elapsedSeconds: Int?
    /// When the open walk began, from this phone's record.
    public var startedAt: Date?
    public var distanceMeters: Double
    public var tiles: Int
    public var explorationPercent: Int
    public var track: [L03WalkPoint]
    public var fix: L03WalkPoint?
    public var places: [L03WalkPlace]
    public var placesFailed: Bool
    /// The nearby places were read for this walk; before that an empty list says nothing about what is near.
    public var placesRead: Bool
    /// 首次发现: shown once (`discoverySeen`).
    public var discovery: L03WalkDiscovery?
    public var canRetryPlaces: Bool
    public var presenceAvailable: Bool
    public var presenceOn: Bool
    public var presenceError: Bool
    public var pendingActions: Int
    public var canContinueUnstarted: Bool
    public var busy: Bool
    /// 暂停 / 结束漫游 may be used: also while the recorder only waits for a GPS sample (QA-502).
    public var canStop: Bool
    /// 结束漫游 was confirmed but the settlement did not go through (offline): the walk can only be ended, not continued.
    public var endRequested: Bool
    /// 核对 found that the server cannot go on with this walk: it can only be ended (`endClosed`).
    public var canEndClosed: Bool
    /// The walk goes on without a connection: its new tiles wait on this phone and are sent again.
    public var uploadOffline: Bool
    /// The walk keeps recording after Home (session background hold).
    public var continuesInBackground: Bool
    public var result: L03WalkResult?
    /// The official route this walk follows; nil for a free walk and for a walk recovered after the app was closed
    /// (the route is kept with the walk on this phone only while the app runs).
    public var route: L03WalkRoute?

    public init(
        phase: L03WalkPhase, issue: L03WalkIssue = .none, elapsedSeconds: Int? = nil, distanceMeters: Double = 0,
        tiles: Int = 0, explorationPercent: Int = 0, track: [L03WalkPoint] = [], fix: L03WalkPoint? = nil,
        places: [L03WalkPlace] = [], placesFailed: Bool = false, canRetryPlaces: Bool = false,
        presenceAvailable: Bool = false, presenceOn: Bool = false, presenceError: Bool = false,
        pendingActions: Int = 0, canContinueUnstarted: Bool = false, busy: Bool = false,
        continuesInBackground: Bool = false, result: L03WalkResult? = nil, route: L03WalkRoute? = nil,
        canStop: Bool? = nil, endRequested: Bool = false, uploadOffline: Bool = false,
        canEndClosed: Bool = false, placesRead: Bool = false,
        discovery: L03WalkDiscovery? = nil, startedAt: Date? = nil
    ) {
        self.phase = phase
        self.issue = issue
        self.elapsedSeconds = elapsedSeconds
        self.startedAt = startedAt
        self.distanceMeters = distanceMeters
        self.tiles = tiles
        self.explorationPercent = explorationPercent
        self.track = track
        self.fix = fix
        self.places = places
        self.placesFailed = placesFailed
        self.placesRead = placesRead
        self.discovery = discovery
        self.canRetryPlaces = canRetryPlaces
        self.presenceAvailable = presenceAvailable
        self.presenceOn = presenceOn
        self.presenceError = presenceError
        self.pendingActions = pendingActions
        self.canContinueUnstarted = canContinueUnstarted
        self.busy = busy
        self.canStop = canStop ?? !busy
        self.endRequested = endRequested
        self.uploadOffline = uploadOffline
        self.canEndClosed = canEndClosed
        self.continuesInBackground = continuesInBackground
        self.result = result
        self.route = route
    }

    public static let signedOut = L03WalkSnapshot(phase: .signedOut)
}

public enum L03WalkVisitResult: Equatable, Sendable {
    case confirmed
    /// Still `meters` away (nil when unknown).
    case tooFar(meters: Int?)
    /// Sent, receipt unknown: stays locked until settlement.
    case unresolved
    case failed
}

// MARK: - Lane protocol

/// The live walk behind `roam-session`: the app's `RoamLiveSessionController` (consent, GPS track, reveal,
/// presence, place visits, settlement, Live Activity). Writes go only through the recorder's reviewed service.
/// Previews, CheinHost and tests register none and keep the prototype walk.
@MainActor
public protocol L03RoamWalkData: AnyObject {
    /// The location-purpose answer stored on this device (asked once, on the first GO).
    var purposeAccepted: Bool { get }
    func snapshot() -> L03WalkSnapshot
    /// A walk page was newly opened (not returned to): a settled walk whose results were already shown is put away, so
    /// the page starts a new one.
    func opened()
    /// The page appeared: bind the recorder to this account, read the local journal, start observing.
    /// `onChange` runs on every recorder change until `disappear()`.
    func appear(foreground: Bool, onChange: @escaping @MainActor () -> Void)
    /// The page went away: the recorder pauses (as the old walk screen did) and observation stops.
    func disappear()
    func setForeground(_ foreground: Bool)
    /// The explicit GO: records the purpose consent, then starts the walk.
    func start(presence: Bool) async
    /// GO from 沿这条线路漫游: the same start; the route is kept with the new walk on this phone (`snapshot().route`).
    func start(presence: Bool, route: L03WalkRoute?) async
    /// The route read answered after GO: keep `route` with the walk the last GO started, only while that walk is still
    /// the current one and follows no route yet (`L03WalkRouteHandover.accepts`). False when it was not kept.
    func follow(route: L03WalkRoute) -> Bool
    /// One location sample (the page calls it every 3 s while active).
    func pulse() async
    func pause()
    func resume(presence: Bool) async
    /// 同意并开始 on a paused walk whose purpose answer is gone (withdrawn, or a walk kept from an earlier install): the
    /// same consent as the first GO, then the walk goes on. Not saved: the walk stays paused.
    func agreeAndResume(presence: Bool) async
    func recover() async
    /// After a NOT_FOUND recovery of an unstarted walk: keep the local intent (explicit gesture).
    func continueUnstarted()
    func finish() async
    /// 结束漫游 for a walk the server cannot go on with: this phone's record of it is removed and GO is offered again.
    func endClosed()
    func retryPlaces() async
    func visit(placeID: String) async -> L03WalkVisitResult
    /// 分享足迹卡: this phone holds the finished walk, so `sharePicture` has its card.
    var canSharePicture: Bool { get }
    /// The finished walk's picture card (保存到相册 and the system's share), no link; nil without one.
    func sharePicture() -> AnyView?
    /// 首次发现 was closed: it is not shown again.
    func discoverySeen()
    /// Server-confirmed 附近的人 visibility for this walk; nil when the change was not saved.
    func setPresence(visible: Bool) async -> Bool?
}

extension L03RoamWalkData {
    public func opened() {}
    public func endClosed() {}
    public func discoverySeen() {}
    public var canSharePicture: Bool { false }
    public func sharePicture() -> AnyView? { nil }
    public func agreeAndResume(presence: Bool) async { await resume(presence: presence) }
    /// A walk source that keeps no route starts a free walk.
    public func start(presence: Bool, route: L03WalkRoute?) async { await start(presence: presence) }
    public func follow(route: L03WalkRoute) -> Bool { false }
}

/// A route whose read answers after GO (the player tapped 开始漫游 quickly). Pure, so the rules are tested without a view.
public enum L03WalkRouteHandover {
    public enum Step: Equatable, Sendable {
        /// Nothing to do yet: the read has not answered, or the walk does not exist yet (GO, first fix).
        case wait
        /// The walk is under way without a route: hand the route over now.
        case handOver
        /// Stop waiting: nothing awaited, the walk already has a route, or the walk is over or not this one.
        case drop
    }

    public static func step(awaiting: Bool, routeRead: Bool, walkHasRoute: Bool, phase: L03WalkPhase) -> Step {
        guard awaiting, !walkHasRoute else { return .drop }
        switch phase {
        case .ready, .acquiring, .locationDenied: return .wait
        case .active, .paused: return routeRead ? .handOver : .wait
        default: return .drop
        }
    }

    /// The walk source keeps a late route only for the walk the last GO started, while it is the current walk and has
    /// no route yet.
    public static func accepts(started: String?, current: String?, following: Bool) -> Bool {
        guard let started, let current, !started.isEmpty else { return false }
        return started == current && !following
    }

    /// The failed route read is said once, and only to a player whose walk is or will be the free walk of this GO.
    public static func saysFailure(awaitingOrBeforeGo: Bool, walkHasRoute: Bool) -> Bool {
        awaitingOrBeforeGo && !walkHasRoute
    }
}

/// What the walk map draws behind the HUD. Coordinates are the walk's own (the server datum, GCJ-02), unchanged.
public struct L03WalkMapScene: Equatable, Sendable {
    public var track: [L03WalkPoint]
    public var fix: L03WalkPoint?
    public var places: [L03WalkPlace]
    /// The followed official route: its line and stops under the track.
    public var route: L03WalkRoute?
    /// The controls over the map (`L03MapFreeArea`): the surface uses it as the map's safe-area padding.
    public var free: L03MapFreeArea
    /// A still map card (roam-start, the results): no gestures, framed on the route, the track or the places it draws.
    public var fitsRoute: Bool
    /// Changes when 定位 was tapped: the map goes back to the player.
    public var recenter: Int
    /// Names under the pins (the city map); the walk map keeps them off.
    public var names: Bool

    public init(track: [L03WalkPoint], fix: L03WalkPoint?, places: [L03WalkPlace], route: L03WalkRoute? = nil, free: L03MapFreeArea = .walk,
                fitsRoute: Bool = false, recenter: Int = 0, names: Bool = false) {
        self.track = track
        self.fix = fix
        self.places = places
        self.route = route
        self.free = free
        self.fitsRoute = fitsRoute
        self.recenter = recenter
        self.names = names
    }

    /// Something to frame: a line of two points, or a place.
    public var hasContent: Bool { track.count > 1 || route?.drawsLine == true || places.contains { $0.point != nil } }
}

/// The app's real map for `roam-session` (the 漫游 tab's dark flat MapKit map: route line, this walk's fog,
/// place pins, the user's location). CheinUI never imports MapKit; without a registered surface (previews,
/// CheinHost, tests) the walk keeps the `L03Map` art canvas.
@MainActor
public protocol L03RoamMapSurface: AnyObject {
    /// `onPlace` gets the tapped place's `L03WalkPlace.id`.
    func walkMap(_ scene: L03WalkMapScene, onPlace: @escaping @MainActor (String) -> Void) -> AnyView
}

/// Rollback switch for the walk port: `true` sends `roam-session` back to the app's old walk recorder screen
/// even when `L03RoamWalkData` is registered. Kept until the native walk is accepted on device.
public enum L03WalkSwitch {
    nonisolated(unsafe) public static var useAppRecorder = false
}

enum L03WalkWire {
    @MainActor static var data: L03RoamWalkData? { l03Live(L03RoamWalkData.self) }
    @MainActor static var map: L03RoamMapSurface? { l03Live(L03RoamMapSurface.self) }
    /// The native walk renders when a live walk is registered and the rollback switch is off.
    @MainActor static var native: Bool { data != nil && !L03WalkSwitch.useAppRecorder }
}

/// 原地停留中 (mini-program `utils/roam-idle.js`): less than 3 m from one point for 60 s. A word on the page only; time,
/// distance and tiles do not read it.
struct L03WalkIdle {
    static let radius: Double = 3
    static let hold: TimeInterval = 60
    private var anchor: L03WalkPoint?
    private var since: Date = .distantPast

    mutating func update(_ point: L03WalkPoint?, now: Date) -> Bool {
        guard let point else {
            reset()
            return false
        }
        guard let anchor, now >= since, L03WalkRoutePassed.meters(anchor, point) < Self.radius else {
            self.anchor = point
            since = now
            return false
        }
        return now.timeIntervalSince(since) >= Self.hold
    }

    mutating func reset() {
        anchor = nil
        since = .distantPast
    }
}

/// Observes one `L03RoamWalkData` for the walk page.
@MainActor
final class L03WalkModel: ObservableObject {
    @Published private(set) var snap: L03WalkSnapshot = .signedOut
    /// The player stands still on a walk under way.
    @Published private(set) var idle = false
    private var still = L03WalkIdle()
    private weak var data: L03RoamWalkData?
    /// Coming back from 查看本次记录 binds again and keeps the results on screen.
    private var wasBound = false

    func bind(_ data: L03RoamWalkData, foreground: Bool) {
        if !wasBound {
            wasBound = true
            data.opened()
        }
        self.data = data
        data.appear(foreground: foreground) { [weak self] in self?.refresh() }
        refresh()
    }

    func refresh() {
        guard let data else { return }
        let next: L03WalkSnapshot = data.snapshot()
        if next != snap { snap = next }
        // Off a walk under way there is no point to wait at.
        let standing: Bool = still.update(next.phase == .active ? next.fix : nil, now: Date())
        if standing != idle { idle = standing }
    }

    func unbind() {
        data?.disappear()
        data = nil
    }
}
