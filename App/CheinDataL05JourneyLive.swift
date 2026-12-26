import Foundation
import Observation
import UIKit
import CheinRoute
import L05Journey

/// Live data for the L05Journey native pages (journey-promo, journey-xmas, p3-badge-wall, p3-stamp-album,
/// p3-stamp-camera, p3-object-cards). Built from the same session readers and services the old screens used:
/// `PlayerJourneyPromoModel` (affiliate summary), `PlayerChristmasRoutes` / `XmasHuntHomeView`,
/// `ProfileBadgesView`, `RoamStampAlbumView` / `RoamAlbumMetadataDestination`, `SessionRoamStampCameraView`
/// and `SessionObjectCardsView` / `ObjectCardDetail` rename. No new endpoints; writes only through Core services.
@MainActor @Observable final class L05JourneyLive: L05JourneyData, L05StampAlbumData {
    @ObservationIgnored private weak var session: AppSession?
    /// Observed by the open page: the account id changed (saved sign-in back, expired, another account).
    private(set) var l05AccountEpoch = 0

    init(session: AppSession) {
        self.session = session
    }

    var l05IsSignedIn: Bool {
        guard let session else { return false }
        return session.account != nil && session.token != nil
    }

    /// `NativeSessionLinkIntake`, when the account id changes (through `L05JourneyInviteLive.accountChanged`).
    static func accountChanged() {
        (CheinData.resolve(L05JourneyData.self) as? L05JourneyLive)?.l05AccountEpoch += 1
        // The roam tools of the passport have the same cold start.
        L04PassportLive.accountChanged()
    }

    // MARK: journey-promo

    func l05Promo() async -> CheinLoad<L05JourneyPromoLive> {
        guard let session else { return .failed(message: "unavailable") }
        guard let token = session.token, AuthRequestBuilder.isValidToken(token) else {
            return .failed(message: L05JourneySignedOut)
        }
        guard let source = session.composition.playerJourneySource() else { return .failed(message: "unavailable") }
        let account = session.account?.id
        let envelope: JourneyEnvelope
        do {
            envelope = try await source.affiliate(token: token)
        } catch {
            return .failed(message: "network")
        }
        // The answer belongs to the account that asked; a switch during the read drops it.
        guard session.account?.id == account else { return .failed(message: L05JourneySignedOut) }
        switch PlayerJourneyPromoProjection.phase(envelope) {
        case .auth:
            // The server ended this sign-in: it expires here as elsewhere, so 登录 can sign in again.
            session.expireIfMatching(error: APIError.unauthorized, stamp: session.sessionRevision, credential: token)
            return .failed(message: L05JourneySignedOut)
        case .failed, .loading:
            return .failed(message: "error")
        case .ready(let content):
            return .loaded(Self.promo(content))
        }
    }

    private static func promo(_ content: JourneyPromoContent) -> L05JourneyPromoLive {
        let buckets: [L05JourneyPromoBucket] = content.buckets.map { bucket in
            L05JourneyPromoBucket(kind: bucket.kind.rawValue, amount: bucket.amountText,
                                  multiCurrency: bucket.multiCurrency, count: bucket.count)
        }
        // The row's place goes into its id: the server names no id, and two rows of one campaign and target, or two links
        // issued in one second, had the same one (the list then drew one row twice).
        let deals: [L05JourneyPromoDeal] = content.campaigns.enumerated().map { index, campaign in
            L05JourneyPromoDeal(id: "\(index).\(campaign.id)", title: campaign.title, attributed: campaign.attributed,
                                paid: campaign.paid, refunded: campaign.refunded)
        }
        let links: [L05JourneyPromoLink] = content.links.enumerated().map { index, link in
            L05JourneyPromoLink(id: "\(index).\(link.id)", title: link.title, active: link.active, expires: link.expiresText,
                                shareLink: link.shareURL?.url.absoluteString)
        }
        return L05JourneyPromoLive(buckets: buckets, heldOrders: content.heldOrders, deals: deals, links: links)
    }

    // MARK: journey-xmas

