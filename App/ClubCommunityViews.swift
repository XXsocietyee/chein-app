import SwiftUI

/// Additive host context. Session closures reuse the host's ClubReadIdentity epoch.
/// Factory is absent by default; constructing a context never enables writes/uploads.
@MainActor
struct ClubCommunityContext {
    let service: ClubCommunityService
    let currentSession: () throws -> ClubCommunitySession
    let coordinator: ClubCommunityCoordinator?
    let evidence: (Int, ClubCommunityPost?, ClubCommunityComment?) async throws -> ClubCommunityEvidence
    var images: any ClubCommunityImageUploading = ClubCommunityDisabledImages()
    var postImagePicker: ClubPostImagePickerContext = .disabled
    /// CLB-G05: `/api/registration/my-joined` for 「带上一次游玩记录」. Nil hides the row.
    var loadPostRefs: (() async throws -> [ClubPostRefOption])? = nil
    /// CLB-G10: `POST /api/user/follow/action` `{follow_member_id, follow: 1}`. Nil hides the 「+」 pill.
    var followAuthor: ((Int) async throws -> Void)? = nil
    var onAuthor: ((Int) -> Void)? = nil
    var onTopic: ((Int) -> Void)? = nil
    var feedSourceScope: () -> ClubCommunityFeedSourceContext? = { nil }
    var feedSourceDestination: ((Int, ClubCommunityFeedSourceContext) -> AnyView?)? = nil
    /// Relation / discover creative-square lane. Nil leaves the club feed unchanged.
    /// The closure's cursor is nil on the first page. A throw fails the whole feed.
    var creativeSquareLane: (@MainActor (Int?) async throws -> RelationCreativeSquareLane)? = nil
}

@MainActor
final class ClubCommunityViewModel: ObservableObject {
    let context: ClubCommunityContext
    @Published private(set) var snapshot: ClubCommunitySnapshot?
    @Published private(set) var imageReadScope = UUID()
    @Published private(set) var feedSourceReadScope: ClubCommunityFeedSourceContext?
    @Published private(set) var loading = false
    /// Talent list `feedState === 'refreshing'`: a first-page reload of a feed that is already on screen.
    @Published private(set) var refreshing = false
    @Published var notice: String?
    @Published var review: ClubCommunityReview?
    @Published private(set) var busy = false
    @Published private(set) var pendingRecord: ClubCommunityPendingRecord?
    /// CLB-G10: authors followed from a post card in this session (MP `onFollowPost` flips every post by the author).
    @Published private(set) var followedAuthors: Set<Int> = []
    private var followPending: Set<Int> = []
    /// MP `pages/club/detail/index.js:3224-3243`: optimistic follow, roll back on failure, show the server `msg`
    /// (else 关注没成功 / 网络错误，请重试).
    func followAuthor(_ memberID: Int) async {
        guard memberID > 0, let follow = context.followAuthor, !followPending.contains(memberID) else { return }
        followPending.insert(memberID)
        followedAuthors.insert(memberID)
        defer { followPending.remove(memberID) }
        do {
            try await follow(memberID)
        } catch let refusal as MPGapServerRefusal {
            followedAuthors.remove(memberID)
            notice = refusal.message.flatMap { $0.isEmpty ? nil : $0 } ?? "club.follow.failed"
        } catch {
            followedAuthors.remove(memberID)
            notice = "club.follow.networkFailed"
        }
    }
    private var generation: UInt64 = 0
    private var postCursor = ClubCommunityReadCursor()
    private var feedCursor = ClubCommunityFeedCursor()
    var canLoadMorePosts: Bool { postCursor.hasMore && !loading && !busy }
    /// Cross-club `scope:"all"` feed. A club-scoped list uses `canLoadMorePosts` instead.
    var canLoadMoreFeed: Bool { feedCursor.hasMore && !loading && !busy }
    private var identity: ClubReadIdentity?
    private var pendingDraft: (ClubCommunityOperation, Int, ClubCommunityPost?, ClubReadIdentity)?
    func stageDraft(_ operation: ClubCommunityOperation, clubID: Int, post: ClubCommunityPost?) {
        guard let identity = try? context.currentSession().identity else { return }
        pendingDraft = (operation, clubID, post, identity)
    }
    func reviewPendingDraft() async {
        guard let draft = pendingDraft else { return }; pendingDraft = nil
        guard (try? context.currentSession().identity) == draft.3 else { return }
        await prepare(draft.0, clubID: draft.1, post: draft.2)
    }
    init(context: ClubCommunityContext) { self.context = context }
    func suspend() {
        generation &+= 1; pendingDraft = nil; review = nil; loading = false; refreshing = false
        context.coordinator?.cancel()
    }
    func invalidate() {
        suspend(); postCursor.reset(); feedCursor.reset(); imageReadScope = UUID(); snapshot = nil; notice = nil; pendingRecord = nil
    }
    private func pendingEvidenceProbe(
        clubID: Int,
        post: ClubCommunityPost? = nil,
        comment: ClubCommunityComment? = nil
    ) -> ClubCommunityEvidence? {
        guard clubID > 0, let session = try? context.currentSession(), session.identity.isSignedIn else { return nil }
        return ClubCommunityEvidence(
            identity: session.identity,
            clubID: clubID,
            joined: false,
            owner: false,
            administrator: false,
            post: post,
            comment: comment
        )
    }
    /// Recovers any durable pending record for `(clubID, post, comment)` on page entry or after restart.
    @discardableResult
    func recoverPendingState(
        clubID: Int,
        post: ClubCommunityPost? = nil,
        comment: ClubCommunityComment? = nil
    ) -> ClubCommunityPendingRecord? {
        guard let coordinator = context.coordinator,
              let probe = pendingEvidenceProbe(clubID: clubID, post: post, comment: comment) else {
            pendingRecord = nil
            return nil
        }
        let locked = coordinator.recoverPendingLock(for: probe)
        let record = coordinator.pendingRecord(for: probe)
        pendingRecord = record
        if locked || record != nil {
            notice = "club.community.unknown"
        }
        return record
    }
    /// Queries the authoritative same-request outcome for an unresolved pending operation on `(clubID, post, comment)`.
    /// Never generates a new request ID, never re-submits the write, and never infers success from list reads.
    func reconcilePending(
        clubID: Int,
        post: ClubCommunityPost? = nil,
        comment: ClubCommunityComment? = nil,
        refresh: ClubCommunityRead
    ) async {
        guard !busy,
              let coordinator = context.coordinator,
              let session = try? context.currentSession(),
              let probe = pendingEvidenceProbe(clubID: clubID, post: post, comment: comment) else {
            notice = "club.community.offline"
            return
        }
        let ticket = generation
        func isCurrent(_ expectedGeneration: UInt64) -> Bool {
            !Task.isCancelled && generation == expectedGeneration &&
                (try? context.currentSession()) == session
        }
        guard isCurrent(ticket) else { return }
        busy = true
        defer { busy = false }
        do {
            let outcome = try await coordinator.reconcilePendingOperation(for: probe)
            guard isCurrent(ticket) else { return }
            pendingRecord = coordinator.pendingRecord(for: probe)
            switch outcome {
            case .acknowledgedRefreshRequired:
                let refreshTicket = generation &+ 1
                await load(refresh)
                guard isCurrent(refreshTicket) else { return }
                if snapshot != nil { notice = "club.community.refreshRequired" }
            case .moderationQueued:
                let refreshTicket = generation &+ 1
                await load(refresh)
                guard isCurrent(refreshTicket) else { return }
                if snapshot != nil { notice = "club.community.queued" }
            case .rejected:
                notice = "club.community.actionUnavailable"
            default:
                notice = "club.community.unknown"
            }
        } catch {
            guard isCurrent(ticket) else { return }
            pendingRecord = coordinator.pendingRecord(for: probe)
            notice = "club.community.unknown"
        }
    }
    func loadMorePosts(clubID: Int) async {
        guard canLoadMorePosts, postCursor.clubID == clubID, let beforeID = postCursor.beforeID else { return }
        await load(.posts(clubID: clubID, beforeID: beforeID, limit: 20))
    }
    func loadMoreFeed() async {
        guard canLoadMoreFeed, let beforeID = feedCursor.beforeID else { return }
        await load(.feed(limit: 20, beforeID: beforeID))
    }
    func load(_ operation: ClubCommunityRead) async {
        // pages/talent/list `feedState === 'refreshing'`: pulling to refresh the discover feed keeps the
        // posts and says 正在更新帖文. A first load (nothing on screen) and a club-page post reload still clear.
        // Pagination already kept the list; it is not this refreshing state.
        let refreshingFeed: Bool
        let keepsVisibleFeed: Bool
        if case .feed(_, let beforeID) = operation {
            refreshingFeed = beforeID == nil && snapshot != nil
            keepsVisibleFeed = beforeID != nil || snapshot != nil
        } else {
            refreshingFeed = false
            keepsVisibleFeed = false
        }
        generation &+= 1; let ticket = generation
        imageReadScope = UUID()
        if !keepsVisibleFeed { snapshot = nil }
        loading = true; refreshing = refreshingFeed; notice = nil
        feedSourceReadScope = nil
        let sourceScope = context.feedSourceScope()
        do {
            let session = try context.currentSession(); identity = session.identity
            let result: ClubCommunitySnapshot
            if case let .feed(limit, beforeID) = operation {
                let lane: RelationCreativeSquareLane?
                if let fetch = context.creativeSquareLane, beforeID == nil || feedCursor.communityHasMore {
                    lane = try await fetch(beforeID == nil ? nil : feedCursor.communityCursor)
                } else {
                    lane = nil
                }
                result = try await context.service.readDiscoverFeed(limit: limit, beforeID: beforeID, session: session, community: lane) {
                    guard try self.context.currentSession() == session else { throw ClubCommunityFailure.stale }
                }
            } else {
                result = try await context.service.read(operation, session: session) {
                    guard try self.context.currentSession() == session else { throw ClubCommunityFailure.stale }
                }
            }
            guard ticket == generation, try context.currentSession() == session else {
                if ticket == generation { loading = false; refreshing = false }
                return
            }
            if case .posts = operation { snapshot = try postCursor.accept(result, identity: session.identity) }
            if case let .posts(clubID, nil, _) = operation, let posts = snapshot?.posts {
                QuestWidgetBoardPublisher.clubPosts(posts, clubID: clubID)
            }
            else if case .feed = operation { snapshot = try feedCursor.accept(result, identity: session.identity) }
            else { snapshot = result }
            if case .feed = operation, context.feedSourceScope() == sourceScope {
                feedSourceReadScope = sourceScope
            }
            loading = false; refreshing = false
        } catch {
            guard ticket == generation, (try? context.currentSession().identity) == identity else { return }
            loading = false; refreshing = false
            // MP talent/list: a 401 on the discover feed is 登录后查看帖文. Other failures stay 动态加载失败.
            if case .feed = operation, (error as? ClubCommunityFailure) == .forbidden {
                notice = "club.community.signInRequired"
            } else {
                notice = "club.community.loadError"
            }
        }
    }
    func prepare(_ operation: ClubCommunityOperation, clubID: Int, post: ClubCommunityPost? = nil, comment: ClubCommunityComment? = nil) async {
        guard !busy, let coordinator = context.coordinator else { notice = "club.community.offline"; return }
        if recoverPendingState(clubID: clubID, post: post, comment: comment) != nil {
            notice = "club.community.unknown"
            return
        }
        busy = true; defer { busy = false }
        do {
            let session = try context.currentSession(), ticket = generation
            let evidence = try await context.evidence(clubID, post, comment)
            guard ticket == generation, try context.currentSession() == session else { throw ClubCommunityFailure.stale }
            let candidate = try await coordinator.prepare(operation, evidence: evidence)
            guard ticket == generation, try context.currentSession() == session else { coordinator.cancel(); throw ClubCommunityFailure.stale }
            review = candidate
        } catch {
            _ = recoverPendingState(clubID: clubID, post: post, comment: comment)
            if notice != "club.community.unknown" {
                notice = "club.community.actionUnavailable"
            }
        }
    }
    /// The visible confirmation authorizes only its immutable original review.
    @discardableResult
    func confirm(expected: ClubCommunityReview, refresh: ClubCommunityRead) async -> Bool {
        guard !busy, let review, review == expected, let coordinator = context.coordinator,
              let session = try? context.currentSession(), session.identity == expected.evidence.identity else { return false }
        let ticket = generation
        func isCurrent(_ expectedGeneration: UInt64) -> Bool {
            !Task.isCancelled && generation == expectedGeneration &&
                (try? context.currentSession()) == session
        }
        guard isCurrent(ticket) else { return false }
        let targetClubID = review.evidence.clubID
        let targetPost = review.evidence.post
        let targetComment = review.evidence.comment
        busy = true; self.review = nil
        defer { busy = false }
        do {
            try await coordinator.confirm(review)
            guard isCurrent(ticket) else { return false }
            // The write landed (or was queued for moderation): the MP success toast, as a haptic.
            CYHaptics.success.play()
            pendingRecord = coordinator.pendingRecord(for: review.evidence)
            let queued = coordinator.outcome == .moderationQueued
            // MP wave2 959a0ea7: a confirmed pin / unpin moves only that post; no feed re-read. An in-flight read is
            // superseded so it cannot put the old order back.
            if !queued, case .pin(let pinned, _) = review.operation, let postID = targetPost?.id,
               let patched = snapshot?.applyingPin(postID: postID, pinned: pinned) {
                generation &+= 1; loading = false; refreshing = false
                snapshot = patched
                return true
            }
            let refreshTicket = generation &+ 1
            await load(refresh)
            guard isCurrent(refreshTicket) else { return false }
            // Original write success is separate from current read authority/availability.
            // Do not claim refreshed content exists when load cleared it and failed.
            if snapshot != nil { notice = queued ? "club.community.queued" : "club.community.refreshRequired" }
        } catch {
            guard isCurrent(ticket) else { return false }
            _ = recoverPendingState(clubID: targetClubID, post: targetPost, comment: targetComment)
            notice = coordinator.outcome == .unknownLocked ? "club.community.unknown" : "club.community.actionUnavailable"
            CYHaptics.warning.play()
        }
        return true
    }
    func cancelReview() { review = nil; context.coordinator?.cancel() }
}

