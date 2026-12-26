import SwiftUI
import CheinRoute
import L02Discover
import L06Messages

/// Live data for the L02Discover part-b pages (square · my-likes · notifications · notify-settings · scan-entry),
/// built from the same `AppSession` readers and Core services the retired screens used:
/// - square: `SessionSquareBrowserView` → `session.squareReader` + `session.socialActionCoordinator`
/// - my-likes: `MPFavoritesLinkHost` → `session.profileFavoritesReader`, `makeTopicUnlikeController`,
///   `makeProfileFavoriteRemovalController`
/// - notifications: `SessionMessagingHome` → `session.messagingReader`
/// - notify-settings: `PlayerNotificationSettings` → `NativeNotificationPermissionAdapter`
/// - scan-entry: `PlayerCodeEntry` → `NativeQRScanner`, `ScanRouter`, `NativeEntryLandingView`
@MainActor final class L02DiscoverSocialLive: L02DiscoverSocialData {
    private let session: AppSession
    /// Posts last read, so a write knows the post's generation and the removal controller gets the row it reviewed.
    private var squarePosts: [Int: SquarePost] = [:]
    private var savedPosts: [Int: SquarePost] = [:]
    private var savedScope: UUID?
    private let ownerID = UUID()
    /// Inbox conversations last read, by id, so a row write reviews the exact row the page showed.
    private var noticeRows: [Int: MessagingConversation] = [:]

    init(session: AppSession) {
        self.session = session
    }

    var isSignedIn: Bool { session.account != nil }

    // MARK: square

    func squarePost(id: String?) async -> CheinLoad<L02LiveSquarePost> {
        let reader = session.squareReader
        guard reader.isConfigured else { return .failed(message: "") }
        let post: SquarePost
        do {
            if let raw = id, let value = Int(raw), value > 0 {
                post = try await reader.squareDetail(id: value)
            } else {
                let page: SquareFeedPage = try await reader.squareFeed(query: SquareQuery(), cursor: nil)
                guard let first = page.items.first else { return .empty }
                post = first
            }
        } catch {
            if let failure = error as? SquareReadFailure, failure == .unavailable { return .empty }
            return .failed(message: "")
        }
        squarePosts[post.id] = post
        var rows: [SquareComment] = []
        var commentsFailed = false
        do {
            let page: SquareCommentPage
            if post.generation == .unknown {
                page = try await reader.squareComments(postID: post.id, pageNumber: 1)
            } else {
                page = try await reader.squareComments(route: SquareContentRoute(id: post.id, generation: post.generation), pageNumber: 1)
            }
            rows = page.items
        } catch {
            commentsFailed = true
        }
        let me: Int = session.account?.id ?? 0
        let comments: [L02LiveSquareComment] = rows.map { row in
            L02LiveSquareComment(id: String(row.id), author: Self.name(row.nickname), when: row.createTime,
                                 text: row.contents ?? "", likes: row.likeCount ?? 0, liked: row.isLiked == 1,
                                 mine: me > 0 && row.memberID == me, removed: row.lifecycle != "PUBLISHED",
                                 authorID: row.memberID > 0 ? row.memberID : nil)
        }
        return .loaded(L02LiveSquarePost(
            id: String(post.id), author: Self.name(post.nickname), when: post.createTime, text: post.contents ?? "",
            imageURLs: post.images, likes: post.likeCount ?? 0, liked: post.isLiked == 1,
            commentTotal: post.commentCount ?? rows.count, mine: me > 0 && post.memberID == me,
            comments: comments, commentsFailed: commentsFailed, authorID: post.memberID > 0 ? post.memberID : nil,
            legacy: post.generation == .legacySquare))
    }

    func squareLike(postID: String, on: Bool) async -> L02LiveWrite {
        guard let id = Int(postID), let post = squarePosts[id] else { return .failed(message: "") }
        let command: SocialActionCommand
        if post.generation == .communityV1 {
            command = .postAction(.like, enabled: on, requestID: UUID().uuidString)
        } else {
            // The legacy like endpoint toggles; only send it when it moves toward the requested state.
            guard (post.isLiked == 1) != on else { return .done }
            command = .legacyPostLike
        }
        return await social(command, target: .post(id))
    }

    func squareComment(postID: String, text: String) async -> L02LiveWrite {
        guard let id = Int(postID), let post = squarePosts[id] else { return .failed(message: "") }
        let command: SocialActionCommand = post.generation == .communityV1
            ? .communityComment(text: text, requestID: UUID().uuidString)
            : .comment(text: text)
        return await social(command, target: .post(id))
    }

