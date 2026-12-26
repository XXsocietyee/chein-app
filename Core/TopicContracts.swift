import Foundation

// Strict field whitelist from lib/data/models/topic.dart. No answers, hidden story payload,
// booking intent or play session is decoded by this read-only module.
private struct TopicKey: CodingKey {
    let stringValue: String
    var intValue: Int? { nil }
    init(_ value: String) { stringValue = value }
    init?(stringValue: String) { self.stringValue = stringValue }
    init?(intValue: Int) { return nil }
}
private extension KeyedDecodingContainer where Key == TopicKey {
    func text(_ key: String) -> String? { try? decode(String.self, forKey: TopicKey(key)) }
    func int(_ key: String) -> Int? {
        if let v = try? decode(Int.self, forKey: TopicKey(key)) { return v }
        if let v = text(key) { return Int(v) }
        return nil
    }
    func number(_ key: String) -> Double? { try? decode(Double.self, forKey: TopicKey(key)) }
    /// Topic stop coordinates can arrive as decimal strings from the source API.
    /// Keep this coercion local to coordinates; prices and other numeric facts are unchanged.
    func coordinate(_ key: String) -> Double? {
        let value = number(key) ?? text(key).flatMap { Double($0.trimmingCharacters(in: .whitespacesAndNewlines)) }
        return value.flatMap { $0.isFinite ? $0 : nil }
    }
    func money(_ key: String) -> Decimal? { try? decode(Decimal.self, forKey: TopicKey(key)) }
    /// MP wave2 5b29f5a7 `topicLikeFlag`: the first of isLike / isLiked / liked that is present and not null or "";
    /// true or 1 is liked, anything else is not. None present → unknown (nil).
    func likeFlag() -> Bool? {
        for key in ["isLike", "isLiked", "liked"] {
            let k = TopicKey(key)
            guard contains(k), (try? decodeNil(forKey: k)) != true else { continue }
            if let b = try? decode(Bool.self, forKey: k) { return b }
            if let n = try? decode(Double.self, forKey: k) { return n == 1 }
            if let t = try? decode(String.self, forKey: k) {
                let trimmed = t.trimmingCharacters(in: .whitespaces)
                if trimmed.isEmpty { continue }
                return Double(trimmed) == 1
            }
            return false
        }
        return nil
    }
    func flag(_ key: String) -> Bool {
        if let b = try? decode(Bool.self, forKey: TopicKey(key)) { return b }
        return (try? decode(Int.self, forKey: TopicKey(key))) == 1
    }
    func list<T: Decodable>(_ key: String) throws -> [T] {
        try decodeIfPresent([T].self, forKey: TopicKey(key)) ?? []
    }
    func images(_ key: String) -> [String] {
        (text(key) ?? "").split(whereSeparator: { $0 == "," || $0 == ";" })
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
    }
}