@MainActor
struct ClubCommunityEntry: View {
    let clubID: Int
    let identity: ClubReadIdentity
    let context: ClubCommunityContext
    /// CLB-detail-31 (MP detail js:744, 1956-1959): a `postId` link opens the feed and scrolls to that post.
    var focusPostID: Int? = nil
    @State private var opensFocusedPost = false
    var body: some View {
        NavigationLink {
            ClubCommunityFeedView(context: context, identity: identity, clubID: clubID)
        } label: { Label("club.community.posts", systemImage: "text.bubble") }
            .accessibilityIdentifier("club.community.entry")
            .navigationDestination(isPresented: $opensFocusedPost) {
                ClubCommunityFeedView(context: context, identity: identity, clubID: clubID, focusPostID: focusPostID)
            }
            .task(id: focusPostID) { if focusPostID != nil { opensFocusedPost = true } }
    }
}

/// MP pages/club/utils/club-pinned-notice.js: newest ≤2 pinned 公告 (type 2); read ids live on this device only,
/// per club, the last 50 kept (key `cy_club_notice_read_<clubId>`, same as the MP storage key).
enum ClubPinnedNoticeReads {
    static let maxShown = 2
    static let maxKept = 50
    struct Notice { let post: ClubCommunityPost; let unread: Bool }
    private static func key(_ clubID: Int) -> String { "cy_club_notice_read_\(clubID)" }
    static func readIDs(clubID: Int) -> [String] { UserDefaults.standard.stringArray(forKey: key(clubID)) ?? [] }
    /// MP `clearStorageForLogout` (shezhi → roam-player-memory) drops these per-account read marks on logout,
    /// so the next account on this phone does not inherit them.
    static func clearAll(in defaults: UserDefaults = .standard) {
        for key in defaults.dictionaryRepresentation().keys where key.hasPrefix("cy_club_notice_read_") {
            defaults.removeObject(forKey: key)
        }
    }
    static func markRead(_ postID: Int, clubID: Int) {
        var list = readIDs(clubID: clubID).filter { $0 != String(postID) }
        list.append(String(postID))
        UserDefaults.standard.set(Array(list.suffix(maxKept)), forKey: key(clubID))
    }
    static func summary(_ post: ClubCommunityPost) -> String {
        let words = post.content.split(whereSeparator: { $0.isWhitespace || $0.isNewline })
        return String(words.joined(separator: " ").prefix(60))
    }
    /// `revision` only makes SwiftUI re-read after a row was opened.
    static func pick(_ posts: [ClubCommunityPost], clubID: Int, revision: Int) -> [Notice] {
        let read = Set(readIDs(clubID: clubID))
        let pinned = posts.filter { $0.pinned && $0.type == 2 }.sorted { $0.createTime > $1.createTime }
        return pinned.prefix(maxShown).map { Notice(post: $0, unread: !read.contains(String($0.id))) }
    }
}

private struct ClubCommunityDestination: Hashable {
    enum Screen: Hashable { case detail, comments, history }
    let post: ClubCommunityPost
    let clubID: Int?
    let screen: Screen
    static func == (lhs: Self, rhs: Self) -> Bool { lhs.post == rhs.post && lhs.clubID == rhs.clubID && lhs.screen == rhs.screen }
    func hash(into hasher: inout Hasher) { hasher.combine(post.id); hasher.combine(post.version); hasher.combine(clubID); hasher.combine(screen) }
}

