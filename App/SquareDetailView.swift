import SwiftUI

@MainActor struct SquareDetailView: View {
    let id: Int
    var contentGeneration: SquareContentGeneration = .legacySquare
    let reader: any SquareReading
    var accountReader: (any SocialAccountReading)? = nil
    var actions: SocialActionCoordinator? = nil
    var governanceContext: SquareGovernanceContext? = nil
    var workspace: SquareWorkspaceCoordinator? = nil
    @Environment(\.squareReportContext) private var reportContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.rootSignIn) private var rootSignIn
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    /// MP square/detail/index.wxml:101-117,180-203 renders the action row and 留下你的评论 for everyone; a signed-out
    /// tap goes to sign-in (write-before-login). Nil when no sign-in route exists here.
    private var signedOutSignIn: (() -> Void)? {
        guard actions?.identity.accountID == nil else { return nil }
        return rootSignIn.signedOutAction(fallback: rootTabSwitch)
    }
    @Environment(\.squareRelatedTopic) private var relatedTopicContext
    @Environment(\.squarePlayDestination) private var playDestination
    @Environment(\.squareDeletion) private var deletion
    @Environment(\.squareShareLink) private var shareLink
    @Environment(\.squareAuthorFollowState) private var followState
    @Environment(\.squareViewerAvatar) private var viewerAvatar
    @Environment(\.analyticsEventClient) private var analytics
    @Environment(\.ugcSafetyContext) private var ugcSafety
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    private struct ShareRoute: Identifiable { let id = UUID(); let payload: CYSquareSharePayload; let url: URL }
    @State private var showsAuthorProfile = false
    @State private var relatedTopic: SquareRelatedTopicSelection?
    @State private var playTopic: SquareRelatedTopicSelection?
    @State private var reportTarget: ReportRoute?
    private struct ReportRoute: Identifiable { let id = UUID(); let target: SquareReportTarget }
    @State private var showsWorkspaceEdit = false
    @State private var blockTarget: BlockTarget?
    /// App Store 1.2: a block that didn't reach the server says so instead of silently doing nothing.
    @State private var blockFailure: UGCBlockFailure?
    private struct BlockTarget: Identifiable { let id = UUID(); let memberID: Int; let authorName: String? }
    private struct EditorRoute: Identifiable { let id = UUID(); let purpose: SocialEditorPurpose; let target: SocialActionTarget; let text: String; var enabled = true }
    @State private var editor: EditorRoute?
    @State private var followWriteMember: Int?
    @State private var cloudProfile: SquareDetailProfileRoute?
    @State private var post: SquarePost?
    @State private var detailIssue: Error?
    @State private var commentIssue: Error?
    @State private var comments = SquareCommentPagination()
    /// MP wave2 0701a18d: a page-1 comment re-read that fails while comments are shown keeps them, says so inline.
    @State private var commentRefreshIssue: Error?
    @State private var detailLoading = false
    @State private var commentsLoading = false
    @State private var generation = 0
    @State private var loadedKey: Key?
    /// MP post-actions 删除 for a legacy square post (index.js:775-805 `/api/creativesquare/delete`, danger confirm first).
    @State private var legacyDeleteConfirm = false
    @State private var legacyDeleting = false
    @State private var legacyDeleted = false
    @State private var legacyDeleteFailed = false
    /// MP A-04 `deleteComment` on a legacy comment: danger confirm (club.comment.delete), then `/api/comment/delete`.
    @State private var legacyCommentTarget: SquareComment?
    @State private var legacyCommentDeleting = false
    @State private var legacyCommentDeleteFailed = false
    /// fix-1128b-social #1 (MP square/detail index.js:493-540): v1 like / bookmark / comment-like toggle at once and the
    /// shown state is the server's re-read, not a local guess.
    @State private var instantBusy = false
    @State private var instantMessage: String?
    @State private var instantOwner = UUID()
    @QuestifyReduceMotion private var reduceMotion
    private struct Key: Hashable { let id: Int; let generation: SquareContentGeneration; let scope: UUID; let configured: Bool }
    private var key: Key { Key(id: id, generation: contentGeneration, scope: reader.scope, configured: reader.isConfigured) }
    @ScaledMetric(relativeTo: .headline) private var verifiedSize: CGFloat = 13
    /// vf 12-11 (MP square/detail wxss): action icons 40 rpx, comment icons 32 rpx, head avatar 80 rpx, comment avatar 64 rpx.
    @ScaledMetric(relativeTo: .body) private var actionIconSize: CGFloat = SquarePostsMP.rpx(40)
    @ScaledMetric(relativeTo: .footnote) private var commentLikeIconSize: CGFloat = SquarePostsMP.rpx(32)
    @ScaledMetric(relativeTo: .body) private var headAvatarSize: CGFloat = SquarePostsMP.rpx(80)
    @ScaledMetric(relativeTo: .body) private var commentAvatarSize: CGFloat = SquarePostsMP.rpx(64)
    private static let disclosures: Set<String> = ["SPONSORED", "GIFTED", "MERCHANT_OWNER", "MERCHANT_EMPLOYEE"]
    /// The title of the block result: not confirmed, the server's sentence (Chinese page), or our own line.
    private var blockFailureTitle: String {
        guard let failure = blockFailure else { return "" }
        if let title = failure.unconfirmedTitle(locale: locale) { return title }
        if let sentence = failure.line(locale: locale) { return sentence }
        let key: String = failure.messageKey
        return String(localized: LocalizedStringResource(String.LocalizationValue(key), table: "UGCSafety", locale: locale))
    }
    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                if let governanceContext {
                    SquareGovernanceEntryView(context: governanceContext)
                        .padding(.horizontal, CYDS.Space.pageX)
                        .padding(.vertical, CYDS.Space.x2)
                }
                if let deletion {
                    SquareDeletionStatusView(coordinator: deletion) { Task { await verifyDeletion() } }
                        .padding(.horizontal, CYDS.Space.pageX)
                        .padding(.vertical, CYDS.Space.x2)
                }
                if reader.showsOfflineExampleNote {
                    Text("square.offlineExample")
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text2)
                        .padding(.horizontal, CYDS.Space.pageX)
                        .padding(.vertical, CYDS.Space.x2)
                }
                if !reader.isConfigured {
                    SquareIssueView(error: APIError.notConfigured)
                        .padding(.horizontal, CYDS.Space.pageX)
                        .padding(.vertical, CYDS.Space.x4)
                } else if loadedKey != key {
                    CYSkeleton(variant: .detail, label: "mpr3.square.detail.loading")
                        .padding(.horizontal, CYDS.Space.pageX)
                        .padding(.vertical, CYDS.Space.x4)
                        .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                } else {
                    if detailLoading {
                        ProgressView { Text("mpr3.square.detail.loading").cyShimmer(active: true) }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, CYDS.Space.x4)
                            .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                    }
                    if legacyDeleted {
                        Label("square.xcx.delete.postDone", systemImage: "checkmark.circle")
                            .cyText(.meta)
                            .foregroundStyle(CYDS.Tone.text2)
                            .padding(.horizontal, CYDS.Space.pageX)
                            .padding(.vertical, CYDS.Space.x3)
                            .accessibilityIdentifier("square.delete.postDone")
                    }
                    if let detailIssue {
                        if post == nil {
                            SquareDetailIssueView(error: detailIssue, retry: { Task { await reload() } }, back: { dismiss() })
                                .padding(.horizontal, CYDS.Space.pageX)
                                .padding(.vertical, CYDS.Space.x4)
                        } else {
                            SquareIssueView(error: detailIssue) { Task { await reload() } }
                                .padding(.horizontal, CYDS.Space.pageX)
                                .padding(.vertical, CYDS.Space.x3)
                        }
                    }
                    if let post {
                        UGCBlockedFilterContainer(memberID: post.memberID, authorName: post.nickname) {
                            VStack(alignment: .leading, spacing: 0) {
                                threadsPostSection(post)
                                SquareThreadsHairline()
                            }
                        } blockedPlaceholder: {
                            UGCBlockedNoticeBanner(
                                messageKey: "ugc.safety.blockedBanner.hidden",
                                memberID: post.memberID,
                                authorName: post.nickname
                            )
                            .padding(.horizontal, CYDS.Space.pageX)
                            .padding(.vertical, CYDS.Space.x4)
                        }
                    }
                    if let post, !(ugcSafety?.isBlocked(memberID: post.memberID, authorName: post.nickname) ?? false) {
                        threadsCommentsSection(post)
                    }
                }
            }
            .padding(.bottom, CYDS.Space.x8)
        }
        .scrollIndicators(.hidden)
        .socialLiquidCanvas()
        .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: detailLoading)
        .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: commentsLoading)
        .cyPushedChrome(domain: .player)
        .appNavigationTitle("square.detail").navigationBarTitleDisplayMode(.inline)
        .cyHideTabBar()
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if post != nil, loadedKey == key, let signIn = signedOutSignIn {
                commentBar(avatar: nil) {
                    Button(action: signIn) { commentBarField }
                        .buttonStyle(.cyPressable)
                        .accessibilityIdentifier("square.commentBar.signIn")
                }
            }
            if let post, let actions, actions.identity.accountID != nil, loadedKey == key {
                commentBar(avatar: commentBarAvatar(actions)) {
                    Button {
                        CYHaptics.selection.play()
                        editor = .init(purpose: .comment, target: .post(post.id), text: "")
                    } label: { commentBarField }
                    .buttonStyle(.cyPressable)
                    .disabled(!post.viewerCanComment)
                    .accessibilityIdentifier("square.commentBar")
                }
            }
        }
        .navigationDestination(item: $cloudProfile) { member in
            if let accountReader {
                SocialPublicProfileView(memberID: member.id, reader: accountReader, squareReader: reader, actions: actions)
                    .cyPushedChrome(domain: .player)
            }
        }
        .navigationDestination(item: $relatedTopic) { selected in
            if let context = relatedTopicContext {
                SquareRelatedTopicDestination(selection: selected, squareReader: reader, topicReader: context.reader)
            } else { SocialIssueView(error: SocialActionBlock.changed) }
        }
        .modifier(SquarePlayPushModifier(selection: $playTopic, squareReader: reader))
        .onChange(of: key) { _, _ in relatedTopic = nil }
        .onChange(of: key) { _, _ in playTopic = nil }
        .onChange(of: relatedTopicContext?.reader.scope) { _, _ in relatedTopic = nil }
        .cySheet(item: $editor, onDismiss: { applyFollowReceipt(); refreshAfterEditor() }) { item in Group {
            if let actions { NavigationStack { SocialActionEditorView(purpose: item.purpose, target: item.target, coordinator: actions, initialText: item.text, contentGeneration: contentGeneration, initialEnabled: item.enabled) }.id(actions.identity) }
        }.cySheet(detents: [.large]) }
        .navigationDestination(isPresented: $showsAuthorProfile) {
            if let accountReader, let post, post.memberID > 0 {
                SocialPublicProfileView(memberID: post.memberID, reader: accountReader, squareReader: reader, actions: actions)
                    .cyPushedChrome(domain: .player)
            }
        }
        .onChange(of: key) { _, _ in showsAuthorProfile = false; blockTarget = nil; blockFailure = nil }
        .cyDialogSheet(
            Text(verbatim: String(localized: LocalizedStringResource("ugc.safety.block.confirmTitle", table: "UGCSafety", locale: locale))),
            isPresented: Binding(get: { blockTarget != nil }, set: { if !$0 { blockTarget = nil } }),
            presenting: blockTarget
        ) { target in
            Button(role: .destructive) {
                let targetToBlock = target
                blockTarget = nil
                Task {
                    // A refusal keeps its sentence (Chinese page only); no answer is "not confirmed", never failed.
                    blockFailure = await UGCBlockFailure.send(unblock: false, safety: ugcSafety, memberID: targetToBlock.memberID,
                                                              authorName: targetToBlock.authorName, clubID: nil)
                }
            } label: {
                Text(verbatim: String(localized: LocalizedStringResource("ugc.safety.block.confirmButton", table: "UGCSafety", locale: locale)))
            }
            Button(role: .cancel) { blockTarget = nil } label: {
                Text(verbatim: String(localized: LocalizedStringResource("ugc.safety.block.cancel", table: "UGCSafety", locale: locale)))
            }
        } message: { _ in
            Text(verbatim: String(localized: LocalizedStringResource("ugc.safety.block.confirmMessage", table: "UGCSafety", locale: locale)))
        }
        .cyDialogSheet(
            Text(verbatim: blockFailureTitle),
            isPresented: Binding(get: { blockFailure != nil }, set: { if !$0 { blockFailure = nil } }),
            presenting: blockFailure
        ) { _ in
            // No actions: the system adds its standard OK button.
        } message: { shown in
            Text(verbatim: shown.unconfirmed ? (shown.line(locale: locale) ?? "") : "")
        }
        .cySheet(item: $reportTarget) { item in
            NavigationStack { SquareReportView(target: item.target, context: reportContext) }
                .cySheet(detents: [.large])
        }
        .cySheet(isPresented: $showsWorkspaceEdit) { Group {
            if let workspace { NavigationStack { SquareWorkspaceView(coordinator: workspace, initialPostID: id, initialLane: contentGeneration == .communityV1 ? .communityV1 : .legacy) }.id(workspace.session) }
        }.cySheet(detents: [.large]) }
        .cySheet(item: deletionBinding) { item in Group {
            if let deletion {
                SquareDeletionConfirmView(target: item.target, excerpt: SquareDeletionConfirmView.excerpt(post?.contents), coordinator: deletion)
            }
        }.cySheet() }
        .onChange(of: deletion?.phase) { _, phase in
            // A confirmed comment deletion refreshes the thread; a deleted post leaves no stale body on screen.
            if case .done(let target)? = phase { if case .post = target { post = nil; comments = SquareCommentPagination() } else { Task { await reload() } } }
        }
        .onChange(of: key) { _, _ in deletion?.retire(); legacyDeleteConfirm = false; legacyCommentTarget = nil; legacyCommentDeleteFailed = false }
        .cyDialogSheet(Text("square.xcx.delete.commentTitle"), isPresented: Binding(get: { legacyCommentTarget != nil }, set: { if !$0 { legacyCommentTarget = nil } }), titleVisibility: .visible, presenting: legacyCommentTarget) { comment in
            Button("square.xcx.delete.commentConfirm", role: .destructive) {
                let commentID = comment.id
                legacyCommentTarget = nil
                Task { await deleteLegacyComment(commentID) }
            }
        } message: { _ in
            Text("square.xcx.delete.commentIrreversible")
        }
        .cyDialogSheet(Text(legacyPostDeleteTitle), isPresented: $legacyDeleteConfirm, titleVisibility: .visible) {
            Button("square.xcx.delete.postConfirm", role: .destructive) {
                if let postID = post?.id { Task { await deleteLegacyPost(postID) } }
            }
        } message: {
            Text(legacyPostDeleteMessage)
        }
        .task(id: key) { await reload() }
        .refreshable { await reload() }
        .onDisappear { generation += 1; detailLoading = false; commentsLoading = false }
        .environment(\.squareCloudFeed, detailCloudFeed)
        .accessibilityIdentifier("square.detail")
    }
    private var detailCloudFeed: SquareCloudFeedContext {
        SquareCloudFeedContext(
            viewerID: actions?.identity.accountID,
            offline: reader.isOfflineExample,
            onDoubleTapLike: actions == nil ? nil : { post in self.doubleTapLike(post) },
            onFollow: actions == nil ? nil : { post in guard post.memberID > 0 else { return }; self.openReviewed(.init(purpose: .toggleFollow, target: .member(post.memberID), text: "")) },
            onRepost: actions == nil ? nil : { post in
                let card = SquareShareCard.build(id: post.id, audience: post.audience, lifecycle: post.lifecycle, contents: post.contents, images: post.images)
                guard card.includesPost else { return }
                self.openReviewed(.init(purpose: .createPost, target: .newPost, text: card.title))
            },
            onReport: actions == nil ? nil : { self.reportCloud($0) },
            onProfile: accountReader == nil ? nil : { post in guard post.memberID > 0 else { return }; self.cloudProfile = .init(id: post.memberID) },
            onCopyLink: { SquarePublicLinkCopy.copyIfPublic($0) })
    }
    private func openReviewed(_ route: EditorRoute) {
        reportTarget = nil
        showsWorkspaceEdit = false
        followWriteMember = route.purpose == .toggleFollow ? route.target.memberID : nil
        editor = route
    }
    private func reportCloud(_ post: SquarePost) {
        if post.generation == .legacySquare || contentGeneration == .legacySquare {
            openReviewed(.init(purpose: .report, target: .post(post.id), text: ""))
        } else if let target = try? SquareReportTarget(post: post) {
            editor = nil
            showsWorkspaceEdit = false
            reportTarget = .init(target: target)
        }
    }
    // MARK: - Threads iOS Dark Post & Comments Layout

    /// vf 12-11 (MP square/detail wxml:30-118, wxss `.wp` / `.post-head` / `.post-body`): a head row 12 pt from the
    /// edges (40 pt avatar · name over time · 关注 outline pill · ⋯), then one content column indented to the avatar's
    /// right edge (128 rpx) with a 20 rpx gap between text, cards, media and the action row.
    private func threadsPostSection(_ post: SquarePost) -> some View {
        let cardFacts = SquarePostCardFacts(post)
        return VStack(alignment: .leading, spacing: SquarePostsMP.rpx(20)) {
            detailHeaderLine(post)
                .padding(.horizontal, CYDS.Space.x3)

            VStack(alignment: .leading, spacing: SquarePostsMP.rpx(20)) {
                VStack(alignment: .leading, spacing: SquarePostsMP.rpx(20)) {
                    if let onFollow = inlineFollow(post), dynamicTypeSize.isAccessibilitySize {
                        followPill(onFollow)
                    }
                    if let contents = post.contents, !contents.isEmpty {
                        Text(verbatim: contents)
                            .cyText(.body)
                            .foregroundStyle(CYDS.Tone.text)
                            .fixedSize(horizontal: false, vertical: true)
                            .textSelection(.enabled)
                    }
                    SquareCloudStravaSection(post: post)
                    if Self.disclosures.contains(post.disclosureType) {
                        Label(LocalizedStringKey("squareWorkspace.policy." + post.disclosureType), systemImage: "info.circle")
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.text3)
                    }
                    ForEach(Array(post.safetyLabels.enumerated()), id: \.offset) { _, label in
                        Label { SquareSafetyLabel(value: label) } icon: { Image(systemName: "exclamationmark.triangle") }
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.warning)
                    }
                }
                .accessibilityIdentifier("square.detailPost")

                if cardFacts.isCompletionShare {
                    SquareDetailCompletionCard(post: post, cover: cardFacts.playCover, showsTitleRow: !post.strava.showsActivity, scope: reader.scope)
                    SquareRelatedTopicLink(post: post, source: .init(id: id, generation: contentGeneration), squareReader: reader) { relatedTopic = $0 }
                } else if post.isTopicTemplate || post.referenceTitle != nil {
                    SquareDetailPlayCard(
                        post: post,
                        source: .init(id: id, generation: contentGeneration),
                        reader: reader,
                        signedIn: actions?.identity.accountID != nil,
                        signIn: signedOutSignIn,
                        onSelectTopic: { openPlay($0) },
                        onOpenTopic: { relatedTopic = $0 }
                    )
                } else {
                    SquareRelatedTopicLink(post: post, source: .init(id: id, generation: contentGeneration), squareReader: reader) { relatedTopic = $0 }
                }

                // MP `.media-pic`: 100vw − 128 rpx − 24 rpx wide, 300 rpx tall, `--cy-radius-lg`, 16 rpx apart.
                if !cardFacts.isCompletionShare && !post.images.isEmpty {
                    SquareThreadsMediaStrip(sources: post.images, scope: reader.scope, titleKey: "media.destination.squareImages",
                                            trailingBleed: CYDS.Space.x3, mpDetailTiles: true)
                }
                if let routeImage = post.routeImage {
                    SquareThreadsMediaStrip(sources: [routeImage], scope: reader.scope, titleKey: "media.destination.squareImages",
                                            trailingBleed: CYDS.Space.x3, mpDetailTiles: true)
                }
                if !post.videos.isEmpty { SquarePostVideoList(videos: post.videos) }
                if !cardFacts.isCompletionShare || post.strava.showsActivity {
                    SquareDetailMedalPill(gold: post.medalGold, silver: post.medalSilver, bronze: post.medalBronze)
                }
                if let topicID = post.topicID, topicID > 0 { CYSquareRouteMapCard(topicID: topicID) }

                Group {
                    if let actions, actions.identity.accountID != nil {
                        postActions(post, actions: actions)
                    } else if let signIn = signedOutSignIn {
                        signedOutPostActions(post, signIn: signIn)
                    } else {
                        readOnlyDetailCounts(post)
                    }
                }
                .padding(.top, CYDS.Space.x1)

                if let instantMessage {
                    Label(LocalizedStringKey(instantMessage), systemImage: "exclamationmark.circle")
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.warning)
                        .accessibilityIdentifier("square.detail.instantMessage")
                }
                if legacyDeleteFailed {
                    Label("square.xcx.delete.failed", systemImage: "exclamationmark.triangle")
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.danger)
                        .accessibilityIdentifier("square.delete.postFailed")
                }
            }
            .padding(.leading, SquarePostsMP.rpx(128))
            .padding(.trailing, CYDS.Space.x3)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.top, SquarePostsMP.rpx(12))
    }

    /// MP `.post-head .gz`: 116 × 56 rpx outline pill, 2 rpx `--cy-color-border-strong`, 24 rpx medium; the hit
    /// area stays 44 pt (the MP lifts it to 88 rpx with a transparent ::after).
    private func followPill(_ onFollow: @escaping () -> Void) -> some View {
        Button(action: onFollow) {
            Text("fixr3.square.follow")
                .cyText(.label)
                .foregroundStyle(CYDS.Tone.text)
                .padding(.horizontal, CYDS.Space.x2)
                .frame(minWidth: SquarePostsMP.rpx(116), minHeight: SquarePostsMP.rpx(56))
                .overlay(Capsule().strokeBorder(CYDS.Tone.text.opacity(0.16), lineWidth: SquarePostsMP.rpx(2)))
                .frame(minHeight: CYDS.Size.touch)
                .contentShape(Rectangle())
        }
        .buttonStyle(.cyPressable)
        .accessibilityIdentifier("square.detail.follow")
    }

    /// MP `.david_npl`: a full-width bar on the page colour with a 1 rpx top border, 24 rpx sides, 16 rpx top,
    /// 20 rpx bottom; a 64 rpx avatar and the pill field 20 rpx apart.
    private func commentBar<Field: View>(avatar: String?, @ViewBuilder field: () -> Field) -> some View {
        HStack(spacing: SquarePostsMP.rpx(20)) {
            SquareAuthorAvatar(source: avatar, size: commentAvatarSize)
                .accessibilityHidden(true)
            field()
        }
        .padding(.horizontal, CYDS.Space.x3)
        .padding(.top, CYDS.Space.x2)
        .padding(.bottom, SquarePostsMP.rpx(20))
        .background(CYDS.Tone.bg)
        .overlay(alignment: .top) { SquareThreadsHairline() }
    }

    /// MP `.david_npl_right`: `--cy-color-input-idle-bg` pill, 16 / 28 rpx padding, 28 rpx placeholder 「留下你的评论」.
    private var commentBarField: some View {
        HStack(spacing: 0) {
            Text("square.xcx.commentPlaceholder")
                .cyText(.bodyCompact)
                .foregroundStyle(CYDS.Tone.text3)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, SquarePostsMP.rpx(28))
        .padding(.vertical, CYDS.Space.x2)
        .background(CYColor.inputFilledBg, in: Capsule())
        // MP `.david_npl_right.is-idle`: the empty field sits at .82 (the bar has no send key).
        .opacity(0.82)
        .frame(minHeight: CYDS.Size.touch)
        .contentShape(Rectangle())
    }

    @ViewBuilder private func detailAuthorAvatar(_ post: SquarePost) -> some View {
        let items = avatarMenuItems(post)
        if items.isEmpty {
            SquareAuthorAvatar(source: post.avatar, size: headAvatarSize)
        } else {
            Menu {
                ForEach(items) { item in
                    Button { pickAvatarItem(item.id, post: post) } label: {
                        if let symbol = item.systemImage {
                            Label { Text(item.title, tableName: item.tableName) } icon: { Image(systemName: symbol) }
                        } else {
                            Text(item.title, tableName: item.tableName)
                        }
                    }
                }
            } label: {
                SquareAuthorAvatar(source: post.avatar, size: headAvatarSize)
            }
            .accessibilityLabel(Text("avatarMenu.open", tableName: "SocialParity"))
            .accessibilityIdentifier("square.avatarMenu")
        }
    }

    private func detailHeaderLine(_ post: SquarePost) -> some View {
        HStack(alignment: .center, spacing: CYDS.Space.x3) {
            detailAuthorAvatar(post)
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                HStack(spacing: CYDS.Space.x1) {
                    if let name = post.nickname?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty {
                        // MP detail/index.wxml: @nickname when the post has a play cover; the bare nickname otherwise.
                        let shown = SquarePostCardFacts(post).hasPlayCover ? "@\(name)" : name
                        Text(verbatim: shown).cyText(.cardTitle).foregroundStyle(CYDS.Tone.text).lineLimit(1)
                    } else {
                        Text("square.unknownAuthor").cyText(.cardTitle).foregroundStyle(CYDS.Tone.text).lineLimit(1)
                    }
                    if post.verified {
                        MPAsset.FeatureIcon.iconRz.resizable().scaledToFit()
                            .frame(width: verifiedSize, height: verifiedSize)
                            .accessibilityLabel(Text("square.verified"))
                    }
                }
                // MP `.ph-time`: the time sits under the name in every post (26 rpx, tertiary).
                if !post.createTime.isEmpty {
                    SquareXcxRelativeTime(createTime: post.createTime, now: Date(), detailFormat: true)
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text3)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let onFollow = inlineFollow(post), !dynamicTypeSize.isAccessibilitySize {
                followPill(onFollow)
            }
            if let actions, actions.identity.accountID != nil {
                postMenu(post, actions: actions)
            } else if let signIn = signedOutSignIn {
                // MP square/detail wxml:46-50 (A-09): the ⋯ overflow is there for everyone; signed out, it asks for sign-in first.
                Button {
                    CYHaptics.selection.play()
                    signIn()
                } label: {
                    moreGlyph
                }
                .buttonStyle(.cyPressable)
                .padding(.trailing, -CYDS.Space.x3)
                .accessibilityLabel(Text("social.actions"))
                .accessibilityHint(Text("mp.common.signIn"))
                .accessibilityIdentifier("social.post.actions.signIn")
            }
        }
    }

    /// MP `.ph-more`: `cy-icon more` 40 rpx in `--cy-color-text-secondary`, an 88 rpx square hit area.
    private var moreGlyph: some View {
        Image(systemName: "ellipsis")
            .resizable()
            .scaledToFit()
            .frame(width: actionIconSize, height: actionIconSize)
            .foregroundStyle(CYDS.Tone.text2)
            .frame(minWidth: CYDS.Size.touch, minHeight: CYDS.Size.touch)
            .contentShape(Rectangle())
            .accessibilityHidden(true)
    }

    private func readOnlyDetailCounts(_ post: SquarePost) -> some View {
        HStack(spacing: CYDS.Space.x4) {
            SquareThreadsActionIcon(
                systemName: post.isLiked == 1 ? "heart.fill" : "heart",
                countText: SquareCountDisplay.text(post.likeCount),
                tint: post.isLiked == 1 ? CYDS.Tone.danger : CYDS.Tone.text2
            )
            SquareThreadsActionIcon(
                systemName: "bubble.right",
                countText: SquareCountDisplay.text(post.commentCount),
                tint: CYDS.Tone.text2
            )
            Spacer(minLength: 0)
        }
    }

    private func threadsCommentsSection(_ post: SquarePost) -> some View {
        let threaded = SquareComment.threaded(comments.items)
        // vf 12-11 (MP square/detail wxss `.list`): no section header; the list opens 12 rpx under the full-width
        // border and every comment is its own 20 / 24 rpx padded row with no divider or thread line.
        return VStack(alignment: .leading, spacing: 0) {

            if legacyCommentDeleteFailed {
                Label("square.xcx.delete.failed", systemImage: "exclamationmark.triangle")
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.danger)
                    .padding(.horizontal, CYDS.Space.pageX)
                    .padding(.vertical, CYDS.Space.x2)
                    .accessibilityIdentifier("square.delete.legacyCommentFailed")
            }
            if let commentIssue {
                SquareIssueView(
                    error: commentIssue,
                    retry: { Task { await loadComments(operation: generation, captured: key) } },
                    title: comments.items.isEmpty ? "fixr3.square.commentsFailed" : "fixr3.square.moreCommentsFailed"
                )
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.vertical, CYDS.Space.x3)
            }
            if let commentRefreshIssue, !comments.items.isEmpty {
                SquareIssueView(
                    error: commentRefreshIssue,
                    retry: { Task { await refreshAfterWrite(comments: true) } },
                    title: "square.comments.refreshFailed"
                )
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.vertical, CYDS.Space.x3)
                .accessibilityIdentifier("square.comments.refreshFailed")
            }

            ForEach(threaded) { comment in
                UGCBlockedFilterContainer(memberID: comment.memberID, authorName: comment.nickname) {
                    commentRow(comment)
                        .accessibilityIdentifier("square.comment.\(comment.id)")
                }
            }

            if commentsLoading {
                if comments.items.isEmpty {
                    CYSkeleton(variant: .row, label: "club.discussion.loading")
                        .padding(.horizontal, CYDS.Space.pageX)
                        .padding(.vertical, CYDS.Space.x3)
                        .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                } else {
                    ProgressView { Text("mpr3.square.detail.loadingMoreComments").cyShimmer(active: true) }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, CYDS.Space.x3)
                        .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                }
            } else if comments.items.isEmpty && commentIssue == nil {
                // MP square/detail wxml:122 `cy-empty kind="empty" title="还没有评论"`: the Liquid Dark empty state.
                CYEmptyState(systemImage: "bubble.left", LocalizedStringKey(SquareDetailPageModel.emptyCommentsTitleKey))
                    .padding(.horizontal, CYDS.Space.pageX)
                    .padding(.vertical, CYDS.Space.x4)
                    .accessibilityIdentifier("square.noComments")
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            }

            if !commentsLoading && comments.hasMore && commentIssue == nil {
                Button { Task { await loadComments(operation: generation, captured: key) } } label: {
                    Text("square.moreComments").frame(maxWidth: .infinity)
                }
                .buttonStyle(.cy(.link))
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.vertical, CYDS.Space.x3)
                .accessibilityIdentifier("square.moreComments")
                .onAppear { Task { await loadComments(operation: generation, captured: key) } }
            }
        }
        .padding(.top, SquarePostsMP.rpx(12))
    }

    /// Like · comment · repost · bookmark · share: stacks at AX5 so no icon clips.
    private var postActionLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYDS.Space.x2))
            : AnyLayout(HStackLayout(spacing: CYDS.Space.x4))
    }

    /// Signed out: the same minimal Threads action row; every tap asks for sign-in first (MP ensureLoginFor).
    private func signedOutPostActions(_ post: SquarePost, signIn: @escaping () -> Void) -> some View {
        postActionLayout {
            Button {
                CYHaptics.selection.play()
                signIn()
            } label: {
                SquareThreadsActionIcon(systemName: "heart", countText: SquareCountDisplay.text(post.likeCount), tint: CYDS.Tone.text2)
            }
            .accessibilityLabel(Text("square.like"))
            .accessibilityHint(Text("mp.common.signIn"))
            .accessibilityIdentifier("square.detail.like.signIn")

            Button {
                CYHaptics.selection.play()
                signIn()
            } label: {
                SquareThreadsActionIcon(systemName: "bubble.right", countText: SquareCountDisplay.text(post.commentCount), tint: CYDS.Tone.text2)
            }
            .accessibilityLabel(post.commentCount.map { Text("square.xcx.commentsA11y \($0)") } ?? Text(verbatim: SquareCountDisplay.unknownMark))
            .accessibilityHint(Text("mp.common.signIn"))
            .accessibilityIdentifier("square.detail.comment.signIn")

            Button {
                CYHaptics.selection.play()
                signIn()
            } label: {
                Image(systemName: post.isBookmarked == 1 ? "star.fill" : "star")
                    .resizable()
                    .scaledToFit()
                    .frame(width: actionIconSize, height: actionIconSize)
                    .foregroundStyle(post.isBookmarked == 1 ? CYDS.Tone.text : CYDS.Tone.text2)
                    .frame(minHeight: CYDS.Size.touch)
                    .contentShape(Rectangle())
            }
            .accessibilityAddTraits(post.isBookmarked == 1 ? .isSelected : [])
            .accessibilityLabel(Text(LocalizedStringKey(post.isBookmarked == 1 ? "square.bookmark.remove" : "square.bookmark.add")))
            .accessibilityHint(Text("mp.common.signIn"))
            .accessibilityIdentifier("square.detail.bookmark.signIn")

            if let route = makeShareRoute(for: post) {
                ShareLink(item: route.url, preview: SharePreview(Self.sharePreviewTitle(route.payload.excerpt))) {
                    Image(systemName: "paperplane")
                        .resizable()
                        .scaledToFit()
                        .frame(width: actionIconSize, height: actionIconSize)
                        .foregroundStyle(CYDS.Tone.text2)
                        .frame(minHeight: CYDS.Size.touch)
                }
                .accessibilityLabel(Text("share.entry", tableName: "SocialParity"))
                .accessibilityIdentifier("square.detail.share")
            }
            Spacer(minLength: 0)
        }
        .buttonStyle(.plain)
    }

    /// Threads minimal action bar: ♡ count · 💬 count · 收藏 · ✈. The star is on every post.
    private func postActions(_ post: SquarePost, actions: SocialActionCoordinator) -> some View {
        // MP square/detail wxml:101-117: ♡ · 评论 · 收藏 · 转发(分享) — the detail row has no repost (the feed card keeps it).
        return postActionLayout {
            Button {
                CYHaptics.selection.play()
                likeTapped(post, actions: actions)
            } label: {
                HStack(spacing: SquarePostsMP.rpx(12)) {
                    Image(systemName: post.isLiked == 1 ? "heart.fill" : "heart")
                        .resizable()
                        .scaledToFit()
                        .frame(width: actionIconSize, height: actionIconSize)
                        .cyIconSwap(value: post.isLiked == 1)
                        .cySuccessBounce(trigger: post.isLiked == 1)
                    Text(verbatim: SquareCountDisplay.text(post.likeCount))
                        .cyText(.meta)
                        .monospacedDigit()
                        .cyNumericRoll(Double(post.likeCount ?? 0))
                }
                .foregroundStyle(post.isLiked == 1 ? CYDS.Tone.danger : CYDS.Tone.text2)
                .frame(minHeight: CYDS.Size.touch)
                .contentShape(Rectangle())
            }
            .animation(CYMotion.token(.snappy, reduceMotion: reduceMotion), value: post.isLiked)
            .disabled(instantBusy)
            .accessibilityLabel(Text(post.isLiked == 1 ? LocalizedStringKey("square.unlike") : LocalizedStringKey("square.like")))
            .accessibilityValue(post.likeCount.map { Text("square.xcx.likesA11y \($0)") } ?? Text(verbatim: SquareCountDisplay.unknownMark))
            .accessibilityAddTraits(post.isLiked == 1 ? .isSelected : [])
            .accessibilityIdentifier("square.detail.like")

            if post.viewerCanComment {
                Button {
                    CYHaptics.selection.play()
                    editor = .init(purpose: .comment, target: .post(post.id), text: "")
                } label: {
                    HStack(spacing: SquarePostsMP.rpx(12)) {
                        Image(systemName: "bubble.right")
                            .resizable()
                            .scaledToFit()
                            .frame(width: actionIconSize, height: actionIconSize)
                        Text(verbatim: SquareCountDisplay.text(post.commentCount))
                            .cyText(.meta)
                            .monospacedDigit()
                            .cyNumericRoll(Double(post.commentCount ?? 0))
                    }
                    .foregroundStyle(CYDS.Tone.text2)
                    .frame(minHeight: CYDS.Size.touch)
                    .contentShape(Rectangle())
                }
                .accessibilityLabel(post.commentCount.map { Text("square.xcx.commentsA11y \($0)") } ?? Text(verbatim: SquareCountDisplay.unknownMark))
                .accessibilityIdentifier("square.detail.comment")
            } else {
                SquareThreadsActionIcon(
                    systemName: "bubble.right",
                    countText: SquareCountDisplay.text(post.commentCount),
                    tint: CYDS.Tone.text3
                )
                .accessibilityLabel(post.commentCount.map { Text("square.xcx.commentsA11y \($0)") } ?? Text(verbatim: SquareCountDisplay.unknownMark))
            }

            if post.generation == .communityV1 {
                Button { bookmarkTapped(post, actions: actions) } label: {
                    Image(systemName: post.isBookmarked == 1 ? "star.fill" : "star")
                        .resizable().scaledToFit()
                        .frame(width: actionIconSize, height: actionIconSize)
                        .cyIconSwap(value: post.isBookmarked == 1)
                        .cySuccessBounce(trigger: post.isBookmarked == 1)
                        .foregroundStyle(post.isBookmarked == 1 ? CYDS.Tone.text : CYDS.Tone.text2)
                        .frame(minWidth: CYDS.Size.touch, minHeight: CYDS.Size.touch)
                        .contentShape(Rectangle())
                }
                .accessibilityHint(Text("social.editor.bookmark"))
                .disabled(instantBusy || contentGeneration != .communityV1 || post.id <= 0)
                .accessibilityAddTraits(post.isBookmarked == 1 ? .isSelected : [])
                .accessibilityLabel(Text(LocalizedStringKey(post.isBookmarked == 1 ? "square.bookmark.remove" : "square.bookmark.add")))
                .accessibilityIdentifier("square.detail.bookmark")
            }

            if let route = makeShareRoute(for: post) {
                ShareLink(item: route.url, preview: SharePreview(Self.sharePreviewTitle(route.payload.excerpt))) {
                    Image(systemName: "paperplane")
                        .resizable()
                        .scaledToFit()
                        .frame(width: actionIconSize, height: actionIconSize)
                        .foregroundStyle(CYDS.Tone.text2)
                        .frame(minHeight: CYDS.Size.touch)
                        .contentShape(Rectangle())
                }
                .simultaneousGesture(TapGesture().onEnded {
                    CYHaptics.selection.play()
                    MiniProgramAnalytics.track(analytics, "content_share", bizType: "square", bizID: MiniProgramAnalytics.bizID(post.id), pagePath: "/pages/square/detail/index")
                })
                .accessibilityLabel(Text("share.entry", tableName: "SocialParity"))
                .accessibilityIdentifier("square.detail.share")
            }
            Spacer(minLength: 0)
        }
        .buttonStyle(.plain)
        .cyHaptic(.impactLight, trigger: post.isLiked)
        .cyHaptic(.impactLight, trigger: post.isBookmarked)
    }
    /// Mini `square-share.js`: a publicly shareable post links to its parsed detail URL. Anything else has no public URL.
    private func makeShareRoute(for post: SquarePost) -> ShareRoute? {
        guard let shareLink else { return nil }
        (shareLink as? SquarePublicShareLink)?.note(post)
        let payload = CYSquareSharePayload(post: post)
        guard let postID = payload.postID, let url = shareLink.shareURL(postID: postID) else { return nil }
        return ShareRoute(payload: payload, url: url)
    }
    /// Mini `goUserInfoClcik`: follow only when the state is known and not yet following, then visit profile.
    private func avatarMenuItems(_ post: SquarePost) -> [CYAnchoredMenuItem] {
        (followState as? SquareAuthorFollowConformer)?.record(post)
        guard post.memberID > 0 else { return [] }
        var items: [CYAnchoredMenuItem] = []
        if let actions, let viewer = actions.identity.accountID, viewer != post.memberID,
           followState?.isFollowing(memberID: post.memberID) == false {
            items.append(.init(id: "follow", title: "avatarMenu.follow", tableName: "SocialParity", systemImage: "plus"))
        }
        if accountReader != nil { items.append(.init(id: "profile", title: "avatarMenu.profile", tableName: "SocialParity")) }
        return items
    }
    /// C-S8 (MP square/detail wxml:44): inline 关注 when the viewer is known not to follow the author, the author is
    /// not the viewer, and the post has no play cover (the MP hides it then).
    /// MP square/detail 试玩 (`goPlay`, index.js:186-193) opens the play page directly; without a session play page
    /// (fixtures, other hosts) it keeps the related-topic push.
    private func openPlay(_ selected: SquareRelatedTopicSelection) {
        if playDestination != nil { playTopic = selected } else { relatedTopic = selected }
    }
    private func inlineFollow(_ post: SquarePost) -> (() -> Void)? {
        guard let actions, let viewer = actions.identity.accountID, post.memberID > 0, post.memberID != viewer,
              !SquarePostCardFacts(post).hasPlayCover,
              followState?.isFollowing(memberID: post.memberID) == false else { return nil }
        return { openReviewed(.init(purpose: .toggleFollow, target: .member(post.memberID), text: "")) }
    }
    private func applyFollowReceipt() {
        guard let memberID = followWriteMember else { return }
        followWriteMember = nil
        guard let actions, case .acknowledged(let receipt) = actions.state(target: .member(memberID)),
              let followed = receipt.followed else { return }
        (followState as? SquareAuthorFollowConformer)?.apply(memberID: memberID, followed: followed)
    }
    private func pickAvatarItem(_ key: String, post: SquarePost) {
        switch key {
        case "follow": openReviewed(.init(purpose: .toggleFollow, target: .member(post.memberID), text: ""))
        case "profile": showsAuthorProfile = true
        default: break
        }
    }
    /// MP `club.post.delete` (danger-actions.js:66-77): the title names the post by its excerpt; the
    /// body lists both consequences, the same as `SquareDeletionConfirmView` on the v2 path.
    private var legacyPostDeleteTitle: String {
        if let excerpt = SquareDeletionConfirmView.excerpt(post?.contents) {
            return appLocalized("square.xcx.delete.postTitle \(excerpt)", locale: locale)
        }
        return appLocalized("square.xcx.delete.postTitleImageOnly", locale: locale)
    }
    private var legacyPostDeleteMessage: String {
        appLocalized("square.xcx.delete.postCascade", locale: locale) + "\n" + appLocalized("square.xcx.delete.postIrreversible", locale: locale)
    }
    private func postMenu(_ post: SquarePost, actions: SocialActionCoordinator) -> some View {
        Menu {
            if post.memberID == actions.identity.accountID, workspace != nil || contentGeneration != .communityV1 {
                Section {
                    Button("square.edit", systemImage: "pencil") { if workspace != nil { showsWorkspaceEdit = true } else { editor = .init(purpose: .editPost, target: .post(post.id), text: post.contents ?? "") } }
                }
            }
            Section {
                postDisposalItems(post, actions: actions)
            }
        } label: {
            moreGlyph
        }
        .padding(.trailing, -CYDS.Space.x3)
        .accessibilityLabel(Text("social.actions"))
        .accessibilityIdentifier("social.post.actions")
    }
    @ViewBuilder
    private func postDisposalItems(_ post: SquarePost, actions: SocialActionCoordinator) -> some View {
            if post.memberID == actions.identity.accountID {
                if let target = SquareDeletionTarget(post: post), deletion?.isAllowed(target) == true {
                    Button("square.xcx.delete.post", systemImage: "trash", role: .destructive) { deletion?.prepare(target) }
                        .accessibilityIdentifier("square.delete.postEntry")
                } else if post.generation == .legacySquare, reader.isSignedIn {
                    // MP post-actions 删除 on a legacy post: confirm, then `/api/creativesquare/delete`.
                    Button("square.xcx.delete.post", systemImage: "trash", role: .destructive) { legacyDeleteConfirm = true }
                        .disabled(legacyDeleting)
                        .accessibilityIdentifier("square.delete.legacyPostEntry")
                }
            }
            if post.generation != .unknown, actions.identity.accountID != post.memberID {
                Button(LocalizedStringKey(postReported(post) ? "social1128.reported" : "square.report"), systemImage: "exclamationmark.bubble") {
                    if post.generation == .legacySquare { editor = .init(purpose: .report, target: .post(post.id), text: "") }
                    else if let target = try? SquareReportTarget(post: post) { reportTarget = .init(target: target) }
                }
                .disabled(postReported(post))
                .accessibilityLabel(Text(LocalizedStringKey(postReported(post) ? "social1128.reported" : "square.report")))
                .accessibilityIdentifier("squareReport.postEntry")
            }
            if SquareAuthorSafety.showsBlockEntry(authorMemberID: post.memberID, viewerMemberID: actions.identity.accountID) {
                Button("square.block", systemImage: "hand.raised") {
                    blockTarget = .init(memberID: post.memberID, authorName: post.nickname)
                }
                    .accessibilityLabel(Text("square.block"))
                    .accessibilityIdentifier("square.block.postEntry")
            }
    }
    /// MP `.dl` (24 rpx sides, 20 rpx top and bottom); a deleted comment is only 「该评论已删除」 in `.item-desc`.
    @ViewBuilder private func commentRow(_ comment: SquareComment) -> some View {
        if comment.lifecycle == "DELETED" {
            Text("square.xcx.commentDeleted")
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.text2)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, CYDS.Space.x3)
                .padding(.vertical, SquarePostsMP.rpx(20))
        } else {
            liveCommentRow(comment)
        }
    }
    /// MP square/detail wxml:133-135: the 加号 `icon_jia` on a commenter's avatar follows them. Shown only when the
    /// follow state is known to be "not following" and the commenter is not the viewer (same rule as the post avatar menu).
    @ViewBuilder private func commentFollowBadge(_ comment: SquareComment) -> some View {
        if let actions, let viewer = actions.identity.accountID, comment.memberID > 0, comment.memberID != viewer,
           followState?.isFollowing(memberID: comment.memberID) == false {
            Button { openReviewed(.init(purpose: .toggleFollow, target: .member(comment.memberID), text: "")) } label: {
                MPAsset.FeatureIcon.iconJia.resizable().scaledToFit().frame(width: 14, height: 14)
            }
            .buttonStyle(.plain)
            .frame(width: CYSpacing.minTouchTarget, height: CYSpacing.minTouchTarget).contentShape(Rectangle())
            .offset(x: (CYSpacing.minTouchTarget - commentAvatarSize) / 2 + SquarePostsMP.rpx(5),
                    y: (CYSpacing.minTouchTarget - commentAvatarSize) / 2 + SquarePostsMP.rpx(5))
            .accessibilityLabel(Text("avatarMenu.follow", tableName: "SocialParity"))
            .accessibilityIdentifier("square.comment.follow.\(comment.id)")
        }
    }
    /// Like · reply · report · delete in one minimal row; stacks at AX sizes.
    private var commentActionLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(spacing: SquarePostsMP.rpx(28)))
    }
    /// MP `.item`: 64 rpx avatar, 24 rpx gap; name (24 rpx medium, primary) with the time (22 rpx, tertiary) on the
    /// right; the comment in 24 rpx secondary, 6 rpx under; then the like · reply · 举报 / 删除 row.
    private func liveCommentRow(_ comment: SquareComment) -> some View {
        HStack(alignment: .top, spacing: CYDS.Space.x3) {
            SquareAuthorAvatar(source: comment.avatar, size: commentAvatarSize)
                .overlay(alignment: .bottomTrailing) { commentFollowBadge(comment) }

            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .center, spacing: CYDS.Space.x2) {
                    if let accountReader, comment.memberID > 0 {
                        NavigationLink {
                            SocialPublicProfileView(memberID: comment.memberID, reader: accountReader, squareReader: reader, actions: actions)
                                .cyPushedChrome(domain: .player)
                        } label: { commentAuthor(comment) }
                        .buttonStyle(.plain)
                    } else {
                        commentAuthor(comment)
                    }
                    Spacer(minLength: CYDS.Space.x2)
                    if !comment.createTime.isEmpty {
                        SquareXcxRelativeTime(createTime: comment.createTime, now: Date(), detailFormat: true)
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.text3)
                            .lineLimit(1)
                            .fixedSize()
                    }
                    if let actions, actions.identity.accountID != nil,
                       SquareAuthorSafety.showsBlockEntry(authorMemberID: comment.memberID, viewerMemberID: actions.identity.accountID) {
                        Menu {
                            Button("square.block", systemImage: "hand.raised") {
                                blockTarget = .init(memberID: comment.memberID, authorName: comment.nickname)
                            }
                            .accessibilityIdentifier("square.block.commentEntry.\(comment.id)")
                        } label: {
                            Label("social.actions", systemImage: "ellipsis")
                                .labelStyle(.iconOnly)
                                .foregroundStyle(CYDS.Tone.text3)
                                .frame(minWidth: CYDS.Size.touch, minHeight: SquarePostsMP.rpx(32))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Self.commentMoreLabel(comment.nickname))
                        .accessibilityIdentifier("social.comment.actions.\(comment.id)")
                    }
                }
                if let contents = comment.contents {
                    Text(verbatim: contents)
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                        .padding(.top, SquarePostsMP.rpx(6))
                }
                if !comment.images.isEmpty {
                    SquareThreadsMediaStrip(sources: comment.images, scope: reader.scope, titleKey: "media.destination.squareImages", compact: true)
                        .padding(.top, CYDS.Space.x1)
                }
                commentActionRow(comment)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, CYDS.Space.x3)
        .padding(.vertical, SquarePostsMP.rpx(20))
    }

    private func commentActionRow(_ comment: SquareComment) -> some View {
        let likeLabel = HStack(spacing: CYDS.Space.x1) {
            Image(systemName: comment.isLiked == 0 ? "heart" : "heart.fill")
                .resizable()
                .scaledToFit()
                .frame(width: commentLikeIconSize, height: commentLikeIconSize)
                .cyIconSwap(value: comment.isLiked != 0)
                .cySuccessBounce(trigger: comment.isLiked != 0)
            Text(verbatim: SquareCountDisplay.text(comment.likeCount))
                .cyText(.meta)
                .monospacedDigit()
                .cyNumericRoll(Double(comment.likeCount ?? 0))
        }
        // MP `.comment-like`: primary text, `--cy-color-status-danger` once liked; icon and count 8 rpx apart.
        .foregroundStyle(comment.isLiked == 0 ? CYDS.Tone.text : CYDS.Tone.danger)

        return commentActionLayout {
            if let actions, actions.identity.accountID != nil {
                Button {
                    CYHaptics.selection.play()
                    commentLikeTapped(comment, actions: actions)
                } label: { likeLabel }
                .disabled(instantBusy)
                .buttonStyle(.plain)
                .frame(minHeight: CYDS.Size.touch)
                .contentShape(Rectangle())
                .accessibilityLabel(Text(comment.isLiked == 0 ? LocalizedStringKey("square.like") : LocalizedStringKey("square.unlike")))
                .accessibilityValue(comment.likeCount.map { Text("square.xcx.likesA11y \($0)") } ?? Text(verbatim: SquareCountDisplay.unknownMark))
                .accessibilityIdentifier("square.comment.like.\(comment.id)")
                .cyHaptic(.impactLight, trigger: comment.isLiked)

                if post?.viewerCanComment == true {
                    Button {
                        CYHaptics.selection.play()
                        editor = .init(purpose: .comment, target: .comment(postID: id, commentID: comment.id), text: "")
                    } label: {
                        // MP `.cy-spr`: the reply entry is the 32 rpx comment icon, not a word.
                        Image(systemName: "bubble.right")
                            .resizable()
                            .scaledToFit()
                            .frame(width: commentLikeIconSize, height: commentLikeIconSize)
                            .foregroundStyle(CYDS.Tone.text)
                            .frame(minWidth: CYDS.Size.touch, minHeight: CYDS.Size.touch, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("social.reply"))
                    .accessibilityIdentifier("square.comment.reply.\(comment.id)")
                }
            } else {
                likeLabel
                    .frame(minHeight: CYDS.Size.touch)
                    .accessibilityLabel(comment.likeCount.map { Text("square.xcx.likesA11y \($0)") } ?? Text(verbatim: SquareCountDisplay.unknownMark))
            }

            if let actions, let viewer = actions.identity.accountID, comment.memberID != viewer, comment.generation != .unknown {
                Button { reportComment(comment) } label: {
                    Text(LocalizedStringKey(commentReported(comment) ? "social1128.reported" : "square.report"))
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text3)
                        .cyTextSwap(value: commentReported(comment))
                }
                .buttonStyle(.plain)
                .disabled(commentReported(comment))
                .frame(minHeight: CYDS.Size.touch)
                .contentShape(Rectangle())
                .accessibilityLabel(Text(LocalizedStringKey(commentReported(comment) ? "social1128.reported" : "square.report")))
                .accessibilityIdentifier("squareReport.commentEntry.\(comment.id)")
            }

            if let actions, actions.identity.accountID != nil, comment.memberID == actions.identity.accountID, let post,
               let target = SquareDeletionTarget(post: post, comment: comment), deletion?.isAllowed(target) == true {
                Button(role: .destructive) { deletion?.prepare(target) } label: {
                    Text("square.xcx.delete.comment").cyText(.caption).foregroundStyle(CYDS.Tone.text3)
                }
                .buttonStyle(.plain)
                .frame(minHeight: CYDS.Size.touch)
                .contentShape(Rectangle())
                .accessibilityLabel(Text("square.xcx.delete.commentConfirm"))
                .accessibilityIdentifier("square.delete.commentEntry.\(comment.id)")
            }

            if comment.generation == .legacySquare, let actions, let viewer = actions.identity.accountID, comment.memberID == viewer {
                Button(role: .destructive) { legacyCommentTarget = comment } label: {
                    Text("square.xcx.delete.comment").cyText(.caption).foregroundStyle(CYDS.Tone.text3)
                }
                .buttonStyle(.plain)
                .disabled(legacyCommentDeleting)
                .frame(minHeight: CYDS.Size.touch)
                .contentShape(Rectangle())
                .accessibilityLabel(Text("square.xcx.delete.commentConfirm"))
                .accessibilityIdentifier("square.delete.legacyCommentEntry.\(comment.id)")
            }
            Spacer(minLength: 0)
        }
    }
    private func reportComment(_ comment: SquareComment) {
        if comment.generation == .legacySquare { editor = .init(purpose: .report, target: .comment(postID: id, commentID: comment.id), text: "") }
        else if let post, let target = try? SquareReportTarget(post: post, comment: comment) { reportTarget = .init(target: target) }
    }
    @ViewBuilder private func commentAuthor(_ comment: SquareComment) -> some View {
        if let nickname = comment.nickname, !nickname.isEmpty {
            Text(verbatim: nickname).cyText(.label).foregroundStyle(CYDS.Tone.text).lineLimit(1)
        } else {
            Text("square.unknownAuthor").cyText(.label).foregroundStyle(CYDS.Tone.text).lineLimit(1)
        }
    }
    private struct DeletionRoute: Identifiable { let target: SquareDeletionTarget; var id: SquareDeletionTarget { target } }
    private var deletionBinding: Binding<DeletionRoute?> {
        Binding(get: {
            if case .confirming(let target)? = deletion?.phase { return DeletionRoute(target: target) }
            if case .sending(let target)? = deletion?.phase { return DeletionRoute(target: target) }
            return nil
        }, set: { if $0 == nil { deletion?.cancel() } })
    }
    /// Unknown-outcome readback through the same scoped reads; a failed read keeps the unknown lock.
    private func verifyDeletion() async {
        guard let deletion, case .unknown(let target) = deletion.phase else { return }
        await reload()
        guard loadedKey == key else { return }
        switch target {
        case .post:
            if post != nil { deletion.resolveUnknown(stillPresent: true) }
            else if (detailIssue as? SquareReadFailure) == .unavailable || (detailIssue as? APIError) == .httpStatus(404) { deletion.resolveUnknown(stillPresent: false) }
        case .comment(_, let commentID, _):
            guard post != nil, commentIssue == nil, !comments.hasMore else { return }
            let row = comments.items.first { $0.id == commentID }
            deletion.resolveUnknown(stillPresent: row.map { $0.lifecycle != "DELETED" } ?? false)
        }
    }
    // MARK: fix-1128b-social #3 已举报 (MP square/detail: a reported post / comment shows 已举报 and cannot be reported again)

    /// True once this viewer's report on the v1 target is submitted or pending (the coordinator's durable lock).
    private func isReported(_ target: SquareReportTarget?) -> Bool {
        guard let target, let reportContext, let identity = reportContext.access.identity else { return false }
        return reportContext.coordinator.isLocked(target: target, identity: identity)
    }
    private func postReported(_ post: SquarePost) -> Bool {
        _ = reportTarget?.id
        guard post.generation == .communityV1 else { return false }
        return isReported(try? SquareReportTarget(post: post))
    }
    private func commentReported(_ comment: SquareComment) -> Bool {
        _ = reportTarget?.id
        guard comment.generation == .communityV1, let post else { return false }
        return isReported(try? SquareReportTarget(post: post, comment: comment))
    }

    // MARK: fix-1128b-social #1 immediate v1 toggles

    private func likeTapped(_ post: SquarePost, actions: SocialActionCoordinator) {
        instantOrReview(.action(.like, enabled: post.isLiked != 1), target: .post(post.id),
                        fallback: .init(purpose: .like, target: .post(post.id), text: ""), actions: actions)
    }
    /// MP `favoriteClick`: sign in, then `community.request` `POST /api/creativesquare/bookmark` with `id`, `bookmark` (1 or 0), and `request_id`.
    /// That client rewrites the call onto the existing community bookmark. This card does not open a second write.
    private func bookmarkTapped(_ post: SquarePost, actions: SocialActionCoordinator) {
        guard post.id > 0, post.generation == .communityV1, contentGeneration == .communityV1 else { return }
        CYHaptics.selection.play()
        instantOrReview(.action(.bookmark, enabled: post.isBookmarked != 1), target: .post(post.id),
                        fallback: .init(purpose: .bookmark, target: .post(post.id), text: "", enabled: post.isBookmarked != 1), actions: actions)
    }
    private func commentLikeTapped(_ comment: SquareComment, actions: SocialActionCoordinator) {
        let target = SocialActionTarget.comment(postID: id, commentID: comment.id)
        instantOrReview(.communityCommentLike(enabled: comment.isLiked == 0, requestID: UUID().uuidString), target: target,
                        fallback: .init(purpose: .commentLike, target: target, text: "", enabled: comment.isLiked == 0), actions: actions)
    }
    /// MP double-tap likes only (it never unlikes).
    private func doubleTapLike(_ post: SquarePost) {
        guard let actions else { return }
        if contentGeneration == .communityV1, post.isLiked == 1 { return }
        likeTapped(post, actions: actions)
    }
    private func sendsBookmarkNow(_ command: SocialActionCommand) -> Bool {
        if case .postAction(.bookmark, _, _) = command { return true }
        return false
    }
    /// v1 with a live community writer: send now. Otherwise (legacy square, writes off) the reviewed editor opens.
    /// Bookmark does not open that editor. A writer that cannot send shows 操作失败.
    private func instantOrReview(_ command: SocialActionCommand, target: SocialActionTarget, fallback: EditorRoute,
                                 actions: SocialActionCoordinator) {
        let bookmark = sendsBookmarkNow(command)
        guard contentGeneration == .communityV1, actions.availability(for: command, target: target) == .approved else {
            if bookmark { instantMessage = "i18nR3.actionFailed"; return }
            editor = fallback
            return
        }
        guard !instantBusy else { return }
        instantBusy = true
        instantMessage = nil
        Task { await runInstant(command, target: target, actions: actions) }
    }
    private func runInstant(_ command: SocialActionCommand, target: SocialActionTarget, actions: SocialActionCoordinator) async {
        let captured = key
        let outcome = await actions.sendImmediately(command, target: target, ownerID: instantOwner)
        instantBusy = false
        guard captured == key else { return }
        if sendsBookmarkNow(command) {
            if outcome == .signedOut { instantMessage = nil; signedOutSignIn?(); return }
            instantMessage = bookmarkFailureKey(outcome)
        } else {
            instantMessage = outcome.messageKey
        }
        if outcome == .confirmed { await refreshAfterWrite(comments: target.commentID != nil) }
    }
    /// MP bookmark success paints no toast; the star follows the re-read. A response that is not code 200 shows 操作失败.
    /// A dropped request shows 网络错误，请重试. The writer does not return `res.msg`, so a refusal uses the fallback sentence.
    private func bookmarkFailureKey(_ outcome: SquareInstantActionOutcome) -> String? {
        switch outcome {
        case .confirmed, .signedOut: return nil
        case .unknown: return "club.follow.networkFailed"
        case .rejected, .notSent: return "i18nR3.actionFailed"
        }
    }
    /// Server-confirmed state: re-read the post (counts, liked / saved) or the comment thread in place.
    private func refreshAfterWrite(comments refreshComments: Bool) async {
        let captured = key, operation = generation
        if refreshComments {
            guard !comments.items.isEmpty else {
                comments = SquareCommentPagination()
                await loadComments(operation: operation, captured: captured)
                return
            }
            // MP wave2 0701a18d: the thread stays on screen while page 1 is read again behind it.
            commentRefreshIssue = nil
            do {
                let page = try await reader.squareComments(route: .init(id: id, generation: contentGeneration), pageNumber: 1)
                guard captured == key, operation == generation else { return }
                var fresh = SquareCommentPagination(); try fresh.accept(page)
                comments = fresh
            } catch is CancellationError {
            } catch {
                if captured == key, operation == generation { commentRefreshIssue = error }
            }
            return
        }
        guard let value = try? await reader.squareDetail(route: .init(id: id, generation: contentGeneration)) else { return }
        guard captured == key, operation == generation else { return }
        post = value
    }
    /// A comment or reply sent from the editor shows in the thread and the post's comment count (MP reloads both).
    private func refreshAfterEditor() {
        guard contentGeneration == .communityV1 else { return }
        Task {
            await refreshAfterWrite(comments: false)
            await refreshAfterWrite(comments: true)
        }
    }
    private func reload() async {
        generation += 1
        let operation = generation, captured = key
        post = nil; comments = SquareCommentPagination(); detailIssue = nil; commentIssue = nil; commentRefreshIssue = nil
        legacyDeleted = false; legacyDeleteFailed = false
        detailLoading = false; commentsLoading = false; loadedKey = captured
        guard reader.isConfigured else { return }
        detailLoading = true
        // Independent read states: a comment failure does not discard a successfully loaded post.
        async let detailTask: Void = loadDetail(operation: operation, captured: captured)
        async let commentTask: Void = loadComments(operation: operation, captured: captured)
        _ = await (detailTask, commentTask)
    }
    /// MP deleteSquarePost: soft delete with ownership checked server side; on success the detail falls to its
    /// unavailable state (这条帖文暂不可用 · 返回上一页). The re-read list must no longer hold the post.
    private func deleteLegacyPost(_ postID: Int) async {
        guard !legacyDeleting, postID > 0 else { return }
        legacyDeleting = true; legacyDeleteFailed = false
        defer { legacyDeleting = false }
        let captured = key
        do {
            let remaining = try await reader.deleteOwnCreativeSquare(postID: postID)
            guard captured == key else { return }
            guard !remaining.contains(postID) else { legacyDeleteFailed = true; return }
            generation += 1
            post = nil; comments = SquareCommentPagination(); commentIssue = nil
            detailLoading = false; commentsLoading = false
            detailIssue = SquareReadFailure.unavailable
            legacyDeleted = true
        } catch is CancellationError {
        } catch { if captured == key { legacyDeleteFailed = true } }
    }
    private func commentBarAvatar(_ actions: SocialActionCoordinator) -> String? {
        guard let viewerAvatar, viewerAvatar.memberID == actions.identity.accountID, !viewerAvatar.avatar.isEmpty else { return nil }
        return viewerAvatar.avatar
    }
    /// Share-sheet title: the post excerpt, else the localized brand (never a hard-coded Chinese literal).
    static func sharePreviewTitle(_ excerpt: String?) -> Text {
        guard let excerpt else { return Text("g6a11y.square.share.brand") }
        return Text(verbatim: excerpt)
    }
    /// VoiceOver: each comment's ⋯ names its author, so the rotor's button list is not "Actions" repeated.
    static func commentMoreLabel(_ nickname: String?) -> Text {
        guard let nickname, !nickname.isEmpty else { return Text("social.actions") }
        return Text("a11y.label.moreFor \(nickname)")
    }
    /// MP index.js:918-966: after `/api/comment/delete` succeeds the thread re-reads (count and list stay server truth).
    private func deleteLegacyComment(_ commentID: Int) async {
        guard !legacyCommentDeleting, commentID > 0 else { return }
        legacyCommentDeleting = true; legacyCommentDeleteFailed = false
        defer { legacyCommentDeleting = false }
        let captured = key
        do {
            try await reader.deleteOwnLegacyComment(commentID: commentID)
            guard captured == key else { return }
            await reload()
        } catch is CancellationError {
        } catch { if captured == key { legacyCommentDeleteFailed = true } }
    }
    private func loadDetail(operation: Int, captured: Key) async {
        defer { if operation == generation { detailLoading = false } }
        do {
            let value = try await reader.squareDetail(route: .init(id: id, generation: contentGeneration))
            try Task.checkCancellation()
            guard operation == generation, captured == key else { return }
            post = value
        } catch is CancellationError { }
        catch { if operation == generation, captured == key { detailIssue = error } }
    }
    private func loadComments(operation: Int, captured: Key) async {
        guard !commentsLoading, comments.hasMore, operation == generation, captured == key else { return }
        commentsLoading = true; commentIssue = nil
        defer { if operation == generation { commentsLoading = false } }
        do {
            let page = try await reader.squareComments(route: .init(id: id, generation: contentGeneration), pageNumber: comments.nextPage)
            try Task.checkCancellation()
            guard operation == generation, captured == key else { return }
            try comments.accept(page)
        } catch is CancellationError { }
        catch { if operation == generation, captured == key { commentIssue = error } }
    }
}