public struct TopicSummary: Decodable, Equatable, Identifiable {
    public let id: Int
    public let name: String
    public let imageURL: String?
    public let introduction: String?
    public let minimumAmount: Decimal?
    public let startDate: String?
    public let addressName: String?
    public let isRecommend: Int
    public let betaFlag: Int
    public let isLike: Int
    public let likeCount: Int
    public let locationCount: Int?
    /// Optional source classification only; never inferred from category IDs or other topic fields.
    public let categoryNames: [String]
    public let clubName: String?
    public let merchantName: String?
    /// Present only when the payload sends a non-empty label. The home page does not invent one.
    public let statusLabel: String?
    public let productType: Int?
    /// MP index.js:803 `signupCount || enrollCount || joinCount || signUpCount` (编辑精选 「N 人已报名」). Nil when absent or zero.
    public let signupCount: Int?
    /// MP wave2 (cc2e9485/898094d2) `/api/topic/list` discovery facts for the 首页 chips and stats line.
    public let feedFacts: HomeTopicFeedFacts
    /// Club that owns the theme (`clubId`); nil when absent or 0.
    public let clubID: Int?
    /// Server mark `clubMemberOnly` (1 = only the club's members see it, 0 = public); nil when not sent, never 0.
    public let clubMemberOnly: Int?
    /// `api/topic/list` and `api/topic/like_list` rows (`PublicTopicListVO`): `timezone`, `startAtUtc`, `endAtUtc`.
    /// The place's zone and UTC moments (`timezone`, `…AtUtc`); empty from an older server. See `PlaceTimeFields`.
    public private(set) var placeTime: PlaceTimeFields = .empty
    public var favoriteCategoryText: String? {
        categoryNames.isEmpty ? nil : categoryNames.joined(separator: " · ")
    }
    /// MP `feed-card.js` `feedTags` (topic list): category names except the 城市漫步 wire category, at most two.
    public var topicListFeedTags: [String] {
        Array(categoryNames.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty && $0 != "城市漫步" }.prefix(2))
    }
    private struct CategoryLabel: Decodable {
        let categoryName: String?
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: TopicKey.self)
            categoryName = c.text("categoryName")
        }
    }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: TopicKey.self)
        id = c.int("id") ?? 0
        guard id > 0 else { throw APIError.malformedResponse }
        name = c.text("name") ?? ""
        // `imgUrl` / `imgArr` may be a comma-joined list; the card shows the first picture.
        imageURL = c.images("imgUrl").first ?? c.images("imgArr").first ?? c.images("picUrl").first
        introduction = c.text("description") ?? c.text("subtitle") ?? c.text("introduction")
        minimumAmount = c.money("minAmout")
        startDate = c.text("startDate") ?? c.text("start_date")
        addressName = c.text("addressName")
        isRecommend = c.int("isRecommend") ?? 0
        betaFlag = c.int("betaFlag") ?? 0
        isLike = c.int("isLike") ?? 0
        likeCount = c.int("likeNum") ?? 0
        locationCount = c.int("locationCount").flatMap { $0 >= 0 ? $0 : nil }
        let categories = (try? c.decodeIfPresent([CategoryLabel?].self, forKey: TopicKey("sysCategoryList"))) ?? []
        categoryNames = categories.compactMap { category in
            guard let name = category?.categoryName,
                  !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
            return name
        }
        clubName = Self.present(c.text("clubName"))
        merchantName = Self.present(c.text("merchantName"))
        statusLabel = Self.present(c.text("statusLabel"))
        productType = c.int("productType")
        clubID = c.int("clubId").flatMap { $0 > 0 ? $0 : nil }
        clubMemberOnly = c.int("clubMemberOnly")
        placeTime = PlaceTimeFields(lenient: decoder)
        signupCount = [c.int("signupCount"), c.int("enrollCount"), c.int("joinCount"), c.int("signUpCount")]
            .compactMap { $0 }.first { $0 > 0 }
        let difficulty = c.text("difficulty") ?? c.int("difficulty").map(String.init)
        let tier = c.text("tier") ?? c.int("tier").map(String.init)
        let level = c.text("difficultyLevel") ?? c.int("difficultyLevel").map(String.init)
        let solo = (try? c.decode(Bool.self, forKey: TopicKey("soloPlayable"))) ?? (c.int("soloPlayable").map { $0 == 1 })
        feedFacts = HomeTopicFeedFacts(
            subtitle: c.text("subtitle"), address: c.text("address"), cityName: c.text("cityName"), city: c.text("city"),
            cityCode: c.text("cityCode") ?? c.int("cityCode").map(String.init), tierRaw: difficulty ?? tier ?? level,
            soloPlayable: solo == true, selfPlay: c.int("selfPlay"), minPeople: c.int("minPeople"),
            totalTimeSeconds: c.number("totalTime") ?? c.text("totalTime").flatMap(Double.init),
            mileage: c.number("mileage") ?? c.number("totalMileage"),
            averageRating: c.number("averageRating") ?? c.number("avgRating") ?? c.number("rating"),
            ratingTotal: c.int("ratingTotal"))
    }
    public var clubLabel: String? { clubName ?? merchantName ?? categoryNames.first }
    private static func present(_ raw: String?) -> String? {
        guard let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else { return nil }
        return trimmed
    }
}

