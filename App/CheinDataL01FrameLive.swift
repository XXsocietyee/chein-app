import CheinDesign
import CheinRoute
import CoreLocation
import Foundation
import L01Frame

/// Live data for the L01Frame lane (漫游 / 俱乐部 / 帖文 / 模板 roots and 本月足迹), built from the same session readers
/// the old screens used: `ClubReading` (ClubHomeView), `SquareReading` (SessionSquareBrowserView),
/// `DiscoveryReading` (DiscoveryTemplateBrowserView), `ActivityReading` (附近活动) and `RoamPassportToolsReading`
/// (RoamMonthlyRecapView). Reads only; no new endpoints, no writes. Errors map to a generic failed state — server
/// messages, tokens and ids other than the public object id never reach the lane.
@MainActor
final class L01FrameLive: L01FrameData, L01PostFeedData {
    private weak var session: AppSession?

    init(session: AppSession) {
        self.session = session
    }

    var l01IsSignedIn: Bool { session?.isSignedIn ?? false }
    /// `AppSession.expireIfMatching` holds the pages before the account becomes nil.
    var l01HoldsExpiredPages: Bool { session?.expiredPages.isHeld ?? false }

    // MARK: 俱乐部

    func l01Clubs() async -> CheinLoad<L01LiveClubs> {
        guard let session, session.isClubConfigured else { return .failed(message: "") }
        // QA-206: a guest browses the public directory (api/club/list is a guest read); 我加入的 / 附近 need the
        // signed-in home read, so the page asks a guest to sign in on those tabs only.
        guard session.isSignedIn else {
            do {
                let listed: [ClubRecord] = try await session.clubDirectory(name: nil)
                // The directory carries no events: nothing is said about them.
                let value = L01LiveClubs(recommended: listed.map { L01FrameLive.club($0, groups: [:]) }, joined: [], nearby: [])
                return value.isEmpty ? .empty : .loaded(value)
            } catch {
                return .failed(message: "")
            }
        }
        async let homeRead = try? session.clubHome()
        async let directoryRead = try? session.clubDirectory(name: nil)
        guard let home: ClubHome = await homeRead else { return .failed(message: "") }
        // 推荐 is the public directory; when it cannot be read the page keeps the home's nearby clubs there. Without
        // those either, 推荐 was not read: a failure, never 还没有俱乐部.
        let directoryAnswer: [ClubRecord]? = await directoryRead
        let recommendedRead = directoryAnswer != nil || !home.nearby.isEmpty
        let listed: [ClubRecord] = directoryAnswer ?? []
        let directory: [ClubRecord] = listed.isEmpty ? home.nearby : listed
        var groups: [Int: Int] = [:]
        for event in home.events {
            groups[event.clubId, default: 0] += 1
        }
        var seen: Set<Int> = []
        var mine: [ClubRecord] = []
        for record in home.owned + home.joined where !seen.contains(record.id) {
            seen.insert(record.id)
            mine.append(record)
            // The club home answers for the player's own clubs: no event there means 暂无活动.
            if groups[record.id] == nil { groups[record.id] = 0 }
        }
        let value = L01LiveClubs(
            recommended: directory.map { L01FrameLive.club($0, groups: groups) },
            joined: mine.map { L01FrameLive.club($0, groups: groups) },
            nearby: home.nearby.map { L01FrameLive.club($0, groups: groups) },
            recommendedRead: recommendedRead
        )
        if value.isEmpty { return recommendedRead ? .empty : .failed(message: "") }
        return .loaded(value)
    }

    private static func club(_ record: ClubRecord, groups: [Int: Int]) -> L01LiveClub {
        L01LiveClub(
            id: String(record.id),
            name: record.name,
            city: nonempty(record.city) ?? "",
            members: max(record.memberCount, 0),
            groups: groups[record.id],
            free: !record.needsApproval,
            coverURL: nonempty(record.cover) ?? nonempty(record.logo)
        )
    }

    // MARK: 帖文

    /// The server refused a guest, or did so a moment ago (`SquareSessionReader.guestHold`).
    static func needsSignIn(_ error: Error) -> Bool {
        error as? APIError == .unauthorized || error as? SquareReadFailure == .signInRequired
    }

    func l01Posts() async -> CheinLoad<[L01LivePost]> {
        switch await l01PostsPage(after: nil) {
        case .loading: return .loading
        case .empty: return .empty
        case .failed(let message): return .failed(message: message)
        case .loaded(let page): return page.rows.isEmpty ? .empty : .loaded(page.rows)
        }
    }

    /// 帖文 (MP pages/talent/list): the community posts and, signed in where the club read is approved, the club posts
    /// of the whole site, merged newest first on one cursor (`L01FeedLanes.merge`). A lane that fails fails the page
    /// (the shown rows stay, the end offers 重试); a club read the gate no longer admits ends only the club lane.
    func l01PostsPage(after cursor: L01PostsCursor?) async -> CheinLoad<L01LivePostsPage> {
        guard let session else { return .failed(message: "") }
        let reader = session.squareReader
        guard reader.isConfigured else { return .failed(message: "") }
        let viewer: Int? = session.account?.id
        let readsCommunity: Bool = !(cursor?.communityEnded ?? false)
        let readsClub: Bool = cursor.map { !$0.clubEnded } ?? clubFeedOpen(session)
        var community: L01FeedLanePage?
        var club: L01FeedLanePage?
        do {
            if readsCommunity {
                let from: SquareCursor? = cursor.flatMap { $0.id > 0 ? SquareCursor(id: $0.id, score: $0.score) : nil }
                let page: SquareFeedPage = try await reader.squareFeed(query: SquareQuery(mode: .latest), cursor: from)
                community = Self.communityLane(page, viewer: viewer)
            }
            if readsClub {
                club = try await readClubLane(session, before: cursor?.club, viewer: viewer)
            }
        } catch {
            return .failed(message: session.account == nil && Self.needsSignIn(error) ? L01LiveFail.signedOut : "")
        }
        // An answer for the person before is dropped by the page (`shownFor`).
        let merged: L01LivePostsPage = L01FeedLanes.merge(community: community, club: club, after: cursor)
        return merged.feedRows.isEmpty && merged.next == nil ? .empty : .loaded(merged)
    }

