import CheinRoute
import Foundation

/// Scan-to-collectible, merchant side: up to 6 signature items per shop, review, pause / resume / retire, stats.
/// Contract: chengyin `docs/api/collectibles.md` (#425), flag `collectibles` (default off). The 3D model (`.usdz`
/// primary, `.glb` accepted) and the thumbnail go up first through `api/common/uploadOSS` (10 MB per file).
/// Prototype pages (`proto/bets-scan-collectible`: sc-merchant-home, sc-make, scm-stats) still need HTML review.
@MainActor
public protocol L18MerchantCollectiblesData: AnyObject {
    func l18MerchantCollectiblesEnabled() async -> Bool
    func l18MerchantCollectibles() async -> CheinLoad<L18MerchantCollectibleList>
    func l18MerchantCollectibleStats(itemID: Int) async -> CheinLoad<L18MerchantCollectibleStats>
    /// Create (no `itemID`; one request id per draft until it lands) or update a DRAFT / REJECTED item.
    func l18SaveMerchantCollectible(_ draft: L18MerchantCollectibleDraft) async -> CheinFeatureResult<L18MerchantCollectible>
    /// `submit` / `pause` / `resume` / `retire` / `regenerateShopCode` with the item's `version`.
    func l18MerchantCollectible(_ action: L18MerchantCollectibleAction, itemID: Int, version: Int) async -> CheinFeatureResult<L18MerchantCollectible>
    func l18SetHiddenSwitch(itemID: Int, version: Int, on: Bool) async -> CheinFeatureResult<L18MerchantCollectible>
    /// The 3D model (`.usdz` / `.glb`). Over 10 MB is refused on device with the too-large message.
    func l18UploadCollectibleModel(_ data: Data, fileName: String) async -> CheinFeatureResult<L18UploadedAsset>
    func l18UploadCollectibleThumbnail(_ data: Data, png: Bool) async -> CheinFeatureResult<L18UploadedAsset>
}

public enum L18MerchantCollectibleAction: String, Sendable, CaseIterable { case submit, pause, resume, retire, regenerateShopCode }

public struct L18UploadedAsset: Sendable, Equatable {
    public var assetID: Int
    /// `HOLD` / `PENDING` (models, manual review) or `APPROVED` (thumbnails).
    public var reviewState: String
    public var url: String
    public init(assetID: Int, reviewState: String, url: String) { self.assetID = assetID; self.reviewState = reviewState; self.url = url }
}

public struct L18HiddenRule: Sendable, Equatable {
    /// `TIME_OF_DAY` (`fromMinute` / `toMinute`, shop-local, may wrap midnight), `WEEKDAY` (`days` 1…7),
    /// `MERCHANT_SWITCH` (staff turn it on). Never random.
    public var kind: String
    public var fromMinute: Int?
    public var toMinute: Int?
    public var days: [Int]
    public init(kind: String, fromMinute: Int? = nil, toMinute: Int? = nil, days: [Int] = []) {
        self.kind = kind; self.fromMinute = fromMinute; self.toMinute = toMinute; self.days = days
    }
}

public struct L18MerchantCollectibleDraft: Sendable, Equatable {
    public var localID: String
    /// Set for an update, with the item's `version`.
    public var itemID: Int?
    public var version: Int?
    public var name: String
    public var story: String
    /// `COMMON` / `LIMITED` / `HIDDEN`.
    public var rarity: String
    public var variantOfItemID: Int?
    public var hiddenRule: L18HiddenRule?
    public var hiddenHint: String
    public var windowStart: Date?
    public var windowEnd: Date?
    public var timeZone: String
    public var city: String
    public var district: String
    public var lat: Double
    public var lng: Double
    /// `WGS84` / `GCJ02` / `BD09`.
    public var coordSystem: String
    public var radiusMeters: Int
    public var modelAssetID: Int?
    public var thumbnailAssetID: Int?

    public init(localID: String = UUID().uuidString, itemID: Int? = nil, version: Int? = nil, name: String, story: String,
                rarity: String = "COMMON", variantOfItemID: Int? = nil, hiddenRule: L18HiddenRule? = nil, hiddenHint: String = "",
                windowStart: Date? = nil, windowEnd: Date? = nil, timeZone: String = "Asia/Shanghai", city: String = "",
                district: String = "", lat: Double, lng: Double, coordSystem: String = "WGS84", radiusMeters: Int = 100,
                modelAssetID: Int? = nil, thumbnailAssetID: Int? = nil) {
        self.localID = localID; self.itemID = itemID; self.version = version; self.name = name; self.story = story
        self.rarity = rarity; self.variantOfItemID = variantOfItemID; self.hiddenRule = hiddenRule; self.hiddenHint = hiddenHint
        self.windowStart = windowStart; self.windowEnd = windowEnd; self.timeZone = timeZone; self.city = city
        self.district = district; self.lat = lat; self.lng = lng; self.coordSystem = coordSystem; self.radiusMeters = radiusMeters
        self.modelAssetID = modelAssetID; self.thumbnailAssetID = thumbnailAssetID
    }
}

