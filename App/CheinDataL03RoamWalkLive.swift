import Foundation
import CoreLocation
import SwiftUI
import MapKit
import CheinRoute
import CheinDesign
import L03RoamLive
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// Live walk for the native `roam-session` page, on the same recorder the old walk screen drives
/// (`RoamLiveSessionView` → `AppSession.makeRoamLiveSessionController()`):
/// - consent: the stored `roamLivePurposeAcceptedV1` answer + the controller's `locationConsent` hook
///   (`ensureRoamLocationAgree`), started inside `SessionOfflineSyncModel.performWriteOptIn` like the old GO;
/// - walk: `prepare` / `start` / `pulse` (every 3 s from the page) / `pause` / `resume` / `recover` /
///   `continueUnstartedRoam` / `finish`, foreground via `setForeground` (background hold keeps pulsing);
/// - places: the controller's `/roam/pois` read, `discover` / `visitShop`, `retryNearbyRead`;
/// - presence: `setRoamPresenceVisibility` (server-confirmed) → `setPresenceSharing`;
/// - settlement: the controller archives the fact; the in-memory tile times go through
///   `RoamFinishedRecordsUpload` once per server session; the widget board reads the new history;
/// - Live Activity: already attached to the controller by `makeRoamLiveSessionController()`.
/// No new endpoints; every write is the controller's reviewed service.
@MainActor final class L03RoamWalkLive: L03RoamWalkData {
    private weak var session: AppSession?
    private var controller: RoamLiveSessionController?
    private var observer: (@MainActor () -> Void)?
    /// Distance and settlement facts frozen before the controller clears the record on archive.
    private var lastDistanceMeters: Double = 0
    private var lastPlaceCount = 0
    /// What the results show and the recorder forgets when it archives the walk; all of one walk (`lastKey`).
    private var lastKey: String?
    private var lastStart: Date?
    private var lastElapsed: Int?
    private var lastTiles: Int?
    private var lastTrack: [RoamHistoryPoint] = []
    /// The places this walk checked in at, in that order. Kept: the nearby list moves on with the player.
    private var stamps: [L03WalkStamp] = []
    private var uploadedSessions: Set<Int> = []
    private var publishedSessions: Set<Int> = []
    /// The settled walk whose results a walk page has shown.
    private var shownSession: Int?
    /// 沿这条线路漫游: the official route of the walk started with it, keyed by that walk's client session key. Memory
    /// only (the server walk takes no route): a walk recovered after the app was closed, or any other walk, shows none.
    private var followed: (key: String, route: L03WalkRoute)?
    /// The client key of the walk the last GO started (a late route read may only join that walk).
    private var startedKey: String?
    /// A start is running (the recorder turns active before it returns): a route that arrives meanwhile waits here.
    private var starting = false
    private var lateRoute: L03WalkRoute?
    /// The walk was paused by the player or by leaving the page, not by a fault: an earlier error is not its reason.
    private var pausedWithoutFault = false
    /// 让附近的人看到我 is not in 1.0: the app's own gate sends no `api/roam/presence` and refuses to turn the visibility
    /// on, so the switch could only fail. Not offered: no switch, no banner, no request. Off stays possible.
    private static let nearbyPresenceOffered = false
    /// 人来过 per place id of this walk's shops, and the shops already asked for (once per walk; a failed read shows nothing).
    private var visitors: [String: Int] = [:]
    private var visitorsAsked: Set<RoamPlayerExtrasService.VisitorSource> = []
    private static let purposeKey = "roamLivePurposeAcceptedV1"

    init(session: AppSession) {
        self.session = session
    }

    private var signedIn: Bool { session?.account != nil }

