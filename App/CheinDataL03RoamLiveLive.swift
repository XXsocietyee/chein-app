import Foundation
import Combine
import SwiftUI
import MapKit
import UIKit
import CheinRoute
import CheinDesign
import L03RoamLive
import L04Passport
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
    /// Counts the nearby reads: only the newest one may become the rows `apply` checks against.
    private var nearbyRead = 0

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

    /// A read that threw. `.loading` only when the page that asked has left (its task is cancelled; it asks again when it
    /// is back). The transports also throw `CancellationError` when the session changed under a page that is still on
    /// screen (`AppCompositionRoot`): nothing asks again there, so that is a failure with 重试.
    private static func unanswered<Value: Sendable>() -> CheinLoad<Value> {
        Task.isCancelled ? .loading : .failed(message: "")
    }

    // MARK: official routes

    func officialRoutes() async -> CheinLoad<[L03LiveRoute]> {
        guard let reader = session?.officialRouteReader else { return .failed(message: "") }
        do {
            let rows: [OfficialRoute] = try await reader.list()
            if rows.isEmpty { return .empty }
            return .loaded(rows.map { Self.route($0) })
        } catch {
            return Self.unanswered()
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
        } catch OfficialRouteReader.Failure.notFound {
            return .empty
        } catch {
            return Self.unanswered()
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
            isTopic: route.kind == .topic,
            // 圣诞寻树: the hunt's topic ids from the bundled catalogue (MP xmas-entry.js), no dates, no new request.
            isChristmasHunt: route.kind == .topic && (Int(route.id).map { XmasHuntCatalogSource.topicIDs.contains($0) } ?? false)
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
        } catch {
            return Self.unanswered()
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
            style.timeZone = CheinZone.player // a past walk of the player (CheinZone rule 1)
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
            var seen: Set<Int> = []
            let places: [L03LivePlace] = rows.filter { $0.isSupported && !$0.isDemoBrowse && seen.insert($0.id).inserted }.map { place in
                let about: String? = place.type == 2 ? place.merchantDescriptionText : place.description
                return L03LivePlace(
                    id: String(place.id),
                    name: place.name,
                    isShop: place.type == 2,
                    address: place.address ?? "",
                    found: place.found == true,
                    pendingRedeem: place.pendingRedeem == true,
                    latitude: place.coordinate?.latitude,
                    longitude: place.coordinate?.longitude,
                    photo: RoamPOIMediaPresentation.sanitizeHTTPSURL(place.coverImage) ?? "",
                    tags: Self.tags(place.tags),
                    summary: (about ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                )
            }
            return places.isEmpty ? .empty : .loaded(places)
        } catch {
            return Self.unanswered()
        }
    }

    /// 主题 and 活动 of the mini-program's nearby map (`GET /api/roam/hangout/nearby`), read by the reader the old roam map
    /// uses, around the same roam area. A theme without its kind of play is not on the map there (`isMapItem`).
    func nearbyEvents(radiusMeters: Int) async -> CheinLoad<[L03LivePlace]> {
        guard let session, session.account != nil else { return .empty }
        let reader: RoamNearbyEventsReader = session.roamNearbyEventsReader
        guard reader.isConfigured else { return .empty }
        guard reader.searchArea != nil else { return .failed(message: "") }
        let radius: Int = min(max(radiusMeters, 100), RoamNearbyEventsReadRoute.maximumRadius)
        do {
            let answer: RoamEvents = try await reader.roamEvents(radiusM: radius)
            let rows: [L03LivePlace] = answer.items.compactMap { Self.event($0) }
            return rows.isEmpty ? .empty : .loaded(rows)
        } catch {
            return Self.unanswered()
        }
    }

    private static func event(_ event: RoamEvent) -> L03LivePlace? {
        let kind: L03LivePlaceKind
        switch (event.kind, event.productType) {
        case ("activity", _): kind = .event
        case ("topic", 1?): kind = .theme(free: false)
        case ("topic", 2?): kind = .theme(free: true)
        default: return nil
        }
        guard event.sourceID > 0, !event.title.isEmpty else { return nil }
        var line: [String] = []
        if let address = event.addressName, !address.isEmpty { line.append(address) }
        if let distance = event.distance { line.append(NearbyTeamPresentation.distanceText(distance)) }
        return L03LivePlace(
            id: String(event.sourceID), name: event.title, isShop: false, address: line.joined(separator: " · "),
            found: false, pendingRedeem: false, latitude: event.coordinate?.latitude, longitude: event.coordinate?.longitude,
            photo: event.coverImage.flatMap { StampAlbumPicURL.resolve($0) }?.absoluteString ?? "",
            summary: event.description ?? "", kind: kind
        )
    }

    /// `/roam/pois` sends the tags as a JSON list or a comma list; the shared decoder splits both on the commas, so the
    /// brackets and quotes of the first kind are taken off here (as `RoamCityGuide` and the old map card do).
    private static func tags(_ raw: [String]) -> [String] {
        var out: [String] = []
        for part in raw {
            let tag = part.trimmingCharacters(in: CharacterSet(charactersIn: "[]\"'“” "))
            if !tag.isEmpty, !out.contains(tag) { out.append(tag) }
        }
        return out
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
        nearbyRead += 1
        let read = nearbyRead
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
        // The coordinator keeps quiet about a dropped read; without its context there was no answer, not zero teams.
        guard coordinator.context == query else { return Self.unanswered() }
        // Two quick radius picks: the slower, older read must not replace the teams of the newer one on screen.
        if read == nearbyRead {
            nearbyCoordinator = coordinator
            nearbyOwner = session.teamViewIdentity
        }
        let teams: [L03LiveTeam] = coordinator.teams.map { Self.team($0) }
        return .loaded(L03LiveNearby(
            latitude: latitude,
            longitude: longitude,
            radiusMeters: radiusMeters,
            teams: teams,
            locationHint: hint
        ))
    }

    func applyToTeam(id: String) async -> L03JoinResult { await applyToTeam(id: id, note: "") }

    func applyToTeam(id: String, note: String) async -> L03JoinResult {
        guard let session, session.account != nil else { return .signIn }
        guard let raw = Int(id), raw > 0,
              let coordinator = nearbyCoordinator, nearbyOwner == session.teamViewIdentity else {
            return .failed(message: "")
        }
        let teamID = NearbyTeamID(raw)
        guard let team = coordinator.teams.first(where: { $0.id == teamID }) else { return .failed(message: "") }
        if team.viewerStatus == .none && !team.viewerHasTicket { return .needsTicket }
        let action = NearbyTeamAction.apply(teamID)
        coordinator.prepare(action, note: note.isEmpty ? nil : note)
        guard let review = coordinator.review else { return .failed(message: unconfirmed(coordinator)) }
        await coordinator.confirm(review)
        switch coordinator.messageKey {
        case "nearby.acknowledged", "nearby.simulated":
            return .applied
        case "nearby.signIn":
            return .signIn
        default:
            if coordinator.errorCode == "TICKET_REQUIRED" { return .needsTicket }
            return .failed(message: coordinator.serverMessage.isEmpty ? unconfirmed(coordinator) : coordinator.serverMessage)
        }
    }

    /// 撤回申请: the reviewed nearby withdraw (`NearbyTeamAction.withdraw`, the call `CheinDataL10TeamsLive`
    /// `withdrawApplication` sends) on the coordinator of this page's last read. Done only on the server's acknowledgement.
    var canWithdrawApplications: Bool { session?.nearbyTeamSession != nil }

    func withdrawApplication(teamID id: String) async -> L03WithdrawResult {
        guard let session, session.account != nil else { return .signIn }
        guard let raw = Int(id), raw > 0,
              let coordinator = nearbyCoordinator, nearbyOwner == session.teamViewIdentity else {
            return .failed(message: "")
        }
        let teamID = NearbyTeamID(raw)
        guard let team = coordinator.teams.first(where: { $0.id == teamID }), team.viewerStatus == .pending else {
            return .failed(message: "")
        }
        coordinator.prepare(.withdraw(teamID))
        guard let review = coordinator.review else {
            return coordinator.messageKey == "nearby.signIn" ? .signIn : .failed(message: unconfirmed(coordinator))
        }
        guard coordinator.canSubmit else {
            coordinator.cancelReview()
            return .failed(message: "")
        }
        await coordinator.confirm(review)
        switch coordinator.messageKey {
        case "nearby.acknowledged":
            return .withdrawn
        case "nearby.signIn":
            return .signIn
        default:
            return .failed(message: coordinator.serverMessage.isEmpty ? unconfirmed(coordinator) : coordinator.serverMessage)
        }
    }

    var canReportTeams: Bool { session?.teamOrientBoardAccess?.enabled == true }

    /// 举报队伍: `POST api/team/report`, the call of the old nearby card (`TeamReportReasonSheet`). A lost answer is not a
    /// refusal: the report may have arrived.
    func reportTeam(id: String, reason: String) async -> CheinSafetyResult {
        guard let session, session.account != nil else { return .signedOut }
        guard let team = Int(id), team > 0 else { return .failed(message: nil) }
        let state: TeamReportState = await TeamReportSubmission.run(access: session.teamOrientBoardAccess, teamID: team, reason: reason)
        switch state {
        case .submitted: return .done
        case .failed(.unauthorized): return .signedOut
        case .failed(.rejected(let message)): return .failed(message: message)
        case .failed(.network): return .unconfirmed
        case .failed(.invalid), .failed(.unavailable), .unavailable, .idle, .submitting: return .failed(message: nil)
        }
    }

    /// Sent, but no answer came: the page says so (`nearby.unknown`) instead of 申请发送失败 / 撤回失败. Empty when the
    /// outcome is known.
    private func unconfirmed(_ coordinator: NearbyTeamCoordinator) -> String {
        coordinator.uncertain ? text("nearby.unknown") : ""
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
            status: status(team),
            // 去买这场的票: the team's activity, as the L10 nearby rows pass it (0 or absent = none).
            activityID: team.activityID.flatMap { (id: Int) -> String? in id > 0 ? String(id) : nil },
            joined: team.reportedJoinedCount,
            seats: team.reportedMaxMembers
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
        // place-card (#650): 收藏 through the POI detail's favourite call, 谁来过 through the roam card's visitors read.
        CheinData.register(PlaceCardFavouriteData.self, PlaceCardFavouriteLive(
            available: { [weak session] in session?.makeRoamPOIActions() != nil },
            toggle: { [weak session] poiID in
                guard let actions = session?.makeRoamPOIActions() else { throw CancellationError() }
                return try await actions.toggleFavorite(poiID)
            }
        ))
        // poi-detail (std-roam-1223): the node from `api/city/nodes/{id}`, the read RoamItemDetailView uses.
        CheinData.register(L03PlaceDetailData.self, L03PlaceDetailLive(read: { [weak session] poiID in
            await L03PlaceDetailRead.read(session: session, poiID: poiID)
        }, shop: { [weak session] merchantID in
            // poi-detail `merchantId` (std-poi-parts-1224): the shop's place, else the public shop.
            await L03PlaceDetailRead.shop(session: session, merchantID: merchantID)
        }))
        // poi-detail parts (std-poi-detail-1223): merchant, 我的进度, reviews, entries (CheinDataL03PlaceDetailPartsLive.swift).
        CheinData.register(L03PlaceDetailParts.self, L03PlaceDetailPartsLive(session: session))
        // citynode-code: the server's city-node code (CheinDataL04CityCodeLive.swift), read by poi-detail's 核销码 entry.
        CheinData.register(L04CityCodeData.self, L04CityCodeLive(session: session))
        CheinData.register(PlaceCardVisitorsData.self, PlaceCardVisitorsLive { [weak session] roamID in
            guard let client = session?.playerCapabilityClient() else { return nil }
            let source = RoamPlayerExtrasService.VisitorSource(sourceType: 1, sourceID: roamID)
            guard let row = await RoamPlayerExtrasService(client: client).visitors(for: [source])[source] else { return nil }
            return PlaceCardVisitors(faces: row.faces, total: row.total)
        })
    }
}