/// MP wave2 pages/index/index.js (295-345, 1087-1105): the topic facts behind 首页 chips, local search and the stats line.
public struct HomeTopicFeedFacts: Equatable, Sendable {
    public let subtitle: String?, address: String?, cityName: String?, city: String?, cityCode: String?
    public let tierRaw: String?
    public let soloPlayable: Bool
    public let selfPlay: Int?, minPeople: Int?
    public let totalTimeSeconds: Double?, mileage: Double?, averageRating: Double?
    /// How many ratings `averageRating` stands on; nil when not sent.
    public let ratingTotal: Int?

    /// `★轻松漫游` / `★★电影剧情` / `★★★深度推理` from difficulty | tier | difficultyLevel, else from the subtitle.
    public var tierLabel: String? {
        let raw = (tierRaw ?? "").trimmingCharacters(in: .whitespaces).lowercased()
        if ["1", "light", "easy"].contains(raw) || raw.contains("轻松") { return "★轻松漫游" }
        if ["2", "movie", "medium"].contains(raw) || raw.contains("电影") { return "★★电影剧情" }
        if ["3", "hardcore", "hard"].contains(raw) || raw.contains("深度") || raw.contains("硬核") { return "★★★深度推理" }
        let sub = subtitle ?? ""
        if sub.contains("★★★") || sub.contains("深度推理") { return "★★★深度推理" }
        if sub.contains("★★") || sub.contains("电影剧情") { return "★★电影剧情" }
        if sub.contains("★") || sub.contains("轻松漫游") { return "★轻松漫游" }
        return nil
    }

    /// `{time} · {km} · {tier} · ★{rating}`; each part only when known.
    public var statsLine: String? {
        var parts: [String] = []
        if let t = totalTimeSeconds, t.isFinite, t > 0 {
            if t >= 3600 {
                let hours = (t / 1800).rounded() / 2
                parts.append((hours == hours.rounded() ? String(Int(hours)) : String(hours)) + "h")
            } else { parts.append(String(max(15, Int((t / 60).rounded()))) + "min") }
        }
        if let m = mileage, m.isFinite, m > 0 {
            let km = m > 50 ? m / 1000 : m
            parts.append(String(format: "%.1fkm", km))
        }
        if let tier = tierLabel { parts.append(tier) }
        if let r = averageRating, r.isFinite, r > 0 { parts.append(String(format: "★%.1f", r)) }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}

/// MP wave2 首页 chips (single select). Raw values are the MP keys.
public enum HomeTopicChip: String, CaseIterable, Sendable {
    case all, light, movie, hardcore, solo, shanghai
    /// Verbatim MP chip labels.
    public var label: String {
        switch self {
        case .all: return "全部"; case .light: return "★轻松漫游"; case .movie: return "★★电影剧情"
        case .hardcore: return "★★★深度推理"; case .solo: return "单人首选"; case .shanghai: return "上海"
        }
    }
    /// MP `_filterTopicFeed`: the query is a substring of the lowercased haystack; then the chip rule.
    public func matches(_ topic: TopicSummary, query: String = "") -> Bool {
        let f = topic.feedFacts
        let tier = f.tierLabel ?? ""
        let hay = ([topic.name, f.subtitle, topic.addressName, f.address, f.cityName, f.city, f.cityCode, topic.categoryNames.joined(separator: " "), tier]
            .compactMap { $0 }.joined(separator: " ")).lowercased()
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if !q.isEmpty, !hay.contains(q) { return false }
        switch self {
        case .all: return true
        case .light: return tier.contains("轻松") || hay.contains("漫游")
        case .movie: return tier.contains("电影") || hay.contains("剧情")
        case .hardcore: return tier.contains("深度") || hay.contains("推理")
        case .solo: return f.soloPlayable || f.selfPlay == 1 || f.minPeople == 1 || hay.contains("单人")
        case .shanghai: return ["310100", "shanghai", "sh"].contains((f.cityCode ?? "").lowercased()) || hay.contains("上海")
        }
    }
}

public struct TopicTemplate: Decodable, Equatable, Identifiable {
    public let id: Int
    public let title: String
    public let imageURL: String?
    public let players: String?
    public let duration: Int?
    public let difficulty: String?
    public let validationMethod: Int?
    public let validationMethodText: String?
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: TopicKey.self)
        id = c.int("id") ?? 0
        guard id > 0 else { throw APIError.malformedResponse }
        title = c.text("title") ?? ""
        imageURL = c.text("imgUrl")
        players = c.text("players")
        duration = c.int("duration")
        difficulty = c.text("difficulty")
        validationMethod = c.int("validationMethod")
        validationMethodText = c.text("validationMethodStr")
    }
}

