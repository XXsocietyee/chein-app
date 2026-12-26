import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute

@MainActor
struct PostDetailView: View {
    @Environment(\.cheinPosts) private var posts
    @EnvironmentObject private var session: L06Session
    @Environment(\.cheinRootTab) private var rootTab
    @Environment(\.cheinMe) private var me
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.colorSchemeContrast) private var contrast
    let state: String
    let context: [String: String]
    @State private var phase = "normal"
    @State private var postID = "th-a"
    /// The own-post delete waits for the server: a second confirm sends nothing.
    @State private var deletingPost = false
    @State private var liked = false
    @State private var likeCount = 0
    @State private var likeTick = 0
    @State private var reposted = false
    @State private var repostCount = 0
    @State private var repostTick = 0
    @State private var commentCount = 0
    @State private var following = false
    /// A live post: what its read carried beyond `L06LivePost` (bookmark, follow, the theme it names); nil before it.
    @State private var liveExtras: L06LivePostExtras?
    @State private var bookmarked = false
    /// The bookmark and the follow wait for the server: a second tap sends nothing.
    @State private var bookmarking = false
    @State private var followBusy = false
    /// 改编 is on its way (one copy per tap).
    @State private var remixing = false
    @State private var sortNewest = false
    @State private var draft = ""
    @State private var replies: [ThreadReply] = []
    @State private var legacy: [L06Comment] = []
    /// The picture viewer, a full-screen cover over the page and its bar (audit 10).
    @State private var showViewer = false
    /// What a viewer control does once the cover has gone (转发, 举报): never a second presentation on the cover.
    @State private var afterViewer: (() -> Void)?
    @State private var viewerIndex = 0
    @State private var replyID: String?
    @State private var replyDraft = ""
    @State private var replyTarget: String?
    @State private var showShare = false
    /// A live post's share sheet (`CheinShareSheet`); the sample post keeps `L06ShareSurface`.
    @State private var liveSharing = false
    @State private var motionMenu: L06Menu?
    @State private var motionDialog: L06Dialog?
    @State private var burstTicks: [Int: Int] = [:]
    @State private var retrying = false
    @State private var sending = false
    @State private var appeared = false
    /// The post read from live data (L06MessagesData); nil shows the prototype catalog post.
    @State private var livePost: DetailPost?
    /// The live post's photos (https), drawn like the sample's pictures.
    @State private var livePhotos: [String] = []
    @State private var liveID: Int?
    @ObservedObject private var blocked = CheinBlocked.shared
    /// Live data answered for a guest: the read needs sign-in, or the post loaded but replies need sign-in.
    @State private var liveGuest = false
    /// The live post is published with comments not OFF (`L06LivePost.commentsOpen`) and the viewer may comment.
    @State private var liveCommentsOpen = false
    /// A live comment's like and reply: what is on its way to the server (a second tap on the same heart does nothing).
    @State private var commentWrites = L06CommentWrites()
    /// Replies past the first page (MP square/detail `onReachBottom`): the next page to read, nil when none is left.
    @State private var replyNextPage: Int?
    @State private var replyPageLoading = false
    @State private var replyPageFailed = false
    /// A new read of the post starts the replies again: a next page still on its way for the old list is dropped.
    @State private var replyPageToken = 0
    /// 编辑 / 引用 / 展开编辑: the editor as a system sheet over this page, as the frame presents a new post. Its own lane,
    /// so 取消 asks 保存草稿 / 不保存 and the swipe down keeps typed text; the page under it stays.
    @State private var editor: L06EditorRequest?
    @FocusState private var writing: Bool

    private var showsThreads: Bool {
        !["loading", "error", "gone", "missing", "closed", "empty", "signed-out"].contains(phase)
    }

    private var showsStatus: Bool {
        ["loading", "error", "gone", "missing", "closed", "empty"].contains(phase)
    }

    var body: some View {
        Group {
            if showsThreads {
                VStack(spacing: 0) {
                    threadHeader
                    threads.transition(.opacity)
                }
                .background { CheinPaper.ground.ignoresSafeArea() }
            } else {
                L06Page(title: CheinCopy(zh: "", en: ""), large: false) {
                    if showsStatus {
                        statusView.transition(.opacity)
                    } else {
                        legacyThread
                            .padding(.top, -CheinSpace.titleToContent)
                    }
                }
            }
        }
        .animation(CheinMotion.push, value: phase)
        .onAppear(perform: load)
        .sheet(item: $editor, onDismiss: rereadAfterEdit) { request in
            // A system sheet starts a new presentation: the editor's lane owns its stack, never the page under the sheet.
            L06MessagesScreen(pageID: "post-compose", params: request.params)
                .cheinOwnsNavigation()
        }
        .fullScreenCover(isPresented: $showViewer, onDismiss: runAfterViewer) {
            L06PostViewer(count: viewerCount, index: $viewerIndex, close: { closeViewer() }, forward: canShare ? { afterViewer = { stageShare() } } : nil, more: { viewerMore() }, paths: viewerPaths)
                .environmentObject(session)
                .presentationBackground(.clear)
        }
        // Signing in or out: likes, own posts and the reply field belong to the person.
        .onChange(of: me != nil) {
            guard let liveID else { return }
            Task { @MainActor in await loadLive(liveID) }
        }
        // No hand-made edge drag here: the system back swipe (or the frame's) is the only one (audit 2).
        .cheinShareSheet(isPresented: $liveSharing) {
            if let share = liveShare {
                CheinShareSheet(name: share.name, text: share.text, link: share.link, onCopied: {
                    liveSharing = false
                    session.toast(CheinShareTargets.copied)
                }, close: { liveSharing = false })
            }
        }
        .overlay {
            L06DragSheet(isPresented: replyPresented) { replySheet }
            L06DragSheet(isPresented: $showShare) { L06ShareSurface { showShare = false } }
            L06MotionChrome(menu: $motionMenu, dialog: $motionDialog)
        }
    }

    private func stageMenu(_ title: CheinCopy? = nil, items: [L06MenuItem]) {
        guard !items.isEmpty else { return }
        motionMenu = L06Menu(title: title, items: items)
        session.bump(.medium)
    }

    private func stageAsk(_ title: CheinCopy, message: CheinCopy? = nil, confirm: CheinCopy, action: @escaping () -> Void) {
        motionDialog = L06Dialog(title: title, message: message, confirm: confirm, action: action)
        session.bump(.warning)
    }

    private func stageShare() {
        // 分享 from the ⋯ or hold menu: the system drops a sheet presented while that menu is still closing (QA-575).
        if CheinSystemPopupGate.isBusy {
            Task { @MainActor in
                await CheinSystemPopupGate.closed()
                presentShare()
            }
            return
        }
        presentShare()
    }

    private func presentShare() {
        if livePost != nil {
            guard liveShare != nil else { return }
            liveSharing = true
        } else {
            showShare = true
        }
        session.bump(.light)
    }

    /// What a live post shares: its text and, only while a share base is set, its own link (as the 帖文 feed builds it).
    /// nil when there is nothing to share; then no 分享 control is drawn.
    private var liveShare: L06PostShare? {
        guard livePost != nil, let liveID, liveID > 0 else { return nil }
        return L06PostShare.make(id: liveID, text: post.text.text(lang), author: post.name.text(lang))
    }

    /// 分享 is drawn for the sample post, and for a live post only when it has something to share.
    private var canShare: Bool { livePost == nil || liveShare != nil }

    // MARK: - States (post.js render: loading / error / gone / missing / closed / empty)

    @ViewBuilder
    private var statusView: some View {
        switch phase {
        case "loading":
            loadingView
        case "error":
            L06PostStateBox(icon: "exclamationmark.triangle", title: CheinCopy(zh: "动态加载失败", en: "Couldn't load updates"), detail: L06StateCopy.network, actionTitle: CheinCopy(zh: "重试", en: "Retry"), busy: retrying, action: { retryFromError() })
        case "gone":
            L06PostStateBox(icon: "exclamationmark.triangle", title: CheinCopy(zh: "链接已失效", en: "Link has expired"))
        case "missing":
            L06PostStateBox(icon: "exclamationmark.triangle", title: CheinCopy(zh: "没有找到这条帖文", en: "Couldn't find this post"))
        case "closed":
            L06PostStateBox(icon: "lock", title: CheinCopy(zh: "社区暂未开放", en: "Community isn’t open yet"))
        case "empty" where liveGuest:
            L06PostStateBox(icon: "person", title: CheinCopy(zh: "登录后查看", en: "Sign in to view"), detail: CheinCopy(zh: "登录城瘾，同步你的票夹、俱乐部和城市印记", en: "Sign in to Chein to sync your ticket wallet, clubs, and city stamps"), actionTitle: CheinCopy(zh: "登录", en: "Sign in"), action: { open("login") })
        default:
            L06PostStateBox(icon: "tray", title: CheinCopy(zh: "这条帖文暂不可用", en: "This post is unavailable right now"))
        }
    }

    private var loadingView: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            L06PostShimmer(height: CheinSpace.rowHeight, widthRatio: 0.7, radius: CheinRadius.l)
            L06PostShimmer(height: CheinRadius.l, widthRatio: 0.7)
            L06PostShimmer(height: CheinRadius.m, widthRatio: 0.5)
            L06PostShimmer(height: CheinSpace.rowHeight * 2)
            L06PostShimmer(height: CheinSpace.rowHeight * 2)
        }
        .padding(.horizontal, CheinSpace.side)
        .accessibilityLabel(Text(CheinCopy(zh: "加载中", en: "Loading").text(lang)))
    }

    // MARK: - Threads detail (threads.js det override)

    // threads.js uses proto.css ink3 for metadata and ink2 for reply actions.
    private var threadMetadata: Color {
        contrast == .increased ? Color(white: 207 / 255) : L06ChatInk.muted
    }

    private var threadSecondary: Color {
        contrast == .increased ? Color(white: 230 / 255) : L06ChatInk.secondary
    }

    // threads.js .th2-views stays with the title. At AX sizes, let the count scroll with the post.
    private var threadHeader: some View {
        CheinPageRow(title: CheinCopy(zh: "帖文", en: "Post").text(lang),
                     subtitle: !typeSize.isAccessibilitySize && showsViewCount ? CheinCopy(zh: "\(viewCount) 次浏览", en: "\(viewCount) views").text(lang) : nil) {
            HStack(spacing: 0) { threadButtons(glass: false) }
        } row: {
            drawnThreadHeader
        }
    }

    /// `glass`: the drawn row's own circles; in the system bar the system draws the glass.
    @ViewBuilder private func threadButtons(glass: Bool) -> some View {
        // No per-post notification write yet: the bell only toasted a sample success, so live sessions hide it.
        if CheinData.samplesAllowed {
            L06IconButton(systemName: "bell", label: CheinCopy(zh: "通知", en: "Notifications"), glass: glass) {
                session.toast("已开启这条帖文的通知", "Notifications on for this post")
            }
        }
        L06IconButton(systemName: "ellipsis", label: CheinCopy(zh: "更多", en: "More"), glass: glass) { navMore() }
            .cheinMenuSource()
    }

    private var drawnThreadHeader: some View {
        ZStack {
            VStack(spacing: 0) {
                L06Label(CheinCopy(zh: "帖文", en: "Post"), weight: .bold)
                if !typeSize.isAccessibilitySize, showsViewCount { viewLabel }
            }
            .padding(.horizontal, CheinSpace.side + CheinHit.minimum * 2 + CheinRadius.xs)
            HStack(spacing: CheinRadius.xs) {
                if session.canGoBack {
                    L06Back { session.back() }
                }
                Spacer()
                threadButtons(glass: true)
            }
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .padding(.trailing, CheinSpace.side)
        }
        .background {
            // v36 post-detail navigation fades into the ambient layer below the header.
            LinearGradient(stops: [
                .init(color: CheinPaper.ground.opacity(0.72), location: 0),
                .init(color: CheinPaper.ground.opacity(0.5), location: 0.45),
                .init(color: CheinPaper.ground.opacity(0), location: 1)
            ], startPoint: .top, endPoint: .bottom)
            .padding(.bottom, -56)
            .ignoresSafeArea(edges: .top)
            .allowsHitTesting(false)
        }
    }

    private var viewLabel: some View {
        L06Label(CheinCopy(zh: "\(viewCount) 次浏览", en: "\(viewCount) views"), style: .caption, color: threadMetadata, alignment: .center)
            .frame(maxWidth: .infinity)
    }

    private var threads: some View {
        ZStack(alignment: .bottom) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if typeSize.isAccessibilitySize, showsViewCount { viewLabel }
                    mainPost
                    if let topic = shownTopic { topicRow(topic) }
                    sortRow
                    replyList
                    Color.clear.frame(height: replyBarClearance)
                }
            }
            .scrollDismissesKeyboard(.interactively)
            // A live post reads again on pull (audit 21); the sample post has nothing to read.
            .refreshable {
                if let liveID { await loadLive(liveID, keepShown: true) }
            }
            LinearGradient(colors: [CheinPaper.ground.opacity(0), CheinPaper.ground.opacity(0.6), CheinPaper.ground.opacity(0.92)], startPoint: .top, endPoint: .bottom)
                .frame(height: CheinSpace.rowHeight + CheinSpace.titleToContent * 2)
                .frame(maxWidth: .infinity)
                .allowsHitTesting(false)
            // The fade has a fixed height and ends at the home indicator's area: go on in its last tone to the screen's
            // edge, or a comment reads between the reply bar and the edge.
            Color.clear
                .frame(height: 0)
                .frame(maxWidth: .infinity)
                .background(CheinPaper.ground.opacity(0.92), ignoresSafeAreaEdges: .bottom)
                .allowsHitTesting(false)
            // v36 hides the floating compose button on detail. The reply bar opens the full editor.
            if !typeSize.isAccessibilitySize { replySlot }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if typeSize.isAccessibilitySize {
                // The bar is tall here: the page's ground behind it, or the post shows between it and the screen's edge.
                replySlot.background { CheinPaper.ground.ignoresSafeArea(edges: .bottom) }
            }
        }
    }

    private var mainPost: some View {
        let item = post
        let expanded = typeSize.isAccessibilitySize
        let faceRadius = (CheinHit.minimum - CheinRadius.xs) / 2
        let metadata = expanded ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.xs / 2))
                                : AnyLayout(HStackLayout(spacing: CheinRadius.xs / 2))
        return VStack(alignment: .leading, spacing: CheinRadius.xs) {
            HStack(alignment: .center, spacing: CheinRadius.xs / 2) {
                ZStack(alignment: .bottomTrailing) {
                    Button { openProfile(item) } label: {
                        Group {
                            // QA-550: my own post carries my own picture, never the sample face.
                            if item.mine {
                                L06MeFace(label: item.name.text(lang))
                            } else {
                                L06PostFace(id: item.authorID, path: L06PostFace.member(item.authorID) == nil ? L06PostPhoto.face(post: item.id) : nil, name: item.name)
                            }
                        }
                            .scaleEffect(faceRadius * 2 / CheinHit.minimum)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(L06ChannelViewsPressStyle())
                    if !item.mine, livePost == nil || liveFollowShown {
                        Button { toggleFollow() } label: {
                            Image(systemName: following ? "checkmark" : "plus")
                                .font(.chein(.caption, weight: .bold))
                                .foregroundStyle(following ? CheinColor.textPrimary : CheinColor.primaryText)
                                .frame(width: CheinRadius.card, height: CheinRadius.card)
                                .background(following ? CheinColor.strong : CheinColor.primaryFill, in: Circle())
                                .overlay(Circle().strokeBorder(CheinPaper.ground, lineWidth: 2.5))
                                .rotationEffect(.degrees(following ? 360 : 0))
                                .animation(CheinMotion.pop, value: following)
                                // Keep the badge on the rim, but move its hit circle clear of the avatar center.
                                .offset(x: -CheinRadius.xs / 2, y: -CheinRadius.xs / 2)
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                .contentShape(Circle())
                        }
                        .buttonStyle(L06ChannelViewsPressStyle())
                        .offset(x: faceRadius, y: faceRadius)
                        .accessibilityAddTraits(following ? .isSelected : [])
                        .accessibilityLabel(Text(CheinCopy(zh: "关注 \(item.name.zh)", en: "Follow \(item.name.en)").text(lang)))
                    }
                }
                Button { openProfile(item) } label: {
                    metadata {
                        HStack(spacing: CheinRadius.xs / 2) {
                            L06Label(item.name, style: .subhead, weight: .semibold, lines: expanded ? nil : 1)
                            if item.verified {
                                Image(systemName: "checkmark.seal.fill")
                                    .font(.chein(.footnote))
                                    .foregroundStyle(CheinColor.accent)
                                    .accessibilityLabel(Text(CheinCopy(zh: "已认证", en: "Verified").text(lang)))
                            }
                        }
                        .layoutPriority(1)
                        if !item.topic.zh.isEmpty {
                            if !expanded {
                                Image(systemName: "chevron.right").font(.chein(.caption)).foregroundStyle(threadMetadata)
                            }
                            L06Label(item.topic, style: .subhead, weight: .semibold, lines: expanded ? nil : 1)
                        }
                        L06Label(item.when, style: .footnote, color: threadMetadata)
                            .padding(.leading, expanded ? 0 : CheinRadius.xs / 2)
                            .layoutPriority(1)
                    }
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L06ChannelViewsPressStyle())
                Spacer(minLength: 0)
            }
            .padding(.leading, -CheinRadius.xs / 2)
            .padding(.trailing, -CheinRadius.s)
            Text(L06PostRich.text(item.text.text(lang)))
                .font(.chein(.subhead))
                .tracking(lang == .en ? 0.4 : 0)
                .lineSpacing(CheinRadius.xs / 2)
                .padding(.top, CheinRadius.xs)
                .foregroundStyle(CheinPaper.ink)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
            if item.images > 0 {
                mediaRow(paths: pictures(item), likes: true)
                    .padding(.top, CheinRadius.s)
                if let topic = shownTopic {
                    L06Label(topic, style: .caption, color: threadMetadata)
                        .padding(.top, CheinRadius.s)
                }
            }
            if livePost != nil, let topicID = liveExtras?.topicID {
                livePlayCard(topicID: topicID)
            }
            actionRow
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.xs / 2)
        .l06Hold { holdMenu(item) }
    }

    /// The club or theme the post names. A live post without one names none: the prototype's 城市漫游 is sample content
    /// and never stands in for the server's (empty) answer.
    private var shownTopic: CheinCopy? {
        if !post.topic.zh.isEmpty { return post.topic }
        return livePost == nil ? CheinCopy(zh: "城市漫游", en: "City Roam") : nil
    }

    private func topicRow(_ topic: CheinCopy) -> some View {
        Button { open("search") } label: {
            HStack(spacing: CheinRadius.xs) {
                Image(systemName: "magnifyingglass").font(.chein(.footnote))
                L06Label(topic, style: .footnote, weight: .semibold)
                if L06Live.data == nil {
                    L06Label(CheinCopy(zh: "· 5,143 篇帖文", en: "· 5,143 posts"), style: .footnote, color: threadMetadata)
                }
                Image(systemName: "chevron.right")
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(threadMetadata)
                Spacer(minLength: 0)
            }
            .foregroundStyle(CheinPaper.ink)
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(L06ChannelViewsPressStyle())
        .overlay(alignment: .top) { hairline }
        .overlay(alignment: .bottom) { hairline }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.xs)
    }

    private var hairline: some View {
        Rectangle().fill(CheinPaper.line).frame(height: 0.5)
    }

    private var sortRow: some View {
        HStack {
            Button {
                stageMenu(CheinCopy(zh: "排序方式", en: "Sort by"), items: [
                    L06MenuItem((sortNewest ? "" : "✓ ") + "最相关", (sortNewest ? "" : "✓ ") + "Most relevant") { setSort(newest: false) },
                    L06MenuItem((sortNewest ? "✓ " : "") + "最新", (sortNewest ? "✓ " : "") + "Newest") { setSort(newest: true) }
                ])
            } label: {
                HStack(spacing: CheinRadius.xs / 2) {
                    L06Label(sortNewest ? CheinCopy(zh: "最新", en: "Newest") : CheinCopy(zh: "最相关", en: "Most relevant"), weight: .semibold)
                    Image(systemName: "chevron.down").font(.chein(.caption, weight: .semibold))
                }
                .foregroundStyle(CheinPaper.ink)
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
            }
            .buttonStyle(L06ChannelViewsPressStyle())
            .cheinMenuSource()
            Spacer()
            // threads.js 查看动态 pushes `notifications`, which zz-messages.js redirects to the one 消息 list.
            Button { open("im-list") } label: {
                HStack(spacing: CheinRadius.xs / 2) {
                    L06Label(CheinCopy(zh: "查看动态", en: "View updates"), style: .footnote, color: threadMetadata)
                    Image(systemName: "chevron.right").font(.chein(.caption)).foregroundStyle(threadMetadata)
                }
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
            }
            .buttonStyle(L06ChannelViewsPressStyle())
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var orderedReplies: [ThreadReply] {
        let replies = replies.filter { !blocked.contains(Self.memberID($0.authorID)) }
        if sortNewest {
            return replies.sorted { $0.age < $1.age }
        }
        return replies.sorted { lhs, rhs in
            if (lhs.age == 0) != (rhs.age == 0) { return lhs.age == 0 }
            return lhs.likes > rhs.likes
        }
    }

    @ViewBuilder
    private var replyList: some View {
        if phase == "comments-empty" && replies.isEmpty {
            L06PostStateBox(icon: nil, title: CheinCopy(zh: "还没有回复", en: "No replies yet"), detail: CheinCopy(zh: "来做第一个回复的人", en: "Be the first to reply"))
                .transition(.opacity)
        } else if phase == "comments-error" && replies.isEmpty {
            L06PostStateBox(icon: "exclamationmark.triangle", title: CheinCopy(zh: "回复没能加载", en: "Couldn't load replies"), detail: L06StateCopy.network, actionTitle: CheinCopy(zh: "重试", en: "Retry"), busy: retrying, action: { retryReplies() })
        } else {
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(Array(orderedReplies.enumerated()), id: \.element.id) { offset, reply in
                    replyRow(reply)
                        .opacity(appeared ? 1 : 0)
                        .offset(y: appeared ? 0 : CheinRadius.s)
                        .animation(CheinMotion.push.delay(Double(min(offset, 6)) * 0.05), value: appeared)
                        .transition(.asymmetric(insertion: .move(edge: .top).combined(with: .opacity), removal: .opacity))
                }
                replyPageFooter
            }
        }
    }

    /// The end of a live reply list with more on the server: reaching it reads the next page; a failed page keeps the
    /// rows and offers 重试.
    @ViewBuilder
    private var replyPageFooter: some View {
        if livePost != nil, replyNextPage != nil {
            if replyPageLoading {
                ProgressView()
                    .tint(CheinColor.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    .accessibilityLabel(Text(CheinCopy(zh: "正在加载更多回复", en: "Loading more replies").text(lang)))
            } else if replyPageFailed {
                L06PostStateBox(icon: nil, title: CheinCopy(zh: "更多回复没能加载", en: "Couldn't load more replies"),
                                actionTitle: CheinCopy(zh: "重试", en: "Retry"), action: { loadMoreReplies() })
            } else {
                Color.clear
                    .frame(maxWidth: .infinity, minHeight: 1, maxHeight: 1)
                    .onAppear { loadMoreReplies() }
                    .accessibilityHidden(true)
            }
        }
    }

    /// The replies' next page through the community host (`L06PostReplyPaging`), appended under the rows already read.
    /// One read at a time; a row already on the page is not added twice.
    private func loadMoreReplies() {
        guard let id = liveID, let page = replyNextPage, !replyPageLoading, let paging = replyPaging else { return }
        replyPageLoading = true
        replyPageFailed = false
        let token: Int = replyPageToken
        let versioned: Bool = context["generation"] != "legacy"
        Task { @MainActor in
            let read: L06LiveCommentPage? = await paging.commentPage(postID: id, community: versioned, page: page)
            guard liveID == id, token == replyPageToken else { return }
            replyPageLoading = false
            guard let read else {
                replyPageFailed = true
                return
            }
            let rows: [ThreadReply] = Self.nextReplies(read.comments, after: replies)
            replies.append(contentsOf: rows)
            replyNextPage = Self.pageAfter(page, hasMore: read.hasMore)
        }
    }

    /// The rows of a further page, numbered on after the rows already shown; a row already there is left out.
    static func nextReplies(_ comments: [L06LiveComment], after shown: [ThreadReply]) -> [ThreadReply] {
        let known: Set<String> = Set(shown.map(\.id))
        let rows: [ThreadReply] = liveReplies(comments, startingAt: shown.count)
        return rows.filter { !known.contains($0.id) }
    }

    /// The page to read next: nil when the server says there is none, or past the reader's last page (100).
    static func pageAfter(_ page: Int, hasMore: Bool) -> Int? {
        guard hasMore, page < 100 else { return nil }
        return page + 1
    }

    /// The first read carries no "more" of its own: more is asked for only when the post counts more comments than
    /// the first page brought.
    static func firstNextPage(total: Int?, firstPage: Int) -> Int? {
        guard let total, total > firstPage else { return nil }
        return 2
    }

    private var replyPaging: (any L06PostReplyPaging)? {
        guard livePost != nil else { return nil }
        return community as? any L06PostReplyPaging
    }

    private func replyRow(_ reply: ThreadReply) -> some View {
        HStack(alignment: .top, spacing: CheinRadius.s) {
            Button { openProfileID(reply.authorID) } label: {
                if reply.authorID == L06People.me || (livePost != nil && reply.mine) {
                    L06MeFace()
                } else {
                    L06PostFace(id: reply.authorID, path: reply.face ?? L06People.picture(reply.authorID), name: reply.who)
                }
            }
                .buttonStyle(L06ChannelViewsPressStyle())
                .accessibilityLabel(Text(reply.who.text(lang)))
            VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                HStack(spacing: CheinRadius.xs) {
                    L06Label(reply.who, weight: .semibold)
                    L06Label(reply.when, style: .footnote, color: threadMetadata)
                    Spacer(minLength: 0)
                }
                VStack(alignment: .leading, spacing: 0) {
                    Text(L06PostRich.text(reply.text.text(lang)))
                        .font(.chein(.body))
                        .foregroundStyle(CheinPaper.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        // The long-press menu (复制 / 举报 / 删除) as a VoiceOver action (audit 18).
                        .accessibilityAction(named: Text(CheinCopy(zh: "更多操作", en: "More actions").text(lang))) { replyMenu(reply) }
                    ForEach(shownAnswers(reply)) { answer in
                        answerLine(answer)
                    }
                }
                if offersCommentLike(reply) || offersCommentReply(reply) {
                    HStack(spacing: 0) {
                        if offersCommentLike(reply) {
                            Button { likeReply(reply.id) } label: {
                                HStack(spacing: CheinRadius.xs / 2) {
                                    Image(systemName: reply.liked ? "heart.fill" : "heart")
                                        .l06PostHeartPop(reply.tick)
                                    if reply.likes > 0 {
                                        Text(countText(reply.likes)).font(.chein(.footnote)).monospacedDigit()
                                            .contentTransition(.numericText())
                                    }
                                }
                                .foregroundStyle(reply.liked ? CheinPaper.ink : threadSecondary)
                                .padding(.horizontal, CheinRadius.xs)
                                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(L06ChannelViewsPressStyle())
                            .accessibilityLabel(Text(CheinCopy(zh: "赞", en: "Like").text(lang)))
                            // VoiceOver reads the count and whether the player liked the comment, as on the post's heart.
                            .accessibilityValue(Text(countText(reply.likes)))
                            .accessibilityAddTraits(reply.liked ? .isSelected : [])
                        }
                        if offersCommentReply(reply) {
                            Button { target(reply) } label: {
                                HStack(spacing: CheinRadius.xs / 2) {
                                    Image(systemName: "bubble.right")
                                    if shownReplyCount(reply) > 0 {
                                        Text(countText(shownReplyCount(reply))).font(.chein(.footnote)).monospacedDigit()
                                    }
                                }
                                .foregroundStyle(threadSecondary)
                                .padding(.horizontal, CheinRadius.xs)
                                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(L06ChannelViewsPressStyle())
                            .accessibilityLabel(Text(CheinCopy(zh: "回复 \(reply.who.zh)", en: "Reply to \(reply.who.en)").text(lang)))
                        }
                    }
                    .padding(.leading, -CheinRadius.xs)
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.s)
        // `.th2-post{padding:12px 16px 10px}`: a reply without the like / reply line keeps that room above the hairline.
        .padding(.bottom, offersCommentLike(reply) || offersCommentReply(reply) ? 0 : L06PostMetric.replyBottom)
        .overlay(alignment: .bottom) { hairline }
        .contentShape(Rectangle())
        .l06Hold { replyMenu(reply) }
    }

    private var targetReply: ThreadReply? {
        guard let replyTarget else { return nil }
        return replies.first { $0.id == replyTarget }
    }

    /// Room under the last reply for the floating reply bar (regular sizes; at accessibility sizes the bar is a safe-area
    /// inset). The bar grows by its 回复 … row while a reply is targeted and by its lift while typing, so the room grows
    /// with it and the last reply can still scroll clear of the bar.
    private var replyBarClearance: CGFloat {
        var room: CGFloat = CheinSpace.rowHeight + CheinSpace.sectionTop
        if targetReply != nil, !liveGuest { room += CheinHit.minimum + CheinRadius.xs }
        if writing { room += 12 }
        return room
    }

    /// post.js signed-out: a live guest gets 登录后参与评论 instead of the reply field.
    @ViewBuilder
    private var replySlot: some View {
        if liveGuest {
            CheinButton(CheinCopy(zh: "登录后参与评论", en: "Sign in to join the comments").text(lang), kind: .secondary) { open("login") }
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinRadius.s)
        } else {
            replyBar
        }
    }

    private var replyBar: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            if let target = targetReply {
                HStack(spacing: CheinRadius.xs) {
                    L06Label(CheinCopy(zh: "回复 \(target.who.zh)", en: "Replying to \(target.who.en)"), style: .footnote, color: CheinPaper.ink2)
                    Spacer(minLength: 0)
                    Button {
                        withAnimation(CheinMotion.glass) { replyTarget = nil }
                        session.bump(.selection)
                    } label: {
                        Image(systemName: "xmark")
                            .font(.chein(.caption, weight: .bold))
                            .foregroundStyle(CheinPaper.ink2)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    }
                    .buttonStyle(L06ChannelViewsPressStyle())
                    .accessibilityLabel(Text(CheinCopy(zh: "取消回复", en: "Cancel reply").text(lang)))
                }
                .padding(.leading, CheinSpace.side)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .trailing, spacing: 0))
                : AnyLayout(HStackLayout(spacing: CheinRadius.xs))
            layout {
                HStack(spacing: CheinRadius.xs) {
                    L06MeFace()
                        .scaleEffect(0.64)
                        .frame(width: CheinRadius.l, height: CheinRadius.l)
                        .allowsHitTesting(false)
                    TextField(placeholder, text: $draft, prompt: Text(placeholder).foregroundColor(threadMetadata))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinPaper.ink)
                        .submitLabel(.send)
                        .focused($writing)
                        .onSubmit(sendReply)
                        .accessibilityLabel(Text(CheinCopy(zh: "添加回复", en: "Add a reply").text(lang)))
                }
                // Without the icons the field takes their width and keeps the leading inset at its end.
                .padding(.trailing, livePost == nil ? 0 : CheinRadius.xs)
                // Photo / GIF only toast. 展开编辑 opens a new post, not a reply, so a live post draws neither: the
                // typed reply stays in the field.
                if livePost == nil {
                    HStack(spacing: CheinRadius.xs) {
                        if CheinData.samplesAllowed {
                            barIcon("photo", CheinCopy(zh: "图片", en: "Image")) { session.toast("打开相册", "Open Photos", haptic: .selection) }
                            barIcon("GIF", CheinCopy(zh: "GIF", en: "GIF")) { session.toast("搜索 GIF", "Search GIFs", haptic: .selection) }
                        }
                        barIcon("arrow.down.left.and.arrow.up.right", CheinCopy(zh: "展开编辑", en: "Expand to edit")) { open("post-compose") }
                    }
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                }
            }
            .padding(.leading, CheinRadius.xs)
            .frame(minHeight: CheinHit.minimum + CheinRadius.xs / 2)
            .l06FieldTap($writing)
            .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.card))
            .overlay(CheinRadius.continuous(CheinRadius.card).strokeBorder(CheinPaper.line, lineWidth: 0.5))
            .shadow(color: CheinPaper.ground.opacity(0.35), radius: CheinRadius.m, y: CheinRadius.xs)
        }
        .padding(.horizontal, CheinRadius.s)
        .padding(.bottom, writing ? 12 : 0)
        .animation(CheinMotion.glass, value: replyTarget)
    }

    private var placeholder: String {
        if let target = targetReply {
            return CheinCopy(zh: "回复 \(target.who.zh)…", en: "Reply to \(target.who.en)…").text(lang)
        }
        return CheinCopy(zh: "回复 \(post.name.zh)…", en: "Reply to \(post.name.en)…").text(lang)
    }

    private func barIcon(_ name: String, _ label: CheinCopy, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Group {
                if name == "GIF" {
                    Text(verbatim: "GIF")
                        .font(.chein(.caption, weight: .bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .padding(2)
                        .overlay(RoundedRectangle(cornerRadius: 4).stroke(lineWidth: 1))
                } else {
                    // Reference `.th2-replybar` glyphs are ~18 pt line icons.
                    Image(systemName: name).font(.chein(.body))
                }
            }
            .foregroundStyle(threadSecondary)
            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L06ChannelViewsPressStyle())
        .accessibilityLabel(Text(label.text(lang)))
    }

    private func holdMenu(_ item: DetailPost) {
        stageMenu(item.name, items: [
            canShare ? L06MenuItem("分享", "Share", action: { stageShare() }) : nil,
            livePost != nil ? liveBookmarkItem : (CheinData.samplesAllowed ? L06MenuItem("收藏", "Save", action: { session.toast("已收藏，可在「我的收藏」查看", "Saved. Find it in My Saved") }) : nil),
            session.copyLinkItem,
            CheinData.samplesAllowed ? L06MenuItem("不感兴趣", "Not interested", action: { session.toast("将减少此类内容", "You'll see less of this") }) : nil,
            item.mine ? nil : L06MenuItem("举报", "Report", destructive: true) { report(item.id == postID ? postTarget : nil) }
        ].compactMap { $0 })
    }

    private func replyMenu(_ reply: ThreadReply) {
        var items = contentMenu(text: reply.text, authorID: reply.authorID, mine: reply.mine, deletable: reply.deletable,
                                target: Self.commentTarget(reply)) {
            if livePost != nil, let commentID = reply.commentID { askDeleteLive(commentID: commentID) } else { deleteReply(reply) }
        }
        if offersCommentReply(reply) { items.insert(L06MenuItem("回复", "Reply") { target(reply) }, at: 0) }
        stageMenu(reply.who, items: items)
    }

    /// Hold on an answer: the comment's menu for that answer (its own 复制, 举报 with its own id, or what the reader's
    /// own comment shows). Staged through `L06Popups` (`CheinActionsHost` / `CheinAlertHost`), like every menu here.
    private func answerMenu(_ answer: ThreadAnswer, in reply: ThreadReply) {
        let items = contentMenu(text: answer.text, authorID: answer.authorID, mine: answer.mine, deletable: answer.deletable,
                                target: Self.answerTarget(answer)) {
            if livePost != nil, let commentID = answer.commentID { askDeleteLive(commentID: commentID) } else { deleteAnswer(answer, from: reply) }
        }
        stageMenu(answer.who, items: items)
    }

    /// 复制 the content's own words, then 删除 for the reader's own or 举报 for someone else's: one rule for a comment and an answer.
    private func contentMenu(text: CheinCopy, authorID: String, mine: Bool, deletable: Bool, target: CheinReportTarget?,
                             delete: @escaping () -> Void) -> [L06MenuItem] {
        var items = [
            L06MenuItem("复制", "Copy") {
                L06Paste.copy(text.text(lang))
                session.toast("已复制", "Copied")
            }
        ]
        switch L06CommentWrites.menuEnd(live: livePost != nil, authorID: authorID, mine: mine, deletable: deletable,
                                         writer: community?.deletesComments == true) {
        case .delete: items.append(L06MenuItem("删除", "Delete", destructive: true) { delete() })
        case .report: items.append(L06MenuItem("举报", "Report", destructive: true) { report(target) })
        case .nothing: break
        }
        return items
    }

    /// The question the old screen asks for one's own comment (`square.xcx.delete.commentTitle`, `…commentIrreversible`,
    /// `…commentConfirm`); 取消 is the dialog's own Cancel.
    private func askDeleteLive(commentID: Int) {
        stageAsk(CheinCopy(zh: "删除这条评论？", en: "Delete this comment?"),
                 message: CheinCopy(zh: "此操作不可撤销，评论内容无法找回", en: "This can't be undone and the comment can't be recovered"),
                 confirm: CheinCopy(zh: "删除评论", en: "Delete comment")) {
            deleteLiveComment(commentID)
        }
    }

    /// The line goes only after `.done`: a comment with its answers, or the one answer; the counts follow. No 撤销 (the
    /// server has no way back). Any failure keeps the line and says the page's failure line.
    private func deleteLiveComment(_ commentID: Int) {
        guard let postID = liveID, let community else { return }
        let legacy = context["generation"] == "legacy"
        Task { @MainActor in
            let answer: CheinSafetyResult? = await commentWrites.delete(community, postID: postID, commentID: commentID, legacy: legacy)
            guard !Task.isCancelled, liveID == postID, let result = answer else { return }
            guard result == .done else {
                // all-in 6 reasons: the old square's delete gives no answer apart from done (a refusal and no answer
                // both arrive as failed), so the thread is read again; a comment the server did delete leaves the page.
                if legacy {
                    await loadLive(postID, keepShown: true)
                    guard !Task.isCancelled, liveID == postID else { return }
                    let stillShown: Bool = replies.contains { $0.commentID == commentID || $0.answers.contains { $0.commentID == commentID } }
                    if !stillShown {
                        session.toast("回复已删除", "Reply deleted")
                        return
                    }
                }
                let text = CheinSafety.failureText(result)
                session.toast(text.zh, text.en, haptic: .warning)
                return
            }
            guard replies.contains(where: { $0.commentID == commentID || $0.answers.contains { $0.commentID == commentID } }) else { return }
            withAnimation(CheinMotion.push) {
                let removed: L06CommentWrites.Removal = L06CommentWrites.remove(commentID: commentID, from: &replies)
                commentCount = max(0, commentCount - removed.count)
                // If the reader was answering that comment, the target goes; the draft stays.
                if let rowID = removed.rowID, replyTarget == rowID { replyTarget = nil }
                if replies.isEmpty, phase == "normal" { phase = "comments-empty" }
            }
            session.toast("回复已删除", "Reply deleted")
        }
    }

    /// One answer: same place, type and colour as the comment's text; its own hold, and its own VoiceOver element
    /// ("名字，文字") with the same action. Its hold is the child gesture, so it opens only the answer's menu.
    private func answerLine(_ answer: ThreadAnswer) -> some View {
        Text(L06PostRich.text(answer.line.text(lang)))
            .font(.chein(.body))
            .foregroundStyle(CheinPaper.ink)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .l06Hold { answerMenuForLine(answer) }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(CheinCopy(zh: "\(answer.who.zh)，\(answer.text.zh)", en: "\(answer.who.en), \(answer.text.en)").text(lang)))
            .accessibilityAction(named: Text(CheinCopy(zh: "更多操作", en: "More actions").text(lang))) { answerMenuForLine(answer) }
    }

    private func answerMenuForLine(_ answer: ThreadAnswer) {
        guard let reply = replies.first(where: { $0.answers.contains { $0.id == answer.id } }) else { return }
        answerMenu(answer, in: reply)
    }

    /// The answers drawn under a comment: a blocked person's are left out.
    private func shownAnswers(_ reply: ThreadReply) -> [ThreadAnswer] {
        Self.shownAnswers(reply) { blocked.contains($0) }
    }

    private func shownReplyCount(_ reply: ThreadReply) -> Int {
        Self.shownReplyCount(reply) { blocked.contains($0) }
    }

    static func shownAnswers(_ reply: ThreadReply, blocked: (Int?) -> Bool) -> [ThreadAnswer] {
        reply.answers.filter { !blocked(memberID($0.authorID)) }
    }

    /// The count under a comment: the answers shown, plus any the sample counts without lines.
    static func shownReplyCount(_ reply: ThreadReply, blocked: (Int?) -> Bool) -> Int {
        reply.replies + shownAnswers(reply, blocked: blocked).count
    }

    static func answerTarget(_ answer: ThreadAnswer) -> CheinReportTarget? {
        guard let id = answer.commentID, id > 0 else { return nil }
        return .comment(id: id)
    }

    /// The sample page's own answer: 删除 takes the line away, with 撤销, as a comment's.
    private func deleteAnswer(_ answer: ThreadAnswer, from reply: ThreadReply) {
        guard let index = replies.firstIndex(where: { $0.id == reply.id }),
              let position = replies[index].answers.firstIndex(where: { $0.id == answer.id }) else { return }
        let removed = replies[index].answers[position]
        let rowID = reply.id
        withAnimation(CheinMotion.push) { _ = replies[index].answers.remove(at: position) }
        session.offerUndo(CheinCopy(zh: "回复已删除", en: "Reply deleted")) {
            guard let row = replies.firstIndex(where: { $0.id == rowID }) else { return }
            withAnimation(CheinMotion.push) {
                replies[row].answers.insert(removed, at: min(position, replies[row].answers.count))
            }
        }
    }

    // MARK: - Media (threads.js .th2-media: single photo 4:3 full width, several photos 202×270 strip; double tap = heart burst)

    @ViewBuilder
    private func mediaRow(paths: [String], likes: Bool, bleed: Bool = false) -> some View {
        let count = paths.count
        if count == 1 {
            tile(0, path: paths[0], likes: likes)
                .aspectRatio(4 / 3, contentMode: .fit)
                .frame(maxWidth: .infinity)
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: CheinRadius.xs - 2) {
                    ForEach(0..<count, id: \.self) { index in
                        tile(index, path: paths[index], likes: likes)
                            .frame(width: CheinSpace.rowHeight * 3 + CheinSpace.side, height: CheinSpace.rowHeight * 4 + CheinRadius.card)
                    }
                }
                .scrollTargetLayout()
                .padding(.trailing, bleed ? CheinSpace.side : 0)
            }
            .scrollTargetBehavior(.viewAligned)
            .padding(.trailing, bleed ? -CheinSpace.side : 0)
        }
    }

    private func tile(_ index: Int, path: String, likes: Bool) -> some View {
        L06PostPhoto(path: path)
            .clipShape(CheinRadius.continuous(CheinRadius.xs))
            .overlay(CheinRadius.continuous(CheinRadius.xs).strokeBorder(CheinPaper.line, lineWidth: 0.5))
            .overlay { L06PostHeartBurst(trigger: burstTicks[index, default: 0]) }
            .contentShape(Rectangle())
            .accessibilityLabel(Text(CheinCopy(zh: "查看大图", en: "View full-size image").text(lang)))
            .accessibilityAddTraits(.isButton)
            .onTapGesture(count: 2) {
                guard likes else { return }
                burstTicks[index, default: 0] += 1
                like(force: true)
            }
            .onTapGesture {
                viewerIndex = index
                // The viewer fades in by itself, as before; the cover only takes the screen.
                var instant = Transaction()
                instant.disablesAnimations = true
                withTransaction(instant) { showViewer = true }
                session.bump(.light)
            }
    }

    /// One line; at larger text sizes more lines when one is too narrow, so no icon covers a count.
    private var actionRow: some View {
        Group {
            if typeSize >= .xLarge {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 0) { likeAct; replyAct; repostAct; shareAct }
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(spacing: 0) { likeAct; replyAct }
                        HStack(spacing: 0) { repostAct; shareAct }
                    }
                    VStack(alignment: .leading, spacing: 0) { likeAct; replyAct; repostAct; shareAct }
                }
            } else {
                HStack(spacing: 0) { likeAct; replyAct; repostAct; shareAct }
            }
        }
        .padding(.leading, -CheinRadius.xs)
    }

    private var likeAct: some View {
        Button { like(force: false) } label: {
            actionLabel(Image(systemName: liked ? "heart.fill" : "heart").l06PostHeartPop(likeTick), countText(likeCount), tint: liked ? CheinPaper.ink : CheinPaper.ink2)
        }
        .buttonStyle(L06ChannelViewsPressStyle())
        .accessibilityLabel(Text(CheinCopy(zh: "赞", en: "Like").text(lang)))
        // VoiceOver reads the count and whether the player liked the post (audit 17).
        .accessibilityValue(Text(countText(likeCount)))
        .accessibilityAddTraits(liked ? .isSelected : [])
    }

    private var replyAct: some View {
        Button {
            replyTarget = nil
            writing = true
        } label: {
            actionLabel(Image(systemName: "bubble.right"), countText(commentCount), tint: CheinPaper.ink2)
        }
        .buttonStyle(L06ChannelViewsPressStyle())
        .accessibilityLabel(Text(CheinCopy(zh: "回复", en: "Reply").text(lang)))
    }

    @ViewBuilder
    private var repostAct: some View {
        if livePost == nil {
            Button { repost() } label: {
                actionLabel(Image(systemName: "arrow.2.squarepath").l06PostSpin(repostTick), countText(repostCount), tint: reposted ? CheinColor.success : CheinPaper.ink2)
            }
            .buttonStyle(L06ChannelViewsPressStyle())
            .accessibilityLabel(Text(CheinCopy(zh: "转发", en: "Repost").text(lang)))
            .cheinMenuSource()
        }
    }

    @ViewBuilder
    private var shareAct: some View {
        if canShare {
            Button { stageShare() } label: {
                actionLabel(Image(systemName: "paperplane"), countText(post.shares), tint: CheinPaper.ink2)
            }
            .buttonStyle(L06ChannelViewsPressStyle())
            .accessibilityLabel(Text(CheinCopy(zh: "分享", en: "Share").text(lang)))
        }
    }

    private func actionLabel(_ icon: some View, _ value: String, tint: Color) -> some View {
        HStack(spacing: CheinRadius.xs / 2) {
            icon
            if !value.isEmpty && value != "0" {
                Text(value)
                    .font(.chein(.footnote))
                    .monospacedDigit()
                    .contentTransition(.numericText())
            }
        }
        .font(.chein(.body))
        .foregroundStyle(tint)
        .padding(.horizontal, CheinRadius.xs)
        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
        .contentShape(Rectangle())
    }

    // MARK: - Signed-out (post.js legacy render: channel-ph, channel-acts, channel-cmts, login bar)

    private var legacyThread: some View {
        let item = legacyPost
        // post.js .channel-pbody starts at x=69 and .channel-media fixes its single photo to 161 pt.
        let legacyIndent: CGFloat = typeSize.isAccessibilitySize ? 0 : 69 - CheinSpace.side
        let live = legacy.filter { !$0.deleted }.count
        return VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 11) {
                    HStack(spacing: CheinRadius.s) {
                        Button { legacyAvatar() } label: { L06PostFace(id: item.authorID, path: L06People.picture(item.authorID) ?? (L06PostFace.member(item.authorID) == nil && CheinData.samplesAllowed ? "avatar.jpg" : nil), name: item.name) }
                            .buttonStyle(L06ChannelViewsPressStyle())
                            .accessibilityLabel(Text(item.name.text(lang)))
                            .cheinMenuSource()
                        VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                            L06Label(item.name, weight: .semibold)
                            L06Label(item.when, style: .footnote, color: CheinPaper.ink2)
                        }
                        Spacer(minLength: CheinRadius.xs)
                        if !item.mine {
                            Button { open("login") } label: {
                                L06Label(CheinCopy(zh: "关注", en: "Follow"), style: .subhead, weight: .semibold, color: CheinColor.primaryText)
                                    .padding(.horizontal, CheinSpace.side)
                                    .frame(minHeight: CheinHit.minimum - CheinRadius.xs)
                                    .background(CheinColor.primaryFill, in: Capsule())
                                    .frame(minHeight: CheinHit.minimum)
                            }
                            .buttonStyle(L06ChannelViewsPressStyle())
                            .accessibilityLabel(Text(CheinCopy(zh: "关注：\(item.name.zh)", en: "Follow: \(item.name.en)").text(lang)))
                        }
                        L06IconButton(systemName: "ellipsis", label: CheinCopy(zh: "更多操作", en: "More actions")) { open("login") }
                    }
                    Text(L06PostRich.text(item.text.text(lang)))
                        .font(.chein(.subhead))
                        .lineSpacing(5)
                        .foregroundStyle(CheinPaper.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.leading, legacyIndent)
                    if item.images > 0 {
                        let paths = pictures(item)
                        if paths.count == 1 {
                            tile(0, path: paths[0], likes: false)
                                .frame(height: 161)
                                .padding(.leading, legacyIndent)
                        } else {
                            mediaRow(paths: paths, likes: false, bleed: true)
                                .padding(.leading, legacyIndent)
                        }
                    }
                    HStack(spacing: 0) {
                        Button { open("login") } label: { actionLabel(Image(systemName: "heart"), "", tint: CheinPaper.ink) }
                            .buttonStyle(L06ChannelViewsPressStyle())
                            .accessibilityLabel(Text(CheinCopy(zh: "点赞，当前 \(item.likes)", en: "Like, currently \(item.likes)").text(lang)))
                        Button { open("login") } label: { actionLabel(Image(systemName: "bubble.right"), live > 0 ? "\(live)" : "", tint: CheinPaper.ink) }
                            .buttonStyle(L06ChannelViewsPressStyle())
                            .accessibilityLabel(Text(CheinCopy(zh: "评论，当前 \(live)", en: "Comments, currently \(live)").text(lang)))
                        Button { open("login") } label: { actionLabel(Image(systemName: "star"), "", tint: CheinPaper.ink) }
                            .buttonStyle(L06ChannelViewsPressStyle())
                            .accessibilityLabel(Text(CheinCopy(zh: "收藏帖文", en: "Save post").text(lang)))
                        Button { stageShare() } label: { actionLabel(Image(systemName: "square.and.arrow.up"), "", tint: CheinPaper.ink) }
                            .buttonStyle(L06ChannelViewsPressStyle())
                            .accessibilityLabel(Text(CheinCopy(zh: "转发帖文", en: "Repost post").text(lang)))
                    }
                    .padding(.leading, legacyIndent - CheinRadius.xs)
                    hairline
                    ForEach(legacy) { comment in
                        legacyRow(comment)
                            .transition(.opacity)
                    }
                    L06Label(CheinCopy(zh: "— 没有更多评论了 —", en: "— No more comments —"), style: .caption, color: CheinPaper.ink3)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, CheinSpace.side)
                }
                .padding(.horizontal, CheinSpace.side)
            }
            CheinButton(CheinCopy(zh: "登录后参与评论", en: "Sign in to join the comments").text(lang), kind: .secondary) { open("login") }
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinRadius.s)
        }
        .animation(CheinMotion.push, value: legacy.map(\.deleted))
    }

    private func legacyRow(_ comment: L06Comment) -> some View {
        HStack(alignment: .top, spacing: CheinRadius.s) {
            if comment.deleted {
                L06Label(CheinCopy(zh: "该评论已删除", en: "This comment has been deleted"), style: .subhead, color: CheinPaper.ink3)
                    .padding(.leading, CheinHit.minimum + CheinRadius.s)
            } else {
                ZStack(alignment: .bottomTrailing) {
                    Button { if comment.who != "me" { openProfileID(comment.who) } } label: { L06Avatar(id: comment.who) }
                        .buttonStyle(L06ChannelViewsPressStyle())
                    if comment.who != "me" && !comment.follow {
                        Button { followComment(comment) } label: {
                            Image(systemName: "plus")
                                .font(.chein(.caption, weight: .bold))
                                .foregroundStyle(CheinColor.primaryText)
                                .frame(width: CheinRadius.m + 2, height: CheinRadius.m + 2)
                                .background(CheinColor.primaryFill, in: Circle())
                                .overlay(Circle().strokeBorder(CheinPaper.ground, lineWidth: 2))
                                .contentShape(Circle().inset(by: -CheinRadius.s))
                        }
                        .buttonStyle(L06ChannelViewsPressStyle())
                        .offset(x: CheinRadius.xs / 2, y: CheinRadius.xs / 2)
                        .transition(.scale.combined(with: .opacity))
                        .accessibilityLabel(Text(CheinCopy(zh: "关注：\(L06People.name(comment.who).zh)", en: "Follow: \(L06People.name(comment.who).en)").text(lang)))
                    }
                }
                VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                    HStack(spacing: CheinRadius.xs) {
                        L06Label(L06People.name(comment.who), weight: .semibold)
                        L06Label(comment.time, style: .footnote, color: CheinPaper.ink3)
                    }
                    L06Label(comment.text)
                    ForEach(comment.subs) { sub in
                        L06Label(CheinCopy(zh: "\(sub.name.zh)：\(sub.text.zh)", en: "\(sub.name.en): \(sub.text.en)"), style: .footnote, color: CheinPaper.ink2)
                            .padding(CheinRadius.xs)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.xs))
                            .transition(.move(edge: .top).combined(with: .opacity))
                    }
                    HStack(spacing: 0) {
                        Button { likeComment(comment.id) } label: {
                            HStack(spacing: CheinRadius.xs / 2) {
                                Image(systemName: comment.liked ? "heart.fill" : "heart")
                                if comment.likes > 0 { Text(countText(comment.likes)).font(.chein(.footnote)).monospacedDigit() }
                            }
                            .foregroundStyle(comment.liked ? CheinPaper.ink : CheinPaper.ink2)
                            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                        }
                        .buttonStyle(L06ChannelViewsPressStyle())
                        .accessibilityLabel(Text(CheinCopy(zh: "点赞评论，当前 \(comment.likes)", en: "Like comment, currently \(comment.likes)").text(lang)))
                        Button {
                            replyDraft = ""
                            replyID = comment.id
                        } label: {
                            Image(systemName: "bubble.right")
                                .foregroundStyle(CheinPaper.ink2)
                                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                        }
                        .buttonStyle(L06ChannelViewsPressStyle())
                        .accessibilityLabel(Text(CheinCopy(zh: "回复评论", en: "Reply to comment").text(lang)))
                        if comment.who == "me" {
                            Button { deleteComment(comment) } label: {
                                L06Label(CheinCopy(zh: "删除", en: "Delete"), style: .footnote, color: CheinPaper.ink2)
                                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                            }
                            .buttonStyle(L06ChannelViewsPressStyle())
                            .accessibilityLabel(Text(CheinCopy(zh: "删除评论", en: "Delete comment").text(lang)))
                        } else {
                            Button { session.report() } label: {
                                L06Label(CheinCopy(zh: "举报", en: "Report"), style: .footnote, color: CheinPaper.ink2)
                                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                            }
                            .buttonStyle(L06ChannelViewsPressStyle())
                            .accessibilityLabel(Text(CheinCopy(zh: "举报评论", en: "Report comment").text(lang)))
                        }
                    }
                    .padding(.leading, -CheinRadius.s)
                }
                Spacer(minLength: 0)
            }
        }
        .animation(CheinMotion.pop, value: comment.follow)
        .animation(CheinMotion.push, value: comment.subs.count)
    }

    private var replyPresented: Binding<Bool> {
        Binding(get: { replyID != nil }, set: { if !$0 { replyID = nil } })
    }

    @ViewBuilder
    private var replySheet: some View {
        let comment = legacy.first { $0.id == replyID }
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            HStack {
                CheinGlassClose { replyID = nil }
                    .l06HeaderDrag()
                Spacer()
                L06Label(CheinCopy(zh: "回复评论", en: "Reply to comment"), style: .title3, weight: .bold)
                Spacer()
                Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
            if let comment {
                L06Label(CheinCopy(zh: "回复 \(L06People.name(comment.who).zh)：\(comment.text.zh)", en: "Reply to \(L06People.name(comment.who).en): \(comment.text.en)"), style: .footnote, color: CheinPaper.ink2)
            }
            HStack(spacing: CheinRadius.s) {
                L06MeFace()
                TextField(CheinCopy(zh: "回复评论", en: "Reply to comment").text(lang), text: $replyDraft)
                    .font(.chein(.body))
                    .foregroundStyle(CheinPaper.ink)
                    .submitLabel(.done)
                    .onSubmit(sendLegacyReply)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinPaper.fill, in: Capsule())
                    .accessibilityLabel(Text(CheinCopy(zh: "回复内容", en: "Reply").text(lang)))
                Button(action: sendLegacyReply) {
                    L06Label(CheinCopy(zh: "完成", en: "Done"), style: .subhead, weight: .semibold, color: CheinColor.primaryText)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.primaryFill, in: Capsule())
                        .opacity(replyDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.35 : 1)
                }
                .buttonStyle(L06ChannelViewsPressStyle())
            }
            Spacer(minLength: 0)
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private func likeComment(_ id: String) {
        guard let index = legacy.firstIndex(where: { $0.id == id }) else { return }
        legacy[index].liked.toggle()
        legacy[index].likes += legacy[index].liked ? 1 : -1
        session.bump(.light)
    }

    private func followComment(_ comment: L06Comment) {
        guard let index = legacy.firstIndex(where: { $0.id == comment.id }) else { return }
        legacy[index].follow = true
        let name = L06People.name(comment.who)
        session.toast("已关注 \(name.zh)", "Following \(name.en)")
    }

    private func deleteComment(_ comment: L06Comment) {
        stageAsk(CheinCopy(zh: "删除这条评论？", en: "Delete this comment?"), confirm: CheinCopy(zh: "删除", en: "Delete")) {
            guard let index = legacy.firstIndex(where: { $0.id == comment.id }) else { return }
            legacy[index].deleted = true
            session.toast("评论已删除", "Comment deleted")
        }
    }

    private func sendLegacyReply() {
        let text = replyDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            session.toast("请输入回复内容", "Enter a reply", haptic: .warning)
            return
        }
        guard let id = replyID, let index = legacy.firstIndex(where: { $0.id == id }) else { return }
        legacy[index].subs.append(L06Reply(name: L06People.name("me"), text: CheinCopy(zh: text, en: text)))
        replyDraft = ""
        replyID = nil
        session.toast("回复已发送", "Reply sent")
    }

    private func legacyAvatar() {
        let item = legacyPost
        var items = [L06MenuItem]()
        if !item.mine && !following {
            items.append(L06MenuItem("关注", "Follow") { open("login") })
        }
        items.append(L06MenuItem("访问个人主页", "View profile") {
            if item.mine { open("me") } else { open("friend-profile", context: ["person": item.authorID]) }
        })
        if !item.mine {
            items.append(L06MenuItem("发私信", "Send direct message") { open("im-chat", context: ["peer": item.authorID]) })
        }
        stageMenu(item.name, items: items)
    }

    // MARK: - Data

    private var post: DetailPost { makePost(defaultID: "th-a") }
    private var legacyPost: DetailPost { makePost(defaultID: "hub1") }

    private var viewerCount: Int { phase == "signed-out" ? legacyPost.images : post.images }
    private var viewerPaths: [String] { pictures(phase == "signed-out" ? legacyPost : post) }

    private func pictures(_ item: DetailPost) -> [String] {
        if let livePost, livePost.id == item.id { return Array(livePhotos.prefix(item.images)) }
        if let local = posts?.post(id: item.id) { return Array(local.photos.prefix(item.images)) }
        let all = L06PostPhoto.pictures(post: item.id, phase: phase)
        return Array(all.prefix(item.images))
    }

    private func makePost(defaultID: String) -> DetailPost {
        let id = postID.isEmpty ? defaultID : postID
        if let livePost, livePost.id == id { return livePost }
        var item = Self.catalog(id)
        if let local = posts?.post(id: id) {
            let label = local.topic.isEmpty ? local.place : local.topic
            item = DetailPost(id: id, authorID: "me", name: L06People.name("me"), verified: false,
                              topic: CheinCopy(zh: label, en: label), when: CheinCopy(zh: "刚刚", en: "Just now"),
                              text: CheinCopy(zh: local.text, en: local.text), images: local.photos.count,
                              likes: 0, comments: 0, reposts: 0, shares: 0, mine: true)
        }
        if let edited = posts?.edits[id] { item.text = CheinCopy(zh: edited, en: edited) }
        if phase == "long-value" { item.text = Self.longText }
        if phase == "no-media" { item.images = 0 }
        return item
    }

    /// QA-114: the Square read has no view count, so a live post hides the line instead of printing "— 次浏览".
    private var showsViewCount: Bool { livePost == nil }

    private var viewCount: String {
        // The Square read has no view count; a live post never shows the prototype's estimate.
        if livePost != nil { return "\u{2014}" }
        return postID.hasPrefix("np") ? "0" : countText(max(1200, max(post.likes, 1) * 28))
    }

    private func retryFromError() {
        guard !retrying else { return }
        retrying = true
        session.bump(.selection)
        if let liveID {
            Task { @MainActor in
                await loadLive(liveID)
                retrying = false
            }
            return
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(800))
            retrying = false
            let item = post
            likeCount = item.likes
            repostCount = item.reposts
            commentCount = item.comments
            replies = Self.replies(for: postID)
            phase = "normal"
            revealReplies()
        }
    }

    private func retryReplies() {
        guard !retrying else { return }
        retrying = true
        session.bump(.selection)
        if let liveID {
            Task { @MainActor in
                // Only the replies failed: the post stays while they are read again.
                await loadLive(liveID, keepShown: true)
                retrying = false
            }
            return
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(800))
            retrying = false
            appeared = false
            replies = Self.replies(for: postID)
            phase = "normal"
            revealReplies()
        }
    }

    private func revealReplies() {
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(60))
            appeared = true
        }
    }

    private func load() {
        phase = state
        let fallback = showsThreads ? "th-a" : "hub1"
        postID = context["post"].flatMap { $0.isEmpty ? nil : $0 } ?? context["id"] ?? fallback
        // A numeric post id with live data registered is a real Square post: read it, never the catalog.
        if state == "normal", L06Live.data != nil, let id = Int(postID), id > 0 {
            liveID = id
            phase = "loading"
            Task { @MainActor in await loadLive(id) }
            return
        }
        // Live: a catalog id (or no id) names a sample post, never a real one.
        if L06Live.data != nil, !postID.hasPrefix("np") {
            phase = "gone"
            return
        }
        if posts?.removed.contains(postID) == true ||
            (postID.hasPrefix("np") && (phase == "signed-out" || posts?.post(id: postID) == nil)) {
            phase = "gone"
            return
        }
        let item = post
        likeCount = item.likes
        repostCount = item.reposts
        commentCount = item.comments
        liked = false
        reposted = false
        following = false
        if phase == "comments-empty" || phase == "comments-error" {
            replies = []
        } else if showsThreads {
            replies = Self.replies(for: postID)
        }
        if phase == "signed-out" {
            legacy = Self.seed(postID == "th-a" ? "hub1" : postID)
        }
        revealReplies()
    }

    /// After 编辑 the page reads the post again, so it shows the saved text. The shown post stays while it reads.
    private func rereadAfterEdit() {
        guard let liveID else { return }
        Task { @MainActor in await loadLive(liveID, keepShown: true) }
    }

    // MARK: - Live data

    /// `keepShown` (pull to refresh): the post on screen stays after a failed read, with one line 刷新失败，请重试.
    private func loadLive(_ id: Int, keepShown: Bool = false) async {
        guard let data = L06Live.data else { return }
        let community = context["generation"] != "legacy"
        let result: L06LivePostRead = await data.postDetail(id: id, community: community)
        guard liveID == id else { return }
        switch result {
        case .failed(let failure):
            if keepShown, livePost != nil, failure == .network {
                session.toast("刷新失败，请重试", "Couldn't refresh. Try again", haptic: .warning)
                return
            }
            let next: String
            switch failure {
            case .missing: next = "missing"
            case .closed: next = "closed"
            case .signInRequired: next = "empty"
            case .network: next = "error"
            }
            liveGuest = failure == .signInRequired
            withAnimation(CheinMotion.push) { phase = next }
        case .loaded(let detail):
            let item: DetailPost = Self.makeLivePost(detail.post, postID: postID)
            let rows: [ThreadReply] = Self.liveReplies(detail.comments)
            livePost = item
            livePhotos = detail.post.photos
            liveGuest = !data.isSignedIn
            liveCommentsOpen = detail.post.canComment && detail.post.commentsOpen
            likeCount = item.likes
            repostCount = item.reposts
            commentCount = item.comments
            liked = detail.post.liked
            reposted = false
            let extras: L06LivePostExtras? = extraData?.postExtras(id: id)
            liveExtras = extras
            bookmarked = extras?.bookmarked ?? false
            following = extras?.followsAuthor ?? false
            // A pull keeps the replies in place; a first read reveals them.
            if !keepShown { appeared = false }
            replies = rows
            replyPageToken += 1
            replyPageLoading = false
            replyPageFailed = false
            replyNextPage = Self.firstNextPage(total: detail.post.comments, firstPage: detail.comments.count)
            // The reply being answered is kept by its id; if a read dropped it, nothing is chosen.
            if let replyTarget, !rows.contains(where: { $0.id == replyTarget }) { self.replyTarget = nil }
            let next: String
            if detail.commentsFailed && rows.isEmpty {
                next = "comments-error"
            } else if rows.isEmpty {
                next = "comments-empty"
            } else {
                next = "normal"
            }
            withAnimation(CheinMotion.push) { phase = next }
            revealReplies()
        }
    }

    private static func makeLivePost(_ post: L06LivePost, postID: String) -> DetailPost {
        let raw: String = post.authorName.trimmingCharacters(in: .whitespacesAndNewlines)
        let name: CheinCopy = raw.isEmpty ? CheinCopy(zh: "城瘾玩家", en: "Chein player") : CheinCopy(zh: raw, en: raw)
        let author: String = post.mine ? "me" : "u\(post.authorID)"
        return DetailPost(id: postID, authorID: author, name: name, verified: post.verified,
                          topic: CheinCopy(zh: post.topic, en: post.topic), when: CheinPostTime.label(post.when),
                          text: CheinCopy(zh: post.body, en: post.body), images: post.photos.count,
                          likes: post.likes ?? 0, comments: post.comments ?? 0, reposts: post.reposts ?? 0, shares: 0, mine: post.mine)
    }

    /// An answer to a comment (`parentId`, `rootId`) is kept as its own data on the comment's row (`answers`, oldest first)
    /// and drawn the way the approved page draws one (threads.js `replyOf`): a `↳ 名字：…` line under the comment's text.
    /// `text` stays the comment's own words. An answer whose comment is not on the page is a row of its own.
    static func liveReplies(_ comments: [L06LiveComment], startingAt start: Int = 0) -> [ThreadReply] {
        let shown: Set<Int> = Set(comments.filter { $0.parentID == nil }.map(\.id))
        var answers: [Int: [L06LiveComment]] = [:]
        var rowsOnly: [L06LiveComment] = []
        for comment in comments {
            if comment.parentID != nil, let root = comment.rootID ?? comment.parentID, shown.contains(root) {
                answers[root, default: []].append(comment)
            } else {
                rowsOnly.append(comment)
            }
        }
        var rows: [ThreadReply] = []
        for (offset, comment) in rowsOnly.enumerated() {
            let who: CheinCopy = liveName(comment.authorName)
            let own: [ThreadAnswer] = (answers[comment.id] ?? []).sorted { $0.id < $1.id }.map { answer in
                ThreadAnswer(id: "live-c\(answer.id)", commentID: answer.id, authorID: "u\(answer.authorID)",
                             who: liveName(answer.authorName), text: CheinCopy(zh: answer.body, en: answer.body),
                             visible: answer.visible, mine: answer.mine, deletable: answer.deletable)
            }
            rows.append(ThreadReply(id: "live-c\(comment.id)", who: who, when: CheinPostTime.label(comment.when),
                                    text: CheinCopy(zh: comment.body, en: comment.body), likes: comment.likes ?? 0,
                                    liked: comment.liked, authorID: "u\(comment.authorID)",
                                    age: (start + offset + 1) * 600, commentID: comment.id, visible: comment.visible, answers: own,
                                    mine: comment.mine, deletable: comment.deletable))
        }
        return rows
    }

    private static func liveName(_ raw: String) -> CheinCopy {
        let name: String = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? CheinCopy(zh: "城瘾玩家", en: "Chein player") : CheinCopy(zh: name, en: name)
    }

    private var postTarget: CheinReportTarget? {
        guard livePost != nil, let liveID, liveID > 0 else { return nil }
        return .post(id: liveID)
    }

    private static func commentTarget(_ reply: ThreadReply) -> CheinReportTarget? {
        guard reply.id.hasPrefix("live-c"), let id = Int(reply.id.dropFirst(6)), id > 0 else { return nil }
        return .comment(id: id)
    }

    /// Live author ids are "u<memberID>".
    private static func memberID(_ authorID: String) -> Int? {
        guard authorID.hasPrefix("u"), let id = Int(authorID.dropFirst()), id > 0 else { return nil }
        return id
    }

    /// A guest reads a live post; what needs an account opens sign-in, as on the signed-out page.
    private func asksSignIn() -> Bool {
        guard livePost != nil, L06Live.data?.isSignedIn == false else { return false }
        open("login")
        return true
    }

    private func report(_ target: CheinReportTarget?) {
        if asksSignIn() { return }
        session.report(target: target)
    }

    private func blockAuthor() {
        if asksSignIn() { return }
        guard let safety = CheinSafety.data else {
            if CheinData.samplesAllowed {
                session.toast("已屏蔽", "Blocked")
            } else {
                session.toast("这里暂时还不能屏蔽", "Blocking isn't available here yet", haptic: .warning)
            }
            return
        }
        guard let item = livePost, let member = Self.memberID(item.authorID) else {
            session.toast("这里暂时还不能屏蔽", "Blocking isn't available here yet", haptic: .warning)
            return
        }
        stageAsk(CheinCopy(zh: "屏蔽 \(item.name.zh)？", en: "Block \(item.name.en)?"),
                 message: CheinCopy(zh: "屏蔽后不再显示 TA 的帖文和评论，TA 也不能给你发消息。", en: "You won't see their posts or comments, and they can't message you."),
                 confirm: CheinCopy(zh: "屏蔽", en: "Block")) {
            Task { @MainActor in
                let result = await safety.block(memberID: member, name: item.name.zh)
                guard result == .done else {
                    let text = CheinSafety.failureText(result)
                    session.toast(text.zh, text.en, haptic: .warning)
                    return
                }
                session.toast("已屏蔽，不再显示 TA 的内容", "Blocked. Their posts are hidden.", haptic: .warning)
                withAnimation(CheinMotion.push) { phase = "gone" }
            }
        }
    }

    // MARK: live writes (MP 广场: like, comment, delete); the page changes only after the server confirms

    private func likeLive(_ id: Int) {
        if asksSignIn() { return }
        // A tap while a write of this post runs sends nothing and says nothing.
        guard !sending else { return }
        guard let community else {
            session.toast("暂时无法点赞", "Liking isn't available right now", haptic: .warning)
            return
        }
        let next = !liked
        sending = true
        Task { @MainActor in
            let result = await community.setLike(postID: id, liked: next)
            sending = false
            guard liveID == id else { return }
            guard result == .done else {
                let text = CheinSafety.failureText(result)
                session.toast(text.zh, text.en, haptic: .warning)
                // all-in 6 reasons: no answer, the like may be in. The post is read again, as after a comment or a
                // comment like without one, so the heart and its count show the server's state.
                if result == .unconfirmed { await loadLive(id, keepShown: true) }
                return
            }
            liked = next
            likeCount = max(0, likeCount + (next ? 1 : -1))
            if next { likeTick += 1 }
            session.bump(next ? .light : .selection)
        }
    }

    /// One request per tap: a tap while it runs sends nothing. No answer is not confirmed: the text stays, the thread is
    /// read again (a comment that arrived shows), and the writer holds this post until it is settled, so a second tap
    /// sends no second comment.
    private func commentLive(_ id: Int, text: String) {
        guard !sending else { return }
        guard let community else {
            session.toast("暂时无法评论", "Commenting isn't available right now", haptic: .warning)
            return
        }
        sending = true
        Task { @MainActor in
            let result = await community.comment(postID: id, text: text)
            sending = false
            guard liveID == id else { return }
            guard result == .done else {
                let failure = CheinSafety.failureText(result)
                session.toast(failure.zh, failure.en, haptic: .warning)
                if result == .unconfirmed { await loadLive(id, keepShown: true) }
                return
            }
            draft = ""
            session.toast("已回复", "Replied")
            // The comment is in: a failed re-read keeps the post on screen (with 刷新失败), never the full-page error.
            await loadLive(id, keepShown: true)
        }
    }

    /// An answer to a live comment, with the comment as `parentId`. The text stays in the field until the server has
    /// answered and after a failure; after `.done` the post and its comments are read again, so the counts are the server's.
    private func replyLive(_ id: Int, to reply: ThreadReply, text: String) {
        if asksSignIn() { return }
        guard let commentID = reply.commentID, offersCommentReply(reply) else { return }
        guard let community, !sending else {
            if !sending { session.toast("暂时无法评论", "Commenting isn't available right now", haptic: .warning) }
            return
        }
        sending = true
        Task { @MainActor in
            let answer: CheinSafetyResult? = await commentWrites.reply(community, postID: id, commentID: commentID, text: text)
            sending = false
            guard !Task.isCancelled, liveID == id, let result = answer else { return }
            guard result == .done else {
                let failure = CheinSafety.failureText(result)
                session.toast(failure.zh, failure.en, haptic: .warning)
                return
            }
            draft = L06CommentWrites.draft(after: result, typed: draft)
            withAnimation(CheinMotion.glass) { replyTarget = nil }
            session.toast("回复已发送", "Reply sent")
            await loadLive(id, keepShown: true)
        }
    }

    /// The post-detail writes beyond `CheinCommunityData` (bookmark, follow), when the host offers them.
    private var extraData: (any L06PostExtraData)? {
        L06Live.data as? any L06PostExtraData
    }

    /// The follow badge on a live post: someone else's post whose read told the follow state, with a host that sends it.
    private var liveFollowShown: Bool {
        guard let item = livePost, !item.mine, Self.memberID(item.authorID) != nil else { return false }
        return extraData != nil && liveExtras?.followsAuthor != nil
    }

    /// 收藏 / 取消收藏 on a live community post (MP square/detail `favoriteClick`); an old-square post has none.
    private var liveBookmarkItem: L06MenuItem? {
        guard livePost != nil, liveExtras?.bookmarked != nil, extraData != nil else { return nil }
        if bookmarked {
            return L06MenuItem("取消收藏", "Remove from saved", action: { bookmarkLive() })
        }
        return L06MenuItem("收藏", "Save", action: { bookmarkLive() })
    }

    /// One request per tap; the star changes only after `.done`. No answer reads the post again, so the state shown is
    /// the server's; a refusal keeps the server's sentence (Chinese page only).
    private func bookmarkLive() {
        if asksSignIn() { return }
        guard !bookmarking, let id = liveID, let writer = extraData else { return }
        let next = !bookmarked
        bookmarking = true
        Task { @MainActor in
            let result: CheinSafetyResult = await writer.setBookmark(postID: id, on: next)
            bookmarking = false
            guard liveID == id else { return }
            guard result == .done else {
                let text = CheinSafety.failureText(result)
                session.toast(text.zh, text.en, haptic: .warning)
                if result == .unconfirmed { await loadLive(id, keepShown: true) }
                return
            }
            bookmarked = next
            if next {
                session.toast("已收藏，可在「我的收藏」查看", "Saved. Find it in My Saved")
            } else {
                session.toast("已取消收藏", "Removed from saved", haptic: .selection)
            }
        }
    }

    /// The badge on the author's face sends the follow (MP square/detail follow); it turns only after `.done`.
    private func followLive() {
        if asksSignIn() { return }
        guard !followBusy, let id = liveID, let item = livePost, let member = Self.memberID(item.authorID),
              let writer = extraData else { return }
        let next = !following
        followBusy = true
        Task { @MainActor in
            let result: CheinSafetyResult = await writer.setFollow(memberID: member, on: next)
            followBusy = false
            guard liveID == id else { return }
            guard result == .done else {
                let text = CheinSafety.failureText(result)
                session.toast(text.zh, text.en, haptic: .warning)
                if result == .unconfirmed { await loadLive(id, keepShown: true) }
                return
            }
            following = next
            session.toast(next ? "已关注" : "已取消关注", next ? "Following" : "Unfollowed", haptic: next ? .success : .selection)
        }
    }

    /// `T.playCard` for the theme a live post names: the header (the theme's cover, 主题 and its title) opens the theme
    /// (MP square/detail `goSportTopic`), and the action row below it. 试玩 (MP `goPlay`) opens the same theme page: the
    /// app starts a play only there, where the sign-in, ticket and start rules of that theme are read. 看看模板 has no
    /// live target for a theme id: not drawn.
    private func livePlayCard(topicID: Int) -> some View {
        let title: CheinCopy = liveExtras?.topicTitle.map { CheinCopy(zh: $0, en: $0) } ?? CheinCopy(zh: "查看主题", en: "View theme")
        return VStack(spacing: 0) {
            livePlayHeader(topicID: topicID, title: title)
            Rectangle()
                .fill(CheinPaper.line)
                .frame(height: 0.5)
                .accessibilityHidden(true)
            HStack(spacing: 0) {
                livePlayAction(CheinCopy(zh: "试玩", en: "Try it"), primary: false) {
                    session.go("topic-detail", context: ["topic": String(topicID)], zoom: true)
                }
                if offersRemix {
                    Rectangle()
                        .fill(CheinPaper.line)
                        .frame(width: 0.5)
                        .accessibilityHidden(true)
                    livePlayAction(CheinCopy(zh: "改编", en: "Remix"), primary: true) { remixLive(topicID) }
                        .disabled(remixing)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .background(CheinColor.textPrimary.opacity(0.05))
        .clipShape(CheinRadius.continuous(CheinRadius.s))
        .overlay { CheinRadius.continuous(CheinRadius.s).strokeBorder(CheinPaper.line, lineWidth: 0.5) }
        .padding(.top, CheinRadius.s - 2)
    }

    private var remixer: (any L06PostTemplateRemix)? {
        guard livePost != nil else { return nil }
        return community as? any L06PostTemplateRemix
    }

    /// 改编 only on a template post, and only while the app can send the copy.
    private var offersRemix: Bool {
        guard liveExtras?.isTopicTemplate == true, let writer = remixer else { return false }
        return writer.remixesTemplates
    }

    /// 改编: one copy per tap while none is on its way; the editor opens on the server's draft only.
    private func remixLive(_ topicID: Int) {
        if asksSignIn() { return }
        guard !remixing, let id = liveID, let writer = remixer else { return }
        remixing = true
        Task { @MainActor in
            let result: L06TemplateRemixResult = await writer.remixTemplate(topicID: topicID)
            remixing = false
            guard liveID == id else { return }
            switch L06TemplateRemixStep.of(result) {
            case .open(let params): session.go("publish-topic", context: params)
            case .signIn: open("login")
            case .say(let line): session.toast(line, haptic: .warning)
            case .wait: break
            }
        }
    }

    /// One button of the play card's action row (`.th2-play-acts`); the primary one is bold, as 改编 in the approved page.
    private func livePlayAction(_ title: CheinCopy, primary: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            L06Label(title, style: .footnote, weight: primary ? .bold : .semibold, alignment: .center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinRadius.xs / 2)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(L06ChannelViewsPressStyle())
    }

    private func livePlayHeader(topicID: Int, title: CheinCopy) -> some View {
        Button {
            session.go("topic-detail", context: ["topic": String(topicID)], zoom: true)
        } label: {
            HStack(alignment: .top, spacing: CheinRadius.s - 2) {
                CheinRemotePicture(url: liveExtras?.topicCover.flatMap { L06PostPhoto.remoteURL($0) }, symbol: "map",
                                   fill: CheinPaper.well, ink: CheinPaper.ink2)
                    .frame(width: CheinHit.minimum + CheinRadius.s, height: CheinHit.minimum + CheinRadius.s)
                    .clipShape(CheinRadius.continuous(CheinRadius.xs))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                    L06Label(CheinCopy(zh: "主题", en: "Theme"), style: .caption, weight: .semibold, color: CheinColor.accent)
                    L06Label(title, style: .subhead, weight: .semibold)
                }
                Spacer(minLength: 0)
            }
            .padding(CheinRadius.s - 2)
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(L06ChannelViewsPressStyle())
        .accessibilityLabel(Text(CheinCopy(zh: "主题：\(title.zh)", en: "Theme: \(title.en)").text(lang)))
        .accessibilityAddTraits(.isLink)
    }

    /// A live comment's heart: the new state at once, taken back with the page's failure line if the server says no.
    /// While one is on its way, a second tap on the same heart does nothing.
    private func likeLiveComment(_ reply: ThreadReply) {
        if asksSignIn() { return }
        guard let postID = liveID, let commentID = reply.commentID, offersCommentLike(reply), let community else { return }
        guard !commentWrites.isLiking(commentID) else { return }
        let next = !reply.liked
        let before = (liked: reply.liked, likes: reply.likes)
        let rowID = reply.id
        session.bump(next ? .light : .selection)
        Task { @MainActor in
            let answer: CheinSafetyResult? = await commentWrites.like(community, postID: postID, commentID: commentID, liked: next,
                show: { setCommentLike(rowID, liked: next, likes: max(0, before.likes + (next ? 1 : -1))) },
                undo: {
                    // Only the state this tap showed is taken back; a read in between already has the server's.
                    guard liveID == postID, let row = replies.first(where: { $0.id == rowID }), row.liked == next else { return }
                    setCommentLike(rowID, liked: before.liked, likes: before.likes)
                })
            guard !Task.isCancelled, liveID == postID, let result = answer, result != .done else { return }
            let text = CheinSafety.failureText(result)
            session.toast(text.zh, text.en, haptic: .warning)
            // No answer: the like may be in. The post is read again, as after a comment without one, so the heart
            // shows the server's state instead of the state from before the tap.
            if result == .unconfirmed { await loadLive(postID, keepShown: true) }
        }
    }

    private func setCommentLike(_ id: String, liked value: Bool, likes: Int) {
        guard let index = replies.firstIndex(where: { $0.id == id }) else { return }
        replies[index].liked = value
        replies[index].likes = likes
        if value { replies[index].tick += 1 }
    }

    private func deleteLive(_ id: Int) {
        guard let community else { return }
        // One delete at a time: a second confirm while the first waits sends nothing.
        guard !deletingPost else { return }
        deletingPost = true
        Task { @MainActor in
            let result = await community.delete(postID: id)
            deletingPost = false
            guard liveID == id else { return }
            guard result == .done else {
                let text = CheinSafety.failureText(result)
                session.toast(text.zh, text.en, haptic: .warning)
                return
            }
            posts?.remove(id: "live-\(id)")
            session.toast(L06PostComposeRules.deletedToast.zh, L06PostComposeRules.deletedToast.en)
            if session.canGoBack { session.back() } else { withAnimation(CheinMotion.push) { phase = "missing" } }
        }
    }

    /// The community writer: the registered one, or in a DEBUG `@live` picture state the scripted sample.
    private var community: (any CheinCommunityData)? {
        #if DEBUG
        if let sample = L06Live.sample as? any CheinCommunityData { return sample }
        #endif
        return CheinCommunity.data
    }

    /// The old screen's conditions for a comment's heart and reply (`SquareDetailView` comment row): a community post,
    /// not legacy; a comment the server shows; the viewer's v1 writer approved. A guest sees both and gets sign-in.
    private func offersCommentLike(_ reply: ThreadReply) -> Bool { commentOffer(reply).like }

    /// The heart's conditions plus the post's `viewerCanComment`, a comment policy that is not OFF and a published post.
    private func offersCommentReply(_ reply: ThreadReply) -> Bool { commentOffer(reply).reply }

    private func commentOffer(_ reply: ThreadReply) -> L06CommentWrites.Offer {
        L06CommentWrites.offer(live: livePost != nil, legacy: context["generation"] == "legacy", commentID: reply.commentID,
                               visible: reply.visible, guest: liveGuest, writer: community?.sendsCommentActions == true,
                               commentsOpen: liveCommentsOpen)
    }

    /// Reposts and follows on a live post are not wired to a write: their entries are hidden.
    private func liveInteractionBlocked() -> Bool {
        guard livePost != nil else { return false }
        session.toast("暂时无法在这里互动", "You can't interact with this post here yet", haptic: .warning)
        return true
    }

    private func setSort(newest: Bool) {
        withAnimation(CheinMotion.push) { sortNewest = newest }
        if newest {
            session.toast("按最新排序", "Sorted by newest", haptic: .selection)
        } else {
            session.toast("按最相关排序", "Sorted by most relevant", haptic: .selection)
        }
    }

    private func like(force: Bool) {
        if force && liked { return }
        if let liveID, livePost != nil {
            likeLive(liveID)
            return
        }
        liked.toggle()
        likeCount = max(0, likeCount + (liked ? 1 : -1))
        if liked { likeTick += 1 }
        session.bump(liked ? .light : .selection)
    }

    private func likeReply(_ id: String) {
        guard let index = replies.firstIndex(where: { $0.id == id }) else { return }
        if livePost != nil {
            likeLiveComment(replies[index])
            return
        }
        replies[index].liked.toggle()
        replies[index].likes = max(0, replies[index].likes + (replies[index].liked ? 1 : -1))
        if replies[index].liked { replies[index].tick += 1 }
        session.bump(replies[index].liked ? .light : .selection)
    }

    private func target(_ reply: ThreadReply) {
        if livePost != nil {
            if asksSignIn() { return }
            guard offersCommentReply(reply) else { return }
        }
        withAnimation(CheinMotion.glass) { replyTarget = reply.id }
        writing = true
        session.bump(.selection)
    }

    private func repost() {
        if liveInteractionBlocked() { return }
        if reposted {
            reposted = false
            repostCount = max(0, repostCount - 1)
            session.toast("已取消转发", "Repost canceled", haptic: .selection)
            return
        }
        reposted = true
        repostCount += 1
        repostTick += 1
        stageMenu(nil, items: [
            L06MenuItem("转发", "Repost") { session.toast("已转发", "Reposted") },
            L06MenuItem("引用", "Quote") { open("post-compose") }
        ])
    }

    private func toggleFollow() {
        if livePost != nil {
            followLive()
            return
        }
        following.toggle()
        session.toast(following ? "已关注" : "已取消关注", following ? "Following" : "Unfollowed", haptic: following ? .success : .selection)
    }

    private func sendReply() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        if let liveID, livePost != nil, replyTarget == nil {
            commentLive(liveID, text: text)
            return
        }
        if let liveID, livePost != nil, let id = replyTarget, let reply = replies.first(where: { $0.id == id }) {
            replyLive(liveID, to: reply, text: text)
            return
        }
        if liveInteractionBlocked() { return }
        if let id = replyTarget, let index = replies.firstIndex(where: { $0.id == id }) {
            let me = L06People.name("me")
            withAnimation(CheinMotion.push) {
                replies[index].answers.append(ThreadAnswer(id: UUID().uuidString, authorID: "me", who: me, text: CheinCopy(zh: text, en: text)))
                replyTarget = nil
            }
            draft = ""
            session.toast("回复已发送", "Reply sent")
            return
        }
        withAnimation(CheinMotion.push) {
            replies.insert(ThreadReply(id: UUID().uuidString, who: L06People.name("me"), when: CheinCopy(zh: "刚刚", en: "Just now"), text: CheinCopy(zh: text, en: text), likes: 0, liked: false, authorID: "me"), at: 0)
            commentCount += 1
            if phase == "comments-empty" || phase == "comments-error" { phase = "normal" }
        }
        appeared = true
        draft = ""
        session.toast("已回复", "Replied")
    }

    private func deleteReply(_ reply: ThreadReply) {
        guard let index = replies.firstIndex(where: { $0.id == reply.id }) else { return }
        let removed = replies[index]
        withAnimation(CheinMotion.push) {
            replies.remove(at: index)
            commentCount = max(0, commentCount - 1)
            if replyTarget == reply.id { replyTarget = nil }
        }
        session.offerUndo(CheinCopy(zh: "回复已删除", en: "Reply deleted")) {
            withAnimation(CheinMotion.push) {
                replies.insert(removed, at: min(index, replies.count))
                commentCount += 1
            }
        }
    }

    /// The page's one ⋯ (threads.js: in the bar only). It holds the whole post menu: own post 编辑 / 分享 / 复制链接 /
    /// 删除; someone else's 保存 / 复制链接 / 不感兴趣 / 屏蔽 / 举报 (samples), live 复制链接 / 屏蔽 / 举报. No entry twice.
    private func navMore() {
        if post.mine {
            let deleteItem: L06MenuItem = L06MenuItem("删除", "Delete", destructive: true) {
                if let liveID, livePost != nil {
                    stageAsk(CheinCopy(zh: "删除这条帖文？", en: "Delete this post?"), message: CheinCopy(zh: "删除后无法恢复，评论和点赞也会一起清除。", en: "This can't be undone. Comments and likes will be cleared too."), confirm: CheinCopy(zh: "删除", en: "Delete")) {
                        deleteLive(liveID)
                    }
                    return
                }
                stageAsk(CheinCopy(zh: "删除这条帖文？", en: "Delete this post?"), message: CheinCopy(zh: "删除后无法恢复，评论和点赞也会一起清除。", en: "This can't be undone. Comments and likes will be cleared too."), confirm: CheinCopy(zh: "删除", en: "Delete")) {
                    posts?.remove(id: postID)
                    session.toast(L06PostComposeRules.deletedToast.zh, L06PostComposeRules.deletedToast.en)
                    withAnimation(CheinMotion.push) { phase = "empty" }
                }
            }
            stageMenu(nil, items: [
                L06MenuItem("编辑", "Edit") { open("post-compose", context: ["edit": postID]) },
                canShare ? L06MenuItem("分享", "Share", action: { stageShare() }) : nil,
                liveBookmarkItem,
                session.copyLinkItem,
                offersPostDelete ? deleteItem : nil
            ].compactMap { $0 })
            return
        }
        if livePost != nil {
            stageMenu(nil, items: [
                liveBookmarkItem,
                session.copyLinkItem,
                L06MenuItem("屏蔽", "Block") { blockAuthor() },
                L06MenuItem("举报", "Report", destructive: true) { report(postTarget) }
            ].compactMap { $0 })
            return
        }
        stageMenu(nil, items: [
            CheinData.samplesAllowed ? L06MenuItem("保存", "Save", action: { session.toast("已保存", "Saved") }) : nil,
            session.copyLinkItem,
            CheinData.samplesAllowed ? L06MenuItem("不感兴趣", "Not interested", action: { session.toast("将减少此类内容", "You'll see less of this") }) : nil,
            L06MenuItem("屏蔽", "Block") { blockAuthor() },
            L06MenuItem("举报", "Report", destructive: true) { report(postTarget) }
        ].compactMap { $0 })
    }

    /// 删除 of one's own post. A live old-square post (`generation=legacy`) has none: `CheinCommunityData.delete` reads
    /// and deletes the versioned community post with that id, so for an old-square post it could only fail, and the old
    /// square's own `api/creativesquare/delete` is not admitted in Release.
    private var offersPostDelete: Bool {
        livePost == nil || context["generation"] != "legacy"
    }

    /// The viewer's ⋯ items. The viewer shows them itself, on the cover.
    private func viewerMore() -> [L06MenuItem] {
        [
            CheinData.samplesAllowed ? L06MenuItem("保存图片", "Save image", action: { session.toast("已保存到相册", "Saved to Photos") }) : nil,
            CheinData.samplesAllowed ? L06MenuItem("识别图中二维码", "Scan QR code in image", action: { session.toast("未识别到二维码", "No QR code detected", haptic: .warning) }) : nil,
            post.mine ? nil : L06MenuItem("举报", "Report") {
                afterViewer = { report(postTarget) }
                closeViewer()
            }
        ].compactMap { $0 }
    }

    /// The viewer has faded out: the cover goes without a second animation.
    private func closeViewer() {
        var instant = Transaction()
        instant.disablesAnimations = true
        withTransaction(instant) { showViewer = false }
    }

    private func runAfterViewer() {
        let next = afterViewer
        afterViewer = nil
        next?()
    }

    private func openProfile(_ item: DetailPost) {
        openProfileID(item.authorID)
    }

    private func openProfileID(_ id: String) {
        if livePost != nil {
            // QA-510: the writer's own post ("me") opens their page like anyone's, with a back; the 我的 tab dropped the
            // typed reply.
            if let member = id == "me" ? L06Live.data?.accountID : Self.memberID(id) { open("member-profile", context: ["id": String(member)]) }
            return
        }
        if id == "me" { open("me"); return }
        open("friend-profile", context: ["person": id])
    }

    private func open(_ id: String, context: [String: String]? = nil) {
        if id == "me", let rootTab { rootTab("me", nil, nil); return }
        if CheinLink.to(id) == "post-compose" {
            session.bump(.selection)
            // 编辑 / 引用 are menu rows: the editor sheet waits until that menu has left the screen (QA-575).
            if CheinSystemPopupGate.isBusy {
                Task { @MainActor in
                    await CheinSystemPopupGate.closed()
                    editor = L06EditorRequest(params: context ?? [:])
                }
                return
            }
            editor = L06EditorRequest(params: context ?? [:])
            return
        }
        session.go(CheinLink.to(id), context: context)
    }

    private func countText(_ n: Int) -> String {
        if n >= 10_000 {
            let wan = (Double(n) / 1_000).rounded() / 10
            if lang == .en {
                let value = wan * 10_000
                if value >= 1_000_000 {
                    let millions = value / 1_000_000
                    return trimmed(millions, digits: millions >= 10 ? 0 : 1) + "M"
                }
                let thousands = value / 1_000
                return trimmed(thousands, digits: thousands >= 100 ? 0 : 1) + "K"
            }
            return trimmed(wan, digits: 1) + "万"
        }
        if n >= 1_000 {
            let formatter = NumberFormatter()
            formatter.numberStyle = .decimal
            formatter.locale = Locale(identifier: "en_US")
            return formatter.string(from: NSNumber(value: n)) ?? "\(n)"
        }
        return "\(n)"
    }

    private func trimmed(_ value: Double, digits: Int) -> String {
        let text = String(format: "%.\(digits)f", value)
        return text.hasSuffix(".0") ? String(text.dropLast(2)) : text
    }

    private static func catalog(_ id: String) -> DetailPost {
        switch id {
        case "p1":
            return DetailPost(id: "p1", authorID: "me", name: L06People.name("me"), verified: false, topic: CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club"), when: CheinCopy(zh: "2小时", en: "2 h"), text: CheinCopy(zh: "昨晚的外滩夜行路线太好玩了，第三个线索在老码头。", en: "Last night's Bund Night Walk route was so much fun. The third clue was at Old Dock."), images: 1, likes: 23, comments: 5, reposts: 4, shares: 3, mine: true)
        case "p2":
            return DetailPost(id: "p2", authorID: "you", name: L06People.name("you"), verified: false, topic: CheinCopy(zh: "苏州河摄影社", en: "Suzhou Creek Photo Club"), when: CheinCopy(zh: "昨天", en: "Yesterday"), text: CheinCopy(zh: "胶片计划第二站，光线刚刚好。", en: "Film plan stop 2, the light is just right."), images: 3, likes: 41, comments: 9, reposts: 7, shares: 5, mine: false)
        case "hub1":
            return DetailPost(id: "hub1", authorID: "hub", name: L06People.name("hub"), verified: false, topic: CheinCopy(zh: "城市漫游", en: "City Roam"), when: CheinCopy(zh: "405天前", en: "405 days ago"), text: CheinCopy(zh: "发现小程序的“路线智能规划”太懂上海了！输入外滩、豫园两个目的地，自动生成“老城厢逛吃 + 外滩夜景”一日游路线，还标了豫园里必吃的南翔小笼窗口，懒人直接抄作业～", en: "Found the mini-program's “smart route planning” gets Shanghai so well! Enter the Bund and Yu Garden, and it builds a one-day “Old City eats + Bund night view” route, even marking the must-try Nanxiang soup dumpling window in Yu Garden. Lazy folks, just copy it~"), images: 1, likes: 0, comments: 2, reposts: 0, shares: 0, mine: false)
        default:
            return DetailPost(id: "th-a", authorID: "hub", name: CheinCopy(zh: "chein.official", en: "chein.official"), verified: true, topic: CheinCopy(zh: "城市夜行", en: "City night walk"), when: CheinCopy(zh: "23小时", en: "23 h"), text: CheinCopy(zh: "外滩夜行本周更新：第 3 站换到老码头，夜里江面的灯最好看。你还记得第一次走这条线是哪天吗？", en: "Bund Night Walk update this week: stop 3 moves to Old Dock, where the river lights look best at night. Remember what day you first walked this route?"), images: 3, likes: 2935, comments: 50, reposts: 136, shares: 476, mine: false)
        }
    }

    private static func replies(for id: String) -> [ThreadReply] {
        if id.hasPrefix("np") { return [] }
        if id == "p1" || id == "p2" {
            return seed(id).filter { !$0.deleted }.enumerated().map { offset, comment in
                let answers: [ThreadAnswer] = comment.subs.map { sub in
                    ThreadAnswer(id: "\(comment.id)-\(sub.id)", authorID: "", who: sub.name, text: sub.text)
                }
                return ThreadReply(id: comment.id, who: comment.who == "me" ? L06People.name("me") : L06People.name(comment.who), when: CheinCopy(zh: comment.time.zh.split(separator: " ").last.map(String.init) ?? comment.time.zh, en: comment.time.en.split(separator: " ").last.map(String.init) ?? comment.time.en), text: comment.text, likes: comment.likes, liked: comment.liked, authorID: comment.who, age: (offset + 1) * 600, face: L06PostPhoto.replyFace(comment.who, index: offset), answers: answers)
            }
        }
        return [
            ThreadReply(id: "r1", who: CheinCopy(zh: "lemira_88", en: "lemira_88"), when: CheinCopy(zh: "2小时", en: "2 h"), text: CheinCopy(zh: "每年都想来一次，这条线越走越喜欢 ❤️", en: "Want to come every year. I love this route more the further I go ❤️"), likes: 12, liked: false, authorID: "lin", age: 120, face: "member/memoji-1.webp"),
            ThreadReply(id: "r2", who: CheinCopy(zh: "parkera16", en: "parkera16"), when: CheinCopy(zh: "3小时", en: "3 h"), text: CheinCopy(zh: "Wow these are amazing", en: "Wow these are amazing"), likes: 4, liked: false, authorID: "you", age: 180, face: "member/memoji-3.webp"),
            ThreadReply(id: "r3", who: CheinCopy(zh: "matt.ong", en: "matt.ong"), when: CheinCopy(zh: "5小时", en: "5 h"), text: CheinCopy(zh: "第三张是哪里拍的？", en: "Where was the third photo taken?"), likes: 1, liked: false, authorID: "bei", age: 300, face: "member/memoji-2.webp")
        ]
    }

    private static func seed(_ id: String) -> [L06Comment] {
        [
            L06Comment(id: id + "c1", who: "lin", text: CheinCopy(zh: "今天沿着街区找到了一处新的城市细节。", en: "Found a new city detail along the neighborhood today."), time: CheinCopy(zh: "08-05 10:00", en: "08-05 10:00"), likes: 3, liked: false, follow: false, deleted: false, subs: []),
            L06Comment(id: id + "c2", who: "you", text: CheinCopy(zh: "收藏了，周末就去抄作业 🥟", en: "Saved. Going this weekend to copy the homework 🥟"), time: CheinCopy(zh: "08-06 21:13", en: "08-06 21:13"), likes: 12, liked: true, follow: true, deleted: false, subs: [L06Reply(name: L06People.name("hub"), text: CheinCopy(zh: "记得避开周末中午排队高峰～", en: "Avoid the weekend lunch rush~"))]),
            L06Comment(id: id + "c3", who: "me", text: CheinCopy(zh: "小笼窗口在九曲桥边上，排队 20 分钟左右。", en: "The xiaolongbao window is by Nine-Turn Bridge; expect about a 20-minute wait."), time: CheinCopy(zh: "昨天 18:20", en: "Yesterday 18:20"), likes: 1, liked: false, follow: false, deleted: false, subs: []),
            L06Comment(id: id + "c4", who: "lin", text: CheinCopy(zh: "", en: ""), time: CheinCopy(zh: "", en: ""), likes: 0, liked: false, follow: false, deleted: true, subs: [])
        ]
    }

    private static let longText = CheinCopy(
        zh: "周六跟着「苏州河胶片计划」走了一整天，记录一下。\n\n第一站四行仓库：西墙的弹孔在下午三点的斜光里特别清楚，建议 400 度的胶卷，光圈 f/8，站在河对岸往回拍。\n\n第二站沿河往西走到 M50，老厂房和涂鸦很多，路线里标的那家咖啡馆二楼窗边能看到河。\n\n第三站长寿路桥，日落时分桥下的倒影绝了。\n\n终点天已经黑了，河边的灯一盏盏亮起来。最后打卡拿到了限定印章，下次想试试夜间版本！",
        en: "I spent all Saturday walking the Suzhou Creek Film Project route.\n\nAt 3 pm, slanting light picked out the bullet holes on Sihang Warehouse’s west wall. Try ISO 400 at f/8 from across the creek.\n\nWest to M50 for old factories and graffiti. The café on the map has a creek view from its second-floor window.\n\nThe reflections under Changshou Road Bridge were stunning at sunset.\n\nBy dark the riverside lights came on one by one. I checked in for my limited-edition stamp. I’d love to try the night walk next!"
    )
}

/// One opening of the post editor sheet (`PostDetailView.editor`).
struct L06EditorRequest: Identifiable {
    let id = UUID()
    let params: [String: String]
}

/// A live post's share: the feed's rule (name from the text, else the author; text up to 80 characters; the post's own
/// link only while a share base is set). nil when there is neither text nor a link.
struct L06PostShare: Equatable {
    let name: String
    let text: String
    let link: String?

    static func make(id: Int, text: String, author: String, link: (String) -> String? = { CheinShareLink.link($0) }) -> L06PostShare? {
        guard id > 0 else { return nil }
        let body = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let address = link("pages/square/detail/index?id=\(id)")
        guard !body.isEmpty || address != nil else { return nil }
        return L06PostShare(name: body.isEmpty ? author : String(body.prefix(30)), text: String(body.prefix(80)), link: address)
    }
}

private struct DetailPost: Identifiable {
    let id: String
    var authorID: String
    var name: CheinCopy
    var verified: Bool
    var topic: CheinCopy
    var when: CheinCopy
    var text: CheinCopy
    var images: Int
    var likes: Int
    var comments: Int
    var reposts: Int
    var shares: Int
    var mine: Bool
}

struct ThreadReply: Identifiable {
    let id: String
    var who: CheinCopy
    var when: CheinCopy
    var text: CheinCopy
    var likes: Int
    var liked: Bool
    var authorID: String
    var replies: Int = 0
    var age: Int = 0
    var tick: Int = 0
    /// threads.js `face`: the reply's avatar picture.
    var face: String? = nil
    /// A live comment: its server id, and whether the server shows it (published, `VISIBLE`). Nil on a sample reply.
    var commentID: Int? = nil
    var visible: Bool = true
    /// Answers to this comment, oldest first, each its own content (report, copy, block). `text` stays the comment's own words.
    var answers: [ThreadAnswer] = []
    /// A live comment of the signed-in reader (`authorID` stays `u<id>` for the picture and the profile), and whether
    /// the old screen's writer can delete it.
    var mine: Bool = false
    var deletable: Bool = false
}

/// An answer to a comment (`parentId`), drawn as one `↳ 名字：文字` line under the comment's text (threads.js `replyOf`).
struct ThreadAnswer: Identifiable, Equatable {
    let id: String
    /// The server id of a live answer; nil on a sample one.
    var commentID: Int? = nil
    var authorID: String
    var who: CheinCopy
    var text: CheinCopy
    var visible: Bool = true
    var mine: Bool = false
    var deletable: Bool = false

    /// The line as the approved page writes it.
    var line: CheinCopy {
        CheinCopy(zh: "↳ \(who.zh)：\(text.zh)", en: "↳ \(who.en): \(text.en)")
    }
}

struct L06Reply: Identifiable, Equatable {
    let id = UUID()
    var name: CheinCopy
    var text: CheinCopy
}

struct L06Comment: Identifiable, Equatable {
    let id: String
    var who: String
    var text: CheinCopy
    var time: CheinCopy
    var likes: Int
    var liked: Bool
    var follow: Bool
    var deleted: Bool
    var subs: [L06Reply]
}

struct L06Draft: Identifiable {
    let id: String
    let text: CheinCopy
    let when: CheinCopy
    let pics: Int
    var place = ""
}

/// A live comment's like and reply, apart from the page so the tests drive them (`PostRepliesTests`). The heart shows its
/// new state at once (`show`, before the request) and is taken back after a refusal (`undo`); a second like of the same
/// comment while one is on its way sends nothing; a reply goes with the comment as parent. Nothing counts as done before
/// the server's answer.
@MainActor
final class L06CommentWrites {
    struct Offer: Equatable {
        var like: Bool
        var reply: Bool
    }

    /// The old screen's conditions (`SquareDetailView` comment row). A sample post (`live == false`) keeps both. A live one:
    /// a community post (not legacy), a comment the server shows, and the viewer's v1 writer approved; a guest sees both
    /// and gets sign-in. Reply also needs the post's `viewerCanComment`, comments not OFF and a published post.
    static func offer(live: Bool, legacy: Bool, commentID: Int?, visible: Bool, guest: Bool, writer: Bool,
                      commentsOpen: Bool) -> Offer {
        guard live else { return Offer(like: true, reply: true) }
        guard !legacy, let commentID, commentID > 0, visible, guest || writer else { return Offer(like: false, reply: false) }
        return Offer(like: true, reply: guest || commentsOpen)
    }

    /// What stays in the reply field after an answer: it is cleared only after `.done`.
    static func draft(after result: CheinSafetyResult, typed: String) -> String {
        result == .done ? "" : typed
    }

    enum MenuEnd: Equatable {
        case delete
        case report
        case nothing
    }

    /// The last entry of a comment's or an answer's menu. The sample page: 删除 for `me`, else 举报. A live one: the
    /// reader's own offers 删除 only when the writer can delete it (else nothing, never 举报 of oneself); someone else's 举报.
    static func menuEnd(live: Bool, authorID: String, mine: Bool, deletable: Bool, writer: Bool) -> MenuEnd {
        guard live else { return authorID == "me" ? .delete : .report }
        guard mine else { return .report }
        return deletable && writer ? .delete : .nothing
    }

    struct Removal: Equatable {
        /// The row that went (a comment), nil when one answer went.
        var rowID: String?
        /// Comments and answers taken off the page.
        var count: Int
    }

    /// After `.done`: the comment with its answers, or the one answer.
    static func remove(commentID: Int, from rows: inout [ThreadReply]) -> Removal {
        if let index = rows.firstIndex(where: { $0.commentID == commentID }) {
            let row = rows.remove(at: index)
            return Removal(rowID: row.id, count: 1 + row.answers.count)
        }
        for index in rows.indices {
            if let position = rows[index].answers.firstIndex(where: { $0.commentID == commentID }) {
                rows[index].answers.remove(at: position)
                return Removal(rowID: nil, count: 1)
            }
        }
        return Removal(rowID: nil, count: 0)
    }

    private var liking: Set<Int> = []
    private var replying = false
    private var deleting: Set<Int> = []

    func isDeleting(_ commentID: Int) -> Bool { deleting.contains(commentID) }

    /// nil: this comment's deletion is already on its way and nothing was sent. Otherwise the server's answer.
    func delete(_ community: any CheinCommunityData, postID: Int, commentID: Int, legacy: Bool) async -> CheinSafetyResult? {
        guard !deleting.contains(commentID) else { return nil }
        deleting.insert(commentID)
        let result: CheinSafetyResult = await community.deleteComment(postID: postID, commentID: commentID, legacy: legacy)
        deleting.remove(commentID)
        return result
    }

    func isLiking(_ commentID: Int) -> Bool { liking.contains(commentID) }
    var isReplying: Bool { replying }

    /// nil: a like of this comment is already on its way and nothing was sent. Otherwise the server's answer.
    func like(_ community: any CheinCommunityData, postID: Int, commentID: Int, liked next: Bool,
              show: () -> Void, undo: () -> Void) async -> CheinSafetyResult? {
        guard !liking.contains(commentID) else { return nil }
        liking.insert(commentID)
        show()
        let result: CheinSafetyResult = await community.setCommentLike(postID: postID, commentID: commentID, liked: next)
        liking.remove(commentID)
        if result != .done { undo() }
        return result
    }

    /// nil: a reply is already on its way and nothing was sent. Otherwise the server's answer.
    func reply(_ community: any CheinCommunityData, postID: Int, commentID: Int, text: String) async -> CheinSafetyResult? {
        guard !replying else { return nil }
        replying = true
        let result: CheinSafetyResult = await community.reply(postID: postID, commentID: commentID, text: text)
        replying = false
        return result
    }
}

/// all-in 5 posts (FN 33, 60, 123): what post-detail reads beyond `L06LivePost` for a live post.
public struct L06LivePostExtras: Sendable, Equatable {
    /// The reader saved the post; nil for a post without a bookmark (an old-square post).
    public let bookmarked: Bool?
    /// The reader follows the author; nil for the reader's own post or when the read did not say.
    public let followsAuthor: Bool?
    /// The theme the post names (`sportTopicId`, or a TOPIC reference), opened on topic-detail.
    public let topicID: Int?
    public let topicTitle: String?
    public let topicCover: String?
    /// The theme is a play template (server `isTopicTemplate`: an old-square or club post on a TOPIC that is a
    /// template); only then the card offers 改编.
    public let isTopicTemplate: Bool

    public init(bookmarked: Bool?, followsAuthor: Bool?, topicID: Int?, topicTitle: String? = nil, topicCover: String? = nil,
                isTopicTemplate: Bool = false) {
        self.bookmarked = bookmarked
        self.followsAuthor = followsAuthor
        self.topicID = topicID.flatMap { $0 > 0 ? $0 : nil }
        self.topicTitle = topicTitle
        self.topicCover = topicCover
        self.isTopicTemplate = isTopicTemplate && self.topicID != nil
    }
}

/// The answer to 改编 (`L06PostTemplateRemix.remixTemplate`), as the app's 用这个模板 client gives it.
public enum L06TemplateRemixResult: Sendable, Equatable {
    /// The server made the draft (or this is the draft an earlier tap made): the editor opens on it.
    case copied(topicID: Int)
    /// Signed out: nothing was sent.
    case signIn
    /// The server refused; nothing was made. Its own sentence when it sent one.
    case refused(message: String?)
    /// Sent without a known answer: a draft may exist; the next tap asks with the same request id.
    case unconfirmed
    /// The same copy is still on its way: nothing more was sent.
    case busy
}

/// post-detail 改编 (MP square/detail `goRemixTemplate`): the template copied through the app's one 用这个模板 client
/// (`POST api/template/topic-template/use`), offered by the community host.
@MainActor
public protocol L06PostTemplateRemix: AnyObject {
    /// The app can send the copy; false: 改编 is not drawn.
    var remixesTemplates: Bool { get }
    func remixTemplate(topicID: Int) async -> L06TemplateRemixResult
}

/// What post-detail does with the answer to 改编: the editor on the draft, sign-in, or one line.
enum L06TemplateRemixStep: Equatable {
    case open([String: String])
    case signIn
    case say(CheinCopy)
    case wait

    static let refused = CheinCopy(zh: "没能使用这个模板，请稍后再试", en: "Couldn't use this template. Try again later")
    static let unconfirmed = CheinCopy(zh: "结果未确认，再点一次查询", en: "Not confirmed. Tap again to check")

    /// A refusal keeps the server's sentence on the Chinese page only (`CheinSafety.serverSentence`); English has our line.
    static func of(_ result: L06TemplateRemixResult) -> L06TemplateRemixStep {
        switch result {
        case .copied(let topicID): return .open(["topicId": String(topicID)])
        case .signIn: return .signIn
        case .busy: return .wait
        case .unconfirmed: return .say(unconfirmed)
        case .refused(let message):
            let sentence: String = CheinSafety.serverSentence(message) ?? refused.zh
            return .say(CheinCopy(zh: sentence, en: refused.en))
        }
    }
}

/// One further page of a live post's comments, by the first page's rules (deleted, empty and others' hidden ones left out).
public struct L06LiveCommentPage: Sendable {
    public let comments: [L06LiveComment]
    /// The server has a page after this one.
    public let hasMore: Bool

    public init(comments: [L06LiveComment], hasMore: Bool) {
        self.comments = comments
        self.hasMore = hasMore
    }
}

/// post-detail: the replies after the first page (MP square/detail `getList(page_no + 1)`), offered by the community host.
@MainActor
public protocol L06PostReplyPaging: AnyObject {
    /// Page `page` (2 and on) of the post's comments; nil when it could not be read.
    func commentPage(postID: Int, community: Bool, page: Int) async -> L06LiveCommentPage?
}

/// post-detail: the bookmark and the follow the old Square screen sends, offered by the host next to `L06MessagesData`.
@MainActor
public protocol L06PostExtraData: AnyObject {
    /// What the last `postDetail(id:community:)` read of this post carried; nil before it.
    func postExtras(id: Int) -> L06LivePostExtras?
    /// BOOKMARK on or off. `.done` only with the server's answer; no answer is `.unconfirmed`.
    func setBookmark(postID: Int, on: Bool) async -> CheinSafetyResult
    /// Follow or unfollow the author. `.done` only with the server's answer; no answer is `.unconfirmed`.
    func setFollow(memberID: Int, on: Bool) async -> CheinSafetyResult
}
