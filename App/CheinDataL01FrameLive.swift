import CheinDesign
import CheinRoute
import Foundation
import L01Frame

/// Live data for the L01Frame lane (漫游 / 俱乐部 / 帖文 / 模板 roots and 本月足迹), built from the same session readers
/// the old screens used: `ClubReading` (ClubHomeView), `SquareReading` (SessionSquareBrowserView),
/// `DiscoveryReading` (DiscoveryTemplateBrowserView), `ActivityReading` (附近活动) and `RoamPassportToolsReading`
/// (RoamMonthlyRecapView). Reads only; no new endpoints, no writes. Errors map to a generic failed state — server
/// messages, tokens and ids other than the public object id never reach the lane.
@MainActor
final class L01FrameLive: L01FrameData {
    private weak var session: AppSession?

    init(session: AppSession) {
        self.session = session
    }

    var l01IsSignedIn: Bool { session?.isSignedIn ?? false }

    // MARK: 俱乐部

    func l01Clubs() async -> CheinLoad<L01LiveClubs> {
        guard let session, session.isClubConfigured else { return .failed(message: "") }
        // QA-206: a guest browses the public directory (api/club/list is a guest read); 我加入的 / 附近 need the
        // signed-in home read, so the page asks a guest to sign in on those tabs only.
        guard session.isSignedIn else {
            do {
                let listed: [ClubRecord] = try await session.clubDirectory(name: nil)
                let value = L01LiveClubs(recommended: listed.map { L01FrameLive.club($0, groups: [:]) }, joined: [], nearby: [])
                return value.isEmpty ? .empty : .loaded(value)
            } catch {
                return .failed(message: "")
            }
        }
        let home: ClubHome
        do {
            home = try await session.clubHome()
        } catch {
            return .failed(message: "")
        }
        // 推荐 is the public directory; when it cannot be read the page keeps the home's nearby clubs there.
        var directory: [ClubRecord] = home.nearby
        do {
            let listed: [ClubRecord] = try await session.clubDirectory(name: nil)
            if !listed.isEmpty { directory = listed }
        } catch {
            directory = home.nearby
        }
        var groups: [Int: Int] = [:]
        for event in home.events {
            groups[event.clubId, default: 0] += 1
        }
        var seen: Set<Int> = []
        var mine: [ClubRecord] = []
        for record in home.owned + home.joined where !seen.contains(record.id) {
            seen.insert(record.id)
            mine.append(record)
        }
        let value = L01LiveClubs(
            recommended: directory.map { L01FrameLive.club($0, groups: groups) },
            joined: mine.map { L01FrameLive.club($0, groups: groups) },
            nearby: home.nearby.map { L01FrameLive.club($0, groups: groups) }
        )
        return value.isEmpty ? .empty : .loaded(value)
    }

    private static func club(_ record: ClubRecord, groups: [Int: Int]) -> L01LiveClub {
        L01LiveClub(
            id: String(record.id),
            name: record.name,
            city: nonempty(record.city) ?? "",
            members: max(record.memberCount, 0),
            groups: groups[record.id] ?? 0,
            free: !record.needsApproval,
            coverURL: nonempty(record.cover) ?? nonempty(record.logo)
        )
    }

    // MARK: 帖文