public struct TopicMerchant: Decodable, Equatable {
    public let memberID: Int
    public let name: String
    public let businessTime: String?
    public let imageURL: String?
    /// Shop gift from `mmsMerchant.derivativeBenefits`. Blank stays nil. This is display, not a claim.
    public let derivativeBenefits: String?
    /// R7-PC-B1-6 (MP pages/topic/utils/topic-motion.js:178-200): `mmsMerchant.id` (0 when absent), `slogan`, `coverImage`.
    public let merchantID: Int
    public let slogan: String?
    public let coverImage: String?
    /// `mmsMerchant.description` / `logo`. Blank stays nil. Cover falls through to the signup photo, then the logo.
    public let shopDescription: String?
    public let logo: String?
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: TopicKey.self)
        let merchant = try? c.nestedContainer(keyedBy: TopicKey.self, forKey: TopicKey("mmsMerchant"))
        merchantID = merchant?.int("id") ?? 0
        slogan = merchant?.text("slogan").flatMap { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : $0 }
        coverImage = merchant?.text("coverImage").flatMap { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : $0 }
        shopDescription = merchant?.text("description").flatMap { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : $0 }
        logo = merchant?.text("logo").flatMap { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : $0 }
        memberID = c.int("memberId") ?? 0
        name = merchant?.text("name") ?? c.text("name") ?? ""
        businessTime = merchant?.text("businessTime") ?? c.text("businessTime")
        imageURL = c.images("picUrl").first
        let raw = merchant?.text("derivativeBenefits")?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        derivativeBenefits = raw.isEmpty ? nil : raw
    }
}

public struct TopicNode: Decodable, Equatable, Identifiable {
    public let id: Int
    public let name: String
    public let description: String?
    public let address: String?
    public let latitude: Double?
    public let longitude: Double?
    public let businessTime: String?
    public let images: [String]
    public let template: TopicTemplate?
    public let merchants: [TopicMerchant]
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: TopicKey.self)
        id = c.int("id") ?? 0
        guard id > 0 else { throw APIError.malformedResponse }
        name = c.text("name") ?? c.text("nodeName") ?? ""
        description = c.text("description")
        address = c.text("address")
        latitude = c.coordinate("latitude")
        longitude = c.coordinate("longitude")
        businessTime = c.text("businessTime")
        images = c.images("imgUrl")
        template = try c.decodeIfPresent(TopicTemplate.self, forKey: TopicKey("cmsMemberTemplate"))
        merchants = try c.list("registrationMerchantList")
    }
    /// First stop merchant's 到店礼. Later merchants on the same stop do not count.
    public var shopGift: String? { merchants.first?.derivativeBenefits }
}