// MARK: poi-detail node read (std-roam-1223)

/// Maps `RoamSessionReader.roamNodeDetail` into the lane's value. Errors map as RoamItemDetailView maps them:
/// 410 → unavailable, an unknown node → not found, no account → signed out, anything else → failed (retry).
@MainActor enum L03PlaceDetailRead {
    static func read(session: AppSession?, poiID: Int) async -> L03PlaceRead {
        guard let session else { return .failed }
        guard session.account != nil else { return .signedOut }
        let reader: RoamSessionReader = session.roamReader
        guard reader.isConfigured else { return .failed }
        do {
            let node: RoamNodeDetail = try await reader.roamNodeDetail(id: poiID)
            return .loaded(place(node))
        } catch {
            if error as? RoamReadFailure == .nodeUnavailable { return .unavailable }
            if error as? RoamReadFailure == .nodeNotFound || error as? APIError == .httpStatus(404) { return .notFound }
            if error as? APIError == .unauthorized { return .signedOut }
            return .failed
        }
    }

    /// poi-detail opened by a shop id: `api/city/nodes/merchant/{id}` (player grant, `session.playerGapService`) names
    /// the shop's node; without one the public shop (`api/merchant/public-detail`, the merchant read of the parts)
    /// decides between the shop's own page and 找不到. A read that did not answer is `.failed` (重试), never "no place".
    /// Where this build has no player grant the place read is not offered, so the shop's own page is shown.
    static func shop(session: AppSession?, merchantID: Int) async -> L03ShopRead {
        guard let session else { return .failed }
        guard session.account != nil else { return .signedOut }
        let node: L03ShopNode
        if let gap = session.playerGapService {
            switch await gap.merchantCityNodeRead(merchantID: merchantID) {
            case .node(let found): node = .node(found.poiID)
            case .none: node = .none
            case .signedOut: node = .signedOut
            case .failed: node = .failed
            }
        } else {
            node = .none
        }
        guard node == .none else { return L03ShopRead.decide(node, merchant: nil) }
        let merchant = await L03PlaceDetailPartsLive(session: session).merchant(id: merchantID)
        return L03ShopRead.decide(.none, merchant: merchant)
    }

