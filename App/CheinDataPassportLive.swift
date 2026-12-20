import Foundation
import CheinDesign
import CheinRoute
import L04Passport

/// Live data for 季节印章 (passport 2.0) and 回顾故事 (recap stories), CheinUI `L04SeasonPassportData`,
/// `L04SeasonShopDeskData` and `L04RecapStoriesData`, over `PassportRecapClient` (chengyin #424 / #430).
/// Both features follow the server flags from `POST /api/config/features` and stay off until they are on;
/// China production stays refused while `PassportRecapRoutes.productionAdmitted` is false.
@MainActor final class PassportRecapLiveBridge {
    private weak var session: AppSession?
    private var flags: (member: String?, value: LaunchFeatureFlags, at: Date)?
    private static let flagsTTL: TimeInterval = 300

    init(session: AppSession) {
        self.session = session
    }

    var signedIn: Bool { session?.account != nil }

    func client() -> PassportRecapClient? {
        guard let session, let context = session.currentRuntimeDependencyContext, context.market == .china,
              let configuration = try? APIConfiguration(baseURL: context.baseURL) else { return nil }
        return PassportRecapClient(configuration: configuration, transport: session.composition.makeTransport(),
                                   flags: { [weak self] in await self?.currentFlags() ?? .allOff },
                                   token: { [weak session] in session?.g6Token() },
                                   member: { [weak session] in session?.g6MemberID() },
                                   keys: PassportRecapDefaultsKeyStore.shared)
    }

    func enabled(_ feature: PassportRecapFeature) async -> Bool {
        guard client() != nil else { return false }
        return await currentFlags().isOn(feature.rawValue)
    }

    /// One flag read per member per five minutes; a failed read is all-off and is not cached.
    private func currentFlags() async -> LaunchFeatureFlags {
        guard let session else { return .allOff }
        let member = session.g6MemberID()
        if let flags, flags.member == member, Date().timeIntervalSince(flags.at) < Self.flagsTTL { return flags.value }
        guard let reader = session.g6FeatureFlagsReader() else { return .allOff }
        guard case let .loaded(value) = await reader.load(token: session.g6Token()), session.g6MemberID() == member else {
            return .allOff
        }
        flags = (member, value, Date())
        return value
    }

    // MARK: Outcome mapping

    func read<Core, Value: Sendable>(_ call: (PassportRecapClient) async throws -> Core,
                                     empty: (Core) -> Bool = { _ in false },
                                     map: (Core) -> Value) async -> CheinLoad<Value> {
        guard let client = client() else { return .failed(message: Self.offText.combined) }
        do {
            let value = try await call(client)
            return empty(value) ? .empty : .loaded(map(value))
        } catch {
            return .failed(message: Self.copy(error).combined)
        }
    }

    /// Week and year: `NOT_READY` is a page state, not a failure.
    func period<Core, Value: Sendable>(_ call: (PassportRecapClient) async throws -> Core,
                                       map: (Core) -> Value) async -> CheinLoad<L04RecapPeriod<Value>> {
        guard let client = client() else { return .failed(message: Self.offText.combined) }
        do {
            return .loaded(.ready(map(try await call(client))))
        } catch let PassportRecapError.rejected(.notReady, _, context) {
            return .loaded(.notReady(readyAt: PassportRecapInstant.date(context?.readyAt)))
        } catch {
            return .failed(message: Self.copy(error).combined)
        }
    }

    func write<Core, Value: Sendable>(_ call: (PassportRecapClient) async throws -> Core,
                                      map: (Core) -> Value) async -> L04SeasonWrite<Value> {
        guard let client = client() else { return .off }
        do {
            return .done(map(try await call(client)))
        } catch let error as PassportRecapError {
            switch error {
            case .notAdmitted, .rejected(.featureOff, _, _): return .off
            case .signedOut: return .signedOut
            case .outcomeUnknown: return .pending
            case .invalidRequest: return .rejected(L04SeasonIssue(code: "INVALID_REQUEST", copy: Self.cheinCopy(PassportRecapCopy.text(for: error))))
            case let .rejected(_, raw, context):
                return .rejected(L04SeasonIssue(code: raw, copy: Self.cheinCopy(PassportRecapCopy.text(for: error)),
                                                distanceM: context?.distanceM, radiusM: context?.radiusM,
                                                colourEarnedAt: PassportRecapInstant.date(context?.colourEarnedAt)))
            }
        } catch {
            return .pending
        }
    }

