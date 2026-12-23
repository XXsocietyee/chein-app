import Foundation
import CheinRoute
import L02Discover

/// Live data for the native 首页 / 推荐主题 / 官方活动 / 搜索 / 搜索结果 / 地图找活动 pages (L02Discover part a).
/// Reads only, through the same Core readers the old screens used:
/// - home-feed, topic-list: `homeFeedReader` (SessionHomeFeedView / HomeFeedModel: rails + 主题 / 活动 stream)
/// - activity-list: `officialEventReader` (OfficialEventsBrowserView: public list + 我的)
/// - search, search-results: `searchMapReader` + `SearchMapLocalHistory` (GlobalSearchView)
/// - search-map: `searchMapReader.citySearch` around `roamArea` (SearchMapExplorerView, city mode)
@MainActor final class L02DiscoverLive: L02DiscoverData {
    private weak var session: AppSession?
    private let history = SearchMapLocalHistory()

    init(session: AppSession) {
        self.session = session
    }

    var l02SignedIn: Bool { session?.account != nil }

    // MARK: 首页 rails + stream

    func l02HomeSection(_ section: L02LiveSection) async -> CheinLoad<[L02LiveCard]> {
        guard let reader = session?.homeFeedReader, reader.isConfigured else { return .failed(message: "notConfigured") }
        let core: HomeFeedSection
        switch section {
        case .recommended: core = .recommended
        case .nearby: core = .nearby
        case .upcoming: core = .upcoming
        }
        do {
            let items = try await reader.section(core)
            var seen = Set<HomeFeedDestination>()
            let rows = items.filter { seen.insert($0.id).inserted }.map { Self.card($0) }
            return rows.isEmpty ? .empty : .loaded(rows)
        } catch {
            return .failed(message: Self.message(error))
        }
    }

    func l02FeedPage(kind: L02LiveKind, page: Int) async -> CheinLoad<L02LivePage> {
        guard let reader = session?.homeFeedReader, reader.isConfigured else { return .failed(message: "notConfigured") }
        guard page > 0 else { return .empty }
        let query = HomeFeedQuery(kind: kind == .activity ? .activities : .topics)
        do {
            let result = try await reader.page(query: query, number: page)
            // sys-spotlight: the public theme pages just read feed iPhone search; no request of its own.
            if kind == .topic { TopicSpotlightIndexer.shared.accept(page: result.number, items: result.items, hasMore: result.hasMore) }
            let rows = result.items.map { Self.card($0) }
            if rows.isEmpty && page == 1 { return .empty }
            return .loaded(L02LivePage(cards: rows, page: result.number, hasMore: result.hasMore && !rows.isEmpty))
        } catch {
            return .failed(message: Self.message(error))
        }
    }

    // MARK: 官方活动

    func l02OfficialEvents() async -> CheinLoad<L02LiveEvents> {
        guard let reader = session?.officialEventReader, reader.isConfigured else { return .failed(message: "notConfigured") }
        let signedIn = reader.isAuthenticated
        async let publicRead = reader.events(city: nil)
        async let mineRead = myOfficialEvents(reader)
        let publicRows: [OfficialEvent]
        do {
            publicRows = try await publicRead
        } catch {
            return .failed(message: Self.message(error))
        }
        let mine: [OfficialEvent]? = await mineRead
        let mineRows: [OfficialEvent] = mine ?? []
        let mineFailed = signedIn && mine == nil
        let mineIDs = Set(mineRows.map(\.id))
        var seen = Set<Int>()
        var events: [L02LiveEvent] = []
        for row in publicRows + mineRows where row.isCompleteRecord && seen.insert(row.id).inserted {
            events.append(Self.event(row, mine: mineIDs.contains(row.id)))
        }
        return .loaded(L02LiveEvents(events: events, signedIn: signedIn, mineFailed: mineFailed))
    }

    private func myOfficialEvents(_ reader: any OfficialEventReading) async -> [OfficialEvent]? {
        guard reader.isAuthenticated else { return nil }
        return try? await reader.myEvents()
    }

    // MARK: 搜索