    func l05Xmas() async -> CheinLoad<L05JourneyXmasLive> {
        guard let session else { return .failed(message: "unavailable") }
        // The hunt is on only while the server publishes one of its topics (the read 官方路线 makes). No fixed dates.
        guard let reader = session.officialRouteReader else { return .failed(message: "unavailable") }
        let rows: Result<[OfficialRoute], Error>
        do { rows = .success(try await reader.list()) } catch { rows = .failure(error) }
        switch XmasHuntSeason.state(rows, topicIDs: XmasHuntCatalogSource.topicIDs) {
        case .failed: return .failed(message: "error")
        case .off: return .empty
        case .on: break
        }
        // MP xmas/index.js: the city list is the catalogue alone ("不发请求"); a route's topic is read when it opens.
        guard let catalog = await XmasHuntCatalogSource.load() else { return .failed(message: "unavailable") }
        let account = session.account.map { String($0.id) } ?? ""
        let cards = XmasCardStore(account: account).all()
        let cities: [L05JourneyXmasCity] = catalog.cities.map { city in
            let english = city.en?.name
            let lit = cards.filter { $0.city == city.name || (english != nil && $0.city == english) }.count
            return L05JourneyXmasCity(id: city.id, trees: city.trees.count, routes: city.routes.count, lit: lit)
        }
        return .loaded(L05JourneyXmasLive(cities: cities))
    }

    // MARK: p3-badge-wall

    func l05Badges() async -> CheinLoad<L05JourneyBadgeWallLive> {
        guard let session else { return .failed(message: "unavailable") }
        let reader = session.profileReader
        guard reader.identity != nil else { return .failed(message: L05JourneySignedOut) }
        guard reader.isConfigured else { return .failed(message: "unavailable") }
        let wall: ProfileBadgeWall
        do {
            wall = try await reader.profileBadges()
        } catch {
            return .failed(message: ProfileReadIssueCopy.kind(of: error) == .signIn ? L05JourneySignedOut : "error")
        }
        let origins = approvedImageOrigins(session)
        var badges: [L05JourneyBadgeLive] = []
        // Identity cards in server order (lit first, then locked), then medals in medal-wall order (never locked).
        let identities = wall.identities.filter { $0.unlocked } + wall.identities.filter { !$0.unlocked }
        for (index, badge) in identities.enumerated() {
            badges.append(L05JourneyBadgeLive(
                id: "identity.\(index).\(badge.badgeCode)", code: badge.badgeCode, family: .identity,
                name: badge.badgeName, nameEn: badge.nameEn,
                track: ObjectBadgePresentation.track(category: badge.category),
                statement: badge.statement, condition: badge.unlockHint,
                obtained: badge.unlocked ? CheinZone.wallText(badge.unlockTime, in: CheinZone.player) : nil, locked: !badge.unlocked,
                image: Self.approved(badge.iconURL, origins: origins)))
        }
        for (index, medal) in (wall.medals ?? []).enumerated() {
            badges.append(L05JourneyBadgeLive(
                id: "medal.\(index).\(medal.badgeCode)", code: medal.badgeCode,
                family: medal.isAchievement ? .achievement : .city,
                name: medal.medalName, nameEn: "", track: 0, statement: "",
                condition: medal.displayCondition, obtained: CheinZone.wallText(medal.getTime, in: CheinZone.player), locked: false,
                image: Self.approved(medal.medalImage, origins: origins)))
        }
        if badges.isEmpty && !wall.isPartial { return .empty }
        return .loaded(L05JourneyBadgeWallLive(badges: badges, partial: wall.isPartial))
    }

    // MARK: p3-stamp-album

    @ObservationIgnored private(set) var l05StampTotal: Int?

    func l05Stamps(page: Int, pageSize: Int) async -> CheinLoad<L05JourneyStampPageLive> {
        guard let session else { return .failed(message: "unavailable") }
        // Same album as the account passport pile: the metadata album when configured, else the roam album.
        let reader: any RoamExperienceReading
        if session.roamAlbumMetadataReader.isConfigured {
            reader = session.roamAlbumMetadataReader
        } else {
            reader = session.roamExperienceReader
        }
        guard reader.identity != nil else { return .failed(message: L05JourneySignedOut) }
        guard reader.isConfigured else { return .failed(message: "unavailable") }
        let result: RoamAlbumPage
        do {
            result = try await reader.album(page: max(page, 1), pageSize: max(pageSize, 1))
        } catch {
            l05StampTotal = nil
            return .failed(message: Self.issue(error))
        }
        l05StampTotal = result.total
        let origins = approvedImageOrigins(session)
        let stamps: [L05JourneyStampLive] = result.list.filter { $0.isVisible }.map { stamp in
            L05JourneyStampLive(id: String(stamp.id), picture: Self.approved(stamp.picUrl, origins: origins),
                                caption: stamp.caption ?? "", date: Self.monthDay(stamp.createTime))
        }
        if page <= 1 && stamps.isEmpty && !result.hasMore { return .empty }
        return .loaded(L05JourneyStampPageLive(stamps: stamps, hasMore: result.hasMore))
    }

