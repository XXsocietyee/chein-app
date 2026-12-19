import Foundation
import CheinDesign
import CheinRoute

// Prototype sample data (`proto/pages/bets-passport/passport.js`, `recaps.js`) for previews, CheinHost and tests.
// Samples report the features as enabled so previews can show every state; the live providers follow the server flags.

private func sampleDate(_ text: String) -> Date? {
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withInternetDateTime]
    return formatter.date(from: text)
}

@MainActor public final class L04SeasonPassportSample: L04SeasonPassportData {
    public init() {}

    public var l04SeasonSignedIn: Bool { true }

    public func l04SeasonsEnabled() async -> Bool { true }

    public static let winter = L04SeasonSet(
        id: 11, code: "sh-winter-old-2026", name: "冬季·老城", nameEn: "Old Town · Winter", regionCode: "CN", cityCode: "310100",
        timeZone: "Asia/Shanghai", limited: true, phase: .live, startsAt: sampleDate("2026-11-30T16:00:00Z"),
        endsAt: sampleDate("2027-02-28T16:00:00Z"), glyph: "园", tone: "#C8102E", coverURL: nil,
        total: 12, got: 9, hasHidden: true, hiddenFound: false, completed: false)

    public static let autumn = L04SeasonSet(
        id: 9, code: "sh-autumn-plane-2026", name: "秋季·梧桐", nameEn: "Plane Trees · Autumn", regionCode: "CN", cityCode: "310100",
        timeZone: "Asia/Shanghai", limited: true, phase: .ended, startsAt: sampleDate("2026-08-31T16:00:00Z"),
        endsAt: sampleDate("2026-11-29T16:00:00Z"), glyph: "梧", tone: "#8E8E93", coverURL: nil,
        total: 10, got: 7, hasHidden: false, hiddenFound: false, completed: false)

    public static let progress = L04SeasonProgress(got: 9, total: 12, completed: false, hiddenFound: false, tier: nil)

    public static let stations: [L04SeasonStation] = [
        L04SeasonStation(id: 101, code: "yuyuan", name: "豫园", nameEn: "Yu Garden", placeName: "豫园站", glyph: "园", sortNo: 1,
                         lat: 31.2272, lng: 121.4921, coordSystem: .wgs84, radiusM: 50, got: true,
                         earnedAt: sampleDate("2026-12-10T07:42:00Z"), collectors: 2318,
                         merchant: L04SeasonMerchant(id: 7, name: "绿波廊", tone1: "#1F6E5A", tone2: "#C9A227", unlocked: true,
                                                     colourEarnedAt: sampleDate("2026-12-14T06:00:00Z"))),
        L04SeasonStation(id: 102, code: "luxiang", name: "露香园", nameEn: "Luxiang Garden", placeName: "露香园站", glyph: "露", sortNo: 2,
                         lat: 31.2241, lng: 121.4862, coordSystem: .wgs84, radiusM: 50, got: false, earnedAt: nil,
                         collectors: 1204, merchant: nil),
        L04SeasonStation(id: 103, code: "chenghuang", name: "城隍庙", nameEn: "City God Temple", placeName: "城隍庙站", glyph: "庙",
                         sortNo: 3, lat: 31.2259, lng: 121.4897, coordSystem: .wgs84, radiusM: 50, got: true,
                         earnedAt: sampleDate("2026-12-12T03:10:00Z"), collectors: 1987,
                         merchant: L04SeasonMerchant(id: 8, name: "南翔馒头店", tone1: "#9C2A1F", tone2: "#E3B341", unlocked: false,
                                                     colourEarnedAt: nil))
    ]

    public static let hidden = L04SeasonHidden(stationID: 113, found: false, glyph: "?", name: nil, hint: "下雪的夜里，去九曲桥走一走",
                                               collectors: 37, activeNow: false, earnedAt: nil)

    public static let rewards: [L04SeasonReward] = [
        L04SeasonReward(id: 21, tier: .white, itemKind: "PIN", name: "珐琅徽章 · 白卡", nameEn: "Enamel pin · White", stock: 500,
                        left: 123, soldOut: false, eligible: false, holdDays: 14, claimEndsAt: nil),
        L04SeasonReward(id: 22, tier: .gold, itemKind: "PIN", name: "珐琅徽章 · 金卡", nameEn: "Enamel pin · Gold", stock: 100,
                        left: 63, soldOut: false, eligible: false, holdDays: 14, claimEndsAt: nil)
    ]

    public static let shops: [L04SeasonShop] = [
        L04SeasonShop(id: 7, name: "城隍庙文创店", address: "方浜中路 249 号", businessTime: "10:00 – 21:00"),
        L04SeasonShop(id: 9, name: "豫园商城服务台", address: "福佑路 168 号", businessTime: "09:00 – 21:30")
    ]