private struct SquareDetailProfileRoute: Identifiable, Hashable {
    let id: Int
}

/// Author's own legacy square posts. Delete posts `api/creativesquare/delete`, then the list is read again.
@MainActor struct CreativeSquareAuthorDeleteSection: View {
    let signedIn: Bool
    var highlightedPostID: Int? = nil
    let load: () async throws -> [Int]
    let remove: (Int) async throws -> [Int]
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @QuestifyReduceMotion private var reduceMotion
    @State private var phase = Phase.loading
    @State private var ids: [Int] = []
    @State private var removing = false
    private enum Phase { case loading, empty, ready, failed }
    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.sm) {
            Text("square.authorDelete.title")
                .font(.headline)
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if !signedIn {
                Text("cooperation.login").foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            } else {
                switch phase {
                case .loading:
                    CYSkeleton(variant: .row, label: "cy.state.loading")
                        .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                case .empty:
                    CYEmptyState(systemImage: "square.and.pencil", "square.authorDelete.empty")
                        .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                case .failed:
                    Text("square.authorDelete.failed").foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    Button { Task { await reload() } } label: { Text("square.retry") }
                        .buttonStyle(.cy(.secondary, fullWidth: false))
                case .ready:
                    if let highlightedPostID, !ids.contains(highlightedPostID) {
                        Text("square.authorDelete.missing").font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                    ForEach(ids, id: \.self) { id in
                        authorRow(id)
                    }
                }
            }
        }
        .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: phase)
        .accessibilityIdentifier("square.authorDelete")
        .task { await reload() }
    }
    private func authorRow(_ id: Int) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYSpacing.sm))
            : AnyLayout(HStackLayout(alignment: .center, spacing: CYSpacing.sm))
        return layout {
            Text(verbatim: "#\(id)")
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
            if !dynamicTypeSize.isAccessibilitySize {
                Spacer(minLength: CYSpacing.sm)
            }
            Button(role: .destructive) { Task { await delete(id) } } label: {
                Text("square.authorDelete.delete")
            }
            .buttonStyle(.cy(.destructive, fullWidth: false))
            .disabled(removing)
        }
    }
    private func reload() async {
        guard signedIn else { return }
        phase = .loading
        do {
            let value = try await load()
            ids = value
            phase = value.isEmpty ? .empty : .ready
        } catch { phase = .failed }
    }
    private func delete(_ id: Int) async {
        guard !removing, id > 0 else { return }
        removing = true
        defer { removing = false }
        do {
            ids = try await remove(id)
            phase = ids.isEmpty ? .empty : .ready
        } catch { phase = .failed }
    }
}

