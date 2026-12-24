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
    /// GCJ-02 in mainland China, as the roam data uses (`PlaceCardPlace`).
    public let latitude: Double?
    public let longitude: Double?
    /// The merchant behind the node (`merchantId` > 0); nil for an official place (std-poi-detail-1223).
    public let merchantID: Int?
    /// The node is published (`status` 1): only then are check-in and the challenge offered.
    public let published: Bool
    /// How a visit is checked (`validationMethod`, `photoRequired`, the quiz, `radiusM`).
    public let checkIn: L03CheckInRule

    public init(
        id: Int, name: String, merchantName: String?, address: String?, description: String?, tags: [String],
        challengeTitle: String?, completed: Bool, pendingRedeem: Bool, favourited: Bool, rating: String?,
        latitude: Double?, longitude: Double?, merchantID: Int? = nil, published: Bool = true,
        checkIn: L03CheckInRule = .plain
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
        self.latitude = latitude
        self.longitude = longitude
        self.merchantID = merchantID.flatMap { $0 > 0 ? $0 : nil }
        self.published = published
        self.checkIn = checkIn
    }

    public var located: Bool { latitude != nil && longitude != nil }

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

/// Live data for `poi-detail`. The app registers `L03PlaceDetailLive` (App/CheinDataL03RoamLiveLive.swift); without
/// it a hosted call shows 找不到这个节点 and previews / CheinHost keep the sample page.
@MainActor
public protocol L03PlaceDetailData: AnyObject {
    /// `id`: the page param as other pages pass it (`id`, or the mini-program's `poiId`).
    func place(id: String) async -> L03PlaceRead
}

@MainActor
public final class L03PlaceDetailLive: L03PlaceDetailData {
    private let read: @MainActor (Int) async -> L03PlaceRead

    public init(read: @escaping @MainActor (Int) async -> L03PlaceRead) {
        self.read = read
    }

    public func place(id: String) async -> L03PlaceRead {
        guard let poi = L03PlaceDetailWire.poiID(id) else { return .notFound }
        return await read(poi)
    }
}

enum L03PlaceDetailWire {
    @MainActor static var data: L03PlaceDetailData? { CheinData.resolve(L03PlaceDetailData.self) }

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
}
