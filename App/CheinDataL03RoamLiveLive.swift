import Foundation
import Combine
import SwiftUI
import MapKit
import UIKit
import CheinRoute
import CheinDesign
import L03RoamLive
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// Live data for the native L03 roam pages, built from the same session readers the old screens used:
/// - official-routes / official-route: `AppSession.officialRouteReader` (OfficialRouteListView / OfficialRouteDetailView)
/// - roam-nearby: `makeNearbyTeamCoordinator()` + `nearbyTeamSession` around `roamArea` / one GCJ-02 fix
///   (SessionRoamNearbyTeamsView, AppSession.topicNearbyTeams), apply through the coordinator's review → confirm
/// - roam-start / roam-map: `roamExperienceReader` local history + local walk journal (RoamExperienceHubView,
///   RoamLiveSessionView recovery), `RoamDeviceFixGCJ` for the permission check, `roamReader.roamPlaces`
///   around `roamArea` (RoamBrowserView place layer) for the map's place list.
@MainActor final class L03RoamLiveLive: L03RoamLiveData {
    private weak var session: AppSession?
    /// The nearby coordinator that read the shown teams: `apply` must review against the same rows.
    private var nearbyCoordinator: NearbyTeamCoordinator?
    private var nearbyOwner: String?

    init(session: AppSession) {
        self.session = session
    }

    var isSignedIn: Bool { session?.account != nil }

    var locationAllowed: Bool { RoamDeviceFixGCJ.isAuthorized }

    /// O9: one gate per launch, so a denied player is never sent round a primer → prompt → primer loop.
    private static var promptGate = LocationPromptGate()

    func requestLocation() async -> Bool {
        guard let session else { return false }
        // O9: the system prompt cannot show once denied; the same "Allow" action opens this app's Settings page
        // instead of failing silently. Restricted (parental controls) has no fix the player can make.
        let access = TeamTrailForegroundRecorder.access
        if !access.isGranted {
            switch Self.promptGate.decide(.roam, access: access, userInitiated: true) {
            case .systemPrompt: break
            case .openSettings:
                if let url = URL(string: UIApplication.openSettingsURLString) { await UIApplication.shared.open(url) }
                return false
            case .temporaryFullAccuracy, .useFallback: return false
            }
        }
        do {
            _ = try await session.locateRoamArea()
            return true
        } catch {
            return false
        }
    }

    // MARK: official routes

    func officialRoutes() async -> CheinLoad<[L03LiveRoute]> {
        guard let reader = session?.officialRouteReader else { return .failed(message: "") }
        do {
            let rows: [OfficialRoute] = try await reader.list()
            if rows.isEmpty { return .empty }
            return .loaded(rows.map { Self.route($0) })
        } catch is CancellationError {
            return .loading
        } catch {
            return .failed(message: "")
        }
    }

    func officialRoute(id: String) async -> CheinLoad<L03LiveRouteDetail> {
        guard OfficialRouteReader.isValidID(id) else { return .empty }
        guard let reader = session?.officialRouteReader else { return .failed(message: "") }
        do {
            let detail: OfficialRouteDetail = try await reader.detail(id)
            let stops: [L03LiveStop] = detail.nodes.sorted { $0.order < $1.order }.map { node in
                L03LiveStop(
                    id: node.key,
                    order: node.order,
                    name: node.name,
                    address: node.address,
                    image: node.imageURL,
                    stay: node.stayMinutes,
                    latitude: node.latitude,
                    longitude: node.longitude
                )
            }
            return .loaded(L03LiveRouteDetail(route: Self.route(detail.route), stops: stops))
        } catch is CancellationError {
            return .loading
        } catch OfficialRouteReader.Failure.notFound {
            return .empty
        } catch {
            return .failed(message: "")
        }
    }

    private static func route(_ route: OfficialRoute) -> L03LiveRoute {
        L03LiveRoute(
            id: route.id,
            name: route.name,
            city: route.city,
            cover: route.previewImage,
            km: route.distanceKm,
            mins: route.totalMinutes,
            isTopic: route.kind == .topic
        )
    }

    // MARK: local roam history