/// MP `cy-feed-play-card` on square/detail (de13d8e3): subtitle from `buildFeedPlaySubtitle`, 看看模板
/// (remix when `isTopicTemplate`, otherwise the topic), and 试玩 (`goPlay`). The card body opens the topic.
@MainActor private struct SquareDetailPlayCard: View {
    let post: SquarePost
    let source: SquareContentRoute
    let reader: any SquareReading
    var signedIn = false
    var signIn: (() -> Void)? = nil
    let onSelectTopic: (SquareRelatedTopicSelection) -> Void
    let onOpenTopic: (SquareRelatedTopicSelection) -> Void
    @Environment(\.topicTemplateCopiedDestination) private var copiedDestination
    @Environment(\.topicEditorDestination) private var editorDestination
    @Environment(\.squareRelatedTopic) private var relatedTopicContext
    @StateObject private var remix = TopicTemplateUseModel(writer: TopicTemplateUseFactory.makeUser(), readOnly: false)
    @State private var copiedDraft: CopiedTopicDraft?
    private var remixable: Bool { post.isTopicTemplate && (post.topicID ?? 0) > 0 }
    private var coverURL: URL? {
        guard let raw = SquarePostCardFacts(post).playCover?.trimmingCharacters(in: .whitespacesAndNewlines),
              !raw.isEmpty, let url = URL(string: raw), url.scheme != nil else { return nil }
        return url
    }
    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            Button(action: openSportTopic) {
                HStack(spacing: CYDS.Space.x3) {
                    coverThumbnail
                    VStack(alignment: .leading, spacing: 2) {
                        if post.isTopicTemplate {
                            Text("square.xcx.templateBadge")
                                .cyText(.caption)
                                .foregroundStyle(CYDS.Tone.text2)
                        }
                        if let title = post.referenceTitle {
                            Text(verbatim: title)
                                .cyText(.cardTitle)
                                .foregroundStyle(CYDS.Tone.text)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        playSubtitle
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text3)
                        .accessibilityHidden(true)
                }
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("square.detail.playCard.topic")
            HStack(spacing: CYDS.Space.x2) {
                Button(action: viewTemplate) {
                    Text("gap.square.viewTemplate")
                }
                .buttonStyle(.cy(.secondary, fullWidth: false))
                .disabled(remixable && remix.state == .using)
                .accessibilityIdentifier("square.detail.viewTemplate")
                SquareRelatedTopicLink(post: post, source: source, squareReader: reader, titleKey: "square.play.try", onSelect: onSelectTopic)
            }
            remixFailureLine
        }
        .padding(CYDS.Space.x3)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
                .strokeBorder(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline)
        )
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("square.detail.playCard")
        .onChange(of: remix.openRequest) { _, request in
            guard let request else { return }
            if let copiedDestination { copiedDestination(request.topicId) } else { copiedDraft = CopiedTopicDraft(id: request.topicId) }
        }
        .navigationDestination(item: $copiedDraft) { draft in
            if let editorDestination { editorDestination(draft.id, nil) }
        }
    }
    @ViewBuilder private var playSubtitle: some View {
        switch SquarePostCardFacts(post).playSubtitle {
        case .completedNodes(let total)?:
            Text("square.xcx.play.completedNodes \(total)").cyText(.caption).foregroundStyle(CYDS.Tone.text2)
        case .progress(let done, let total)?:
            Text("square.xcx.play.progress \(done) \(total)").cyText(.caption).foregroundStyle(CYDS.Tone.text2)
        case .completed?:
            Text("square.xcx.play.completed").cyText(.caption).foregroundStyle(CYDS.Tone.text2)
        case .inProgress?:
            Text("square.xcx.play.inProgress").cyText(.caption).foregroundStyle(CYDS.Tone.text2)
        case nil:
            EmptyView()
        }
    }
    /// MP `goSportTopic`: the card opens the related topic. No topic id means the tap does nothing.
    private func openSportTopic() {
        guard let context = relatedTopicContext, context.squareScope == reader.scope,
              let route = SquareRelatedTopicRoute(post: post, source: source) else { return }
        let selected = SquareRelatedTopicSelection(route: route, squareScope: context.squareScope, topicScope: context.reader.scope)
        guard selected.isCurrent(squareScope: reader.scope, topicScope: context.reader.scope) else { return }
        onOpenTopic(selected)
    }
    /// MP `topic-template-remix.js`: a response that is not code 200 with a topic id shows the server message,
    /// or 模板改编失败 when it sent none. A dropped request shows 网络错误，请重试, not the topic page's 结果未确认 line.
    @ViewBuilder private var remixFailureLine: some View {
        if remixable {
            switch remix.state {
            case .failed(let message):
                remixRefusalText(message)
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("square.detail.viewTemplate.message")
            case .unknown:
                Text("square.detail.remixNetwork")
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("square.detail.viewTemplate.message")
            case .unavailable, .readOnly:
                if let message = TopicTemplateUseModel.message(for: remix.state) {
                    Text(verbatim: message)
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text2)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("square.detail.viewTemplate.message")
                }
            default:
                EmptyView()
            }
        }
    }
    /// The topic page's empty refusal is 使用模板失败. This card uses 模板改编失败 for that same empty case.
    @ViewBuilder private func remixRefusalText(_ message: String) -> some View {
        let trimmed = message.trimmingCharacters(in: .whitespacesAndNewlines)
        let generic = W8Text.t("使用模板失败", "Could not use this template")
        if trimmed.isEmpty || trimmed == generic {
            Text("square.detail.remixFailed")
        } else {
            Text(verbatim: trimmed)
        }
    }
    /// MP `看看模板`: a template remixes (`goRemixTemplate`, sign in first); any other play card opens the topic.
    private func viewTemplate() {
        guard remixable, let topicID = post.topicID else { openSportTopic(); return }
        guard signedIn else { signIn?(); return }
        guard remix.state != .using else { return }
        Task { await remix.use(id: topicID, scope: nil) }
    }
    @ViewBuilder private var coverThumbnail: some View {
        let shape = RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
        Group {
            if let coverURL {
                AsyncImage(url: coverURL) { phase in
                    if case .success(let image) = phase {
                        image.resizable().scaledToFill()
                    } else {
                        MPAsset.BannerCover.routeCityCover.resizable().scaledToFill()
                    }
                }
            } else {
                MPAsset.BannerCover.routeCityCover.resizable().scaledToFill()
            }
        }
        .frame(width: 48, height: 48)
        .clipShape(shape)
        .accessibilityHidden(true)
    }
}

