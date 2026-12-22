import CheinRoute
import SwiftUI

private struct AccountCollectionFavoritesGateKey: Hashable {
    let readerID: ObjectIdentifier
    let readerScope: UUID
    let gateID: ObjectIdentifier?
    let gateScope: UUID?
    let authenticated: Bool
    let configured: Bool
    @MainActor init(reader: any AccountCollectionReading, gate: (any SquareCommunityFeatureReading)?) {
        readerID = ObjectIdentifier(reader)
        readerScope = reader.scope
        gateID = gate.map { ObjectIdentifier($0) }
        gateScope = gate?.scope
        authenticated = reader.isAuthenticated
        configured = reader.isConfigured
    }
}

@MainActor struct AccountCollectionFavoritesView: View {
    let reader: any AccountCollectionReading
    let onOpenTopic: (Int) -> Void
    var pageSize = 10
    var onOpenPost: ((SquareContentRoute) -> Void)? = nil
    var favoriteRemoval: ProfileFavoriteRemovalController? = nil
    var communityGate: (any SquareCommunityFeatureReading)? = nil
    @Environment(\.playerGapService) private var playerGapService
    @Environment(\.socialRoamCapabilities) private var socialRoam
    @Environment(\.locale) private var locale
    @State private var selectedTab: Tab = .posts
    @State private var gateModel = AccountCollectionCommunityGateModel()
    private enum Tab: Hashable { case posts, topics, cityNodes }
    private var gateKey: AccountCollectionFavoritesGateKey { AccountCollectionFavoritesGateKey(reader: reader, gate: communityGate) }
    /// Nil, signed-out, unconfigured, pending, denied, and failed all stay closed.
    private var postsAllowed: Bool { gateModel.postsAllowed(reader: reader, gate: communityGate) }
    private var showsCityNodesTab: Bool { playerGapService != nil }
    var body: some View {
        VStack(spacing: 0) {
            // A4-02: 删除我的帖文 lives on 我的帖文 / 帖文详情 / 俱乐部, not on 我的收藏 (MP mylike has no such block).
            if postsAllowed || showsCityNodesTab {
                // X5 (MP owner ruling 2026-07-31): tabs switch content areas, as on mylike (system segmented control).
                Picker(selection: $selectedTab) {
                    if postsAllowed { Text("social.posts").tag(Tab.posts) }
                    Text("searchMap.kind.topic").tag(Tab.topics)
                    if showsCityNodesTab { Text("accountCollection.favorites.nodesTab").tag(Tab.cityNodes) }
                } label: {
                    Text("accountCollection.favorites.title")
                }
                .cyAdaptiveSegmented()
                .padding(.horizontal).padding(.vertical, 8)
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel(Text("accountCollection.favorites.title"))
                    .accessibilityIdentifier("accountCollection.favorites.tabs")
            }
            if showsCityNodesTab && selectedTab == .cityNodes {
                // mylike.wxml nodes tab: signed out is 登录后查看收藏 + 登录, same as the other tabs.
                if !reader.isAuthenticated {
                    ScrollView {
                        AccountCollectionIssueView(issue: .login, favorites: true)
                            .padding(.horizontal, CYDS.Space.pageX)
                            .padding(.top, CYDS.Space.x8)
                    }
                } else {
                    AccountCollectionFavoriteNodesView()
                }
            } else if postsAllowed && selectedTab == .posts {
                if let socialRoam, let service = socialRoam.squareMine {
                    // Saved posts still come from the v1 bookmark read. The list sentences follow mylike.wxml
                    // (登录后查看收藏 / 收藏加载失败 + the server line / 暂无收藏的帖文 / 已加载全部帖文).
                    AccountCollectionBookmarkPostsView(service: service, token: socialRoam.token, reader: reader,
                                                       detailReader: communityGate as? any SquareReading,
                                                       detailActions: socialRoam.socialActions)
                        .id(reader.scope)
                } else {
                    AccountCollectionFavoritePostsView(reader: reader, pageSize: pageSize, onOpenPost: onOpenPost, favoriteRemoval: favoriteRemoval)
                }
            } else {
                AccountCollectionFavoriteTopicsView(reader: reader, onOpenTopic: onOpenTopic, pageSize: pageSize, retryGate: {
                    await gateModel.load(reader: { reader }, gate: { communityGate }, forceRetry: gateModel.failed)
                })
            }
        }
        .cyLiquidCanvas()
        .cyPageTitle("accountCollection.favorites.title")
        .cyHideTabBar()
        .task(id: gateKey) { await gateModel.load(reader: { reader }, gate: { communityGate }) }
        .onChange(of: gateKey) { _, _ in
            gateModel.invalidateIfIdentityChanged(reader: { reader }, gate: { communityGate })
        }
    }
}

