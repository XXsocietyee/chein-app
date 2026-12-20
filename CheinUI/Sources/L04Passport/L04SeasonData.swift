import Foundation
import CheinDesign
import CheinRoute

// Data for the 季节印章 (passport 2.0) and 回顾故事 (recap stories) prototype pages
// (`proto/pages/bets-passport/passport.js`, `recaps.js`). The pages themselves wait for owner HTML review;
// this is the data seam only. The app registers `L04SeasonPassportLive` / `L04RecapStoriesLive`
// (App/CheinDataPassportLive.swift). Both features sit behind server flags that default to off:
// a page must check `…Enabled()` and keep its entry hidden while it is false.

/// Resolves the live provider, or the prototype sample data when nothing is registered (previews, CheinHost, tests).
@MainActor public enum L04SeasonSource {
    public static var passport: L04SeasonPassportData {
        CheinData.resolve(L04SeasonPassportData.self) ?? L04SeasonPassportSample()
    }

    public static var shopDesk: L04SeasonShopDeskData {
        CheinData.resolve(L04SeasonShopDeskData.self) ?? L04SeasonShopDeskSample()
    }

    public static var recaps: L04RecapStoriesData {
        CheinData.resolve(L04RecapStoriesData.self) ?? L04RecapStoriesSample()
    }
}

// MARK: - Protocols

@MainActor public protocol L04SeasonPassportData: AnyObject {
    var l04SeasonSignedIn: Bool { get }
    /// Server flag `passportSets`. False hides every 季节印章 entry.
    func l04SeasonsEnabled() async -> Bool

    /// passport-sets: LIVE sets plus ended sets this member has stamps in, in server order.
    func l04SeasonSets(cityCode: String?) async -> CheinLoad<[L04SeasonSet]>
    /// stamp-set
    func l04SeasonSet(id: Int64) async -> CheinLoad<L04SeasonSetDetail>
    /// stamp-earn: one location fix for this press plus the scanned plate code. A retry after `.pending`
    /// replays the same request, so it can never stamp twice.
    func l04SeasonEarn(_ input: L04SeasonEarnInput) async -> L04SeasonWrite<L04SeasonEarn>
    /// sheet-base 到店核销: a 10-minute signed code the shop scans after any purchase.
    func l04SeasonMerchantCode(stationID: Int64) async -> L04SeasonWrite<L04SeasonMerchantCode>

    /// set-reward
    func l04SeasonRewards(setID: Int64) async -> CheinLoad<L04SeasonRewards>
    /// 领取 #378 / 500: one per member per set; a repeat returns the same claim.
    func l04SeasonClaim(setID: Int64, tier: L04SeasonTier, shopID: Int64) async -> L04SeasonWrite<L04SeasonClaim>
    /// Claims this member currently holds, including gifts received.
    func l04SeasonMyClaims() async -> CheinLoad<[L04SeasonClaim]>
    /// 换一家店领取 (pickup code unchanged)
    func l04SeasonChangeShop(claimID: Int64, shopID: Int64) async -> L04SeasonWrite<L04SeasonClaim>
    /// 放弃领取: the number goes back to others and this set can't be claimed again.
    func l04SeasonForfeit(claimID: Int64) async -> L04SeasonWrite<L04SeasonClaim>
    /// 转赠给好友: mutual followers only, once.
    func l04SeasonGift(claimID: Int64, toMemberID: Int64) async -> L04SeasonWrite<L04SeasonClaim>
}

/// Shop side (`merchant:verify`). Never shows the player's identity.
@MainActor public protocol L04SeasonShopDeskData: AnyObject {
    func l04SeasonsEnabled() async -> Bool
    func l04SeasonColourUnlock(code: String) async -> L04SeasonWrite<L04SeasonColourUnlock>
    func l04SeasonPickupLookup(code: String) async -> L04SeasonWrite<L04SeasonPickup>
    func l04SeasonPickupRedeem(code: String) async -> L04SeasonWrite<L04SeasonPickup>
}

