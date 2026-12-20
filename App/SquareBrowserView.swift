import SwiftUI

/// The session host should observe AppSession and apply .id(reader.scope) to this subtree.
@MainActor struct SquareBrowserView: View {
    let reader: any SquareReading
    var accountReader: (any SocialAccountReading)? = nil
    var actions: SocialActionCoordinator? = nil
    var workspace: SquareWorkspaceCoordinator? = nil
    var governance: SquareGovernanceCoordinator? = nil
    var governanceAccess: ((Int?) -> SquareGovernanceSessionAccess)? = nil
    var onSignIn: (() -> Void)? = nil
    /// Kept for the session host. The live 帖文 list does not paint 即将开始, so the view does not read these.
    var upcomingReader: (any OfficialEventReading)? = nil
    var upcomingDestination: ((Int) -> AnyView)? = nil
    /// Reporter progress survives unavailable or deleted feed targets; nil preserves fixture callers.
    var reportProgressDestination: (() -> AnyView)? = nil
    @State private var showsWorkspace = false
    @State private var showsComposer = false
    @State private var showsReportProgress = false
    @State private var showsTalentList = false
    @State private var repostPrefill = ""
    @State private var cloudEditor: SquareCloudEditorRoute?
    @State private var actionPost: SquarePost?
    @State private var cloudReport: SquareCloudReportRoute?
    @State private var profileMember: SquareCloudProfileRoute?
    var onClose: (() -> Void)? = nil
    /// mp-nav r3: false when the page is pushed onto a tab stack (a link landed on 首页), so it never nests a second stack.
    var embedsNavigationStack = true
    @Environment(\.squareReportContext) private var reportContext
    @Environment(\.squareDeletion) private var deletion
    @Environment(\.squareCompletedActivities) private var completedActivitiesProvider
    @Environment(\.rootSignIn) private var rootSignIn
    @State private var query = SquareQuery()
    @State private var keyword = ""
    @State private var cityCode = ""
    @State private var topicCode = ""
    @State private var communityID = ""
    @State private var pagination = SquareFeedPagination()
    @State private var loadedKey: Key?
    @State private var generation = 0
    /// Fetch lifecycle of the feed (docs/release/state-machines/views.md). Items live in `pagination`; a failed
    /// load-more keeps them, so the phase carries no value (`.loaded(())` = last fetch succeeded).
    @State private var phase: CYPhase<Void, Error> = .idle
    private var loading: Bool { phase.isLoading }
    private var issue: Error? { phase.failure }
    @State private var openedPost: Int?
    @State private var refreshing = false
    @State private var pageFailed = false
    @State private var referenceTopicID: FeedTopicRoute?
    @State private var playTopicID: FeedTopicRoute?
    @State private var openedClubID: FeedTopicRoute?
    @Environment(\.squareRelatedTopic) private var relatedTopicContext
    @Environment(\.squarePlayDestination) private var playDestination
    @Environment(\.squareClubDestination) private var clubDestination
    /// Source `canUseCommunity(false)`: owner-bound flags; anything but a literal true keeps the community closed.
    @State private var communityGate: SquareCommunityFeatures?
    @State private var gateScope: UUID?
    private var gateReader: (any SquareCommunityFeatureReading)? { reader as? any SquareCommunityFeatureReading }
    private var gatePending: Bool { gateReader != nil && gateScope != reader.scope }
    /// QA-213: a guest cannot read api/config/features, so an unknown gate is not "closed" for a guest; the feed then
    /// answers with its own sign-in state (登录后查看帖文) instead of claiming 社区暂未开放 while reads are on.
    private var communityClosed: Bool {
        gateReader != nil && gateScope == reader.scope && communityGate?.read != true && (communityGate != nil || reader.isSignedIn)
    }
    private struct Key: Hashable { let scope: UUID; let configured: Bool; let query: SquareQuery }
    private var key: Key { Key(scope: reader.scope, configured: reader.isConfigured, query: query) }
    var body: some View {
        SquareBrowserStack(embedded: embedsNavigationStack) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: CYDS.Space.x3) {
                    // 我的草稿 and 举报进度 are demoted into the toolbar menu; governance keeps its own entry.
                    if let context = governanceContext(postID: nil) {
                        SquareGovernanceEntryView(context: context)
                            .padding(.horizontal, CYDS.Space.pageX)
                    }
                    if reader.showsOfflineExampleNote {
                        Text("square.offlineExample")
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.text2)
                            .padding(.horizontal, CYDS.Space.pageX)
                    }
                    HStack(alignment: .center, spacing: CYDS.Space.x2) {
                        ScrollView(.horizontal, showsIndicators: false) {
                            CYTextTabBar(
                                SquareFeedMode.visible.map { CYTabBarItem($0, $0.labelKey) },
                                selection: $query.mode
                            )
                            .padding(.leading, CYDS.Space.pageX)
                            .padding(.trailing, CYDS.Space.x2)
                        }
                        .accessibilityElement(children: .contain)
                        .accessibilityLabel(Text("square.feed"))
                        .accessibilityIdentifier("square.feed")

                        Button {
                            CYHaptics.selection.play()
                            showsTalentList = true
                        } label: {
                            HStack(spacing: CYDS.Space.x1) {
                                Image(systemName: "trophy.fill")
                                Text("square.talent.title")
                            }
                            .cyText(.label)
                            .foregroundStyle(CYDS.Tone.text)
                            .padding(.horizontal, CYDS.Space.x3)
                            .frame(minHeight: CYDS.Size.chip)
                            .cyGlass(in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .padding(.trailing, CYDS.Space.pageX)
                        .accessibilityIdentifier("square.talent.entry")
                    }
                    filters
                    if let deletion, deletion.phase != .idle {
                        SquareDeletionStatusView(coordinator: deletion) {
                            Task { await verifyFeedDeletion() }
                        }
                        .padding(.horizontal, CYDS.Space.pageX)
                    }
                    if !reader.isConfigured {
                        squareState(APIError.notConfigured, retry: nil)
                            .padding(.horizontal, CYDS.Space.pageX)
                    } else if gatePending {
                        pageSkeleton
                            .padding(.horizontal, CYDS.Space.pageX)
                    } else if communityClosed {
                        ContentUnavailableView {
                            Label { Text("square.xcx.closedTitle").accessibilityIdentifier("square.communityClosed") } icon: { Image(systemName: "lock") }
                        } description: {
                            Text("square.xcx.closedDetail")
                        } actions: { CYStateActions {
                            Button("square.retry") { gateScope = nil; Task { await loadGate(); await load(reset: true) } }
                                .buttonStyle(.cy(.secondary, fullWidth: false))
                                .accessibilityIdentifier("square.retry")
                        } }
                        .padding(.horizontal, CYDS.Space.pageX)
                    } else if query.mode.requiresAccount && !reader.isSignedIn {
                        squareState(SquareReadFailure.signInRequired, retry: nil)
                            .padding(.horizontal, CYDS.Space.pageX)
                    } else if loadedKey != key {
                        pageSkeleton
                            .padding(.horizontal, CYDS.Space.pageX)
                    } else {
                        if let issue {
                            squareState(issue, retry: { Task { await load(reset: !pagination.hasLoadedPage) } }, feedLoad: true)
                                .padding(.horizontal, CYDS.Space.pageX)
                        }
                        if refreshing {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("square.xcx.play.inProgress").cyText(.caption).foregroundStyle(CYDS.Tone.text2)
                                Text("club.community.updating").cyText(.label).foregroundStyle(CYDS.Tone.text)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityElement(children: .combine)
                            .accessibilityIdentifier("square.refreshing")
                            .padding(.horizontal, CYDS.Space.pageX)
                        }
                        if pagination.items.isEmpty && issue == nil && (!loading || refreshing) {
                            if query.keyword != nil {
                                feedEmpty("square.empty", systemImage: "magnifyingglass", messageIdentifier: "square.empty")
                                    .padding(.horizontal, CYDS.Space.pageX)
                            } else {
                                // Live 帖文 tab: cy-empty title 还没有帖文, no subtitle.
                                feedEmpty("club.tab.feed.empty", systemImage: "square.and.pencil", messageIdentifier: "square.empty")
                                    .padding(.horizontal, CYDS.Space.pageX)
                            }
                        }
                        if !pagination.items.isEmpty {
                            LazyVStack(alignment: .leading, spacing: 0) {
                                SquareThreadsHairline()
                                ForEach(pagination.items) { post in
                                    feedRow(post)
                                }
                            }
                        }
                        if pagination.continuationInvalid {
                            Text("square.invalidCursor")
                                .cyText(.meta)
                                .foregroundStyle(CYDS.Tone.text2)
                                .padding(.horizontal, CYDS.Space.pageX)
                                .accessibilityIdentifier("square.invalidCursor")
                        }
                        if pagination.hasMore && issue == nil && !loading && !refreshing {
                            // The live list loads the next page on reach-bottom and paints no load-more sentence.
                            // A failed page keeps the rows and waits until this edge leaves and comes back.
                            Color.clear
                                .frame(height: 1)
                                .onAppear { guard !pageFailed else { return }; Task { await load(reset: false) } }
                                .onDisappear { if !loading { pageFailed = false } }
                                .accessibilityHidden(true)
                        }
                    }
                }
                .padding(.top, CYDS.Space.x2)
                .padding(.bottom, CYDS.Space.x8)
            }
            .scrollIndicators(.hidden)
            .socialLiquidCanvas()
            .appNavigationTitle("club.tab.title")
            .navigationBarTitleDisplayMode(.inline)
            .cyTransparentEdgeNav()
            .navigationDestination(item: $openedPost) { id in postDetail(id) }
            .navigationDestination(item: $referenceTopicID) { route in
                if let context = relatedTopicContext, context.squareScope == reader.scope {
                    TopicDetailView(id: route.id, reader: context.reader)
                } else { SocialIssueView(error: SocialActionBlock.changed) }
            }
            .navigationDestination(item: $playTopicID) { route in
                if let playDestination, let context = relatedTopicContext, context.squareScope == reader.scope {
                    playDestination(route.id)
                } else if let context = relatedTopicContext, context.squareScope == reader.scope {
                    TopicDetailView(id: route.id, reader: context.reader)
                } else { SocialIssueView(error: SocialActionBlock.changed) }
            }
            .navigationDestination(item: $openedClubID) { route in
                if let clubDestination { clubDestination(route.id) }
                else { SocialIssueView(error: SocialActionBlock.changed) }
            }
            .navigationDestination(item: $profileMember) { member in
                if let accountReader { SocialPublicProfileView(memberID: member.id, reader: accountReader, squareReader: reader, actions: actions).cyPushedChrome(domain: .player) }
            }
            .toolbar { if let onClose { ToolbarItem(placement: .cancellationAction) { Button("action.close", action: onClose) } } }
            .toolbar {
                if workspace != nil || reportProgressDestination != nil {
                    ToolbarItem(placement: .topBarTrailing) {
                        Menu {
                            if let workspace {
                                Button("squareWorkspace.title", systemImage: "doc.text") { showsWorkspace = true }
                                    .accessibilityIdentifier("square.workspace.entry")
                                    .disabled(workspace.busy)
                            }
                            if reportProgressDestination != nil {
                                Button { showsReportProgress = true } label: { Label { memberReportProgressText("report.history.title") } icon: { Image(systemName: "flag") } }
                                    .accessibilityIdentifier("squareReport.progress.entry")
                            }
                        } label: { Label("roam.toolbar.more", systemImage: "ellipsis.circle") }
                            .accessibilityIdentifier("square.more")
                    }
                }
                if let actions {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("social.editor.createPost", systemImage: "square.and.pencil") { compose(signedIn: actions.identity.accountID != nil) }
                            .disabled(actions.identity.accountID == nil && !rootSignIn.isAvailable).accessibilityIdentifier("social.compose")
                    }
                }
            }
            .cySheet(isPresented: $showsComposer) { Group {
                if let actions {
                    // `completed` uses `@Environment(\.squareCompletedActivities)` (`SquareCompletedActivityProviding`).
                    // `joinedHosted` stays `.permission` when online because neither `SquareReading` nor the environment exposes a joined/hosted activity loader yet.
                    SquareCloudComposerView(
                        coordinator: actions,
                        offline: reader.isOfflineExample,
                        prefill: repostPrefill,
                        joinedHosted: { reader.isOfflineExample ? .offline : .permission },
                        completed: { await loadCompletedActivities() },
                        onClose: { showsComposer = false; repostPrefill = "" }
                    )
                        .id(actions.identity)
                }
            }.cySheet(detents: [.large]) }
            .cySheet(item: $cloudEditor) { item in Group {
                if let actions { NavigationStack { SocialActionEditorView(purpose: item.purpose, target: item.target, coordinator: actions, initialText: item.text, contentGeneration: item.generation) }.id(actions.identity) }
            }.cySheet(detents: [.large]) }
            .background {
                if let post = actionPost {
                    SquareCloudPostActions(owner: post.memberID == actions?.identity.accountID, bookmarkable: post.generation == .communityV1 && actions != nil, bookmarked: false, summary: post.contents ?? "", onEdit: editAction(post), onBookmark: bookmarkAction(post), onDelete: deleteAction(post), onReport: reportAction(post), onClose: { actionPost = nil }, asDialog: true)
                        .id(post.id)
                }
            }
            // burn6 (std-refs §10.1): 举报 steps confirm → reasons, so it is a pushed page, not a sheet.
            .navigationDestination(isPresented: cloudReportShown) {
                if let item = cloudReport { SquareReportView(target: item.target, context: reportContext) }
            }
            .cySheet(isPresented: $showsWorkspace) { Group {
                if let workspace { NavigationStack { SquareWorkspaceView(coordinator: workspace) }.id(workspace.session) }
            }.cySheet(detents: [.large]) }
            .navigationDestination(isPresented: $showsReportProgress) { reportProgressDestination?() }
            .navigationDestination(isPresented: $showsTalentList) {
                CYTalentListView(accountReader: accountReader, squareReader: reader, actions: actions)
            }
            .environment(\.squareCloudFeed, cloudFeed)
            .searchable(text: $keyword, placement: .navigationBarDrawer(displayMode: .automatic), prompt: "square.search")
            .onSubmit(of: .search) { query.keyword = keyword.isEmpty ? nil : keyword }
            .onChange(of: keyword) { _, value in if value.isEmpty { query.keyword = nil } }
            .onChange(of: reader.scope) { _, _ in openedPost = nil; referenceTopicID = nil; playTopicID = nil; openedClubID = nil; pageFailed = false; refreshing = false; generation += 1; pagination = SquareFeedPagination(); loadedKey = nil; deletion?.retire(); dismissCloudSheets() }
            .onChange(of: deletion?.phase) { _, phase in
                if case .done(.post)? = phase {
                    CYHaptics.success.play()
                    Task { await load(reset: true) }
                }
            }
            .task(id: key) { await loadGate(); await load(reset: true) }
            // fix-1128b-social #2: a server-confirmed publish (workspace read-back) shows in the feed straight away.
            .onChange(of: workspace?.lastPost) { _, published in if published != nil { Task { await load(reset: true) } } }
            .refreshable { await load(reset: true) }
            .onDisappear { generation += 1; settleLoading() }
            .accessibilityIdentifier("square.browser")
        }
        .cyDomainScreen(.player)
    }
    /// mp-states r3: MP 发帖 runs `ensureLoginFor('post')` first; a guest gets the root sign-in sheet, not a disabled button.
    private func compose(signedIn: Bool) {
        if !signedIn {
            rootSignIn()
            return
        }
        if workspace != nil { showsWorkspace = true } else { showsComposer = true }
    }

    private func postDetail(_ id: Int) -> some View {
        SquareDetailView(id: id, contentGeneration: .communityV1, reader: reader, accountReader: accountReader, actions: actions, governanceContext: governanceContext(postID: id), workspace: workspace)
    }
    private func governanceContext(postID: Int?) -> SquareGovernanceContext? {
        guard let governance, let governanceAccess else { return nil }
        return .init(coordinator: governance, access: governanceAccess(postID), communityPostRead: reader.isConfigured,
            openPost: { id in guard reader.isConfigured, id > 0 else { return }; openedPost = id },
            openDrafts: { if workspace != nil { showsWorkspace = true } }, signIn: { onSignIn?() })
    }
    @ViewBuilder private func squareState(_ error: Error, retry: (() -> Void)?, feedLoad: Bool = false) -> some View {
        let offline = (error as? APIError) == .notConfigured
            || (error as? URLError)?.code == .notConnectedToInternet
            || (error as? SquareReadFailure) == .unavailable
        let message: String? = {
            guard let failure = error as? SquareReadFailure, case let .server(_, text) = failure else { return nil }
            let trimmed = text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return trimmed.isEmpty ? nil : trimmed
        }()
        let feedLogin = feedLoad && (error as? SquareReadFailure) == .signInRequired
        let generic = feedLoad && isGenericFeedFailure(error)
        ContentUnavailableView {
            Label {
                Text(feedLogin ? "club.community.signInToView" : (generic ? "club.community.feedFailed" : squareIssueKey(error)))
                    .accessibilityIdentifier("square.error")
            } icon: { Image(systemName: offline ? "wifi.slash" : "exclamationmark.triangle") }
        } description: {
            if feedLogin { EmptyView() }
            else if generic { if let message { Text(verbatim: message) } else { Text("square.feed.failedRetry") } }
            else if let message { Text(verbatim: message) }
        } actions: { CYStateActions {
            if feedLogin, rootSignIn.isAvailable {
                Button("auth.signIn") { rootSignIn { Task { await load(reset: true) } } }
                    .buttonStyle(.cy(.secondary, fullWidth: false))
                    .accessibilityIdentifier("square.retry")
            } else if let retry, !feedLogin {
                Button("square.retry", action: retry).buttonStyle(.cy(.secondary, fullWidth: false)).accessibilityIdentifier("square.retry")
            }
        } }
    }

    /// A failed feed read paints 动态加载失败. Sign-in, closed, unavailable and unauthorized keep their own sentences.
    private func isGenericFeedFailure(_ error: Error) -> Bool {
        if error as? APIError == .notConfigured || error as? APIError == .unauthorized { return false }
        switch error as? SquareReadFailure {
        case .signInRequired, .cityRequired, .topicRequired, .communityRequired, .unavailable: return false
        case .server, nil: return true
        }
    }

    private func feedEmpty(_ title: LocalizedStringKey, detail: LocalizedStringKey? = nil, systemImage: String, messageIdentifier: String) -> some View {
        ContentUnavailableView {
            Label { Text(title).accessibilityIdentifier(messageIdentifier) } icon: { Image(systemName: systemImage) }
        } description: {
            if let detail { Text(detail) }
        }
    }

    // First page load draws the feed-card skeleton. Its VoiceOver label is 正在加载内容; the shapes are not a sentence.
    private var pageSkeleton: some View {
        CYSkeleton(variant: .feedCard, label: "passLibrary.loading").accessibilityIdentifier("square.loading")
    }

    private func squareIssueKey(_ error: Error) -> LocalizedStringKey {
        if error as? APIError == .notConfigured { return "square.notConfigured" }
        if error as? APIError == .unauthorized { return "square.unauthorized" }
        switch error as? SquareReadFailure {
        case .signInRequired: return "square.signInRequired"
        case .cityRequired: return "square.cityRequired"
        case .topicRequired: return "square.topicRequired"
        case .communityRequired: return "square.communityRequired"
        case .unavailable: return "square.unavailable"
        default: return "square.failed"
        }
    }

    @ViewBuilder private var filters: some View {
        if query.mode == .nearby {
            HStack(spacing: CYDS.Space.x2) {
                TextField("square.cityCode", text: $cityCode)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .padding(.horizontal, CYDS.Space.x3)
                    .frame(minHeight: CYDS.Size.touch)
                    .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                    .accessibilityIdentifier("square.cityCode")
                Button("square.applyFilter") { query.cityCode = cityCode }
                    .buttonStyle(.cy(.secondary, fullWidth: false))
                    .accessibilityIdentifier("square.applyFilter")
            }
            .padding(.horizontal, CYDS.Space.pageX)
        } else if query.mode == .topic {
            HStack(spacing: CYDS.Space.x2) {
                TextField("square.topicCode", text: $topicCode)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .padding(.horizontal, CYDS.Space.x3)
                    .frame(minHeight: CYDS.Size.touch)
                    .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                Button("square.applyFilter") { query.topicCode = topicCode }
                    .buttonStyle(.cy(.secondary, fullWidth: false))
            }
            .padding(.horizontal, CYDS.Space.pageX)
        } else if query.mode == .community {
            HStack(spacing: CYDS.Space.x2) {
                TextField("square.communityID", text: $communityID)
                    .keyboardType(.numberPad)
                    .padding(.horizontal, CYDS.Space.x3)
                    .frame(minHeight: CYDS.Size.touch)
                    .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                Button("square.applyFilter") { query.communityID = Int(communityID.trimmingCharacters(in: .whitespacesAndNewlines)) }
                    .buttonStyle(.cy(.secondary, fullWidth: false))
            }
            .padding(.horizontal, CYDS.Space.pageX)
        }
    }
    private func loadGate() async {
        guard let gateReader, reader.isConfigured, gateScope != reader.scope else { return }
        let scope = reader.scope
        let value = try? await gateReader.communityFeatures()
        guard !Task.isCancelled, scope == reader.scope else { return }
        communityGate = value; gateScope = scope
    }
    /// Guard: only an in-flight fetch falls back to idle; a failure stays visible.
    private func settleLoading() { if phase.isLoading { phase = .idle } }
    private func load(reset: Bool) async {
        guard reset || !loading else { return }
        // A closed or unresolved community gate never requests the feed (source aborts reads when closed).
        guard !gatePending, !communityClosed else { pagination = SquareFeedPagination(); loadedKey = nil; settleLoading(); return }
        generation += 1
        let operation = generation, captured = key
        let hadSnapshot = pagination.hasLoadedPage && loadedKey == captured
        if reset && !hadSnapshot { pagination = SquareFeedPagination(); loadedKey = nil }
        phase = .idle
        guard reader.isConfigured, !query.mode.requiresAccount || reader.isSignedIn else { return }
        refreshing = reset && hadSnapshot
        if !reset { pageFailed = false }
        phase = .loading
        defer { if operation == generation { settleLoading(); refreshing = false } }
        let cursor = reset ? nil : pagination.nextCursor
        do {
            let page = try await reader.squareFeed(query: captured.query, cursor: cursor)
            try Task.checkCancellation()
            guard operation == generation, captured == key else { return }
            if reset { pagination = SquareFeedPagination() }
            try pagination.accept(page, requestedCursor: reset ? nil : cursor)
            phase = .loaded(()); loadedKey = captured; pageFailed = false
        } catch is CancellationError { }
        catch {
            guard operation == generation, captured == key else { return }
            if hadSnapshot {
                // Refresh failure and a failed next page keep the rows and paint no error sentence.
                if !reset { pageFailed = true }
                phase = .loaded(()); loadedKey = captured
            } else {
                phase = .failed(error, retry: nil); loadedKey = captured
            }
        }
    }
    private func openClub(_ post: SquarePost) {
        guard let id = post.clubID, id > 0 else { return }
        openedClubID = FeedTopicRoute(id: id)
    }
    private func openReference(_ post: SquarePost) {
        if let id = post.sportTopicID, id > 0 { referenceTopicID = FeedTopicRoute(id: id) }
        else { openedPost = post.id }
    }
    private func openPlay(_ post: SquarePost) {
        guard let id = post.sportTopicID, id > 0 else { openedPost = post.id; return }
        if playDestination != nil { playTopicID = FeedTopicRoute(id: id) }
        else { referenceTopicID = FeedTopicRoute(id: id) }
    }
    @ViewBuilder private func feedRow(_ post: SquarePost) -> some View {
        UGCBlockedFilterContainer(memberID: post.memberID, authorName: post.nickname) {
            VStack(alignment: .leading, spacing: 0) {
                SquareThreadsFeedRow(
                    post: post,
                    mediaScope: reader.scope,
                    onLike: feedLikeAction(post),
                    onComment: { openedPost = post.id },
                    onRepost: post.showsListRepost ? feedRepostAction(post) : nil,
                    onOpenReference: { openReference(post) },
                    onTryPlay: { openPlay(post) },
                    showsFollowPlus: showsFollowPlus(post),
                    onFollow: followAction(post),
                    onAuthor: accountReader == nil || post.memberID <= 0 ? nil : { profileMember = .init(id: post.memberID) },
                    onOpenClub: post.clubName == nil ? nil : { openClub(post) }
                ) {
                    postDetail(post.id)
                } safetyContextMenu: {
                    AnyView(
                        Group {
                            if actions?.identity.accountID != post.memberID, post.memberID > 0 {
                                UGCReviewSafetyFooter(
                                    target: post.generation == .communityV1
                                        ? .community(targetType: .content, targetID: post.id)
                                        : .creativeSquarePost(id: post.id),
                                    subjectTitle: post.contents,
                                    authorMemberID: post.memberID,
                                    authorName: post.nickname
                                )
                            }
                        }
                    )
                }
                SquareThreadsHairline()
            }
        }
    }

    private func showsFollowPlus(_ post: SquarePost) -> Bool {
        guard post.isFollowTheUser == 0, post.memberID > 0 else { return false }
        if let viewer = actions?.identity.accountID { return viewer != post.memberID }
        return rootSignIn.isAvailable
    }
    private func followAction(_ post: SquarePost) -> (() -> Void)? {
        guard showsFollowPlus(post) else { return nil }
        if actions != nil { return { openCloudEditor(.toggleFollow, .member(post.memberID), "", .legacySquare) } }
        return rootSignIn.isAvailable ? { rootSignIn() } : nil
    }
    private var cloudFeed: SquareCloudFeedContext {
        SquareCloudFeedContext(
            viewerID: actions?.identity.accountID,
            offline: reader.isOfflineExample,
            onDoubleTapLike: actions == nil ? nil : { post in self.openCloudEditor(.like, .post(post.id), "", post.generation == .legacySquare ? .legacySquare : .communityV1) },
            onFollow: actions == nil ? nil : { post in guard post.memberID > 0 else { return }; self.openCloudEditor(.toggleFollow, .member(post.memberID), "", .legacySquare) },
            onRepost: actions == nil ? nil : { self.repost($0) },
            onReport: actions == nil ? nil : { self.report($0) },
            onProfile: accountReader == nil ? nil : { post in guard post.memberID > 0 else { return }; self.dismissCloudSheets(); self.profileMember = .init(id: post.memberID) },
            onCopyLink: { SquarePublicLinkCopy.copyIfPublic($0) },
            onActions: actions == nil ? nil : { self.presentActions($0) })
    }
    /// The pushed 举报 page is up while a report route is set.
    private var cloudReportShown: Binding<Bool> {
        Binding(get: { cloudReport != nil }, set: { if !$0 { cloudReport = nil } })
    }

    private func dismissCloudSheets() {
        showsComposer = false
        showsWorkspace = false
        cloudEditor = nil
        actionPost = nil
        cloudReport = nil
        repostPrefill = ""
    }
    private func openCloudEditor(_ purpose: SocialEditorPurpose, _ target: SocialActionTarget, _ text: String, _ generation: SquareContentGeneration) {
        guard actions != nil else { return }
        showsComposer = false
        showsWorkspace = false
        actionPost = nil
        cloudReport = nil
        cloudEditor = .init(purpose: purpose, target: target, text: text, generation: generation)
    }
    private func presentActions(_ post: SquarePost) {
        showsComposer = false
        showsWorkspace = false
        cloudEditor = nil
        cloudReport = nil
        actionPost = post
    }
    private func presentReport(_ target: SquareReportTarget) {
        showsComposer = false
        showsWorkspace = false
        cloudEditor = nil
        actionPost = nil
        cloudReport = .init(target: target)
    }
    private func feedLikeAction(_ post: SquarePost) -> (() -> Void)? {
        if actions != nil {
            return { openCloudEditor(.like, .post(post.id), "", post.generation == .legacySquare ? .legacySquare : .communityV1) }
        }
        return rootSignIn.isAvailable ? { rootSignIn() } : nil
    }
    private func feedRepostAction(_ post: SquarePost) -> (() -> Void)? {
        let card = SquareShareCard.build(id: post.id, audience: post.audience, lifecycle: post.lifecycle, contents: post.contents, images: post.images)
        guard card.includesPost else { return nil }
        if actions != nil { return { repost(post) } }
        return rootSignIn.isAvailable ? { rootSignIn() } : nil
    }
    private func repost(_ post: SquarePost) {
        let card = SquareShareCard.build(id: post.id, audience: post.audience, lifecycle: post.lifecycle, contents: post.contents, images: post.images)
        guard card.includesPost, actions != nil else { return }
        cloudEditor = nil
        actionPost = nil
        cloudReport = nil
        showsWorkspace = false
        repostPrefill = card.title
        showsComposer = true
    }
    private func report(_ post: SquarePost) {
        if post.generation == .legacySquare { openCloudEditor(.report, .post(post.id), "", .legacySquare); return }
        if let target = try? SquareReportTarget(post: post) { presentReport(target) }
    }
    private func editAction(_ post: SquarePost) -> (() -> Void)? {
        guard let actions, post.memberID == actions.identity.accountID, workspace != nil || post.generation != .communityV1 else { return nil }
        return {
            actionPost = nil
            if workspace != nil { showsComposer = false; cloudEditor = nil; cloudReport = nil; showsWorkspace = true }
            else { openCloudEditor(.editPost, .post(post.id), post.contents ?? "", post.generation == .legacySquare ? .legacySquare : .communityV1) }
        }
    }
    private func bookmarkAction(_ post: SquarePost) -> (() -> Void)? {
        guard actions != nil, post.generation == .communityV1 else { return nil }
        return { actionPost = nil; openCloudEditor(.bookmark, .post(post.id), "", .communityV1) }
    }
    private func deleteAction(_ post: SquarePost) -> (() -> Void)? {
        guard let actions, post.memberID == actions.identity.accountID,
              let deletion, let target = SquareDeletionTarget(post: post),
              deletion.isAllowed(target) else { return nil }
        return {
            actionPost = nil
            deletion.prepare(target)
            Task { await deletion.confirm() }
        }
    }
    private func verifyFeedDeletion() async {
        guard let deletion, case .unknown(.post(let postID, _)) = deletion.phase else { return }
        await load(reset: true)
        guard loadedKey == key, issue == nil else { return }
        let stillPresent = pagination.items.contains { $0.id == postID && $0.lifecycle != "DELETED" }
        deletion.resolveUnknown(stillPresent: stillPresent)
    }
    private func loadCompletedActivities() async -> SquareCloudRead<SquareCompletedActivity> {
        if reader.isOfflineExample { return .offline }
        guard let provider = completedActivitiesProvider else { return .permission }
        do {
            let rows = try await provider.completedActivities()
            guard !rows.isEmpty else { return .empty }
            return .rows(rows.map {
                SquareCompletedActivity(
                    activityID: String($0.id),
                    name: $0.name,
                    cover: $0.cover,
                    doneCount: $0.doneCount,
                    total: $0.total,
                    topicID: $0.topicID.map(String.init)
                )
            })
        } catch let error as APIError where error == .unauthorized {
            return .permission
        } catch {
            return .failed
        }
    }
    private func reportAction(_ post: SquarePost) -> (() -> Void)? {
        guard actions != nil else { return nil }
        if post.generation == .legacySquare { return { actionPost = nil; openCloudEditor(.report, .post(post.id), "", .legacySquare) } }
        guard (try? SquareReportTarget(post: post)) != nil else { return nil }
        return { actionPost = nil; report(post) }
    }
}

