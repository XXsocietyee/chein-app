import Foundation

/// Backend coordinates are GCJ-02, as documented by Flutter core/util/coord.dart.
/// This module never obtains GPS coordinates or treats a search center as the user's position.
public struct RoamCoordinate: Hashable {
    public let latitude: Double
    public let longitude: Double
    public init?(latitude: Double, longitude: Double) {
        guard latitude.isFinite, longitude.isFinite,
              (-90...90).contains(latitude), (-180...180).contains(longitude) else { return nil }
        self.latitude = latitude; self.longitude = longitude
    }
}

/// An explicitly supplied search center. Supplying one is an integration decision; do not
/// construct it from device location without a separately authorized location workflow.
public struct RoamSearchArea: Hashable {
    public let coordinate: RoamCoordinate
    public let label: String
    public init(coordinate: RoamCoordinate, label: String) {
        self.coordinate = coordinate; self.label = label.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

public enum RoamLayer: String, CaseIterable, Hashable { case places, routes, events, players }
public enum RoamPlaceFilter: String, CaseIterable, Hashable {
    case all, city, merchant
    public func includes(_ place: RoamPlace) -> Bool {
        switch self { case .all: return true; case .city: return place.type == 1; case .merchant: return place.type == 2 }
    }
}
public enum RoamEventFilter: String, CaseIterable, Hashable { case all, activity, topic }

/// Independent, account-scoped facts from the existing nearby read. Neither
/// field grants completion, a coupon, a reward or permission to redeem.
public struct RoamPlaceReadStatus: Equatable {
    public enum Fact: Equatable { case yes, no, unknown }
    public let discovered: Fact
    public let pendingRedemption: Fact
    public init(found: Bool?, pendingRedeem: Bool?) {
        discovered = Self.fact(found); pendingRedemption = Self.fact(pendingRedeem)
    }
    private static func fact(_ value: Bool?) -> Fact {
        switch value {
        case true: return .yes
        case false: return .no
        case nil: return .unknown
        }
    }
}

public struct RoamPlace: Decodable, Equatable, Identifiable {
    public let id: Int
    public let name: String
    public let coordinate: RoamCoordinate?
    public let type: Int
    public let radiusM: Int?
    public let address: String?
    public let description: String?
    /// A String-origin field for merchant display; legacy description decoding remains unchanged.
    public let merchantDescriptionText: String?
    /// Original /roam/pois display fields; absent/malformed values do not invent categories/artwork.
    public let tags: [String]
    public let coverImage: String?
    public let xp: Int?
    public let couponTemplateId: Int?
    public let found: Bool?
    public let pendingRedeem: Bool?
    /// ROAM-r11-3: 1 普通 / 2 精选 / 3 官方合作 / 4 主题路线. Missing or malformed stays nil (drawn as 普通).
    /// MP pages/roam/node-level-style.js:31-34 (`getNodeLevelStyle` rounds and clamps to 1…4).
    public let nodeLevel: Int?
    /// MP `demo === true` only. A missing or non-boolean `demo` is not a demo pin.
    public let isDemoBrowse: Bool
    public var readStatus: RoamPlaceReadStatus { .init(found: found, pendingRedeem: pendingRedeem) }
    public var isSupported: Bool { id > 0 && (type == 1 || type == 2) }
    enum CodingKeys: String, CodingKey { case id, name, lat, lng, type, radiusM, address, description, xp, couponTemplateId, found, pendingRedeem, tags, coverImg, nodeLevel, demo }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(Int.self, forKey: .id) ?? 0
        name = try c.roamText(.name) ?? ""
        coordinate = c.roamCoordinate(latitude: .lat, longitude: .lng)
        type = try c.decodeIfPresent(Int.self, forKey: .type) ?? 1
        radiusM = try c.decodeIfPresent(Int.self, forKey: .radiusM)
        address = try c.roamText(.address); description = try c.roamText(.description)
        merchantDescriptionText = type == 2 ? (try? c.decode(String.self, forKey: .description)) : nil
        let rawTags = (try? c.decode(String.self, forKey: .tags))?.trimmingCharacters(in: .whitespacesAndNewlines)
        tags = rawTags == "null" ? [] : (rawTags ?? "").components(separatedBy: CharacterSet(charactersIn: ",，、;；|").union(.whitespacesAndNewlines)).filter { !$0.isEmpty }
        let cover = (try? c.decode(String.self, forKey: .coverImg))?.trimmingCharacters(in: .whitespacesAndNewlines)
        coverImage = cover?.isEmpty == false && cover != "null" ? cover : nil
        xp = try c.decodeIfPresent(Int.self, forKey: .xp)
        couponTemplateId = try c.decodeIfPresent(Int.self, forKey: .couponTemplateId)
        // Numeric/string truthiness is not part of this Boolean response contract.
        // A malformed optional fact stays unknown without inventing a negative.
        found = try? c.decode(Bool.self, forKey: .found)
        pendingRedeem = try? c.decode(Bool.self, forKey: .pendingRedeem)
        if let level = try? c.decode(Double.self, forKey: .nodeLevel), level.isFinite {
            nodeLevel = max(1, min(4, Int(level.rounded())))
        } else {
            nodeLevel = nil
        }
        isDemoBrowse = (try? c.decode(Bool.self, forKey: .demo)) == true
    }

    /// Dev seed only (`subpackageRoam/data/roam-demo-pois.js`). Callers inject these when `roamDemoPois` is exactly on.
    public static func browseOnlyDemo(id: Int, name: String, coordinate: RoamCoordinate, merchant: Bool, blurb: String, points: Int) -> RoamPlace {
        RoamPlace(demoID: id, name: name, coordinate: coordinate, merchant: merchant, blurb: blurb, points: points)
    }

    private init(demoID: Int, name: String, coordinate: RoamCoordinate, merchant: Bool, blurb: String, points: Int) {
        id = demoID
        self.name = name
        self.coordinate = coordinate
        type = merchant ? 2 : 1
        radiusM = nil
        address = nil
        description = blurb
        merchantDescriptionText = merchant ? blurb : nil
        tags = []
        coverImage = nil
        xp = points
        couponTemplateId = nil
        found = nil
        pendingRedeem = nil
        nodeLevel = nil
        isDemoBrowse = true
    }
}

/// Nearby map nodes are route locations, not city POIs; IDs must never cross those domains.
public struct RoamRouteNode: Decodable, Equatable, Identifiable {
    public let id: Int
    public let addressName: String
    public let coordinate: RoamCoordinate?
    public let topicId: Int?
    public let nodeId: Int?
    public let address: String?
    public let distance: Double?
    /// MP `productType` of the attached topic: 1 城市定向 / 2 自由探索. Missing or malformed stays nil.
    public let productType: Int?
    /// MP `n.picUrl` (pages/roam/index.js:1401): the shop photo; the photo pin only uses a real photo, never a placeholder.
    public let picUrl: String?
    /// MP `matchPlaces` ②③. NearbyNodeVO sends these; a missing or malformed value stays nil and is never invented on device.
    public let namePinyin: String?
    public let nameInitials: String?
    enum CodingKeys: String, CodingKey { case id, addressName, latitude, longitude, topicId, nodeId, address, distance, productType, picUrl, namePinyin, nameInitials }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(Int.self, forKey: .id) ?? 0
        addressName = try c.roamText(.addressName) ?? ""
        coordinate = c.roamCoordinate(latitude: .latitude, longitude: .longitude)
        topicId = try c.decodeIfPresent(Int.self, forKey: .topicId)
        nodeId = try c.decodeIfPresent(Int.self, forKey: .nodeId)
        address = try c.roamText(.address)
        distance = try c.decodeIfPresent(Double.self, forKey: .distance)
        picUrl = (try? c.roamText(.picUrl)) ?? nil
        namePinyin = try? c.roamText(.namePinyin)
        nameInitials = try? c.roamText(.nameInitials)
        if let value = try? c.decode(Int.self, forKey: .productType) {
            productType = value
        } else if let raw = try? c.decode(String.self, forKey: .productType), let value = Int(raw.trimmingCharacters(in: .whitespaces)) {
            productType = value
        } else {
            productType = nil
        }
    }
    /// MP `_fetchNearbyMerchants` (pages/roam/index.js:1394): a shop attached to a topic stays on the
    /// live merchant layer only when that topic is 自由探索 (`productType == 2`); 城市定向 topic shops are dropped.
    public var isLiveMerchantLayerShop: Bool {
        guard let topicId, topicId != 0 else { return true }
        return productType == 2
    }
}