@MainActor public protocol L04RecapStoriesData: AnyObject {
    var l04RecapSignedIn: Bool { get }
    /// Server flag `recapStories`. False hides every 回顾故事 entry.
    func l04RecapsEnabled() async -> Bool

    /// game-recap for one finished session (computed on first read).
    func l04RecapGame(routeSessionID: Int64) async -> CheinLoad<L04RecapGame>
    /// Latest game recaps, newest first.
    func l04RecapGames(limit: Int) async -> CheinLoad<[L04RecapGame]>
    /// nil reads the last finished ISO week.
    func l04RecapWeek(_ week: String?) async -> CheinLoad<L04RecapPeriod<L04RecapWeek>>
    /// Up to 9 of this member's approved photos from that week, for the crew diary.
    func l04RecapChoosePhotos(week: String, photoIDs: [Int64]) async -> L04SeasonWrite<L04RecapWeek>
    /// crew-diary
    func l04RecapCrew(_ group: L04RecapGroup, week: String?) async -> CheinLoad<L04RecapCrew>
    /// bp-consent: footprint sharing (opt-in, default off).
    func l04RecapConsent() async -> CheinLoad<L04RecapConsent>
    func l04RecapSetConsent(share: Bool) async -> L04SeasonWrite<L04RecapConsent>
    /// 删除我的位置记录: clears recap footprints and revokes sharing. Stamps and counts stay.
    func l04RecapDeleteLocationHistory() async -> L04SeasonWrite<L04RecapPurge>
    /// year-review; `.notReady` before 28 December local time.
    func l04RecapYear(_ year: Int?) async -> CheinLoad<L04RecapPeriod<L04RecapYear>>
}

// MARK: - Outcomes

/// A rejection the page shows in place. `code` is the server's stable errorCode; `copy` is the zh/en text.
public struct L04SeasonIssue: Sendable, Equatable {
    public var code: String
    public var copy: CheinCopy
    /// TOO_FAR / ACCURACY_LOW: judged distance and the station radius.
    public var distanceM: Int?
    public var radiusM: Int?
    /// ALREADY_UNLOCKED
    public var colourEarnedAt: Date?

    public init(code: String, copy: CheinCopy, distanceM: Int? = nil, radiusM: Int? = nil, colourEarnedAt: Date? = nil) {
        self.code = code
        self.copy = copy
        self.distanceM = distanceM
        self.radiusM = radiusM
        self.colourEarnedAt = colourEarnedAt
    }
}

public enum L04SeasonWrite<Value: Sendable>: Sendable {
    case done(Value)
    /// Sent, outcome unknown: offer 重试 (the retry replays the same request).
    case pending
    case signedOut
    /// The server flag is off or this deployment doesn't admit the route.
    case off
    case rejected(L04SeasonIssue)
}

extension L04SeasonWrite: Equatable where Value: Equatable {}

public enum L04RecapPeriod<Value: Sendable>: Sendable {
    case ready(Value)
    /// The week has not finished, or the year report opens on `readyAt` (prototype state `not-ready`).
    case notReady(readyAt: Date?)
}

extension L04RecapPeriod: Equatable where Value: Equatable {}

// MARK: - Passport values

public enum L04SeasonPhase: Sendable, Equatable { case upcoming, live, ended, unknown }
public enum L04SeasonTier: String, Sendable, Equatable { case white = "WHITE", gold = "GOLD" }
public enum L04SeasonClaimStatus: Sendable, Equatable { case held, pickedUp, expired, forfeited, unknown }
public enum L04SeasonCoordSystem: String, Sendable, Equatable { case wgs84 = "WGS84", gcj02 = "GCJ02", bd09 = "BD09" }