    static func place(_ node: RoamNodeDetail) -> L03LivePlaceDetail {
        let tags: [String] = (node.tags ?? "")
            .split(whereSeparator: { $0 == "," || $0 == ";" || $0 == "，" })
            .map { String($0) }
        return L03LivePlaceDetail(
            id: node.poiId,
            name: node.name,
            merchantName: node.merchantName,
            address: node.merchantAddress,
            description: node.description,
            tags: tags,
            challengeTitle: node.templateTitle,
            completed: node.completed,
            pendingRedeem: node.needRedeem,
            favourited: node.favorited,
            rating: node.ratingText,
            latitude: node.coordinate?.latitude,
            longitude: node.coordinate?.longitude,
            merchantID: node.merchantId,
            published: node.isPublished,
            checkIn: checkInRule(node),
            ratingCount: node.ratingCount,
            closed: node.status == 0,
            photos: photos(node)
        )
    }

    /// The photos of a place without a shop (mini-program `scene-roam-poi-detail`): the gallery, else the cover. A shop
    /// shows its own (`public-detail`). A cover without a credit, or photos whose licence is not confirmed, stay hidden.
    static func photos(_ node: RoamNodeDetail) -> [URL] {
        if let shop = node.merchantId, shop > 0 { return [] }
        guard RoamPlaceSources.photosAllowed(node.photoCreditRaw) else { return [] }
        if node.coverImage != nil, node.photoCreditRaw == nil { return [] }
        let cover: [String] = node.coverImage.map { [$0] } ?? []
        let sources: [String] = node.gallery.isEmpty ? cover : node.gallery
        return sources.compactMap { StampAlbumPicURL.resolve($0) }
    }

