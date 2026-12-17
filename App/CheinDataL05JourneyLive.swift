import Foundation
import UIKit
import CheinRoute
import L05Journey

/// Live data for the L05Journey native pages (journey-promo, journey-xmas, p3-badge-wall, p3-stamp-album,
/// p3-stamp-camera, p3-object-cards). Built from the same session readers and services the old screens used:
/// `PlayerJourneyPromoModel` (affiliate summary), `PlayerChristmasRoutes` / `XmasHuntHomeView`,
/// `ProfileBadgesView`, `RoamStampAlbumView` / `RoamAlbumMetadataDestination`, `SessionRoamStampCameraView`
/// and `SessionObjectCardsView` / `ObjectCardDetail` rename. No new endpoints; writes only through Core services.
@MainActor final class L05JourneyLive: L05JourneyData {
    private weak var session: AppSession?

    init(session: AppSession) {
        self.session = session
    }

    var l05IsSignedIn: Bool {
        guard let session else { return false }
        return session.account != nil && session.token != nil
    }

    // MARK: journey-promo

    func l05Promo() async -> CheinLoad<L05JourneyPromoLive> {
        guard let session else { return .failed(message: "unavailable") }
        guard let token = session.token, AuthRequestBuilder.isValidToken(token) else {
            return .failed(message: L05JourneySignedOut)
        }
        guard let source = session.composition.playerJourneySource() else { return .failed(message: "unavailable") }
        let envelope: JourneyEnvelope
        do {
            envelope = try await source.affiliate(token: token)
        } catch {
            return .failed(message: "network")
        }
        switch PlayerJourneyPromoProjection.phase(envelope) {
        case .auth:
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
        let deals: [L05JourneyPromoDeal] = content.campaigns.map { campaign in
            L05JourneyPromoDeal(id: campaign.id, title: campaign.title, attributed: campaign.attributed,
                                paid: campaign.paid, refunded: campaign.refunded)
        }
        let links: [L05JourneyPromoLink] = content.links.map { link in
            L05JourneyPromoLink(id: link.id, title: link.title, active: link.active, expires: link.expiresText)
        }
        return L05JourneyPromoLive(buckets: buckets, heldOrders: content.heldOrders, deals: deals, links: links)
    }

    // MARK: journey-xmas

    func l05Xmas() async -> CheinLoad<L05JourneyXmasLive> {
        guard let session else { return .failed(message: "unavailable") }
        // Live once the first route's topic reads (the routes are published together), as PlayerChristmasRoutes did.
        guard let first = XmasHuntCatalogSource.topicIDs.min() else { return .failed(message: "unavailable") }
        let available = (try? await session.topicReader.topicDetail(id: first)) != nil
        guard available else { return .failed(message: "unavailable") }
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
                obtained: badge.unlocked ? badge.unlockTime : nil, locked: !badge.unlocked,
                image: Self.approved(badge.iconURL, origins: origins)))
        }
        for (index, medal) in (wall.medals ?? []).enumerated() {
            badges.append(L05JourneyBadgeLive(
                id: "medal.\(index).\(medal.badgeCode)", code: medal.badgeCode,
                family: medal.isAchievement ? .achievement : .city,
                name: medal.medalName, nameEn: "", track: 0, statement: "",
                condition: medal.displayCondition, obtained: medal.getTime, locked: false,
                image: Self.approved(medal.medalImage, origins: origins)))
        }
        if badges.isEmpty && !wall.isPartial { return .empty }
        return .loaded(L05JourneyBadgeWallLive(badges: badges, partial: wall.isPartial))
    }

    // MARK: p3-stamp-album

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
            return .failed(message: Self.issue(error))
        }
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
        guard let session, session.stampCameraEnabled,
              let coordinator = session.makeRoamStampCaptureCoordinator() else { return .unavailable }
        defer { if case .created = coordinator.phase {} else { coordinator.cancel() } }
        // Same 4:5 crop, resize and metadata strip as the old camera (RoamStampPixelCrop).
        guard let image = UIImage(data: jpeg), let selection = try? RoamStampPixelCrop.render(image) else { return .failed }
        coordinator.captured(selection)
        coordinator.updateCaption(caption)
        guard coordinator.canUpload else { return .failed }
        await coordinator.upload()
        guard coordinator.phase == .awaitingCreate else { return .failed }
        await coordinator.create()
        if case .created(let id) = coordinator.phase { return .saved(id: id) }
        return .failed
    }

    // MARK: p3-object-cards

    func l05Objects(category: String) async -> CheinLoad<L05JourneyObjectsLive> {
        guard let session else { return .failed(message: "unavailable") }
        let reader = session.objectCardReader
        guard reader.isAuthenticated else { return .failed(message: L05JourneySignedOut) }
        guard reader.isConfigured else { return .failed(message: "unavailable") }
        let cards: [ObjectCard]
        do {
            cards = try await reader.list(category: Self.coreCategory(category)).cards
        } catch let partial as ObjectCardTotalUnknown {
            // A withheld total still lists the cards (not an empty album).
            cards = partial.cards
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
        default: return "other"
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
        guard let url = URL(string: raw.trimmingCharacters(in: .whitespacesAndNewlines)),
              RetainedImageOrigin.accepts(url, origins: origins) else { return "" }
        return url.absoluteString
    }
}

@MainActor enum L05JourneyLiveRegistration {
    static func register(_ session: AppSession) {
        CheinData.register(L05JourneyData.self, L05JourneyLive(session: session))
    }
}