    private static let offText = PassportRecapCopy.Text("暂未开放", "Not available yet")

    private static func copy(_ error: Error) -> PassportRecapCopy.Text {
        if let error = error as? PassportRecapError { return PassportRecapCopy.text(for: error) }
        return PassportRecapCopy.text(for: .outcomeUnknown)
    }

    nonisolated static func cheinCopy(_ text: PassportRecapCopy.Text) -> CheinCopy { CheinCopy(zh: text.zh, en: text.en) }
}

/// Survives relaunch, so a stamp or claim whose answer was lost is replayed with the same key.
final class PassportRecapDefaultsKeyStore: PassportRecapKeyStoring, @unchecked Sendable {
    static let shared = PassportRecapDefaultsKeyStore()
    private let defaults = UserDefaults.standard
    private let prefix = "passportRecap.idem."

    func key(for scope: String) -> String? { defaults.string(forKey: prefix + scope) }

    func setKey(_ key: String?, for scope: String) {
        if let key { defaults.set(key, forKey: prefix + scope) } else { defaults.removeObject(forKey: prefix + scope) }
    }
}

// MARK: - Passport

@MainActor final class L04SeasonPassportLive: L04SeasonPassportData {
    private let bridge: PassportRecapLiveBridge

    init(bridge: PassportRecapLiveBridge) {
        self.bridge = bridge
    }

    var l04SeasonSignedIn: Bool { bridge.signedIn }

    func l04SeasonsEnabled() async -> Bool { await bridge.enabled(.passportSets) }

    func l04SeasonSets(cityCode: String?) async -> CheinLoad<[L04SeasonSet]> {
        await bridge.read({ try await $0.sets(cityCode: cityCode) }, empty: { $0.items.isEmpty }, map: { $0.items.map(PassportRecapMapping.set) })
    }

    func l04SeasonSet(id: Int64) async -> CheinLoad<L04SeasonSetDetail> {
        await bridge.read({ try await $0.set(id: id) }, map: PassportRecapMapping.detail)
    }

    func l04SeasonEarn(_ input: L04SeasonEarnInput) async -> L04SeasonWrite<L04SeasonEarn> {
        await bridge.write({
            try await $0.earn(stationID: input.stationID, plateCode: input.plateCode, lat: input.lat, lng: input.lng,
                              coordSystem: PassportRecapMapping.coordSystem(input.coordSystem), accuracyM: input.accuracyM)
        }, map: PassportRecapMapping.earn)
    }

    func l04SeasonMerchantCode(stationID: Int64) async -> L04SeasonWrite<L04SeasonMerchantCode> {
        await bridge.write({ try await $0.merchantCode(stationID: stationID) }) {
            L04SeasonMerchantCode(code: $0.code, expiresAt: PassportRecapInstant.date($0.expiresAt), merchantName: $0.merchantName)
        }
    }

    func l04SeasonRewards(setID: Int64) async -> CheinLoad<L04SeasonRewards> {
        await bridge.read({ try await $0.rewards(setID: setID) }) {
            L04SeasonRewards(progress: PassportRecapMapping.progress($0.progress), rewards: $0.rewards.compactMap(PassportRecapMapping.reward),
                             shops: $0.shops.map(PassportRecapMapping.shop), claim: $0.myClaim.map(PassportRecapMapping.claim))
        }
    }