private struct SquareCloudEditorRoute: Identifiable {
    let id = UUID()
    let purpose: SocialEditorPurpose
    let target: SocialActionTarget
    let text: String
    let generation: SquareContentGeneration
}

private struct SquareCloudReportRoute: Identifiable {
    let id = UUID()
    let target: SquareReportTarget
}

private struct SquareCloudProfileRoute: Identifiable, Hashable {
    let id: Int
}

private struct FeedTopicRoute: Identifiable, Hashable {
    let id: Int
}

/// Design fixtures (`d2-square`) render as a screenshot of the real page: the 示例内容 note is hidden there while
/// `isOfflineExample` still keeps every write offline.
@MainActor protocol SquareOfflineNoteHiding { var hidesOfflineExampleNote: Bool { get } }
extension SquareReading {
    var showsOfflineExampleNote: Bool {
        isOfflineExample && (self as? any SquareOfflineNoteHiding)?.hidesOfflineExampleNote != true
    }
}

/// Own stack when presented as a sheet; none when pushed onto a tab's stack (no nested NavigationStack).
private struct SquareBrowserStack<Content: View>: View {
    let embedded: Bool
    @ViewBuilder var content: Content
    var body: some View {
        if embedded { NavigationStack { content } } else { content }
    }
}

// MARK: - 达人 / 创作者榜单页 (MP pages/talent/list/index)