    /// Same review → confirm path as the square screens; a write is never reported done without a receipt.
    private func social(_ command: SocialActionCommand, target: SocialActionTarget) async -> L02LiveWrite {
        guard session.account != nil else { return .signInRequired }
        let coordinator: SocialActionCoordinator = session.socialActionCoordinator
        let review: SocialActionReview
        do {
            review = try await coordinator.prepare(command, target: target, ownerID: ownerID, expectedIdentity: coordinator.identity)
        } catch let block as SocialActionBlock {
            return block == .signIn ? .signInRequired : .failed(message: "")
        } catch {
            return .failed(message: "")
        }
        await coordinator.confirm(review)
        switch coordinator.state(target: target, generation: command.requiredGeneration) {
        case .acknowledged:
            return .done
        case .notSent, .rejected, .idle:
            return .failed(message: "")
        default:
            return .unknown
        }
    }

    // MARK: my-likes

    func saved() async -> CheinLoad<L02LiveSaved> {
        guard session.account != nil else { return .failed(message: "") }
        let reader = session.profileFavoritesReader
        guard reader.isConfigured else { return .failed(message: "") }
        let scope = reader.scope
        let size = L02LiveSaved.pageSize
        do {
            async let postsRead = reader.favoritePosts(pageNumber: 1, pageSize: size)
            async let topicsRead = reader.favoriteTopics(pageNumber: 1, pageSize: size)
            let posts: AccountCollectionPostPage = try await postsRead
            let topics: TopicPage = try await topicsRead
            // The account changed while the pages were read: nothing of either is shown.
            guard reader.scope == scope else { return .failed(message: "") }
            savedScope = scope
            savedPosts = [:]
            for row in posts.rows { savedPosts[row.id] = row }
            let postRows: [L02LiveSavedPost] = posts.rows.map { Self.savedPost($0) }
            let topicRows: [L02LiveSavedTopic] = topics.rows.map { Self.savedTopic($0) }
            if postRows.isEmpty && topicRows.isEmpty { return .empty }
            // The page says 已加载全部 only when the server says nothing more is there; further pages: `savedPage`.
            return .loaded(L02LiveSaved(posts: postRows, topics: topicRows, postsHaveMore: posts.hasMore, topicsHaveMore: topics.hasMore,
                                        scope: scope.uuidString, postsTotal: nil, topicsTotal: topics.total))
        } catch {
            return .failed(message: "")
        }
    }

    /// 我的收藏 加载更多: the same readers as `saved()`, page 2 on. The answer names the account it was read for, so
    /// the page never merges rows of another one; the saved posts kept for 取消收藏 grow with each page.
    func savedPage(kind: String, page: Int, size: Int) async -> CheinLoad<L02LiveSavedPage> {
        guard session.account != nil, page > 1, size > 0 else { return .failed(message: "") }
        let reader = session.profileFavoritesReader
        guard reader.isConfigured else { return .failed(message: "") }
        let scope = reader.scope
        do {
            if kind == "topic" {
                let topics: TopicPage = try await reader.favoriteTopics(pageNumber: page, pageSize: size)
                guard reader.scope == scope else { return .loaded(L02LiveSavedPage(scope: reader.scope.uuidString)) }
                return .loaded(L02LiveSavedPage(topics: topics.rows.map { Self.savedTopic($0) }, total: topics.total, scope: scope.uuidString))
            }
            guard kind == "post" else { return .failed(message: "") }
            let posts: AccountCollectionPostPage = try await reader.favoritePosts(pageNumber: page, pageSize: size)
            guard reader.scope == scope, savedScope == scope else { return .loaded(L02LiveSavedPage(scope: reader.scope.uuidString)) }
            for row in posts.rows where savedPosts[row.id] == nil { savedPosts[row.id] = row }
            return .loaded(L02LiveSavedPage(posts: posts.rows.map { Self.savedPost($0) }, more: posts.serverHasMore, scope: scope.uuidString))
        } catch {
            return .failed(message: "")
        }
    }

    private static func savedPost(_ row: SquarePost) -> L02LiveSavedPost {
        L02LiveSavedPost(id: String(row.id), author: Self.name(row.nickname), when: row.createTime,
                         text: row.contents ?? "", likes: row.likeCount ?? 0, comments: row.commentCount ?? 0,
                         imageURL: row.images.first, authorAvatar: Self.picture(row.avatar),
                         legacy: row.generation == .legacySquare, authorID: row.memberID > 0 ? row.memberID : nil)
    }

