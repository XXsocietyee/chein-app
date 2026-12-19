import Foundation

/// Scan-to-collectible: merchant signature items, find / collect at the shop, my collection.
/// Contract: chengyin `docs/api/collectibles.md` (PR #425 `feature/collectible-items`), behind the server flag
/// `collectibles`. Models and thumbnails go up first through `api/common/uploadOSS` (`TemplateScanMediaUploader`).
public enum CollectibleAPI {
    public static let merchantList = "api/merchant/collectible/list"
    public static let merchantStats = "api/merchant/collectible/stats"
    public static let merchantCreate = "api/merchant/collectible/create"
    public static let merchantUpdate = "api/merchant/collectible/update"
    public static let merchantSubmit = "api/merchant/collectible/submit"
    public static let merchantPause = "api/merchant/collectible/pause"
    public static let merchantResume = "api/merchant/collectible/resume"
    public static let merchantRetire = "api/merchant/collectible/retire"
    public static let merchantHiddenSwitch = "api/merchant/collectible/hidden-switch"
    public static let merchantRegenerateShopCode = "api/merchant/collectible/shop-code/regenerate"
    public static func shop(_ merchantId: Int) -> String { "api/collectible/shop/\(merchantId)" }
    public static let collect = "api/collectible/collect"
    public static let collection = "api/collectible/collection"
    public static let cities = "api/collectible/cities"
    public static func item(_ itemId: Int) -> String { "api/collectible/item/\(itemId)" }
    public static let deleteFind = "api/collectible/find/delete"
    public static let clearLocationHistory = "api/collectible/location-history/clear"
}

public enum CollectibleRarity: String, Codable, Sendable, CaseIterable { case common = "COMMON", limited = "LIMITED", hidden = "HIDDEN" }

public enum CollectibleStatus: String, Codable, Sendable, CaseIterable {
    case draft = "DRAFT", review = "REVIEW", live = "LIVE", paused = "PAUSED", rejected = "REJECTED", retired = "RETIRED"
}

public enum CollectibleAvailability: String, Codable, Sendable, CaseIterable {
    case available = "AVAILABLE", notStarted = "NOT_STARTED", ended = "ENDED", hiddenNotNow = "HIDDEN_NOT_NOW", notFindable = "NOT_FINDABLE"
}

public struct CollectibleWindow: Codable, Equatable, Sendable {
    public var startsAt: String
    public var endsAt: String
    public init(startsAt: String, endsAt: String) { self.startsAt = startsAt; self.endsAt = endsAt }
}

/// No probability field: hidden items appear on fixed conditions only.
public struct CollectibleHiddenRule: Codable, Equatable, Sendable {
    public enum Kind: String, Codable, Sendable { case timeOfDay = "TIME_OF_DAY", weekday = "WEEKDAY", merchantSwitch = "MERCHANT_SWITCH" }
    public var type: Kind
    public var fromMinute: Int?
    public var toMinute: Int?
    /// ISO weekdays 1…7.
    public var days: [Int]?
    public init(type: Kind, fromMinute: Int? = nil, toMinute: Int? = nil, days: [Int]? = nil) {
        self.type = type; self.fromMinute = fromMinute; self.toMinute = toMinute; self.days = days
    }
}

public enum CollectibleCoordSystem: String, Codable, Sendable, CaseIterable { case wgs84 = "WGS84", gcj02 = "GCJ02", bd09 = "BD09" }

public struct CollectibleLocation: Codable, Equatable, Sendable {
    public var lat: Double
    public var lng: Double
    public var coordSystem: CollectibleCoordSystem?
    public var radiusM: Int?
    public var accuracyM: Double?
    public init(lat: Double, lng: Double, coordSystem: CollectibleCoordSystem? = .wgs84, radiusM: Int? = nil, accuracyM: Double? = nil) {
        self.lat = lat; self.lng = lng; self.coordSystem = coordSystem; self.radiusM = radiusM; self.accuracyM = accuracyM
    }

    /// Finite, in range and not the 0/0 "no fix" value (server `GeoCoordinates.parse`).
    public var isUsable: Bool {
        lng.isFinite && lat.isFinite && (-180...180).contains(lng) && (-90...90).contains(lat) && !(lng == 0 && lat == 0)
    }
}

public struct CollectibleMedia: Codable, Equatable, Sendable {
    public var assetId: Int?
    /// `USDZ` / `GLB`.
    public var format: String?
    public var reviewState: String?
    public var url: String?
}

// MARK: - Merchant