    func l02SearchEntry() async -> CheinLoad<L02LiveSearchEntry> {
        guard let session else { return .failed(message: "notConfigured") }
        // QA-413: the words follow the player's storefront; a US player gets none and the section stays out.
        let hot = GlobalSearchRecommendedKeywords.keywords(for: UserMarketMemory.legalDocumentMarket(deployment: session.operationalMarket))
        let reader = session.searchMapReader
        guard reader.isConfigured else {
            return .loaded(L02LiveSearchEntry(hot: hot, categories: [], categoriesFailed: true))
        }
        do {
            var seen = Set<Int>()
            let categories = try await reader.categories()
                .filter { $0.id > 0 && !$0.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && seen.insert($0.id).inserted }
                .map { L02LiveCategory(id: $0.id, name: $0.name) }
            return .loaded(L02LiveSearchEntry(hot: hot, categories: categories))
        } catch {
            return .loaded(L02LiveSearchEntry(hot: hot, categories: [], categoriesFailed: true))
        }
    }

    func l02SearchHistory() -> [String] {
        history.read(namespace: session?.searchMapHistoryNamespace)
    }

    func l02RememberSearch(_ keyword: String) -> [String] {
        let namespace = session?.searchMapHistoryNamespace
        let current = history.read(namespace: namespace)
        return history.add(keyword, namespace: namespace, current: current)
    }

    func l02ClearSearchHistory() {
        _ = history.clear(namespace: session?.searchMapHistoryNamespace)
    }

    func l02Search(_ query: L02LiveSearchQuery) async -> CheinLoad<L02LiveResults> {
        guard let reader = session?.searchMapReader, reader.isConfigured else { return .failed(message: "notConfigured") }
        let core = Self.query(query)
        guard core.canSearch else { return .failed(message: "needsKeyword") }
        do {
            try core.validate()
            let value = try await reader.search(core)
            if value.allFailed { return .failed(message: "unavailable") }
            let rows = value.rows.map { row in
                L02LiveResult(
                    id: String(row.sourceID),
                    type: row.kind.rawValue,
                    title: row.title,
                    detail: row.detail ?? "",
                    tags: row.tags,
                    cover: row.imageURL
                )
            }
            return .loaded(L02LiveResults(results: rows, clubDenied: value.deniedKinds.contains(.club)))
        } catch {
            return .failed(message: Self.message(error))
        }
    }

    // MARK: 地图找活动

    func l02SearchMap(_ query: L02LiveSearchQuery) async -> CheinLoad<L02LiveMap> {
        guard let session else { return .failed(message: "notConfigured") }
        let reader = session.searchMapReader
        guard reader.isConfigured else { return .failed(message: "notConfigured") }
        // QA-223: MP pages/searchmap/index.js opens centred on 上海 (31.230416, 121.473701) without asking for an area;
        // a chosen area still wins. Only if that point cannot be built does the area prompt show.
        guard let area = session.roamArea
                ?? RoamCoordinate(latitude: 31.230416, longitude: 121.473701).map({ RoamSearchArea(coordinate: $0, label: "上海") })
        else { return .loaded(L02LiveMap(points: [], needsArea: true)) }
        let filter = Self.query(query)
        do {
            try filter.validate()
            let result = try await reader.citySearch(CityNodeSearchQuery(filter: filter, area: area))
            if result.activityFailure != nil && result.nodeFailure != nil { return .failed(message: "unavailable") }
            var points: [L02LiveMapPoint] = []
            for activity in result.activities where activity.hasValidCoordinates {
                guard let latitude = activity.latitude, let longitude = activity.longitude else { continue }
                points.append(L02LiveMapPoint(
                    id: String(activity.id),
                    merchant: false,
                    name: activity.name,
                    tags: Array(activity.categoryNames.prefix(2)),
                    address: activity.addressName ?? activity.address ?? "",
                    start: Self.day(activity.startDate),
                    end: Self.day(activity.endDate),
                    latitude: latitude,
                    longitude: longitude,
                    topicID: activity.topicID.map { String($0) } ?? ""
                ))
            }
            for node in result.nodes {
                guard let coordinate = node.coordinate else { continue }
                let tags = (node.tags ?? "").split(whereSeparator: { $0 == "," || $0 == ";" })
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { !$0.isEmpty }
                points.append(L02LiveMapPoint(
                    id: String(node.poiID),
                    merchant: node.merchantID != nil,
                    name: node.name,
                    tags: Array(tags.prefix(2)),
                    address: node.description ?? node.merchantName ?? "",
                    latitude: coordinate.latitude,
                    longitude: coordinate.longitude
                ))
            }
            return .loaded(L02LiveMap(points: points, areaLabel: area.label))
        } catch {
            return .failed(message: Self.message(error))
        }
    }