private enum CYTalentCategory: String, CaseIterable, Identifiable {
    case all, orienteering, freeExplore, mystery, roam
    var id: String { rawValue }
    var title: LocalizedStringKey {
        switch self {
        case .all: return "square.talent.category.all"
        case .orienteering: return "square.talent.category.orienteering"
        case .freeExplore: return "square.talent.category.freeExplore"
        case .mystery: return "square.talent.category.mystery"
        case .roam: return "square.talent.category.roam"
        }
    }
    var systemImage: String {
        switch self {
        case .all: return CYChipIcons.all
        case .orienteering: return "flag.fill"
        case .freeExplore: return "figure.walk"
        case .mystery: return "sparkles"
        case .roam: return "map.fill"
        }
    }
}

private struct CYTalentCreator: Identifiable, Hashable {
    let id: Int
    let rank: Int
    let name: String
    let levelLabel: String
    let city: String
    let clubName: String
    let categories: [CYTalentCategory]
    let specialtyTags: [String]
    let bio: String
    let routeCount: Int
    let playCount: Int
    let featuredRoute: String
    let coverAsset: CoverKind

    enum CoverKind: Hashable {
        case feNight, feCoffee, branchStory, flavorStamp, routeCity, anomaly
        var image: Image {
            switch self {
            case .feNight: return MPAsset.BannerCover.feNight
            case .feCoffee: return MPAsset.BannerCover.feCoffee
            case .branchStory: return MPAsset.BannerCover.branchStory
            case .flavorStamp: return MPAsset.BannerCover.flavorStamp
            case .routeCity: return MPAsset.BannerCover.routeCityCover
            case .anomaly: return MPAsset.BannerCover.anomalyCoordinate
            }
        }
    }