/// The host resets the whole collection for session revisions. Each tab has its
/// own reader lifecycle, so switching tabs cancels a pending page completion.
@MainActor private struct AccountCollectionFavoriteTopicsView: View {
    let reader: any AccountCollectionReading
    let onOpenTopic: (Int) -> Void
    var pageSize = 10
    var retryGate: (() async -> Void)? = nil
    @StateObject private var model = AccountCollectionFavoritesScreenModel()
    @Environment(\.topicUnlikeController) private var unlike
    @Environment(\.locale) private var locale
    @State private var unliked: Set<Int> = []
    @State private var showRecommendNote = false
    /// a11y-dt r3: the mylike share glyph grows with Dynamic Type inside its 44 pt circle.
    @ScaledMetric(relativeTo: .body) private var shareGlyph: CGFloat = 16
    private var key: AccountCollectionLoadKey { AccountCollectionLoadKey(reader: reader) }
    @State private var skeletonShown = false
    private var isLoadingNow: Bool { (model.state.isLoading && model.state.visibleRows(scope: key.scope).isEmpty) || model.state.loadedScope != key.scope }
    var body: some View {
        ScrollView {
            LazyVStack(spacing: CYDS.Space.x3) {
            if reader.isOfflineExample { Label("accountCollection.offlineExample", systemImage: "testtube.2").font(.footnote).foregroundStyle(.secondary) }
            if !reader.isAuthenticated { AccountCollectionIssueView(issue: .login, favorites: true) }
            else if !reader.isConfigured { AccountCollectionIssueView(issue: .notConfigured) }
            else if isLoadingNow || skeletonShown {
                // Loading-to-content (docs/release/motion-spec-loading.md): skeleton after 120 ms, held 350 ms.
                if skeletonShown {
                    CYSkeleton(variant: .card, label: "accountCollection.loading")
                        .accessibilityIdentifier("accountCollection.favorites.loading").listRowBackground(Color.clear)
                }
            } else if let issue = model.state.issue {
                AccountCollectionIssueView(issue: issue, retry: { Task { await refresh() } }, favorites: true)
            } else {
                // MP wave2 6bb7318d (mylike.wxml:18 cy-inline-error kind="data"): a failed refresh keeps the cards.
                // mylike.wxml refreshError is the inline title (server sentence, else 喜欢列表加载失败 / 服务暂不可用，请稍后重试).
                if let issue = model.state.refreshIssue {
                    CYInlineError(text: AccountCollectionFavoriteRefreshCopy.inline(issue, posts: false, locale: locale), retryTitle: "action.retry", onRetry: { Task { await refresh() } })
                        .accessibilityIdentifier("accountCollection.favorites.refreshFailed")
                }
                // mylike.wxml 推荐说明: shown once topics exist; honest that unfavoriting keeps recorded interest.
                if !model.state.visibleRows(scope: key.scope).filter({ !unliked.contains($0.id) }).isEmpty {
                    Button { showRecommendNote = true } label: {
                        Label { Text("member.favorites.recommendNote.entry", tableName: "MemberProfile") } icon: { Image(systemName: "info.circle") }
                    }
                    .accessibilityIdentifier("accountCollection.favorites.recommendNote")
                }
                if model.state.visibleRows(scope: key.scope).filter({ !unliked.contains($0.id) }).isEmpty {
                    CYEmptyState(systemImage: "tray", "accountCollection.favorites.empty")
                        .accessibilityIdentifier("accountCollection.favorites.empty").listRowBackground(Color.clear)
                }
                ForEach(Array(model.state.visibleRows(scope: key.scope).filter { !unliked.contains($0.id) }.enumerated()), id: \.element.id) { _, topic in
                    CYGroupedCard {
                    Button { onOpenTopic(topic.id) } label: { AccountCollectionFavoriteCard(topic: topic) }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("accountCollection.favorite.\(topic.id)")
                        .overlay(alignment: .topTrailing) {
                            HStack(spacing: 0) {
                                // A4-04: MP mylike topic card 分享 (wxml:50-55) → the public topic link.
                                if let url = PublicContentShareLink.topic(id: topic.id) {
                                    ShareLink(item: url, subject: Text(verbatim: topic.name)) {
                                        // MP: pages/mylike/mylike.wxml:90 (icon_up.png, 32rpx glyph in the glass circle)
                                        MPAsset.FeatureIcon.iconUp.resizable().scaledToFit().frame(width: shareGlyph, height: shareGlyph)
                                            .frame(minWidth: 44, minHeight: 44)
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel(Text("accountCollection.favorite.share"))
                                    .accessibilityValue(Text(verbatim: topic.name))
                                    .accessibilityIdentifier("accountCollection.favorite.share.\(topic.id)")
                                }
                                if let unlike, unlike.isAvailable { TopicUnlikeButton(topicID: topic.id, controller: unlike).accessibilityValue(Text(verbatim: topic.name)) }
                            }
                        }
                        // A4-06: MP onReachBottom — the last card loads the next page; 加载更多 stays as the fallback.
                        .onAppear {
                            let rows = model.state.visibleRows(scope: key.scope)
                            guard topic.id == rows.last?.id, model.state.pagination.hasMore, !model.state.isLoadingMore,
                                  model.state.moreIssue == nil else { return }
                            Task { await loadMore() }
                        }
                    }
                }
                if let issue = model.state.moreIssue {
                    AccountCollectionIssueView(issue: issue, retry: { Task { await loadMore() } })
                } else if model.state.pagination.hasMore {
                    CYLoadMoreRow("accountCollection.loadMore", isLoading: model.state.isLoadingMore) { Task { await loadMore() } }
                        .accessibilityIdentifier("accountCollection.favorites.loadMore")
                } else if !model.state.visibleRows(scope: key.scope).isEmpty {
                    Text("member.favorites.topicsEnd", tableName: "MemberProfile").font(.footnote).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity).accessibilityIdentifier("accountCollection.favorites.end")
                }
            }
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.vertical, CYDS.Space.x3)
        }
        .cySkeletonTiming(isLoading: isLoadingNow && reader.isAuthenticated && reader.isConfigured, visible: $skeletonShown)
        // mylike.js onPullDownRefresh parity. Native restyle r1 (spec §3.1): pull to refresh is the one refresh.
        .refreshable { await refresh() }
        .modifier(AccountCollectionReadLifecycle(key: key, refresh: refresh, cancel: model.cancelPending).refreshingOnReturn(refreshOnReturn))
        .modifier(TopicUnlikeFlow(controller: unlike) { unliked.insert($0) })
        .cySheet(isPresented: $showRecommendNote) {
            MemberFavoritesRecommendNoteSheet { showRecommendNote = false }
                .themeDomain(.player)
                .cySheet()
        }
    }
    private func refresh() async {
        guard reader.isAuthenticated, reader.isConfigured else { model.invalidate(); return }
        unliked = []
        async let gateReload: Void = reloadGate()
        await model.refresh(reader: reader, pageSize: pageSize)
        await gateReload
    }
    private func refreshOnReturn() async {
        guard reader.isAuthenticated, reader.isConfigured else { model.invalidate(); return }
        await model.refreshOnReturn(reader: reader, pageSize: pageSize)
    }
    private func reloadGate() async { await retryGate?() }
    private func loadMore() async {
        guard reader.isAuthenticated, reader.isConfigured else { model.invalidate(); return }
        await model.loadMore(reader: reader, pageSize: pageSize)
    }
}

