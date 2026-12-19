import Foundation

// Passport 2.0 seasonal stamp sets and recap stories.
// Contracts: chengyin `feature/passport-seasonal-sets` docs/api/passport.md (PR #424) and
// `feature/recap-stories` docs/api/recap.md (PR #430). Prototype: chein-app `proto/pages/bets-passport/*`.
// Both features are behind server flags (`passportSets`, `recapStories`) that default to off.
// Every field the server may send as null is optional; open enums keep unknown values instead of failing.

/// A server string enum that keeps decoding when the server adds a value.
public protocol PassportOpenEnum: RawRepresentable, Codable, Equatable, Sendable where RawValue == String {
    static var unknown: Self { get }
}

public extension PassportOpenEnum {
    init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = Self(rawValue: raw) ?? .unknown
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}

/// ISO-8601 UTC instant as the server sends it ("2026-12-01T00:00:00Z").
public enum PassportRecapInstant {
    public static func date(_ text: String?) -> Date? {
        guard let text, !text.isEmpty else { return nil }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        if let date = formatter.date(from: text) { return date }
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.date(from: text)
    }
}

// MARK: - Passport

public enum PassportSetKind: String, PassportOpenEnum {
    case limited = "LIMITED", always = "ALWAYS", unknown
}

public enum PassportSetPhase: String, PassportOpenEnum {
    case upcoming = "UPCOMING", live = "LIVE", ended = "ENDED", unknown
}

public enum PassportRewardTier: String, PassportOpenEnum {
    case white = "WHITE", gold = "GOLD", unknown
}

public enum PassportStampVariant: String, PassportOpenEnum {
    case base = "BASE", merchant = "MERCHANT", unknown
}

public enum PassportClaimStatus: String, PassportOpenEnum {
    case held = "HELD", pickedUp = "PICKED_UP", expired = "EXPIRED", forfeited = "FORFEITED", unknown
}

public enum PassportCoordSystem: String, PassportOpenEnum {
    case wgs84 = "WGS84", gcj02 = "GCJ02", bd09 = "BD09", unknown
}

/// `GET /api/passport/sets` item; also the `set` object of the detail. Only `setId` and `name` are always present.
public struct PassportSetSummary: Codable, Equatable, Sendable {
    public var setId: Int64
    public var setCode: String?
    public var name: String
    public var nameEn: String?
    public var regionCode: String?
    public var cityCode: String?
    public var timeZone: String?
    public var kind: PassportSetKind?
    public var phase: PassportSetPhase?
    public var startsAt: String?
    public var endsAt: String?
    public var glyph: String?
    public var tone: String?
    public var coverUrl: String?
    public var sortNo: Int?
    /// Non-hidden stations only.
    public var total: Int?
    public var got: Int?
    public var hasHidden: Bool?
    public var hiddenFound: Bool?
    public var completed: Bool?
}

public struct PassportSetList: Codable, Equatable, Sendable {
    public var items: [PassportSetSummary]
}

public struct PassportProgress: Codable, Equatable, Sendable {
    public var got: Int
    public var total: Int
    public var completed: Bool
    public var hiddenFound: Bool
    /// nil until the set is complete.
    public var tier: PassportRewardTier?
}

public struct PassportStationMerchant: Codable, Equatable, Sendable {
    public var merchantId: Int64
    public var name: String?
    public var tone1: String?
    public var tone2: String?
    public var unlocked: Bool
    public var colourEarnedAt: String?
}

public struct PassportStation: Codable, Equatable, Sendable {
    public var stationId: Int64
    public var code: String?
    public var name: String
    public var nameEn: String?
    public var placeName: String?
    public var glyph: String?
    public var sortNo: Int?
    /// WGS-84 unless `coordSystem` says otherwise.
    public var lat: Double?
    public var lng: Double?
    public var coordSystem: PassportCoordSystem?
    public var radiusM: Int?
    public var got: Bool
    public var earnedAt: String?
    public var collectors: Int?
    /// nil when the station has no colour version.
    public var merchant: PassportStationMerchant?
}