@MainActor
struct ClubCommunityFeedView: View {
    let identity: ClubReadIdentity
    let clubID: Int?
    @StateObject private var model: ClubCommunityViewModel
    @State private var page = 1
    @State private var composing = false
    @State private var destination: ClubCommunityDestination?
    @State private var discussion = ClubPostDiscussionState()
    @State private var discussionItemID: String?
    @State private var sourceDestination: ClubCommunityFeedSource?
    @State private var toastMessage: LocalizedStringKey?
    @Environment(\.clubCustomerTopics) private var topics
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.locale) private var locale
    @Environment(\.clubPostPlayHost) private var discussionHost
    @QuestifyReduceMotion private var reduceMotion
    /// CLB-detail-31: scroll to this post once it is in the loaded feed (one time per appearance).
    private let focusPostID: Int?
    /// CLB-detail-14 (MP detail wxml:96-158): on the club page the feed sits inline under 帖文, so the page header and
    /// tab bar come in as leading sections of this List (the feed keeps its own navigation, refresh and sheets).
    private let leading: AnyView?
    /// mp-club r3 (MP talent/list wxml:39, Round5 #2): a guest's feed is not a load failure — 登录后查看帖文 + 登录.
    private let onSignIn: (() -> Void)?
    @State private var didFocusPost = false
    init(context: ClubCommunityContext, identity: ClubReadIdentity, clubID: Int? = nil, focusPostID: Int? = nil,
         leading: AnyView? = nil, onSignIn: (() -> Void)? = nil) {
        self.identity = identity; self.clubID = clubID; self.focusPostID = focusPostID; self.leading = leading
        self.onSignIn = onSignIn
        _model = StateObject(wrappedValue: ClubCommunityViewModel(context: context))
    }
    private var operation: ClubCommunityRead { clubID.map { .posts(clubID: $0, page: page) } ?? .feed(page: page) }
    /// CLB-detail-16: compose only for members and the owner (MP wxml:100); the server still enforces memberPostAllowed.
    @State private var canPost = false
    @State private var noticeReadRevision = 0
    private var canCompose: Bool { clubID != nil && identity.isSignedIn && canPost }
    var body: some View {
        ScrollViewReader { proxy in
        ScrollView {
            LazyVStack(alignment: .leading, spacing: CYDS.Space.x4) {
                if let leading { leading }
                if model.loading {
                    // P10 / MP cy-skeleton loading-label 正在加载帖文. A refresh of a feed already on screen
                    // (pages/talent/list `feedState === 'refreshing'`) says 正在更新帖文 and keeps the rows below.
                    // A refresh keeps the posts on screen, so it shows the 正在更新帖文 line, not placeholder cards.
                    Group {
                        if model.refreshing {
                            CYGroupedSectionCard {
                                ProgressView { Text("club.community.updating").cyShimmer(active: true) }
                                    .frame(maxWidth: .infinity)
                                    .accessibilityElement(children: .combine)
                                    .accessibilityIdentifier("club.community.updating")
                            }
                        } else {
                            CYSkeleton(variant: .feedCard, label: "club.community.loading")
                                .accessibilityIdentifier("club.community.loading")
                                .padding(.horizontal, CYDS.Space.pageX)
                        }
                    }
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                }
                if clubID == nil, model.notice == "club.community.signInRequired", model.snapshot == nil, !model.loading {
                    // MP talent/list wxml:41: 登录后查看帖文 only after a real 401, not for every signed-out visit.
                    CYGroupedSectionCard { guestState }
                        .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                } else if clubID != nil, guestSignIn != nil, model.snapshot == nil, !model.loading {
                    CYGroupedSectionCard { guestState }
                        .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                } else if model.notice == "club.community.loadError", model.snapshot == nil, !model.loading {
                    // mp-states r3 (MP talent/list wxml:41 动态加载失败 · detail wxml:156 帖文加载失败): a failed first read is the
                    // MP cy-error with 重试, not a grey line. The discover feed also paints 动态加载失败，请重试 under the title.
                    CYGroupedSectionCard {
                        ContentUnavailableView {
                            Label(LocalizedStringKey(clubID == nil ? "club.community.feedFailed" : "club.community.postsFailed"), systemImage: "exclamationmark.triangle")
                        } description: {
                            if clubID == nil { Text("club.community.feedFailed.detail") }
                        } actions: { CYStateActions {
                            Button("action.retry") { Task { await model.load(operation) } }
                                .buttonStyle(.cy(.secondary, fullWidth: false))
                                .accessibilityIdentifier("club.community.retry")
                        } }
                        .accessibilityIdentifier("club.community.notice")
                    }
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                } else if let notice = model.notice {
                    CYGroupedSectionCard { communityNotice(notice, identifier: "club.community.notice") }
                }
                if let pending = model.pendingRecord, let clubID { pendingLock(pending, clubID: clubID, identifierPrefix: "club.community") }
                if let snapshot = model.snapshot {
                    // mp-club r3 (MP components/club-pinned-notice + utils/club-pinned-notice.js): 「公告 · 新人先看」 lists the newest
                    // ≤2 pinned 公告 (type 2), each one line with an unread dot; opening one marks it read on this device.
                    if let clubID {
                        let notices = ClubPinnedNoticeReads.pick(snapshot.posts, clubID: clubID, revision: noticeReadRevision)
                        if !notices.isEmpty {
                            CYGroupedSectionCard("club.community.pinnedNoticesTitle") {
                                ForEach(Array(notices.enumerated()), id: \.element.post.id) { index, notice in
                                    if index > 0 { Divider().overlay(CYDS.Tone.hairline) }
                                    pinnedNoticeRow(notice.post, unread: notice.unread, clubID: clubID)
                                }
                            }
                        }
                    }
                    // mp-club r3 (MP detail wxml:97-158): pinned notice, then the 发帖 pill, then the posts or the empty state —
                    // the pill stays above the empty state too (M-33).
                    if canCompose { composerRow }
                    communityEmptyState(snapshot)
                    ForEach(snapshot.feedItems) { item in
                        CYGroupedSectionCard {
                            UGCBlockedFilterContainer(memberID: item.post.authorMemberID, authorName: item.post.nickname) {
                                feedItem(item, snapshot: snapshot)
                            }
                            .id(item.id)
                        }
                    }
                    // CLB-detail-15: the next page loads when the end of the list scrolls in (MP onReachBottom).
                    // The same row pages the cross-club feed (`scope:"all"`, `beforeId`).
                    if clubID == nil ? model.canLoadMoreFeed : model.canLoadMorePosts {
                        ProgressView { Text("club.community.loading") }
                            .frame(maxWidth: .infinity)
                            .padding(.horizontal, CYDS.Space.pageX)
                            .onAppear {
                                Task {
                                    if let clubID { await model.loadMorePosts(clubID: clubID) }
                                    else { await model.loadMoreFeed() }
                                }
                            }
                    }
                }
                // CLB-detail-15: pull to refresh covers a loaded feed; the button is only the retry when nothing loaded.
                // mp-states r3: a failed first read already shows its retry in the MP error state above.
                let discoverSignIn = clubID == nil && model.notice == "club.community.signInRequired"
                // Discover guests no longer get a retry row before the first read. A later notice (other than the
                // load-failure card and the 401 card) still offers 重试.
                let showsBareRetry = model.snapshot == nil && !model.loading && !discoverSignIn
                    && (clubID != nil ? guestSignIn == nil : model.notice != nil)
                    && model.notice != "club.community.loadError"
                if showsBareRetry || writesUnavailable {
                    CYGroupedSectionCard {
                        if showsBareRetry {
                            Button("action.retry") { Task { await model.load(operation) } }
                                .buttonStyle(.cy(.secondary))
                                .disabled(model.busy)
                        }
                        if writesUnavailable {
                            Text("club.community.offline")
                                .cyText(.meta)
                                .foregroundStyle(CYDS.Tone.text2)
                        }
                    }
                }
            }
            .padding(.top, leading == nil ? CYDS.Space.x3 : 0)
            .padding(.bottom, CYDS.Space.x8)
        }
        .background(CYDS.Tone.bg.ignoresSafeArea())
        .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: model.loading)
        .onChange(of: model.snapshot?.feedItems.map(\.id)) { _, ids in
            guard !didFocusPost, let focusPostID, let ids,
                  let target = model.snapshot?.feedItems.first(where: { $0.post.id == focusPostID }), ids.contains(target.id) else { return }
            didFocusPost = true
            withAnimation(CYMotion.smooth) { proxy.scrollTo(target.id, anchor: .top) }
        }
        }
        .modifier(ClubCommunityPushedTitle(title: clubID == nil || leading != nil ? nil : LocalizedStringKey("club.community.posts")))
        .refreshable { await model.load(operation) }
        .background(alignment: .topLeading) { ClubPostDiscussionFixtureTraceView() }
        .navigationDestination(item: $destination) { target in
            switch target.screen {
            case .detail:
                ClubCommunityPostDetailView(
                    context: model.context,
                    identity: identity,
                    clubID: target.clubID,
                    post: target.post
                )
            case .comments:
                if let clubID = target.clubID { ClubCommunityCommentsView(context: model.context, identity: identity, clubID: clubID, post: target.post) }
            case .history:
                ClubCommunityHistoryView(context: model.context, identity: identity, postID: target.post.id)
            }
        }
        .navigationDestination(item: $sourceDestination) { selected in
            if currentFeedSource(selected),
               let target = model.context.feedSourceDestination?(selected.clubID, selected.context) {
                target
            } else {
                Color.clear.onAppear { if sourceDestination?.id == selected.id { sourceDestination = nil } }
            }
        }
        .onChange(of: model.context.feedSourceScope()) { _, _ in sourceDestination = nil }
        .onChange(of: sourceDestination) { old, new in
            if old != nil, new == nil, model.context.feedSourceScope() == old?.context,
               (try? model.context.currentSession().identity) == identity { Task { await model.load(operation) } }
        }
        .onChange(of: identity) { _, _ in destination = nil; sourceDestination = nil; discussion.close() }
        .onChange(of: destination) { oldValue, newValue in
            if oldValue != nil, newValue == nil, (try? model.context.currentSession().identity) == identity {
                Task {
                    await model.load(operation)
                    if let clubID { _ = model.recoverPendingState(clubID: clubID) }
                }
            }
        }
        .onChange(of: model.imageReadScope) { _, _ in sourceDestination = nil; discussion.close() }
        .onChange(of: topics.viewerRevision) { _, _ in discussion.close() }
        .task(id: identity) {
            model.invalidate()
            page = 1
            await model.load(operation)
            if let clubID { _ = model.recoverPendingState(clubID: clubID) }
            canPost = false
            if let clubID, let evidence = try? await model.context.evidence(clubID, nil, nil), evidence.identity == identity {
                canPost = evidence.allows(.create(content: "", images: []))
            }
        }
        .task(id: page) { await model.load(operation) }
        // Pushing a row destination must not remove the NavigationLink that owns it.
        // Identity changes still clear all private snapshots in the task above.
        .onDisappear { model.suspend() }
        .cySheet(isPresented: $composing, onDismiss: { Task { await model.reviewPendingDraft() } }) {
            Group { if let clubID { ClubCommunityComposer(model: model, clubID: clubID, post: nil) } }.cySheet(detents: [.large])
        }
        .clubIslandStatus(message: $toastMessage, tone: .info, surface: "community")
        .cySheet(item: $model.review, onDismiss: { model.cancelReview() }) { review in
            ClubCommunityReviewView(review: review, model: model, refresh: operation) { settled in
                toastMessage = ClubCommunityToast.message(for: settled)
            }
        }
    }
    private var writesUnavailable: Bool { model.context.coordinator?.permitsInjectedWrites != true }
    /// The host's sign-in entry, only while signed out.
    private var guestSignIn: (() -> Void)? { identity.isSignedIn ? nil : onSignIn }
    /// MP talent/list wxml:41: cy-error title 登录后查看帖文, button 登录.
    @ViewBuilder private var guestState: some View {
        ContentUnavailableView {
            Label("club.community.signInToView", systemImage: "person.crop.circle")
        } actions: { CYStateActions {
            if let onSignIn {
                Button("club.signIn", action: onSignIn)
                    .buttonStyle(.cy(.primary, fullWidth: false))
                    .accessibilityIdentifier("club.community.signIn")
            }
        } }
        .accessibilityIdentifier("club.community.signedOut")
    }
    /// One MP `cpn__row`: unread dot, one-line summary (「（无文字内容）」 when empty), opens the 公告 and marks it read.
    private func pinnedNoticeRow(_ post: ClubCommunityPost, unread: Bool, clubID: Int) -> some View {
        let summary = ClubPinnedNoticeReads.summary(post)
        return Button {
            ClubPinnedNoticeReads.markRead(post.id, clubID: clubID)
            noticeReadRevision &+= 1
            destination = .init(post: post, clubID: post.clubID ?? clubID, screen: .detail)
        } label: {
            HStack(spacing: CYSpacing.md) {
                Circle()
                    .fill(unread ? AnyShapeStyle(.tint) : AnyShapeStyle(.quaternary))
                    .frame(width: 8, height: 8)
                    .accessibilityHidden(true)
                Group {
                    if summary.isEmpty { Text("club.community.noticeNoText") } else { Text(verbatim: summary) }
                }
                .lineLimit(typeSize.isAccessibilitySize ? 2 : 1)
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary).accessibilityHidden(true)
            }
            .frame(minHeight: CYSpacing.minTouchTarget)
            .contentShape(Rectangle())
        }
        .foregroundStyle(.primary)
        .accessibilityLabel(unread ? Text("club.community.noticeUnreadA11y \(summary)") : Text("club.community.noticeA11y \(summary)"))
        .accessibilityIdentifier("club.community.pinnedNotice")
    }
    /// Empty states for the community feed, split out of `body` so the type-checker stays fast.
    @ViewBuilder private func communityEmptyState(_ snapshot: ClubCommunitySnapshot) -> some View {
        if clubID == nil, snapshot.posts.isEmpty {
            // Cross-club feed (发现 · 帖文): mini-program cy-empty shows one title, 还没有帖文.
            // The MP feed is site-wide (club/post/feed scope all), so the title does not depend on joined clubs.
            CYGroupedSectionCard {
                ContentUnavailableView("club.tab.feed.empty", systemImage: "text.bubble")
                    .accessibilityIdentifier("clubTab.feed.emptyHint")
            }
        } else if snapshot.clubCount == 0 {
            CYGroupedSectionCard {
                ContentUnavailableView("club.community.joinFirst", systemImage: "person.3")
            }
        } else if snapshot.posts.isEmpty {
            // CLB-detail-15 (parity r2): MP 暂无帖文, with 入会后可发布 for viewers who cannot post yet.
            let showsJoinHint = clubID != nil && !canCompose
            CYGroupedSectionCard {
                ContentUnavailableView {
                    Label("club.community.empty", systemImage: "text.bubble")
                } description: {
                    if showsJoinHint { Text("club.community.emptyJoinHint") }
                }
            }
        }
    }
    /// MP detail wxml:100-113 `post-composer-collapsed`: one tappable row (prompt + photo glyph) opening the full composer
    /// sheet, in place of a toolbar button. Same gate and disabled rules as before (CLB-detail-16).
    private var composerRow: some View {
        CYGroupedSectionCard {
            Button { composing = true } label: {
                HStack(spacing: CYSpacing.md) {
                    Image(systemName: "square.and.pencil")
                        .cyText(.sectionTitle)
                        .foregroundStyle(CYDS.Tone.text)
                        .accessibilityHidden(true)
                    Text("club.community.composerPrompt")
                        .cyText(.body)
                        .foregroundStyle(CYDS.Tone.text2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "photo")
                        .foregroundStyle(CYDS.Tone.text2)
                        .accessibilityHidden(true)
                }
                .frame(minHeight: CYSpacing.minTouchTarget)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(model.busy || model.pendingRecord != nil || writesUnavailable)
            .accessibilityLabel(Text("club.community.create"))
            .accessibilityIdentifier("club.community.compose")
        }
    }
    private func communityNotice(_ key: String, identifier: String) -> some View {
        Text(LocalizedStringKey(key))
            .cyText(.meta)
            .foregroundStyle(CYDS.Tone.text2)
            .accessibilityIdentifier(identifier)
    }
    private func pendingLock(_ pending: ClubCommunityPendingRecord, clubID: Int, identifierPrefix: String, post: ClubCommunityPost? = nil, refresh: ClubCommunityRead? = nil) -> some View {
        let read = refresh ?? operation
        return CYGroupedSectionCard {
            Text(LocalizedStringKey("club.community.pendingLocked"))
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.text2)
                .accessibilityIdentifier("\(identifierPrefix).pendingLocked.\(pending.operationKind)")
            if model.context.coordinator?.permitsAuthoritativeOutcomeQueries == true {
                Button("club.community.reconcilePending") {
                    Task { await model.reconcilePending(clubID: clubID, post: post, refresh: read) }
                }
                .buttonStyle(.cy(.secondary))
                .disabled(model.busy || model.loading)
                .accessibilityIdentifier("\(identifierPrefix).reconcilePending")
            }
        }
    }
    @ViewBuilder private func feedItem(_ item: ClubCommunityFeedItem, snapshot: ClubCommunitySnapshot) -> some View {
        let post = item.post
        let target = discussionTarget(post, acceptedPosts: snapshot.posts)
        VStack(alignment: .leading, spacing: CYSpacing.md) {
            // G8 messages-square (MP cy-post-card wxml:9): 「某某 转发了」 sits above the author row, with no time of its own.
            if item.isRepost {
                Label("club.community.repostedBy \(item.reposterName)", systemImage: "arrow.2.squarepath")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            // G8 messages-square (MP cy-post-card wxml:30-35): the club name moves into the meta line under the author.
            let selection = clubID == nil ? feedSource(item, snapshot: snapshot) : nil
            let source: AnyView? = clubID == nil ? AnyView(ClubCommunityFeedSourceEntry(name: post.clubName, itemID: item.id,
                openClub: selection.map { selected in { openFeedSource(selected) } })) : nil
            ClubCommunityPostTile(post: post, clubID: post.clubID ?? clubID, identity: identity, model: model,
                commentsExpanded: discussionItemID == item.id && discussion.selection?.post.id == post.id, canOpenComments: target != nil,
                openComments: {
                    if let target {
                        if discussionItemID != item.id { discussion.close() }
                        discussionItemID = item.id
                        toggleDiscussion(target)
                    }
                },
                openHistory: { destination = .init(post: post, clubID: post.clubID ?? clubID, screen: .history) },
                openDetail: { destination = .init(post: post, clubID: post.clubID ?? clubID, screen: .detail) },
                source: source)
            if let selected = discussion.selection, discussionItemID == item.id, selected.post == post {
                ClubPostDiscussionPanel(target: selected, source: model, close: { discussion.close() }).id(selected.id)
            }
        }
        // Several controls share one List row: each keeps its own hit area.
        .buttonStyle(.plain)
    }
    private func feedSource(_ item: ClubCommunityFeedItem, snapshot: ClubCommunitySnapshot) -> ClubCommunityFeedSource? {
        guard clubID == nil, !model.loading, !model.busy, model.context.feedSourceDestination != nil,
              let scope = model.feedSourceReadScope, scope.identity == identity,
              model.context.feedSourceScope() == scope,
              (try? model.context.currentSession().identity) == identity else { return nil }
        return .init(item: item, snapshot: snapshot, context: scope,
            generation: model.imageReadScope, readerIdentity: ObjectIdentifier(model))
    }
    private func currentFeedSource(_ selected: ClubCommunityFeedSource) -> Bool {
        !model.loading && (try? model.context.currentSession().identity) == identity &&
            model.feedSourceReadScope == selected.context && selected.isCurrent(snapshot: model.snapshot,
                context: model.context.feedSourceScope(), generation: model.imageReadScope,
                readerIdentity: ObjectIdentifier(model))
    }
    private func openFeedSource(_ selected: ClubCommunityFeedSource) {
        guard !model.busy, currentFeedSource(selected),
              model.context.feedSourceDestination?(selected.clubID, selected.context) != nil else { return }
        discussion.close(); sourceDestination = selected
    }
    private func discussionTarget(_ post: ClubCommunityPost, acceptedPosts: [ClubCommunityPost]) -> ClubPostDiscussionSelection? {
        guard let id = post.clubID ?? clubID else { return nil }
        return .init(post: post, acceptedPosts: acceptedPosts, context: .init(clubID: id, identity: identity,
            readScope: model.imageReadScope, viewerRevision: topics.viewerRevision))
    }
    private func toggleDiscussion(_ target: ClubPostDiscussionSelection) {
        guard !model.busy, (discussionHost?.isCurrent() ?? true), (try? model.context.currentSession().identity) == identity else { return }
        discussion.toggle(target, acceptedPosts: model.snapshot?.posts, context: .init(clubID: target.context.clubID,
            identity: identity, readScope: model.imageReadScope, viewerRevision: topics.viewerRevision))
    }
}