    /// `RoamPOIActionRows.startCheckIn`: 1 answer / 暗号, 2 photo, 3 A–D choice (only with options), 4 QR code, else
    /// the location alone; `photoRequired` shoots first (std-poi-detail-1223).
    static func checkInRule(_ node: RoamNodeDetail) -> L03CheckInRule {
        let method: L03CheckInMethod
        switch node.validationMethod {
        case 1: method = .answer
        case 2: method = .photo
        case 3: method = node.quizOptions.isEmpty ? .plain : .choice
        case 4: method = .code
        default: method = .plain
        }
        return L03CheckInRule(
            method: method,
            photoFirst: node.photoRequired,
            question: node.questionName,
            options: node.quizOptions.map { L03CheckInOption(id: $0.id, text: $0.text) },
            photoNote: node.photoRequireDesc,
            radiusMeters: node.radiusM
        )
    }
}

// MARK: fog memory (ui-1 lane fog-memory, design/ui1-1222 · ui1-play B2)

/// Earlier walks on the walk map: the pages of `GET api/roam/tiles/page` (Core `RoamTileMemoryReader`, owner-scoped),
/// checked through Core `PersonalFogLedger` (owner check, forward-only cursor) and merged into one `FogCellBitmap`.
/// - Read in the background after the walk map is up; never blocks the map or the walk. Requests are awaited on the
///   main actor (they suspend, they do not block); parsing the tiles and building the bitmap run off the main actor
///   (`Task.detached`), and only the finished bitmap is published on it.
/// - Every walk page appear continues from the last cursor, so a walk that ended in this app session is added.
/// - Memory only: nothing is written to disk.
/// - A first read that fails keeps nothing and shows nothing: the map draws only today's walk. A later read that fails
///   keeps the tiles of the last complete read and adds nothing; the next walk page appear tries again from the cursor.
/// - Cleared on sign-out, account change and 清空本机记录; drawn only for the identity that read them.
@MainActor final class L03FogMemoryLive: ObservableObject {
    static let shared = L03FogMemoryLive()
    /// The route allows 1...2000 per page (`RoamTileMemoryReadRoute`).
    static let pageSize = 2000
    /// Guard against a server that never ends: 500 pages = 1,000,000 tiles per read. A cursor that stops moving ends earlier.
    static let maxPages = 500