/// A strict public-field whitelist. Retired `hangout` and unknown kinds are excluded by the service.
/// No owner/member IDs, private conversation IDs, invitation codes or member lists are retained.
public struct RoamEvent: Decodable, Equatable, Identifiable {
    public let sourceID: Int
    public let kind: String
    public let title: String
    public let description: String?
    public let coordinate: RoamCoordinate?
    public let addressName: String?
    public let startDate: String?
    public let distance: Double?
    public let productType: Int?
    /// The row's cover as the server sends it (`picUrl`); a missing or malformed value stays nil and never drops the row.
    public let coverImage: String?
    public var id: String { "\(kind)-\(sourceID)" }
    public var isSupported: Bool { sourceID > 0 && (kind == "activity" || kind == "topic") }
    enum CodingKeys: String, CodingKey { case id, kind, title, name, description, latitude, longitude, lat, lng, addressName, startDate, distance, productType, picUrl }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        sourceID = try c.decodeIfPresent(Int.self, forKey: .id) ?? 0
        kind = try c.roamText(.kind) ?? "hangout"
        title = try c.roamText(.title) ?? c.roamText(.name) ?? ""
        description = try c.roamText(.description)
        coordinate = c.roamCoordinate(latitude: .latitude, longitude: .longitude, fallbackLatitude: .lat, fallbackLongitude: .lng)
        addressName = try c.roamText(.addressName); startDate = try c.roamText(.startDate)
        distance = c.roamNumber(.distance)
        productType = try c.decodeIfPresent(Int.self, forKey: .productType)
        coverImage = (try? c.roamText(.picUrl)) ?? nil
    }
}