    /// The curated creator list (MP talent/list sample), in the reader's language.
    static func curated(locale: Locale) -> [CYTalentCreator] {
        func text(_ key: String) -> String { appLocalized(String.LocalizationValue(stringLiteral: key), locale: locale) }
        return [
            CYTalentCreator(
                id: 1001, rank: 1, name: text("square.talent.linshen.name"), levelLabel: text("square.talent.level.l5"),
                city: text("square.talent.city.shanghai"), clubName: text("square.talent.linshen.club"),
                categories: [.orienteering, .mystery],
                specialtyTags: [text("square.talent.tag.nightOrienteering"), text("square.talent.tag.mystery"), text("square.talent.tag.oldBuildings")],
                bio: text("square.talent.linshen.bio"),
                routeCount: 18, playCount: 14620, featuredRoute: text("square.talent.linshen.route"), coverAsset: .feNight
            ),
            CYTalentCreator(
                id: 1002, rank: 2, name: text("square.talent.ajyu.name"), levelLabel: text("square.talent.level.l4"),
                city: text("square.talent.city.chengdu"), clubName: text("square.talent.ajyu.club"),
                categories: [.freeExplore, .roam],
                specialtyTags: [text("square.talent.tag.freeExplore"), text("square.talent.tag.indieCoffee"), text("square.talent.tag.roamStamps")],
                bio: text("square.talent.ajyu.bio"),
                routeCount: 14, playCount: 11280, featuredRoute: text("square.talent.ajyu.route"), coverAsset: .feCoffee
            ),
            CYTalentCreator(
                id: 1003, rank: 3, name: text("square.talent.chenyu.name"), levelLabel: text("square.talent.level.l4"),
                city: text("square.talent.city.beijing"), clubName: text("square.talent.chenyu.club"),
                categories: [.mystery, .orienteering],
                specialtyTags: [text("square.talent.tag.mystery"), text("square.talent.tag.history"), text("square.talent.tag.duo")],
                bio: text("square.talent.chenyu.bio"),
                routeCount: 12, playCount: 9840, featuredRoute: text("square.talent.chenyu.route"), coverAsset: .branchStory
            ),
            CYTalentCreator(
                id: 1004, rank: 4, name: text("square.talent.suhe.name"), levelLabel: text("square.talent.level.l3"),
                city: text("square.talent.city.hangzhou"), clubName: text("square.talent.suhe.club"),
                categories: [.roam, .freeExplore],
                specialtyTags: [text("square.talent.tag.roamStamps"), text("square.talent.tag.bikeStroll"), text("square.talent.tag.bookshops")],
                bio: text("square.talent.suhe.bio"),
                routeCount: 11, playCount: 7530, featuredRoute: text("square.talent.suhe.route"), coverAsset: .flavorStamp
            ),
            CYTalentCreator(
                id: 1005, rank: 5, name: text("square.talent.luming.name"), levelLabel: text("square.talent.level.l3"),
                city: text("square.talent.city.shenzhen"), clubName: text("square.talent.luming.club"),
                categories: [.orienteering, .mystery],
                specialtyTags: [text("square.talent.tag.orienteering"), text("square.talent.tag.techLandmarks"), text("square.talent.tag.teamRace")],
                bio: text("square.talent.luming.bio"),
                routeCount: 9, playCount: 6490, featuredRoute: text("square.talent.luming.route"), coverAsset: .anomaly
            ),
            CYTalentCreator(
                id: 1006, rank: 6, name: text("square.talent.bailu.name"), levelLabel: text("square.talent.level.l3"),
                city: text("square.talent.city.guangzhou"), clubName: text("square.talent.bailu.club"),
                categories: [.freeExplore, .roam],
                specialtyTags: [text("square.talent.tag.freeExplore"), text("square.talent.tag.arcades"), text("square.talent.tag.food")],
                bio: text("square.talent.bailu.bio"),
                routeCount: 8, playCount: 5180, featuredRoute: text("square.talent.bailu.route"), coverAsset: .routeCity
            )
        ]
    }
}