    public static let claim = L04SeasonClaim(
        id: 501, setID: 11, tier: .gold, itemKind: "PIN", number: 378, stock: 500, status: .held, pickupCode: "739201",
        holdUntil: sampleDate("2027-01-01T08:20:00Z"), pickedUpAt: nil, shop: shops[0], gifted: false, mine: true)

    public func l04SeasonSets(cityCode: String?) async -> CheinLoad<[L04SeasonSet]> {
        .loaded([Self.winter, Self.autumn])
    }

    public func l04SeasonSet(id: Int64) async -> CheinLoad<L04SeasonSetDetail> {
        .loaded(L04SeasonSetDetail(set: id == Self.autumn.id ? Self.autumn : Self.winter, progress: Self.progress,
                                   stations: Self.stations, hidden: Self.hidden, rewards: Self.rewards, claim: nil))
    }

    public func l04SeasonEarn(_ input: L04SeasonEarnInput) async -> L04SeasonWrite<L04SeasonEarn> {
        .done(L04SeasonEarn(already: false, stampID: 9001, stationID: input.stationID, earnedAt: Date(), distanceM: 12,
                            progress: L04SeasonProgress(got: 10, total: 12, completed: false, hiddenFound: false, tier: nil),
                            newlyCompleted: false, newlyGold: false))
    }

    public func l04SeasonMerchantCode(stationID: Int64) async -> L04SeasonWrite<L04SeasonMerchantCode> {
        .done(L04SeasonMerchantCode(code: "CYP1-35-9-1BQ4L8-K3J9QW7M2P", expiresAt: Date().addingTimeInterval(600), merchantName: "绿波廊"))
    }

    public func l04SeasonRewards(setID: Int64) async -> CheinLoad<L04SeasonRewards> {
        .loaded(L04SeasonRewards(progress: Self.progress, rewards: Self.rewards, shops: Self.shops, claim: nil))
    }

    public func l04SeasonClaim(setID: Int64, tier: L04SeasonTier, shopID: Int64) async -> L04SeasonWrite<L04SeasonClaim> {
        var claim = Self.claim
        claim.tier = tier
        claim.shop = Self.shops.first { $0.id == shopID } ?? Self.shops[0]
        return .done(claim)
    }

    public func l04SeasonMyClaims() async -> CheinLoad<[L04SeasonClaim]> { .loaded([Self.claim]) }

    public func l04SeasonChangeShop(claimID: Int64, shopID: Int64) async -> L04SeasonWrite<L04SeasonClaim> {
        var claim = Self.claim
        claim.shop = Self.shops.first { $0.id == shopID } ?? Self.shops[0]
        return .done(claim)
    }

    public func l04SeasonForfeit(claimID: Int64) async -> L04SeasonWrite<L04SeasonClaim> {
        var claim = Self.claim
        claim.status = .forfeited
        claim.pickupCode = nil
        return .done(claim)
    }

    public func l04SeasonGift(claimID: Int64, toMemberID: Int64) async -> L04SeasonWrite<L04SeasonClaim> {
        var claim = Self.claim
        claim.gifted = true
        claim.pickupCode = nil
        return .done(claim)
    }
}

@MainActor public final class L04SeasonShopDeskSample: L04SeasonShopDeskData {
    public init() {}

    public func l04SeasonsEnabled() async -> Bool { true }

    public func l04SeasonColourUnlock(code: String) async -> L04SeasonWrite<L04SeasonColourUnlock> {
        .done(L04SeasonColourUnlock(already: false, stationName: "豫园", setName: "冬季·老城", colourEarnedAt: Date()))
    }

    public func l04SeasonPickupLookup(code: String) async -> L04SeasonWrite<L04SeasonPickup> {
        .done(Self.pickup(pickedUpAt: nil))
    }

    public func l04SeasonPickupRedeem(code: String) async -> L04SeasonWrite<L04SeasonPickup> {
        var pickup = Self.pickup(pickedUpAt: Date())
        pickup.status = .pickedUp
        return .done(pickup)
    }

    private static func pickup(pickedUpAt: Date?) -> L04SeasonPickup {
        L04SeasonPickup(number: 378, stock: 500, tier: .gold, itemKind: "PIN", setName: "冬季·老城", status: .held,
                        holdUntil: sampleDate("2027-01-01T08:20:00Z"), thisShop: true, pickedUpAt: pickedUpAt)
    }
}

@MainActor public final class L04RecapStoriesSample: L04RecapStoriesData {
    public init() {}

    public var l04RecapSignedIn: Bool { true }

    public func l04RecapsEnabled() async -> Bool { true }

    private static let share = L04RecapShare(title: "外滩夜行计划", subtitle: "城瘾 · 本局回顾", ratios: ["916", "34"], trimStartEndMeters: 150)
    private static let nightWalker = L04RecapPersona(code: "NIGHT_WALKER", name: CheinCopy(zh: "夜行收藏家", en: "Night Collector"),
                                                     evidence: ["nightShare": 0.62])