    // MARK: p3-stamp-camera

    var l05StampCameraEnabled: Bool { session?.stampCameraEnabled ?? false }

    func l05SaveStamp(jpeg: Data, caption: String) async -> L05JourneyStampSaveResult {
        switch await l05SaveStampAnswer(jpeg: jpeg, caption: caption) {
        case .saved(let id): return .saved(id: id)
        case .unavailable: return .unavailable
        case .noAnswer, .unconfirmed, .refused, .signedOut, .notStored: return .failed
        }
    }

    /// Through `RoamStampSaver`: a create without an answer is finished first with its kept key, then this photo is sent.
    func l05SaveStampAnswer(jpeg: Data, caption: String) async -> L05StampSaveAnswer {
        guard let session else { return .unavailable }
        guard l05IsSignedIn else { return .signedOut }
        guard session.stampCameraEnabled else { return .unavailable }
        // Same 4:5 crop, resize and metadata strip as the old camera (RoamStampPixelCrop).
        let account = session.account?.id
        let refusal = RoamStampRefusal()
        let outcome = await RoamStampSaver.shared.save(photo: jpeg, caption: caption, make: { [weak session] in
            // Another account signed in while this save waited its turn: nothing is sent for it.
            guard let session, session.account?.id == account else { return nil }
            return refusal.keep(session.makeRoamStampCaptureCoordinator())
        }, render: { data in
            UIImage(data: data).flatMap { try? RoamStampPixelCrop.render($0) }
        })
        switch outcome {
        case .saved(let id): return .saved(id: id)
        case .unavailable: return .unavailable
        case .noAnswer: return .noAnswer
        case .unconfirmed: return .unconfirmed
        case .refused(let message): return .refused(message: message ?? refusal.sentence)
        case .signedOut: return .signedOut
        case .notStored: return .notStored
        }
    }

    // MARK: p3-object-cards

    func l05Objects(category: String) async -> CheinLoad<L05JourneyObjectsLive> {
        guard let session else { return .failed(message: "unavailable") }
        let reader = session.objectCardReader
        guard reader.isAuthenticated else { return .failed(message: L05JourneySignedOut) }
        guard reader.isConfigured else { return .failed(message: "unavailable") }
        let cards: [ObjectCard]
        do {
            // Every page of the category: the pile has no 读取更多, so the list must come whole.
            cards = try await reader.everyCard(category: Self.coreCategory(category))
        } catch {
            return .failed(message: Self.issue(error))
        }
        if cards.isEmpty { return .empty }
        let origins = approvedImageOrigins(session)
        let objects: [L05JourneyObjectLive] = cards.map { card in
            L05JourneyObjectLive(id: card.id, title: ObjectCardTitleOverrides.shared.title(for: card),
                                 category: Self.laneCategory(card.category), place: card.place,
                                 picture: Self.approved(card.thumbnail, origins: origins), generating: card.generating)
        }
        return .loaded(L05JourneyObjectsLive(objects: objects))
    }

    func l05RenameObject(id: String, title: String) async -> L05JourneyRenameResult {
        guard let service = session?.playerGapService, let numeric = Int(id), numeric > 0 else { return .failed(message: nil) }
        switch await service.renameObjectCard(id: numeric, title: title) {
        case .renamed(let saved):
            ObjectCardTitleOverrides.shared.set(saved, for: id)
            return .renamed(title: saved)
        case .dropped:
            return .dropped
        case .failed(let message):
            return .failed(message: message)
        }
    }

    // MARK: helpers

    private static func coreCategory(_ key: String) -> ObjectCardCategory {
        switch key {
        case "food": return .food
        case "books": return .books
        case "bags": return .bags
        case "clothing": return .clothing
        case "electronics": return .electronics
        case "daily": return .household
        case "toys": return .toys
        case "other": return .other
        default: return .all
        }
    }