/// Native list row (thumbnail + title + metadata); artwork and topic routes remain server-backed.
private struct AccountCollectionFavoriteCard: View {
    let topic: TopicSummary
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.locale) private var locale
    /// VoiceOver "Categories, …": the locale's separator (full-width comma in Chinese), never an English ": ".
    private func factLabel(_ key: String.LocalizationValue, _ value: String) -> Text {
        Text(verbatim: appJoinedPair(appLocalized(key, locale: locale), value, locale: locale))
    }
    /// a11y-dt r3: at accessibility sizes the 64 pt thumbnail and the 88 pt control reserve left the title about
    /// a third of the row; the thumbnail goes above the text (share / unlike sit beside it), same order.
    private var cardLayout: AnyLayout {
        typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
    }
    var body: some View {
        cardLayout {
            Group {
                if let url = QuestifyCardArtwork.safeURL(topic.imageURL) {
                    CYAsyncImage(url: url) { phase in
                        if let image = phase.image { image.resizable().scaledToFill() }
                        else { Image(systemName: "photo").foregroundStyle(.secondary) }
                    }
                } else {
                    Image(systemName: "photo").foregroundStyle(.secondary)
                }
            }
            .frame(width: 64, height: 64)
            .clipped()
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                if topic.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text("accountCollection.favorites.untitled").font(.headline)
                } else {
                    Text(verbatim: topic.name).font(.headline)
                }
                Group {
                    if let categories = topic.favoriteCategoryText {
                        Label { Text(verbatim: categories) } icon: { Image(systemName: "tag").accessibilityHidden(true) }
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(factLabel("accountCollection.favorites.categories", categories))
                            .accessibilityIdentifier("accountCollection.favorite.categories.\(topic.id)")
                    }
                    // Unknown stop count is an em dash (pages/mylike page model), never 未知 or 0.
                    TopicTotalStops(count: topic.locationCount, identifier: "accountCollection.totalStops.\(topic.id)", unknownMark: AccountCollectionFavoritesDisplay.unknownMark)
                        .labeledContentStyle(CYTrailingCountStyle())
                    if let place = topic.addressName, !place.isEmpty {
                        Label { Text(verbatim: place) } icon: { Image(systemName: "mappin.and.ellipse").accessibilityHidden(true) }
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(factLabel("accountCollection.favorites.place", place))
                    }
                }
                .font(.subheadline).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            // Room for the share / unlike controls overlaid at the top trailing corner (beside the thumbnail at AX sizes).
            .padding(.trailing, typeSize.isAccessibilitySize ? 0 : 88)
        }
        .foregroundStyle(.primary)
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text("accountCollection.favorites.openHint"))
    }
}

@MainActor struct AccountCollectionAccountLinks: View {
    let reader: any AccountCollectionReading
    let onOpenTopic: (Int) -> Void
    var rewards: (any NonCashRewardReading)? = nil
    var pledge: RewardPledgeEntry? = nil
    var onOpenPost: ((SquareContentRoute) -> Void)? = nil
    var favoriteRemoval: ProfileFavoriteRemovalController? = nil
    var couponReader: (any AccountCollectionReading)? = nil
    private var ownedCouponReader: any AccountCollectionReading { couponReader ?? reader }
    var favoritesReader: (any AccountCollectionReading)? = nil
    private var savedReader: any AccountCollectionReading { favoritesReader ?? reader }
    var rewardMerchant: PublicMerchantHomeContext? = nil
    var communityGate: (any SquareCommunityFeatureReading)? = nil
    var body: some View {
        let saved = savedReader, renderedScope = saved.scope
        Section {
            // 1.0: non-cash rewards and pledges are not served (`api/rewards/noncash/*`, `api/reward-pledge/*`,
            // CheinUnservedFeature.moneyExtras); 我的收藏 below stays.
            if CheinUnservedFeature.moneyExtras.isShown {
                NavigationLink {
                    NonCashRewardsView(reader: reader, rewards: rewards, merchantHome: rewardMerchant, pledge: pledge).id(reader.scope)
                } label: { Label("rewards.title", systemImage: "gift") }
                .accessibilityIdentifier("rewards.open")
            }
            NavigationLink {
                AccountCollectionFavoritesView(reader: saved, onOpenTopic: { id in
                    guard saved.isAuthenticated, saved.isConfigured, saved.scope == renderedScope else { return }
                    onOpenTopic(id)
                }, onOpenPost: onOpenPost.map { open in { route in
                    guard saved.isAuthenticated, saved.isConfigured, saved.scope == renderedScope else { return }
                    open(route)
                } }, favoriteRemoval: favoriteRemoval, communityGate: communityGate).id(renderedScope)
            } label: { Label("accountCollection.favorites.title", systemImage: "heart") }
            .accessibilityIdentifier("accountCollection.openFavorites")
            NavigationLink {
                AccountCollectionCouponsView(reader: ownedCouponReader).id(ownedCouponReader.scope)
            } label: { Label("accountCollection.coupons.title", systemImage: "ticket") }
            .accessibilityIdentifier("accountCollection.openCoupons")
        }
    }
}