@MainActor
struct ClubCommunityPostTile: View {
    let post: ClubCommunityPost
    let clubID: Int?
    let identity: ClubReadIdentity
    @ObservedObject var model: ClubCommunityViewModel
    var commentsExpanded = false
    var canOpenComments = true
    let openComments: () -> Void
    let openHistory: () -> Void
    var openDetail: (() -> Void)? = nil
    /// G8 messages-square: the cross-club feed's club entry, drawn in the meta line before the time.
    var source: AnyView? = nil
    @State private var editing = false
    @State private var evidence: ClubCommunityEvidence?
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize
    private var canLike: Bool {
        let target = clubID ?? post.clubID
        return target != nil && identity.isSignedIn && !model.busy && model.context.coordinator?.permitsInjectedWrites == true
    }
    /// MP post-card: `showFollow && post.isFollowTheUser == 0 && post.memberId && post.memberId != userId`.
    private var followableAuthor: Int? {
        guard clubID != nil, model.context.followAuthor != nil, identity.isSignedIn, post.followsAuthor == false,
              let author = post.followMemberID, author != identity.accountID, post.authorMemberID != identity.accountID
        else { return nil }
        return author
    }
    private func allows(_ operation: ClubCommunityOperation) -> Bool {
        // CLB-detail-04: the menu only decides which rows to show. Freshness (< 60 s) is
        // enforced again in `ClubCommunityCoordinator.prepare`, which re-reads evidence, so
        // a page left open for a minute keeps edit / pin / delete / report visible.
        guard let evidence, evidence.identity == identity, evidence.post == post else { return false }
        return evidence.allows(operation)
    }
    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.md) {
            // a11y-dt r3: at accessibility sizes the Follow button moves under the author so the name keeps the width.
            let authorLayout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYSpacing.sm))
                : AnyLayout(HStackLayout(alignment: .center, spacing: CYSpacing.sm))
            authorLayout {
                ClubPostAuthorProfile(post: post, clubID: clubID, identity: identity, model: model)
                if let author = followableAuthor {
                    if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
                    // CLB-G10: MP cy-post-card `show-follow` (detail wxml:117-119, post-card wxml:15-17).
                    ClubGapFollowAuthorButton(isFollowing: model.followedAuthors.contains(author)) {
                        Task { await model.followAuthor(author) }
                    }
                    .cyTextSwap(value: model.followedAuthors.contains(author))
                    .cyHaptic(.impactLight, trigger: model.followedAuthors.contains(author))
                }
            }
            // G8 messages-square (MP cy-post-card wxml:30-35 `post-card__meta`, index.js:17-30 postTimeLabel): 俱乐部名 · 刚刚 /
            // N 分钟前 / N 小时前 / N 天前 / M月D日 under the author.
            if source != nil || !post.createTime.isEmpty {
                HStack(spacing: CYSpacing.xs) {
                    if let source { source }
                    if source != nil, !post.createTime.isEmpty { Text(verbatim: "·").foregroundStyle(.secondary).accessibilityHidden(true) }
                    if !post.createTime.isEmpty {
                        SquareXcxRelativeTime(createTime: post.createTime, now: Date())
                            .cyText(.label).foregroundStyle(.secondary).monospacedDigit()
                            .accessibilityIdentifier("club.community.time.\(post.id)")
                    }
                }
            }
            if post.activityCard.showsActivity {
                SquareCloudStravaBlock(
                    card: post.activityCard,
                    title: post.sportName.isEmpty ? nil : post.sportName,
                    onDoubleTapLike: canLike ? { Task { await model.prepare(.toggleLike, clubID: clubID ?? post.clubID ?? 0, post: post) } } : nil,
                    onRepost: canLike ? { Task { await model.prepare(.repost(!post.reposted), clubID: clubID ?? post.clubID ?? 0, post: post) } } : nil)
            }
            ClubPostDiscussionBody(post: post, expanded: commentsExpanded, open: canOpenComments ? openComments : nil)
            ClubPostImageGallery(post: post, clubID: clubID, identity: identity, model: model)
            if !post.sportName.isEmpty, (post.refType == 1 || !post.sportCover.isEmpty) {
                ClubPostReferenceView(post: post, clubID: clubID, identity: identity, model: model, openComments: openComments)
                ClubPostPlayPreview(post: post, clubID: clubID, identity: identity, model: model, openComments: openComments)
            }
            // CLB-detail-43 (MP cy-post-card): inside a club the counts ride on 赞 / 评论 in the one action bar; the
            // cross-club feed has no action bar, so it keeps the count row.
            // MC8-28-3: a cross-club post that names its club gets the full action bar below instead.
            if clubID == nil, post.clubID == nil, post.likeCount > 0 || post.commentCount > 0 {
                tileActions {
                    countLabel(post.likeCount, symbol: "heart")
                    countLabel(post.commentCount, symbol: "bubble")
                }
                .accessibilityElement(children: .combine)
            }
            if let clubID = clubID ?? post.clubID.flatMap({ $0 > 0 ? $0 : nil }) {
                tileActions {
                    Button { Task { await model.prepare(.toggleLike, clubID: clubID, post: post) } } label: {
                        // C5 social: rolling count + heart swap/bounce on the viewer's like (MP cy-post-card 赞 · n).
                        actionCount(post.likeCount, symbol: "heart", active: post.liked, activeSymbol: "heart.fill")
                    }
                        .cyHaptic(.impactLight, trigger: post.liked)
                        .accessibilityLabel(Text("club.community.like"))
                        .accessibilityValue(post.likeCount > 0 ? Text(verbatim: String(post.likeCount)) : Text(verbatim: ""))
                        .accessibilityAddTraits(post.liked ? .isSelected : [])
                        .disabled(!identity.isSignedIn || model.busy || model.context.coordinator?.permitsInjectedWrites != true)
                    Button(action: openComments) {
                        if commentsExpanded { Label("club.discussion.collapse", systemImage: "bubble") }
                        else { actionCount(post.commentCount, symbol: "bubble") }
                    }
                        .accessibilityLabel(Text(LocalizedStringKey(commentsExpanded ? "club.discussion.collapse" : "club.community.comments")))
                        .accessibilityValue(!commentsExpanded && post.commentCount > 0 ? Text(verbatim: String(post.commentCount)) : Text(verbatim: ""))
                        .disabled(!canOpenComments)
                        .accessibilityIdentifier("club.community.comments.\(post.id)")
                    // CLB-detail-03: MP show-repost / show-share on club posts (repost through the reviewed write path).
                    Button { Task { await model.prepare(.repost(!post.reposted), clubID: clubID, post: post) } } label: {
                        Label(post.reposted ? "club.community.unrepost" : "club.community.repost", systemImage: post.reposted ? "arrow.2.squarepath" : "arrow.2.squarepath")
                            .labelStyle(.iconOnly)
                            .cyIconSwap(value: post.reposted)
                            .frame(minWidth: CYSpacing.minTouchTarget, minHeight: CYSpacing.minTouchTarget)
                    }
                    .cyHaptic(.impactLight, trigger: post.reposted)
                    .disabled(!identity.isSignedIn || model.busy || model.context.coordinator?.permitsInjectedWrites != true)
                    .accessibilityValue(Text(verbatim: post.nickname ?? ""))
                    .accessibilityIdentifier("club.community.repost.\(post.id)")
                    // CLB-detail-30 (fix-r3-club-a round 3): the wired post path travels as an in-app link with the excerpt.
                    if let link = ClubShareLink.post(clubID: clubID, postID: post.id) {
                        Group {
                            if let url = ClubShareURL.url(link) {
                                ShareLink(item: url, message: Text(verbatim: ClubPostShareText.text(post: post, locale: locale))) {
                                    Label("club.community.share", systemImage: "square.and.arrow.up")
                                        .labelStyle(.iconOnly)
                                        .frame(minWidth: CYSpacing.minTouchTarget, minHeight: CYSpacing.minTouchTarget)
                                }
                            } else {
                                ShareLink(item: link.path) { Label("club.community.share", systemImage: "square.and.arrow.up").labelStyle(.iconOnly).frame(minWidth: CYSpacing.minTouchTarget, minHeight: CYSpacing.minTouchTarget) }
                            }
                        }
                        .accessibilityValue(Text(verbatim: post.nickname ?? ""))
                        .accessibilityIdentifier("club.community.share.\(post.id)")
                    }
                    Spacer(minLength: 0)
                    Menu {
                        if allows(.update(content: post.content, images: post.images, requestID: "display")) { Button("club.community.edit") { editing = true } }
                        if allows(.pin(!post.pinned, requestID: "display")) { Button(post.pinned ? "club.community.unpin" : "club.community.pin") { Task { await model.prepare(.pin(!post.pinned, requestID: UUID().uuidString), clubID: clubID, post: post) } } }
                        if allows(.delete) { Button("club.community.delete", role: .destructive) { Task { await model.prepare(.delete, clubID: clubID, post: post) } } }
                        if allows(.report) {
                            Button("club.community.report") { Task { await model.prepare(.report, clubID: clubID, post: post) } }
                                .accessibilityLabel(Text("club.community.report"))
                        }
                    } label: {
                        Label("club.community.actions", systemImage: "ellipsis").labelStyle(.iconOnly)
                            .foregroundStyle(CYDS.Tone.text2)
                            .frame(minWidth: CYSpacing.minTouchTarget, minHeight: CYSpacing.minTouchTarget)
                            .contentShape(Rectangle())
                    }
                    .disabled(!identity.isSignedIn || model.busy || model.context.coordinator?.permitsInjectedWrites != true)
                }
            }
            if openDetail != nil || post.version > 0 || post.authorMemberID != identity.accountID {
                Divider().overlay(CYDS.Tone.hairline)
                tileActions {
                    if let openDetail {
                        Button(action: openDetail) {
                            Text("club.community.detail")
                                .cyText(.meta)
                                .foregroundStyle(CYDS.Tone.text2)
                                .frame(minHeight: 32)
                                .contentShape(Rectangle())
                        }
                        .accessibilityIdentifier("club.community.detail.\(post.id)")
                    }
                    // CLB-detail-17: MP shows 历史 only for an edited post (version > 0).
                    if post.version > 0 {
                        Button(action: openHistory) {
                            Text("club.community.history")
                                .cyText(.meta)
                                .foregroundStyle(CYDS.Tone.text2)
                                .frame(minHeight: 32)
                                .contentShape(Rectangle())
                        }
                        .accessibilityIdentifier("club.community.history.\(post.id)")
                    }
                    Spacer(minLength: 0)
                    if post.authorMemberID != identity.accountID {
                        UGCSafetyMenuButton(
                            presentation: UGCReportPresentationTarget(
                                target: .clubPost(clubID: post.clubID ?? clubID ?? 0, postID: post.id),
                                subjectTitle: post.content,
                                authorMemberID: post.authorMemberID,
                                authorName: post.nickname,
                                clubID: post.clubID ?? clubID
                            ),
                            compactLabel: true
                        )
                        .accessibilityIdentifier("club.community.safety.\(post.id)")
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("club.community.post.\(post.id)")
        .task(id: identity) {
            evidence = nil
            if let clubID, let fresh = try? await model.context.evidence(clubID, post, nil), fresh.identity == identity { evidence = fresh }
        }
        .cySheet(isPresented: $editing, onDismiss: { Task { await model.reviewPendingDraft() } }) { Group { if let clubID { ClubCommunityComposer(model: model, clubID: clubID, post: post) } }.cySheet(detents: [.large]) }
    }
    @ViewBuilder private func tileActions<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: CYSpacing.sm, content: content)
        } else {
            // en-layout r3: English "Like · Comments · Repost · Share" overflows 375 pt; keep one row, tighter, then icons only.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: CYSpacing.md, content: content)
                    .fixedSize(horizontal: true, vertical: false)
                HStack(spacing: CYSpacing.sm, content: content)
                    .fixedSize(horizontal: true, vertical: false)
                HStack(spacing: CYSpacing.md, content: content)
                    .labelStyle(.iconOnly)
            }
        }
    }
    /// MP cy-post-card action bar: icon with the count beside it, the icon alone at 0 (`{{post.likeCount || ''}}`).
    /// The button keeps its spoken name through `accessibilityLabel`.
    @ViewBuilder private func actionCount(_ count: Int, symbol: String, active: Bool = false, activeSymbol: String? = nil) -> some View {
        if count > 0 {
            CYSocialCountLabel(count: count, symbol: symbol, active: active, activeSymbol: activeSymbol)
                .frame(minHeight: CYSpacing.minTouchTarget)
        } else {
            CYSocialCountLabel(count: count, symbol: symbol, active: active, activeSymbol: activeSymbol)
                .labelStyle(.iconOnly)
                .frame(minWidth: CYSpacing.minTouchTarget, minHeight: CYSpacing.minTouchTarget)
        }
    }
    /// The action's count when there is one (MP shows the number beside the icon), else its name.
    private func countLabel(_ count: Int, symbol: String) -> some View {
        CYSocialCountLabel(count: count, symbol: symbol)
            .font(.subheadline)
            .foregroundStyle(.secondary)
    }
}