    func l04SeasonClaim(setID: Int64, tier: L04SeasonTier, shopID: Int64) async -> L04SeasonWrite<L04SeasonClaim> {
        let core: PassportRewardTier = tier == .gold ? .gold : .white
        return await bridge.write({ try await $0.claim(setID: setID, tier: core, pickupMerchantID: shopID) }) {
            PassportRecapMapping.claim($0.claim)
        }
    }

    func l04SeasonMyClaims() async -> CheinLoad<[L04SeasonClaim]> {
        await bridge.read({ try await $0.myClaims() }, empty: { $0.items.isEmpty }, map: { $0.items.map(PassportRecapMapping.claim) })
    }

    func l04SeasonChangeShop(claimID: Int64, shopID: Int64) async -> L04SeasonWrite<L04SeasonClaim> {
        await bridge.write({ try await $0.changeShop(claimID: claimID, pickupMerchantID: shopID) }) { PassportRecapMapping.claim($0.claim) }
    }

    func l04SeasonForfeit(claimID: Int64) async -> L04SeasonWrite<L04SeasonClaim> {
        await bridge.write({ try await $0.forfeit(claimID: claimID) }) { PassportRecapMapping.claim($0.claim) }
    }

    func l04SeasonGift(claimID: Int64, toMemberID: Int64) async -> L04SeasonWrite<L04SeasonClaim> {
        await bridge.write({ try await $0.gift(claimID: claimID, toMemberID: toMemberID) }) { PassportRecapMapping.claim($0.claim) }
    }
}

@MainActor final class L04SeasonShopDeskLive: L04SeasonShopDeskData {
    private let bridge: PassportRecapLiveBridge

    init(bridge: PassportRecapLiveBridge) {
        self.bridge = bridge
    }

    func l04SeasonsEnabled() async -> Bool { await bridge.enabled(.passportSets) }

    func l04SeasonColourUnlock(code: String) async -> L04SeasonWrite<L04SeasonColourUnlock> {
        await bridge.write({ try await $0.colourUnlock(code: code) }) {
            L04SeasonColourUnlock(already: $0.already, stationName: $0.stationName, setName: $0.setName,
                                  colourEarnedAt: PassportRecapInstant.date($0.colourEarnedAt))
        }
    }

    func l04SeasonPickupLookup(code: String) async -> L04SeasonWrite<L04SeasonPickup> {
        await bridge.write({ try await $0.pickupLookup(pickupCode: code) }, map: PassportRecapMapping.pickup)
    }

    func l04SeasonPickupRedeem(code: String) async -> L04SeasonWrite<L04SeasonPickup> {
        await bridge.write({ try await $0.pickupRedeem(pickupCode: code) }, map: PassportRecapMapping.pickup)
    }
}

// MARK: - Recaps

@MainActor final class L04RecapStoriesLive: L04RecapStoriesData {
    private let bridge: PassportRecapLiveBridge

    init(bridge: PassportRecapLiveBridge) {
        self.bridge = bridge
    }

    var l04RecapSignedIn: Bool { bridge.signedIn }

    func l04RecapsEnabled() async -> Bool { await bridge.enabled(.recapStories) }

    func l04RecapGame(routeSessionID: Int64) async -> CheinLoad<L04RecapGame> {
        await bridge.read({ try await $0.game(routeSessionID: routeSessionID) }, map: PassportRecapMapping.game)
    }

    func l04RecapGames(limit: Int) async -> CheinLoad<[L04RecapGame]> {
        await bridge.read({ try await $0.games(limit: limit) }, empty: { $0.items.isEmpty }, map: { $0.items.map(PassportRecapMapping.game) })
    }

    func l04RecapWeek(_ week: String?) async -> CheinLoad<L04RecapPeriod<L04RecapWeek>> {
        await bridge.period({ try await $0.week(week) }, map: PassportRecapMapping.week)
    }

    func l04RecapChoosePhotos(week: String, photoIDs: [Int64]) async -> L04SeasonWrite<L04RecapWeek> {
        await bridge.write({ try await $0.choosePhotos(week: week, roamStampIDs: photoIDs) }, map: PassportRecapMapping.week)
    }