    func recentRoams() async -> CheinLoad<[L03LivePast]> {
        guard let session, session.account != nil else { return .empty }
        do {
            let records: [RoamHistoryRecord] = try session.roamExperienceReader.history()
            let newest: [RoamHistoryRecord] = records.sorted { $0.ts > $1.ts }
            let rows: [L03LivePast] = newest.prefix(10).map { Self.past($0) }
            return rows.isEmpty ? .empty : .loaded(rows)
        } catch is CancellationError {
            return .loading
        } catch {
            return .failed(message: "")
        }
    }

    func walkStatus() -> L03LiveWalk {
        guard let session, session.account != nil else { return .none }
        guard let status = try? session.roamExperienceReader.localWalkStatus() else { return .none }
        switch status {
        case .unfinished: return .unfinished
        case .finishPending: return .finishPending
        case .none, .unavailable: return .none
        }
    }

    /// QA-154: the open walk's distance from the same local journal the recorder resumes and settles from.
    func unfinishedWalkMeters() -> Double? {
        guard let session, session.account != nil else { return nil }
        guard let record = try? session.roamLiveJournalRecord() else { return nil }
        return record.distanceMeters.isFinite ? max(0, record.distanceMeters) : nil
    }

    private static func past(_ record: RoamHistoryRecord) -> L03LivePast {
        let title: String = record.meaningfulZone ?? cheinLiveText("chein.live.roam.untitled")
        var when: String = record.date ?? record.dateLine ?? ""
        if when.isEmpty, let date = record.recordedAt {
            var style = Date.FormatStyle.dateTime.month(.abbreviated).day()
            style.timeZone = RoamShanghaiCalendar.timeZone
            when = date.formatted(style.locale(cheinLiveLocale))
        }
        let km: Double = (record.distance ?? 0).isFinite ? max(0, record.distance ?? 0) : 0
        return L03LivePast(id: String(record.ts), title: title, when: when, km: String(format: "%.1f", km))
    }

    // MARK: roam places (old RoamBrowserView place layer)

    var areaLabel: String? {
        guard let label = session?.roamArea?.label, !label.isEmpty else { return nil }
        return label
    }

    func nearbyPlaces(radiusMeters: Int) async -> CheinLoad<[L03LivePlace]> {
        guard let session, session.account != nil else { return .empty }
        if session.roamArea == nil, UsageConsentLocationGate.allows {
            _ = try? await session.locateRoamArea()
        }
        let reader: RoamSessionReader = session.roamReader
        guard reader.isConfigured, reader.identity != nil, reader.searchArea != nil else { return .failed(message: "") }
        // Core caps `/api/roam/pois` at 20 km (RoamService.validate).
        let radius: Int = min(max(radiusMeters, 100), 20_000)
        do {
            let rows: [RoamPlace] = try await reader.roamPlaces(radiusM: radius)
            let places: [L03LivePlace] = rows.filter { $0.isSupported && !$0.isDemoBrowse }.map { place in
                L03LivePlace(
                    id: String(place.id),
                    name: place.name,
                    isShop: place.type == 2,
                    address: place.address ?? "",
                    found: place.found == true,
                    pendingRedeem: place.pendingRedeem == true
                )
            }
            return places.isEmpty ? .empty : .loaded(places)
        } catch is CancellationError {
            return .loading
        } catch {
            return .failed(message: "")
        }
    }

    // MARK: nearby teams

    func nearbyGate() -> L03NearbyGate {
        guard let session, session.account != nil, session.nearbyTeamSession != nil else { return .signedOut }
        if session.roamArea == nil && !RoamDeviceFixGCJ.isAuthorized { return .noLocation }
        return .ready
    }

    /// MP `utils/location/last-location.js` FIXED: the point `subpackageRoam/nearby` reads around when no fix is available.
    private static let fallbackLatitude: Double = 31.230416
    private static let fallbackLongitude: Double = 121.473701

    private func text(_ key: String) -> String {
        appLocalized(String.LocalizationValue(key), locale: .current)
    }