    /// The session's one retained walk recorder (shared with the old walk screen while it still exists). Asked for each
    /// time: the session drops its recorder when the account, its token or its role changes, and the dropped one stays
    /// unavailable for good, so a kept copy would answer 漫游暂不可用 to the next account until the app is closed.
    private func recorder() -> RoamLiveSessionController? {
        guard let session, signedIn else { return nil }
        let current: RoamLiveSessionController = session.makeRoamLiveSessionController()
        guard current !== controller else { return current }
        controller?.onChange = nil
        controller = current
        forgetWalk()
        pausedWithoutFault = false
        if observer != nil {
            // The walk page is open: bind the new recorder as `appear` does.
            current.prepare()
            current.onChange = { [weak self] in self?.changed() }
        }
        return current
    }

    /// What this adapter remembers of one walk (never shown for the next walk or another account).
    private func forgetWalk() {
        shownSession = nil
        followed = nil
        startedKey = nil
        lastDistanceMeters = 0
        lastPlaceCount = 0
        forgetFacts()
        visitors = [:]
        visitorsAsked = []
    }

    private func forgetFacts() {
        lastKey = nil
        lastStart = nil
        lastElapsed = nil
        lastTiles = nil
        lastTrack = []
        stamps = []
    }

    var purposeAccepted: Bool { UserDefaults.standard.bool(forKey: Self.purposeKey) }

    // MARK: observe

    func opened() {
        guard let owner = controller, owner.phase == .finished,
              let shown = shownSession, shown == owner.completedHistory?.serverSessionID else { return }
        owner.startOver()
        guard owner.phase != .finished else { return }
        forgetWalk()
    }

    func appear(foreground: Bool, onChange: @escaping @MainActor () -> Void) {
        let current: RoamLiveSessionController? = recorder()
        observer = onChange
        guard let owner = current else { onChange(); return }
        owner.onChange = { [weak self] in self?.changed() }
        ActiveSessionStore.shared.setRoamScreenVisible(true)
        L03FogMemoryLive.shared.load(session: session) // ui-1 fog-memory: earlier walks, background read
        owner.setForeground(foreground)
        owner.prepare()
        changed()
    }

    func disappear() {
        ActiveSessionStore.shared.setRoamScreenVisible(false)
        if let owner = controller {
            pauseQuietly(owner) { owner.pause() }
            owner.onChange = nil
        }
        observer = nil
    }

    func setForeground(_ foreground: Bool) {
        if let owner = controller { pauseQuietly(owner) { owner.setForeground(foreground) } }
        changed()
    }

    /// Runs a step that may pause the walk and remembers that no fault did.
    private func pauseQuietly(_ owner: RoamLiveSessionController, _ step: () -> Void) {
        let walking: Bool = owner.phase == .active
        step()
        if walking, owner.phase == .paused { pausedWithoutFault = true }
    }

    private func changed() {
        if let owner = controller {
            if let record = owner.record { keep(record, owner) }
            if owner.phase == .finished { settled(owner) }
            if owner.phase == .active, observer != nil { readVisitors(owner) }
        }
        observer?()
    }

    /// `api/roam/shop/visitors` for the shops the walk lists (1 = roam place, 2 = registered shop), at most 20 of a kind
    /// per read, the service's own limit; the rest follows with the next change.
    private func readVisitors(_ owner: RoamLiveSessionController) {
        typealias Source = RoamPlayerExtrasService.VisitorSource
        let registered: [Source] = owner.registeredShops.map { Source(sourceType: 2, sourceID: $0.id) }
        let places: [Source] = owner.places.filter { $0.type == 2 && $0.isSupported && !$0.isDemoBrowse }
            .map { Source(sourceType: 1, sourceID: $0.id) }
        let batch: [Source] = [registered, places].flatMap { (group: [Source]) -> ArraySlice<Source> in
            group.filter { !visitorsAsked.contains($0) }.prefix(RoamPlayerExtrasService.visitorSourceMax)
        }
        guard !batch.isEmpty, let client = session?.playerCapabilityClient() else { return }
        visitorsAsked.formUnion(batch)
        Task { [weak self, weak owner] in
            let rows = await RoamPlayerExtrasService(client: client).visitors(for: batch)
            guard let self, let owner, self.controller === owner, !rows.isEmpty else { return }
            for (source, row) in rows {
                self.visitors[(source.sourceType == 2 ? Self.registeredPrefix : "") + String(source.sourceID)] = row.total
            }
            self.observer?()
        }
    }