public struct L04SeasonSet: Sendable, Equatable, Identifiable {
    public var id: Int64
    public var code: String?
    public var name: String
    public var nameEn: String?
    public var regionCode: String?
    public var cityCode: String?
    /// IANA zone for display.
    public var timeZone: String?
    /// 限时 (LIMITED) versus 常驻 (ALWAYS).
    public var limited: Bool
    public var phase: L04SeasonPhase
    public var startsAt: Date?
    public var endsAt: Date?
    public var glyph: String?
    /// "#C8102E"
    public var tone: String?
    public var coverURL: String?
    /// Non-hidden stations.
    public var total: Int
    public var got: Int
    public var hasHidden: Bool
    public var hiddenFound: Bool
    public var completed: Bool

    public init(id: Int64, code: String?, name: String, nameEn: String?, regionCode: String?, cityCode: String?, timeZone: String?,
                limited: Bool, phase: L04SeasonPhase, startsAt: Date?, endsAt: Date?, glyph: String?, tone: String?,
                coverURL: String?, total: Int, got: Int, hasHidden: Bool, hiddenFound: Bool, completed: Bool) {
        self.id = id
        self.code = code
        self.name = name
        self.nameEn = nameEn
        self.regionCode = regionCode
        self.cityCode = cityCode
        self.timeZone = timeZone
        self.limited = limited
        self.phase = phase
        self.startsAt = startsAt
        self.endsAt = endsAt
        self.glyph = glyph
        self.tone = tone
        self.coverURL = coverURL
        self.total = total
        self.got = got
        self.hasHidden = hasHidden
        self.hiddenFound = hiddenFound
        self.completed = completed
    }
}

public struct L04SeasonProgress: Sendable, Equatable {
    public var got: Int
    public var total: Int
    public var completed: Bool
    public var hiddenFound: Bool
    /// nil until complete: WHITE without the hidden stamp, GOLD with it.
    public var tier: L04SeasonTier?

    public init(got: Int, total: Int, completed: Bool, hiddenFound: Bool, tier: L04SeasonTier?) {
        self.got = got
        self.total = total
        self.completed = completed
        self.hiddenFound = hiddenFound
        self.tier = tier
    }
}

/// The colour version. It never counts toward completion or the reward tier.
public struct L04SeasonMerchant: Sendable, Equatable {
    public var id: Int64
    public var name: String?
    public var tone1: String?
    public var tone2: String?
    public var unlocked: Bool
    public var colourEarnedAt: Date?

    public init(id: Int64, name: String?, tone1: String?, tone2: String?, unlocked: Bool, colourEarnedAt: Date?) {
        self.id = id
        self.name = name
        self.tone1 = tone1
        self.tone2 = tone2
        self.unlocked = unlocked
        self.colourEarnedAt = colourEarnedAt
    }
}

public struct L04SeasonStation: Sendable, Equatable, Identifiable {
    public var id: Int64
    public var code: String?
    public var name: String
    public var nameEn: String?
    /// "豫园站"
    public var placeName: String?
    public var glyph: String?
    public var sortNo: Int
    public var lat: Double?
    public var lng: Double?
    public var coordSystem: L04SeasonCoordSystem
    public var radiusM: Int
    public var got: Bool
    public var earnedAt: Date?
    /// Members with the base stamp (全城 N 人).
    public var collectors: Int?
    public var merchant: L04SeasonMerchant?

    public init(id: Int64, code: String?, name: String, nameEn: String?, placeName: String?, glyph: String?, sortNo: Int,
                lat: Double?, lng: Double?, coordSystem: L04SeasonCoordSystem, radiusM: Int, got: Bool, earnedAt: Date?,
                collectors: Int?, merchant: L04SeasonMerchant?) {
        self.id = id
        self.code = code
        self.name = name
        self.nameEn = nameEn
        self.placeName = placeName
        self.glyph = glyph
        self.sortNo = sortNo
        self.lat = lat
        self.lng = lng
        self.coordSystem = coordSystem
        self.radiusM = radiusM
        self.got = got
        self.earnedAt = earnedAt
        self.collectors = collectors
        self.merchant = merchant
    }
}