    /// QA-172: MP `subpackageRoam/nearby` `fetchTeams` → `GET /api/team/nearby?lat&lng&radius` (ApiPlayTeamController
    /// `@GetMapping("/nearby")`). A missing fix no longer stops the read: like the MP it reads around the fallback point
    /// and says so; every refusal before the request names its reason instead of an empty failure.
    func nearbyTeams(radiusMeters: Int) async -> CheinLoad<L03LiveNearby> {
        guard let session else { return .failed(message: text("nearby.unconfigured")) }
        let coordinator: NearbyTeamCoordinator = session.makeNearbyTeamCoordinator()
        coordinator.bind(session.nearbyTeamSession)
        guard coordinator.authenticated else {
            return .failed(message: text(session.account == nil ? "nearby.signIn" : "nearby.w208.denied"))
        }
        guard coordinator.configured else { return .failed(message: text("nearby.unconfigured")) }
        var latitude: Double = Self.fallbackLatitude
        var longitude: Double = Self.fallbackLongitude
        var hint: String?
        if let area = session.roamArea {
            latitude = area.coordinate.latitude
            longitude = area.coordinate.longitude
        } else if UsageConsentLocationGate.allows, let area = try? await session.locateRoamArea() {
            latitude = area.coordinate.latitude
            longitude = area.coordinate.longitude
        } else {
            if Task.isCancelled { return .loading }
            hint = text("nearby.locationFallback")
        }
        let query = NearbyQueryContext(latitude: latitude, longitude: longitude, radius: radiusMeters)
        guard query.valid else { return .failed(message: text("nearby.context.invalid")) }
        await coordinator.loadNearby(query)
        if Task.isCancelled { return .loading }
        if let key = coordinator.messageKey {
            return .failed(message: coordinator.serverMessage.isEmpty ? text(key) : coordinator.serverMessage)
        }
        nearbyCoordinator = coordinator
        nearbyOwner = session.teamViewIdentity
        let teams: [L03LiveTeam] = coordinator.teams.map { Self.team($0) }
        return .loaded(L03LiveNearby(
            latitude: latitude,
            longitude: longitude,
            radiusMeters: radiusMeters,
            teams: teams,
            locationHint: hint
        ))
    }

    func applyToTeam(id: String) async -> L03JoinResult {
        guard let session, session.account != nil else { return .signIn }
        guard let raw = Int(id), raw > 0,
              let coordinator = nearbyCoordinator, nearbyOwner == session.teamViewIdentity else {
            return .failed(message: "")
        }
        let teamID = NearbyTeamID(raw)
        guard let team = coordinator.teams.first(where: { $0.id == teamID }) else { return .failed(message: "") }
        if team.viewerStatus == .none && !team.viewerHasTicket { return .needsTicket }
        let action = NearbyTeamAction.apply(teamID)
        coordinator.prepare(action)
        guard let review = coordinator.review else { return .failed(message: "") }
        await coordinator.confirm(review)
        switch coordinator.messageKey {
        case "nearby.acknowledged", "nearby.simulated":
            return .applied
        case "nearby.signIn":
            return .signIn
        default:
            if coordinator.errorCode == "TICKET_REQUIRED" { return .needsTicket }
            return .failed(message: coordinator.serverMessage)
        }
    }

    private static func team(_ team: NearbyTeam) -> L03LiveTeam {
        let heading: String = NearbyTeamPresentation.heading(team)
        var zhParts: [String] = []
        var enParts: [String] = []
        if case .text(let raw)? = team.startDate, let start = NearbyTeamPresentation.startText(raw) {
            zhParts.append(start)
            enParts.append(start)
        }
        if !team.addressName.isEmpty {
            let gather: Bool = NearbyTeamPresentation.placeIsGather(team)
            zhParts.append(team.addressName + (gather ? "集合" : "附近"))
            enParts.append((gather ? "Meet at " : "Near ") + team.addressName)
        }
        if let joined = team.reportedJoinedCount, let max = team.reportedMaxMembers, max > 0 {
            zhParts.append("\(joined)/\(max) 人")
            enParts.append("\(joined)/\(max) people")
        }
        if let distance = team.distance {
            let text: String = NearbyTeamPresentation.distanceText(distance)
            zhParts.append(text)
            enParts.append(text)
        }
        var faces: [String] = []
        if !team.leaderAvatar.isEmpty { faces.append(team.leaderAvatar) }
        for face in team.memberAvatars where !faces.contains(face) { faces.append(face) }
        return L03LiveTeam(
            id: String(team.teamID.rawValue),
            name: heading.isEmpty ? team.title : heading,
            sub: CheinCopy(zh: zhParts.joined(separator: " · "), en: enParts.joined(separator: " · ")),
            blurb: team.title == heading ? "" : team.title,
            faces: Array(faces.prefix(3)),
            latitude: team.latitude,
            longitude: team.longitude,
            status: status(team)
        )
    }

