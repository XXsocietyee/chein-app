import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Only public read routes. No GPS acquisition, financial writes, or play-state reads.
public struct HomeFeedService {
    private let configuration: APIConfiguration
    private let transport: any HTTPTransport
    private let discovery: DiscoveryService
    private let topics: TopicService
    private let reads = InFlightReadCoalescer<InFlightHTTPBody>()
    public init(configuration: APIConfiguration, transport: any HTTPTransport) {
        self.configuration = configuration; self.transport = transport
        discovery = DiscoveryService(configuration: configuration, transport: transport)
        topics = TopicService(configuration: configuration, transport: transport)
    }
    public func banners(token: String?) async throws -> [DiscoveryBanner] { try await discovery.banners(token: token) }
    public func categories(token: String?) async throws -> [DiscoveryCategory] { try await discovery.categories(token: token) }
    public func page(query: HomeFeedQuery, number: Int, token: String?) async throws -> HomeFeedPage {
        guard number > 0, (1...100).contains(query.pageSize), query.categoryID.map({ $0 > 0 }) ?? true else { throw APIError.invalidRequest }
        let keyword = query.keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        let category = query.categoryID.map(String.init)
        let items: [HomeFeedItem]
        let total: Int?
        switch query.kind {
        case .topics:
            let page = try await topics.list(query: TopicQuery(keyword: keyword.isEmpty ? nil : keyword, categoryID: category, pageSize: query.pageSize, sortType: "1"), pageNumber: number, token: token)
            items = page.rows.map(HomeFeedItem.topic); total = page.total
        case .activities:
            // MP index.js:1364-1377: 活动 stream lists open activities (`status:1`) in `sort_type:1` order.
            var fields = ["is_my": "0", "status": "1", "sort_type": "1", "pageNum": String(number), "pageSize": String(query.pageSize)]
            if !keyword.isEmpty { fields["keyword"] = keyword }
            if let category { fields["category_id"] = category }
            let list = try await activityList(fields: fields, token: token)
            items = list.rows.map(HomeFeedItem.activity); total = list.total
        }
        return HomeFeedPage(items: items, number: number, size: query.pageSize, total: total)
    }
    /// The 首页 city ("上海", without 市) for the `section` reads made inside `$homeCity.withValue`. Nil, as for every
    /// other screen that reads these sections: the platform list and the open activities.
    @TaskLocal public static var homeCity: String?
    /// MP utils/index/home-city-lists.js: one pool of the city's themes; 推荐主题 are its five best rated, 附近 its first.
    static let cityPoolSize = 30
    static let recommendedCount = 5
    static let nearbyCount = 4

    public func section(_ section: HomeFeedSection, token: String?) async throws -> [HomeFeedItem] {
        if section != .upcoming, let city = Self.homeCity?.trimmingCharacters(in: .whitespacesAndNewlines), !city.isEmpty {
            let pool = try await cityTopics(city, token: token)
            if section == .nearby { return pool.prefix(Self.nearbyCount).map(HomeFeedItem.topic) }
            if !pool.isEmpty { return Self.topRated(pool).map(HomeFeedItem.topic) }
            // A city without themes: the platform list below.
        }
        switch section {
        case .recommended:
            return try await topics.list(query: TopicQuery(recommend: true, pageSize: 5), token: token).rows.map(HomeFeedItem.topic)
        case .nearby:
            // Source's no-GPS fallback is time ordering; do not claim distance/proximity.
            return try await activities(fields: ["is_my": "0", "sort_type": "2", "pageNum": "1", "pageSize": "4"], token: token).map(HomeFeedItem.activity)
        case .upcoming:
            // MP index.js:773-779: 即将上线 = `is_my:2, status:2, sort_type:2`, four rows.
            return try await activities(fields: ["is_my": "2", "status": "2", "sort_type": "2", "pageNum": "1", "pageSize": "4"], token: token).map(HomeFeedItem.activity)
        }
    }
    /// Best rating first; themes without a rating (nil or 0) last. Equal ratings keep the order of the server.
    static func topRated(_ topics: [TopicSummary]) -> [TopicSummary] {
        func rating(_ topic: TopicSummary) -> Double {
            guard let value = topic.feedFacts.averageRating, value.isFinite else { return 0 }
            return max(0, value)
        }
        return topics.enumerated()
            .sorted { (rating($0.element), -$0.offset) > (rating($1.element), -$1.offset) }
            .prefix(recommendedCount).map(\.element)
    }
    /// Both city sections send this same read, so together they cost one request (`reads`).
    private func cityTopics(_ city: String, token: String?) async throws -> [TopicSummary] {
        let fields = ["is_my": "0", "city_keyword": city, "pageNum": "1", "pageSize": String(Self.cityPoolSize)]
        let data = try await list("api/topic/list", fields: fields, token: token)
        do { return try await PlayerFeedJSON.perform { try JSONDecoder().decode(HomeCityTopics.self, from: data) }.rows }
        catch let error as APIError { throw error }
        catch { throw APIError.malformedResponse }
    }
    private func activities(fields: [String: String], token: String?) async throws -> [ActivitySummary] {
        try await activityList(fields: fields, token: token).rows
    }
    private func list(_ path: String, fields: [String: String], token: String?) async throws -> Data {
        let key = InFlightReadKey.fields(method: "POST", path: path, fields: fields, token: token)
        let response = try await reads.join(key) {
            let request = try AuthRequestBuilder.makeFormRequest(url: self.configuration.baseURL.appendingPathComponent(path), fields: fields, token: token)
            let (data, status) = try await self.transport.send(request)
            return InFlightHTTPBody(data: data, status: status)
        }
        let (data, status) = (response.data, response.status)
        if status == 401 { throw APIError.unauthorized }
        guard (200..<300).contains(status) else { throw APIError.httpStatus(status) }
        return data
    }
    private func activityList(fields: [String: String], token: String?) async throws -> ActivityListResponse {
        let data = try await list("api/activity/list", fields: fields, token: token)
        do { return try await PlayerFeedJSON.perform { try JSONDecoder().decode(ActivityListResponse.self, from: data) } }
        catch let error as APIError { throw error }
        catch { throw APIError.malformedResponse }
    }
}

/// `api/topic/list` rows for one city: `data.rows`, then root `rows`, as `TopicService` reads the same answer.
private struct HomeCityTopics: Decodable {
    let rows: [TopicSummary]
    private enum CodingKeys: String, CodingKey { case code, data, rows }
    private struct Page: Decodable { let rows: [TopicSummary]? }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let code = try c.decode(Int.self, forKey: .code)
        if code == 401 { throw APIError.unauthorized }
        guard code == 200 else { throw APIError.businessCode(code) }
        rows = try c.decodeIfPresent(Page.self, forKey: .data)?.rows
            ?? c.decodeIfPresent([TopicSummary].self, forKey: .rows) ?? []
    }
}