@MainActor private struct AccountCollectionFavoritePostsView: View {
    let reader: any AccountCollectionReading
    let pageSize: Int
    let onOpenPost: ((SquareContentRoute) -> Void)?
    let favoriteRemoval: ProfileFavoriteRemovalController?
    @StateObject private var model = AccountCollectionPostsScreenModel()
    @Environment(\.locale) private var locale
    private var key: AccountCollectionLoadKey { AccountCollectionLoadKey(reader: reader) }
    @State private var skeletonShown = false
    private var isLoadingNow: Bool { (model.state.isLoading && model.state.visibleRows(scope: key.scope).isEmpty) || model.state.loadedScope != key.scope }
    var body: some View {
        let renderedScope = key.scope
        return ScrollView {
            LazyVStack(spacing: CYDS.Space.x3) {
            if let favoriteRemoval, reader.isAuthenticated, reader.isConfigured {
                ProfileFavoriteRecoverySection(scope: renderedScope, controller: favoriteRemoval,
                    isCurrent: { reader.isAuthenticated && reader.isConfigured && reader.scope == renderedScope },
                    onRemoved: { await refresh() })
            }
            if reader.isOfflineExample { Label("accountCollection.offlineExample", systemImage: "testtube.2").font(.footnote).foregroundStyle(.secondary) }
            if !reader.isAuthenticated { AccountCollectionIssueView(issue: .login, favorites: true) }
            else if !reader.isConfigured { AccountCollectionIssueView(issue: .notConfigured) }
            else if isLoadingNow || skeletonShown {
                // Loading-to-content (docs/release/motion-spec-loading.md): skeleton after 120 ms, held 350 ms.
                if skeletonShown {
                    CYSkeleton(variant: .card, label: "accountCollection.loading")
                        .accessibilityIdentifier("accountCollection.favorites.loading").listRowBackground(Color.clear)
                }
            } else if let issue = model.state.issue {
                AccountCollectionIssueView(issue: issue, retry: { Task { await refresh() } }, favorites: true)
            } else if case .unknown? = model.pagePhase {
                // A missing or UNKNOWN list is not an empty collection.
                CYEmptyState(systemImage: "questionmark.circle", "accountCollection.favorites.unknown",
                             actionTitle: "accountCollection.retry",
                             actionIdentifier: "accountCollection.retry",
                             action: { Task { await refresh() } })
                .accessibilityIdentifier("accountCollection.posts.unknown").listRowBackground(Color.clear)
            } else {
                // MP wave2 6bb7318d (mylike.wxml:18): a failed refresh keeps the saved posts and says so inline.
                // mylike.js finishLoadError: the inline title is the server sentence, else 收藏帖文加载失败 / 服务暂不可用，请稍后重试.
                if let issue = model.state.refreshIssue {
                    CYInlineError(text: AccountCollectionFavoriteRefreshCopy.inline(issue, posts: true, locale: locale), retryTitle: "action.retry", onRetry: { Task { await refresh() } })
                        .accessibilityIdentifier("accountCollection.posts.refreshFailed")
                }
                if model.state.visibleRows(scope: key.scope).isEmpty {
                    CYEmptyState(systemImage: "tray", "member.favorites.postsEmpty", tableName: "MemberProfile")
                    .accessibilityIdentifier("accountCollection.posts.empty").listRowBackground(Color.clear)
                }
                ForEach(model.state.visibleRows(scope: key.scope)) { post in
                    CYGroupedCard {
                    VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                    Button {
                        guard reader.isAuthenticated, reader.isConfigured,
                              model.state.loadedScope == reader.scope, post.generation == .legacySquare else { return }
                        onOpenPost?(.init(id: post.id, generation: post.generation))
                    } label: {
                        // A4-05 (mylike.wxml:25-27): the standard post card, images included.
                        SquarePostContent(post: post, compact: true, showImages: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .foregroundStyle(.primary)
                    }
                    .buttonStyle(.plain)
                    .disabled(onOpenPost == nil)
                    .accessibilityIdentifier("accountCollection.post.\(post.id)")
                    // A4-06: the last post loads the next page (MP onReachBottom); 加载更多 stays as the fallback.
                    .onAppear {
                        guard post.id == model.state.visibleRows(scope: key.scope).last?.id, model.state.pagination.hasMore,
                              !model.state.isLoadingMore, model.state.moreIssue == nil else { return }
                        Task { await loadMore() }
                    }
                    // A4-05: 取消收藏 sits behind the card's ··· menu (same reviewed removal flow and sheet).
                    .overlay(alignment: .topTrailing) {
                        HStack(spacing: 0) {
                            // r8 A4-05b (MP mylike.wxml:25-27): 分享 on the favourite post card, public posts only.
                            if let url = PublicContentShareLink.squarePost(PublicContentShareLink.l5Post(from: post)) {
                                ShareLink(item: url) {
                                    Image(systemName: "square.and.arrow.up").frame(width: 44, height: 44)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(Text("fixr8.favorites.post.share"))
                                .accessibilityValue(Text(verbatim: post.nickname ?? ""))
                                .accessibilityIdentifier("accountCollection.post.share.\(post.id)")
                            }
                            if let favoriteRemoval {
                                ProfileFavoriteRemovalEntry(post: post, scope: key.scope, controller: favoriteRemoval,
                                    isCurrent: { reader.isAuthenticated && reader.isConfigured && reader.scope == renderedScope && model.state.loadedScope == renderedScope },
                                    onRemoved: { await refresh() }, presentsAsMenu: true)
                            }
                        }
                    }
                    NativeMediaGalleryEntry(sources: post.images, scope: reader.scope, titleKey: "media.destination.squareImages")
                    }
                    }
                }
                if let issue = model.state.moreIssue {
                    AccountCollectionIssueView(issue: issue, retry: { Task { await loadMore() } })
                } else if model.state.pagination.hasMore {
                    CYLoadMoreRow("accountCollection.loadMore", isLoading: model.state.isLoadingMore) { Task { await loadMore() } }
                        .accessibilityIdentifier("accountCollection.posts.loadMore")
                } else if !model.state.visibleRows(scope: key.scope).isEmpty {
                    Text("member.favorites.postsEnd", tableName: "MemberProfile").font(.footnote).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity).accessibilityIdentifier("accountCollection.posts.end")
                }
            }
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.vertical, CYDS.Space.x3)
        }
        .cySkeletonTiming(isLoading: isLoadingNow && reader.isAuthenticated && reader.isConfigured, visible: $skeletonShown)
        .refreshable { await refresh() }
        .modifier(AccountCollectionReadLifecycle(key: key, refresh: refresh, cancel: model.cancelPending))
    }
    private func refresh() async {
        guard reader.isAuthenticated, reader.isConfigured else { model.invalidate(); return }
        await model.refresh(reader: reader, pageSize: pageSize)
    }
    private func loadMore() async {
        guard reader.isAuthenticated, reader.isConfigured else { model.invalidate(); return }
        await model.loadMore(reader: reader, pageSize: pageSize)
    }
}