    /// MP `pageSize` of both lanes.
    static let feedPageSize: Int = 20

    /// The community lane of one `squareFeed` LATEST page (`p.id < cursor`, newest first). A row hidden from the feed
    /// keeps its place for the cursor; a page whose cursor does not go on is the last one.
    static func communityLane(_ page: SquareFeedPage, viewer: Int?) -> L01FeedLanePage {
        var seen: Set<Int> = []
        var entries: [L01FeedLaneEntry] = []
        for post in page.items where post.id > 0 && seen.insert(post.id).inserted {
            let row: L01FeedRow? = post.showsSelfOnlyRejection ? nil : feedRow(post, viewer: viewer)
            entries.append(L01FeedLaneEntry(row: row, paging: post.id, time: post.createTime))
        }
        let goesOn: Bool = page.hasMore && (page.nextCursor?.id ?? 0) > 0
        return L01FeedLanePage(entries: entries, hasMore: goesOn)
    }

    private static func livePost(_ post: SquarePost, viewer: Int?) -> L01LivePost {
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

    // MARK: 帖文 lanes and card writes

    /// MP club-post-repost.js `_repostPending`: one request per post until its answer.
    private var repostToggle = ClubPostRepostToggle()

    /// `isFollowTheUser`: the list paints 「+」 only for a literal 0 (nil: the server did not say).
    private static func feedRow(_ post: SquarePost, viewer: Int?) -> L01FeedRow {
        L01FeedRow(post: livePost(post, viewer: viewer), topicID: post.sportTopicID, topicTitle: nonempty(post.referenceTitle),
                   topicCover: nonempty(post.referenceCover), followsAuthor: post.isFollowTheUser.map { $0 != 0 })
    }

    /// MP talent/list lane 1, the club posts of the whole site. Read only signed in and only where the club read is
    /// approved for this account (China player grant): `guardedSend` admits `api/club/post/feed` through
    /// `ClubCommunityReadRoute` for a signed-in viewer only, so a guest or another market reads the community lane alone.
    private func clubFeedOpen(_ session: AppSession) -> Bool {
        guard session.account != nil, let context = session.clubCommunityRuntimeContext,
              let approval = session.compositionClubCommunityReadApproval(context), approval.matches(context) else { return false }
        return approval.endpoints.paths.contains(ClubCommunityReadRoute.feedPath)
    }

    /// `POST api/club/post/feed` `{"scope":"all","limit":20}` plus `beforeId` (the cursor's club place), as
    /// `AccountPublishMPContract.clubPostFeedRequest` writes it (the body `ClubCommunityReadRoute` admits). Nil: the gate
    /// refused it before it went out (the approval ended), so the club lane ends and the community lane stays.
    private func readClubLane(_ session: AppSession, before: Int?, viewer: Int?) async throws -> L01FeedLanePage? {
        guard let context = session.clubCommunityRuntimeContext, let token = session.token else { throw APIError.unauthorized }
        let data: Data
        let status: Int
        do {
            let request: URLRequest = try AccountPublishMPContract.clubPostFeedRequest(
                baseURL: context.baseURL, limit: Self.feedPageSize, beforeID: before, token: token)
            let response: (Data, Int) = try await session.runtimeHTTPTransport.send(request)
            data = response.0
            status = response.1
        } catch {
            if error as? APIError == .notConfigured { return nil }
            throw error
        }
        if status == 401 { throw APIError.unauthorized }
        guard let page = Self.clubFeedPage(data, status: status, viewer: viewer) else { throw APIError.malformedResponse }
        return page
    }

    /// The server's site feed (`ApiClubController.postFeed`, scope all) answers `{rows, hasMore}`; a row is a club post
    /// or a repost entry (`itemType: "repost"` with the original in `post`). A row that cannot be read is left out.
    static func clubFeedPage(_ data: Data, status: Int, viewer: Int?) -> L01FeedLanePage? {
        guard (200..<300).contains(status),
              let object = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              (object["code"] as? Int) == 200,
              let payload = object["data"] as? [String: Any],
              let raw = payload["rows"] as? [[String: Any]],
              let hasMore = payload["hasMore"] as? Bool else { return nil }
        var entries: [L01FeedLaneEntry] = []
        for entry in raw {
            guard let item = try? ClubCommunityFeedItem(row: entry, clubID: nil) else { continue }
            let original: [String: Any] = (entry["post"] as? [String: Any]) ?? entry
            let row: L01FeedRow = clubRow(item, avatar: nonempty(original["avatar"] as? String), viewer: viewer)
            entries.append(L01FeedLaneEntry(row: row, paging: item.pagingID, time: row.sortTime))
        }
        return L01FeedLanePage(entries: entries, hasMore: hasMore)
    }

    private static func clubRow(_ item: ClubCommunityFeedItem, avatar: String?, viewer: Int?) -> L01FeedRow {
        let post: ClubCommunityPost = item.post
        let author: Int? = post.authorMemberID.flatMap { $0 > 0 ? $0 : nil }
        let mine: Bool = viewer.map { $0 > 0 && $0 == author } ?? false
        let live = L01LivePost(
            id: String(post.id),
            author: post.nickname,
            topic: nonempty(post.clubName),
            createTime: post.createTime,
            body: post.content,
            likes: max(0, post.likeCount),
            comments: max(0, post.commentCount),
            reposts: post.repostCount,
            verified: false,
            photoURLs: post.images.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty },
            avatarURL: avatar,
            authorID: author,
            mine: mine,
            liked: post.liked
        )
        let sortTime: String = item.isRepost ? (nonempty(item.repostTime) ?? post.createTime) : post.createTime
        return L01FeedRow(post: live, clubID: post.clubID, repostID: item.repostID, topicID: post.navigableTopicID,
                          topicTitle: nonempty(post.sportName), topicCover: nonempty(post.sportCover),
                          followsAuthor: post.followsAuthor, reposted: post.reposted, sortTime: sortTime,
                          reposter: item.isRepost ? item.reposterName : nil)
    }

