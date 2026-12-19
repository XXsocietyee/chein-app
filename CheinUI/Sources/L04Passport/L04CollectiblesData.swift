import CheinRoute
import Foundation

/// Scan-to-collectible, player side: the shop's items before AR, collect at the shop, my collection, item detail.
/// Contract: chengyin `docs/api/collectibles.md` (#425), behind the server flag `collectibles` (default off).
/// Prototype pages (`proto/bets-scan-collectible`: sc-find, sc-collection, sc-item) still need the owner's HTML
/// review, so no native screen reads this yet. Nothing is tradable, random or rewarded for sharing.
///
/// The app registers `L04CollectiblesLive` (App/CheinDataL04CollectiblesLive.swift); previews / CheinHost use
/// `L04CollectiblesSample`; a live app without the provider treats the feature as off.
@MainActor
public protocol L04CollectiblesData: AnyObject {
    /// The server flag `collectibles`.
    func l04CollectiblesEnabled() async -> Bool
    /// `GET collectible/shop/{merchantId}`: live items of the shop plus the ones I have.
    func l04CollectibleShop(merchantID: Int) async -> CheinLoad<L04CollectibleShop>
    /// `collect`. Failure reasons: `notAtShop`, `locationUnknown` (offer the shop code), `notAvailable`
    /// (`message` explains; `availability` in the result), `notFound`, `badRequest`.
    func l04Collect(_ attempt: L04CollectAttempt) async -> CheinFeatureResult<L04Collected>
    func l04Collection(city: String?, district: String?) async -> CheinLoad<L04CollectibleCollection>
    func l04CollectibleCities() async -> CheinLoad<[L04CollectibleCity]>
    func l04CollectibleItem(_ itemID: Int) async -> CheinLoad<L04CollectibleItem>
    /// Deletes the find and its stored location.
    func l04DeleteFind(_ findID: Int) async -> CheinFeatureResult<Bool>
    /// Removes the stored location of every find; returns how many were cleared.
    func l04ClearFindLocations() async -> CheinFeatureResult<Int>
}

public struct L04CollectibleFind: Sendable, Equatable {
    public var findID: Int
    public var collectorNo: Int
    public var foundAt: Date?
    /// `SHOP_CODE` / `LOCATION` (item view only).
    public var proof: String
    public var locationRecorded: Bool
    public init(findID: Int, collectorNo: Int, foundAt: Date?, proof: String = "", locationRecorded: Bool = false) {
        self.findID = findID; self.collectorNo = collectorNo; self.foundAt = foundAt; self.proof = proof; self.locationRecorded = locationRecorded
    }
}

public struct L04CollectibleItem: Sendable, Equatable, Identifiable {
    public var id: Int
    /// `COMMON` / `LIMITED` / `HIDDEN`.
    public var rarity: String
    /// `AVAILABLE` / `NOT_STARTED` / `ENDED` / `HIDDEN_NOT_NOW` / `NOT_FINDABLE`.
    public var availability: String
    /// Hidden and not found: no name / story / pictures, only `hint`.
    public var locked: Bool
    /// Not found yet: draw the thumbnail as a silhouette.
    public var silhouette: Bool
    public var name: String
    public var story: String
    public var hint: String
    /// Short-lived signed URLs; re-read the item instead of caching them.
    public var thumbnailURL: String
    public var modelURL: String
    /// `USDZ` / `GLB`.
    public var modelFormat: String
    public var windowStart: Date?
    public var windowEnd: Date?
    public var merchantID: Int
    public var merchantName: String
    public var address: String
    public var city: String
    public var district: String
    public var found: L04CollectibleFind?

    public init(id: Int, rarity: String, availability: String, locked: Bool, silhouette: Bool, name: String, story: String,
                hint: String, thumbnailURL: String, modelURL: String, modelFormat: String, windowStart: Date?, windowEnd: Date?,
                merchantID: Int, merchantName: String, address: String, city: String, district: String, found: L04CollectibleFind?) {
        self.id = id; self.rarity = rarity; self.availability = availability; self.locked = locked; self.silhouette = silhouette
        self.name = name; self.story = story; self.hint = hint; self.thumbnailURL = thumbnailURL; self.modelURL = modelURL
        self.modelFormat = modelFormat; self.windowStart = windowStart; self.windowEnd = windowEnd; self.merchantID = merchantID
        self.merchantName = merchantName; self.address = address; self.city = city; self.district = district; self.found = found
    }
}

public struct L04CollectibleShop: Sendable, Equatable {
    public var merchantID: Int
    public var merchantName: String
    public var items: [L04CollectibleItem]
    public init(merchantID: Int, merchantName: String, items: [L04CollectibleItem]) {
        self.merchantID = merchantID; self.merchantName = merchantName; self.items = items
    }
}