public struct RoamEvents: Decodable, Equatable {
    public let items: [RoamEvent]
    public let radius: Int?
    public let suggestedRadius: Int?
    public let suggestedCount: Int?
    enum CodingKeys: String, CodingKey { case items, radius, suggestedRadius, suggestedCount }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        items = try c.decodeIfPresent(RoamRows<RoamEvent>.self, forKey: .items)?.values.filter(\.isSupported) ?? []
        radius = try c.decodeIfPresent(Int.self, forKey: .radius)
        suggestedRadius = try c.decodeIfPresent(Int.self, forKey: .suggestedRadius)
        suggestedCount = try c.decodeIfPresent(Int.self, forKey: .suggestedCount)
    }
}

/// Only the source's permitted runner fields are held. Precise server coordinates are reduced
/// to three decimal places defensively before storage; no route, exact-location label or follow link.
public struct RoamPlayer: Decodable, Equatable, Identifiable {
    public let id: Int
    public let nickname: String
    public let approximateCoordinate: RoamCoordinate?
    /// Nil when the server omitted the field. A present value is clamped; it is never invented as 0.
    public let explorePct: Int?
    public let shops: Int?
    public let elapsedSec: Int?
    public var isDisplayable: Bool { id > 0 && approximateCoordinate != nil }
    /// Display strings. Unknown stays "—". A literal zero stays "0" or "0%".
    public static func exploreText(_ value: Int?) -> String { value.map { "\($0)%" } ?? "—" }
    public static func shopsText(_ value: Int?) -> String { value.map(String.init) ?? "—" }
    public static func walkingMinutesText(_ seconds: Int?) -> String { seconds.map { String($0 / 60) } ?? "—" }
    private static func reducePrecision(_ value: Double) -> Double {
        let scaled = value * 1000
        let nearest = scaled.rounded()
        // Preserve already-coarse coordinates despite binary floating point multiplication noise.
        let coarse = abs(scaled - nearest) < 0.00000001 ? nearest : scaled.rounded(.towardZero)
        return coarse / 1000
    }
    enum CodingKeys: String, CodingKey { case memberId, nickname, lat, lng, explorePct, shops, elapsedSec }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(Int.self, forKey: .memberId) ?? 0
        nickname = try c.roamText(.nickname) ?? ""
        if let coordinate = c.roamCoordinate(latitude: .lat, longitude: .lng) {
            approximateCoordinate = RoamCoordinate(latitude: Self.reducePrecision(coordinate.latitude),
                                                   longitude: Self.reducePrecision(coordinate.longitude))
        } else { approximateCoordinate = nil }
        explorePct = try c.decodeIfPresent(Int.self, forKey: .explorePct).map { min(99, max(0, $0)) }
        shops = try c.decodeIfPresent(Int.self, forKey: .shops).map { max(0, $0) }
        elapsedSec = try c.decodeIfPresent(Int.self, forKey: .elapsedSec).map { max(0, $0) }
    }
}