    public static let game = L04RecapGame(
        id: 7001, topicID: 52, title: "外滩夜行计划", startedAt: sampleDate("2026-12-18T10:02:11Z"),
        finishedAt: sampleDate("2026-12-18T11:16:40Z"), durationSec: 4469, stations: 6, roamStamps: 2, passportStamps: 1,
        photoIDs: [3301], distanceM: 3200, persona: nightWalker, share: share,
        stops: [L04RecapStop(nodeID: 901, name: "外白渡桥", arrivedAt: sampleDate("2026-12-18T10:05:00Z")),
                L04RecapStop(nodeID: 902, name: "四行仓库", arrivedAt: sampleDate("2026-12-18T10:31:00Z")),
                L04RecapStop(nodeID: 903, name: "乍浦路桥", arrivedAt: sampleDate("2026-12-18T10:58:00Z"))],
        timeZone: "Asia/Shanghai")

    public static let week = L04RecapWeek(
        week: "2026-W51", games: 2, stations: 9, roamPois: 3, stamps: 4, fogTiles: 41, distanceM: 8120,
        activeDays: [true, false, false, true, false, true, true], photoIDs: [3301, 3302], chosenPhotoIDs: [3301],
        persona: L04RecapPersona(code: "STATION_HOPPER", name: CheinCopy(zh: "跳站达人", en: "Station Hopper"), evidence: ["stations": 9]),
        share: L04RecapShare(title: "本周城市日记", subtitle: "城瘾 · 2026-W51", ratios: ["916", "34"], trimStartEndMeters: 150),
        stops: [L04RecapStop(nodeID: 901, name: "外白渡桥", arrivedAt: nil)], places: ["外滩源"])

    public static let year = L04RecapYear(
        year: 2026, few: false, games: 31, stations: 142, roamPois: 40, stamps: 64, fogTiles: 1204, distanceM: 286_400, clubs: 3,
        activeDays: 88, topMonth: 10, firstGameAt: sampleDate("2026-03-02T06:11:00Z"), firstGameTitle: "老城厢",
        firstStampAt: sampleDate("2026-03-09T09:00:00Z"), persona: nightWalker,
        share: L04RecapShare(title: "2026 城市年报", subtitle: "城瘾 · 年度报告", ratios: ["916", "34"], trimStartEndMeters: 150))

    public static let crew = L04RecapCrew(
        group: .club(id: 12), name: "外滩夜行俱乐部", memberCount: 23, week: "2026-W51", viewerSharing: true, sharingCount: 5,
        stations: 31, stamps: 12, distanceM: 40_210, activeDays: [true, true, false, true, false, true, true],
        members: [
            L04RecapCrewMember(id: 9, nickname: "林夕", avatar: nil, stations: 9, stamps: 4,
                               activeDays: [true, false, false, true, false, true, true], places: ["外白渡桥", "外滩源"], photoIDs: [3301]),
            L04RecapCrewMember(id: 10, nickname: "阿哲", avatar: nil, stations: 6, stamps: 3,
                               activeDays: [false, true, false, true, false, false, true], places: ["四行仓库"], photoIDs: [])
        ])

    public func l04RecapGame(routeSessionID: Int64) async -> CheinLoad<L04RecapGame> { .loaded(Self.game) }

    public func l04RecapGames(limit: Int) async -> CheinLoad<[L04RecapGame]> { .loaded([Self.game]) }

    public func l04RecapWeek(_ week: String?) async -> CheinLoad<L04RecapPeriod<L04RecapWeek>> { .loaded(.ready(Self.week)) }

    public func l04RecapChoosePhotos(week: String, photoIDs: [Int64]) async -> L04SeasonWrite<L04RecapWeek> {
        var value = Self.week
        value.chosenPhotoIDs = photoIDs
        return .done(value)
    }

    public func l04RecapCrew(_ group: L04RecapGroup, week: String?) async -> CheinLoad<L04RecapCrew> {
        var value = Self.crew
        value.group = group
        return .loaded(value)
    }

    public func l04RecapConsent() async -> CheinLoad<L04RecapConsent> { .loaded(L04RecapConsent(sharing: false, updatedAt: nil)) }

    public func l04RecapSetConsent(share: Bool) async -> L04SeasonWrite<L04RecapConsent> {
        .done(L04RecapConsent(sharing: share, updatedAt: Date()))
    }

    public func l04RecapDeleteLocationHistory() async -> L04SeasonWrite<L04RecapPurge> {
        .done(L04RecapPurge(purgedSnapshots: 12, purgedAt: Date()))
    }

    public func l04RecapYear(_ year: Int?) async -> CheinLoad<L04RecapPeriod<L04RecapYear>> { .loaded(.ready(Self.year)) }
}