public struct TopicChapter: Decodable, Equatable, Identifiable {
    public let id: Int
    public let title: String
    public let description: String?
    /// Source `total_time` as sent: **seconds** (cms_topic_chapter; MP `pages/topic/utils/chapter-cards.js`).
    /// It was read as minutes before port P3 (C9), which showed chapter durations 60× too large.
    /// Display goes through `TopicChapterCards.minutes(_:)`, which rounds to minutes.
    public let totalTimeSeconds: Int?
    /// Raw `img_arr`: comma-separated, a JSON array string, or an array. Cards use the first entry.
    public let imageSources: [String]
    /// Server-counted games in this chapter; nil when omitted.
    public let templateCount: Int?
    public let sortID: Int?
    /// True only when the payload says `locked === true`.
    public let locked: Bool
    public let nodes: [TopicNode]
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: TopicKey.self)
        id = c.int("id") ?? 0
        guard id > 0 else { throw APIError.malformedResponse }
        title = c.text("title") ?? c.text("name") ?? ""
        description = c.text("description")
        totalTimeSeconds = c.int("totalTime")
        if let list = try? c.decode([String].self, forKey: TopicKey("imgArr")) {
            imageSources = list.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        } else {
            imageSources = TopicChapterCards.imageList(c.text("imgArr"))
        }
        templateCount = c.int("templateCount")
        sortID = c.int("sortId")
        locked = (try? c.decode(Bool.self, forKey: TopicKey("locked"))) == true
        nodes = try c.list("nodes")
    }
}

public struct TopicRegistrant: Decodable, Equatable {
    public let memberID: Int
    public let nickname: String
    public let avatar: String?
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: TopicKey.self)
        memberID = c.int("memberId") ?? 0
        nickname = c.text("nickname") ?? ""
        avatar = c.text("avatar")
    }
}

public struct TopicTicket: Decodable, Equatable, Identifiable {
    public let id: Int
    public let name: String
    public let startTime: String?
    public let endTime: String?
    public let meetingPoint: String?
    public let refundRule: String?
    public let price: Decimal?
    public let remaining: Int?
    public let totalInventory: Int
    /// People who share one ticket (`teamSize`, else `maxPeople`; MP `topic-motion.js buyOptions`). Nil when omitted.
    public let teamSize: Int?
    /// The place's zone and UTC moments (`timezone`, `…AtUtc`); empty from an older server. See `PlaceTimeFields`.
    public private(set) var placeTime: PlaceTimeFields = .empty
    public let registrants: [TopicRegistrant]
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: TopicKey.self)
        id = c.int("id") ?? 0
        guard id > 0 else { throw APIError.malformedResponse }
        name = c.text("name") ?? ""
        startTime = c.text("startTime")
        endTime = c.text("endTime")
        meetingPoint = c.text("meetingPoint")
        refundRule = c.text("refundRule")
        placeTime = PlaceTimeFields(lenient: decoder)
        price = c.money("price")
        remaining = c.int("remainingInventory").map { min(2147483647, max(0, $0)) }
        totalInventory = c.int("totalInventory") ?? 0
        teamSize = (c.int("teamSize").flatMap { $0 > 0 ? $0 : nil }) ?? (c.int("maxPeople").flatMap { $0 > 0 ? $0 : nil })
        registrants = try c.list("cmsRegistrationList")
    }
    /// Null remaining inventory is unknown, not sold out. A literal zero is sold out.
    public var inventoryIsUnknown: Bool { remaining == nil }
    public var isSoldOut: Bool { remaining.map { $0 <= 0 } ?? false }
}

public struct TopicComment: Decodable, Equatable {
    public let memberNickname: String
    public let createTime: String
    public let rating: Int
    public let contents: String
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: TopicKey.self)
        memberNickname = c.text("memberNickname") ?? ""
        createTime = c.text("createTime") ?? ""
        rating = c.int("rating") ?? 0
        contents = c.text("contents") ?? ""
    }
}