    /// One JSON write of a club post (`api/club/post/like`, `repost`, `repost/undo`) over the guarded transport; the
    /// player grant admits these paths for a signed-in China player (`ReviewedPlayerWriteLeases.clubCommunityPaths`).
    /// The four results: done with the server's data, refused with its sentence, not confirmed, signed out.
    private func sendClubPostWrite(path: String, body: [String: Any]) async -> (CheinSafetyResult, [String: Any]?) {
        guard let session, session.account != nil, let token = session.token,
              let context = session.clubCommunityRuntimeContext else { return (.signedOut, nil) }
        var request = URLRequest(url: context.baseURL.appendingPathComponent(path))
        request.httpMethod = "POST"
        request.timeoutInterval = 15
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue(token, forHTTPHeaderField: "Authorization")
        guard let encoded = try? JSONSerialization.data(withJSONObject: body, options: [.sortedKeys]) else { return (.failed(message: nil), nil) }
        request.httpBody = encoded
        let data: Data
        let status: Int
        do {
            let response: (Data, Int) = try await session.runtimeHTTPTransport.send(request)
            data = response.0
            status = response.1
        } catch {
            // The gate refused it before it went out: nothing happened. Anything else may have reached the server.
            if error as? APIError == .notConfigured { return (.failed(message: nil), nil) }
            if error as? APIError == .unauthorized { return (.signedOut, nil) }
            return (.unconfirmed, nil)
        }
        return Self.clubWriteAnswer(data, status: status)
    }

    /// HTTP 5xx, an unreadable body or a 2xx without a code: not confirmed. Code 401: signed out. Another code or HTTP
    /// 4xx: refused, with the server's sentence when it sent one.
    static func clubWriteAnswer(_ data: Data, status: Int) -> (CheinSafetyResult, [String: Any]?) {
        if status == 401 { return (.signedOut, nil) }
        if status >= 500 { return (.unconfirmed, nil) }
        let object = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        let code: Int? = (object?["code"] as? Int) ?? (object?["code"] as? String).flatMap { Int($0) }
        let message: String? = object?["msg"] as? String
        if code == 401 { return (.signedOut, nil) }
        guard (200..<300).contains(status) else { return (.failed(message: message), nil) }
        guard let code else { return (.unconfirmed, nil) }
        guard code == 200 else { return (.failed(message: message), nil) }
        return (.done, object?["data"] as? [String: Any])
    }

    /// The server's own switch for this player (`POST api/config/features`, `communityPostWrite`), the read 漫游's 发到广场
    /// uses too. The answer of a player who left meanwhile is dropped.
    func l01PostWritingClosed() async -> Bool? {
        guard let session, let owner = session.account?.id else { return nil }
        let features: SquareCommunityFeatures? = try? await session.squareReader.communityFeatures()
        guard let features, session.account?.id == owner else { return nil }
        return !features.write
    }

    /// MP utils/post-feed-actions.js `follow` (「+」 on a card): `POST api/user/follow/action` through the social
    /// coordinator the profile page uses (`L15AccountProfileLive.setFollow`). It reads the author first: already
    /// followed sends nothing. Only follows; the profile unfollows.
    func l01FollowAuthor(memberID: Int) async -> CheinSafetyResult {
        guard let session, session.account != nil else { return .signedOut }
        guard memberID > 0 else { return .failed(message: nil) }
        let coordinator: SocialActionCoordinator = session.socialActionCoordinator
        let identity: SocialAccountIdentity = coordinator.identity
        guard identity.accountID != nil else { return .signedOut }
        let target: SocialActionTarget = .member(memberID)
        let review: SocialActionReview
        do {
            review = try await coordinator.prepare(.toggleFollow, target: target, ownerID: UUID(), expectedIdentity: identity)
        } catch {
            return coordinator.identity == identity ? .failed(message: nil) : .signedOut
        }
        if review.snapshot.profile?.isFollowed == true {
            coordinator.cancel(review)
            return .done
        }
        guard coordinator.identity == identity else {
            coordinator.cancel(review)
            return .signedOut
        }
        await coordinator.confirm(review)
        switch coordinator.state(target: target) {
        case .acknowledged(let receipt):
            if let followed = receipt.followed, !followed { return .unconfirmed }
            return .done
        case .notSent:
            return .failed(message: nil)
        case .rejected:
            return .failed(message: coordinator.refusal(target: target))
        default:
            return .unconfirmed
        }
    }