    private func keep(_ record: RoamLiveRecord, _ owner: RoamLiveSessionController) {
        if lastKey != record.clientSessionKey {
            forgetFacts()
            lastKey = record.clientSessionKey
        }
        lastDistanceMeters = record.distanceMeters
        lastPlaceCount = record.confirmedPOIIDs.count + record.confirmedShops.count
        lastStart = record.startedAt
        lastTiles = record.allTiles.count
        // Unknown while the walk is being settled: the last known time stays.
        if let elapsed = owner.localForegroundElapsedSeconds {
            lastElapsed = elapsed
        } else if owner.phase == .active, record.pendingWrite == nil {
            lastElapsed = nil // A recovered walk: its time is not known, so none is shown.
        }
        if owner.track.count >= lastTrack.count { lastTrack = owner.track }
        guard lastPlaceCount > stamps.count else { return }
        for place in places(owner) where place.confirmed && !stamps.contains(where: { $0.id == place.id }) {
            stamps.append(L03WalkStamp(id: place.id, name: place.name, detailID: place.detailID))
        }
    }

    // MARK: snapshot

    func snapshot() -> L03WalkSnapshot {
        guard signedIn, let owner = recorder() else { return .signedOut }
        let record: RoamLiveRecord? = owner.record
        let fix: L03WalkPoint? = owner.lastFix.map { L03WalkPoint(latitude: $0.coordinate.latitude, longitude: $0.coordinate.longitude) }
        // The open walk's own points, also while a sample or a write runs (`currentRouteTrack` is nil whenever the
        // recorder is busy, so the line went away and came back with every sample).
        let route: [RoamHistoryPoint] = record == nil ? finishedTrack(owner) : owner.track
        let track: [L03WalkPoint] = route.map { L03WalkPoint(latitude: $0.lat, longitude: $0.lng) }
        return L03WalkSnapshot(
            phase: Self.phase(owner.phase),
            issue: currentIssue(owner),
            elapsedSeconds: owner.localForegroundElapsedSeconds,
            distanceMeters: record?.distanceMeters ?? (owner.phase == .finished ? lastDistanceMeters : 0),
            tiles: record?.allTiles.count ?? 0,
            explorationPercent: owner.explorationPercent,
            track: track,
            fix: fix,
            places: places(owner),
            placesFailed: owner.nearbyReadFailed,
            canRetryPlaces: owner.canRetryNearbyRead,
            presenceAvailable: Self.nearbyPresenceOffered && owner.presenceAvailable,
            presenceOn: Self.nearbyPresenceOffered && owner.presenceEnabled,
            presenceError: Self.nearbyPresenceOffered && owner.presenceError,
            pendingActions: owner.pendingActionCount,
            canContinueUnstarted: owner.canContinueUnstartedRoam,
            busy: owner.busy,
            continuesInBackground: owner.continuesInBackground,
            result: result(owner),
            route: followedRoute(owner),
            canStop: owner.canStop,
            endRequested: record?.finishRequested == true,
            uploadOffline: Self.issue(owner.uploadError) == .offline,
            canEndClosed: owner.canPutAwayClosedWalk,
            placesRead: owner.nearbyWasRead,
            discovery: discovery(owner),
            startedAt: record?.startedAt
        )
    }

    /// The settled walk's line. The recorder drops its copy when the app leaves the foreground, this one stays.
    private func finishedTrack(_ owner: RoamLiveSessionController) -> [RoamHistoryPoint] {
        guard owner.phase == .finished else { return [] }
        if let points = owner.finishedRouteTrack, !points.isEmpty { return points }
        return lastTrack
    }