    func l01Posts() async -> CheinLoad<[L01LivePost]> {
        guard let session else { return .failed(message: "") }
        let reader = session.squareReader
        guard reader.isConfigured else { return .failed(message: "") }
        let page: SquareFeedPage
        do {
            page = try await reader.squareFeed(query: SquareQuery(mode: .latest), cursor: nil)
        } catch {
            return .failed(message: "")
        }
        let viewer: Int? = session.account?.id
        let posts: [L01LivePost] = page.items
            .filter { !$0.showsSelfOnlyRejection }
            .map { post in
                L01LivePost(
                    id: String(post.id),
                    author: L01FrameLive.nonempty(post.nickname) ?? "",
                    topic: L01FrameLive.nonempty(post.clubName) ?? L01FrameLive.nonempty(post.address),
                    createTime: post.createTime,
                    body: post.contents ?? "",
                    likes: post.likeCount,
                    comments: post.commentCount,
                    reposts: post.repostCount,
                    verified: post.verified,
                    photoURLs: post.images.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty },
                    avatarURL: L01FrameLive.nonempty(post.avatar),
                    authorID: post.memberID > 0 ? post.memberID : nil,
                    mine: viewer.map { $0 > 0 && $0 == post.memberID } ?? false,
                    liked: post.isLiked == 1
                )
            }
        return posts.isEmpty ? .empty : .loaded(posts)
    }

    // MARK: 模板

    func l01Templates() async -> CheinLoad<L01LiveTemplates> {
        guard let session, session.isConfigured else { return .failed(message: "") }
        let topics: [DiscoveryTopicTemplate]
        do {
            topics = try await session.discoveryTopicTemplates()
        } catch {
            return .failed(message: "")
        }
        var plays: [DiscoveryPlayTemplate] = []
        do {
            plays = try await session.discoveryPlayTemplates(keyword: "", packType: .single)
        } catch {
            plays = []
        }
        var categories: [DiscoveryCategory] = []
        do {
            categories = try await session.discoveryCategories(type: 4)
        } catch {
            categories = []
        }
        let value = L01LiveTemplates(
            themes: topics.map(L01FrameLive.theme),
            games: plays.map(L01FrameLive.game),
            chips: categories.map { L01LiveChip(id: String($0.id), name: $0.name) }
        )
        return value.isEmpty ? .empty : .loaded(value)
    }

    private static func theme(_ item: DiscoveryTopicTemplate) -> L01LiveTemplate {
        let tag: (zh: String, en: String)
        switch item.productType {
        case 1: tag = (zh: "城市定向", en: "City Orienteering")
        case 2: tag = (zh: "自由探索", en: "Free Explore")
        default: tag = (zh: "主题", en: "Themes")
        }
        var metaZh: [String] = []
        var metaEn: [String] = []
        if let games = item.gameCount, games > 0 {
            metaZh.append("\(games) 个玩法")
            metaEn.append(games == 1 ? "1 game" : "\(games) games")
        }
        if let seconds = item.totalTime, seconds > 0 {
            let hours = Int((Double(seconds) / 3600).rounded(.up))
            metaZh.append("\(hours) 小时")
            metaEn.append("\(hours)h")
        }
        let sub = nonempty(item.subtitle) ?? nonempty(item.description) ?? ""
        let categoryIDs: [String] = item.categoryIds
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        return L01LiveTemplate(
            id: String(item.id),
            title: item.name,
            sub: sub,
            tagZh: tag.zh,
            tagEn: tag.en,
            metaZh: metaZh.joined(separator: " · "),
            metaEn: metaEn.joined(separator: " · "),
            coverURL: nonempty(item.imgUrl),
            categoryIDs: categoryIDs,
            quick: (item.totalTime ?? 0) > 0 && (item.totalTime ?? 0) <= 7200
        )
    }

    private static func game(_ item: DiscoveryPlayTemplate) -> L01LiveTemplate {
        var metaZh: [String] = []
        var metaEn: [String] = []
        if let minutes = item.durationMinutes {
            metaZh.append("\(minutes) 分钟")
            metaEn.append("\(minutes) min")
        }
        if let players = item.playersRange {
            metaZh.append(players + "人")
            metaEn.append(players + " players")
        }
        let categoryIDs: [String] = item.categoryId.map { [String($0)] } ?? []
        return L01LiveTemplate(
            id: String(item.id),
            title: item.title,
            sub: nonempty(item.description) ?? "",
            tagZh: "玩法",
            tagEn: "Games",
            metaZh: metaZh.joined(separator: " · "),
            metaEn: metaEn.joined(separator: " · "),
            coverURL: nonempty(item.imgUrl),
            categoryIDs: categoryIDs,
            quick: (item.durationMinutes ?? 0) > 0 && (item.durationMinutes ?? 0) <= 120
        )
    }

    // MARK: 漫游

    func l01Roam() async -> CheinLoad<L01LiveRoam> {
        guard let session else { return .failed(message: "") }
        var tickets: [L01LiveTemplate] = []
        var ticketsRead = false
        if session.isConfigured {
            do {
                let topics: [DiscoveryTopicTemplate] = try await session.discoveryTopicTemplates()
                tickets = topics.prefix(3).map(L01FrameLive.theme)
                ticketsRead = true
            } catch {
                tickets = []
            }
        }
        var activities: [L01LiveActivity] = []
        var activitiesRead = false
        // QA-206: 附近活动 shows the same nearby activities as 首页 (`homeFeedReader` .nearby, guests included); the
        // public activity list is the fallback only when that read is unavailable or fails.
        let nearby = session.homeFeedReader
        if session.restorationFinished, nearby.isConfigured, let items = try? await nearby.section(.nearby) {
            activities = Self.roamActivities(items)
            activitiesRead = true
        }
        if !activitiesRead { do {
            let rows: [ActivitySummary] = try await session.activities(page: 1, keyword: "")
            activities = rows.prefix(6).map { row in
                L01LiveActivity(
                    id: String(row.id),
                    title: row.name,
                    startDate: row.startDate ?? "",
                    place: L01FrameLive.nonempty(row.addressName) ?? L01FrameLive.nonempty(row.address) ?? "",
                    distanceMeters: row.distanceMeters,
                    coverURL: L01FrameLive.nonempty(row.imageURL),
                    productType: row.productType
                )
            }
            activitiesRead = true
        } catch {
            activities = []
        } }
        guard ticketsRead || activitiesRead else { return .failed(message: "") }
        let value = L01LiveRoam(tickets: tickets, activities: activities)
        return tickets.isEmpty && activities.isEmpty ? .empty : .loaded(value)
    }

    /// QA-206: the 首页 附近 rail's activities as 附近活动 cards (topics stay on 首页), at most 6, first occurrence kept.
    static func roamActivities(_ items: [HomeFeedItem]) -> [L01LiveActivity] {
        var seen = Set<Int>()
        var rows: [L01LiveActivity] = []
        for item in items {
            guard case .activity(let id) = item.id, seen.insert(id).inserted else { continue }
            rows.append(L01LiveActivity(
                id: String(id),
                title: item.name,
                startDate: item.startDate ?? "",
                place: L01FrameLive.nonempty(item.place) ?? "",
                distanceMeters: item.distanceMeters,
                coverURL: L01FrameLive.nonempty(item.imageURL),
                productType: item.productType
            ))
            if rows.count == 6 { break }
        }
        return rows
    }

    // MARK: 首页 (rails, 发现 stream, bell + 票夹 counts)

    func l01HomeSection(_ section: L01HomeSection) async -> CheinLoad<[L01LiveHomeCard]> {
        // QA-197: before the session has restored, a read is not authorised yet; that is "still loading", not a failure.
        if session?.restorationFinished == false { return .loading }
        guard let reader = session?.homeFeedReader, reader.isConfigured else { return .failed(message: "") }
        let core: HomeFeedSection = section == .nearby ? .nearby : .recommended
        do {
            let items = try await reader.section(core)
            var seen = Set<HomeFeedDestination>()
            let rows = items.filter { seen.insert($0.id).inserted }.map(L01FrameLive.homeCard)
            return rows.isEmpty ? .empty : .loaded(rows)
        } catch {
            return Self.homeLoadIsCancelled(error) ? .loading : .failed(message: "")
        }
    }

    var l01HomeReady: Bool { session?.restorationFinished != false }

    /// QA-197: a read cancelled by a session change or a newer load is not a failure the home should report.
    static func homeLoadIsCancelled(_ error: Error) -> Bool {
        error is CancellationError || (error as? URLError)?.code == .cancelled
    }

    func l01HomeFeed(activities: Bool, page: Int) async -> CheinLoad<L01LiveHomePage> {
        if session?.restorationFinished == false { return .loading }
        guard let reader = session?.homeFeedReader, reader.isConfigured else { return .failed(message: "") }
        guard page > 0 else { return .empty }
        do {
            let result = try await reader.page(query: HomeFeedQuery(kind: activities ? .activities : .topics), number: page)
            let rows = result.items.map(L01FrameLive.homeCard)
            if rows.isEmpty && page == 1 { return .empty }
            return .loaded(L01LiveHomePage(cards: rows, hasMore: result.hasMore && !rows.isEmpty))
        } catch {
            return Self.homeLoadIsCancelled(error) ? .loading : .failed(message: "")
        }
    }

    func l01HomeCounts() async -> L01LiveHomeCounts {
        guard let session, session.isSignedIn else { return L01LiveHomeCounts(unread: nil, tickets: nil) }
        var unread: Int?
        let inbox: MessagingSessionReader = session.messagingReader
        if inbox.isConfigured, let rows = try? await inbox.messagingConversations() {
            unread = rows.reduce(0) { $0 + max(0, $1.unread ?? 0) }
        }
        var tickets: Int?
        if let wallet = try? await session.ticketWalletReader.ticketWallet() {
            tickets = wallet.tickets.filter { $0.isWalletUsable }.count
        }
        return L01LiveHomeCounts(unread: unread, tickets: tickets)
    }

    private static func homeCard(_ item: HomeFeedItem) -> L01LiveHomeCard {
        let isActivity: Bool
        let id: String
        switch item.id {
        case .activity(let value): isActivity = true; id = String(value)
        case .topic(let value): isActivity = false; id = String(value)
        }
        let tags = item.feedTags.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        var distance: String?
        if let meters = item.distanceMeters, meters.isFinite, meters >= 0 {
            distance = meters < 1000 ? "\(Int(meters.rounded())) m" : String(format: "%.1f km", meters / 1000)
        }
        var time = ""
        if let raw = item.startDate, !raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            time = HomeFeedDate.display(raw, locale: Locale.current)
        }
        var price: Int?
        if let amount = item.amount {
            let value = NSDecimalNumber(decimal: amount).doubleValue
            if value.isFinite, value >= 0 { price = Int(value.rounded(.up)) }
        }
        var stops: Int?
        if case .topic(let topic) = item { stops = topic.locationCount }
        return L01LiveHomeCard(
            id: id,
            isActivity: isActivity,
            title: item.name,
            eyebrow: item.featuredClubText ?? tags.first ?? "",
            price: price,
            time: time,
            place: item.place ?? "",
            coverURL: nonempty(item.imageURL),
            distance: distance,
            beta: item.isBeta,
            productType: item.productType,
            stops: stops
        )
    }

    // MARK: 本月足迹

    func l01Month() async -> CheinLoad<L01LiveMonth> {
        guard let session else { return .failed(message: "") }
        let reader = session.roamPassportToolsReader
        guard reader.isConfigured else { return .failed(message: "") }
        let now = Date()
        let today = RoamShanghaiCalendar.today(now: now)
        let monthText = RoamShanghaiCalendar.monthText(today.year, today.month)
        let page: RoamMonthlyRecapPage
        do {
            page = try await reader.monthlyRecap(RoamMonthlyRecapQuery(month: monthText, kind: .routes))
        } catch {
            return .failed(message: "")
        }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: RoamShanghaiCalendar.offsetSeconds) ?? .current
        let days: Int = calendar.range(of: .day, in: .month, for: now)?.count ?? 31
        let value = L01LiveMonth(
            year: today.year,
            month: today.month,
            today: today.day,
            daysInMonth: days,
            routes: page.counts.routes,
            places: page.counts.places,
            stamps: page.counts.stamps,
            items: page.items.map { L01LiveMonthItem(id: $0.id, title: $0.title, day: $0.dayOfMonth, month: $0.monthOfYear) },
            partial: page.hasMore
        )
        return value.isEmpty ? .empty : .loaded(value)
    }

    // MARK: 主页

    /// Same readers as 个人主页 (`socialAccountReader`), 成长中心 (`growthCenterReader`) and 我的订单
    /// (`ownedOrderReader`, first page). A part that cannot be read stays nil; only a failure of all three fails.
    func l01Profile() async -> CheinLoad<L01LiveProfile> {
        guard let session, let owner = session.account?.id, owner > 0 else { return .failed(message: "") }
        var profile: SocialPublicProfile?
        let accountReader: SocialAccountSessionReader = session.socialAccountReader
        if accountReader.isConfigured, let read = try? await accountReader.publicProfile(memberID: owner), read.id == owner {
            profile = read
        }
        var center: GrowthCenterRecord?
        var progress: GrowthPlayProgress?
        var rank: Int?
        let growthReader = session.growthCenterReader
        if growthReader.isAuthenticated, let overview = try? await growthReader.overview() {
            center = overview.center.value
            progress = overview.progress.value
            rank = overview.rank.value?.me.rank
        }
        var orders: [L01LiveOrderCard]?
        if let page = try? await session.ownedOrderReader.profileOrderHistory(pageNum: 1) {
            let now = Date()
            orders = page.rows.prefix(6).map { row in
                let (status, tone) = L01FrameLive.orderStatus(row.historyState(now: now))
                return L01LiveOrderCard(
                    id: String(row.id),
                    title: L01FrameLive.nonempty(row.title) ?? "",
                    coverURL: L01FrameLive.nonempty(row.coverURL),
                    startDate: L01FrameLive.nonempty(row.startDate),
                    amount: row.actualPaidAmount,
                    status: status,
                    tone: tone
                )
            }
        }
        let stamps: Int? = await stampTotal()
        guard session.account?.id == owner else { return .failed(message: "") }
        guard profile != nil || center != nil || progress != nil || orders != nil || stamps != nil else { return .failed(message: "") }
        return .loaded(L01LiveProfile(
            // QA-100: "Lv.N 城市探索者" is the exploration level the passport shows (growth center / progress, e.g. Lv.48);
            // the account profile's level (Lv.4) is only a fallback when neither growth read answered.
            level: GrowthCenterFormatting.nonnegative(center?.level ?? progress?.level ?? profile?.level),
            city: L01FrameLive.nonempty(profile?.city),
            following: GrowthCenterFormatting.nonnegative(profile?.following),
            followers: GrowthCenterFormatting.nonnegative(profile?.followers),
            intro: L01FrameLive.nonempty(profile?.introduction) ?? "",
            joinDate: L01FrameLive.nonempty(profile?.joinDate),
            streakDays: GrowthCenterFormatting.nonnegative(progress?.streakDays),
            experience: GrowthCenterFormatting.nonnegative(center?.experience),
            points: GrowthCenterFormatting.nonnegative(center?.points),
            pointsRank: rank,
            badgeCount: center.map { $0.badges.count },
            orders: orders,
            stamps: stamps
        ))
    }

    // MARK: 印章

    func l01StampTotal() async -> CheinLoad<Int> {
        guard let total = await stampTotal() else { return .failed(message: "") }
        return .loaded(total)
    }

    /// QA-183: 首页 read this month's recap count (0 in a quiet month) and 主页 read the season book, which is not served
    /// (always "—"). Both now read the account's stamps from the album the passport's 集邮册 lists, with the same reader
    /// choice as `L05JourneyLive.l05Stamps` (the metadata album when configured, else the roam album): its server
    /// `total` of `api/roam/stamp/list`. One row is enough for the total. nil when signed out or the read fails.
    private func stampTotal() async -> Int? {
        guard let session, let owner = session.account?.id, owner > 0 else { return nil }
        let reader: any RoamExperienceReading
        if session.roamAlbumMetadataReader.isConfigured {
            reader = session.roamAlbumMetadataReader
        } else {
            reader = session.roamExperienceReader
        }
        guard reader.identity != nil, reader.isConfigured,
              let page: RoamAlbumPage = try? await reader.album(page: 1, pageSize: 1),
              session.account?.id == owner else { return nil }
        return page.total
    }

    // MARK: 漫游护照

    /// Same server summary as the 漫游护照 page (`roamPassportHistoryReader.summary()`) and the growth center.
    func l01Passport() async -> CheinLoad<L01LivePassport> {
        guard let session, session.account != nil else { return .failed(message: "") }
        let summary: RoamPassportServerSummary? = try? await session.roamPassportHistoryReader.summary()
        var center: GrowthCenterRecord?
        var progress: GrowthPlayProgress?
        let growth = session.growthCenterReader
        if growth.isAuthenticated, let overview = try? await growth.overview() {
            center = overview.center.value
            progress = overview.progress.value
        }
        guard summary != nil || center != nil || progress != nil else { return .failed(message: "") }
        return .loaded(L01LivePassport(
            trips: summary.map { Int(clamping: max($0.trips, 0)) },
            shops: summary?.shops.map { Int(clamping: max($0, 0)) },
            days: summary?.days.map { Int(clamping: max($0, 0)) },
            kilometers: summary?.distanceM.map { Double(max($0, 0)) / 1000 },
            streakDays: GrowthCenterFormatting.nonnegative(progress?.streakDays),
            level: GrowthCenterFormatting.nonnegative(center?.level ?? progress?.level),
            experience: GrowthCenterFormatting.nonnegative(center?.experience)
        ))
    }

    // MARK: helpers

    /// The 订单 row's status dot: same lifecycle projection as 我的订单 (`historyState`), display only.
    private static func orderStatus(_ state: OrderLifecycleState) -> (CheinCopy, L01LiveOrderCard.Tone) {
        switch state {
        case .pendingPayment: (CheinCopy(zh: "待付款", en: "Awaiting payment"), .warn)
        case .notStarted: (CheinCopy(zh: "未开始", en: "Not started"), .ok)
        case .inProgress, .unknown: (CheinCopy(zh: "进行中", en: "In progress"), .ok)
        case .completed: (CheinCopy(zh: "已完成", en: "Completed"), .off)
        case .refunding, .manualRefund: (CheinCopy(zh: "退款中", en: "Refunding"), .warn)
        case .refunded: (CheinCopy(zh: "已退款", en: "Refunded"), .off)
        case .cancelled, .expired: (CheinCopy(zh: "已取消", en: "Cancelled"), .off)
        case .nonRefundable: (CheinCopy(zh: "不可退款", en: "Non-refundable"), .off)
        }
    }

    private static func nonempty(_ text: String?) -> String? {
        guard let text else { return nil }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

@MainActor
enum L01FrameLiveRegistration {
    static func register(_ session: AppSession) {
        CheinData.register(L01FrameData.self, L01FrameLive(session: session))
    }
}
