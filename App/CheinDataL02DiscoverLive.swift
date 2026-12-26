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

    /// The same gate as Settings and the Clubs ＋ menu (`L15SettingsLive.clubHostingOpen`).
    var l02ClubHostingOpen: Bool {
        guard let session else { return false }
        return L15SettingsLive.clubHostingOpen(session)
    }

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
        async let publishRead = officialCanPublish(reader)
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
        let canPublish = await publishRead
        return .loaded(L02LiveEvents(events: events, signedIn: signedIn, mineFailed: mineFailed, canPublish: canPublish))
    }

    private func myOfficialEvents(_ reader: any OfficialEventReading) async -> [OfficialEvent]? {
        guard reader.isAuthenticated else { return nil }
        return try? await reader.myEvents()
    }

    /// MP activity/list `canPublish`: only a true answer offers 我发布的; a guest, a failed read or false keep it out.
    private func officialCanPublish(_ reader: any OfficialEventReading) async -> Bool {
        guard reader.isAuthenticated else { return false }
        return (try? await reader.canPublish()) == true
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
            // all-in 6 reasons: the live reader also says which lanes came back full (a next page may exist).
            let value: GlobalSearchResults
            var full: Set<GlobalSearchKind> = []
            if let pages = reader as? PlayerContentSearchMapReader {
                let paged = try await pages.searchWithPages(core)
                value = paged.results
                full = paged.fullKinds
            } else {
                value = try await reader.search(core)
            }
            if value.allFailed { return .failed(message: "unavailable") }
            let rows: [L02LiveResult] = value.rows.map { Self.result($0) }
            return .loaded(L02LiveResults(results: rows, clubDenied: value.deniedKinds.contains(.club),
                                          moreKinds: Set(full.map { $0.rawValue })))
        } catch {
            return .failed(message: Self.message(error))
        }
    }

    /// all-in 6 reasons (wish 3 of #1427): 加载更多 of one lane, the same search with `pageNum` N. A failed page keeps
    /// the rows the page has and offers 重试本页 there.
    func l02SearchMore(_ query: L02LiveSearchQuery, kind: String, page: Int) async -> CheinLoad<L02LiveResults> {
        guard let pages = session?.searchMapReader as? PlayerContentSearchMapReader, pages.isConfigured else { return .failed(message: "notConfigured") }
        guard let lane = GlobalSearchKind(rawValue: kind), lane == .topic || lane == .activity, page >= 2 else { return .failed(message: "notConfigured") }
        let core = Self.query(query)
        guard core.canSearch else { return .failed(message: "needsKeyword") }
        do {
            try core.validate()
            let value = try await pages.searchPage(core, kind: lane, page: page)
            let rows: [L02LiveResult] = value.rows.map { Self.result($0) }
            return .loaded(L02LiveResults(results: rows, moreKinds: value.full ? [kind] : []))
        } catch {
            return .failed(message: Self.message(error))
        }
    }

    private static func result(_ row: GlobalSearchRow) -> L02LiveResult {
        L02LiveResult(
            id: String(row.sourceID),
            type: row.kind.rawValue,
            title: row.title,
            detail: row.detail ?? "",
            tags: row.tags,
            cover: row.imageURL
        )
    }

    // MARK: 地图找活动

    /// O9: one gate per launch, so a denied player is never sent round a prompt → Settings loop.
    private static var promptGate = LocationPromptGate()

    func l02SearchMap(_ query: L02LiveSearchQuery) async -> CheinLoad<L02LiveMap> {
        guard let session else { return .failed(message: "notConfigured") }
        let reader = session.searchMapReader
        guard reader.isConfigured else { return .failed(message: "notConfigured") }
        // QA-313 / QA-223: the moved map or the player's fix when asked for, else the city chosen on city-picker,
        // else the roam area, else 上海 (`SearchMapStartArea`, MP pages/searchmap/index.js). Only a centre is sent.
        guard let area = Self.area(query, roamArea: session.roamArea) else { return .loaded(L02LiveMap(points: [], needsArea: true)) }
        do {
            let city: CityNodeSearchQuery = try Self.cityQuery(query, area: area)
            let result: CityNodeSearchResults
            /// u3-allin5-1226: no shop can match, so the activities are the whole map.
            var activitiesOnly = false
            switch try await Self.shopCategory(query, reader: reader) {
            case .any:
                result = try await reader.citySearch(city)
            case .id(let id):
                // u3-allin2-1226, MP pages/searchmap/index.js (L05-155): the 品类 of 商家发现 is a merchant industry
                // id (type=MERCHANT). It filters the shops only and never goes into the activities' category_id.
                let shopQuery: CityNodeSearchQuery = try Self.cityQuery(query, area: area, shopCategoryID: id)
                if let pages = reader as? PlayerContentSearchMapReader {
                    // all-in 6 reasons (7b of #1427): the activities without the shop id first (it selects the map
                    // area), then the shop layer alone; the activity list is read once and never with that id.
                    let activities: CityNodeSearchResults = try await Self.withActivities(of: city, nodes: nil, reader: reader)
                    let shops: CityNodeSearchResults = try await pages.shopNodes(shopQuery)
                    result = CityNodeSearchResults(activities: activities.activities, nodes: shops.nodes,
                                                   activityFailure: activities.activityFailure, nodeFailure: shops.nodeFailure,
                                                   activityPage: activities.activityPage)
                } else {
                    let shops: CityNodeSearchResults = try await reader.citySearch(shopQuery)
                    result = try await Self.withActivities(of: city, nodes: shops, reader: reader)
                }
            case .missing:
                // No 品类 of that name on the server: no shop can be in it; the activities stay.
                result = try await Self.withActivities(of: city, nodes: nil, reader: reader)
                activitiesOnly = true
            }
            // A map whose every read failed is an error with 重试, never an empty map (an unknown 品类 has no shop read).
            if result.activityFailure != nil && (result.nodeFailure != nil || activitiesOnly) { return .failed(message: "unavailable") }
            var points = Self.points(result.activities)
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
                    longitude: coordinate.longitude,
                    place: node.merchantID == nil,
                    cover: node.imageURL,
                    merchantID: node.merchantID.map(String.init) ?? ""
                ))
            }
            let more = result.activityFailure == nil && (result.activityPage?.hasMore ?? false)
            return .loaded(L02LiveMap(points: points, areaLabel: area.label, centre: Self.centre(area), hasMore: more))
        } catch {
            return .failed(message: Self.message(error))
        }
    }

    func l02SearchMapMore(_ query: L02LiveSearchQuery, page: Int) async -> CheinLoad<L02LiveMap> {
        guard let session else { return .failed(message: "notConfigured") }
        let reader = session.searchMapReader
        guard reader.isConfigured, page > 1 else { return .failed(message: "notConfigured") }
        guard let area = Self.area(query, roamArea: session.roamArea) else { return .failed(message: "noArea") }
        do {
            // Only the activity layer is paged; it never carries the shops' 品类.
            let city: CityNodeSearchQuery = try Self.cityQuery(query, area: area)
            let next = try await reader.cityActivityPage(city, page: page)
            return .loaded(L02LiveMap(points: Self.points(next.rows), areaLabel: area.label, centre: Self.centre(area), hasMore: next.hasMore))
        } catch {
            return .failed(message: Self.message(error))
        }
    }

    var l02LocationAllowed: Bool { RoamDeviceFixGCJ.isAuthorized }

    /// The roam pages' flow (`L03RoamLiveLive.requestLocation`): the system prompt once, from this tap only; a
    /// refused or switched-off location is `.denied` so the page shows its Settings line. The GCJ-02 fix becomes the
    /// roam area (`locateRoamArea`), the centre the search sends; it is never logged or stored elsewhere.
    func l02Locate() async -> L02LiveLocate {
        guard let session else { return .failed }
        let access = TeamTrailForegroundRecorder.access
        if !access.isGranted {
            switch Self.promptGate.decide(.nearby, access: access, userInitiated: true) {
            case .systemPrompt: break
            case .openSettings, .temporaryFullAccuracy, .useFallback: return .denied
            }
        }
        do {
            let area = try await session.locateRoamArea()
            return .located(L02LiveArea(latitude: area.coordinate.latitude, longitude: area.coordinate.longitude))
        } catch RoamActionFailure.locationDenied {
            return .denied
        } catch {
            return TeamTrailForegroundRecorder.access.isGranted ? .failed : .denied
        }
    }

    // MARK: city-picker 当前定位 (all-in 6 reasons)

    /// The same read home makes (`HomeCityLocationConsentModel.userAsksToLocate`): signed in, compliance on, the latest
    /// record. Opening city-picker is the player's own ask, so an earlier local 暂不 does not hide the card.
    func l02HomeCityConsent() async -> L02HomeCityConsent {
        guard let session, UsageConsentEnvironment.policy.granted,
              let account = session.account, account.id > 0, session.token != nil,
              session.composition.isAccountComplianceEnabled,
              let coordinator = session.accountComplianceCoordinator else { return .off }
        guard let baseline = try? await coordinator.latestHomeCityLocationConsent() else { return .off }
        if HomeCityLocationConsentRecord.isRevoked(baseline) { return .off }
        return HomeCityLocationConsentRecord.shouldAsk(baseline) ? .ask : .given
    }

    /// Home's 同意定位 (`HomeCityLocationConsentModel.agree`): the local 暂不 is cleared and the agreement recorded once.
    func l02AgreeHomeCity() async -> Bool {
        HomeCityLocationDeclineStore.saveLocationDeclined(false)
        guard let session, let coordinator = session.accountComplianceCoordinator else { return false }
        do {
            _ = try await SessionOfflineSyncModel.shared.performWriteOptIn(session: session, routes: ["/api/compliance/consents"]) {
                try await coordinator.recordHomeCityLocationAgree()
            }
            return true
        } catch {
            return false
        }
    }

    func l02DeclineHomeCity() {
        HomeCityLocationDeclineStore.saveLocationDeclined(true)
    }

    /// Home's locate (`SessionHomeFeedView.relocateHomeCity`): one foreground fix (the tap is the permission ask),
    /// matched on the device to the nearest supported city; the coordinate is never sent.
    func l02LocateHomeCity() async -> L02HomeCityFix {
        guard let session else { return .failed }
        let capture = session.cityCaptureFix()
        do {
            let fix: RoamDeviceFix = try await capture()
            guard let city = HomeCityCentre.nearest(to: fix.coordinate) else { return .outOfRange }
            return .city(city)
        } catch {
            return (error as? RoamActionFailure) == .locationDenied ? .denied : .failed
        }
    }

    private static func area(_ query: L02LiveSearchQuery, roamArea: RoamSearchArea?) -> RoamSearchArea? {
        if let moved = query.area, let point = RoamCoordinate(latitude: moved.latitude, longitude: moved.longitude) {
            return RoamSearchArea(coordinate: point, label: "")
        }
        if query.nearMe, let roamArea { return roamArea }
        let city = query.city.trimmingCharacters(in: .whitespacesAndNewlines)
        return SearchMapStartArea.resolve(homeCity: city.isEmpty ? nil : city, roamArea: roamArea)
    }

    private static func centre(_ area: RoamSearchArea) -> L02LiveArea {
        L02LiveArea(latitude: area.coordinate.latitude, longitude: area.coordinate.longitude)
    }

    /// The 品类 of 商家发现: none picked, the server's id of that name, or a name the server does not have.
    private enum ShopCategory {
        case any
        case id(Int)
        case missing
    }

    /// The id is the server's (`merchantCategories`, as SearchMapExplorerView reads it).
    private static func shopCategory(_ query: L02LiveSearchQuery, reader: any SearchMapReading) async throws -> ShopCategory {
        let name = query.merchantCategory.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return .any }
        let categories = try await reader.merchantCategories()
        guard let match = categories.first(where: { $0.name.trimmingCharacters(in: .whitespacesAndNewlines) == name }) else { return .missing }
        return .id(match.id)
    }

    /// The city search with the filter of 筛选: 探索标签, 城市角色 and, for the shop read only, the 品类 id.
    private static func cityQuery(_ query: L02LiveSearchQuery, area: RoamSearchArea, shopCategoryID: Int? = nil) throws -> CityNodeSearchQuery {
        var filter = Self.query(query)
        if let shopCategoryID { filter.categoryID = shopCategoryID }
        try filter.validate()
        return CityNodeSearchQuery(
            filter: filter,
            area: area,
            tag: query.tag.trimmingCharacters(in: .whitespacesAndNewlines),
            cityRole: query.cityRole.trimmingCharacters(in: .whitespacesAndNewlines),
            sortType: 1
        )
    }

    /// The first activity page of `city` (without the shops' 品类) with the shops of `nodes` (nil: no shop matches).
    private static func withActivities(of city: CityNodeSearchQuery, nodes: CityNodeSearchResults?,
                                       reader: any SearchMapReading) async throws -> CityNodeSearchResults {
        var page: SearchMapActivityPage?
        var failure: SearchMapFailure?
        do {
            page = try await reader.cityActivityPage(city, page: 1)
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            // Signed-out answers end the search as citySearch does; anything else leaves the shops on the map.
            if error as? APIError == .unauthorized { throw error }
            failure = .unavailable
        }
        return CityNodeSearchResults(activities: page?.rows ?? [], nodes: nodes?.nodes ?? [], activityFailure: failure,
                                     nodeFailure: nodes?.nodeFailure, activityPage: page)
    }

    /// The 品类 of 商家发现 as the server names them (MP cy-category-sheet type=MERCHANT).
    func l02MapCategories() async -> CheinLoad<[L02LiveCategory]> {
        guard let reader = session?.searchMapReader, reader.isConfigured else { return .failed(message: "notConfigured") }
        do {
            let rows: [DiscoveryCategory] = try await reader.merchantCategories()
            let items: [L02LiveCategory] = rows.compactMap { row in
                let name = row.name.trimmingCharacters(in: .whitespacesAndNewlines)
                return name.isEmpty ? nil : L02LiveCategory(id: row.id, name: name)
            }
            return items.isEmpty ? .empty : .loaded(items)
        } catch {
            return .failed(message: Self.message(error))
        }
    }

    private static func points(_ activities: [ActivitySummary]) -> [L02LiveMapPoint] {
        activities.compactMap { activity in
            guard activity.hasValidCoordinates, let latitude = activity.latitude, let longitude = activity.longitude else { return nil }
            return L02LiveMapPoint(
                id: String(activity.id),
                merchant: false,
                name: activity.name,
                tags: Array(activity.categoryNames.prefix(2)),
                address: activity.addressName ?? activity.address ?? "",
                start: PlaceTimeLive.wallStart(activity.placeTime, activity.startDate) ?? Self.day(activity.startDate),
                end: PlaceTimeLive.wallEnd(activity.placeTime, activity.endDate) ?? Self.day(activity.endDate),
                latitude: latitude,
                longitude: longitude,
                topicID: activity.topicID.map { String($0) } ?? "",
                cover: activity.imageURL
            )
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
            time = PlaceTimeLive.wallStart(PlaceTimeLive.fields(item), raw) ?? HomeFeedDate.display(raw, locale: Locale.current)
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