    /// The shop the recorder marks after a recorded visit to a place the server had not listed as found.
    private func discovery(_ owner: RoamLiveSessionController) -> L03WalkDiscovery? {
        guard owner.phase == .active || owner.phase == .paused, let place = owner.firstShopDiscovery else { return nil }
        return L03WalkDiscovery(id: String(place.id), name: place.name, cover: place.coverImage.flatMap { URL(string: $0) },
                                hasCoupon: (place.couponTemplateId ?? 0) > 0)
    }

    /// The route kept with this walk; nil when the recorder's walk is not the one it was started with.
    private func followedRoute(_ owner: RoamLiveSessionController) -> L03WalkRoute? {
        guard let followed, let record = owner.record, record.clientSessionKey == followed.key else { return nil }
        return followed.route
    }

    /// Registered shops (`/roam/registered-shops` nodes, old screen's 商户 strip) carry this id prefix so `visit`
    /// sends them through `visitRegisteredShop` instead of the `/roam/pois` place path.
    private static let registeredPrefix = "reg-"

    private func places(_ owner: RoamLiveSessionController) -> [L03WalkPlace] {
        let rows: [RoamPlace] = owner.places.filter { $0.isSupported && !$0.isDemoBrowse }
        let registered: [L03WalkPlace] = owner.registeredShops.map { (shop: RoamRouteNode) -> L03WalkPlace in
            let point: L03WalkPoint? = shop.coordinate.map { (c: RoamCoordinate) -> L03WalkPoint in
                L03WalkPoint(latitude: c.latitude, longitude: c.longitude)
            }
            return L03WalkPlace(
                id: Self.registeredPrefix + String(shop.id),
                name: shop.addressName,
                isShop: true,
                point: point,
                gapMeters: owner.registeredShopGap(shop),
                confirmed: owner.registeredShopConfirmed(shop),
                unresolved: owner.registeredShopUnresolved(shop),
                visitors: visitors[Self.registeredPrefix + String(shop.id)]
            )
        }
        return registered + rows.map { place in
            let shop: Bool = place.type == 2
            let point: L03WalkPoint? = place.coordinate.map { L03WalkPoint(latitude: $0.latitude, longitude: $0.longitude) }
            return L03WalkPlace(
                id: String(place.id),
                name: place.name,
                isShop: shop,
                point: point,
                gapMeters: owner.gapMeters(place, shop: shop),
                confirmed: owner.actionConfirmed(place, shop: shop),
                unresolved: owner.actionUnresolved(place, shop: shop),
                detailID: String(place.id),
                visitors: visitors[String(place.id)]
            )
        }
    }

    private func result(_ owner: RoamLiveSessionController) -> L03WalkResult? {
        guard owner.phase == .finished, let fact = owner.settlement, fact.hasCompleteSettlement, let settlement = fact.result else { return nil }
        // QA-260: 查看本次记录 opens the settled server session (`roam-record/server:<id>`, api/roam/passport/record),
        // the same source the 漫游记录 row reads, not a device-history lookup that a just-finished walk may not be in yet.
        let recordID: String = owner.completedHistory.map { reference in
            reference.serverSessionID > 0 ? "server:" + String(reference.serverSessionID) : String(reference.timestamp)
        } ?? ""
        let route: L03WalkRoute? = followed.flatMap { $0.key == lastKey ? $0.route : nil }
        let line: [L03WalkPoint] = finishedTrack(owner).map { L03WalkPoint(latitude: $0.lat, longitude: $0.lng) }
        return L03WalkResult(
            recordID: recordID,
            distanceKm: max(0, lastDistanceMeters) / 1000,
            totalXp: settlement.totalXp,
            newTiles: settlement.newTiles,
            newPlaces: settlement.newPois,
            shops: settlement.sessionShops,
            tilesEver: settlement.tilesEver,
            medal: settlement.medal ?? settlement.shopMedal?.name,
            story: settlement.routeStory,
            startedAt: lastStart,
            elapsedSeconds: lastElapsed,
            tiles: lastTiles,
            stampCount: lastKey == nil ? nil : lastPlaceCount,
            stamps: stamps,
            routeName: route?.name,
            routeDone: route.map { L03WalkRoutePassed.all($0, track: line) } ?? false
        )
    }