    func l04RecapCrew(_ group: L04RecapGroup, week: String?) async -> CheinLoad<L04RecapCrew> {
        let type: RecapGroupType
        let id: Int64
        switch group {
        case let .club(value): type = .club; id = value
        case let .team(value): type = .team; id = value
        }
        return await bridge.read({ try await $0.crew(groupType: type, groupID: id, week: week) }) { PassportRecapMapping.crew($0, group: group) }
    }

    func l04RecapConsent() async -> CheinLoad<L04RecapConsent> {
        await bridge.read({ try await $0.footprintConsent() }, map: PassportRecapMapping.consent)
    }

    func l04RecapSetConsent(share: Bool) async -> L04SeasonWrite<L04RecapConsent> {
        await bridge.write({ try await $0.setFootprintConsent(share: share) }, map: PassportRecapMapping.consent)
    }

    func l04RecapDeleteLocationHistory() async -> L04SeasonWrite<L04RecapPurge> {
        await bridge.write({ try await $0.deleteLocationHistory() }) {
            L04RecapPurge(purgedSnapshots: $0.purgedSnapshots, purgedAt: PassportRecapInstant.date($0.purgedAt))
        }
    }

    func l04RecapYear(_ year: Int?) async -> CheinLoad<L04RecapPeriod<L04RecapYear>> {
        await bridge.period({ try await $0.year(year) }, map: PassportRecapMapping.year)
    }
}

// MARK: - Core → CheinUI

enum PassportRecapMapping {
    private static func date(_ text: String?) -> Date? { PassportRecapInstant.date(text) }

    static func coordSystem(_ value: L04SeasonCoordSystem) -> PassportCoordSystem {
        switch value {
        case .wgs84: return .wgs84
        case .gcj02: return .gcj02
        case .bd09: return .bd09
        }
    }

    static func tier(_ value: PassportRewardTier?) -> L04SeasonTier? {
        switch value {
        case .white?: return .white
        case .gold?: return .gold
        default: return nil
        }
    }

    static func status(_ value: PassportClaimStatus) -> L04SeasonClaimStatus {
        switch value {
        case .held: return .held
        case .pickedUp: return .pickedUp
        case .expired: return .expired
        case .forfeited: return .forfeited
        case .unknown: return .unknown
        }
    }

    static func set(_ s: PassportSetSummary) -> L04SeasonSet {
        let phase: L04SeasonPhase
        switch s.phase {
        case .upcoming?: phase = .upcoming
        case .live?: phase = .live
        case .ended?: phase = .ended
        default: phase = .unknown
        }
        let total = s.total ?? 0
        let got = s.got ?? 0
        return L04SeasonSet(id: s.setId, code: s.setCode, name: s.name, nameEn: s.nameEn, regionCode: s.regionCode, cityCode: s.cityCode,
                            timeZone: s.timeZone, limited: s.kind == .limited, phase: phase, startsAt: date(s.startsAt),
                            endsAt: date(s.endsAt), glyph: s.glyph, tone: s.tone, coverURL: s.coverUrl, total: total, got: got,
                            hasHidden: s.hasHidden ?? false, hiddenFound: s.hiddenFound ?? false,
                            completed: s.completed ?? (total > 0 && got >= total))
    }

    static func progress(_ p: PassportProgress) -> L04SeasonProgress {
        L04SeasonProgress(got: p.got, total: p.total, completed: p.completed, hiddenFound: p.hiddenFound, tier: tier(p.tier))
    }

    static func station(_ s: PassportStation) -> L04SeasonStation {
        let coord: L04SeasonCoordSystem
        switch s.coordSystem {
        case .gcj02?: coord = .gcj02
        case .bd09?: coord = .bd09
        default: coord = .wgs84
        }
        let merchant = s.merchant.map {
            L04SeasonMerchant(id: $0.merchantId, name: $0.name, tone1: $0.tone1, tone2: $0.tone2, unlocked: $0.unlocked,
                              colourEarnedAt: date($0.colourEarnedAt))
        }
        return L04SeasonStation(id: s.stationId, code: s.code, name: s.name, nameEn: s.nameEn, placeName: s.placeName, glyph: s.glyph,
                                sortNo: s.sortNo ?? 0, lat: s.lat, lng: s.lng, coordSystem: coord, radiusM: s.radiusM ?? 50,
                                got: s.got, earnedAt: date(s.earnedAt), collectors: s.collectors, merchant: merchant)
    }