/// The hidden stamp stays masked (`name` nil, `glyph` "?") until this member finds it.
public struct PassportHiddenStation: Codable, Equatable, Sendable {
    public var stationId: Int64
    public var found: Bool
    public var glyph: String?
    public var name: String?
    public var hint: String?
    public var collectors: Int?
    public var activeNow: Bool?
    public var earnedAt: String?
}

public struct PassportReward: Codable, Equatable, Sendable {
    public var rewardId: Int64?
    public var tier: PassportRewardTier
    public var itemKind: String?
    public var name: String?
    public var nameEn: String?
    public var stock: Int?
    public var left: Int?
    public var soldOut: Bool?
    public var eligible: Bool?
    public var holdDays: Int?
    public var claimEndsAt: String?
}

public struct PassportShop: Codable, Equatable, Sendable {
    public var merchantId: Int64
    public var name: String?
    public var address: String?
    public var businessTime: String?
}

public struct PassportClaim: Codable, Equatable, Sendable {
    public var claimId: Int64
    public var setId: Int64
    public var tier: PassportRewardTier
    public var itemKind: String?
    public var claimNo: Int
    public var stock: Int?
    public var status: PassportClaimStatus
    /// Only the holder sees it, and only while `HELD`.
    public var pickupCode: String?
    public var holdUntil: String?
    public var pickedUpAt: String?
    public var pickupMerchant: PassportShop?
    public var gifted: Bool
    /// false when the claim was gifted in.
    public var mine: Bool
}

public struct PassportSetDetail: Codable, Equatable, Sendable {
    public var set: PassportSetSummary
    public var progress: PassportProgress
    public var stations: [PassportStation]
    public var hidden: PassportHiddenStation?
    public var rewards: [PassportReward]
    public var myClaim: PassportClaim?
}

/// `POST /api/passport/stamps/earn`. Player coordinates are used for this judgement only and never stored.
public struct PassportEarnRequest: Codable, Equatable, Sendable {
    public var stationId: Int64
    public var plateCode: String
    public var lat: Double
    public var lng: Double
    public var coordSystem: PassportCoordSystem
    public var accuracyM: Double?
    public var idemKey: String

    public init(stationId: Int64, plateCode: String, lat: Double, lng: Double, coordSystem: PassportCoordSystem,
                accuracyM: Double?, idemKey: String) {
        self.stationId = stationId
        self.plateCode = plateCode
        self.lat = lat
        self.lng = lng
        self.coordSystem = coordSystem
        self.accuracyM = accuracyM
        self.idemKey = idemKey
    }
}

public struct PassportStamp: Codable, Equatable, Sendable {
    public var stampId: Int64
    public var stationId: Int64
    public var variant: PassportStampVariant
    public var earnedAt: String?
    public var distanceM: Int?
}

public struct PassportEarnResult: Codable, Equatable, Sendable {
    /// true maps to the prototype state `already` ("今天已经盖过了").
    public var already: Bool
    public var stamp: PassportStamp
    public var progress: PassportProgress
    public var newlyCompleted: Bool
    public var newlyGold: Bool
}

public struct PassportMerchantCode: Codable, Equatable, Sendable {
    public var code: String
    public var expiresAt: String?
    public var merchantName: String?
}

public struct PassportRewardsPage: Codable, Equatable, Sendable {
    public var progress: PassportProgress
    public var rewards: [PassportReward]
    public var shops: [PassportShop]
    public var myClaim: PassportClaim?
}

public struct PassportClaimRequest: Codable, Equatable, Sendable {
    public var tier: PassportRewardTier
    public var pickupMerchantId: Int64
    public var idemKey: String
}

/// claim, change shop, forfeit and gift all answer `{ claim }`. `already` is set by claim only.
public struct PassportClaimResult: Codable, Equatable, Sendable {
    public var claim: PassportClaim
    public var already: Bool?
}

public struct PassportClaimList: Codable, Equatable, Sendable {
    public var items: [PassportClaim]
}

public struct PassportColourUnlockResult: Codable, Equatable, Sendable {
    public var already: Bool
    public var stationName: String?
    public var setName: String?
    public var colourEarnedAt: String?
}