    private static func phase(_ phase: RoamLivePhase) -> L03WalkPhase {
        switch phase {
        case .ready: return .ready
        case .acquiring: return .acquiring
        case .active: return .active
        case .paused: return .paused
        case .recoveryRequired: return .recoveryRequired
        case .recovering: return .recovering
        case .finishing: return .finishing
        case .finished: return .finished
        case .unavailable: return .unavailable
        case .locationDenied: return .locationDenied
        }
    }

    /// Refused before the start or switched off during the walk: the recorder only pauses, so the permission is read here.
    private func currentIssue(_ owner: RoamLiveSessionController) -> L03WalkIssue {
        guard owner.phase == .paused || owner.phase == .locationDenied else { return Self.issue(owner.error) }
        let access: CLAuthorizationStatus = CLLocationManager().authorizationStatus
        if access == .denied || access == .restricted { return .locationOff }
        if CLLocationManager().accuracyAuthorization == .reducedAccuracy, owner.phase == .locationDenied || !pausedWithoutFault {
            return .locationApproximate
        }
        if owner.phase == .paused, pausedWithoutFault { return .none }
        return Self.issue(owner.error)
    }

    private static func issue(_ error: Error?) -> L03WalkIssue {
        guard let error else { return .none }
        if let failure = error as? RoamLiveFailure {
            switch failure {
            case .consentRequired: return .consentRequired
            case .foregroundRequired: return .foregroundRequired
            case .locationQuality: return .locationQuality
            case .outOfRange: return .outOfRange
            case .unresolvedVisit: return .unresolvedVisit
            case .recoveryRequired, .journalUnavailable: return .recoveryRequired
            case .unavailable, .staleIdentity, .capacityReached: return .other
            }
        }
        if let urlError = error as? URLError, HTTPRequestRetrySupport.isTransientTransportError(urlError) { return .offline }
        return .other
    }

    // MARK: walk

    func start(presence: Bool) async {
        await start(presence: presence, route: nil)
    }

    func start(presence: Bool, route: L03WalkRoute?) async {
        guard let owner = recorder() else { return }
        starting = true
        pausedWithoutFault = false
        lateRoute = nil
        // The page's 同意并开始 card is the explicit purpose answer (old screen: inline consent card).
        UserDefaults.standard.set(true, forKey: Self.purposeKey)
        if CLLocationManager().authorizationStatus == .notDetermined {
            CYPermissionSystemPrompt.notePrimed(.location)
        }
        let target: AppSession? = session
        let walking = owner.record != nil
        await SessionOfflineSyncModel.shared.performWriteOptIn(
            environmentSession: target,
            routes: ["/api/roam/reveal", "/api/compliance/consents"]
        ) {
            await owner.start(purposeAccepted: true, presenceAccepted: Self.nearbyPresenceOffered && presence && !AgeSessionGate.shared.closed)
        }
        let kept: L03WalkRoute? = route ?? lateRoute
        starting = false
        lateRoute = nil
        if !walking, let record = owner.record {
            session?.recordUsage(.roamStarted)
            // Kept with the walk this GO started (its client key); a free walk replaces an earlier route.
            followed = kept.map { (picked: L03WalkRoute) in (key: record.clientSessionKey, route: picked) }
            startedKey = record.clientSessionKey
        }
        changed()
    }