@MainActor
struct ClubCommunityPostDetailView: View {
    let identity: ClubReadIdentity
    let clubID: Int?
    let post: ClubCommunityPost
    @StateObject private var model: ClubCommunityViewModel
    @State private var showingHistory = false
    @State private var toastMessage: LocalizedStringKey?
    @QuestifyReduceMotion private var reduceMotion

    init(context: ClubCommunityContext, identity: ClubReadIdentity, clubID: Int?, post: ClubCommunityPost) {
        self.identity = identity
        self.clubID = clubID
        self.post = post
        _model = StateObject(wrappedValue: ClubCommunityViewModel(context: context))
    }

    private var commentsOperation: ClubCommunityRead {
        .comments(postID: post.id, page: 1)
    }

    private var heroCoverURL: URL? {
        let candidates = post.images + [post.sportCover]
        for raw in candidates {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty, let url = URL(string: trimmed), url.scheme?.lowercased() == "https" {
                return url
            }
        }
        return nil
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: CYDS.Space.x4) {
                if let coverURL = heroCoverURL {
                    CYFullBleedHero(height: 300, blurStart: 0.42) {
                        CYAsyncImage(url: coverURL) { phase in
                            if let image = phase.image {
                                image.resizable().scaledToFill()
                            } else {
                                CYCoverArt(seed: "club-post-\(post.id)", showsDebugLabel: false)
                            }
                        }
                    } caption: {
                        if !post.clubName.isEmpty {
                            Text(verbatim: post.clubName)
                                .cyText(.meta, weight: .semibold)
                                .foregroundStyle(CYDS.Tone.text.opacity(0.85))
                        }
                        if !post.nickname.isEmpty {
                            Text(verbatim: post.nickname)
                                .cyText(.pageTitle)
                        }
                    }
                }
                CYGroupedSectionCard {
                    ClubCommunityPostTile(
                        post: post,
                        clubID: post.clubID ?? clubID,
                        identity: identity,
                        model: model,
                        commentsExpanded: true,
                        canOpenComments: false,
                        openComments: {},
                        openHistory: { showingHistory = true }
                    )
                }
                if let pending = model.pendingRecord, let targetClubID = post.clubID ?? clubID {
                    CYGroupedSectionCard {
                        Text(LocalizedStringKey("club.community.pendingLocked"))
                            .cyText(.meta)
                            .foregroundStyle(CYDS.Tone.text2)
                            .accessibilityIdentifier("club.community.detail.pendingLocked.\(pending.operationKind)")
                        if pending.operationKind == "like", pending.target.postID == post.id {
                            // Mini-program like readback: the server's current like state for this post only.
                            ClubPostLikeStateButton(postID: post.id, clubID: targetClubID)
                        }
                        if model.context.coordinator?.permitsAuthoritativeOutcomeQueries == true {
                            Button("club.community.reconcilePending") {
                                Task {
                                    await model.reconcilePending(
                                        clubID: targetClubID,
                                        post: post,
                                        refresh: commentsOperation
                                    )
                                }
                            }
                            .buttonStyle(.cy(.secondary))
                            .disabled(model.busy || model.loading)
                            .accessibilityIdentifier("club.community.detail.reconcilePending")
                        }
                    }
                }
                CYGroupedSectionCard("club.community.comments") {
                    if model.loading {
                        CYSkeleton(variant: .row, label: "club.community.loading")
                            .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                    }
                    if let notice = model.notice {
                        Text(LocalizedStringKey(notice))
                            .cyText(.meta)
                            .foregroundStyle(CYDS.Tone.text2)
                            .accessibilityIdentifier("club.community.detail.notice")
                    }
                    if model.snapshot?.comments.isEmpty == true {
                        ContentUnavailableView("club.community.noComments", systemImage: "bubble")
                            .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                    }
                    ForEach(Array((model.snapshot?.comments ?? []).enumerated()), id: \.element.id) { index, comment in
                        if index > 0 { Divider().overlay(CYDS.Tone.hairline) }
                        UGCBlockedFilterContainer(memberID: comment.memberID, authorName: comment.nickname) {
                            HStack(alignment: .top, spacing: CYSpacing.sm) {
                                ClubCommunityCommentRow(comment: comment)
                                if comment.memberID != identity.accountID {
                                    UGCSafetyMenuButton(
                                        presentation: UGCReportPresentationTarget(
                                            target: .clubPostComment(commentID: comment.id),
                                            subjectTitle: comment.content,
                                            authorMemberID: comment.memberID,
                                            authorName: comment.nickname,
                                            clubID: post.clubID ?? clubID
                                        ),
                                        compactLabel: true
                                    )
                                    .buttonStyle(.plain)
                                }
                            }
                            .accessibilityIdentifier("club.community.detail.comment.\(comment.id)")
                        }
                    }
                }
            }
            .padding(.top, heroCoverURL == nil ? CYDS.Space.x3 : 0)
            .padding(.bottom, CYDS.Space.x8)
        }
        .background(CYDS.Tone.bg.ignoresSafeArea())
        .ignoresSafeArea(edges: heroCoverURL == nil ? [] : .top)
        .navigationTitle(Text("club.community.detail"))
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await model.load(commentsOperation) }
        .navigationDestination(isPresented: $showingHistory) {
            ClubCommunityHistoryView(context: model.context, identity: identity, postID: post.id)
        }
        .task(id: identity) {
            model.invalidate()
            await model.load(commentsOperation)
            if let targetClubID = post.clubID ?? clubID {
                _ = model.recoverPendingState(clubID: targetClubID, post: post)
            }
        }
        .onDisappear { model.suspend() }
        .clubIslandStatus(message: $toastMessage, tone: .info, surface: "community")
        .cySheet(item: $model.review, onDismiss: { model.cancelReview() }) { review in
            ClubCommunityReviewView(review: review, model: model, refresh: commentsOperation) { settled in
                toastMessage = ClubCommunityToast.message(for: settled)
            }
        }
    }
}