/// Merchant pickup lookup; redeem answers the same view plus `pickedUpAt`. Never carries the player's identity.
public struct PassportPickupView: Codable, Equatable, Sendable {
    public var claimNo: Int
    public var stock: Int?
    public var tier: PassportRewardTier
    public var itemKind: String?
    public var setName: String?
    public var status: PassportClaimStatus
    public var holdUntil: String?
    public var thisShop: Bool?
    public var pickedUpAt: String?
}

// MARK: - Recaps

public enum RecapKind: String, PassportOpenEnum {
    case game = "GAME", week = "WEEK", year = "YEAR", unknown
}

/// Provisional codes (owner question 6). The client maps each code to copy; see `PassportRecapCopy.persona`.
public enum RecapPersonaCode: String, PassportOpenEnum {
    case nightWalker = "NIGHT_WALKER", earlyBird = "EARLY_BIRD", stationHopper = "STATION_HOPPER"
    case longHauler = "LONG_HAULER", stampCollector = "STAMP_COLLECTOR", explorer = "EXPLORER", unknown
}

public enum RecapGroupType: String, PassportOpenEnum {
    case club = "CLUB", team = "TEAM", unknown
}

public struct RecapPersona: Codable, Equatable, Sendable {
    public var code: RecapPersonaCode
    /// The numbers that decided the code (for example `nightShare`, `stations`).
    public var evidence: [String: Double]?
}

/// Share cards are rendered on the client. Nothing is granted for sharing.
public struct RecapShare: Codable, Equatable, Sendable {
    public var title: String?
    public var subtitle: String?
    /// "916" (9:16) and "34" (3:4).
    public var ratios: [String]?
    /// Trim this many metres around the start and end of a drawn route.
    public var trimStartEndMeters: Int?
}

public struct RecapPhotoRef: Codable, Equatable, Sendable {
    public var kind: String
    public var id: Int64
}

public struct RecapTraceStation: Codable, Equatable, Sendable {
    public var nodeId: Int64
    public var name: String?
    public var arrivedAt: String?
}

public struct RecapTracePlace: Codable, Equatable, Sendable {
    public var poiId: Int64
    public var name: String?
}

/// Station / place names only, never GPS points. nil after the member deleted their location records.
public struct RecapTrace: Codable, Equatable, Sendable {
    public var stations: [RecapTraceStation]?
    public var places: [RecapTracePlace]?
}

public struct RecapCount: Codable, Equatable, Sendable {
    public var count: Int
}

public struct RecapGameStamps: Codable, Equatable, Sendable {
    public var roamStamps: Int?
    /// nil when passport sets are off.
    public var passportStamps: Int?
}

public struct RecapGame: Codable, Equatable, Sendable {
    public var kind: RecapKind
    public var routeSessionId: Int64
    public var topicId: Int64?
    public var topicTitle: String?
    public var startedAt: String?
    public var finishedAt: String?
    public var durationSec: Int?
    public var stations: RecapCount?
    public var stamps: RecapGameStamps?
    public var photos: [RecapPhotoRef]?
    public var distanceM: Int?
    public var distanceSource: String?
    public var persona: RecapPersona?
    public var share: RecapShare?
    public var trace: RecapTrace?
    public var timeZone: String?
    public var computedAt: String?
}

public struct RecapGameList: Codable, Equatable, Sendable {
    public var items: [RecapGame]
}

public struct RecapWeek: Codable, Equatable, Sendable {
    public var kind: RecapKind
    /// ISO week, "2026-W51".
    public var week: String
    public var games: Int?
    public var stations: Int?
    public var roamPois: Int?
    public var stamps: Int?
    public var roamStamps: Int?
    public var passportStamps: Int?
    public var fogTiles: Int?
    public var distanceM: Int?
    public var distanceSource: String?
    /// Monday to Sunday.
    public var activeDays: [Bool]?
    public var photos: [RecapPhotoRef]?
    public var photoChoice: [Int64]?
    public var persona: RecapPersona?
    public var share: RecapShare?
    public var trace: RecapTrace?
    public var timeZone: String?
    public var computedAt: String?
}