/// Masked (`name` nil, `glyph` "?") until this member finds it.
public struct L04SeasonHidden: Sendable, Equatable {
    public var stationID: Int64
    public var found: Bool
    public var glyph: String?
    public var name: String?
    public var hint: String?
    public var collectors: Int?
    /// The reveal rule matches right now.
    public var activeNow: Bool
    public var earnedAt: Date?

    public init(stationID: Int64, found: Bool, glyph: String?, name: String?, hint: String?, collectors: Int?,
                activeNow: Bool, earnedAt: Date?) {
        self.stationID = stationID
        self.found = found
        self.glyph = glyph
        self.name = name
        self.hint = hint
        self.collectors = collectors
        self.activeNow = activeNow
        self.earnedAt = earnedAt
    }
}

public struct L04SeasonReward: Sendable, Equatable {
    public var id: Int64?
    public var tier: L04SeasonTier
    /// "PIN" (珐琅徽章), "POSTCARD" (明信片)…
    public var itemKind: String?
    public var name: String?
    public var nameEn: String?
    public var stock: Int?
    public var left: Int?
    public var soldOut: Bool
    public var eligible: Bool
    public var holdDays: Int?
    public var claimEndsAt: Date?

    public init(id: Int64?, tier: L04SeasonTier, itemKind: String?, name: String?, nameEn: String?, stock: Int?, left: Int?,
                soldOut: Bool, eligible: Bool, holdDays: Int?, claimEndsAt: Date?) {
        self.id = id
        self.tier = tier
        self.itemKind = itemKind
        self.name = name
        self.nameEn = nameEn
        self.stock = stock
        self.left = left
        self.soldOut = soldOut
        self.eligible = eligible
        self.holdDays = holdDays
        self.claimEndsAt = claimEndsAt
    }
}

public struct L04SeasonShop: Sendable, Equatable, Identifiable {
    public var id: Int64
    public var name: String?
    public var address: String?
    public var businessTime: String?

    public init(id: Int64, name: String?, address: String?, businessTime: String?) {
        self.id = id
        self.name = name
        self.address = address
        self.businessTime = businessTime
    }
}

public struct L04SeasonClaim: Sendable, Equatable, Identifiable {
    public var id: Int64
    public var setID: Int64
    public var tier: L04SeasonTier?
    public var itemKind: String?
    /// #378
    public var number: Int
    /// / 500
    public var stock: Int?
    public var status: L04SeasonClaimStatus
    /// 6 digits; only for the holder while held.
    public var pickupCode: String?
    public var holdUntil: Date?
    public var pickedUpAt: Date?
    public var shop: L04SeasonShop?
    public var gifted: Bool
    /// false when it was gifted in.
    public var mine: Bool

    public init(id: Int64, setID: Int64, tier: L04SeasonTier?, itemKind: String?, number: Int, stock: Int?,
                status: L04SeasonClaimStatus, pickupCode: String?, holdUntil: Date?, pickedUpAt: Date?,
                shop: L04SeasonShop?, gifted: Bool, mine: Bool) {
        self.id = id
        self.setID = setID
        self.tier = tier
        self.itemKind = itemKind
        self.number = number
        self.stock = stock
        self.status = status
        self.pickupCode = pickupCode
        self.holdUntil = holdUntil
        self.pickedUpAt = pickedUpAt
        self.shop = shop
        self.gifted = gifted
        self.mine = mine
    }
}

public struct L04SeasonSetDetail: Sendable, Equatable {
    public var set: L04SeasonSet
    public var progress: L04SeasonProgress
    public var stations: [L04SeasonStation]
    public var hidden: L04SeasonHidden?
    public var rewards: [L04SeasonReward]
    public var claim: L04SeasonClaim?

    public init(set: L04SeasonSet, progress: L04SeasonProgress, stations: [L04SeasonStation], hidden: L04SeasonHidden?,
                rewards: [L04SeasonReward], claim: L04SeasonClaim?) {
        self.set = set
        self.progress = progress
        self.stations = stations
        self.hidden = hidden
        self.rewards = rewards
        self.claim = claim
    }
}