    func l01ClubRepost(postID: Int, reposted: Bool, count: Int) async -> L01RepostAnswer {
        guard postID > 0 else { return .failed(.failed(message: nil)) }
        let key = String(postID)
        let shown = ClubPostRepostToggle.State(reposted: reposted, count: count)
        guard let ticket = repostToggle.begin(postID: key, rows: [.init(id: key, isCommunity: false, state: shown)]) else { return .busy }
        let answer = await sendClubPostWrite(path: ticket.endpoint.rawValue, body: ["postId": postID])
        switch answer.0 {
        case .done:
            let data: [String: Any]? = answer.1
            let response = ClubPostRepostToggle.Response(code: 200, message: nil, reposted: data?["reposted"] as? Bool,
                                                         repostCount: data?["repostCount"] as? Int)
            switch repostToggle.resolve(ticket, result: .response(response)) {
            case .applied(let state):
                return .done(L01FeedRepost(reposted: state.reposted, count: state.count))
            case .ignored:
                return .busy
            case .rolledBack, .rolledBackNetwork:
                // A 200 without the state (`changeRepost` always sends it): the change may have happened.
                return .failed(.unconfirmed)
            }
        case .failed(let message):
            _ = repostToggle.resolve(ticket, result: .response(.init(code: nil, message: message, reposted: nil, repostCount: nil)))
            return .failed(.failed(message: message))
        case .signedOut, .unconfirmed:
            _ = repostToggle.resolve(ticket, result: .networkFailure)
            return .failed(answer.0)
        }
    }

    func l01ClubLike(postID: Int, liked: Bool) async -> CheinSafetyResult {
        guard postID > 0 else { return .failed(message: nil) }
        let answer = await sendClubPostWrite(path: "api/club/post/like", body: ["liked": liked, "postId": postID])
        guard answer.0 == .done else { return answer.0 }
        // `postLike` answers the state it set; without it the result is not known.
        guard let state = answer.1?["liked"] as? Bool else { return .unconfirmed }
        return state == liked ? .done : .unconfirmed
    }

    /// 主页 › 帖文 (decision 7, 12-24): the same reader as 个人主页's own posts (`L15AccountProfileLive.selfPosts`,
    /// `ProfileAuthorPostsRefreshController`), drawn with the feed's card.
    /// 主页 › 帖文 keeps one author-posts controller for the signed-in account, so 更多 adds the next page
    /// (`ProfileAuthorPostsRefreshController.loadMore`, as the member profile does). Another account starts over.
    private var ownPostsFeed: ProfileAuthorPostsRefreshController?
    private var ownPostsFeedOwner: Int?

    func l01OwnPosts(more: Bool) async -> CheinLoad<L01LiveOwnPosts> {
        guard let session, let owner = session.account?.id, owner > 0 else { return .failed(message: L01LiveFail.signedOut) }
        let accountReader: SocialAccountSessionReader = session.socialAccountReader
        let squareReader = session.squareReader
        let controller: ProfileAuthorPostsRefreshController
        if more, ownPostsFeedOwner == owner, let retained = ownPostsFeed, retained.pagination.hasLoadedPage {
            controller = retained
            await controller.loadMore(memberID: owner, accountReader: accountReader, squareReader: squareReader)
        } else {
            controller = ProfileAuthorPostsRefreshController()
            await controller.refresh(memberID: owner, accountReader: accountReader, squareReader: squareReader)
            // Only a first page that came back takes over: after a failed pull the shown list keeps its next page.
            if controller.error == nil, controller.pagination.hasLoadedPage, session.account?.id == owner {
                ownPostsFeed?.retire()
                ownPostsFeed = controller
                ownPostsFeedOwner = owner
            }
        }
        // No page (a read the session cut off leaves no error): not read, never 还没有帖文.
        guard controller.error == nil, controller.pagination.hasLoadedPage, session.account?.id == owner else {
            return .failed(message: "")
        }
        let context = ProfileAuthorPostsContext(memberID: owner, accountReader: accountReader, squareReader: squareReader)
        let posts: [SquarePost] = controller.visibleRows(for: context)
        let rows = posts.map { L01FrameLive.livePost($0, viewer: owner) }
        return rows.isEmpty ? .empty : .loaded(L01LiveOwnPosts(rows: rows, hasMore: controller.pagination.hasMore))
    }

    // MARK: 模板

    /// QA-569: a tab opened at launch asks before the saved sign-in is confirmed. The answer then belongs to a viewer who
    /// is gone and is dropped, which is no failure to show. Waits for the restored session (at most 35 s, as 首页 does),
    /// and reads again when the viewer changed during the read.
    private func settled<Value: Sendable>(_ read: @MainActor () async -> CheinLoad<Value>) async -> CheinLoad<Value> {
        guard let session else { return await read() }
        var waits = 0
        while !session.restorationFinished, waits < 350 {
            if Task.isCancelled { return .loading }
            waits += 1
            try? await Task.sleep(nanoseconds: 100_000_000)
        }
        for _ in 0..<2 {
            let stamp: UInt64 = session.sessionRevision, viewer: UInt64 = session.compositionViewerRevision
            let result: CheinLoad<Value> = await read()
            if Task.isCancelled || (session.sessionRevision == stamp && session.compositionViewerRevision == viewer) { return result }
        }
        return await read()
    }

    func l01Templates() async -> CheinLoad<L01LiveTemplates> { await settled { await self.readTemplates() } }