    private static func savedTopic(_ row: TopicSummary) -> L02LiveSavedTopic {
        let detail: String = row.favoriteCategoryText ?? row.addressName ?? ""
        return L02LiveSavedTopic(id: String(row.id), name: row.name, detail: detail, imageURL: row.imageURL)
    }

    func unsave(kind: String, id: String) async -> L02LiveWrite {
        guard session.account != nil else { return .signInRequired }
        guard let value = Int(id), value > 0 else { return .failed(message: "") }
        if kind == "topic" {
            guard let controller = session.makeTopicUnlikeController(),
                  let request = controller.request(topicID: value) else { return .failed(message: "") }
            await controller.confirm(request)
            switch controller.phase {
            case .removed:
                controller.dismissResult()
                return .done
            case .failed(_, let message):
                controller.dismissResult()
                return .failed(message: message ?? "")
            default:
                return .unknown
            }
        }
        let reader = session.profileFavoritesReader
        guard let post = savedPosts[value], let scope = savedScope, reader.scope == scope,
              let controller = session.makeProfileFavoriteRemovalController(scope: scope),
              let request = controller.begin(post: post, collectionScope: scope) else { return .failed(message: "") }
        await controller.prepare(request)
        if controller.phase == .reviewed, let review = controller.review {
            await controller.confirm(review)
        }
        switch controller.phase {
        case .removed:
            savedPosts[value] = nil
            return .done
        case .failed:
            return .failed(message: "")
        default:
            return .unknown
        }
    }

    // MARK: notifications

    func notices() async -> CheinLoad<[L02LiveNotice]> {
        guard session.account != nil else { return .failed(message: "") }
        let reader: MessagingSessionReader = session.messagingReader
        guard reader.isConfigured else { return .failed(message: "") }
        do {
            // A conversation of a kind the app does not know has no chat that can open it: it is not listed.
            let rows: [MessagingConversation] = try await reader.messagingConversations().filter { $0.kind != .unknown }
            var byID: [Int: MessagingConversation] = [:]
            for row in rows { byID[row.id] = row }
            noticeRows = byID
            if rows.isEmpty { return .empty }
            // The device block list of the signed-in account, as the chat uses it; read now, no request.
            let safety = session.makeUGCSafetyContext()
            _ = safety.isBlocked(memberID: nil)
            let blocked = safety.blockedStore.blockedMemberIDs
            return .loaded(rows.map { row in Self.notice(row, blocked: blocked) })
        } catch {
            return .failed(message: "")
        }
    }

    /// An inbox conversation as a notice row. Every row opens its own conversation (L06 `im-chat` with
    /// `params["conversation"]`, which shows the session's live chat).
    static func notice(_ row: MessagingConversation, blocked: Set<Int>) -> L02LiveNotice {
        let kind: Int
        let symbol: String
        switch row.kind {
        case .direct:
            kind = 1
            symbol = "bubble.left"
        case .group:
            kind = 1
            symbol = "person.3"
        case .merchant:
            kind = 3
            symbol = "storefront"
        case .system, .unknown:
            kind = 3
            symbol = "megaphone"
        }
        // The second line is the last message through Core's one rule; no line is an empty body, never the kind of chat.
        let zh = MessagingConversationLine.line(for: row, blockedMemberIDs: blocked, language: .zh)
        let en = MessagingConversationLine.line(for: row, blockedMemberIDs: blocked, language: .en)
        // A conversation without a name is titled by its kind, as im-list does (U3ImListView.liveConv).
        let fallback: (zh: String, en: String)
        switch row.kind {
        case .system: fallback = ("城瘾小助手", "Chein Helper")
        case .merchant: fallback = ("商家", "Merchant")
        case .group: fallback = ("队伍", "Team")
        case .direct, .unknown: fallback = ("城瘾玩家", "Chein player")
        }
        let nickname = row.counterparty?.nickname?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let moment = L02NoticeTime.parse(row.lastMessageAt)
        return L02LiveNotice(id: "im-\(row.id)", kind: kind, unread: (row.unread ?? 0) > 0, symbol: symbol,
                             title: nickname.isEmpty ? fallback.zh : nickname, body: zh ?? "",
                             when: moment.map { L02NoticeTime.text($0, english: false) } ?? "",
                             page: "im-chat", param: String(row.id),
                             whenEN: moment.map { L02NoticeTime.text($0, english: true) },
                             bodyEN: en ?? "",
                             titleEN: nickname.isEmpty ? fallback.en : nickname)
    }