    @Published private(set) var cells = FogCellBitmap()
    /// Bumps whenever `cells` changes, so the joined layers and the fog mask cache rebuild.
    @Published private(set) var revision = 0
    private(set) var owner: RoamExperienceIdentity?
    /// `nextAfterId` of the last complete read for `owner`; the next read continues from here.
    private var cursor = 0
    private var complete = false
    private var work: Task<Void, Never>?
    /// Bumps on every new read and on `clear()`; a read only writes back while its token is current.
    private var generation = 0
    private var accountWatch: AnyCancellable?
    private weak var watched: AppSession?
    private var joined: (key: JoinKey, layers: L03FogMemoryLayers?)?

    /// The tiles for the identity signed in now; nil for any other identity or when nothing was read.
    func cells(for identity: RoamExperienceIdentity?) -> FogCellBitmap? {
        guard let identity, identity == owner, complete, !cells.isEmpty else { return nil }
        return cells
    }

    func clear() {
        work?.cancel(); work = nil
        generation &+= 1
        owner = nil; cursor = 0; complete = false; joined = nil
        if !cells.isEmpty { cells = FogCellBitmap(); revision &+= 1 }
    }

    /// Called when the walk page appears (the map is up). Starts one background read, continuing from the last cursor.
    func load(session: AppSession?) {
        guard let session else { clear(); return }
        watchAccount(session)
        guard session.account != nil else { clear(); return }
        let reader: RoamTileMemoryReader = session.roamTileMemoryReader
        guard let identity = reader.identity, reader.isConfigured else { clear(); return }
        if identity != owner { clear(); owner = identity }
        guard work == nil else { return }
        generation &+= 1
        let token = generation, start = cursor, base = cells
        work = Task(priority: .utility) { [weak self] in
            // Let the map draw its first frames before the first request.
            try? await Task.sleep(nanoseconds: 300_000_000)
            guard !Task.isCancelled else { return }
            await self?.read(reader: reader, identity: identity, from: start, base: base, token: token)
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

    private func isCurrent(_ token: Int, _ identity: RoamExperienceIdentity, _ reader: RoamTileMemoryReader) -> Bool {
        !Task.isCancelled && generation == token && owner == identity && reader.identity == identity
    }

    private func read(reader: RoamTileMemoryReader, identity: RoamExperienceIdentity, from start: Int,
                      base: FogCellBitmap, token: Int) async {
        // Only this read's own token releases the slot: a cancelled older read never frees a newer one.
        defer { if generation == token { work = nil } }
        var pages: [[String]] = []
        var after = start
        do {
            for _ in 0..<Self.maxPages {
                let page: RoamTileMemoryPage = try await reader.tilePage(afterID: after, limit: Self.pageSize)
                guard isCurrent(token, identity, reader), page.nextAfterId >= after else { return }
                if !page.tiles.isEmpty { pages.append(page.tiles) }
                let moved = page.nextAfterId > after
                after = page.nextAfterId
                if !page.hasMore || !moved { break }
            }
        } catch {
            // Read error, malformed page or account change mid-read: add nothing, show nothing new.
            return
        }
        guard isCurrent(token, identity, reader) else { return }
        if pages.isEmpty {
            cursor = after
            if !complete { complete = true; revision &+= 1 }
            return
        }
        let scope: String = "\(identity.scope.market)|\(identity.scope.accountID)|\(identity.scope.namespace)|\(identity.epoch)"
        let owner: String = String(scope.prefix(256))
        let built: FogCellBitmap? = await Task.detached(priority: .utility) {
            Self.build(base: base, pages: pages, owner: owner)
        }.value
        guard isCurrent(token, identity, reader), let built else { return }
        cells = built
        cursor = after
        complete = true
        revision &+= 1
    }

    /// Off the main actor: validate every page through the ledger and union it into a copy of `base`.
    /// Any invalid tile drops the whole read (nil), like a read error.
    nonisolated static func build(base: FogCellBitmap, pages: [[String]], owner: String) -> FogCellBitmap? {
        guard var ledger = try? PersonalFogLedger(ownerScope: owner) else { return nil }
        do {
            for (index, tiles) in pages.enumerated() {
                try ledger.applyServerPage(owner: owner, cells: tiles, nextCursor: index + 1)
            }
        } catch {
            return nil
        }
        var bitmap = base
        for cell in ledger.confirmed { try? bitmap.insert(cell) }
        return bitmap
    }

    // MARK: joined layers (rebuilt only when today's or the memory's revision changes)

    private struct JoinKey: Equatable {
        let today: Int?
        let memory: Int
        let identity: RoamExperienceIdentity?
    }

    /// The two fog layers for the overlay, or nil when there are no earlier tiles to draw for `identity`.
    /// Cached: camera ticks re-read this without copying or joining the bitmaps again.
    func layers(today: FogPresentation?, identity: RoamExperienceIdentity?) -> L03FogMemoryLayers? {
        let key = JoinKey(today: today?.revision, memory: revision, identity: identity)
        if let joined, joined.key == key { return joined.layers }
        let made: L03FogMemoryLayers? = cells(for: identity).map { L03FogMemoryLayers(today: today, earlier: $0, memoryRevision: revision) }
        joined = (key, made)
        return made
    }
}

/// Fog with earlier walks, joined once per revision change: `main` is cut out by today's walk plus the earlier tiles,
/// `step` (a flat scrim) by today's walk only, so earlier ground reads one step darker than today's.
struct L03FogMemoryLayers {
    let main: FogPresentation
    let step: FogPresentation

    init(today: FogPresentation?, earlier: FogCellBitmap, memoryRevision: Int) {
        var confirmed = today?.confirmed ?? FogCellBitmap()
        confirmed.formUnion(earlier)
        main = FogPresentation(confirmed: confirmed, pending: today?.pending ?? FogCellBitmap(),
                               revision: (today?.revision ?? -1) &* 31 &+ memoryRevision &* 1_000_003,
                               coverage: today?.coverage ?? .unknown(.notLoaded), datum: .gcj02)
        var cut = today?.confirmed ?? FogCellBitmap()
        if let pending = today?.pending { cut.formUnion(pending) }
        step = FogPresentation(confirmed: cut, pending: FogCellBitmap(), revision: today?.revision ?? -1,
                               coverage: today?.coverage ?? .unknown(.notLoaded), datum: .gcj02)
    }
}

/// The walk map's fog with earlier walks: two `FogViewportLayer`s (`L03FogMemoryLayers`), each one Canvas over a merged
/// mask of the visible window (`FogMaskCache`), however many tiles there are. 迷雾 off draws no fog at all (recording
/// goes on); 已点亮的区域 off, still loading, read failed or another account: today's fog exactly as before.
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
        if fogOn, let viewport = viewport() {
            if earlierOn, let layers = memory.layers(today: today, identity: identity) {
                ZStack {
                    FogViewportLayer(fog: layers.main, viewport: viewport, size: size)
                    FogViewportLayer(fog: layers.step, viewport: viewport, size: size, style: Self.stepStyle)
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            } else if let today {
                FogViewportLayer(fog: today, viewport: viewport, size: size)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
    }

    private static let stepStyle: FogScrimStyle = {
        let base = FogScrimStyle.reveal(.night)
        return FogScrimStyle(red: base.red, green: base.green, blue: base.blue, opacity: stepOpacity)
    }()
}