public struct RecapYearFirsts: Codable, Equatable, Sendable {
    public var firstGameAt: String?
    public var firstGameTitle: String?
    public var firstStampAt: String?
}

public struct RecapYear: Codable, Equatable, Sendable {
    public var kind: RecapKind
    public var year: Int
    /// Fewer than 3 games and fewer than 5 stamps: the prototype state `few`.
    public var few: Bool?
    public var games: Int?
    public var stations: Int?
    public var roamPois: Int?
    public var stamps: Int?
    public var fogTiles: Int?
    public var distanceM: Int?
    public var clubs: Int?
    public var activeDays: Int?
    public var topMonth: Int?
    public var firsts: RecapYearFirsts?
    public var persona: RecapPersona?
    public var share: RecapShare?
    public var timeZone: String?
    public var computedAt: String?
}

public struct RecapPhotoChoiceRequest: Codable, Equatable, Sendable {
    public var week: String
    public var roamStampIds: [Int64]
}

public struct RecapCrewGroup: Codable, Equatable, Sendable {
    public var type: RecapGroupType
    public var id: Int64
    public var name: String?
    public var memberCount: Int?
}

public struct RecapCrewTotals: Codable, Equatable, Sendable {
    public var stations: Int?
    public var stamps: Int?
    public var distanceM: Int?
    public var activeDays: [Bool]?
}

/// Only members whose current footprint consent is AGREE are listed.
public struct RecapCrewMember: Codable, Equatable, Sendable {
    public var memberId: Int64
    public var nickname: String?
    public var avatar: String?
    public var stations: Int?
    public var stamps: Int?
    public var activeDays: [Bool]?
    public var places: [String]?
    public var photos: [RecapPhotoRef]?
}

public struct RecapCrew: Codable, Equatable, Sendable {
    public var group: RecapCrewGroup
    public var week: String
    /// false maps to the prototype state `not-sharing`.
    public var viewerSharing: Bool
    public var sharingCount: Int?
    public var totals: RecapCrewTotals?
    public var members: [RecapCrewMember]
}

public struct RecapFootprintConsent: Codable, Equatable, Sendable {
    public var sharing: Bool
    public var updatedAt: String?
}

public struct RecapFootprintConsentRequest: Codable, Equatable, Sendable {
    public var share: Bool
    public var requestId: String
}

public struct RecapLocationPurge: Codable, Equatable, Sendable {
    public var purgedSnapshots: Int
    public var purgedAt: String?
}

// MARK: - Envelope and errors

/// Stable machine codes from both contracts. Clients branch on these only; `msg` is display copy that may change.
public enum PassportRecapErrorCode: String, PassportOpenEnum, CaseIterable {
    case featureOff = "FEATURE_OFF"
    case unauthorized = "UNAUTHORIZED"
    case badRequest = "BAD_REQUEST"
    case notFound = "NOT_FOUND"
    // earn
    case setNotActive = "SET_NOT_ACTIVE"
    case locationRequired = "LOCATION_REQUIRED"
    case accuracyLow = "ACCURACY_LOW"
    case tooFar = "TOO_FAR"
    case badPlateCode = "BAD_PLATE_CODE"
    case hiddenNotActive = "HIDDEN_NOT_ACTIVE"
    case idemReused = "IDEM_REUSED"
    // merchant colour version
    case noMerchantVersion = "NO_MERCHANT_VERSION"
    case baseRequired = "BASE_REQUIRED"
    case alreadyUnlocked = "ALREADY_UNLOCKED"
    case badCode = "BAD_CODE"
    case codeExpired = "CODE_EXPIRED"
    case wrongMerchant = "WRONG_MERCHANT"
    // rewards
    case notEligible = "NOT_ELIGIBLE"
    case soldOut = "SOLD_OUT"
    case claimClosed = "CLAIM_CLOSED"
    case badShop = "BAD_SHOP"
    case alreadyClaimedSet = "ALREADY_CLAIMED_SET"
    case notHeld = "NOT_HELD"
    case alreadyGifted = "ALREADY_GIFTED"
    case notFriends = "NOT_FRIENDS"
    case selfGift = "SELF_GIFT"
    case expired = "EXPIRED"
    // recaps
    case notFinished = "NOT_FINISHED"
    case badPeriod = "BAD_PERIOD"
    case notReady = "NOT_READY"
    case badPhoto = "BAD_PHOTO"
    case tooMany = "TOO_MANY"
    case unknown
}