@MainActor struct CYTalentListView: View {
    var accountReader: (any SocialAccountReading)? = nil
    var squareReader: (any SquareReading)? = nil
    var actions: SocialActionCoordinator? = nil

    @State private var selectedCategory: CYTalentCategory = .all
    @State private var followedIDs: Set<Int> = []
    @State private var profileRouteID: Int?
    @State private var sheetCreator: CYTalentCreator?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale

    private var filteredCreators: [CYTalentCreator] {
        let curated = CYTalentCreator.curated(locale: locale)
        guard selectedCategory != .all else { return curated }
        return curated.filter { $0.categories.contains(selectedCategory) }
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: CYDS.Space.x4) {
                heroHeader
                categoryRail
                creatorList
            }
            .padding(.top, CYDS.Space.x2)
            .padding(.bottom, CYDS.Space.x8)
        }
        .scrollIndicators(.hidden)
        .socialLiquidCanvas()
        .navigationTitle(Text("square.talent.title"))
        .navigationBarTitleDisplayMode(.inline)
        .cyTransparentEdgeNav()
        .cyDomainScreen(.player)
        .cyHaptic(.selection, trigger: selectedCategory)
        .navigationDestination(item: $profileRouteID) { memberID in
            if let accountReader, let squareReader {
                SocialPublicProfileView(memberID: memberID, reader: accountReader, squareReader: squareReader, actions: actions)
                    .cyPushedChrome(domain: .player)
            }
        }
        .cySheet(item: $sheetCreator) { creator in
            CYTalentCreatorSheet(
                creator: creator,
                isFollowed: followedIDs.contains(creator.id),
                onToggleFollow: { toggleFollow(creator.id) }
            )
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
        .accessibilityIdentifier("talent.list.view")
    }

    private var heroHeader: some View {
        CYPhotoCard(aspectRatio: 16.0 / 9.0) {
            MPAsset.BannerCover.feNight
                .resizable()
                .scaledToFill()
        } caption: {
            Text("square.talent.hero.title")
                .cyText(.pageTitle)
            Text("square.talent.hero.body")
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.onMedia.opacity(0.85))
                .lineLimit(3)
        }
        .padding(.horizontal, CYDS.Space.pageX)
    }

    private var categoryRail: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: CYDS.Space.x2) {
                ForEach(CYTalentCategory.allCases) { category in
                    CYFilterChip(
                        category.title,
                        systemImage: category.systemImage,
                        isSelected: selectedCategory == category
                    ) {
                        CYMotion.animate(.snappy, reduceMotion: reduceMotion) {
                            selectedCategory = category
                        }
                    }
                }
            }
            .padding(.horizontal, CYDS.Space.pageX)
        }
        .accessibilityIdentifier("talent.list.filter")
    }

    private var creatorList: some View {
        LazyVStack(alignment: .leading, spacing: CYDS.Space.x3) {
            ForEach(filteredCreators) { creator in
                CYTalentCreatorCard(
                    creator: creator,
                    isFollowed: followedIDs.contains(creator.id),
                    onToggleFollow: { toggleFollow(creator.id) },
                    onOpenProfile: { openProfile(creator) }
                )
            }
        }
        .padding(.horizontal, CYDS.Space.pageX)
    }

    private func toggleFollow(_ id: Int) {
        let wasFollowed = followedIDs.contains(id)
        CYMotion.animate(.snappy, reduceMotion: reduceMotion) {
            if wasFollowed {
                followedIDs.remove(id)
            } else {
                followedIDs.insert(id)
            }
        }
        if wasFollowed {
            CYHaptics.selection.play()
        } else {
            CYHaptics.success.play()
        }
    }

    private func openProfile(_ creator: CYTalentCreator) {
        CYHaptics.selection.play()
        if accountReader != nil, squareReader != nil {
            profileRouteID = creator.id
        } else {
            sheetCreator = creator
        }
    }
}