public struct RoamNodeDetail: Decodable, Equatable, Identifiable {
    public var id: Int { poiId }
    public let poiId: Int
    public let name: String
    public let description: String?
    public let coordinate: RoamCoordinate?
    public let radiusM: Int?
    public let nodeLevel: Int?
    public let tags: String?
    public let status: Int?
    public let merchantId: Int?
    public let merchantName: String?
    public let merchantAddress: String?
    public let templateTitle: String?
    public let validationMethod: Int?
    public let completed: Bool
    public let favorited: Bool
    public let canInteract: Bool?
    public let needRedeem: Bool
    /// Present when completing the node grants a merchant coupon (mini-program 完成领券). Display only.
    public let couponId: Int?
    /// pages/play/poi-challenge `_load` (PLAYPOI-2): photo step, quiz (questionName + questionA–D), badge and photo copy.
    public let photoRequired: Bool
    public let questionName: String?
    public let quizOptions: [RoamNodeQuizOption]
    public let badgeCode: String?
    public let photoRequireDesc: String?
    /// ROAM-r11-8: cited quotes (`quotesJson`) and the photo credit (`photoCredit` / `photo_credit` / `credit`),
    /// raw. MP subpackageRoam/nearby/index.js:956-957; parsing in utils/map-layers.js `poiQuotes`, roam-place-map.js `credit`.
    public let quotesJSON: String?
    public let photoCreditRaw: String?
    /// `coverImg` and `galleryJson` (at most six, as MP utils/roam-place-map.js `galleryKeys`), as the server sends them:
    /// a link or a storage key. Missing or malformed is nil or empty, never a decode failure.
    public let coverImage: String?
    public let gallery: [String]
    /// MP roam-place-card `ratingText(averageRating, ratingCount)`: shown only when the average is > 0 and the count,
    /// when present, is > 0. Lenient: a missing or odd value is nil, never a decode failure.
    public let averageRating: Double?
    public let ratingCount: Int?
    public var ratingText: String? {
        guard let averageRating, averageRating.isFinite, averageRating > 0 else { return nil }
        if let ratingCount, ratingCount <= 0 { return nil }
        return String(format: "%.1f", averageRating)
    }
    public var isPublished: Bool { status == 1 }
    /// MP: quiz = validationMethod === 3 && options.length > 0.
    public var isQuiz: Bool { validationMethod == 3 && !quizOptions.isEmpty }
    enum CodingKeys: String, CodingKey {
        case poiId, name, description, lat, lng, radiusM, nodeLevel, tags, status, merchantId
        case merchantName, merchantAddress, templateTitle, validationMethod, completed, favorited, canInteract, needRedeem, couponId
        case photoRequired, questionName, questionA, questionB, questionC, questionD, badgeCode, photoRequireDesc
        case quotesJson, photoCredit, photo_credit, credit
        case coverImg, galleryJson
        case averageRating, ratingCount
    }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        poiId = try c.decode(Int.self, forKey: .poiId)
        guard poiId > 0 else { throw APIError.malformedResponse }
        name = try c.roamText(.name) ?? ""; description = try c.roamText(.description)
        coordinate = c.roamCoordinate(latitude: .lat, longitude: .lng)
        radiusM = try c.decodeIfPresent(Int.self, forKey: .radiusM)
        nodeLevel = try c.decodeIfPresent(Int.self, forKey: .nodeLevel)
        tags = try c.roamText(.tags); status = try c.decodeIfPresent(Int.self, forKey: .status)
        merchantId = try c.decodeIfPresent(Int.self, forKey: .merchantId)
        merchantName = try c.roamText(.merchantName); merchantAddress = try c.roamText(.merchantAddress)
        templateTitle = try c.roamText(.templateTitle)
        validationMethod = try c.decodeIfPresent(Int.self, forKey: .validationMethod)
        completed = (try? c.decode(Bool.self, forKey: .completed)) == true
        favorited = (try? c.decode(Bool.self, forKey: .favorited)) == true
        canInteract = try c.decodeIfPresent(Bool.self, forKey: .canInteract)
        needRedeem = try c.decodeIfPresent(Bool.self, forKey: .needRedeem) ?? false
        couponId = c.roamInteger(.couponId).flatMap { $0 > 0 ? $0 : nil }
        photoRequired = (try? c.decode(Bool.self, forKey: .photoRequired)) ?? ((try? c.decode(Int.self, forKey: .photoRequired)).map { $0 == 1 } ?? false)
        questionName = ((try? c.roamText(.questionName)) ?? nil).flatMap { $0.isEmpty ? nil : $0.replacingOccurrences(of: "?", with: "？") }
        var options: [RoamNodeQuizOption] = []
        for (id, key) in [("A", CodingKeys.questionA), ("B", .questionB), ("C", .questionC), ("D", .questionD)] {
            if let text = (try? c.roamText(key)) ?? nil, !text.isEmpty { options.append(.init(id: id, text: text)) }
        }
        quizOptions = options
        badgeCode = ((try? c.roamText(.badgeCode)) ?? nil).flatMap { $0.isEmpty ? nil : $0 }
        photoRequireDesc = ((try? c.roamText(.photoRequireDesc)) ?? nil).flatMap { $0.isEmpty ? nil : $0 }
        quotesJSON = (try? c.roamText(.quotesJson)) ?? nil
        photoCreditRaw = [CodingKeys.photoCredit, .photo_credit, .credit].lazy
            .compactMap { ((try? c.roamText($0)) ?? nil).flatMap { $0.isEmpty ? nil : $0 } }.first
        coverImage = (try? c.roamText(.coverImg)) ?? nil
        gallery = RoamNodeGallery.keys((try? c.roamText(.galleryJson)) ?? nil)
        averageRating = (try? c.decodeIfPresent(Double.self, forKey: .averageRating)) ?? nil
        ratingCount = c.roamInteger(.ratingCount)
    }
}