@MainActor
struct ClubCommunityComposer: View {
    @ObservedObject var model: ClubCommunityViewModel
    let clubID: Int
    let post: ClubCommunityPost?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @ScaledMetric(relativeTo: .body) private var editorMinHeight: CGFloat = 120
    @State private var content = ""
    @State private var images: [String] = []
    @State private var uploading = false
    @State private var canAnnounce = false
    @State private var asAnnouncement = false
    @State private var postRef: ClubPostRefOption?
    /// P31: Cancel with content asks Save draft / Delete / Keep editing.
    @State private var confirmingExit = false
    @State private var keepsDraft = true
    @StateObject private var imageBridge: ClubPostImageComposerBridge
    init(model: ClubCommunityViewModel, clubID: Int, post: ClubCommunityPost?) {
        self.model = model
        self.clubID = clubID
        self.post = post
        _imageBridge = StateObject(
            wrappedValue: ClubPostImageComposerBridge(
                context: model.context.postImagePicker,
                clubID: clubID,
                postID: post?.id
            )
        )
    }
    private var canSubmitPost: Bool {
        !(model.busy || uploading || imageBridge.isBusy || content.count > 300 || (content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && images.isEmpty))
    }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                    CYRevolutTextArea(
                        label: appLocalized("club.community.content", locale: locale),
                        text: $content,
                        placeholder: locale.pick("有什么新鲜好玩的分享吗？", "Share something new?"),
                        errorMessage: content.count > 300 ? locale.pick("超出字数限制", "Over the character limit") : nil,
                        maxLength: 300,
                        minHeight: editorMinHeight
                    )
                    .accessibilityLabel(Text("club.community.content"))
                    .accessibilityIdentifier("club.community.content")
                    .padding(.horizontal, CYDS.Space.pageX)