public struct L04SeasonRewards: Sendable, Equatable {
    public var progress: L04SeasonProgress
    public var rewards: [L04SeasonReward]
    public var shops: [L04SeasonShop]
    public var claim: L04SeasonClaim?

    public init(progress: L04SeasonProgress, rewards: [L04SeasonReward], shops: [L04SeasonShop], claim: L04SeasonClaim?) {
        self.progress = progress
        self.rewards = rewards
        self.shops = shops
        self.claim = claim
    }
}

/// Coordinates are used for this one judgement and never stored by the server.
public struct L04SeasonEarnInput: Sendable, Equatable {
    public var stationID: Int64
    public var plateCode: String
    public var lat: Double
    public var lng: Double
    public var coordSystem: L04SeasonCoordSystem
    public var accuracyM: Double?

    public init(stationID: Int64, plateCode: String, lat: Double, lng: Double, coordSystem: L04SeasonCoordSystem, accuracyM: Double?) {
        self.stationID = stationID
        self.plateCode = plateCode
        self.lat = lat
        self.lng = lng
        self.coordSystem = coordSystem
        self.accuracyM = accuracyM
    }
}

public struct L04SeasonEarn: Sendable, Equatable {
    /// 今天已经盖过了 (state `already`).
    public var already: Bool
    public var stampID: Int64
    public var stationID: Int64
    public var earnedAt: Date?
    public var distanceM: Int?
    public var progress: L04SeasonProgress
    /// True only on the press that completed the set.
    public var newlyCompleted: Bool
    public var newlyGold: Bool

    public init(already: Bool, stampID: Int64, stationID: Int64, earnedAt: Date?, distanceM: Int?, progress: L04SeasonProgress,
                newlyCompleted: Bool, newlyGold: Bool) {
        self.already = already
        self.stampID = stampID
        self.stationID = stationID
        self.earnedAt = earnedAt
        self.distanceM = distanceM
        self.progress = progress
        self.newlyCompleted = newlyCompleted
        self.newlyGold = newlyGold
    }
}

public struct L04SeasonMerchantCode: Sendable, Equatable {
    public var code: String
    public var expiresAt: Date?
    public var merchantName: String?

    public init(code: String, expiresAt: Date?, merchantName: String?) {
        self.code = code
        self.expiresAt = expiresAt
        self.merchantName = merchantName
    }
}

public struct L04SeasonColourUnlock: Sendable, Equatable {
    public var already: Bool
    public var stationName: String?
    public var setName: String?
    public var colourEarnedAt: Date?

    public init(already: Bool, stationName: String?, setName: String?, colourEarnedAt: Date?) {
        self.already = already
        self.stationName = stationName
        self.setName = setName
        self.colourEarnedAt = colourEarnedAt
    }
}

public struct L04SeasonPickup: Sendable, Equatable {
    public var number: Int
    public var stock: Int?
    public var tier: L04SeasonTier?
    public var itemKind: String?
    public var setName: String?
    public var status: L04SeasonClaimStatus
    public var holdUntil: Date?
    public var thisShop: Bool
    public var pickedUpAt: Date?

    public init(number: Int, stock: Int?, tier: L04SeasonTier?, itemKind: String?, setName: String?, status: L04SeasonClaimStatus,
                holdUntil: Date?, thisShop: Bool, pickedUpAt: Date?) {
        self.number = number
        self.stock = stock
        self.tier = tier
        self.itemKind = itemKind
        self.setName = setName
        self.status = status
        self.holdUntil = holdUntil
        self.thisShop = thisShop
        self.pickedUpAt = pickedUpAt
    }
}

// MARK: - Recap values

public struct L04RecapPersona: Sendable, Equatable {
    /// NIGHT_WALKER, EARLY_BIRD, STATION_HOPPER, LONG_HAULER, STAMP_COLLECTOR, EXPLORER (provisional).
    public var code: String
    /// 夜行收藏家 / Night Collector
    public var name: CheinCopy
    public var evidence: [String: Double]