    private static func laneCategory(_ raw: String) -> String {
        switch ObjectCardCategory(rawValue: raw) {
        case .food?: return "food"
        case .books?: return "books"
        case .bags?: return "bags"
        case .clothing?: return "clothing"
        case .electronics?: return "electronics"
        case .household?: return "daily"
        case .toys?: return "toys"
        case .other?: return "other"
        // The server leaves an object it does not recognise without a category: it is not 其他.
        default: return ""
        }
    }

    private static func issue(_ error: Error) -> String {
        if let api = error as? APIError {
            switch api {
            case .unauthorized, .httpStatus(401): return L05JourneySignedOut
            case .httpStatus(403): return L05JourneyNoPermission
            default: return "error"
            }
        }
        return "error"
    }

    /// `MM.dd` from a `YYYY-MM-DD…` time; empty when the server sent none.
    private static func monthDay(_ value: String?) -> String {
        guard let value, value.count >= 10 else { return "" }
        let head = Array(value.prefix(10))
        guard head[4] == "-", head[7] == "-" else { return "" }
        return String(head[5...6]) + "." + String(head[8...9])
    }

    /// Server art loads only from the approved media origins (same set as the old bounded image loader).
    private func approvedImageOrigins(_ session: AppSession) -> Set<String> {
        var origins = Set<String>()
        if let baseURL = session.regionalConfiguration?.apiConfiguration?.baseURL {
            origins.formUnion(RetainedImageOrigin.configured(
                apiBase: baseURL,
                extra: Bundle.main.object(forInfoDictionaryKey: "CYStampImageOrigins") as? String
            ))
        }
        for host in session.playKitArtworkHosts where !host.isEmpty {
            if let origin = ObjectCardMediaPolicy.origin("https://" + host) {
                origins.insert(origin)
            }
        }
        return origins
    }

    private static func approved(_ raw: String, origins: Set<String>) -> String {
        // An http address of the own bucket is the same picture over https (as the upload answers are read).
        let address = RetainedImageOrigin.secured(raw.trimmingCharacters(in: .whitespacesAndNewlines))
        guard let url = URL(string: address),
              RetainedImageOrigin.accepts(url, origins: origins) else { return "" }
        return url.absoluteString
    }
}

@MainActor enum L05JourneyLiveRegistration {
    static func register(_ session: AppSession) {
        CheinData.register(L05JourneyData.self, L05JourneyLive(session: session))
        CheinData.register(JourneyReportData.self, L05JourneyReportLive(session: session))
        // batch 28: journey-landing on live data (App/CheinDataL05JourneyInviteLive.swift).
        L05JourneyInviteLiveRegistration.register(session)
        // batch 28: journey-settle on live data (App/CheinDataL05JourneySettleLive.swift).
        L05JourneySettleLiveRegistration.register(session)
        // batch 28: journey-seats on live data (App/CheinDataL05JourneySeatsLive.swift).
        L05JourneySeatsLiveRegistration.register(session)
    }
}

// MARK: - journey-report links (journey-ways-in-1224)

extension L05JourneyReportLive {
    static let linkPage = "subpackageJourney/pages/report/index"

    /// journey-ways-in-1224: a report link (`subpackageJourney/pages/report/index?activityId=&topicId=&runId=&registrationId=`)
    /// opens the native 本局战报 while its provider is registered, instead of the old report sheet. Only the keys the
    /// page reads come along (`JourneyReportAsk.paramKeys`), each as canonical digits; `topicName` (free text) never
    /// does. A key with letters (or `07`, `-7`) refuses the whole link, as the old route did (`MPParityRoute`): nil
    /// keeps the old way. Without an activity or topic the page shows its own 链接已失效.
    static func request(query: [String: String], open: Bool) -> CheinOpenRequest? {
        guard open else { return nil }
        var params: [String: String] = [:]
        for key in JourneyReportAsk.paramKeys {
            guard let raw = query[key]?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else { continue }
            guard let id = NativeSessionLinkPage.canonicalID(raw) else { return nil }
            params[key] = String(id)
        }
        return CheinOpenRequest(page: "journey-report", params: params)
    }

    /// `NativeSessionLinkPage`: the native report for a report link; nil for any other page or without the provider.
    static func request(for link: MiniProgramPageLink) -> CheinOpenRequest? {
        guard link.page == linkPage else { return nil }
        return request(query: link.query, open: CheinData.resolve(JourneyReportData.self) != nil)
    }
}