/// C-S3: MP square/detail error shells — 社区暂未开放 / 没有找到这条帖文 / 这条帖文暂不可用 / 动态加载失败 (+ 重试),
/// each with 返回上一页.
struct SquareDetailIssueView: View {
    let error: Error
    let retry: () -> Void
    let back: () -> Void
    private enum Kind { case closed, gone, notFound, unavailable, failed }
    /// MP index.js:25 `GONE_POST_MSG`: a removed / under-review / missing post is an expired link (链接已失效 · 返回), not a load failure.
    /// Server message prefixes 内容不存在 / 已删除 / 审核中 / 数据不存在 / 参数不合规 / 帖文不存在, spelled as escapes:
    /// they are matched against the server text, never shown.
    static let gonePrefixes = ["\u{5185}\u{5BB9}\u{4E0D}\u{5B58}\u{5728}", "\u{5DF2}\u{5220}\u{9664}", "\u{5BA1}\u{6838}\u{4E2D}", "\u{6570}\u{636E}\u{4E0D}\u{5B58}\u{5728}", "\u{53C2}\u{6570}\u{4E0D}\u{5408}\u{89C4}", "\u{5E16}\u{6587}\u{4E0D}\u{5B58}\u{5728}"]
    private var kind: Kind {
        switch error as? SquareReadFailure {
        case .communityRequired: return .closed
        case .unavailable: return .unavailable
        case .server(_, let message?) where Self.gonePrefixes.contains(where: { message.hasPrefix($0) }): return .gone
        case .server(let code, _) where code == 404: return .notFound
        default: return .failed
        }
    }
    private var titleKey: LocalizedStringKey {
        switch kind {
        case .closed: return "square.detail.closed"
        case .gone: return "mp.common.linkExpired"
        case .notFound: return "square.detail.notFound"
        case .unavailable: return "square.detail.unavailable"
        case .failed: return "square.detail.failed"
        }
    }
    /// The state's one white primary (§5): 重试 for a failed read, 返回 for an expired link. The kinds are exclusive.
    private func statePrimary(_ title: LocalizedStringKey, identifier: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .buttonStyle(.cy(.primary, fullWidth: false))
            .accessibilityIdentifier(identifier)
    }
    var body: some View {
        ContentUnavailableView {
            Label {
                Text(titleKey).accessibilityIdentifier("square.error")
            } icon: {
                if kind == .closed || kind == .unavailable {
                    CYEmptyIllustration(kind: .generic, size: 96)
                } else {
                    Image(systemName: kind == .failed ? "exclamationmark.circle" : "info.circle")
                }
            }
        } description: {
            if kind == .failed {
                if let failure = error as? SquareReadFailure, case let .server(_, message) = failure {
                    if let message, !message.isEmpty { Text(verbatim: message).textSelection(.enabled) }
                    else { Text("mpr3.square.detail.serviceError") }
                } else {
                    Text("mpr3.square.detail.networkError")
                }
            }
        } actions: { CYStateActions {
            if kind == .failed {
                statePrimary("square.retry", identifier: "square.retry", action: retry)
            }
            if kind == .gone {
                statePrimary("common.back", identifier: "square.detail.back", action: back)
            } else {
                Button("square.detail.back", action: back).buttonStyle(.cy(.secondary, fullWidth: false))
                    .accessibilityIdentifier("square.detail.back")
            }
        } }
    }
}

