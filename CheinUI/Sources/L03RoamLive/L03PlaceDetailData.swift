import SwiftUI
import CheinDesign
import CheinRoute

// MARK: - poi-detail live data (std-roam-1223)

/// One city node (据点) as `api/city/nodes/{id}` sends it, mapped by the app. Anything the server did not send is nil
/// and its line is left out; nothing is invented.
public struct L03LivePlaceDetail: Equatable, Sendable {
    public let id: Int
    public let name: String
    /// The merchant behind the node; nil for an official place.
    public let merchantName: String?
    public let address: String?
    public let description: String?
    /// Tags as separate words (the server sends one comma list).
    public let tags: [String]
    /// The node's challenge title (`templateTitle`); nil when the node has none.
    public let challengeTitle: String?
    public let completed: Bool
    /// Done, the reward still waits to be redeemed.
    public let pendingRedeem: Bool
    public let favourited: Bool
    /// `4.8`, only when the server has a rating.
    public let rating: String?
    /// How many reviews the rating counts; nil when the server sent none.
    public let ratingCount: Int?
    /// GCJ-02 in mainland China, as the roam data uses (`PlaceCardPlace`).
    public let latitude: Double?
    public let longitude: Double?
    /// The merchant behind the node (`merchantId` > 0); nil for an official place (std-poi-detail-1223).
    public let merchantID: Int?
    /// The node is published (`status` 1): only then are check-in and the challenge offered.
    public let published: Bool
    /// Taken offline (`status` 0) after the player's visit: the server still sends it, with the history.
    public let closed: Bool
    /// How a visit is checked (`validationMethod`, `photoRequired`, the quiz, `radiusM`).
    public let checkIn: L03CheckInRule
    /// The place's own photos (https), the first is the hero; empty for a shop, whose photos come with the shop.
    public let photos: [URL]

    public init(
        id: Int, name: String, merchantName: String?, address: String?, description: String?, tags: [String],
        challengeTitle: String?, completed: Bool, pendingRedeem: Bool, favourited: Bool, rating: String?,
        latitude: Double?, longitude: Double?, merchantID: Int? = nil, published: Bool = true,
        checkIn: L03CheckInRule = .plain, ratingCount: Int? = nil, closed: Bool = false,
        photos: [URL] = []
    ) {
        self.id = id
        self.name = name
        self.merchantName = Self.clean(merchantName)
        self.address = Self.clean(address)
        self.description = Self.clean(description)
        self.tags = tags.compactMap { Self.clean($0) }
        self.challengeTitle = Self.clean(challengeTitle)
        self.completed = completed
        self.pendingRedeem = pendingRedeem
        self.favourited = favourited
        self.rating = Self.clean(rating)
        self.ratingCount = ratingCount.flatMap { $0 > 0 ? $0 : nil }
        self.latitude = latitude
        self.longitude = longitude
        self.merchantID = merchantID.flatMap { $0 > 0 ? $0 : nil }
        self.published = published
        self.closed = closed
        self.checkIn = checkIn
        self.photos = photos.filter { $0.scheme?.lowercased() == "https" }
    }

    public var located: Bool { latitude != nil && longitude != nil }

    /// The shop-only page's carrier for the shop rows: the shop's name and address, no point, not published, no node
    /// (id 0), so nothing of a place (check-in, favourite, code, directions to a point) can come from it.
    static func shopCarrier(_ shop: L03LiveMerchant) -> L03LivePlaceDetail {
        L03LivePlaceDetail(
            id: 0, name: shop.name ?? L03POILiveCopy.merchant.zh, merchantName: shop.name, address: shop.address,
            description: nil, tags: [], challengeTitle: nil, completed: false, pendingRedeem: false, favourited: false,
            rating: nil, latitude: nil, longitude: nil, merchantID: shop.id, published: false
        )
    }

    static func clean(_ text: String?) -> String? {
        guard let text = text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
        return text
    }
}

/// The answer of one node read; each case is a state of the page.
public enum L03PlaceRead: Equatable, Sendable {
    case loaded(L03LivePlaceDetail)
    /// 404 / unknown id: 找不到这个节点.
    case notFound
    /// 410 or not published: 节点未开放或已下线.
    case unavailable
    case signedOut
    case failed
}