// MARK: - journey-report (ui-1 live-report)

/// ui-1 live-report: live data for the new 本局战报 page (`JourneyReportPage`, page id `journey-report`).
/// Reads what the older `App/JourneyReportViews.swift` (`PlayerJourneyReportModel`) reads, through the same clients:
/// - head: `JourneyLoopSource.report` → `PlayerJourneyProjection.report` (run id check, gone / denied / auth)
/// - memory: `JourneyLoopSource.memory` → `PlayerJourneyProjection.memory`
/// - stops + own choices: `PlayExperienceService.nodes` (`/api/play/nodes`, the read the play page already makes)
/// - nearby: `finishNearbyRouteEnabled` + `ProductionPlayFinishRouteReader` + `PlayFinishRouteCard.pick`
///   (as `SessionPlayRuntimeView.mountTeamAndFinish`).
/// - share: `JourneyLoopSource.issueReferralToken` on the player's tap (as `PlayerJourneyShare.issued` for the settle)
/// Otherwise read only; no new endpoint. Every value the server does not send stays nil.
@MainActor @Observable final class L05JourneyReportLive: JourneyReportData {
    @ObservationIgnored private weak var session: AppSession?
    /// Observed by the open page: the account id changed (saved sign-in back, expired, signed out).
    private(set) var journeyReportAccountEpoch = 0

    init(session: AppSession) {
        self.session = session
    }

    /// Only with a valid token: a signed-out session has no account here.
    var journeyReportAccount: String? {
        guard let session, let token = session.token, AuthRequestBuilder.isValidToken(token),
              let account = session.account else { return nil }
        return String(account.id)
    }

    /// `NativeSessionLinkIntake`, when the account id changes (through `L05JourneyInviteLive.accountChanged`).
    static func accountChanged() {
        (CheinData.resolve(JourneyReportData.self) as? L05JourneyReportLive)?.journeyReportAccountEpoch += 1
    }

    private func scope(_ ask: JourneyReportAsk) -> JourneyRunScope {
        var scope = JourneyRunScope()
        scope.activityID = ask.activityID
        scope.topicID = ask.topicID
        scope.runID = ask.runID
        return scope
    }

    // MARK: Head

    func journeyReport(_ ask: JourneyReportAsk) async -> CheinLoad<JourneyReportLive> {
        guard let session, let account = journeyReportAccount, let token = session.token else {
            return .failed(message: JourneyReportFailure.signedOut.rawValue)
        }
        guard ask.activityID != nil || ask.topicID != nil else { return .failed(message: JourneyReportFailure.missing.rawValue) }
        guard let source = session.composition.playerJourneySource() else { return .failed(message: JourneyReportFailure.error.rawValue) }
        let run = scope(ask)
        let envelope: JourneyEnvelope
        do {
            envelope = try await source.report(activityID: run.activityID, topicID: run.topicID, runID: run.runID, token: token)
        } catch {
            return .failed(message: JourneyReportFailure.error.rawValue)
        }
        // The answer belongs to the account that asked; a switch during the read drops it.
        guard journeyReportAccount == account else { return .failed(message: JourneyReportFailure.signedOut.rawValue) }
        switch PlayerJourneyProjection.report(envelope, scope: run, surface: .report) {
        case .ready(let report):
            let share = PlayerJourneyShare.url(report: report, scope: run, source: source, token: token)
            // The finish time behind `dateLabel` (Beijing-day text), so the page can show it in its own language.
            let finishedAt = PostGameRunReport.decode(envelope.dataJSON)?.completedAt
            return .loaded(Self.head(report, account: account, shareURL: share, finishedAt: finishedAt))
        case .auth:
            // The server ended this sign-in: it expires here as elsewhere, so 登录 can sign in again.
            session.expireIfMatching(error: APIError.unauthorized, stamp: session.sessionRevision, credential: token)
            return .failed(message: JourneyReportFailure.signedOut.rawValue)
        case .missing:
            return .failed(message: JourneyReportFailure.missing.rawValue)
        case .gone:
            return .failed(message: JourneyReportFailure.gone.rawValue)
        case .denied(let reason):
            return .failed(message: JourneyReportFailure.refused(reason))
        case .failed, .loading:
            return .failed(message: JourneyReportFailure.error.rawValue)
        }
    }