public struct MerchantCollectible: Codable, Equatable, Sendable {
    public var itemId: Int
    public var status: CollectibleStatus
    public var name: String
    public var story: String?
    public var rarity: CollectibleRarity
    public var variantOfItemId: Int?
    public var window: CollectibleWindow?
    public var hiddenRule: CollectibleHiddenRule?
    public var hiddenHint: String?
    public var hiddenSwitchOn: Bool?
    public var timeZone: String?
    public var cityName: String?
    public var districtName: String?
    public var location: CollectibleLocation?
    public var shopCode: String?
    public var model: CollectibleMedia?
    public var thumbnail: CollectibleMedia?
    public var reviewReason: String?
    public var collectors: Int?
    public var weekFinds: Int?
    public var tradable: Bool
    public var version: Int
    public var submittedAt: String?
    public var liveAt: String?
    public var retiredAt: String?
    public var createdAt: String?
    public var updatedAt: String?
}

public struct MerchantCollectibleList: Codable, Equatable, Sendable {
    public var items: [MerchantCollectible]
    public var activeLimit: Int
    public var tradable: Bool
}

public struct MerchantCollectibleStats: Codable, Equatable, Sendable {
    public var itemId: Int
    public var weekFinds: Int
    public var collectors: Int
    public var weekStartsAt: String?
    public var timeZone: String?
}

/// `create` (with `requestId`) and `update` (with `itemId` + `version`).
public struct MerchantCollectibleDraft: Codable, Equatable, Sendable {
    public static let nameLimit = 20, storyLimit = 120, hintLimit = 40, placeLimit = 20
    public static let radiusRange = 30...300
    public static let activeLimit = 6

    public var requestId: String?
    public var itemId: Int?
    public var version: Int?
    public var name: String
    public var story: String
    public var rarity: CollectibleRarity
    public var variantOfItemId: Int?
    public var hiddenRule: CollectibleHiddenRule?
    public var hiddenHint: String?
    public var window: CollectibleWindow?
    public var timeZone: String
    public var cityName: String?
    public var districtName: String?
    public var location: CollectibleLocation
    public var modelAssetId: Int?
    public var thumbnailAssetId: Int?

    public init(name: String, story: String, rarity: CollectibleRarity, variantOfItemId: Int? = nil,
                hiddenRule: CollectibleHiddenRule? = nil, hiddenHint: String? = nil, window: CollectibleWindow? = nil,
                timeZone: String = "Asia/Shanghai", cityName: String? = nil, districtName: String? = nil,
                location: CollectibleLocation, modelAssetId: Int? = nil, thumbnailAssetId: Int? = nil) {
        self.name = name; self.story = story; self.rarity = rarity; self.variantOfItemId = variantOfItemId
        self.hiddenRule = hiddenRule; self.hiddenHint = hiddenHint; self.window = window; self.timeZone = timeZone
        self.cityName = cityName; self.districtName = districtName; self.location = location
        self.modelAssetId = modelAssetId; self.thumbnailAssetId = thumbnailAssetId
    }

    /// The length / shape rules of `create`; text moderation and the price/promotion check stay on the server.
    public var issue: CollectibleFailure? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty || trimmed.count > Self.nameLimit || story.count > Self.storyLimit { return .badRequest }
        if (hiddenHint?.count ?? 0) > Self.hintLimit || (cityName?.count ?? 0) > Self.placeLimit || (districtName?.count ?? 0) > Self.placeLimit { return .badRequest }
        if let radius = location.radiusM, !Self.radiusRange.contains(radius) { return .badRequest }
        if !location.isUsable { return .badRequest }
        switch rarity {
        case .common: break
        case .limited: if window == nil { return .badRequest }
        case .hidden: if hiddenRule == nil { return .badRequest }
        }
        return nil
    }
}

public struct MerchantCollectibleVersionBody: Codable, Equatable, Sendable {
    public var itemId: Int
    public var version: Int
    public var on: Bool?
}

public struct CollectibleItemRef: Codable, Equatable, Sendable { public var itemId: Int }

// MARK: - Player

public struct CollectiblePlace: Codable, Equatable, Sendable {
    public var merchantId: Int?
    public var merchantName: String?
    public var address: String?
    public var cityName: String?
    public var districtName: String?
    public var lat: Double?
    public var lng: Double?
    public var coordSystem: CollectibleCoordSystem?
    public var timeZone: String?
}

public struct CollectibleFound: Codable, Equatable, Sendable {
    public var findId: Int
    public var collectorNo: Int
    public var foundAt: String
    /// `SHOP_CODE` / `LOCATION` (item view only).
    public var proof: String?
    public var locationRecorded: Bool?
}