                    CYGroupedSectionCard {
                        ClubPostImageSectionView(
                            bridge: imageBridge,
                            images: $images,
                            uploading: $uploading,
                            notice: $model.notice
                        )
                    }
                    if post == nil, model.context.loadPostRefs != nil || canAnnounce {
                        CYGroupedSectionCard {
                            if let loadPostRefs = model.context.loadPostRefs {
                                // CLB-G05: MP cy-post-compose club mode (index.wxml:63-92) — one play record per post.
                                ClubGapPlayRecordPickerRow(selected: $postRef, load: loadPostRefs)
                            }
                            if model.context.loadPostRefs != nil && canAnnounce {
                                Divider().overlay(CYDS.Tone.hairline)
                            }
                            if canAnnounce {
                                // MP post-compose 作为公告发布 (owner / content managers only).
                                Toggle(isOn: $asAnnouncement) { Text("club.community.asNotice") }
                                    .accessibilityIdentifier("club.community.asNotice")
                            }
                        }
                    }
                }
                .padding(.top, CYDS.Space.x3)
                .padding(.bottom, 96)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(CYDS.Tone.bg.ignoresSafeArea())
            .cyFloatingPrimary {
                Button {
                    let operation: ClubCommunityOperation = post == nil
                        ? .create(content: content, images: images, notice: canAnnounce && asAnnouncement, ref: postRef)
                        : .update(content: content, images: images, requestID: UUID().uuidString)
                    model.stageDraft(operation, clubID: clubID, post: post)
                    discardDraft()
                    dismiss()
                } label: {
                    Text("club.community.review")
                }
                .buttonStyle(.cy(.primary, fullWidth: true))
                .disabled(!canSubmitPost)
                .accessibilityIdentifier("club.community.reviewDraft")
            }
            .navigationTitle(post == nil ? Text("club.community.create") : Text("club.community.edit"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if let post {
                        ClubPostEditExitControl(post: post, clubID: clubID, source: model,
                            content: $content, images: $images, canExit: { !model.busy && !uploading && !imageBridge.isBusy }, close: { dismiss() })
                    } else { Button("club.community.cancel", action: cancelNewPost) }
                }
            }
            .task {
                guard post == nil, let evidence = try? await model.context.evidence(clubID, nil, nil) else { return }
                canAnnounce = evidence.allows(.create(content: "", images: [], notice: true))
            }
            .onAppear {
                if content.isEmpty && images.isEmpty {
                    content = post?.content ?? ""
                    images = post?.images ?? []
                    restoreDraft()
                }
                imageBridge.bind(initialReferences: images)
            }
            .onDisappear {
                persistDraft()
                imageBridge.invalidate()
            }
        }
        .modifier(ClubPostDraftExitDialog(isPresented: $confirmingExit, save: saveAndClose, delete: deleteAndClose))
        .interactiveDismissDisabled(post.map {
            model.busy || uploading || imageBridge.isBusy || ClubPostEditDraft(content: content, images: images) !=
                ClubPostEditDraft(content: $0.content, images: $0.images)
        } ?? false)
    }

    private var accountID: Int? {
        (try? model.context.currentSession())?.identity.accountID
    }

    private var currentDraft: ClubPostDraft {
        ClubPostDraft(content: content, images: images)
    }

    private func cancelNewPost() {
        if currentDraft.isEmpty || accountID == nil { discardDraft(); dismiss() } else { confirmingExit = true }
    }

    private func saveAndClose() {
        keepsDraft = true
        dismiss()
    }

    private func deleteAndClose() {
        discardDraft()
        dismiss()
    }

    private func discardDraft() {
        guard post == nil else { return }
        keepsDraft = false
        ClubPostDraftStore.clear(accountID: accountID, clubID: clubID)
    }

    private func restoreDraft() {
        guard post == nil, let draft = ClubPostDraftStore.load(accountID: accountID, clubID: clubID) else { return }
        content = draft.content
        images = draft.images
    }

    /// MP post-compose `persist` on close: a swipe-down or Save draft keeps the words for next time.
    private func persistDraft() {
        guard post == nil, keepsDraft else { return }
        ClubPostDraftStore.save(currentDraft, accountID: accountID, clubID: clubID)
    }
}

/// P31 drafts-on-cancel dialog, kept out of the composer body (compile-time rule 03:50).
private struct ClubPostDraftExitDialog: ViewModifier {
    @Binding var isPresented: Bool
    let save: () -> Void
    let delete: () -> Void

    func body(content: Content) -> some View {
        content.cyDialogSheet(Text("club.community.draftTitle"), isPresented: $isPresented, titleVisibility: .visible) {
            Button("club.community.draftSave", action: save)
            Button("club.community.draftDelete", role: .destructive, action: delete)
            Button("club.community.draftKeep", role: .cancel) {}
        } message: {
            Text("club.community.draftMessage")
        }
    }
}

/// Pushed club-scoped screens title themselves; the cross-club feed sits under its host's title.
private struct ClubCommunityPushedTitle: ViewModifier {
    let title: LocalizedStringKey?
    @ViewBuilder func body(content: Content) -> some View {
        if let title {
            content.navigationTitle(Text(title)).navigationBarTitleDisplayMode(.inline)
        } else {
            content
        }
    }
}

/// Share message for a club post (MP share card title): the club name and the first line of the post.
enum ClubPostShareText {
    static func text(post: ClubCommunityPost, locale: Locale) -> String {
        let excerpt = post.content.split(separator: "\n").first.map(String.init).map { String($0.prefix(60)) } ?? ""
        let club = post.clubName.isEmpty ? locale.pick("俱乐部", "Club") : post.clubName
        return excerpt.isEmpty ? locale.pick("来看看「\(club)」的帖子", "A post from \(club)")
            : locale.pick("「\(club)」：\(excerpt)", "\(club): \(excerpt)")
    }
}

private enum ClubCommunityToast {
    static func message(for operation: ClubCommunityOperation) -> LocalizedStringKey? {
        switch operation {
        case .pin(true, _): return "club.community.pin.toast"
        case .pin(false, _): return "club.community.unpin.toast"
        case .delete, .deleteComment: return "club.community.delete.toast"
        default: return nil
        }
    }
}

@MainActor
struct ClubCommunityReviewView: View {
    let review: ClubCommunityReview
    @ObservedObject var model: ClubCommunityViewModel
    let refresh: ClubCommunityRead
    var onSettled: ((ClubCommunityOperation) -> Void)? = nil
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var submitPhase: CYSubmitPhase = .idle

    private var isDestructiveOperation: Bool {
        switch review.operation {
        case .delete, .deleteComment, .report, .reportComment: return true
        default: return false
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                    CYGroupedSectionCard {
                        Text(LocalizedStringKey("club.community." + review.operation.labelKey))
                            .cyText(.cardTitle)
                            .foregroundStyle(CYDS.Tone.text)
                            .accessibilityAddTraits(.isHeader)

                        // X10 (parity r1): name the post / comment by its words, never by internal ids.
                        if let target = review.evidence.comment?.content ?? review.evidence.post?.content,
                           !target.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            Text(verbatim: target)
                                .cyText(.body)
                                .foregroundStyle(CYDS.Tone.text2)
                                .lineLimit(typeSize.isAccessibilitySize ? 8 : 3)
                        }

                        switch review.operation {
                        case let .create(content, images, _, _), let .update(content, images, _):
                            Text(verbatim: content)
                                .cyText(.body)
                                .foregroundStyle(CYDS.Tone.text)
                            ForEach(Array(images.enumerated()), id: \.offset) { index, image in
                                ClubCommunityReferenceCover(reference: image, index: index)
                            }
                        case let .comment(content):
                            let commentValue = content.isEmpty ? PageTemplateVoiceOver.dash : content
                            Text(verbatim: commentValue)
                                .cyText(.body)
                                .foregroundStyle(CYDS.Tone.text)
                                .accessibilityLabel(PageTemplateVoiceOver.spoken(commentValue, locale: locale))
                        case .report, .reportComment:
                            Text("club.community.queuedExplanation")
                                .cyText(.meta)
                                .foregroundStyle(CYDS.Tone.text2)
                        case .toggleLike, .repost:
                            Text("club.community.toggleWarning")
                                .cyText(.meta)
                                .foregroundStyle(CYDS.Tone.text2)
                        case let .pin(pinned, _):
                            Text(pinned ? "club.community.pin" : "club.community.unpin")
                                .cyText(.body)
                                .foregroundStyle(CYDS.Tone.text)
                        default:
                            Text("club.community.deleteWarning")
                                .cyText(.meta)
                                .foregroundStyle(CYDS.Tone.danger)
                        }

                        // E2E R13: the note follows the same grant that admits the write; a granted Confirm never says "unavailable".
                        if model.context.coordinator?.permitsInjectedWrites != true {
                            Label { Text("club.community.offline") } icon: { Image(systemName: "wifi.slash") }
                                .cyText(.meta)
                                .foregroundStyle(CYDS.Tone.text2)
                        }
                    }

                    CYSubmitButton(
                        "club.community.confirm",
                        phase: submitPhase,
                        kind: isDestructiveOperation ? .destructive : .primary
                    ) {
                        submitPhase = .working
                        Task {
                            if await model.confirm(expected: review, refresh: refresh) {
                                submitPhase = .done
                                onSettled?(review.operation)
                                dismiss()
                            } else {
                                submitPhase = .failed
                            }
                        }
                    }
                    .disabled(model.busy)
                    .padding(.horizontal, CYDS.Space.pageX)
                    .accessibilityIdentifier("club.community.confirm")
                }
                .padding(.top, CYDS.Space.x3)
                .padding(.bottom, CYDS.Space.x8)
            }
            .background(CYDS.Tone.bg.ignoresSafeArea())
            .navigationTitle(Text("club.community.review"))
            .navigationBarTitleDisplayMode(.inline)
        }
        .cyDomainSheet(detents: [.half, .full])
        .interactiveDismissDisabled(model.busy)
    }
}