    static func head(_ report: JourneyReport, account: String, shareURL: URL?, finishedAt: Date? = nil) -> JourneyReportLive {
        let result: JourneyReportLive.Result?
        switch report.result {
        case .legitimate: result = .cleared
        case .assisted: result = .assisted
        case .ended: result = .ended
        case .inProgress: result = .inProgress
        case .notStarted: result = .notStarted
        case nil: result = nil
        }
        let nodes = report.nodes.map { node in
            JourneyReportLiveNode(
                id: node.id, name: node.name,
                assist: node.mode.map { mode -> JourneyReportLiveNode.Assist in mode == .skipped ? .skipped : .revealed },
                score: node.score, photoURL: JourneyNodePhoto.url(node.photoURL)?.absoluteString
            )
        }
        return JourneyReportLive(
            account: account, legacy: report.legacy, result: result, finished: report.finished, inProgress: report.inProgress,
            dateText: report.dateLabel, nodesText: report.nodesText, elapsedText: report.elapsedText,
            score: report.score, rank: report.rank, penaltyText: report.penaltyText, backpackItems: report.rewardItems,
            runID: report.runID, activityID: report.activityID, topicID: report.topicID, nodes: nodes, shareURL: shareURL,
            finishedAt: finishedAt
        )
    }

    // MARK: Share

    /// MP report/index.js `onShareAppMessage`: 点分享才签发. The activity where the run has one, else the topic; a refused or
    /// lost answer shares the public topic link.
    func journeyReportShareLink(_ report: JourneyReportLive) async -> String? {
        guard let session, report.account == journeyReportAccount, let token = session.token,
              let source = session.composition.playerJourneySource() else { return nil }
        let fallback = report.shareURL?.absoluteString
        guard let target = report.activityID ?? report.topicID else { return fallback }
        let type = report.activityID == nil ? 1 : 2
        let envelope = try? await source.issueReferralToken(targetType: type, targetID: target, token: token)
        // A link of the account before is never handed over.
        guard report.account == journeyReportAccount else { return nil }
        let issued = envelope.flatMap { PlayerJourneyProjection.referralLandingURL($0) }
        return issued?.absoluteString ?? fallback
    }

    // MARK: Memory

    func journeyReportMemory(_ ask: JourneyReportAsk, runID: String?) async -> CheinLoad<JourneyReportLiveMemory> {
        guard let session, let account = journeyReportAccount, let token = session.token else {
            return .failed(message: JourneyReportFailure.signedOut.rawValue)
        }
        guard let source = session.composition.playerJourneySource() else { return .failed(message: JourneyReportFailure.error.rawValue) }
        let run = runID ?? ask.runID
        let envelope: JourneyEnvelope
        do {
            envelope = try await source.memory(activityID: ask.activityID, topicID: ask.topicID, runID: run, token: token)
        } catch {
            return .failed(message: JourneyReportFailure.error.rawValue)
        }
        guard journeyReportAccount == account else { return .failed(message: JourneyReportFailure.signedOut.rawValue) }
        switch PlayerJourneyProjection.memory(envelope, runID: run) {
        case .ready(let memory):
            return .loaded(Self.memory(memory))
        case .empty:
            return .empty
        case .failed, .loading, .idle:
            return .failed(message: JourneyReportFailure.error.rawValue)
        }
    }

    static func memory(_ memory: JourneyMemory) -> JourneyReportLiveMemory {
        JourneyReportLiveMemory(
            participants: memory.participants,
            moments: memory.moments.map { moment in
                JourneyReportLiveMoment(id: moment.id, dayText: moment.dayText, place: moment.name, timeText: moment.timeText,
                                        text: moment.text, pictureURL: moment.pictureURL)
            }
        )
    }

    // MARK: Play (stops + own choices)

    private func playScope(_ ask: JourneyReportAsk) -> PlaySessionScope? {
        if let id = ask.activityID.flatMap(Int.init), id > 0 { return .activity(id) }
        if let id = ask.topicID.flatMap(Int.init), id > 0 { return .topic(id) }
        return nil
    }

    private func playService() -> PlayExperienceService? {
        guard let session, let api = session.regionalConfiguration?.apiConfiguration else { return nil }
        return PlayExperienceService(configuration: api, transport: session.runtimeHTTPTransport, enabled: [.reads])
    }