public struct PlayerCollectible: Codable, Equatable, Sendable {
    public var itemId: Int
    public var rarity: CollectibleRarity
    public var availability: CollectibleAvailability?
    /// Hidden and not found: name / story / thumbnail / model are null, `hint` is set.
    public var locked: Bool
    /// Not found: draw the thumbnail as a silhouette.
    public var silhouette: Bool
    public var name: String?
    public var story: String?
    public var hint: String?
    /// Short-lived signed URL; re-fetch the item instead of caching it.
    public var thumbnailUrl: String?
    public var model: CollectibleMedia?
    public var window: CollectibleWindow?
    public var place: CollectiblePlace?
    public var found: CollectibleFound?
    public var tradable: Bool
}

public struct CollectibleShop: Codable, Equatable, Sendable {
    public var merchantId: Int
    public var merchantName: String?
    public var items: [PlayerCollectible]
    public var serverTime: String?
}

/// `recordLocation` is the separate location-history consent; false uses the fix once and stores nothing.
public struct CollectibleCollectBody: Codable, Equatable, Sendable {
    public var itemId: Int
    public var requestId: String
    public var shopCode: String?
    public var location: CollectibleLocation?
    public var recordLocation: Bool

    public static let maximumAccuracyMeters = 100.0

    /// Shop code (counter, case / space / dash ignored by the server) or a fix of 100 m or better.
    public init?(itemId: Int, requestId: String, shopCode: String?, location: CollectibleLocation?, recordLocation: Bool) {
        let code = shopCode?.trimmingCharacters(in: .whitespacesAndNewlines)
        let usableFix = location.flatMap { fix -> CollectibleLocation? in
            guard let accuracy = fix.accuracyM, accuracy.isFinite, accuracy >= 0, accuracy <= Self.maximumAccuracyMeters,
                  fix.isUsable else { return nil }
            return fix
        }
        guard (code?.isEmpty == false) || usableFix != nil else { return nil }
        self.itemId = itemId; self.requestId = requestId
        self.shopCode = code?.isEmpty == false ? code : nil
        self.location = usableFix
        self.recordLocation = recordLocation && usableFix != nil
    }
}

public struct CollectibleCollectResult: Codable, Equatable, Sendable {
    public var already: Bool
    public var findId: Int
    public var collectorNo: Int
    public var foundAt: String
    public var proof: String?
    public var locationRecorded: Bool?
    public var item: PlayerCollectible?
}

public struct CollectibleCollection: Codable, Equatable, Sendable {
    public struct District: Codable, Equatable, Sendable {
        public var districtName: String
        public var total: Int
        public var found: Int
    }
    public var cityName: String?
    public var districtName: String?
    public var districts: [District]
    public var total: Int
    public var found: Int
    public var items: [PlayerCollectible]
    public var tradable: Bool
}

public struct CollectibleCities: Codable, Equatable, Sendable {
    public struct City: Codable, Equatable, Sendable {
        public var cityName: String
        public var liveCount: Int
        public var foundCount: Int
    }
    public var cities: [City]
}

public struct CollectibleFindRef: Codable, Equatable, Sendable { public var findId: Int }
public struct CollectibleFindDeleted: Codable, Equatable, Sendable { public var deleted: Bool; public var findId: Int }
public struct CollectibleLocationCleared: Codable, Equatable, Sendable { public var cleared: Int }

// MARK: - Errors

/// `errorCode` → what the page says. Keys live in `tools/creators_collectibles_localizations.json`.
public enum CollectibleFailure: String, Sendable, CaseIterable {
    case disabled, signedOut, notAdmitted, badRequest, notFound, mediaInvalid, textRejected, limitReached, stateConflict,
         versionConflict, inFlight, notAvailable, notAtShop, locationUnknown, merchantDenied, network, server

    public var labelKey: String { "collectible.error." + rawValue }