    func follow(route: L03WalkRoute) -> Bool {
        // Still inside this GO's start: the route joins the walk the start creates.
        if starting {
            lateRoute = route
            return true
        }
        let current: String? = controller?.record?.clientSessionKey
        let following: Bool = followed.map { $0.key == current } ?? false
        guard L03WalkRouteHandover.accepts(started: startedKey, current: current, following: following), let key = current else { return false }
        followed = (key: key, route: route)
        changed()
        return true
    }

    func pulse() async {
        guard let owner = controller else { return }
        await owner.pulse()
    }

    func pause() {
        guard let owner = controller else { return }
        pauseQuietly(owner) { owner.pause() }
        changed()
    }

    func resume(presence: Bool) async {
        guard let owner = controller else { return }
        pausedWithoutFault = false
        await owner.resume(purposeAccepted: purposeAccepted, presenceAccepted: Self.nearbyPresenceOffered && presence && !AgeSessionGate.shared.closed)
    }

    func agreeAndResume(presence: Bool) async {
        guard let owner = controller, owner.phase == .paused else { return }
        pausedWithoutFault = false // From here a failed save is the reason, also on a walk the player paused.
        do {
            try await owner.locationConsent?()
        } catch {
            // Not saved: the recorder answers `consentRequired`, which the page shows; the walk stays paused.
            await owner.resume(purposeAccepted: false)
            return
        }
        // The account or the walk may have changed while the answer was saved.
        guard owner === controller, owner.phase == .paused else { return }
        UserDefaults.standard.set(true, forKey: Self.purposeKey)
        await resume(presence: presence)
    }

    func recover() async {
        guard let owner = recorder() else { return }
        pausedWithoutFault = false
        if owner.record == nil { owner.prepare() }
        await owner.recover()
    }

    func continueUnstarted() {
        controller?.continueUnstartedRoam()
    }

    func finish() async {
        guard let owner = controller else { return }
        if let record = owner.record { keep(record, owner) }
        await owner.finish()
        changed()
    }

    func endClosed() {
        guard let owner = controller else { return }
        owner.putAwayClosedWalk()
        if owner.record == nil { forgetWalk() }
        changed()
    }

    func retryPlaces() async {
        guard let owner = controller else { return }
        await owner.retryNearbyRead()
    }

    /// A sample or a read may be running (the recorder takes one every 3 s): the check-in waits for it instead of being
    /// dropped as failed. Not longer than ten seconds.
    private func waitUntilFree(_ owner: RoamLiveSessionController) async {
        for _ in 0..<100 where owner.busy {
            do { try await Task.sleep(for: .milliseconds(100)) } catch { return }
        }
    }

    func visit(placeID: String) async -> L03WalkVisitResult {
        if let owner = controller { await waitUntilFree(owner) }
        if placeID.hasPrefix(Self.registeredPrefix) {
            guard let owner = controller, let raw = Int(placeID.dropFirst(Self.registeredPrefix.count)),
                  let shop = owner.registeredShops.first(where: { $0.id == raw }) else { return .failed }
            await owner.visitRegisteredShop(shop)
            if owner.registeredShopConfirmed(shop) { return .confirmed }
            if owner.registeredShopUnresolved(shop) { return .unresolved }
            if let failure = owner.error as? RoamLiveFailure, failure == .outOfRange {
                return .tooFar(meters: owner.registeredShopGap(shop))
            }
            return .failed
        }
        guard let owner = controller, let raw = Int(placeID),
              let place = owner.places.first(where: { $0.id == raw }) else { return .failed }
        let shop: Bool = place.type == 2
        let known = owner.actionConfirmed(place, shop: shop)
        if shop { await owner.visitShop(place) } else { await owner.discover(place) }
        if owner.actionConfirmed(place, shop: shop) {
            if !known { session?.recordUsage(.roamPlaceReached(placeID: place.id)) }
            return .confirmed
        }
        if owner.actionUnresolved(place, shop: shop) { return .unresolved }
        if let failure = owner.error as? RoamLiveFailure, failure == .outOfRange {
            return .tooFar(meters: owner.gapMeters(place, shop: shop))
        }
        return .failed
    }