private struct CYTalentCreatorCard: View {
    let creator: CYTalentCreator
    let isFollowed: Bool
    let onToggleFollow: () -> Void
    let onOpenProfile: () -> Void

    private var rankIcon: String? {
        switch creator.rank {
        case 1: return "crown.fill"
        case 2, 3: return "star.fill"
        default: return nil
        }
    }

    private var tagsLine: String {
        ([creator.city] + creator.specialtyTags).joined(separator: " · ")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            topRow
            Text(verbatim: creator.bio)
                .cyText(.bodyCompact)
                .foregroundStyle(CYDS.Tone.text2)
                .lineLimit(2)
            metricsAndActionsRow
        }
        .padding(CYDS.Space.x4)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                .strokeBorder(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline)
        )
        .accessibilityIdentifier("talent.row.\(creator.id)")
    }

    private var topRow: some View {
        HStack(alignment: .center, spacing: CYDS.Space.x3) {
            rankBadge
            creator.coverAsset.image
                .resizable()
                .scaledToFill()
                .frame(width: 48, height: 48)
                .clipShape(Circle())
                .overlay(Circle().strokeBorder(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline))
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                HStack(spacing: CYDS.Space.x2) {
                    Text(verbatim: creator.name)
                        .cyText(.cardTitle)
                        .foregroundStyle(CYDS.Tone.text)
                        .lineLimit(1)
                    Text(verbatim: creator.levelLabel)
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text2)
                        .lineLimit(1)
                }
                Text(verbatim: tagsLine)
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text3)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
    }

    private var rankBadge: some View {
        VStack(spacing: 2) {
            if let rankIcon {
                Image(systemName: rankIcon)
                    .cyText(.caption)
                    .foregroundStyle(creator.rank == 1 ? CYDS.Tone.accent : CYDS.Tone.text2)
            }
            Text(verbatim: "\(creator.rank)")
                .cyText(.numericTitle)
                .foregroundStyle(creator.rank <= 3 ? CYDS.Tone.text : CYDS.Tone.text2)
        }
        .frame(width: 28)
    }

    private var metricsAndActionsRow: some View {
        HStack(alignment: .center, spacing: CYDS.Space.x4) {
            HStack(spacing: CYDS.Space.x4) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: "\(creator.routeCount)")
                        .cyText(.numericBody)
                        .foregroundStyle(CYDS.Tone.text)
                    Text("square.talent.metric.routes")
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text3)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: "\(creator.playCount)")
                        .cyText(.numericBody)
                        .foregroundStyle(CYDS.Tone.text)
                    Text("square.talent.metric.plays")
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text3)
                }
            }
            Spacer(minLength: CYDS.Space.x2)
            Button(action: onOpenProfile) {
                Text("square.talent.viewProfile")
                    .cyText(.label)
                    .foregroundStyle(CYDS.Tone.link)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("talent.profile.\(creator.id)")

            Button(action: onToggleFollow) {
                HStack(spacing: CYDS.Space.x1) {
                    Image(systemName: isFollowed ? "checkmark" : "plus")
                    Text(isFollowed ? "square.talent.following" : "square.talent.follow")
                }
                .cyText(.label)
                .foregroundStyle(isFollowed ? CYDS.Tone.success : CYDS.Tone.text)
                .padding(.horizontal, CYDS.Space.x3)
                .frame(minHeight: CYDS.Size.chip)
                .cyGlass(in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("talent.follow.\(creator.id)")
        }
    }
}