    // MARK: mapping

    private static func card(_ item: HomeFeedItem) -> L02LiveCard {
        let kind: L02LiveKind
        let id: String
        switch item.id {
        case .activity(let value): kind = .activity; id = String(value)
        case .topic(let value): kind = .topic; id = String(value)
        }
        let tags = item.feedTags.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        let eyebrow = item.featuredClubText ?? tags.first ?? ""
        var distance: String?
        if let meters = item.distanceMeters, meters.isFinite, meters >= 0 {
            distance = meters < 1000 ? "\(Int(meters.rounded()))m" : String(format: "%.1fkm", meters / 1000)
        }
        var time = ""
        if let raw = item.startDate, !raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            time = HomeFeedDate.display(raw, locale: Locale.current)
        }
        return L02LiveCard(
            id: id,
            kind: kind,
            title: item.name,
            intro: item.introduction ?? "",
            eyebrow: eyebrow,
            tags: tags,
            price: price(item.amount),
            time: time,
            place: item.place ?? "",
            cover: item.imageURL,
            distance: distance,
            beta: item.isBeta,
            productType: item.productType,
            stops: Self.stopCount(item)
        )
    }

    private static func stopCount(_ item: HomeFeedItem) -> Int? {
        if case .topic(let topic) = item { return topic.locationCount }
        return nil
    }

    private static func price(_ amount: Decimal?) -> Int? {
        guard let amount else { return nil }
        let value = NSDecimalNumber(decimal: amount).doubleValue
        guard value.isFinite, value >= 0 else { return nil }
        return Int(value.rounded(.up))
    }

    private static func event(_ row: OfficialEvent, mine: Bool) -> L02LiveEvent {
        let bucket: Int
        if OfficialEventBucket.upcoming.includes(row) {
            bucket = 1
        } else if OfficialEventBucket.ended.includes(row) {
            bucket = 2
        } else if OfficialEventBucket.live.includes(row) {
            bucket = 0
        } else {
            bucket = -1
        }
        let start = time(row.activityStart)
        let end = time(row.activityEnd)
        let span = [start, end].filter { !$0.isEmpty }.joined(separator: " - ")
        var percent = -1
        if let collective = row.collective, collective.enabled, let value = collective.percent {
            percent = min(100, max(0, value))
        }
        return L02LiveEvent(
            id: String(row.id),
            title: row.title,
            subtitle: row.subtitle ?? "",
            bucket: bucket,
            time: span,
            city: row.city ?? "",
            people: row.participants,
            percent: percent,
            mine: mine,
            cover: (row.coverImage ?? "").isEmpty ? nil : row.coverImage
        )
    }

    private static func time(_ value: OfficialEventTime?) -> String {
        guard let value else { return "" }
        if let ms = value.displayMilliseconds {
            let date = Date(timeIntervalSince1970: ms / 1000)
            return date.formatted(Date.FormatStyle.dateTime.month(.abbreviated).day().locale(Locale.current))
        }
        if case .text(let text) = value { return text }
        return ""
    }

    private static func day(_ raw: String?) -> String {
        guard let raw, !raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return "" }
        return HomeFeedDate.display(raw, locale: Locale.current)
    }

    private static func query(_ query: L02LiveSearchQuery) -> GlobalSearchQuery {
        GlobalSearchQuery(
            keyword: query.keyword,
            categoryID: query.categoryID,
            startDate: query.startDay,
            endDate: query.endDay,
            minimumPrice: query.minPrice.map { Double($0) },
            maximumPrice: query.maxPrice.map { Double($0) }
        )
    }

    private static func message(_ error: Error) -> String {
        if let url = error as? URLError, url.code == .notConnectedToInternet || url.code == .networkConnectionLost {
            return "offline"
        }
        return String(describing: error)
    }
}

@MainActor enum L02DiscoverLiveRegistration {
    static func register(_ session: AppSession) {
        CheinData.register(L02DiscoverData.self, L02DiscoverLive(session: session))
    }
}