/// What the shop's place read answered (`api/city/nodes/merchant/{merchantId}`), with a failed read told apart from a
/// shop that has no place.
public enum L03ShopNode: Equatable, Sendable {
    /// The shop's published node.
    case node(Int)
    /// The server answered: the shop has no place.
    case none
    case signedOut
    /// No answer: 重试.
    case failed
}

/// `poi-detail` opened from a shop id (`merchantId`, search rows that know only the shop): the page of its place, the
/// shop's own blocks when it has none, or a state (std-poi-parts-1224, part 5).
public enum L03ShopRead: Equatable, Sendable {
    /// Read this node: from here the page is the usual place page.
    case place(Int)
    /// No place: the shop's own blocks only (no check-in, favourite, code or progress).
    case shopOnly(L03LiveMerchant)
    /// A closed or unknown shop: 找不到这个节点.
    case notFound
    case signedOut
    /// A read did not answer: the failed state with 重试.
    case failed

    /// The place first; without one, the public shop (`api/merchant/public-detail`) decides.
    public static func decide(_ node: L03ShopNode, merchant: L03PartRead<L03LiveMerchant>?) -> L03ShopRead {
        switch node {
        case .node(let id): return id > 0 ? .place(id) : .failed
        case .signedOut: return .signedOut
        case .failed: return .failed
        case .none:
            switch merchant {
            case .loaded(let shop)?: return .shopOnly(shop)
            case .empty?: return .notFound
            case .failed?, nil: return .failed
            }
        }
    }
}

/// Live data for `poi-detail`. The app registers `L03PlaceDetailLive` (App/CheinDataL03RoamLiveLive.swift); without
/// it a hosted call shows 找不到这个节点 and previews / CheinHost keep the sample page.
@MainActor
public protocol L03PlaceDetailData: AnyObject {
    /// `id`: the page param as other pages pass it (`id`, or the mini-program's `poiId`).
    func place(id: String) async -> L03PlaceRead
    /// `merchantId`: the shop's place, or the shop alone.
    func shop(merchantID: Int) async -> L03ShopRead
}

extension L03PlaceDetailData {
    /// Without the app's shop read a shop id opens nothing.
    public func shop(merchantID: Int) async -> L03ShopRead { .notFound }
}

@MainActor
public final class L03PlaceDetailLive: L03PlaceDetailData {
    private let read: @MainActor (Int) async -> L03PlaceRead
    private let shopRead: (@MainActor (Int) async -> L03ShopRead)?

    public init(read: @escaping @MainActor (Int) async -> L03PlaceRead, shop: (@MainActor (Int) async -> L03ShopRead)? = nil) {
        self.read = read
        self.shopRead = shop
    }

    public func place(id: String) async -> L03PlaceRead {
        guard let poi = L03PlaceDetailWire.poiID(id) else { return .notFound }
        return await read(poi)
    }

    public func shop(merchantID: Int) async -> L03ShopRead {
        guard merchantID > 0, let shopRead else { return .notFound }
        return await shopRead(merchantID)
    }
}

enum L03PlaceDetailWire {
    @MainActor static var data: L03PlaceDetailData? { l03Live(L03PlaceDetailData.self) }

    /// A node id is a positive integer; anything else (`p1`, empty) is not a node.
    static func poiID(_ raw: String?) -> Int? {
        guard let raw = raw?.trimmingCharacters(in: .whitespacesAndNewlines), let value = Int(raw), value > 0 else { return nil }
        return value
    }

    /// The page param: `id`, else the mini-program's `poiId`.
    static func param(_ params: [String: String]) -> String? {
        if let id = params["id"], !id.isEmpty { return id }
        if let id = params["poiId"], !id.isEmpty { return id }
        return nil
    }

    /// The shop id (`merchantId`, a positive whole number), only when no node id came along: `id` / `poiId` win.
    static func merchantParam(_ params: [String: String]) -> Int? {
        guard param(params) == nil else { return nil }
        return poiID(params["merchantId"])
    }
}