/// `galleryJson`: a JSON list of texts, or of objects with `key` or `url`.
enum RoamNodeGallery {
    static let limit = 6

    private struct Item: Decodable {
        let source: String?
        enum CodingKeys: String, CodingKey { case key, url }
        init(from decoder: Decoder) throws {
            if let text = try? decoder.singleValueContainer().decode(String.self) {
                source = Self.clean(text)
            } else if let c = try? decoder.container(keyedBy: CodingKeys.self) {
                let key: String? = Self.clean(try? c.decode(String.self, forKey: .key))
                let url: String? = Self.clean(try? c.decode(String.self, forKey: .url))
                source = key ?? url
            } else {
                source = nil
            }
        }
        private static func clean(_ raw: String?) -> String? {
            guard let text = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
            return text
        }
    }

    static func keys(_ json: String?) -> [String] {
        guard let json, let rows = try? JSONDecoder().decode([Item].self, from: Data(json.utf8)) else { return [] }
        return Array(rows.compactMap { $0.source }.prefix(limit))
    }
}

/// One quiz option on a city node: the server judges by the letter id (A–D), not the text.
public struct RoamNodeQuizOption: Equatable, Sendable {
    public let id: String
    public let text: String
    public init(id: String, text: String) { self.id = id; self.text = text }
}

/// Optional recommendation has no coordinate fields in its verified contract; never make a map pin.
public struct RoamExploreDay: Decodable, Equatable, Identifiable {
    public let id: Int
    public let title: String
    public let subtitle: String
    public let meetingPoint: String
    public let distanceM: Int?
    /// MP `_attachExploreDayCandidate` keeps any positive activity id; an empty title reads 看看自由探索 (wxml:985).
    public var isDisplayable: Bool { id > 0 }
    enum CodingKeys: String, CodingKey { case activityId, title, subtitle, meetingPoint, distanceM }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = c.roamInteger(.activityId) ?? 0
        title = try c.roamText(.title) ?? ""; subtitle = try c.roamText(.subtitle) ?? ""
        meetingPoint = try c.roamText(.meetingPoint) ?? ""
        distanceM = try c.decodeIfPresent(Int.self, forKey: .distanceM)
    }
}