/// Painted lines from mylike.js `finishLoadError`: the inline title is the server sentence when one arrived.
private enum AccountCollectionFavoriteRefreshCopy {
    static func inline(_ issue: AccountCollectionIssue, posts: Bool, locale: Locale) -> Text {
        if case .server(let message) = issue {
            let trimmed = message.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { return Text(verbatim: trimmed) }
        }
        // HTTP abnormal status (mylike.js successStatusAbnormal) falls back to 服务暂不可用，请稍后重试.
        if case .failure = issue { return Text("playerJourney.parity.list.unavailable") }
        if posts {
            return Text(verbatim: PlayerCapabilityCopy.text("收藏帖文加载失败", "Couldn't load saved posts", locale))
        }
        return Text(verbatim: PlayerCapabilityCopy.text("喜欢列表加载失败", "Couldn't load the liked list", locale))
    }

    /// Empty bookmark load: the title stays 收藏加载失败 and this issue is the line under it.
    static func emptyPosts(_ error: Error, locale: Locale) -> AccountCollectionIssue {
        if error as? APIError == .unauthorized { return .login }
        if error as? APIError == .notConfigured { return .notConfigured }
        if let sentence = serverSentence(error) { return .server(sentence) }
        if isHTTPStatus(error) {
            return .server(PlayerCapabilityCopy.text("服务暂不可用，请稍后重试", "The service is temporarily unavailable. Try again later.", locale))
        }
        return .server(PlayerCapabilityCopy.text("收藏帖文加载失败", "Couldn't load saved posts", locale))
    }

    static func refreshPosts(_ error: Error, locale: Locale) -> String {
        if let sentence = serverSentence(error) { return sentence }
        if isHTTPStatus(error) {
            return PlayerCapabilityCopy.text("服务暂不可用，请稍后重试", "The service is temporarily unavailable. Try again later.", locale)
        }
        return PlayerCapabilityCopy.text("收藏帖文加载失败", "Couldn't load saved posts", locale)
    }

    private static func serverSentence(_ error: Error) -> String? {
        guard let failure = error as? SquareReadFailure, case .server(_, let message) = failure else { return nil }
        let trimmed = message?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? nil : trimmed
    }

    private static func isHTTPStatus(_ error: Error) -> Bool {
        guard let api = error as? APIError else { return false }
        if case .httpStatus = api { return true }
        return false
    }
}