    private static func status(_ team: NearbyTeam) -> L03LiveTeamStatus {
        switch team.viewerStatus {
        case .none: return team.viewerHasTicket ? .open : .needsTicket
        case .pending: return .pending
        case .joined: return .joined
        case .leader: return .leader
        case .rejected: return .rejected
        case .unknown: return .unknown
        }
    }
}

@MainActor enum L03RoamLiveLiveRegistration {
    static func register(_ session: AppSession) {
        CheinData.register(L03RoamLiveData.self, L03RoamLiveLive(session: session))
        // roam-session: the native walk on the session's RoamLiveSessionController (CheinDataL03RoamWalkLive.swift).
        let walk = L03RoamWalkLive(session: session)
        CheinData.register(L03RoamWalkData.self, walk)
        // roam-session map: the 漫游 tab's MapKit map, fed by the same recorder (fog = this walk's tiles).
        CheinData.register(L03RoamMapSurface.self, walk)
    }
}

// MARK: fog memory (ui-1 lane fog-memory, design/ui1-1222 · ui1-play B2)

/// Earlier walks on the walk map: every page of `GET api/roam/tiles/page` (Core `RoamTileMemoryReader`, owner-scoped),
/// merged through Core `PersonalFogLedger` (owner check, forward-only cursor) into one `FogCellBitmap`.
/// - Read in the background after the walk map is up; never blocks the map or the walk.
/// - Memory only: nothing is written to disk.
/// - A read error keeps nothing and shows nothing: the map draws only today's walk. The next walk page appear retries.
/// - Sign-out and account change clear the tiles at once; the map also draws them only for the identity that read them.
@MainActor final class L03FogMemoryLive: ObservableObject {
    static let shared = L03FogMemoryLive()
    /// The route allows 1...2000 per page (`RoamTileMemoryReadRoute`).
    static let pageSize = 2000
    /// Guard against a server that never ends: 500 pages = 1,000,000 tiles. A cursor that stops moving ends earlier.
    static let maxPages = 500

    @Published private(set) var cells = FogCellBitmap()
    /// Bumps whenever `cells` changes, so the fog mask cache rebuilds.
    @Published private(set) var revision = 0
    private(set) var owner: RoamExperienceIdentity?
    private var work: Task<Void, Never>?
    private var complete = false
    private var accountWatch: AnyCancellable?
    private weak var watched: AppSession?

    /// The tiles for the identity signed in now; nil for any other identity or when nothing was read.
    func cells(for identity: RoamExperienceIdentity?) -> FogCellBitmap? {
        guard let identity, identity == owner, complete, !cells.isEmpty else { return nil }
        return cells
    }

    func clear() {
        work?.cancel(); work = nil
        owner = nil; complete = false
        if !cells.isEmpty { cells = FogCellBitmap(); revision &+= 1 }
    }

    /// Called when the walk page appears (the map is up). Starts one background read per identity.
    func load(session: AppSession?) {
        guard let session else { clear(); return }
        watchAccount(session)
        guard session.account != nil else { clear(); return }
        let reader: RoamTileMemoryReader = session.roamTileMemoryReader
        guard let identity = reader.identity, reader.isConfigured else { clear(); return }
        if identity != owner { clear(); owner = identity }
        guard work == nil, !complete else { return }
        work = Task(priority: .utility) { [weak self] in
            // Let the map draw its first frames before the first request.
            try? await Task.sleep(nanoseconds: 300_000_000)
            guard !Task.isCancelled else { return }
            await self?.readAll(reader: reader, identity: identity)
        }
    }

    /// `account` publishes in willSet: re-check on the next main-loop turn, after the new account is set.
    private func watchAccount(_ session: AppSession) {
        guard watched !== session else { return }
        watched = session
        accountWatch = session.$account
            .map { $0?.id }
            .removeDuplicates()
            .receive(on: DispatchQueue.main)
            .sink { [weak self, weak session] _ in
                Task { @MainActor in
                    guard let self else { return }
                    let now: RoamExperienceIdentity? = session?.account == nil ? nil : session?.roamTileMemoryReader.identity
                    if now == nil || now != self.owner { self.clear() }
                }
            }
    }