    public init(_ error: FeatureAPIError) {
        switch error.errorCode {
        case "COLLECTIBLE_DISABLED"?: self = .disabled
        case "COLLECTIBLE_LOGIN_REQUIRED"?: self = .signedOut
        case "COLLECTIBLE_BAD_REQUEST"?: self = .badRequest
        case "COLLECTIBLE_NOT_FOUND"?: self = .notFound
        case "COLLECTIBLE_MEDIA_INVALID"?: self = .mediaInvalid
        case "COLLECTIBLE_TEXT_REJECTED"?: self = .textRejected
        case "COLLECTIBLE_LIMIT_REACHED"?: self = .limitReached
        case "COLLECTIBLE_STATE_CONFLICT"?: self = .stateConflict
        case "COLLECTIBLE_VERSION_CONFLICT"?: self = .versionConflict
        case "COLLECTIBLE_IN_FLIGHT"?: self = .inFlight
        case "COLLECTIBLE_NOT_AVAILABLE"?: self = .notAvailable
        case "COLLECTIBLE_NOT_AT_SHOP"?: self = .notAtShop
        case "COLLECTIBLE_LOCATION_UNKNOWN"?: self = .locationUnknown
        default:
            switch error.kind {
            case .featureOff: self = .disabled
            case .signedOut: self = .signedOut
            case .notAdmitted: self = .notAdmitted
            case .forbidden: self = .merchantDenied
            case .invalid: self = .badRequest
            case .notFound: self = .notFound
            case .conflict: self = .stateConflict
            case .network: self = .network
            case .server, .malformed: self = .server
            }
        }
    }

    /// `NOT_AVAILABLE` says why in `data.availability`.
    public static func availability(_ error: FeatureAPIError) -> CollectibleAvailability? {
        error.detail["availability"].flatMap(CollectibleAvailability.init(rawValue:))
    }
}

// MARK: - Client

/// The collectible calls on one session. `featureOn` must read `collectibles` from `POST /api/config/features`.
public struct CollectibleClient: Sendable {
    public let api: FeatureAPIClient
    public init(api: FeatureAPIClient) { self.api = api }

    public func merchantList() async throws -> MerchantCollectibleList { try await api.call(.post, CollectibleAPI.merchantList) }
    public func merchantStats(itemId: Int) async throws -> MerchantCollectibleStats {
        try await api.post(CollectibleAPI.merchantStats, CollectibleItemRef(itemId: itemId))
    }
    /// Idempotent by `requestId`: keep the id across retries of one save.
    public func create(_ draft: MerchantCollectibleDraft, requestId: String) async throws -> MerchantCollectible {
        var body = draft; body.requestId = requestId; body.itemId = nil; body.version = nil
        return try await api.post(CollectibleAPI.merchantCreate, body)
    }
    public func update(_ draft: MerchantCollectibleDraft, itemId: Int, version: Int) async throws -> MerchantCollectible {
        var body = draft; body.requestId = nil; body.itemId = itemId; body.version = version
        return try await api.post(CollectibleAPI.merchantUpdate, body)
    }
    public enum Transition: Sendable { case submit, pause, resume, retire, regenerateShopCode }
    public func transition(_ transition: Transition, itemId: Int, version: Int) async throws -> MerchantCollectible {
        let path: String
        switch transition {
        case .submit: path = CollectibleAPI.merchantSubmit
        case .pause: path = CollectibleAPI.merchantPause
        case .resume: path = CollectibleAPI.merchantResume
        case .retire: path = CollectibleAPI.merchantRetire
        case .regenerateShopCode: path = CollectibleAPI.merchantRegenerateShopCode
        }
        return try await api.post(path, MerchantCollectibleVersionBody(itemId: itemId, version: version))
    }
    public func setHiddenSwitch(itemId: Int, version: Int, on: Bool) async throws -> MerchantCollectible {
        try await api.post(CollectibleAPI.merchantHiddenSwitch, MerchantCollectibleVersionBody(itemId: itemId, version: version, on: on))
    }

    public func shop(merchantId: Int) async throws -> CollectibleShop { try await api.call(.get, CollectibleAPI.shop(merchantId)) }
    public func collect(_ body: CollectibleCollectBody) async throws -> CollectibleCollectResult {
        try await api.post(CollectibleAPI.collect, body)
    }
    public func collection(city: String?, district: String?) async throws -> CollectibleCollection {
        var query: [URLQueryItem] = []
        if let city, !city.isEmpty { query.append(URLQueryItem(name: "city", value: city)) }
        if let district, !district.isEmpty { query.append(URLQueryItem(name: "district", value: district)) }
        return try await api.call(.get, CollectibleAPI.collection, query: query)
    }
    public func cities() async throws -> CollectibleCities { try await api.call(.get, CollectibleAPI.cities) }
    public func item(_ itemId: Int) async throws -> PlayerCollectible { try await api.call(.get, CollectibleAPI.item(itemId)) }
    public func deleteFind(_ findId: Int) async throws -> CollectibleFindDeleted {
        try await api.post(CollectibleAPI.deleteFind, CollectibleFindRef(findId: findId))
    }
    public func clearLocationHistory() async throws -> CollectibleLocationCleared {
        try await api.call(.post, CollectibleAPI.clearLocationHistory)
    }
}