    /// A reward with an unknown tier is dropped rather than shown under the wrong card.
    static func reward(_ r: PassportReward) -> L04SeasonReward? {
        guard let tier = tier(r.tier) else { return nil }
        return L04SeasonReward(id: r.rewardId, tier: tier, itemKind: r.itemKind, name: r.name, nameEn: r.nameEn, stock: r.stock,
                               left: r.left, soldOut: r.soldOut ?? (r.left == 0), eligible: r.eligible ?? false,
                               holdDays: r.holdDays, claimEndsAt: date(r.claimEndsAt))
    }

    static func shop(_ s: PassportShop) -> L04SeasonShop {
        L04SeasonShop(id: s.merchantId, name: s.name, address: s.address, businessTime: s.businessTime)
    }

    static func claim(_ c: PassportClaim) -> L04SeasonClaim {
        L04SeasonClaim(id: c.claimId, setID: c.setId, tier: tier(c.tier), itemKind: c.itemKind, number: c.claimNo, stock: c.stock,
                       status: status(c.status), pickupCode: c.pickupCode, holdUntil: date(c.holdUntil), pickedUpAt: date(c.pickedUpAt),
                       shop: c.pickupMerchant.map(shop), gifted: c.gifted, mine: c.mine)
    }

    static func detail(_ d: PassportSetDetail) -> L04SeasonSetDetail {
        let hidden = d.hidden.map {
            L04SeasonHidden(stationID: $0.stationId, found: $0.found, glyph: $0.glyph, name: $0.name, hint: $0.hint,
                            collectors: $0.collectors, activeNow: $0.activeNow ?? false, earnedAt: date($0.earnedAt))
        }
        return L04SeasonSetDetail(set: set(d.set), progress: progress(d.progress), stations: d.stations.map(station),
                                  hidden: hidden, rewards: d.rewards.compactMap(reward), claim: d.myClaim.map(claim))
    }

    static func earn(_ e: PassportEarnResult) -> L04SeasonEarn {
        L04SeasonEarn(already: e.already, stampID: e.stamp.stampId, stationID: e.stamp.stationId, earnedAt: date(e.stamp.earnedAt),
                      distanceM: e.stamp.distanceM, progress: progress(e.progress), newlyCompleted: e.newlyCompleted,
                      newlyGold: e.newlyGold)
    }

    static func pickup(_ p: PassportPickupView) -> L04SeasonPickup {
        L04SeasonPickup(number: p.claimNo, stock: p.stock, tier: tier(p.tier), itemKind: p.itemKind, setName: p.setName,
                        status: status(p.status), holdUntil: date(p.holdUntil), thisShop: p.thisShop ?? false,
                        pickedUpAt: date(p.pickedUpAt))
    }

    static func persona(_ p: RecapPersona?) -> L04RecapPersona? {
        guard let p else { return nil }
        return L04RecapPersona(code: p.code.rawValue, name: PassportRecapLiveBridge.cheinCopy(PassportRecapCopy.persona(p.code)),
                               evidence: p.evidence ?? [:])
    }

    static func share(_ s: RecapShare?) -> L04RecapShare? {
        guard let s else { return nil }
        return L04RecapShare(title: s.title, subtitle: s.subtitle, ratios: s.ratios ?? ["916", "34"],
                             trimStartEndMeters: s.trimStartEndMeters ?? 150)
    }