private struct CYTalentCreatorSheet: View {
    let creator: CYTalentCreator
    let isFollowed: Bool
    let onToggleFollow: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                HStack(spacing: CYDS.Space.x3) {
                    creator.coverAsset.image
                        .resizable()
                        .scaledToFill()
                        .frame(width: 56, height: 56)
                        .clipShape(Circle())
                    VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                        Text(verbatim: creator.name)
                            .cyText(.sheetTitle)
                            .foregroundStyle(CYDS.Tone.text)
                        Text(verbatim: "\(creator.city) · \(creator.clubName) · \(creator.levelLabel)")
                            .cyText(.meta)
                            .foregroundStyle(CYDS.Tone.text2)
                    }
                }
                Text(verbatim: creator.bio)
                    .cyText(.body)
                    .foregroundStyle(CYDS.Tone.text2)
                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    Text("square.talent.featuredRoute")
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text3)
                    HStack {
                        Image(systemName: "map.fill")
                            .foregroundStyle(CYDS.Tone.text2)
                        Text(verbatim: creator.featuredRoute)
                            .cyText(.cardTitle)
                            .foregroundStyle(CYDS.Tone.text)
                        Spacer()
                        Text("square.talent.playedCount \(creator.playCount)")
                            .cyText(.meta)
                            .foregroundStyle(CYDS.Tone.text2)
                    }
                    .padding(CYDS.Space.x4)
                    .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
                }
                Button(action: onToggleFollow) {
                    Text(isFollowed ? "square.talent.host.following" : "square.talent.host.follow")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.cy(isFollowed ? .secondary : .primary))
            }
            .padding(CYDS.Space.pageX)
            .padding(.top, CYDS.Space.x4)
        }
        .socialLiquidCanvas()
        .cyDomainScreen(.player)
    }
}