/// Context some rejections carry in `data` (`TOO_FAR` distance, `NOT_READY` ready time, `ALREADY_UNLOCKED` time).
public struct PassportRecapRejectionContext: Codable, Equatable, Sendable {
    public var distanceM: Int?
    public var radiusM: Int?
    public var colourEarnedAt: String?
    public var readyAt: String?

    public init(distanceM: Int? = nil, radiusM: Int? = nil, colourEarnedAt: String? = nil, readyAt: String? = nil) {
        self.distanceM = distanceM
        self.radiusM = radiusM
        self.colourEarnedAt = colourEarnedAt
        self.readyAt = readyAt
    }
}

public enum PassportRecapError: Error, Equatable, Sendable {
    /// The server answered `{ code: 500, errorCode }`. The outcome is settled.
    case rejected(PassportRecapErrorCode, rawCode: String, context: PassportRecapRejectionContext?)
    /// The local flag is off or the route is not admitted on this deployment: nothing was sent.
    case notAdmitted
    case signedOut
    case invalidRequest
    /// Transport failure, timeout or an unreadable answer: the outcome is unknown. A retry must reuse the key.
    case outcomeUnknown

    public var code: PassportRecapErrorCode? {
        if case let .rejected(code, _, _) = self { return code }
        return nil
    }

    /// True when the server definitely answered; an idempotency key for this operation may be released.
    public var isSettled: Bool {
        if case .rejected = self { return true }
        return false
    }
}

public enum PassportRecapEnvelope {
    /// Decodes `AjaxResult`: `{ code: 200, data }` or `{ code: 500, msg, errorCode, data? }`.
    public static func decode<T: Decodable>(_ type: T.Type, from data: Data, httpStatus: Int) throws -> T {
        if httpStatus == 401 { throw PassportRecapError.signedOut }
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw PassportRecapError.outcomeUnknown
        }
        let code = (root["code"] as? NSNumber)?.intValue
        if let raw = root["errorCode"] as? String, !raw.isEmpty {
            let mapped = PassportRecapErrorCode(rawValue: raw) ?? .unknown
            if mapped == .unauthorized { throw PassportRecapError.signedOut }
            throw PassportRecapError.rejected(mapped, rawCode: raw, context: context(root["data"]))
        }
        if code == 401 { throw PassportRecapError.signedOut }
        guard (200...299).contains(httpStatus), code == 200, let payload = root["data"], !(payload is NSNull) else {
            throw PassportRecapError.outcomeUnknown
        }
        do {
            let json = try JSONSerialization.data(withJSONObject: payload)
            return try JSONDecoder().decode(T.self, from: json)
        } catch {
            throw PassportRecapError.outcomeUnknown
        }
    }

    private static func context(_ value: Any?) -> PassportRecapRejectionContext? {
        guard let value, JSONSerialization.isValidJSONObject(value),
              let json = try? JSONSerialization.data(withJSONObject: value) else { return nil }
        return try? JSONDecoder().decode(PassportRecapRejectionContext.self, from: json)
    }
}

// MARK: - Copy (zh + en)

/// User-facing text for every error code and persona. zh follows the prototype copy; `msg` from the server is never shown.
public enum PassportRecapCopy {
    public struct Text: Equatable, Sendable {
        public let zh: String
        public let en: String

        public init(_ zh: String, _ en: String) {
            self.zh = zh
            self.en = en
        }

        /// "zh / en", the form the live providers already use for failure messages.
        public var combined: String { "\(zh) / \(en)" }
    }