    var canSharePicture: Bool {
        guard let owner = controller, owner.phase == .finished, let kept = owner.completedHistory else { return false }
        return kept.timestamp > 0
    }

    func sharePicture() -> AnyView? {
        guard canSharePicture, let kept = controller?.completedHistory else { return nil }
        // The same card 存成图片 of 本次漫游 opens.
        return AnyView(L04RecordPictureSheet(session: session, timestamp: kept.timestamp))
    }

    func discoverySeen() {
        controller?.consumeFirstShopDiscovery()
    }

    func setPresence(visible: Bool) async -> Bool? {
        // Turning it off is always allowed.
        guard !visible || Self.nearbyPresenceOffered else { return nil }
        guard let session, let owner = controller,
              owner.phase == .active || owner.phase == .paused, owner.presenceAvailable else { return nil }
        let saved: Bool? = await session.setRoamPresenceVisibility(sessionID: owner.record?.sessionID, visible: visible)
        if let saved { owner.setPresenceSharing(saved) }
        return saved
    }

    // MARK: settlement side effects (old screen `settledSessionChanged`)

    private func settled(_ owner: RoamLiveSessionController) {
        guard let id = owner.completedHistory?.serverSessionID else { return }
        if observer != nil { shownSession = id }
        if publishedSessions.insert(id).inserted {
            session?.recordUsage(.roamFinished(sessionID: id, shops: owner.settlement?.result?.sessionShops ?? 0, places: lastPlaceCount))
            let reader: RoamFinishedHistoryReader = owner.makeFinishedHistoryReader()
            QuestWidgetBoardPublisher.roamHistory((try? reader.history()) ?? [])
        }
        // The finish already settled. This posts the in-memory tile times and does not change that outcome.
        if let session, let bundle = owner.settledSessionArchive, uploadedSessions.insert(id).inserted {
            let upload: @MainActor (RoamSettledSessionArchive) async -> Void = RoamFinishedRecordsUpload.install(on: session)
            Task { await upload(bundle) }
        }
    }
}

// MARK: roam-session map

/// The walk's real map, as the 漫游 tab draws it (`CityMapLayer`): MapKit standard, flat, muted, no POIs, dark.
/// Track, places and fog cells are GCJ-02 and are drawn unchanged, like CityKit and the old walk screen do.
extension L03RoamWalkLive: L03RoamMapSurface {
    func walkMap(_ scene: L03WalkMapScene, onPlace: @escaping @MainActor (String) -> Void) -> AnyView {
        let record: RoamLiveRecord? = controller?.record
        let fog: FogPresentation? = RoamLiveFogProjection.make(record: record, owner: record?.clientSessionKey).map { FogPresentation($0) }
        let map = L03WalkRealMap(scene: scene, fog: fog, memory: L03FogMemoryLive.shared,
                                 identity: session?.roamTileMemoryReader.identity, onPlace: onPlace)
        // roam-start and the city map show the earlier walks' ground too (the walk page starts the same read itself).
        return AnyView(map.task { [weak self] in L03FogMemoryLive.shared.load(session: self?.session) })
    }
}

private struct L03WalkRealMap: View {
    let scene: L03WalkMapScene
    let fog: FogPresentation?
    /// ui-1 fog-memory: earlier walks' tiles for `identity` only (L03FogMemoryOverlay in CheinDataL03RoamLiveLive.swift).
    @ObservedObject var memory: L03FogMemoryLive
    let identity: RoamExperienceIdentity?
    let onPlace: @MainActor (String) -> Void
    @State private var position: MapCameraPosition = .userLocation(fallback: .automatic)
    @State private var selection: String?
    @State private var cameraRevision = 0