    func journeyReportPlay(_ ask: JourneyReportAsk, runID: String?) async -> CheinLoad<JourneyReportLivePlay> {
        guard let session, let account = journeyReportAccount, let token = session.token else {
            return .failed(message: JourneyReportFailure.signedOut.rawValue)
        }
        guard let scope = playScope(ask), let service = playService() else { return .empty }
        let document: PlayExperienceDocument
        do {
            document = try await service.nodes(scope: scope, token: token)
        } catch {
            return .failed(message: JourneyReportFailure.error.rawValue)
        }
        guard journeyReportAccount == account else { return .failed(message: JourneyReportFailure.signedOut.rawValue) }
        return .loaded(Self.play(document.base, runID: runID))
    }

    /// Stops with their coordinates, and the choices of the signed-in player's OWN route state (the route-state read
    /// is per account; a teammate's log is never read). `sessionId` and the report's `runId` are the same id
    /// (`topic_route_session.id`); the choices show only when both are present and equal (`JourneyReportOwnRun`).
    static func play(_ base: PlayNodesResult, runID: String?) -> JourneyReportLivePlay {
        let stops = base.nodes.map { node in
            JourneyReportLiveStop(nodeID: node.id, name: node.name, latitude: node.latitude, longitude: node.longitude)
        }
        var choices: [JourneyReportLiveChoice] = []
        if let route = base.routeState, let log = route.decisionLog, JourneyReportOwnRun.matches(sessionID: route.sessionID, runID: runID) {
            choices = log.entries.map { entry in
                JourneyReportLiveChoice(fromNodeID: entry.fromNodeID, toNodeID: entry.toNodeID, at: entry.recordedAt?.displayText)
            }
        }
        // No saved-track read and no walked distance exist for a play run today: left empty / nil.
        return JourneyReportLivePlay(topicName: base.topicName, stops: stops, choices: choices)
    }

    // MARK: Nearby

    func journeyReportNearby(_ ask: JourneyReportAsk, report: JourneyReportLive, play: JourneyReportLivePlay?) async -> JourneyReportLiveNearby? {
        guard let session, report.finished, !report.inProgress, let account = journeyReportAccount, report.account == account else { return nil }
        guard await session.finishNearbyRouteEnabled(), journeyReportAccount == account,
              let reader = session.playFinishRouteReader() else { return nil }
        // Origin: the last completed stop with a coordinate (Core `PlayFinishOrigin.resolve`); the device location is
        // never sampled. The report lists completed stops, so each located one counts as done.
        // `doneAt` is the stop's place in the report, so the last listed stop wins.
        var order: [String: Double] = [:]
        for (index, node) in report.nodes.enumerated() where order[node.id] == nil { order[node.id] = Double(index + 1) }
        let origin = PlayFinishOrigin.resolve((play?.stops ?? []).map { stop in
            let at = order[String(stop.nodeID)]
            return (done: at != nil, latitude: stop.latitude, longitude: stop.longitude, doneAt: at)
        })
        guard let origin, let rows = try? await reader.rows(origin: origin), journeyReportAccount == account else { return nil }
        let activity = (report.activityID ?? ask.activityID).flatMap(Int.init)
        let topic = (report.topicID ?? ask.topicID).flatMap(Int.init)
        guard let card = PlayFinishRouteCard.pick(rows, currentActivityID: activity, currentTopicID: topic, now: Date()) else { return nil }
        return JourneyReportLiveNearby(activityID: card.activityID, title: card.title, coverURL: card.coverURL, distanceMeters: card.distanceMeters)
    }
}

/// 圣诞寻树 is on while the published official-route list (`OfficialRouteReader.list()`) holds at least one of the
/// hunt's topics (mini-program rule: a hunt topic is in the published list). A failed read is not "season over".
enum XmasHuntSeason: Equatable {
    case on, off, failed

    static func state(_ rows: Result<[OfficialRoute], Error>, topicIDs: Set<Int>) -> XmasHuntSeason {
        switch rows {
        case .failure:
            return .failed
        case .success(let list):
            let published = list.contains { row in
                guard row.kind == .topic, let id = Int(row.id) else { return false }
                return topicIDs.contains(id)
            }
            return published ? .on : .off
        }
    }
}