/// The server's topic activity shelf is a summary, never registration or access proof.
public struct TopicActivitySummary: Decodable, Equatable, Identifiable {
    public let id: Int
    public let name: String
    public let imageURL: String?
    public let addressName: String?
    public let startDate: String?
    public let endDate: String?
    /// `api/topic/info-to-user` `activityList[]` (`PublicActivitySummaryVO`): `timezone`, `startAtUtc`, `endAtUtc`.
    /// The place's zone and UTC moments (`timezone`, `…AtUtc`); empty from an older server. See `PlaceTimeFields`.
    public private(set) var placeTime: PlaceTimeFields = .empty
    private enum CodingKeys: String, CodingKey { case id, name, imgUrl, addressName, startDate, endDate }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(Int.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        guard id > 0, !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw APIError.malformedResponse }
        imageURL = try c.decodeIfPresent(String.self, forKey: .imgUrl)
        addressName = try c.decodeIfPresent(String.self, forKey: .addressName)
        startDate = try c.decodeIfPresent(String.self, forKey: .startDate)
        endDate = try c.decodeIfPresent(String.self, forKey: .endDate)
        placeTime = PlaceTimeFields(lenient: decoder)
    }
}

public struct TopicDetail: Decodable, Equatable, Identifiable {
    /// Fresh source evidence stays separate from display defaults; unavailable proof stays nil.
    public let publisherAuthoritySource: PublisherTopicAuthoritySource?
    public let categoryNames: [String]
    public let id: Int
    public let name: String
    public let introduction: String?
    public let subtitle: String?
    public let imageURL: String?
    public let images: [String]
    public let clubName: String?
    public let averageRating: Double?
    public let totalTimeSeconds: Int?
    public let startDate: String?
    public let endDate: String?
    /// PC-B-1-3: sale deadline (`saleEndAt`, backend `assertFreeTopicOpen`); nil falls back to `endDate`.
    public let saleEndAt: String?
    public let totalMileage: Double?
    /// c1-P1-3: easy / medium / hard from `api/topic/info-to-user` (additive; nil on old servers).
    public let difficulty: String?
    public let audioURL: String?
    public let audioDuration: Int?
    /// Authoritative full-route total; absent is unknown, never a visible-node count.
    public let locationCount: Int?
    public let templateCount: Int
    public let productType: Int
    public let perkSellableCapacity: Int?
    public let lifecycle: Int?
    public let selfPlay: Int?
    public let selfPlayPrice: Decimal?
    /// Server `platformPassCovered`. Missing stays false: this order is not treated as ¥0.
    public let platformPassCovered: Bool
    /// Server `platformPassIncluded`: a pass opens this route, whether or not this member has one. Missing means false.
    public let platformPassIncluded: Bool
    /// Server `contactlessStart`: this member can start now without name and phone. Missing means false.
    public let contactlessStart: Bool
    public let merchantCount: Int?
    public let isOwner: Bool
    /// `contentPublisherName`, else `clubName`. Avatar only for a MEMBER publisher (`umsMember.avatar`).
    public let publisher: TopicPublisher?
    public let contentPublisherType: String?
    /// Source `userStatus` / `status` / `rejectReason` for the owner review chip. Nil stays unknown.
    public let userStatus: Int?
    /// The viewer's 收藏 state from the detail payload (MP wave2 5b29f5a7); nil = the payload did not say.
    public let likedFlag: Bool?
    public let status: Int?
    public let rejectReason: String?
    public let betaFlag: Int
    /// Source `publishMode` (`ai_simple` marks generated content for the AIGC label). Absent stays nil.
    public let publishMode: String?
    public let merchantClosed: Bool
    /// Source venue `名称（地址）`, finish medal, completion coupon, club and comment count (topic/index extras).
    public let addressName: String?
    public let finishMedalName: String?
    public let finishMedalImage: String?
    public let completeRewardCouponID: Int?
    public let clubID: Int?
    public let commentCount: Int?
    public let storyLocked: Bool
    public let totalChapterCount: Int
    public let unlockedChapterCount: Int?
    public let isSignUp: Bool
    public let chapters: [TopicChapter]
    public let tickets: [TopicTicket]
    public let comments: [TopicComment]
    /// Validated display snapshot; legacy fields above remain source-compatible.
    public let reviews: TopicReviews
    /// Nil means omitted/unknown; an empty array means the server returned no sessions.
    public let activities: [TopicActivitySummary]?
    /// Route 「人物」 column. Nil when the topic has no cast.
    public let castConfig: CastConfig?
    /// R7-PC-B1-12: topic owner `memberId`, used only to match the marketing-consent offer
    /// (MP pages/topic/index/index.js:2083-2139 `consentOwnerId`; utils/marketing-consent-entry.js:24-41). Not shown.
    public let ownerMemberID: Int?
    /// The place's zone and UTC moments (`timezone`, `…AtUtc`); empty from an older server. See `PlaceTimeFields`.
    public private(set) var placeTime: PlaceTimeFields = .empty
    public init(from decoder: Decoder) throws {
        publisherAuthoritySource = try? PublisherTopicAuthoritySource(from: decoder)
        let c = try decoder.container(keyedBy: TopicKey.self)
        ownerMemberID = c.int("memberId").flatMap { $0 > 0 ? $0 : nil }
        placeTime = PlaceTimeFields(lenient: decoder)
        let categories: [TopicCategoryRecord] = try c.list("sysCategoryList")
        // core-green r3 run 13: a whitespace-only name is blank, as in TopicSummary (no empty category chip).
        categoryNames = categories.compactMap(\.categoryName).filter {
            !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        // The public topic screen omits person attribution. Collaborators are not
        // the creator; their separate publisher-review evidence remains intact.
        id = c.int("id") ?? 0
        guard id > 0 else { throw APIError.malformedResponse }
        name = c.text("name") ?? ""
        introduction = c.text("description") ?? c.text("subtitle") ?? c.text("introduction")
        subtitle = c.text("subtitle")
        images = c.images("imgArr")
        imageURL = c.images("imgUrl").first ?? images.first ?? c.images("picUrl").first
        clubName = c.text("clubName")
        publishMode = c.text("publishMode")
        averageRating = c.number("averageRating")
        totalTimeSeconds = c.int("totalTime")
        startDate = c.text("startDate") ?? c.text("start_date")
        endDate = c.text("endDate")
        saleEndAt = c.text("saleEndAt")
        totalMileage = c.number("totalMileage")
        difficulty = c.text("difficulty").flatMap { ["easy", "medium", "hard"].contains($0.lowercased()) ? $0.lowercased() : nil }
        audioURL = c.text("audioUrl")
        audioDuration = c.int("audioDuration")
        locationCount = c.int("locationCount").flatMap { $0 >= 0 ? $0 : nil }
        templateCount = c.int("templateCount") ?? 0
        productType = c.int("productType") ?? 0
        perkSellableCapacity = c.int("perkSellableCapacity")
        lifecycle = c.int("lifecycle")
        selfPlay = c.int("selfPlay")
        selfPlayPrice = c.money("selfPlayPrice")
        platformPassCovered = c.flag("platformPassCovered")
        platformPassIncluded = c.flag("platformPassIncluded")
        contactlessStart = c.flag("contactlessStart")
        merchantCount = c.int("registrationMerchantCount")
        isOwner = c.flag("isOwner")
        contentPublisherType = c.text("contentPublisherType")
        let publisherName = (c.text("contentPublisherName") ?? c.text("clubName"))?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let publisherName, !publisherName.isEmpty {
            let member = (try? c.decodeIfPresent(TopicPublisherMember.self, forKey: TopicKey("umsMember"))) ?? nil
            let avatar = contentPublisherType == "MEMBER" ? member?.avatar?.trimmingCharacters(in: .whitespacesAndNewlines) : nil
            publisher = TopicPublisher(name: publisherName, avatar: (avatar?.isEmpty == false) ? avatar : nil)
        } else { publisher = nil }
        userStatus = c.int("userStatus")
        likedFlag = c.likeFlag()
        status = c.int("status")
        rejectReason = c.text("rejectReason")
        betaFlag = c.int("betaFlag") ?? 0
        merchantClosed = (try? c.decode(Bool.self, forKey: TopicKey("merchantClosed"))) == true
        addressName = c.text("addressName")
        finishMedalName = c.text("finishMedalName"); finishMedalImage = c.text("finishMedalImg")
        completeRewardCouponID = c.int("completeRewardCouponId").flatMap { $0 > 0 ? $0 : nil }
        clubID = c.int("clubId").flatMap { $0 > 0 ? $0 : nil }
        commentCount = c.int("commentCount").flatMap { $0 >= 0 ? $0 : nil }
        storyLocked = c.flag("storyLocked")
        totalChapterCount = c.int("totalChapterCount") ?? 0
        unlockedChapterCount = c.int("unlockedChapterCount")
        isSignUp = c.flag("isSignUp")
        chapters = try c.list("chaptersList")
        tickets = try c.list("omsTicketList")
        comments = try c.list("commentList")
        reviews = try TopicReviews(from: decoder)
        activities = try c.decodeIfPresent([TopicActivitySummary].self, forKey: TopicKey("activityList"))
        if let activities, Set(activities.map(\.id)).count != activities.count { throw APIError.malformedResponse }
        if let raw = try c.decodeIfPresent(PlayWireValue.self, forKey: TopicKey("castConfig")) {
            castConfig = CastConfig(raw: raw)
        } else { castConfig = nil }
    }
}

public struct TopicPublisher: Equatable, Sendable {
    public let name: String
    public let avatar: String?
    public init(name: String, avatar: String?) { self.name = name; self.avatar = avatar }
}
private struct TopicPublisherMember: Decodable { let avatar: String? }

public extension TopicDetail {
    /// MP wave2 8a7e1589 `canReportTopic`: not the owner, and public (`status == 1 && userStatus == 1`).
    /// The viewer-is-author check (`memberId == me`) is applied by the safety menu.
    var reportableTopic: Bool { !isOwner && status == 1 && userStatus == 1 }
    /// pages/topic/index/index.js `ownerStateText`. Empty when the viewer is not the owner or the topic is public (`userStatus == 1`).
    var ownerReviewLabel: String? {
        guard isOwner, userStatus != 1 else { return nil }
        if status == 2 { return "未通过" }
        if status == 0 || rejectReason?.contains("内容安全") == true { return "审核中" }
        return "已下架"
    }
}

public enum TopicAvailability: String, Equatable {
    case purchased, recruiting, pricing, merchantClosed, selfPlay, sessions
}
public extension TopicDetail {
    var lockedChapterCount: Int {
        let unlocked = max(0, unlockedChapterCount ?? chapters.count)
        // Clamp malformed negative values and avoid subtraction overflow.
        return totalChapterCount > unlocked ? totalChapterCount - unlocked : 0
    }
    var showStoryPaywall: Bool { storyLocked && lockedChapterCount > 0 }
    /// QA-207 (MP pages/topic/index story cards): without a ticket only server-unlocked chapters are readable,
    /// i.e. a chapter not flagged `locked` and, while `storyLocked`, inside `unlockedChapterCount`.
    func chapterReadable(at index: Int) -> Bool {
        guard chapters.indices.contains(index) else { return false }
        if isSignUp { return true }
        if chapters[index].locked { return false }
        return !storyLocked || index < max(0, unlockedChapterCount ?? chapters.count)
    }
    /// Purchased state takes priority. Merchant-closed notice is separately visible even here.
    var availability: TopicAvailability {
        if isSignUp { return .purchased }
        if lifecycle == 1 { return .recruiting }
        if lifecycle == 2 { return .pricing }
        if merchantClosed { return .merchantClosed }
        return selfPlay == 1 ? .selfPlay : .sessions
    }
    var canOfferPurchase: Bool { !merchantClosed && !isSignUp && lifecycle != 1 && lifecycle != 2 }
}

private struct TopicCategoryRecord: Decodable { let categoryName: String? }