/// MP components/cy/completion-share-card (square/detail/index.wxml:57-75) on the detail page.
struct SquareDetailCompletionCard: View {
    let post: SquarePost
    let cover: String?
    let showsTitleRow: Bool
    let scope: UUID
    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            if showsTitleRow {
                HStack(spacing: CYDS.Space.x2) {
                    Image(systemName: "figure.walk").foregroundStyle(CYDS.Tone.text2).accessibilityHidden(true)
                    titleText.cyText(.cardTitle).foregroundStyle(CYDS.Tone.text)
                    Spacer(minLength: 0)
                    SquareDetailMedalPill(gold: post.medalGold, silver: post.medalSilver, bronze: post.medalBronze)
                }
                if post.dataType != 3 && post.nodeTotal > 0 {
                    LabeledContent {
                        Text(verbatim: String(post.nodeTotal)).monospacedDigit().foregroundStyle(CYDS.Tone.text)
                    } label: {
                        Text("mpr3.square.detail.routeStops").foregroundStyle(CYDS.Tone.text2)
                    }
                    .cyText(.meta)
                    .accessibilityIdentifier("square.detail.completion.nodes")
                }
            }
            if let cover {
                SquareThreadsMediaStrip(sources: [cover], scope: scope, titleKey: "media.destination.squareImages", trailingBleed: 0)
            }
            commentPreview
        }
        .padding(CYDS.Space.x3)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
                .strokeBorder(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline)
        )
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("square.detail.completionCard")
    }
    @ViewBuilder private var commentPreview: some View {
        let count = post.commentCount ?? 0
        let author = post.strava.commentAuthor
        let line = post.strava.commentBody
        if showsTitleRow && (author != nil || line != nil) {
            HStack(alignment: .firstTextBaseline) {
                if let author { Text(verbatim: author).cyText(.label).foregroundStyle(CYDS.Tone.text) }
                if let line { Text(verbatim: line).cyText(.meta).foregroundStyle(CYDS.Tone.text2).lineLimit(2) }
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("square.detail.completion.comment")
        }
        if count > 0 {
            Text("mpr3.square.detail.allComments \(count)")
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.text3)
                .accessibilityIdentifier("square.detail.completion.allComments")
        }
    }
    @ViewBuilder private var titleText: some View {
        if let title = post.referenceTitle?.trimmingCharacters(in: .whitespacesAndNewlines), !title.isEmpty {
            Text(verbatim: title)
        } else {
            Text("square.xcx.completionFallback")
        }
    }
}