/// v1 saved posts with the mylike.wxml sentences. Page size matches mylike.js `pageConfig.pageSize` (10).
@MainActor private struct AccountCollectionBookmarkPostsView: View {
    let service: SquareService
    let token: String
    let reader: any AccountCollectionReading
    var detailReader: (any SquareReading)?
    var detailActions: SocialActionCoordinator?
    @State private var removal: Task<Void, Never>?
    @State private var removalIssue: LocalizedStringKey?
    @Environment(\.locale) private var locale
    @State private var items: [SquarePost] = []
    @State private var cursor: SquareCursor?
    @State private var hasMore = false
    @State private var loading = false
    @State private var loaded = false
    @State private var issue: AccountCollectionIssue?
    @State private var refreshSentence: String?
    @State private var skeletonShown = false
    @State private var generation: UInt64 = 0
    private var loadKey: String { "\(token)|\(reader.scope.uuidString)|\(reader.isAuthenticated)|\(reader.isConfigured)" }
    private var showsSkeleton: Bool { reader.isAuthenticated && reader.isConfigured && !loaded && issue == nil }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: CYDS.Space.x3) {
            if !reader.isAuthenticated { AccountCollectionIssueView(issue: .login, favorites: true) }
            else if !reader.isConfigured { AccountCollectionIssueView(issue: .notConfigured) }
            else if showsSkeleton {
                if skeletonShown {
                    CYSkeleton(variant: .card, label: "accountCollection.loading")
                        .accessibilityIdentifier("accountCollection.favorites.loading").listRowBackground(Color.clear)
                }
            } else if let issue, items.isEmpty {
                AccountCollectionIssueView(issue: issue, retry: { Task { await load(reset: true) } }, favorites: true)
            } else {
                if let refreshSentence {
                    CYInlineError(verbatim: refreshSentence, retryTitle: "action.retry", onRetry: { Task { await load(reset: true) } })
                        .accessibilityIdentifier("accountCollection.posts.refreshFailed")
                }
                if items.isEmpty {
                    CYEmptyState(systemImage: "tray", "member.favorites.postsEmpty", tableName: "MemberProfile")
                    .accessibilityIdentifier("accountCollection.posts.empty").listRowBackground(Color.clear)
                }
                ForEach(items) { post in
                    CYGroupedCard {
                        if let detailReader {
                            NavigationLink {
                                SquareDetailView(id: post.id, contentGeneration: post.generation, reader: detailReader, actions: detailActions)
                            } label: { row(post) }
                            .buttonStyle(.plain)
                        } else {
                            row(post)
                        }
                    }
                    .accessibilityIdentifier("accountCollection.post.\(post.id)")
                    .overlay(alignment: .topTrailing) { postActions(post) }
                    .onAppear {
                        guard post.id == items.last?.id, hasMore, !loading, refreshSentence == nil else { return }
                        Task { await load(reset: false) }
                    }
                }
                if hasMore {
                    CYLoadMoreRow("accountCollection.loadMore", isLoading: loading) { Task { await load(reset: false) } }
                        .accessibilityIdentifier("accountCollection.posts.loadMore")
                } else if !items.isEmpty {
                    Text("member.favorites.postsEnd", tableName: "MemberProfile").font(.footnote).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity).accessibilityIdentifier("accountCollection.posts.end")
                }
            }
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.vertical, CYDS.Space.x3)
        }
        .cyDomainScreen(.player)
        .cySkeletonTiming(isLoading: showsSkeleton, visible: $skeletonShown)
        .refreshable { await load(reset: true) }
        .task(id: loadKey) { await load(reset: true) }
        .onDisappear { removal?.cancel() }
        .cyToast(message: $removalIssue, tone: .warning)
    }

    /// pp6 (mylike.wxml:25-27): the saved post is the standard post card (author, text, images), not a text excerpt.
    private func row(_ post: SquarePost) -> some View {
        SquarePostContent(post: post, compact: true, showImages: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .foregroundStyle(CYColor.textPrimary)
    }

    /// mylike.wxml:25-27 cy-post-card show-share + show-more: 分享 (public posts only) and ··· → 取消收藏.
    @ViewBuilder private func postActions(_ post: SquarePost) -> some View {
        let renderedScope = reader.scope
        HStack(spacing: 0) {
            if let url = PublicContentShareLink.squarePost(PublicContentShareLink.l5Post(from: post)) {
                ShareLink(item: url) { Image(systemName: "square.and.arrow.up").frame(width: 44, height: 44) }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("fixr8.favorites.post.share"))
                    .accessibilityValue(Text(verbatim: post.nickname ?? ""))
                    .accessibilityIdentifier("accountCollection.post.share.\(post.id)")
            }
            let target = SocialActionTarget.post(post.id)
            let command = SocialActionCommand.action(.bookmark, enabled: false)
            if post.generation == .communityV1, post.id > 0, let actions = detailActions,
               actions.availability(for: command, target: target) == .approved {
                let identity = actions.identity
                Menu {
                    Button("square.cloud.removeBookmark", role: .destructive) {
                        guard removal == nil, !loading, reader.scope == renderedScope,
                              reader.isAuthenticated, reader.isConfigured, actions.identity == identity else { return }
                        removal = Task {
                            defer { removal = nil }
                            guard !Task.isCancelled, actions.identity == identity, reader.scope == renderedScope else { return }
                            let outcome = await actions.sendImmediately(command, target: target, ownerID: UUID())
                            guard !Task.isCancelled, actions.identity == identity, reader.scope == renderedScope else { return }
                            removalIssue = outcome.messageKey.map { LocalizedStringKey($0) }
                            if outcome == .confirmed {
                                items.removeAll { $0.id == post.id && $0.generation == .communityV1 }
                            }
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis.circle").frame(width: 44, height: 44).contentShape(Rectangle())
                }
                .disabled(removal != nil || loading)
                .accessibilityLabel(Text("profile.favoriteRemoval.more"))
                .accessibilityIdentifier("profile.favoriteRemoval.more.\(post.id)")
            }
        }
        .foregroundStyle(CYColor.textPrimary)
    }

    private func load(reset: Bool) async {
        guard !Task.isCancelled, reset || !loading else { return }
        generation &+= 1
        let ticket = generation
        loading = true
        defer { if ticket == generation { loading = false } }
        guard reader.isAuthenticated, reader.isConfigured else {
            items = []; issue = nil; refreshSentence = nil; loaded = false; hasMore = false
            return
        }
        if let removal { await removal.value }
        guard ticket == generation, !Task.isCancelled else { return }
        let keeping = reset && loaded && issue == nil && !items.isEmpty
        do {
            let page = try await service.mine(.bookmarks, cursor: reset ? nil : cursor, pageSize: 10, token: token)
            guard ticket == generation, !Task.isCancelled else { return }
            if reset { items = page.items }
            else {
                let seen = Set(items.map(\.id))
                items.append(contentsOf: page.items.filter { !seen.contains($0.id) })
            }
            cursor = page.nextCursor
            hasMore = page.hasMore && page.nextCursor != nil
            issue = nil
            refreshSentence = nil
            loaded = true
        } catch {
            guard ticket == generation, !Task.isCancelled, !(error is CancellationError) else { return }
            if error as? APIError == .unauthorized {
                items = []; issue = .login; refreshSentence = nil; loaded = true; hasMore = false
                return
            }
            if keeping {
                refreshSentence = AccountCollectionFavoriteRefreshCopy.refreshPosts(error, locale: locale)
            } else if reset {
                items = []
                issue = AccountCollectionFavoriteRefreshCopy.emptyPosts(error, locale: locale)
                refreshSentence = nil
                loaded = true
                hasMore = false
            }
        }
    }
}

/// mylike.wxml 据点 tab. One full read. A failed refresh keeps the cards and says so.
@MainActor private struct AccountCollectionFavoriteNodesView: View {
    @Environment(\.playerGapService) private var service
    @Environment(\.locale) private var locale
    @State private var nodes: [CityFavoriteNode]?
    @State private var failed = false
    @State private var refreshFailed = false
    @State private var pendingRemoval: CityFavoriteNode?
    @State private var removing: Int?
    @State private var removalFailed: Int?
    @State private var removalMessage: String?
    @State private var nodeGeneration: UInt64 = 0

    var body: some View {
        // pp6 (mylike.wxml:41-70): the 据点 tab is the same card list as 主题 — cover, name, merchant line,
        // and the card's own 分享 + 取消收藏 buttons (no swipe-only actions).
        ScrollView {
            LazyVStack(spacing: CYDS.Space.x3) {
            if let nodes {
                if refreshFailed {
                    // Same sentence as the empty-load line: no server sentence, and this read is not successStatusAbnormal.
                    CYInlineError(text: Text("accountCollection.favorites.failed"), retryTitle: "action.retry", onRetry: { Task { await load() } })
                        .accessibilityIdentifier("playerGap.cityFavorites.failed")
                }
                if nodes.isEmpty {
                    CYEmptyState(systemImage: "mappin.slash", "playerGap.cityFavorites.empty")
                        .accessibilityIdentifier("playerGap.cityFavorites.empty").listRowBackground(Color.clear)
                }
                ForEach(nodes) { node in
                    CYGroupedCard {
                        NavigationLink {
                            MPReviewedPageScreen(page: "subpackageRoam/poi-detail/index", query: ["poiId": String(node.id), "name": node.name])
                        } label: { row(node) }
                            .buttonStyle(.plain)
                            .modifier(AccountCollectionNodeOpenHint(name: node.name))
                            .contextMenu {
                                R9PublicShareButton(url: PublicContentShareLink.poi(id: node.id),
                                                    copyText: PublicContentShareLink.poiCopyText(id: node.id),
                                                    identifier: "favorites.node.share")
                                Button("playerGap.cityFavorites.remove", systemImage: "heart.slash", role: .destructive) { pendingRemoval = node }
                                    .disabled(removing != nil)
                            }
                    }
                    .overlay(alignment: .topTrailing) { nodeActions(node) }
                }
                if !nodes.isEmpty {
                    Text("playerGap.cityFavorites.end").font(.footnote).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .accessibilityIdentifier("playerGap.cityFavorites.end")
                }
            } else if failed {
                AccountCollectionIssueView(issue: .server(nodeReadFailure), retry: { Task { await load() } }, favorites: true)
            } else {
                CYSkeleton(variant: .row, label: "accountCollection.loading")
                    .listRowBackground(Color.clear)
                    .accessibilityIdentifier("playerGap.cityFavorites.loading")
            }
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.vertical, CYDS.Space.x3)
        }
        .task { await load() }
        .refreshable { await load() }
        .cyDialogSheet(Text("member.unlike.confirmTitle", tableName: "MemberProfile"),
                       isPresented: Binding(get: { pendingRemoval != nil }, set: { if !$0 { pendingRemoval = nil } }),
                       titleVisibility: .visible, presenting: pendingRemoval) { node in
            Button(role: .destructive) { Task { await remove(node) } } label: {
                Text("member.unlike.confirm", tableName: "MemberProfile")
            }
            Button("action.cancel", role: .cancel) { pendingRemoval = nil }
        } message: { _ in
            Text(verbatim: PlayerCapabilityCopy.text("确定要取消收藏吗？", "Remove this from your favorites?", locale))
        }
    }

    /// `favoriteCityNodes()` drops the response, so there is no server sentence and no abnormal-status flag.
    /// mylike.js then uses the refused/failed fallback. 服务暂不可用，请稍后重试 is only `successStatusAbnormal`.
    private var nodeReadFailure: String {
        String(localized: LocalizedStringResource("accountCollection.favorites.failed", locale: locale))
    }

    /// mylike.wxml:56-67 favorite-card__actions: 分享据点 then 取消收藏 (heart), each a 44 pt target on the card.
    @ViewBuilder private func nodeActions(_ node: CityFavoriteNode) -> some View {
        HStack(spacing: 0) {
            if let url = PublicContentShareLink.poi(id: node.id) {
                ShareLink(item: url) { Image(systemName: "square.and.arrow.up").frame(width: 44, height: 44) }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("pp6.favorites.node.share"))
                    .accessibilityValue(Text(verbatim: node.name))
                    .accessibilityIdentifier("favorites.node.share.\(node.id)")
            } else if let text = PublicContentShareLink.poiCopyText(id: node.id) {
                ShareLink(item: text) { Image(systemName: "square.and.arrow.up").frame(width: 44, height: 44) }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("pp6.favorites.node.share"))
                    .accessibilityValue(Text(verbatim: node.name))
                    .accessibilityIdentifier("favorites.node.share.\(node.id)")
            }
            Button { pendingRemoval = node } label: {
                Image(systemName: "heart.fill").frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .disabled(removing != nil)
            .accessibilityLabel(Text("playerGap.cityFavorites.remove"))
            .accessibilityValue(Text(verbatim: node.name))
            .accessibilityIdentifier("playerGap.cityFavorites.remove.\(node.id)")
        }
        .foregroundStyle(CYColor.textPrimary)
    }

    private func row(_ node: CityFavoriteNode) -> some View {
        HStack(spacing: CYSpacing.md) {
            Group {
                if let cover = node.cover.flatMap(URL.init(string:)), cover.scheme == "https" {
                    CYAsyncImage(url: cover) { $0.resizable().scaledToFill() } placeholder: { CYColor.bgSurfaceSubtle }
                } else {
                    MPAsset.BannerCover.pagesMylikeImagesMer1.resizable().scaledToFill()
                }
            }
            .frame(width: 56, height: 56)
            .clipShape(RoundedRectangle(cornerRadius: CYRadius.sm, style: .continuous))
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                // mylike.wxml paints {{item.name}} with no placeholder. A missing name stays blank.
                if !node.name.isEmpty { Text(verbatim: node.name).cyText(.cardTitle).cyWrapText() }
                if let address = node.address, !address.isEmpty { Text(verbatim: address).cyText(.meta).foregroundStyle(CYColor.textSecondary) }
                if removing == node.id { ProgressView().controlSize(.small) }
                if removalFailed == node.id {
                    if let removalMessage, !removalMessage.isEmpty {
                        Text(verbatim: removalMessage).cyText(.meta).foregroundStyle(CYColor.dangerText)
                            .accessibilityIdentifier("playerGap.cityFavorites.serverMessage")
                    } else {
                        Text("member.unlike.failed", tableName: "MemberProfile").cyText(.meta).foregroundStyle(CYColor.dangerText)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // Room for the 分享 / 取消收藏 buttons overlaid at the card's top trailing corner.
        .padding(.trailing, 88)
        .contentShape(Rectangle())
        .accessibilityElement(children: node.name.isEmpty ? .ignore : .combine)
        .modifier(AccountCollectionNamelessNodeLabel(name: node.name, locale: locale))
        .accessibilityIdentifier("playerGap.cityFavorites.row.\(node.id)")
    }

    private func load() async {
        nodeGeneration &+= 1
        let ticket = nodeGeneration
        let hadRows = nodes?.isEmpty == false
        let read = await service?.favoriteCityNodes()
        guard ticket == nodeGeneration else { return }
        if let read {
            nodes = read
            failed = false
            refreshFailed = false
        } else if hadRows {
            refreshFailed = true
            failed = false
        } else {
            nodes = nil
            failed = true
            refreshFailed = false
        }
    }

    private func remove(_ node: CityFavoriteNode) async {
        pendingRemoval = nil
        guard removing == nil, let service else { return }
        removing = node.id; removalFailed = nil; removalMessage = nil
        let reply = await service.postCityNodeFavorite(poiID: node.id)
        removing = nil
        if case .ok(let data, _) = reply, let favorited = data["favorited"].bool {
            if favorited == false { nodes?.removeAll { $0.id == node.id } }
            else { await load() }
        } else if case .unknown = reply {
            removalFailed = node.id
            removalMessage = PlayerCapabilityCopy.text("取消结果未确认，正在确认", "The removal wasn't confirmed. Checking now.", locale)
            await load()
        } else {
            removalFailed = node.id
            removalMessage = reply.message
        }
    }
}

/// A nameless 据点 paints no title. The cover's spoken label is 打开收藏据点.
private struct AccountCollectionNamelessNodeLabel: ViewModifier {
    let name: String
    let locale: Locale
    func body(content: Content) -> some View {
        Group {
            if name.isEmpty {
                content.accessibilityLabel(Text(verbatim: PlayerCapabilityCopy.text("打开收藏据点", "Open saved place", locale)))
            } else {
                content
            }
        }
    }
}

/// Named rows keep the existing open hint. A blank name uses the spoken label alone.
private struct AccountCollectionNodeOpenHint: ViewModifier {
    let name: String
    func body(content: Content) -> some View {
        Group {
            if name.isEmpty { content }
            else { content.accessibilityHint(Text("fixr8.favorites.node.openHint")) }
        }
    }
}