    var body: some View {
        GeometryReader { geometry in
            MapReader { proxy in
                Map(position: $position, selection: $selection) {
                    UserAnnotation()
                    // 沿这条线路漫游: the followed route under the walk's own track, from the route read's coordinates.
                    if let route = scene.route {
                        if route.drawsLine {
                            MapPolyline(coordinates: route.line.map(Self.coordinate))
                                .stroke(CheinColor.textSecondary, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round, dash: [6, 6]))
                        }
                        ForEach(Array(route.stops.enumerated()), id: \.offset) { (item: (offset: Int, element: L03WalkRoute.Stop)) in
                            Annotation(item.element.name, coordinate: Self.coordinate(item.element.point), anchor: .center) {
                                L03WalkRouteStopPin(number: item.offset + 1, name: item.element.name)
                            }
                            .annotationTitles(.hidden)
                        }
                    }
                    if scene.track.count > 1 {
                        MapPolyline(coordinates: scene.track.map(Self.coordinate))
                            .stroke(CheinColor.accent, style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
                    }
                    ForEach(scene.places.filter { $0.point != nil }) { place in
                        if let point = place.point {
                            Annotation(place.name, coordinate: Self.coordinate(point), anchor: .center) {
                                L03WalkRealPin(place: place)
                            }
                            .annotationTitles(scene.names ? .automatic : .hidden)
                            .tag(place.id)
                        }
                    }
                }
                .mapStyle(.standard(elevation: .flat, emphasis: .muted, pointsOfInterest: .excludingAll, showsTraffic: false))
                // K4: the walk's controls cover the top and the bottom; as safe-area padding the first camera, the
                // user's location and a selected pin land in the free part, and Apple's labels keep clear of them.
                .safeAreaPadding(scene.free.insets)
                .mapControls { MapCompass() }
                .onMapCameraChange(frequency: .continuous) { _ in cameraRevision &+= 1 }
                .onAppear { aim() }
                .onChange(of: scene.route) { _, _ in aim() }
                .onChange(of: scene.recenter) { _, _ in position = .userLocation(fallback: .automatic) }
                .overlay {
                    L03FogMemoryOverlay(today: fog, proxy: proxy, size: geometry.size, cameraRevision: cameraRevision,
                                        memory: memory, identity: identity)
                }
                .onChange(of: selection) { _, id in
                    guard let id else { return }
                    selection = nil
                    onPlace(id)
                }
            }
        }
        .environment(\.colorScheme, .dark)
        .allowsHitTesting(!scene.fitsRoute)
        .accessibilityIdentifier("roam.session.map")
    }

    /// A map card frames what it draws; without a line it stays at the player.
    private func aim() {
        guard scene.fitsRoute else { return }
        position = scene.hasContent ? .automatic : .userLocation(fallback: .automatic)
    }

    private static func coordinate(_ point: L03WalkPoint) -> CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: point.latitude, longitude: point.longitude)
    }
}

/// A stop of the followed route: its number in a ring (not a place to check in at; it opens nothing).
private struct L03WalkRouteStopPin: View {
    let number: Int
    let name: String

    var body: some View {
        Text(verbatim: String(number))
            .font(.chein(.caption, weight: .bold).monospacedDigit())
            .foregroundStyle(CheinColor.textPrimary)
            .padding(4)
            .frame(minWidth: 24, minHeight: 24)
            .background(CheinColor.surface, in: Circle())
            .overlay(Circle().stroke(CheinColor.textPrimary, lineWidth: 2))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: name))
    }
}

/// Same tints as the `L03Map` sample's place dots: checked in, shop, place.
private struct L03WalkRealPin: View {
    let place: L03WalkPlace

    var body: some View {
        let tint: Color = place.confirmed ? CheinColor.success : (place.isShop ? CheinColor.warning : CheinColor.primaryFill)
        Circle()
            .fill(tint)
            .frame(width: 14, height: 14)
            .overlay(Circle().stroke(CheinColor.surface, lineWidth: 2))
            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
            .contentShape(Rectangle())
    }
}