/// C-S10b (r9): MP components/cy/completion-share-card/index.wxml:17-22 (square/detail/index.wxml:57-66):
/// one medal image per tier that is above zero, then the sum. Hidden when every tier is zero or unknown.
struct SquareDetailMedalPill: View {
    let gold: Int?
    let silver: Int?
    let bronze: Int?
    @ScaledMetric(relativeTo: .subheadline) private var medalHeight: CGFloat = 20
    var body: some View {
        let g = gold ?? 0, s = silver ?? 0, b = bronze ?? 0
        if g > 0 || s > 0 || b > 0 {
            // MP completion-share-card paints the medal images, then the bare sum. The spoken label keeps 枚奖牌.
            HStack(spacing: 2) {
                HStack(spacing: 2) {
                    if g > 0 { MPAsset.BadgeMedal.medalGold.resizable().scaledToFit() }
                    if s > 0 { MPAsset.BadgeMedal.medalSilver.resizable().scaledToFit() }
                    if b > 0 { MPAsset.BadgeMedal.medalBronze.resizable().scaledToFit() }
                }
                .frame(height: min(medalHeight, 40))
                Text(verbatim: String(g + s + b))
                    .monospacedDigit()
            }
            .cyText(.meta)
            .foregroundStyle(CYDS.Tone.text2)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("fixr9.ap.square.medals \(g + s + b)"))
            .accessibilityIdentifier("square.detail.medals")
        }
    }
}