    private func readAll(reader: RoamTileMemoryReader, identity: RoamExperienceIdentity) async {
        defer { if owner == identity { work = nil } }
        let scope: String = "\(identity.scope.market)|\(identity.scope.accountID)|\(identity.scope.namespace)|\(identity.epoch)"
        guard var ledger = try? PersonalFogLedger(ownerScope: String(scope.prefix(256))) else { return }
        var after = 0
        do {
            for _ in 0..<Self.maxPages {
                let page: RoamTileMemoryPage = try await reader.tilePage(afterID: after, limit: Self.pageSize)
                guard !Task.isCancelled, owner == identity, reader.identity == identity else { return }
                try ledger.applyServerPage(owner: ledger.ownerScope, cells: page.tiles, nextCursor: page.nextAfterId)
                if !page.hasMore || page.nextAfterId <= after { break }
                after = page.nextAfterId
            }
        } catch {
            // Read error, malformed page or account change mid-read: keep nothing, show nothing.
            return
        }
        guard !Task.isCancelled, owner == identity, reader.identity == identity else { return }
        var bitmap = FogCellBitmap()
        for cell in ledger.confirmed { try? bitmap.insert(cell) }
        cells = bitmap
        complete = true
        revision &+= 1
    }
}

/// The walk map's fog with earlier walks: one fog layer whose cut-out is today's walk plus the earlier tiles, and over
/// it one flat step layer whose cut-out is today's walk only, so earlier ground reads one step darker than today's.
/// Each layer is one Canvas over a merged mask of the visible window (`FogViewportLayer` → `FogMaskCache`), however many
/// tiles there are. 迷雾 off draws no fog at all (recording goes on); 以前走亮的地方 off draws today's fog as before.
struct L03FogMemoryOverlay: View {
    let today: FogPresentation?
    let proxy: MapProxy
    let size: CGSize
    /// Changes on every camera tick so this body re-reads the projection.
    let cameraRevision: Int
    @ObservedObject var memory: L03FogMemoryLive
    let identity: RoamExperienceIdentity?
    @AppStorage(L03FogDisplay.fogKey) private var fogOn = true
    @AppStorage(L03FogDisplay.earlierKey) private var earlierOn = true

    /// Earlier ground keeps this much of the fog (design: mask #383838 over a .92 fog, about a fifth).
    static let stepOpacity = 0.2

    private func viewport() -> FogMercatorWindow? {
        guard let nw = proxy.convert(.zero, from: .local), let se = proxy.convert(CGPoint(x: size.width, y: size.height), from: .local),
              let a = RoamCoordinate(latitude: nw.latitude, longitude: nw.longitude),
              let b = RoamCoordinate(latitude: se.latitude, longitude: se.longitude) else { return nil }
        return FogWindowGeometry.viewport(northWest: a, southEast: b, pointSize: size)
    }

    var body: some View {
        let _ = cameraRevision
        let earlier: FogCellBitmap? = earlierOn ? memory.cells(for: identity) : nil
        if fogOn, let viewport = viewport() {
            if let earlier {
                ZStack {
                    FogViewportLayer(fog: Self.merged(today: today, earlier: earlier, revision: memory.revision), viewport: viewport, size: size)
                    FogViewportLayer(fog: Self.todayOnly(today), viewport: viewport, size: size, style: Self.stepStyle)
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            } else if let today {
                // No earlier tiles (switch off, still loading, read error, other account): today's fog exactly as before.
                FogViewportLayer(fog: today, viewport: viewport, size: size)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
    }

    private static var stepStyle: FogScrimStyle {
        let base = FogScrimStyle.reveal(.night)
        return FogScrimStyle(red: base.red, green: base.green, blue: base.blue, opacity: stepOpacity)
    }

    static func merged(today: FogPresentation?, earlier: FogCellBitmap, revision: Int) -> FogPresentation {
        var confirmed = today?.confirmed ?? FogCellBitmap()
        confirmed.formUnion(earlier)
        return FogPresentation(confirmed: confirmed, pending: today?.pending ?? FogCellBitmap(),
                               revision: (today?.revision ?? -1) &* 31 &+ revision &* 1_000_003,
                               coverage: today?.coverage ?? .unknown(.notLoaded), datum: .gcj02)
    }

    static func todayOnly(_ today: FogPresentation?) -> FogPresentation {
        var cut = today?.confirmed ?? FogCellBitmap()
        if let pending = today?.pending { cut.formUnion(pending) }
        return FogPresentation(confirmed: cut, pending: FogCellBitmap(), revision: today?.revision ?? -1,
                               coverage: today?.coverage ?? .unknown(.notLoaded), datum: .gcj02)
    }
}