/// Proof of presence: the counter's shop code, or a fix of 100 m or better. AR placement is never a proof.
public struct L04CollectAttempt: Sendable, Equatable {
    public var itemID: Int
    public var shopCode: String
    public var location: L04CollectFix?
    /// The separate location-history consent; false ("只收下，不记地点") uses the fix once and stores nothing.
    public var recordLocation: Bool
    public init(itemID: Int, shopCode: String = "", location: L04CollectFix? = nil, recordLocation: Bool = false) {
        self.itemID = itemID; self.shopCode = shopCode; self.location = location; self.recordLocation = recordLocation
    }
}

public struct L04CollectFix: Sendable, Equatable {
    public var lat: Double
    public var lng: Double
    public var accuracyMeters: Double
    public init(lat: Double, lng: Double, accuracyMeters: Double) { self.lat = lat; self.lng = lng; self.accuracyMeters = accuracyMeters }
}

public struct L04Collected: Sendable, Equatable {
    /// Already had it (a repeat or a double tap returns the original find).
    public var already: Bool
    public var find: L04CollectibleFind
    public var item: L04CollectibleItem?
    public init(already: Bool, find: L04CollectibleFind, item: L04CollectibleItem?) { self.already = already; self.find = find; self.item = item }
}

public struct L04CollectibleCollection: Sendable, Equatable {
    public struct District: Sendable, Equatable {
        public var name: String
        public var total: Int
        public var found: Int
        public init(name: String, total: Int, found: Int) { self.name = name; self.total = total; self.found = found }
    }
    public var city: String
    public var district: String
    public var districts: [District]
    public var total: Int
    public var found: Int
    /// Found first (newest first), then silhouettes.
    public var items: [L04CollectibleItem]
    public init(city: String, district: String, districts: [District], total: Int, found: Int, items: [L04CollectibleItem]) {
        self.city = city; self.district = district; self.districts = districts; self.total = total; self.found = found; self.items = items
    }
}

public struct L04CollectibleCity: Sendable, Equatable {
    public var name: String
    public var live: Int
    public var found: Int
    public init(name: String, live: Int, found: Int) { self.name = name; self.live = live; self.found = found }
}

@MainActor
public enum L04Collectibles {
    /// The registered provider, or the sample one in previews / CheinHost.
    public static var data: L04CollectiblesData { CheinData.resolve(L04CollectiblesData.self) ?? L04CollectiblesSample.shared }
}

/// Prototype data (`proto/pages/scan-collectible/player.js`). Enabled only where no live provider is registered.
@MainActor
public final class L04CollectiblesSample: L04CollectiblesData {
    public static let shared = L04CollectiblesSample()
    public init() {}

    public static let kettle = L04CollectibleItem(
        id: 42, rarity: "COMMON", availability: "AVAILABLE", locked: false, silhouette: false, name: "河畔铜壶",
        story: "老板从苏州河边的旧货摊淘来的手冲壶，每天第一壶都用它。", hint: "", thumbnailURL: "", modelURL: "", modelFormat: "USDZ",
        windowStart: nil, windowEnd: nil, merchantID: 5, merchantName: "河畔咖啡", address: "静安区南苏州路 1247 号", city: "上海",
        district: "静安", found: .init(findID: 900, collectorNo: 23, foundAt: nil))
    public static let lockedHidden = L04CollectibleItem(
        id: 43, rarity: "HIDDEN", availability: "HIDDEN_NOT_NOW", locked: true, silhouette: true, name: "", story: "",
        hint: "有人在晚上 8 点以后见过它", thumbnailURL: "", modelURL: "", modelFormat: "", windowStart: nil, windowEnd: nil,
        merchantID: 5, merchantName: "河畔咖啡", address: "", city: "上海", district: "静安", found: nil)

    public func l04CollectiblesEnabled() async -> Bool { !CheinData.isLive }
    public func l04CollectibleShop(merchantID: Int) async -> CheinLoad<L04CollectibleShop> {
        .loaded(.init(merchantID: merchantID, merchantName: "河畔咖啡", items: [Self.kettle, Self.lockedHidden]))
    }
    public func l04Collect(_ attempt: L04CollectAttempt) async -> CheinFeatureResult<L04Collected> {
        .done(.init(already: false, find: .init(findID: 900, collectorNo: 23, foundAt: nil, proof: "SHOP_CODE"), item: Self.kettle))
    }
    public func l04Collection(city: String?, district: String?) async -> CheinLoad<L04CollectibleCollection> {
        .loaded(.init(city: city ?? "上海", district: district ?? "", districts: [.init(name: "黄浦", total: 7, found: 5), .init(name: "静安", total: 2, found: 1)],
                      total: 12, found: 8, items: [Self.kettle, Self.lockedHidden]))
    }
    public func l04CollectibleCities() async -> CheinLoad<[L04CollectibleCity]> { .loaded([.init(name: "上海", live: 12, found: 8)]) }
    public func l04CollectibleItem(_ itemID: Int) async -> CheinLoad<L04CollectibleItem> {
        .loaded(itemID == Self.lockedHidden.id ? Self.lockedHidden : Self.kettle)
    }
    public func l04DeleteFind(_ findID: Int) async -> CheinFeatureResult<Bool> { .done(true) }
    public func l04ClearFindLocations() async -> CheinFeatureResult<Int> { .done(4) }
}
