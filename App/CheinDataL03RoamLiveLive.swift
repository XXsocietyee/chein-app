import Foundation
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