/// `nodeUnavailable`: the city node answered 410 (据点未开放或已下线). It is not retryable.
public enum RoamReadFailure: Error, Equatable { case searchAreaRequired, nodeNotFound, nodeUnavailable }

struct RoamRows<T: Decodable>: Decodable {
    let values: [T]
    init(from decoder: Decoder) throws {
        var c = try decoder.unkeyedContainer()
        var rows: [T] = []
        while !c.isAtEnd {
            let row = try c.superDecoder()
            // Flutter whereType<Map>() skips non-object rows. Object shape errors remain failures.
            guard (try? row.container(keyedBy: RoamAnyKey.self)) != nil else { continue }
            rows.append(try T(from: row))
        }
        values = rows
    }
}
private struct RoamAnyKey: CodingKey {
    var stringValue: String; var intValue: Int?
    init?(stringValue: String) { self.stringValue = stringValue; intValue = nil }
    init?(intValue: Int) { self.intValue = intValue; stringValue = String(intValue) }
}
extension KeyedDecodingContainer {
    func roamText(_ key: Key) throws -> String? {
        guard contains(key), try !decodeNil(forKey: key) else { return nil }
        let value: String
        if let text = try? decode(String.self, forKey: key) { value = text }
        else if let number = try? decode(Int.self, forKey: key) { value = String(number) }
        else { throw APIError.malformedResponse }
        let text = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }
    func roamNumber(_ key: Key) -> Double? {
        if let number = try? decode(Double.self, forKey: key), number.isFinite { return number }
        if let text = try? decode(String.self, forKey: key), let number = Double(text), number.isFinite { return number }
        return nil
    }
    func roamInteger(_ key: Key) -> Int? {
        if let number = try? decode(Int.self, forKey: key) { return number }
        if let text = try? decode(String.self, forKey: key) { return Int(text) }
        return nil
    }
    func roamCoordinate(latitude: Key, longitude: Key, fallbackLatitude: Key? = nil, fallbackLongitude: Key? = nil) -> RoamCoordinate? {
        // Fallback applies only to null/missing primary fields, as in source's `??`, not malformed values.
        let latKey = ((try? decodeNil(forKey: latitude)) == true || !contains(latitude)) ? (fallbackLatitude ?? latitude) : latitude
        let lngKey = ((try? decodeNil(forKey: longitude)) == true || !contains(longitude)) ? (fallbackLongitude ?? longitude) : longitude
        guard let lat = roamNumber(latKey), let lng = roamNumber(lngKey) else { return nil }
        return RoamCoordinate(latitude: lat, longitude: lng)
    }
}

/// Dev-only roam seeds from `subpackageRoam/data/roam-demo-pois.js`.
/// Offsets are metres east / north of the map centre (`P(x, y)` in pages/roam/index.js).
/// Missing `roamDemoPois` must not inject these.
public enum RoamDemoPins {
    public struct Seed: Equatable {
        public let id: Int
        public let merchant: Bool
        public let name: String
        public let east: Double
        public let north: Double
        public let points: Int
        public let blurb: String
    }

