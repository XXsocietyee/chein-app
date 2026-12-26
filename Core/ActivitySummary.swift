import Foundation

public enum ActivityLikeState: Int, Decodable { case none = 0, liked = 1, disliked = 2 }

/// Read-only activity fields verified against the retained Flutter client source.
/// Preserve missing price/time/location rather than inventing free tickets or a coordinate.
public struct ActivitySummary: Decodable, Equatable, Identifiable {
    public let id: Int
    public let name: String
    public let description: String?
    public let imageURL: String?
    public let addressName: String?
    public let address: String?
    public let minimumAmount: Decimal?
    public let startDate: String?
    public let endDate: String?
    public let latitude: Double?
    public let longitude: Double?
    public let productType: Int?
    public let topicID: Int?
    /// PublicActivityListVO.sysCategoryList categoryName values, not category IDs or inferred tags.
    public let categoryNames: [String]
    public let clubName: String?
    public let merchantName: String?
    /// Server text only. The home hero leaves this blank when the payload omits it.
    public let statusLabel: String?
    public let likeState: ActivityLikeState
    /// MP index.js:1077 `distance` (metres) on the 附近活动 list; nil when the payload omits it or it is not positive.
    public let distanceMeters: Double?
    /// The place's zone and UTC moments (`timezone`, `…AtUtc`); empty from an older server. See `PlaceTimeFields`.
    public private(set) var placeTime: PlaceTimeFields = .empty
    enum CodingKeys: String, CodingKey {
        case id, name, description, imgUrl, addressName, address, minAmout
        case startDate, endDate, latitude, longitude, productType, topicId, isLiked, sysCategoryList
        case clubName, merchantName, statusLabel, distance
    }
    public init(from decoder: Decoder) throws {
        let c=try decoder.container(keyedBy:CodingKeys.self)
        id=try c.decode(Int.self,forKey:.id)
        placeTime = PlaceTimeFields(lenient: decoder)
        guard id > 0 else { throw APIError.malformedResponse }
        // K2: cms_activity.name is nullable (`DEFAULT NULL`); one unnamed row must not fail the whole list.
        name=try c.decodeIfPresent(String.self,forKey:.name) ?? ""
        description=try c.decodeIfPresent(String.self,forKey:.description)
        imageURL=try c.decodeIfPresent(String.self,forKey:.imgUrl)
        addressName=try c.decodeIfPresent(String.self,forKey:.addressName)
        address=try c.decodeIfPresent(String.self,forKey:.address)
        // Wire spelling is deliberately minAmout, not minAmount.
        minimumAmount=try c.decodeIfPresent(Decimal.self,forKey:.minAmout)
        startDate=try c.decodeIfPresent(String.self,forKey:.startDate)
        endDate=try c.decodeIfPresent(String.self,forKey:.endDate)
        func number(_ key:CodingKeys) -> Double? {
            if let value=try? c.decode(Double.self,forKey:key) { return value }
            if let value=try? c.decode(String.self,forKey:key) { return Double(value) }
            return nil
        }
        func integer(_ key:CodingKeys) -> Int? {
            if let value=try? c.decode(Int.self,forKey:key) { return value }
            if let value=try? c.decode(String.self,forKey:key) { return Int(value) }
            return nil
        }
        latitude=number(.latitude);longitude=number(.longitude)
        productType=integer(.productType);topicID=integer(.topicId)
        // Optional decorative metadata must not invalidate an otherwise valid activity.
        // Business names are preserved verbatim; only absent/blank names are omitted.
        categoryNames = ((try? c.decode([ActivitySummaryCategory].self, forKey: .sysCategoryList)) ?? [])
            .compactMap(\.name)
        clubName = Self.present(try? c.decode(String.self, forKey: .clubName))
        merchantName = Self.present(try? c.decode(String.self, forKey: .merchantName))
        statusLabel = Self.present(try? c.decode(String.self, forKey: .statusLabel))
        likeState=ActivityLikeState(rawValue:integer(.isLiked) ?? 0) ?? .none
        distanceMeters=number(.distance).flatMap { $0.isFinite && $0 > 0 ? $0 : nil }
    }
    /// The mini detail action accepts positive JavaScript-safe integer topic IDs only.
    /// Missing or malformed linkage must not navigate to a guessed destination.
    public var linkedTopicID: Int? {
        guard let topicID, topicID > 0, topicID <= 9_007_199_254_740_991 else { return nil }
        return topicID
    }
    public var hasValidCoordinates: Bool {
        guard let latitude, let longitude else { return false }
        return latitude.isFinite && longitude.isFinite && (-90...90).contains(latitude) && (-180...180).contains(longitude)
    }
    /// A zero minimum is only a listed starting price, not proof that all tickets are free.
    public var hasZeroStartingPrice: Bool { minimumAmount == Decimal.zero }
    public var clubLabel: String? { clubName ?? merchantName ?? categoryNames.first }
    /// `utils/index/feed-card.js` card tags: blank names and the server's 城市漫步 category dropped, first two kept.
    public var feedCardTags: [String] {
        Array(categoryNames.compactMap { raw -> String? in
            let name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            return name.isEmpty || name == "城市漫步" ? nil : name
        }.prefix(2))
    }
    private static func present(_ raw: String?) -> String? {
        guard let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else { return nil }
        return trimmed
    }
}

private struct ActivitySummaryCategory: Decodable {
    let name: String?
    private enum CodingKeys: String, CodingKey { case categoryName }
    init(from decoder: Decoder) throws {
        guard let c = try? decoder.container(keyedBy: CodingKeys.self),
              let raw = try? c.decode(String.self, forKey: .categoryName),
              !raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { name = nil; return }
        name = raw
    }
}

/// Decode supported server list envelopes, without turning failure into a successful empty list.
public struct ActivityListResponse: Decodable {
    public let rows: [ActivitySummary]
    /// `data.total` (TableDataInfo); nil when absent or malformed.
    public private(set) var total: Int? = nil
    private enum CodingKeys: String, CodingKey { case code, data, rows }
    private struct Page: Decodable {
        let rows: [ActivitySummary]
        let total: Int?
        enum CodingKeys: String, CodingKey { case rows, total }
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            rows = try c.decode([ActivitySummary].self, forKey: .rows)
            total = try? c.decodeIfPresent(Int.self, forKey: .total)
        }
    }
    public init(from decoder:Decoder) throws {
        let c=try decoder.container(keyedBy:CodingKeys.self)
        let code=try c.decode(Int.self,forKey:.code)
        if code == 401 { throw APIError.unauthorized }
        guard code == 200 else { throw APIError.businessCode(code) }
        if c.contains(.data), !(try c.decodeNil(forKey:.data)) {
            let page=try c.decode(Page.self,forKey:.data)
            rows=page.rows; total=page.total
        } else {
            rows=try c.decode([ActivitySummary].self,forKey:.rows)
        }
    }
}