    public init(code: String, name: CheinCopy, evidence: [String: Double]) {
        self.code = code
        self.name = name
        self.evidence = evidence
    }
}

/// Client-rendered share card. Nothing is granted for sharing.
public struct L04RecapShare: Sendable, Equatable {
    public var title: String?
    public var subtitle: String?
    /// "916", "34"
    public var ratios: [String]
    /// Trim this much of a drawn route around its start and end.
    public var trimStartEndMeters: Int

    public init(title: String?, subtitle: String?, ratios: [String], trimStartEndMeters: Int) {
        self.title = title
        self.subtitle = subtitle
        self.ratios = ratios
        self.trimStartEndMeters = trimStartEndMeters
    }
}

/// A station the game advanced through. The page draws the route from the topic's own node coordinates.
public struct L04RecapStop: Sendable, Equatable {
    public var nodeID: Int64
    public var name: String?
    public var arrivedAt: Date?

    public init(nodeID: Int64, name: String?, arrivedAt: Date?) {
        self.nodeID = nodeID
        self.name = name
        self.arrivedAt = arrivedAt
    }
}

public struct L04RecapGame: Sendable, Equatable, Identifiable {
    public var id: Int64
    public var topicID: Int64?
    public var title: String?
    public var startedAt: Date?
    public var finishedAt: Date?
    public var durationSec: Int?
    public var stations: Int?
    public var roamStamps: Int?
    /// nil while passport sets are off.
    public var passportStamps: Int?
    /// Approved roam stamp photo ids.
    public var photoIDs: [Int64]
    public var distanceM: Int?
    public var persona: L04RecapPersona?
    public var share: L04RecapShare?
    /// nil after the member deleted their location records.
    public var stops: [L04RecapStop]?
    public var timeZone: String?

    public init(id: Int64, topicID: Int64?, title: String?, startedAt: Date?, finishedAt: Date?, durationSec: Int?, stations: Int?,
                roamStamps: Int?, passportStamps: Int?, photoIDs: [Int64], distanceM: Int?, persona: L04RecapPersona?,
                share: L04RecapShare?, stops: [L04RecapStop]?, timeZone: String?) {
        self.id = id
        self.topicID = topicID
        self.title = title
        self.startedAt = startedAt
        self.finishedAt = finishedAt
        self.durationSec = durationSec
        self.stations = stations
        self.roamStamps = roamStamps
        self.passportStamps = passportStamps
        self.photoIDs = photoIDs
        self.distanceM = distanceM
        self.persona = persona
        self.share = share
        self.stops = stops
        self.timeZone = timeZone
    }
}

public struct L04RecapWeek: Sendable, Equatable {
    /// "2026-W51"
    public var week: String
    public var games: Int
    public var stations: Int
    public var roamPois: Int
    public var stamps: Int
    public var fogTiles: Int
    public var distanceM: Int
    /// Monday to Sunday.
    public var activeDays: [Bool]
    public var photoIDs: [Int64]
    /// The photos chosen for the crew diary.
    public var chosenPhotoIDs: [Int64]
    public var persona: L04RecapPersona?
    public var share: L04RecapShare?
    /// nil after the member deleted their location records.
    public var stops: [L04RecapStop]?
    public var places: [String]?

    public init(week: String, games: Int, stations: Int, roamPois: Int, stamps: Int, fogTiles: Int, distanceM: Int,
                activeDays: [Bool], photoIDs: [Int64], chosenPhotoIDs: [Int64], persona: L04RecapPersona?,
                share: L04RecapShare?, stops: [L04RecapStop]?, places: [String]?) {
        self.week = week
        self.games = games
        self.stations = stations
        self.roamPois = roamPois
        self.stamps = stamps
        self.fogTiles = fogTiles
        self.distanceM = distanceM
        self.activeDays = activeDays
        self.photoIDs = photoIDs
        self.chosenPhotoIDs = chosenPhotoIDs
        self.persona = persona
        self.share = share
        self.stops = stops
        self.places = places
    }
}