    #if DEBUG
    public static let seeds: [Seed] = [
        Seed(id: 108, merchant: true, name: "转角奶茶", east: 35, north: -40, points: 20, blurb: "放学路上总要绕的那家。"),
        Seed(id: 109, merchant: true, name: "巷子面馆", east: -50, north: 25, points: 25, blurb: "老板凌晨四点就开始熬汤。"),
        Seed(id: 110, merchant: true, name: "拐角披萨", east: 20, north: 55, points: 30, blurb: "一整块芝士拉到看不见边。"),
        Seed(id: 101, merchant: true, name: "深夜食堂", east: -40, north: -120, points: 30, blurb: "凌晨两点还亮着灯的那家。"),
        Seed(id: 111, merchant: true, name: "老友烧烤", east: -70, north: -95, points: 20, blurb: "啤酒论箱起卖，老板不劝酒也不劝退。"),
        Seed(id: 102, merchant: false, name: "苏堤小游园", east: -190, north: 20, points: 20, blurb: "傍晚有人在这里遛狗、下棋、发呆。"),
        Seed(id: 103, merchant: false, name: "城西美术馆", east: -320, north: 230, points: 25, blurb: "免费开放的那层，总有学生在临摹。"),
        Seed(id: 104, merchant: false, name: "梧桐口袋公园", east: -130, north: 390, points: 20, blurb: "一小片被高楼夹住的绿。"),
        Seed(id: 105, merchant: true, name: "山丘咖啡", east: 130, north: 480, points: 30, blurb: "巷口第三家。老板记得每个熟客的豆子。"),
        Seed(id: 112, merchant: true, name: "巷角包子", east: 160, north: 460, points: 20, blurb: "皮薄馅大，早上六点就排队。"),
        Seed(id: 106, merchant: false, name: "老钟楼", east: 290, north: 310, points: 25, blurb: "整点还会响。"),
        Seed(id: 107, merchant: true, name: "无早旧书店", east: 150, north: 120, points: 30, blurb: "二手书按气味分类的地方。"),
        Seed(id: 113, merchant: true, name: "老巷炸串", east: 120, north: 145, points: 20, blurb: "油锅从下午响到凌晨。"),
    ]
    #else
    /// Release never injects dev seeds (`roamDemoPois` is forced off there), so ship none.
    public static let seeds: [Seed] = []
    #endif

    public static func places(around center: RoamCoordinate) -> [RoamPlace] {
        let lat = center.latitude
        let metres = 111_320.0
        let lngScale = metres * cos(lat * .pi / 180)
        guard lngScale != 0 else { return [] }
        return seeds.compactMap { seed in
            guard let coordinate = RoamCoordinate(latitude: lat + seed.north / metres, longitude: center.longitude + seed.east / lngScale) else { return nil }
            return RoamPlace.browseOnlyDemo(id: seed.id, name: seed.name, coordinate: coordinate, merchant: seed.merchant, blurb: seed.blurb, points: seed.points)
        }
    }
}

/// `utils/roam-footprint-hint.js`. The highlight is the last point of the latest saved track.
/// An empty revealed set, a missing track, or no unexplored neighbour within 160 m returns nil.
public struct RoamFootprintHint: Equatable {
    public let coordinate: RoamCoordinate
    public static let circleRadiusM = 72.0

    public static func build(records: [RoamHistoryRecord], current: RoamCoordinate, revealedTiles: Set<String>) -> RoamFootprintHint? {
        // `current` is only the validity gate (the map centre). The highlight is the track edge, never this point.
        guard current.latitude.isFinite, current.longitude.isFinite, !revealedTiles.isEmpty else { return nil }
        guard let latest = records.max(by: { $0.ts < $1.ts }), let edge = latest.track.last else { return nil }
        guard hasUnexploredNeighbor(edge, revealed: revealedTiles) else { return nil }
        return RoamFootprintHint(coordinate: edge.coordinate)
    }

    private static func hasUnexploredNeighbor(_ point: RoamHistoryPoint, revealed: Set<String>) -> Bool {
        let dLat = 160.0 / 111_320.0
        let dLng = 160.0 / (111_320.0 * cos(point.lat * .pi / 180))
        let offsets = [(1.0, 0.0), (-1.0, 0.0), (0.0, 1.0), (0.0, -1.0), (1.0, 1.0), (1.0, -1.0), (-1.0, 1.0), (-1.0, -1.0)]
        return offsets.contains { latFactor, lngFactor in
            guard let hash = CityGeohash.encode7(latitude: point.lat + dLat * latFactor, longitude: point.lng + dLng * lngFactor) else { return false }
            return !revealed.contains(hash)
        }
    }
}

/// pages/roam settle `finish.eventErr`. Unknown is not a zero and has no retry.
public enum RoamEventReportMark: Equatable {
    case idle, confirmed, unknown, failed

    public static func classify(_ error: Error) -> RoamEventReportMark {
        if error is CancellationError { return .idle }
        if error is URLError { return .failed }
        if let api = error as? APIError {
            switch api {
            case .httpStatus, .businessCode, .unauthorized: return .failed
            case .malformedResponse, .notConfigured, .invalidConfiguration, .invalidRequest: return .unknown
            }
        }
        return .unknown
    }
}