public struct L18MerchantCollectible: Sendable, Equatable, Identifiable {
    public var id: Int
    /// `DRAFT` / `REVIEW` / `LIVE` / `PAUSED` / `REJECTED` / `RETIRED`.
    public var status: String
    public var version: Int
    public var name: String
    public var story: String
    public var rarity: String
    public var hiddenHint: String
    public var hiddenSwitchOn: Bool
    public var shopCode: String
    /// Review state of the model / thumbnail (`HOLD` / `APPROVED` / `REJECTED` …).
    public var modelReview: String
    public var thumbnailReview: String
    public var thumbnailURL: String
    public var reviewReason: String
    public var collectors: Int
    public var weekFinds: Int

    public init(id: Int, status: String, version: Int, name: String, story: String, rarity: String, hiddenHint: String,
                hiddenSwitchOn: Bool, shopCode: String, modelReview: String, thumbnailReview: String, thumbnailURL: String,
                reviewReason: String, collectors: Int, weekFinds: Int) {
        self.id = id; self.status = status; self.version = version; self.name = name; self.story = story; self.rarity = rarity
        self.hiddenHint = hiddenHint; self.hiddenSwitchOn = hiddenSwitchOn; self.shopCode = shopCode; self.modelReview = modelReview
        self.thumbnailReview = thumbnailReview; self.thumbnailURL = thumbnailURL; self.reviewReason = reviewReason
        self.collectors = collectors; self.weekFinds = weekFinds
    }
}

public struct L18MerchantCollectibleList: Sendable, Equatable {
    public var items: [L18MerchantCollectible]
    public var activeLimit: Int
    public init(items: [L18MerchantCollectible], activeLimit: Int) { self.items = items; self.activeLimit = activeLimit }
}

public struct L18MerchantCollectibleStats: Sendable, Equatable {
    public var itemID: Int
    public var weekFinds: Int
    public var collectors: Int
    public init(itemID: Int, weekFinds: Int, collectors: Int) { self.itemID = itemID; self.weekFinds = weekFinds; self.collectors = collectors }
}

@MainActor
public enum L18MerchantCollectibles {
    public static var data: L18MerchantCollectiblesData {
        CheinData.resolve(L18MerchantCollectiblesData.self) ?? L18MerchantCollectiblesSample.shared
    }
}

/// Prototype data (`proto/pages/scan-collectible/merchant.js`). Enabled only where no live provider is registered.
@MainActor
public final class L18MerchantCollectiblesSample: L18MerchantCollectiblesData {
    public static let shared = L18MerchantCollectiblesSample()
    public init() {}

    public static let kettle = L18MerchantCollectible(id: 42, status: "LIVE", version: 5, name: "河畔铜壶",
        story: "老板从苏州河边的旧货摊淘来的手冲壶，每天第一壶都用它。", rarity: "COMMON", hiddenHint: "", hiddenSwitchOn: false,
        shopCode: "AB3C9D", modelReview: "APPROVED", thumbnailReview: "APPROVED", thumbnailURL: "", reviewReason: "",
        collectors: 118, weekFinds: 23)

    public func l18MerchantCollectiblesEnabled() async -> Bool { !CheinData.isLive }
    public func l18MerchantCollectibles() async -> CheinLoad<L18MerchantCollectibleList> { .loaded(.init(items: [Self.kettle], activeLimit: 6)) }
    public func l18MerchantCollectibleStats(itemID: Int) async -> CheinLoad<L18MerchantCollectibleStats> {
        .loaded(.init(itemID: itemID, weekFinds: 23, collectors: 118))
    }
    public func l18SaveMerchantCollectible(_ draft: L18MerchantCollectibleDraft) async -> CheinFeatureResult<L18MerchantCollectible> {
        var item = Self.kettle; item.status = "DRAFT"; item.name = draft.name; item.story = draft.story; item.version = 0
        return .done(item)
    }
    public func l18MerchantCollectible(_ action: L18MerchantCollectibleAction, itemID: Int, version: Int) async -> CheinFeatureResult<L18MerchantCollectible> {
        var item = Self.kettle; item.version = version + 1
        switch action {
        case .submit: item.status = "REVIEW"
        case .pause: item.status = "PAUSED"
        case .resume: item.status = "LIVE"
        case .retire: item.status = "RETIRED"
        case .regenerateShopCode: item.shopCode = "XY7K2M"
        }
        return .done(item)
    }
    public func l18SetHiddenSwitch(itemID: Int, version: Int, on: Bool) async -> CheinFeatureResult<L18MerchantCollectible> {
        var item = Self.kettle; item.hiddenSwitchOn = on; return .done(item)
    }
    public func l18UploadCollectibleModel(_ data: Data, fileName: String) async -> CheinFeatureResult<L18UploadedAsset> {
        .done(.init(assetID: 100, reviewState: "HOLD", url: ""))
    }
    public func l18UploadCollectibleThumbnail(_ data: Data, png: Bool) async -> CheinFeatureResult<L18UploadedAsset> {
        .done(.init(assetID: 101, reviewState: "APPROVED", url: ""))
    }
}