    public static func text(for error: PassportRecapError) -> Text {
        switch error {
        case let .rejected(code, _, context): return text(for: code, context: context)
        case .notAdmitted: return Text("暂未开放", "Not available yet")
        case .signedOut: return Text("请先登录", "Log in first")
        case .invalidRequest: return Text("请求不完整，请重试", "Something was missing. Please retry")
        case .outcomeUnknown: return Text("网络不稳定，结果未确认，请重试", "Connection lost. The result isn't confirmed, please retry")
        }
    }

    public static func text(for code: PassportRecapErrorCode, context: PassportRecapRejectionContext? = nil) -> Text {
        switch code {
        case .featureOff: return Text("暂未开放", "Not available yet")
        case .unauthorized: return Text("请先登录", "Log in first")
        case .badRequest: return Text("请求不完整，请重试", "Something was missing. Please retry")
        case .notFound: return Text("没有找到", "Not found")
        case .setNotActive: return Text("这一季已经结束", "This season has ended")
        case .locationRequired: return Text("需要定位才能盖章", "Location is needed to collect a stamp")
        case .accuracyLow: return Text("定位不够准，再走近一点", "Location isn't precise enough. Move a little closer")
        case .tooFar:
            if let radius = context?.radiusM {
                return Text("再走近一点，进入站点 \(radius) 米内才能盖章", "Move closer. You need to be within \(radius) m of the station")
            }
            return Text("再走近一点", "Move a little closer")
        case .badPlateCode: return Text("这个码不是这一站的", "This code isn't for this station")
        case .hiddenNotActive: return Text("还没出现", "It hasn't appeared yet")
        case .idemReused: return Text("请求编号已被使用，请重试", "That request was already used. Please retry")
        case .noMerchantVersion: return Text("这一站没有商家彩色版", "This station has no shop colour version")
        case .baseRequired: return Text("先盖这一站的基础印章", "Collect this station's base stamp first")
        case .alreadyUnlocked: return Text("商家彩色版已解锁", "The shop colour version is already unlocked")
        case .badCode: return Text("码无效", "Invalid code")
        case .codeExpired: return Text("码已过期，请刷新", "The code expired. Refresh it")
        case .wrongMerchant: return Text("不在本店", "Not for this shop")
        case .notEligible: return Text("集齐后才能领取", "Complete the set to claim")
        case .soldOut: return Text("已全部领完", "All gone")
        case .claimClosed: return Text("这一季的奖励已经停止领取", "Rewards for this season are closed")
        case .badShop: return Text("请选择领取门店", "Choose a pickup shop")
        case .alreadyClaimedSet: return Text("这一季的奖励你已经领过", "You've already claimed this season's reward")
        case .notHeld: return Text("这份奖励已不在保留中", "This reward is no longer held")
        case .alreadyGifted: return Text("这份奖励已经转赠过", "This reward was already gifted")
        case .notFriends: return Text("只能转赠给互相关注的好友", "You can only gift to mutual followers")
        case .selfGift: return Text("不能转赠给自己", "You can't gift it to yourself")
        case .expired: return Text("保留期已过", "The hold period has ended")
        case .notFinished: return Text("走完这一局才有回顾", "Finish the game to see its recap")
        case .badPeriod: return Text("时间格式不对", "That period isn't valid")
        case .notReady: return Text("还在准备中", "Not ready yet")
        case .badPhoto: return Text("只能选这一周自己拍的、已通过审核的照片", "Choose only your own approved photos from this week")
        case .tooMany: return Text("最多选 9 张", "Choose up to 9 photos")
        case .unknown: return Text("没有成功，请重试", "That didn't work. Please retry")
        }
    }

    /// Provisional persona names (owner question 6).
    public static func persona(_ code: RecapPersonaCode) -> Text {
        switch code {
        case .nightWalker: return Text("夜行收藏家", "Night Collector")
        case .earlyBird: return Text("早起观察家", "Early Riser")
        case .stationHopper: return Text("跳站达人", "Station Hopper")
        case .longHauler: return Text("长途行者", "Long Hauler")
        case .stampCollector: return Text("印章收藏家", "Stamp Collector")
        case .explorer, .unknown: return Text("城市探索家", "City Explorer")
        }
    }
}