public struct L04RecapYear: Sendable, Equatable {
    public var year: Int
    /// Prototype state `few`.
    public var few: Bool
    public var games: Int
    public var stations: Int
    public var roamPois: Int
    public var stamps: Int
    public var fogTiles: Int
    public var distanceM: Int
    public var clubs: Int
    public var activeDays: Int
    /// 1–12
    public var topMonth: Int?
    public var firstGameAt: Date?
    public var firstGameTitle: String?
    public var firstStampAt: Date?
    public var persona: L04RecapPersona?
    public var share: L04RecapShare?

    public init(year: Int, few: Bool, games: Int, stations: Int, roamPois: Int, stamps: Int, fogTiles: Int, distanceM: Int,
                clubs: Int, activeDays: Int, topMonth: Int?, firstGameAt: Date?, firstGameTitle: String?, firstStampAt: Date?,
                persona: L04RecapPersona?, share: L04RecapShare?) {
        self.year = year
        self.few = few
        self.games = games
        self.stations = stations
        self.roamPois = roamPois
        self.stamps = stamps
        self.fogTiles = fogTiles
        self.distanceM = distanceM
        self.clubs = clubs
        self.activeDays = activeDays
        self.topMonth = topMonth
        self.firstGameAt = firstGameAt
        self.firstGameTitle = firstGameTitle
        self.firstStampAt = firstStampAt
        self.persona = persona
        self.share = share
    }
}

public enum L04RecapGroup: Sendable, Equatable {
    case club(id: Int64)
    /// A friend squad of up to 4.
    case team(id: Int64)
}

public struct L04RecapCrewMember: Sendable, Equatable, Identifiable {
    public var id: Int64
    public var nickname: String?
    public var avatar: String?
    public var stations: Int
    public var stamps: Int
    public var activeDays: [Bool]
    /// Station or place names only, never coordinates.
    public var places: [String]
    public var photoIDs: [Int64]

    public init(id: Int64, nickname: String?, avatar: String?, stations: Int, stamps: Int, activeDays: [Bool], places: [String],
                photoIDs: [Int64]) {
        self.id = id
        self.nickname = nickname
        self.avatar = avatar
        self.stations = stations
        self.stamps = stamps
        self.activeDays = activeDays
        self.places = places
        self.photoIDs = photoIDs
    }
}

public struct L04RecapCrew: Sendable, Equatable {
    public var group: L04RecapGroup
    public var name: String?
    public var memberCount: Int
    public var week: String
    /// false: prototype state `not-sharing` (the viewer still sees others who share).
    public var viewerSharing: Bool
    public var sharingCount: Int
    public var stations: Int
    public var stamps: Int
    public var distanceM: Int
    public var activeDays: [Bool]
    /// Only members who agreed to footprint sharing; at most 50.
    public var members: [L04RecapCrewMember]

    public init(group: L04RecapGroup, name: String?, memberCount: Int, week: String, viewerSharing: Bool, sharingCount: Int,
                stations: Int, stamps: Int, distanceM: Int, activeDays: [Bool], members: [L04RecapCrewMember]) {
        self.group = group
        self.name = name
        self.memberCount = memberCount
        self.week = week
        self.viewerSharing = viewerSharing
        self.sharingCount = sharingCount
        self.stations = stations
        self.stamps = stamps
        self.distanceM = distanceM
        self.activeDays = activeDays
        self.members = members
    }
}

public struct L04RecapConsent: Sendable, Equatable {
    public var sharing: Bool
    public var updatedAt: Date?

    public init(sharing: Bool, updatedAt: Date?) {
        self.sharing = sharing
        self.updatedAt = updatedAt
    }
}

public struct L04RecapPurge: Sendable, Equatable {
    public var purgedSnapshots: Int
    public var purgedAt: Date?

    public init(purgedSnapshots: Int, purgedAt: Date?) {
        self.purgedSnapshots = purgedSnapshots
        self.purgedAt = purgedAt
    }
}