    // MARK: notifications · row writes (MessagingHomeView.rowSwipeActions: IMConversationRowActions + IMSafetyCoordinator)

    func noticeRead(param: String) async -> L02LiveWrite {
        guard session.account != nil else { return .signInRequired }
        guard let id = Int(param), id > 0, let row = noticeRows[id] else { return .failed(message: "") }
        // Already read on the server: nothing to send.
        if (row.unread ?? 0) <= 0 { return .done }
        return await noticeRowWrite(row, action: .markRead)
    }

    func noticeMute(param: String) async -> L02LiveWrite {
        guard session.account != nil else { return .signInRequired }
        guard let id = Int(param), id > 0, let row = noticeRows[id] else { return .failed(message: "") }
        // An absent muted value is unknown; the old inbox offers no mute for it either.
        guard let muted: Bool = row.muted else { return .failed(message: "") }
        if muted { return .done }
        return await noticeRowWrite(row, action: .setMuted(true))
    }

    func noticeHide(param: String) async -> L02LiveWrite {
        guard session.account != nil else { return .signInRequired }
        guard let id = Int(param), id > 0 else { return .failed(message: "") }
        guard let owner: IMSafetyCoordinator = session.imExpandedNavigation.safetyCoordinator?(id) else { return .failed(message: "") }
        let action: IMSafetyAction = .hide(conversationID: id)
        guard owner.permits(action) else { return .failed(message: "") }
        if case .outcomeUnknown = owner.visibleState {
            // Resend the exact reviewed hide (same request id), as the old review sheet does.
            await owner.retryUnchanged()
        } else {
            guard owner.review(action) else { return .failed(message: "") }
            await owner.confirm()
        }
        if case .outcomeUnknown = owner.visibleState { await owner.verify() }
        switch owner.visibleState {
        case .acknowledged:
            noticeRows[id] = nil
            CheinData.resolve((any U3ChatLiveData).self)?.forget(conversationID: id)
            return .done
        case .outcomeUnknown, .verifying, .submitting:
            return .unknown
        case .rejected(_, let message):
            return .failed(message: message ?? "")
        default:
            owner.cancelReview()
            return .failed(message: "")
        }
    }

    private func noticeRowWrite(_ row: MessagingConversation, action: IMConversationRowAction) async -> L02LiveWrite {
        let reader: MessagingSessionReader = session.messagingReader
        guard let identity: MessagingReadIdentity = reader.identity,
              let coordinator: IMExpandedCoordinator = session.imExpandedNavigation.coordinator(row.id) else {
            return .failed(message: "")
        }
        let actions = IMConversationRowActions(conversation: row, identity: identity, coordinator: coordinator, reader: reader)
        guard actions.prepare(action) else { return .failed(message: "") }
        // prepare() re-presents a different pending action on this row; never report that one as this write.
        guard actions.action == action else { return .unknown }
        if case .outcomeUnknown = actions.state {
            // A pending write on this row is resent unchanged instead of starting a new one.
            return await actions.retryUnchanged() ? .done : .unknown
        }
        if await actions.confirm() { return .done }
        switch actions.state {
        case .outcomeUnknown, .submitting:
            return .unknown
        case .reviewing:
            actions.cancelReview()
            return .failed(message: "")
        default:
            return .failed(message: "")
        }
    }

    // MARK: notify-settings

    func pushStatus() async -> L02LivePushStatus {
        let adapter = NativeNotificationPermissionAdapter()
        guard let snapshot = try? await adapter.read() else { return .notDetermined }
        return Self.push(snapshot.authorization)
    }

    func requestPush() async -> L02LivePushStatus {
        let adapter = NativeNotificationPermissionAdapter()
        let before: L02LivePushStatus = await pushStatus()
        if before == .notDetermined {
            try? await adapter.requestFromUserAction()
        } else {
            try? await adapter.openSettingsFromUserAction()
        }
        return await pushStatus()
    }

    private static func push(_ value: NativeNotificationPermissionAuthorization) -> L02LivePushStatus {
        switch value {
        case .notDetermined: return .notDetermined
        case .denied: return .denied
        case .authorized, .provisional, .ephemeral: return .allowed
        case .unknown: return .notDetermined
        }
    }

