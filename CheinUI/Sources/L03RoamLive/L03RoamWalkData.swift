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

    public init(id: String, name: String, isShop: Bool, point: L03WalkPoint?, gapMeters: Int?, confirmed: Bool, unresolved: Bool) {
        self.id = id
        self.name = name
        self.isShop = isShop
        self.point = point
        self.gapMeters = gapMeters
        self.confirmed = confirmed
        self.unresolved = unresolved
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

    public init(recordID: String, distanceKm: Double, totalXp: Int?, newTiles: Int?, newPlaces: Int?, shops: Int?, tilesEver: Int?, medal: String?, story: String?) {
        self.recordID = recordID
        self.distanceKm = distanceKm
        self.totalXp = totalXp
        self.newTiles = newTiles
        self.newPlaces = newPlaces
        self.shops = shops
        self.tilesEver = tilesEver
        self.medal = medal
        self.story = story
    }
}

/// Everything the walk page draws, read in one go after each recorder change.
public struct L03WalkSnapshot: Equatable, Sendable {
    public var phase: L03WalkPhase
    public var issue: L03WalkIssue
    /// Display-only foreground time of a walk started on this screen; nil after a recovery (never invented).
    public var elapsedSeconds: Int?
    public var distanceMeters: Double
    public var tiles: Int
    public var explorationPercent: Int
    public var track: [L03WalkPoint]
    public var fix: L03WalkPoint?
    public var places: [L03WalkPlace]
    public var placesFailed: Bool
    public var canRetryPlaces: Bool
    public var presenceAvailable: Bool
    public var presenceOn: Bool
    public var presenceError: Bool
    public var pendingActions: Int
    public var canContinueUnstarted: Bool
    public var busy: Bool
    /// The walk keeps recording after Home (session background hold).
    public var continuesInBackground: Bool
    public var result: L03WalkResult?

    public init(
        phase: L03WalkPhase, issue: L03WalkIssue = .none, elapsedSeconds: Int? = nil, distanceMeters: Double = 0,
        tiles: Int = 0, explorationPercent: Int = 0, track: [L03WalkPoint] = [], fix: L03WalkPoint? = nil,
        places: [L03WalkPlace] = [], placesFailed: Bool = false, canRetryPlaces: Bool = false,
        presenceAvailable: Bool = false, presenceOn: Bool = false, presenceError: Bool = false,
        pendingActions: Int = 0, canContinueUnstarted: Bool = false, busy: Bool = false,
        continuesInBackground: Bool = false, result: L03WalkResult? = nil
    ) {
        self.phase = phase
        self.issue = issue
        self.elapsedSeconds = elapsedSeconds
        self.distanceMeters = distanceMeters
        self.tiles = tiles
        self.explorationPercent = explorationPercent
        self.track = track
        self.fix = fix
        self.places = places
        self.placesFailed = placesFailed
        self.canRetryPlaces = canRetryPlaces
        self.presenceAvailable = presenceAvailable
        self.presenceOn = presenceOn
        self.presenceError = presenceError
        self.pendingActions = pendingActions
        self.canContinueUnstarted = canContinueUnstarted
        self.busy = busy
        self.continuesInBackground = continuesInBackground
        self.result = result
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
    /// The page appeared: bind the recorder to this account, read the local journal, start observing.
    /// `onChange` runs on every recorder change until `disappear()`.
    func appear(foreground: Bool, onChange: @escaping @MainActor () -> Void)
    /// The page went away: the recorder pauses (as the old walk screen did) and observation stops.
    func disappear()
    func setForeground(_ foreground: Bool)
    /// The explicit GO: records the purpose consent, then starts the walk.
    func start(presence: Bool) async
    /// One location sample (the page calls it every 3 s while active).
    func pulse() async
    func pause()
    func resume(presence: Bool) async
    func recover() async
    /// After a NOT_FOUND recovery of an unstarted walk: keep the local intent (explicit gesture).
    func continueUnstarted()
    func finish() async
    func retryPlaces() async
    func visit(placeID: String) async -> L03WalkVisitResult
    /// Server-confirmed 附近的人 visibility for this walk; nil when the change was not saved.
    func setPresence(visible: Bool) async -> Bool?
}

/// What the walk map draws behind the HUD. Coordinates are the walk's own (the server datum, GCJ-02), unchanged.
public struct L03WalkMapScene: Equatable, Sendable {
    public var track: [L03WalkPoint]
    public var fix: L03WalkPoint?
    public var places: [L03WalkPlace]
    /// The controls over the map (`L03MapFreeArea`): the surface uses it as the map's safe-area padding.
    public var free: L03MapFreeArea

    public init(track: [L03WalkPoint], fix: L03WalkPoint?, places: [L03WalkPlace], free: L03MapFreeArea = .walk) {
        self.track = track
        self.fix = fix
        self.places = places
        self.free = free
    }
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

/// Observes one `L03RoamWalkData` for the walk page.
@MainActor
final class L03WalkModel: ObservableObject {
    @Published private(set) var snap: L03WalkSnapshot = .signedOut
    private weak var data: L03RoamWalkData?

    func bind(_ data: L03RoamWalkData, foreground: Bool) {
        self.data = data
        data.appear(foreground: foreground) { [weak self] in self?.refresh() }
        refresh()
    }

    func refresh() {
        guard let data else { return }
        let next: L03WalkSnapshot = data.snapshot()
        if next != snap { snap = next }
    }

    func unbind() {
        data?.disappear()
        data = nil
    }
}