@MainActor
struct ClubCommunityCommentsView: View {
    let identity: ClubReadIdentity, clubID: Int, post: ClubCommunityPost
    @StateObject private var model: ClubCommunityViewModel
    @State private var content = ""
    @State private var evidence: ClubCommunityEvidence?
    @Environment(\.locale) private var locale
    @QuestifyReduceMotion private var reduceMotion
    init(context: ClubCommunityContext, identity: ClubReadIdentity, clubID: Int, post: ClubCommunityPost) {
        self.identity = identity; self.clubID = clubID; self.post = post
        _model = StateObject(wrappedValue: ClubCommunityViewModel(context: context))
    }
    private var operation: ClubCommunityRead { .comments(postID: post.id, page: 1) }
    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: CYDS.Space.x4) {
                if model.loading || model.notice != nil {
                    CYGroupedSectionCard {
                        if model.loading {
                            CYSkeleton(variant: .row, label: "club.community.loading")
                                .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                        }
                        if let notice = model.notice {
                            Text(LocalizedStringKey(notice))
                                .cyText(.meta)
                                .foregroundStyle(CYDS.Tone.text2)
                        }
                    }
                }
                if let pending = model.pendingRecord {
                    CYGroupedSectionCard {
                        Text(LocalizedStringKey("club.community.pendingLocked"))
                            .cyText(.meta)
                            .foregroundStyle(CYDS.Tone.text2)
                            .accessibilityIdentifier("club.community.comments.pendingLocked.\(pending.operationKind)")
                        if model.context.coordinator?.permitsAuthoritativeOutcomeQueries == true {
                            Button("club.community.reconcilePending") {
                                Task { await model.reconcilePending(clubID: clubID, post: post, refresh: operation) }
                            }
                            .buttonStyle(.cy(.secondary))
                            .disabled(model.busy || model.loading)
                            .accessibilityIdentifier("club.community.comments.reconcilePending")
                        }
                    }
                }
                CYGroupedSectionCard {
                    if model.snapshot?.comments.isEmpty == true {
                        ContentUnavailableView("club.community.noComments", systemImage: "bubble")
                            .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                    }
                    ForEach(Array((model.snapshot?.comments ?? []).enumerated()), id: \.element.id) { index, comment in
                        if index > 0 { Divider().overlay(CYDS.Tone.hairline) }
                        UGCBlockedFilterContainer(memberID: comment.memberID, authorName: comment.nickname) {
                            VStack(alignment: .leading, spacing: CYSpacing.sm) {
                                HStack(alignment: .top, spacing: CYSpacing.sm) {
                                    ClubCommunityCommentRow(comment: comment)
                                    Spacer(minLength: 0)
                                    if comment.memberID != identity.accountID {
                                        UGCSafetyMenuButton(
                                            presentation: UGCReportPresentationTarget(
                                                target: .clubPostComment(commentID: comment.id),
                                                subjectTitle: comment.content,
                                                authorMemberID: comment.memberID,
                                                authorName: comment.nickname,
                                                clubID: clubID
                                            ),
                                            compactLabel: true
                                        )
                                    }
                                }
                                let moderator = evidence?.owner == true || evidence?.administrator == true || post.viewerCanManage
                                if identity.isSignedIn {
                                    let canDelete = comment.memberID == identity.accountID || moderator
                                    Button(role: canDelete ? .destructive : nil) {
                                        Task { await model.prepare(canDelete ? .deleteComment : .reportComment, clubID: clubID, post: post, comment: comment) }
                                    } label: {
                                        Text(LocalizedStringKey(canDelete ? "club.community.deleteComment" : "club.community.reportComment"))
                                            .cyText(.meta)
                                            .foregroundStyle(canDelete ? CYDS.Tone.danger : CYDS.Tone.text2)
                                            .frame(minHeight: CYSpacing.minTouchTarget, alignment: .leading)
                                            .contentShape(Rectangle())
                                    }
                                    .disabled(model.busy || model.context.coordinator?.permitsInjectedWrites != true)
                                }
                            }
                            .buttonStyle(.plain)
                            .accessibilityElement(children: .contain)
                            .accessibilityIdentifier("club.community.comment.\(comment.id)")
                        }
                    }
                }
                VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                    CYRevolutTextArea(
                        label: appLocalized("club.community.commentContent", locale: locale),
                        text: $content,
                        placeholder: appLocalized("club.community.commentContent", locale: locale),
                        minHeight: 76
                    )
                    .accessibilityIdentifier("club.community.commentContent")
                    Button("club.community.review") {
                        Task { await model.prepare(.comment(content), clubID: clubID, post: post) }
                    }
                    .buttonStyle(.cy(.primary, fullWidth: true))
                    .disabled(content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !identity.isSignedIn || model.busy || model.pendingRecord != nil || model.context.coordinator?.permitsInjectedWrites != true)
                }
                .padding(.horizontal, CYDS.Space.pageX)
            }
            .padding(.top, CYDS.Space.x3)
            .padding(.bottom, CYDS.Space.x8)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(CYDS.Tone.bg.ignoresSafeArea())
        .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: model.loading)
        .navigationTitle(Text("club.community.comments"))
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await model.load(operation) }
        .task(id: identity) {
            model.invalidate(); content = ""; evidence = nil
            await model.load(operation)
            _ = model.recoverPendingState(clubID: clubID, post: post)
            if let fresh = try? await model.context.evidence(clubID, post, nil), fresh.identity == identity { evidence = fresh }
        }
        .onDisappear { model.invalidate(); content = ""; evidence = nil }
        .cySheet(item: $model.review, onDismiss: { model.cancelReview() }) { review in ClubCommunityReviewView(review: review, model: model, refresh: operation) }
    }
}

@MainActor
struct ClubCommunityHistoryView: View {
    let identity: ClubReadIdentity, postID: Int
    @StateObject private var model: ClubCommunityViewModel
    @Environment(\.locale) private var locale
    @QuestifyReduceMotion private var reduceMotion
    init(context: ClubCommunityContext, identity: ClubReadIdentity, postID: Int) {
        self.identity = identity; self.postID = postID; _model = StateObject(wrappedValue: ClubCommunityViewModel(context: context))
    }
    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: CYDS.Space.x4) {
                if model.loading || model.notice != nil {
                    CYGroupedSectionCard {
                        if model.loading {
                            CYSkeleton(variant: .row, label: "club.community.loading")
                                .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                        }
                        if let notice = model.notice {
                            Text(LocalizedStringKey(notice))
                                .cyText(.meta)
                                .foregroundStyle(CYDS.Tone.text2)
                        }
                    }
                }
                if model.snapshot?.history.isEmpty == true {
                    CYGroupedSectionCard {
                        ContentUnavailableView("club.community.noHistory", systemImage: "clock.arrow.circlepath")
                            .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                    }
                }
                ForEach(model.snapshot?.history ?? []) { revision in
                    CYGroupedSectionCard {
                        LabeledContent("club.community.version") {
                            Text(verbatim: String(revision.snapshotVersion)).monospacedDigit()
                        }
                        let contentValue = revision.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? PageTemplateVoiceOver.dash : revision.content
                        Text(verbatim: contentValue)
                            .cyText(.body)
                            .foregroundStyle(CYDS.Tone.text)
                            .accessibilityLabel(PageTemplateVoiceOver.spoken(contentValue, locale: locale))
                        let timeValue = revision.createTime.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? PageTemplateVoiceOver.dash : revision.createTime
                        Text(verbatim: timeValue)
                            .cyText(.meta)
                            .foregroundStyle(CYDS.Tone.text2)
                            .monospacedDigit()
                            .accessibilityLabel(PageTemplateVoiceOver.spoken(timeValue, locale: locale))
                        ForEach(Array(revision.images.enumerated()), id: \.offset) { index, value in
                            ClubCommunityReferenceCover(reference: value, index: index)
                        }
                    }
                }
            }
            .padding(.top, CYDS.Space.x3)
            .padding(.bottom, CYDS.Space.x8)
        }
        .background(CYDS.Tone.bg.ignoresSafeArea())
        .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: model.loading)
        .navigationTitle(Text("club.community.history"))
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await model.load(.history(postID: postID)) }
            .task(id: identity) { model.invalidate(); await model.load(.history(postID: postID)) }
            .onDisappear { model.invalidate() }
    }
}

private struct ClubCommunityCommentRow: View {
    let comment: ClubCommunityComment
    @Environment(\.locale) private var locale
    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.xs) {
            if comment.nickname.isEmpty {
                Text("club.community.user")
            } else {
                Text(verbatim: comment.nickname)
            }
            Text(verbatim: shown(comment.content))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel(PageTemplateVoiceOver.spoken(shown(comment.content), locale: locale))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
    private func shown(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? PageTemplateVoiceOver.dash : value
    }
}

private struct ClubCommunityReferenceCover: View {
    let reference: String
    let index: Int
    var body: some View {
        let trimmed = reference.trimmingCharacters(in: .whitespacesAndNewlines)
        VStack(alignment: .leading, spacing: CYSpacing.xs) {
            Color.clear
                .aspectRatio(16.0 / 10.0, contentMode: .fit)
                .overlay {
                    if let url = Self.https(trimmed) {
                        CYAsyncImage(url: url) { phase in
                            if let image = phase.image { image.resizable().scaledToFill() }
                            else { CYCoverArt(seed: trimmed, showsDebugLabel: false) }
                        }
                    } else {
                        CYCoverArt(seed: trimmed.isEmpty ? "club-community" : trimmed, showsDebugLabel: false)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: CYRadius.card, style: .continuous))
                .accessibilityLabel(Text("club.community.image") + Text(verbatim: " \(index + 1)"))
                .accessibilityAddTraits(.isImage)
            if !trimmed.isEmpty {
                Text(verbatim: trimmed)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
                    .accessibilityHidden(true)
            }
        }
    }
    private static func https(_ value: String) -> URL? {
        guard let url = URL(string: value), url.scheme?.lowercased() == "https" else { return nil }
        return url
    }
}