    private func readTemplates() async -> CheinLoad<L01LiveTemplates> {
        guard let session, session.isConfigured else { return .failed(message: "") }
        async let topicsRead = try? session.discoveryTopicTemplates()
        async let playsRead = try? session.discoveryPlayTemplates(keyword: "", packType: .single)
        async let categoriesRead = try? session.discoveryCategories(type: 4)
        guard let topics: [DiscoveryTopicTemplate] = await topicsRead else { return .failed(message: "") }
        let playsAnswer: [DiscoveryPlayTemplate]? = await playsRead
        let plays: [DiscoveryPlayTemplate] = playsAnswer ?? []
        let categories: [DiscoveryCategory] = await categoriesRead ?? []
        let value = L01LiveTemplates(
            themes: topics.map(L01FrameLive.theme),
            games: plays.map(L01FrameLive.game),
            chips: categories.map { L01LiveChip(id: String($0.id), name: $0.name) },
            gamesRead: playsAnswer != nil
        )
        if value.isEmpty { return value.gamesRead ? .empty : .failed(message: "") }
        return .loaded(value)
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

    /// MP `unfinishedRoam`: the journal `L03RoamLiveLive.walkStatus` reads; a finish on its way is not a walk to go on with.
    var l01WalkUnfinished: Bool {
        guard let session, session.account != nil else { return false }
        let status: RoamLocalWalkStatus? = try? session.roamExperienceReader.localWalkStatus()
        return status == .unfinished
    }

    func l01Roam() async -> CheinLoad<L01LiveRoam> { await settled { await self.readRoam() } }

    private func readRoam() async -> CheinLoad<L01LiveRoam> {
        guard let session else { return .failed(message: "") }
        async let topicsRead = roamTopics(session)
        async let activitiesRead = roamNearby(session)
        async let teamsRead = roamTeams(session)
        let topics: [DiscoveryTopicTemplate]? = await topicsRead
        let nearby: [L01LiveActivity]? = await activitiesRead
        let teams: Int = await teamsRead
        guard topics != nil || nearby != nil else { return .failed(message: "") }
        let tickets: [L01LiveTemplate] = (topics ?? []).prefix(3).map(L01FrameLive.theme)
        var activities: [L01LiveActivity] = nearby ?? []
        // MP `_loadEntryFallback`: with no event near, the band shows public themes. A failed read is still a failure.
        if nearby?.isEmpty == true { activities = await publicThemes(session) }
        let value = L01LiveRoam(tickets: tickets, activities: activities, teams: teams, nearbyRead: nearby != nil)
        guard tickets.isEmpty && activities.isEmpty && teams == 0 else { return .loaded(value) }
        return nearby == nil ? .failed(message: "") : .empty
    }

    private func roamTopics(_ session: AppSession) async -> [DiscoveryTopicTemplate]? {
        guard session.isConfigured else { return nil }
        return try? await session.discoveryTopicTemplates()
    }

    /// MP `introTeamsLive`: how many teams `api/team/nearby` lists around the area already known. No area, a guest or a
    /// read that failed: 0, so the ticket says nothing. Never asks for the location.
    private func roamTeams(_ session: AppSession) async -> Int {
        guard session.account != nil, let area = session.roamArea else { return 0 }
        return await session.roamEntryTeams(area: area)?.count ?? 0
    }

    /// The first public themes (`api/topic/list`, as 发现 › 主题), eight as the mini-program; without a distance.
    private func publicThemes(_ session: AppSession) async -> [L01LiveActivity] {
        let reader = session.homeFeedReader
        guard session.restorationFinished, reader.isConfigured else { return [] }
        let query = HomeFeedQuery(kind: .topics, pageSize: 8)
        guard let page = try? await reader.page(query: query, number: 1) else { return [] }
        return Self.themeCards(page.items)
    }

    static func themeCards(_ items: [HomeFeedItem]) -> [L01LiveActivity] {
        var rows: [L01LiveActivity] = []
        for item in items {
            guard case .topic(let id) = item.id else { continue }
            rows.append(L01LiveActivity(
                id: String(id),
                title: item.name,
                startDate: "",
                place: L01FrameLive.nonempty(item.place) ?? "",
                distanceMeters: nil,
                coverURL: L01FrameLive.nonempty(item.imageURL),
                productType: item.productType,
                isTopic: true
            ))
        }
        return rows
    }

    /// nearby-1226: with an area known (`session.roamArea`), 附近活动 reads the activities around it
    /// (`api/roam/entry/nearby`, as the mini-program's roam tab does). Without an area, or when that read fails, QA-206:
    /// the open activities of `homeFeedReader` .nearby (read without a city), guests included; the
    /// public activity list is the last fallback. `nil` = every read failed.
    private func roamNearby(_ session: AppSession) async -> [L01LiveActivity]? {
        let entry = session.roamEntryNearbyReader
        if session.restorationFinished, session.roamArea != nil, entry.isConfigured, let rows = try? await entry.entryNearby() {
            return Self.nearAreaActivities(rows)
        }
        let reader = session.homeFeedReader
        if session.restorationFinished, reader.isConfigured, let items = try? await reader.section(.nearby) {
            return Self.roamActivities(items)
        }
        guard let rows: [ActivitySummary] = try? await session.activities(page: 1, keyword: "") else { return nil }
        return rows.prefix(6).map { row in
            L01LiveActivity(
                id: String(row.id),
                title: row.name,
                startDate: Self.placeText(row.startDate, row.placeTime) ?? "",
                place: L01FrameLive.nonempty(row.addressName) ?? L01FrameLive.nonempty(row.address) ?? "",
                distanceMeters: row.distanceMeters,
                coverURL: L01FrameLive.nonempty(row.imageURL),
                productType: row.productType
            )
        }
    }

    /// The activities around the area as 附近活动 cards, in the server's order, at most 6. Themes are left out, and what is
    /// over by Core's rule (`RoamEntryActivityCard.ended`).
    static func nearAreaActivities(_ rows: [RoamEntryActivity], now: Date = Date()) -> [L01LiveActivity] {
        let open: [RoamEntryActivity] = rows.filter { row in
            row.kind == "activity" && !RoamEntryActivityCard(activity: row, teams: [], now: now).ended
        }
        return open.prefix(6).map { row in
            L01LiveActivity(
                id: String(row.sourceID),
                title: row.title,
                startDate: row.startDate ?? "",
                place: L01FrameLive.nonempty(row.addressName) ?? "",
                distanceMeters: row.distance,
                coverURL: L01FrameLive.nonempty(row.coverURL),
                productType: row.productType
            )
        }
    }

    /// QA-206: the reader's nearby activities as 附近活动 cards (topics are left out), at most 6, first occurrence kept.
    static func roamActivities(_ items: [HomeFeedItem]) -> [L01LiveActivity] {
        var seen = Set<Int>()
        var rows: [L01LiveActivity] = []
        for item in items {
            guard case .activity(let id) = item.id, seen.insert(id).inserted else { continue }
            rows.append(L01LiveActivity(
                id: String(id),
                title: item.name,
                startDate: Self.startText(item) ?? "",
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

    /// `city` ("上海") goes with the read as MP `city_keyword`; the reader's protocol has no city, so it travels in
    /// `HomeFeedService.homeCity`.
    func l01HomeSection(_ section: L01HomeSection, city: String?) async -> CheinLoad<[L01LiveHomeCard]> {
        // QA-197: before the session has restored, a read is not authorised yet; that is "still loading", not a failure.
        if session?.restorationFinished == false { return .loading }
        guard let reader = session?.homeFeedReader, reader.isConfigured else { return .failed(message: "") }
        // 附近 is the city's themes (as in the MP; Core reads every city's when it has none); without a city nothing is near.
        // Open activities have 发现 › 活动.
        if section == .nearby, city == nil { return .empty }
        let core: HomeFeedSection
        switch section {
        case .recommended: core = .recommended
        case .nearby: core = .nearby
        case .upcoming: core = .upcoming
        }
        do {
            let items = try await HomeFeedService.$homeCity.withValue(city) { try await reader.section(core) }
            var seen = Set<HomeFeedDestination>()
            let rows = items.filter { seen.insert($0.id).inserted }.map { L01FrameLive.homeCard($0, upcoming: section == .upcoming) }
            return rows.isEmpty ? .empty : .loaded(rows)
        } catch {
            return Self.homeLoadIsCancelled(error) ? .loading : .failed(message: "")
        }
    }

    var l01HomeReady: Bool { session?.restorationFinished != false }

    /// Decision 13: the same check as 设置's 我的申诉 / 我的举报 rows (`L15SettingsLive.helpAvailable`).
    func l01HelpEntryOpen(_ route: String) -> Bool {
        guard let session else { return false }
        return L15SettingsLive.helpAvailable(route, session: session)
    }

    /// club-links-1224: 创建俱乐部 / 成为主理人 on 俱乐部 and the channel rail, by the same check as 设置's row.
    var l01ClubHostingOpen: Bool {
        guard let session else { return false }
        return L15SettingsLive.clubHostingOpen(session)
    }

    /// 首页 without a chosen city: the located city, only where nothing has to be asked. The system permission must be
    /// granted already, the 首页 location consent (MP `getHomeCityLocation`) on record and not declined here; then one
    /// foreground fix is matched on the device to the nearest supported city (the coordinate is never sent).
    func l01LocatedCity() async -> String? {
        guard let session, UsageConsentEnvironment.policy.granted else { return nil }
        let status = CLLocationManager().authorizationStatus
        guard status == .authorizedWhenInUse || status == .authorizedAlways,
              !HomeCityLocationDeclineStore.read(),
              let account = session.account, account.id > 0, session.token != nil,
              session.composition.isAccountComplianceEnabled,
              let coordinator = session.accountComplianceCoordinator,
              let baseline = try? await coordinator.latestHomeCityLocationConsent(),
              !HomeCityLocationConsentRecord.isRevoked(baseline),
              !HomeCityLocationConsentRecord.shouldAsk(baseline) else { return nil }
        guard let fix = try? await session.cityCaptureFix()() else { return nil }
        return HomeCityCentre.nearest(to: fix.coordinate)
    }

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
            let rows = result.items.map { L01FrameLive.homeCard($0) }
            if rows.isEmpty && page == 1 { return .empty }
            return .loaded(L01LiveHomePage(cards: rows, hasMore: result.hasMore && !rows.isEmpty))
        } catch {
            return Self.homeLoadIsCancelled(error) ? .loading : .failed(message: "")
        }
    }

    func l01HomeCounts() async -> L01LiveHomeCounts {
        guard let session, session.isSignedIn else { return L01LiveHomeCounts(unread: nil, tickets: nil) }
        async let unread = unreadMessages(session)
        async let tickets = usableTickets(session)
        return await L01LiveHomeCounts(unread: unread, tickets: tickets)
    }

    private func unreadMessages(_ session: AppSession) async -> Int? {
        let inbox: MessagingSessionReader = session.messagingReader
        guard inbox.isConfigured, let rows = try? await inbox.messagingConversations() else { return nil }
        return Self.unreadTotal(rows)
    }

    /// The bell counts what 通知 lists (`L02DiscoverLive.notices`): a conversation of a kind the app does not know has no
    /// row there, so its unread messages could never be read away.
    static func unreadTotal(_ rows: [MessagingConversation]) -> Int {
        rows.filter { $0.kind != .unknown }.reduce(0) { $0 + max(0, $1.unread ?? 0) }
    }

    private func usableTickets(_ session: AppSession) async -> Int? {
        guard let wallet = try? await session.ticketWalletReader.ticketWallet() else { return nil }
        return wallet.tickets.filter(\.isLeftToPlay).count
    }

    /// The server's start text at the place; unchanged while the server names no zone (#1379).
    static func placeText(_ raw: String?, _ place: PlaceTimeFields) -> String? {
        CheinPlaceTime.wallText(utc: place.startAtUtc, chinaText: raw, timezone: place.timezone) ?? raw
    }

    /// The same for a feed row. A theme has no zone field: its text stays.
    static func startText(_ item: HomeFeedItem) -> String? {
        guard case .activity(let activity) = item else { return item.startDate }
        return placeText(item.startDate, activity.placeTime)
    }

    private static func homeCard(_ item: HomeFeedItem, upcoming: Bool = false) -> L01LiveHomeCard {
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
        if let raw = startText(item), !raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            // The server's wall-clock text goes as it is: the page writes it in its language (`L01Live.startCopy`). Only an
            // instant with its own zone is written here, in the app's language, not the phone's.
            let locale = Locale(identifier: CheinNativeUI.currentLang == .en ? "en" : "zh-Hans")
            time = HomeFeedDate.parse(raw) == nil ? raw : HomeFeedDate.display(raw, locale: locale)
        }
        var price: Int?
        if let amount = item.amount {
            let value = NSDecimalNumber(decimal: amount).doubleValue
            if value.isFinite, value >= 0 { price = Int(value.rounded(.up)) }
        }
        var stops: Int?
        if case .topic(let topic) = item { stops = topic.locationCount }
        var opensAt: Date?
        if upcoming, case .activity(let activity) = item {
            opensAt = CheinPlaceTime.moment(utc: activity.placeTime.startAtUtc, chinaText: item.startDate)
        }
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
            stops: stops,
            opensAt: opensAt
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
    /// (`ownedOrderReader`, first page) and the stamp total, read at the same time (`L01ProfileRead`). A part that cannot
    /// be read stays nil; only a failure of all of them fails.
    func l01Profile() async -> CheinLoad<L01LiveProfile> {
        guard let session, let owner = session.account?.id, owner > 0 else { return .failed(message: "") }
        async let litRead = Self.litBadges(session, owner: owner)
        let read = await L01ProfileRead.parts(
            isCurrent: { session.account?.id == owner },
            hasGrowth: { (overview: GrowthCenterOverview) in overview.center.value != nil || overview.progress.value != nil },
            profile: { await self.ownProfile(session, owner: owner) },
            growth: { await self.growthOverview(session) },
            orders: { try? await session.ownedOrderReader.profileOrderHistory(pageNum: 1) },
            stamps: { await self.stampTotal() })
        let lit: Int? = await litRead
        guard let read else { return .failed(message: "") }
        let profile: SocialPublicProfile? = read.profile
        let center: GrowthCenterRecord? = read.growth?.center.value
        let progress: GrowthPlayProgress? = read.growth?.progress.value
        let rank: Int? = read.growth?.rank.value?.me.rank
        let stamps: Int? = read.stamps
        var orders: [L01LiveOrderCard]?
        if let page: ProfileOrderPage = read.orders {
            let now = Date()
            orders = page.rows.prefix(6).map { row in
                let (state, tone) = L01FrameLive.orderStatus(row.historyState(now: now))
                // The word of the order page and the ticket (QA-442): a play pass that can be used is not 未开始.
                let status: CheinCopy = L13LiveMap.statusTag(row.historyTagKey(now: now)) ?? state
                return L01LiveOrderCard(
                    id: String(row.id),
                    title: L01FrameLive.nonempty(row.title) ?? "",
                    coverURL: L01FrameLive.nonempty(row.coverURL),
                    startDate: L01FrameLive.nonempty(Self.placeText(row.startDate, row.placeTime)),
                    amount: row.actualPaidAmount,
                    free: L13LiveMap.isFree(row),
                    status: status,
                    tone: tone
                )
            }
        }
        return .loaded(L01LiveProfile(
            // QA-100: "Lv.N 城市探索者" is the exploration level the passport shows (growth center / progress). The account
            // profile's level counts something else: without a growth read there is no level, as on the own profile page.
            level: GrowthCenterFormatting.nonnegative(center?.level ?? progress?.level),
            city: L01FrameLive.nonempty(profile?.city),
            following: GrowthCenterFormatting.nonnegative(profile?.following),
            followers: GrowthCenterFormatting.nonnegative(profile?.followers),
            intro: L01FrameLive.nonempty(profile?.introduction) ?? "",
            joinDate: L01FrameLive.nonempty(profile?.joinDate),
            streakDays: GrowthCenterFormatting.nonnegative(progress?.streakDays),
            experience: GrowthCenterFormatting.nonnegative(center?.experience),
            points: GrowthCenterFormatting.nonnegative(center?.points),
            pointsRank: rank,
            badgeCount: lit,
            orders: orders,
            stamps: stamps,
            rankRead: read.growth?.rank.value != nil,
            aboutRead: profile != nil
        ))
    }

    /// `playerGapService` exists only with the reviewed player grant, which names `api/user/player-code`.
    var l01PlayerCodeOpen: Bool { session?.playerGapService != nil }

    func l01PlayerCode() async -> CheinLoad<L01LivePlayerCode> {
        guard let session, let owner = session.account?.id, owner > 0, let service = session.playerGapService else {
            return .failed(message: "")
        }
        let picture: URL? = await service.playerCode()
        guard session.account?.id == owner, let picture else { return .failed(message: "") }
        // The link of 成长 › 邀请 (`L16GrowthLive.inviteLink`): MP myinvite shares `/pages/index/index?inviter=<userId>`.
        return .loaded(L01LivePlayerCode(pictureURL: picture.absoluteString,
                                         inviteLink: CheinShareLink.link("pages/index/index?inviter=\(owner)")))
    }

    private func ownProfile(_ session: AppSession, owner: Int) async -> SocialPublicProfile? {
        let reader: SocialAccountSessionReader = session.socialAccountReader
        guard reader.isConfigured, let read = try? await reader.publicProfile(memberID: owner), read.id == owner else { return nil }
        return read
    }

    private func growthOverview(_ session: AppSession) async -> GrowthCenterOverview? {
        let reader = session.growthCenterReader
        guard reader.isAuthenticated else { return nil }
        return try? await reader.overview()
    }

    /// 徽章墙 row: the number the wall itself shows (its lit identities and its medals). Nil when the wall cannot be read
    /// in full, so the row never shows another number than the page behind it.
    /// The badge wall's own number, for 我的 and 成长中心 (QA-588).
    static func litBadges(_ session: AppSession, owner: Int) async -> Int? {
        let reader = session.profileReader
        guard reader.identity != nil, reader.isConfigured,
              let wall: ProfileBadgeWall = try? await reader.profileBadges(),
              session.account?.id == owner, !wall.isPartial else { return nil }
        return wall.identities.filter { $0.unlocked }.count + (wall.medals ?? []).count
    }

    // MARK: 印章

    func l01StampTotal() async -> CheinLoad<Int> {
        guard let total = await stampTotal() else { return .failed(message: "") }
        return .loaded(total)
    }

    /// 首页 印章册 (decision 2, 12-24): the newest visible stamps of the same album the passport's 集邮册 lists (reader
    /// choice as `stampTotal`), with the server total. `.empty` when the account has none; `.failed` when signed out or
    /// the read failed.
    func l01StampSeals(limit: Int) async -> CheinLoad<L01LiveStampSeals> {
        guard let session, let owner = session.account?.id, owner > 0 else { return .failed(message: "") }
        let reader: any RoamExperienceReading
        if session.roamAlbumMetadataReader.isConfigured {
            reader = session.roamAlbumMetadataReader
        } else {
            reader = session.roamExperienceReader
        }
        guard reader.identity != nil, reader.isConfigured,
              let page: RoamAlbumPage = try? await reader.album(page: 1, pageSize: min(max(limit, 1), 100)),
              session.account?.id == owner else { return .failed(message: "") }
        let captions = page.list.filter { $0.isVisible }.map { $0.caption ?? "" }
        if page.total == 0 && captions.isEmpty { return .empty }
        return .loaded(L01LiveStampSeals(total: page.total, captions: captions))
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
        async let summaryRead = try? session.roamPassportHistoryReader.summary()
        async let growthRead = growthOverview(session)
        let summary: RoamPassportServerSummary? = await summaryRead
        let overview: GrowthCenterOverview? = await growthRead
        let center: GrowthCenterRecord? = overview?.center.value
        let progress: GrowthPlayProgress? = overview?.progress.value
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

/// The four reads behind 主页, started together. nil when the account changed while they ran (the result belongs to
/// nobody) or when every part is missing; otherwise each part on its own may be nil.
@MainActor
enum L01ProfileRead {
    static func parts<Profile, Growth, Orders>(
        isCurrent: @MainActor () -> Bool,
        hasGrowth: @MainActor (Growth) -> Bool,
        profile: @escaping @MainActor () async -> Profile?,
        growth: @escaping @MainActor () async -> Growth?,
        orders: @escaping @MainActor () async -> Orders?,
        stamps: @escaping @MainActor () async -> Int?
    ) async -> (profile: Profile?, growth: Growth?, orders: Orders?, stamps: Int?)? {
        async let profileRead = profile()
        async let growthRead = growth()
        async let ordersRead = orders()
        async let stampsRead = stamps()
        let read = await (profile: profileRead, growth: growthRead, orders: ordersRead, stamps: stampsRead)
        guard isCurrent() else { return nil }
        guard read.profile != nil || read.growth.map(hasGrowth) == true || read.orders != nil || read.stamps != nil else { return nil }
        return read
    }
}

// MARK: - 小组件 (widgets-gallery) · u3 12-22

/// The gallery's previews show what the widgets show: the same App Group sections the widget extension reads
/// (`QuestWidgetStore`, Core/QuestWidgetBoard.swift), with the same expiry. Reads only; nothing is written or reloaded.
/// Signed out: nil, so every preview shows its widget's empty face.
@MainActor
final class U3WidgetsGalleryLive: U3WidgetsGalleryData {
    private weak var session: AppSession?

    init(session: AppSession) {
        self.session = session
    }

    func u3WidgetValues(now: Date) -> U3WidgetValues? {
        guard let session, session.isSignedIn else { return nil }
        return Self.values(now: now)
    }

    static func values(now: Date) -> U3WidgetValues {
        let stop = QuestWidgetStore.read(now: now)
        let event = QuestWidgetStore.section(QuestWidgetBoard.Event.self, key: QuestWidgetStore.eventKey)
        let days = QuestWidgetStore.section(QuestWidgetBoard.RoamDays.self, key: QuestWidgetStore.roamDaysKey)
        let city = QuestWidgetStore.section(QuestWidgetBoard.CityProgress.self, key: QuestWidgetStore.cityProgressKey)
        let community = QuestWidgetStore.section(QuestWidgetBoard.Community.self, key: QuestWidgetStore.communityKey)
        return U3WidgetValues(
            nextStop: stop.map { snapshot in
                U3WidgetValues.NextStop(
                    title: snapshot.title, stopName: snapshot.stopName,
                    stopIndex: snapshot.stopIndex, stopCount: snapshot.stopCount,
                    mode: snapshot.mode.flatMap { mode in U3WidgetValues.NextStop.Mode(rawValue: mode.rawValue) }
                )
            },
            // `QuestEventProvider.current`: an event leaves the widget three hours after its start.
            event: event.flatMap { stored in
                stored.expiresAt > now
                    ? U3WidgetValues.Event(title: stored.title, startsAt: stored.startsAt, place: stored.place)
                    : nil
            },
            roamDays: days?.days ?? [],
            city: city.map { stored in
                U3WidgetValues.City(cityName: stored.cityName, revealed: stored.revealed, stamps: stored.stamps)
            },
            community: community.map { stored in
                U3WidgetValues.Community(unread: stored.unread, clubName: stored.clubName, clubNewPosts: stored.clubNewPosts)
            }
        )
    }
}

@MainActor
enum L01FrameLiveRegistration {
    static func register(_ session: AppSession) {
        CheinData.register(L01FrameData.self, L01FrameLive(session: session))
        CheinData.register(U3WidgetsGalleryData.self, U3WidgetsGalleryLive(session: session))
    }
}