    // MARK: scan-entry

    func scan(_ payload: String) -> L02LiveScan {
        let router = ScanRouter(links: NativeEntryLinkPolicy(verifiedHTTPSOrigins: AppSession.verifiedLinkOrigins()))
        guard case .entry(let intent) = router.route(payload) else { return .invalid }
        switch intent {
        case .content(let target):
            // links-native-1224: the one link table first; this lane's own map stays for what the table does not
            // open. links-next-1224: a city node opens the native poi-detail too, as the scan page and its link do:
            // it reads the same node (`api/city/nodes/{id}`) as the old place screen of the landing, on the approved page.
            if let request = NativeSessionLinkPage.request(intent) {
                return .open(page: request.page, params: request.params)
            }
            if let page = Self.page(target.kind) {
                return .open(page: page, params: ["id": String(target.id)])
            }
            return landing(intent)
        case .miniProgramPage:
            // links-native-1224: a mini-program page code opens its native page from the one link table (the same
            // page as its link and its notification); only a page without one opens the landing.
            if let request = NativeSessionLinkPage.request(intent) {
                return .open(page: request.page, params: request.params)
            }
            return landing(intent)
        case .teamInvitation:
            // links-next-1224: a team code opens 我的队伍 with its invitation sheet (signed in), as its link does; a
            // guest keeps the landing, which asks to sign in first.
            if let request = NativeSessionLinkPage.request(intent) {
                return .open(page: request.page, params: request.params)
            }
            return landing(intent)
        case .publicMerchant:
            // QA-554: a shop code opens the native member page; one with only the shop's number can't be opened (the landing says so).
            if let request = NativeSessionLinkPage.request(intent) {
                return .open(page: request.page, params: request.params)
            }
            return landing(intent)
        // A genuine 城瘾 code without a native page opens the app landing (NativeEntryLandingView): doors, shop
        // invitations and mini-program pages open their screen, a code that no longer parses says why
        // (NativeRouteErrorView). Only a payload the router does not recognise is "not a 城瘾 code".
        case .badge, .door, .merchantInvitation, .routeError:
            return landing(intent)
        }
    }

    func scanner(onCode: @escaping (String) -> Void) -> AnyView {
        AnyView(NativeQRScanner(onScan: onCode))
    }

    /// Same hand-off as the retired code entry: the session owns the entry, the landing shows it.
    private func landing(_ intent: NativeEntryIntent) -> L02LiveScan {
        session.receiveNativeIntent(intent)
        guard let entry = session.nativeEntry else { return .invalid }
        return .landing(AnyView(L02DiscoverSocialLanding(entry: entry, session: session)))
    }

    private static func page(_ kind: NativeContentTarget.Kind) -> String? {
        switch kind {
        case .activity: return "activity-detail"
        case .club: return "club-detail"
        case .topic: return "topic-detail"
        case .template: return "template-detail"
        case .post: return "post-detail"
        // A city node never reaches this map: the link table above opens poi-detail with its `id` (`L03RootParams`).
        case .poi: return nil
        case .roamSession: return nil
        }
    }

    /// A server picture address, or nil when it is blank.
    private static func picture(_ raw: String?) -> String? {
        let value = (raw ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }

    private static func name(_ raw: String?) -> String {
        let value = (raw ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? cheinLiveText("chein.live.player.fallbackName") : value
    }
}

/// The app landing for a scanned 城瘾 code without a native page (team invite, shop, door, badge, city node, roam
/// session, mini-program page, or a code that no longer opens). Closing it releases the entry.
@MainActor private struct L02DiscoverSocialLanding: View {
    let entry: NativeEntryPresentation
    @ObservedObject var session: AppSession
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NativeEntryLandingView(entry: entry, session: session, goHome: { dismiss() })
            .onChange(of: session.nativeEntry?.id) { _, id in
                if id != entry.id { dismiss() }
            }
            .onDisappear {
                if session.nativeEntry?.id == entry.id { session.dismissNativeEntry() }
            }
    }
}

@MainActor enum L02DiscoverSocialLiveRegistration {
    static func register(_ session: AppSession) {
        CheinData.register(L02DiscoverSocialData.self, L02DiscoverSocialLive(session: session))
    }
}

/// QA-156: inbox times as the mini-program shows them (刚刚 / N 分钟前 / HH:mm / 昨天 / M月d日 / yyyy/M/d) instead of the raw
/// server text. A time without an offset is read as Beijing wall clock, like the other server times; it is shown in the
/// phone's zone (`CheinZone` rule 1: a notification happened to the player).
enum L02NoticeTime {
    private static let shanghai = TimeZone(identifier: "Asia/Shanghai") ?? TimeZone(secondsFromGMT: 8 * 3600)!