    static func stops(_ trace: RecapTrace?) -> [L04RecapStop]? {
        guard let trace else { return nil }
        return (trace.stations ?? []).map { L04RecapStop(nodeID: $0.nodeId, name: $0.name, arrivedAt: date($0.arrivedAt)) }
    }

    static func game(_ g: RecapGame) -> L04RecapGame {
        L04RecapGame(id: g.routeSessionId, topicID: g.topicId, title: g.topicTitle, startedAt: date(g.startedAt),
                     finishedAt: date(g.finishedAt), durationSec: g.durationSec, stations: g.stations?.count,
                     roamStamps: g.stamps?.roamStamps, passportStamps: g.stamps?.passportStamps,
                     photoIDs: (g.photos ?? []).map(\.id), distanceM: g.distanceM, persona: persona(g.persona),
                     share: share(g.share), stops: stops(g.trace), timeZone: g.timeZone)
    }

    static func week(_ w: RecapWeek) -> L04RecapWeek {
        L04RecapWeek(week: w.week, games: w.games ?? 0, stations: w.stations ?? 0, roamPois: w.roamPois ?? 0, stamps: w.stamps ?? 0,
                     fogTiles: w.fogTiles ?? 0, distanceM: w.distanceM ?? 0, activeDays: w.activeDays ?? Array(repeating: false, count: 7),
                     photoIDs: (w.photos ?? []).map(\.id), chosenPhotoIDs: w.photoChoice ?? [], persona: persona(w.persona),
                     share: share(w.share), stops: stops(w.trace), places: w.trace.map { ($0.places ?? []).compactMap(\.name) })
    }

    static func year(_ y: RecapYear) -> L04RecapYear {
        L04RecapYear(year: y.year, few: y.few ?? false, games: y.games ?? 0, stations: y.stations ?? 0, roamPois: y.roamPois ?? 0,
                     stamps: y.stamps ?? 0, fogTiles: y.fogTiles ?? 0, distanceM: y.distanceM ?? 0, clubs: y.clubs ?? 0,
                     activeDays: y.activeDays ?? 0, topMonth: y.topMonth, firstGameAt: date(y.firsts?.firstGameAt),
                     firstGameTitle: y.firsts?.firstGameTitle, firstStampAt: date(y.firsts?.firstStampAt),
                     persona: persona(y.persona), share: share(y.share))
    }

    static func crew(_ c: RecapCrew, group: L04RecapGroup) -> L04RecapCrew {
        let members = c.members.map {
            L04RecapCrewMember(id: $0.memberId, nickname: $0.nickname, avatar: $0.avatar, stations: $0.stations ?? 0,
                               stamps: $0.stamps ?? 0, activeDays: $0.activeDays ?? Array(repeating: false, count: 7),
                               places: $0.places ?? [], photoIDs: ($0.photos ?? []).map(\.id))
        }
        return L04RecapCrew(group: group, name: c.group.name, memberCount: c.group.memberCount ?? members.count, week: c.week,
                            viewerSharing: c.viewerSharing, sharingCount: c.sharingCount ?? members.count,
                            stations: c.totals?.stations ?? 0, stamps: c.totals?.stamps ?? 0, distanceM: c.totals?.distanceM ?? 0,
                            activeDays: c.totals?.activeDays ?? Array(repeating: false, count: 7), members: members)
    }

    static func consent(_ c: RecapFootprintConsent) -> L04RecapConsent {
        L04RecapConsent(sharing: c.sharing, updatedAt: date(c.updatedAt))
    }
}

@MainActor enum PassportRecapLiveRegistration {
    static func register(_ session: AppSession) {
        let bridge = PassportRecapLiveBridge(session: session)
        CheinData.register(L04SeasonPassportData.self, L04SeasonPassportLive(bridge: bridge) as L04SeasonPassportData)
        CheinData.register(L04SeasonShopDeskData.self, L04SeasonShopDeskLive(bridge: bridge) as L04SeasonShopDeskData)
        CheinData.register(L04RecapStoriesData.self, L04RecapStoriesLive(bridge: bridge) as L04RecapStoriesData)
    }
}