    static func parse(_ raw: String?) -> Date? {
        guard let raw = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else { return nil }
        if let number = Double(raw), number > 0 {
            return Date(timeIntervalSince1970: number > 10_000_000_000 ? number / 1000 : number)
        }
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = iso.date(from: raw) { return date }
        iso.formatOptions = [.withInternetDateTime]
        if let date = iso.date(from: raw) { return date }
        let plain = DateFormatter()
        plain.locale = Locale(identifier: "en_US_POSIX")
        plain.timeZone = shanghai
        for pattern in ["yyyy-MM-dd HH:mm:ss.SSS", "yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd HH:mm", "yyyy-MM-dd"] {
            plain.dateFormat = pattern
            if let date = plain.date(from: raw) { return date }
        }
        return nil
    }

    static func text(_ date: Date, english: Bool, now: Date = Date(), zone: TimeZone = CheinZone.player) -> String {
        let seconds = now.timeIntervalSince(date)
        if seconds >= 0, seconds < 60 { return english ? "Just now" : "刚刚" }
        if seconds >= 0, seconds < 3600 {
            let minutes = Int(seconds / 60)
            return english ? "\(minutes) min ago" : "\(minutes) 分钟前"
        }
        let calendar = CheinZone.calendar(zone)
        let clock = DateFormatter()
        clock.locale = Locale(identifier: "en_US_POSIX")
        clock.timeZone = zone
        if calendar.isDate(date, inSameDayAs: now) {
            clock.dateFormat = "HH:mm"
            return clock.string(from: date)
        }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now), calendar.isDate(date, inSameDayAs: yesterday) {
            return english ? "Yesterday" : "昨天"
        }
        if calendar.component(.year, from: date) == calendar.component(.year, from: now) {
            clock.dateFormat = english ? "MMM d" : "M月d日"
            if english { clock.locale = Locale(identifier: "en_US") }
            return clock.string(from: date)
        }
        // u3-allin5-1226: an English page reads "Mar 4, 2025", not the Chinese 2025/3/4.
        clock.dateFormat = english ? "MMM d, yyyy" : "yyyy/M/d"
        if english { clock.locale = Locale(identifier: "en_US") }
        return clock.string(from: date)
    }
}

// MARK: my-likes 据点 (u3-allin5-1226)

/// The 据点 tab of 我的收藏, with the reads of the old 收藏 screen (`AccountCollectionFavoritesView`) and MP
/// `pages/mylike` OFF-FAV-01: `GET api/city/nodes/favorites` and the toggle `POST api/city/nodes/{poiId}/favorite`.
extension L02DiscoverSocialLive {
    var savedNodesOffered: Bool { session.account != nil && session.playerGapService != nil }

    func savedNodes() async -> CheinLoad<[L02LiveSavedNode]> {
        guard session.account != nil else { return .failed(message: "signedOut") }
        guard let service = session.playerGapService else { return .failed(message: "notConfigured") }
        guard let rows: [CityFavoriteNode] = await service.favoriteCityNodes() else { return .failed(message: "") }
        if rows.isEmpty { return .empty }
        return .loaded(rows.map { row in
            L02LiveSavedNode(id: String(row.id), name: row.name, address: row.address ?? "", cover: row.cover)
        })
    }

    func unsaveNode(id: String) async -> L02LiveWrite {
        guard session.account != nil else { return .signInRequired }
        guard let service = session.playerGapService, let value = Int(id), value > 0 else { return .failed(message: "") }
        let reply: PlayerGapReply = await service.postCityNodeFavorite(poiID: value)
        return Self.nodeUnsave(reply)
    }

    /// MP mylike.js nodeUnfavorite: only `favorited: false` removes the card; a 200 that still says saved (a toggle
    /// raced it) is not a removal, and no answer is not a failure: both are read again.
    static func nodeUnsave(_ reply: PlayerGapReply) -> L02LiveWrite {
        switch reply {
        case .ok(let data, _):
            return data["favorited"].bool == false ? .done : .unknown
        case .refused(_, let message):
            return .failed(message: message ?? "")
        case .unauthorized:
            return .signInRequired
        case .unknown, .retryable:
            return .unknown
        }
    }
}
