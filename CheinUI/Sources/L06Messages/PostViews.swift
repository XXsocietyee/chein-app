import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute

@MainActor
struct PostDetailView: View {
    @Environment(\.cheinPosts) private var posts
    @EnvironmentObject private var session: L06Session
    @Environment(\.cheinRootTab) private var rootTab
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.colorSchemeContrast) private var contrast
    let state: String
    let context: [String: String]
    @State private var phase = "normal"
    @State private var postID = "th-a"
    @State private var liked = false
    @State private var likeCount = 0
    @State private var likeTick = 0
    @State private var reposted = false
    @State private var repostCount = 0
    @State private var repostTick = 0
    @State private var commentCount = 0
    @State private var following = false
    @State private var sortNewest = false
    @State private var draft = ""
    @State private var replies: [ThreadReply] = []
    @State private var legacy: [L06Comment] = []
    @State private var showViewer = false
    @State private var viewerIndex = 0
    @State private var replyID: String?
    @State private var replyDraft = ""
    @State private var replyTarget: String?
    @State private var showShare = false
    @State private var motionMenu: L06Menu?
    @State private var motionDialog: L06Dialog?
    @State private var burstTicks: [Int: Int] = [:]
    @State private var retrying = false
    @State private var appeared = false
    /// The post read from live data (L06MessagesData); nil shows the prototype catalog post.
    @State private var livePost: DetailPost?
    @State private var liveID: Int?
    @ObservedObject private var blocked = CheinBlocked.shared
    /// Live data answered for a guest: the read needs sign-in, or the post loaded but replies need sign-in.
    @State private var liveGuest = false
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
                .background { CheinAmbientGround() }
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
        .l06EdgeBack()
        .overlay {
            L06DragSheet(isPresented: replyPresented, recessed: motionMenu != nil || motionDialog != nil) { replySheet }
            L06DragSheet(isPresented: $showShare, recessed: motionMenu != nil || motionDialog != nil) { L06ShareSurface { showShare = false } }
            if showViewer {
                L06PostViewer(count: viewerCount, index: $viewerIndex, close: { showViewer = false }, forward: { stageShare() }, more: { viewerMore() }, paths: viewerPaths)
                    .transition(.opacity)
            }
            L06MotionChrome(menu: $motionMenu, dialog: $motionDialog)
        }
    }

    private func stageMenu(_ title: CheinCopy? = nil, items: [L06MenuItem]) {
        motionMenu = L06Menu(title: title, items: items)
        session.bump(.medium)
    }

    private func stageAsk(_ title: CheinCopy, message: CheinCopy? = nil, confirm: CheinCopy, action: @escaping () -> Void) {
        motionDialog = L06Dialog(title: title, message: message, confirm: confirm, action: action)
        session.bump(.warning)
    }

    private func stageShare() { showShare = true; session.bump(.light) }

    // MARK: - States (post.js render: loading / error / gone / missing / closed / empty)

    @ViewBuilder
    private var statusView: some View {
        switch phase {
        case "loading":
            loadingView
        case "error":
            L06PostStateBox(icon: "exclamationmark.triangle", title: CheinCopy(zh: "动态加载失败", en: "Couldn't load updates"), detail: CheinCopy(zh: "网络开小差了，请稍后重试", en: "Connection hiccup. Try again in a moment."), actionTitle: CheinCopy(zh: "重试", en: "Retry"), busy: retrying, action: { retryFromError() }, secondaryTitle: CheinCopy(zh: "返回上一页", en: "Back to previous page"), secondary: { session.back() })
        case "gone":
            L06PostStateBox(icon: "exclamationmark.triangle", title: CheinCopy(zh: "链接已失效", en: "Link has expired"), actionTitle: CheinCopy(zh: "返回", en: "Back"), action: { session.back() })
        case "missing":
            L06PostStateBox(icon: "exclamationmark.triangle", title: CheinCopy(zh: "没有找到这条帖文", en: "Couldn't find this post"), actionTitle: CheinCopy(zh: "返回上一页", en: "Back to previous page"), action: { session.back() })
        case "closed":
            L06PostStateBox(icon: "lock", title: CheinCopy(zh: "社区暂未开放", en: "Community isn’t open yet"), actionTitle: CheinCopy(zh: "返回上一页", en: "Back to previous page"), action: { session.back() })
        case "empty" where liveGuest:
            L06PostStateBox(icon: "lock", title: CheinCopy(zh: "登录后查看", en: "Log in to view"), actionTitle: CheinCopy(zh: "登录", en: "Log in"), action: { open("login") }, secondaryTitle: CheinCopy(zh: "返回上一页", en: "Back to previous page"), secondary: { session.back() })
        default:
            L06PostStateBox(icon: "tray", title: CheinCopy(zh: "这条帖文暂不可用", en: "This post is unavailable right now"), actionTitle: CheinCopy(zh: "返回上一页", en: "Back to previous page"), action: { session.back() })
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
        ZStack {
            VStack(spacing: 0) {
                L06Label(CheinCopy(zh: "帖文", en: "Post"), weight: .bold)
                if !typeSize.isAccessibilitySize { viewLabel }
            }
            .padding(.horizontal, CheinSpace.side + CheinHit.minimum * 2 + CheinRadius.xs)
            HStack(spacing: CheinRadius.xs) {
                if session.canGoBack {
                    CheinBackButton { session.back() }
                }
                Spacer()
                L06IconButton(systemName: "bell", label: CheinCopy(zh: "通知", en: "Notifications"), glass: true) {
                    session.toast("已开启这条帖文的通知", "Notifications on for this post")
                }
                L06IconButton(systemName: "ellipsis", label: CheinCopy(zh: "更多", en: "More"), glass: true) { navMore() }
            }
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .padding(.trailing, CheinSpace.side)
        }
        .background {
            // v36 post-detail navigation fades into the ambient layer below the header.
            LinearGradient(stops: [
                .init(color: CheinColor.ground.opacity(0.72), location: 0),
                .init(color: CheinColor.ground.opacity(0.5), location: 0.45),
                .init(color: CheinColor.ground.opacity(0), location: 1)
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
                    if typeSize.isAccessibilitySize { viewLabel }
                    mainPost
                    topicRow
                    sortRow
                    replyList
                    Color.clear.frame(height: CheinSpace.rowHeight + CheinSpace.sectionTop)
                }
            }
            .scrollDismissesKeyboard(.interactively)
            LinearGradient(colors: [CheinColor.ground.opacity(0), CheinColor.ground.opacity(0.6), CheinColor.ground.opacity(0.92)], startPoint: .top, endPoint: .bottom)
                .frame(height: CheinSpace.rowHeight + CheinSpace.titleToContent * 2)
                .frame(maxWidth: .infinity)
                .allowsHitTesting(false)
                .ignoresSafeArea(edges: .bottom)
            // v36 hides the floating compose button on detail. The reply bar opens the full editor.
            if !typeSize.isAccessibilitySize { replySlot }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if typeSize.isAccessibilitySize { replySlot }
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
                        L06PostFace(id: item.authorID, path: item.mine ? "avatar.jpg" : L06PostPhoto.face(post: item.id))
                            .scaleEffect(faceRadius * 2 / CheinHit.minimum)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(L06ChannelViewsPressStyle())
                    if !item.mine && interactive {
                        Button { toggleFollow() } label: {
                            Image(systemName: following ? "checkmark" : "plus")
                                .font(.chein(.caption, weight: .bold))
                                .foregroundStyle(following ? CheinColor.textPrimary : CheinColor.primaryText)
                                .frame(width: CheinRadius.card, height: CheinRadius.card)
                                .background(following ? CheinColor.accent : CheinColor.primaryFill, in: Circle())
                                .overlay(Circle().strokeBorder(CheinColor.ground, lineWidth: 2.5))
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
                L06IconButton(systemName: "ellipsis", label: CheinCopy(zh: "更多", en: "More")) { postMore() }
            }
            .padding(.leading, -CheinRadius.xs / 2)
            .padding(.trailing, -CheinRadius.s)
            Text(L06PostRich.text(item.text.text(lang)))
                .font(.chein(.subhead))
                .tracking(lang == .en ? 0.4 : 0)
                .lineSpacing(CheinRadius.xs / 2)
                .padding(.top, CheinRadius.xs)
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
            if item.images > 0 {
                mediaRow(paths: pictures(item), likes: true)
                    .padding(.top, CheinRadius.s)
                L06Label(item.topic.zh.isEmpty ? CheinCopy(zh: "城市漫游", en: "City Roam") : item.topic, style: .caption, color: threadMetadata)
                    .padding(.top, CheinRadius.s)
            }
            actionRow
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.xs / 2)
        .l06Hold { holdMenu(item) }
    }

    private var topicRow: some View {
        Button { open("search") } label: {
            HStack(spacing: CheinRadius.xs) {
                Image(systemName: "magnifyingglass").font(.chein(.footnote))
                L06Label(post.topic.zh.isEmpty ? CheinCopy(zh: "城市漫游", en: "City Roam") : post.topic, style: .footnote, weight: .semibold)
                L06Label(CheinCopy(zh: "· 5,143 篇帖文", en: "· 5,143 posts"), style: .footnote, color: threadMetadata)
                Image(systemName: "chevron.right")
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(threadMetadata)
                Spacer(minLength: 0)
            }
            .foregroundStyle(CheinColor.textPrimary)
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
        Rectangle().fill(CheinColor.secondaryFill).frame(height: 0.5)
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
                .foregroundStyle(CheinColor.textPrimary)
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
            }
            .buttonStyle(L06ChannelViewsPressStyle())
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
            L06PostStateBox(icon: "exclamationmark.triangle", title: CheinCopy(zh: "回复没能加载", en: "Couldn't load replies"), detail: CheinCopy(zh: "网络开小差了，请稍后重试", en: "Connection hiccup. Try again in a moment."), actionTitle: CheinCopy(zh: "重试", en: "Retry"), busy: retrying, action: { retryReplies() })
        } else {
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(Array(orderedReplies.enumerated()), id: \.element.id) { offset, reply in
                    replyRow(reply)
                        .opacity(appeared ? 1 : 0)
                        .offset(y: appeared ? 0 : CheinRadius.s)
                        .animation(CheinMotion.push.delay(Double(min(offset, 6)) * 0.05), value: appeared)
                        .transition(.asymmetric(insertion: .move(edge: .top).combined(with: .opacity), removal: .opacity))
                }
            }
        }
    }

    private func replyRow(_ reply: ThreadReply) -> some View {
        HStack(alignment: .top, spacing: CheinRadius.s) {
            Button { openProfileID(reply.authorID) } label: { L06PostFace(id: reply.authorID, path: reply.face ?? L06People.picture(reply.authorID)) }
                .buttonStyle(L06ChannelViewsPressStyle())
                .accessibilityLabel(Text(reply.who.text(lang)))
            VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                HStack(spacing: CheinRadius.xs) {
                    L06Label(reply.who, weight: .semibold)
                    L06Label(reply.when, style: .footnote, color: threadMetadata)
                    Spacer(minLength: 0)
                }
                Text(L06PostRich.text(reply.text.text(lang)))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                if interactive {
                    HStack(spacing: 0) {
                        Button { likeReply(reply.id) } label: {
                            HStack(spacing: CheinRadius.xs / 2) {
                                Image(systemName: reply.liked ? "heart.fill" : "heart")
                                    .l06PostHeartPop(reply.tick)
                                if reply.likes > 0 {
                                    Text(countText(reply.likes)).font(.chein(.footnote)).monospacedDigit()
                                        .contentTransition(.numericText())
                                }
                            }
                            .foregroundStyle(reply.liked ? CheinColor.destructive : threadSecondary)
                            .padding(.horizontal, CheinRadius.xs)
                            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(L06ChannelViewsPressStyle())
                        .accessibilityLabel(Text(CheinCopy(zh: "赞", en: "Like").text(lang)))
                        Button { target(reply) } label: {
                            HStack(spacing: CheinRadius.xs / 2) {
                                Image(systemName: "bubble.right")
                                if reply.replies > 0 {
                                    Text(countText(reply.replies)).font(.chein(.footnote)).monospacedDigit()
                                }
                            }
                            .foregroundStyle(threadSecondary)
                            .padding(.horizontal, CheinRadius.xs)
                            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(L06ChannelViewsPressStyle())
                        .accessibilityLabel(Text(CheinCopy(zh: "回复", en: "Reply").text(lang)))
                    }
                    .padding(.leading, -CheinRadius.xs)
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.s)
        .overlay(alignment: .bottom) { hairline }
        .contentShape(Rectangle())
        .l06Hold { replyMenu(reply) }
    }

    private var targetReply: ThreadReply? {
        guard let replyTarget else { return nil }
        return replies.first { $0.id == replyTarget }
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
                    L06Label(CheinCopy(zh: "回复 \(target.who.zh)", en: "Replying to \(target.who.en)"), style: .footnote, color: CheinColor.textSecondary)
                    Spacer(minLength: 0)
                    Button {
                        withAnimation(CheinMotion.glass) { replyTarget = nil }
                        session.bump(.selection)
                    } label: {
                        Image(systemName: "xmark")
                            .font(.chein(.caption, weight: .bold))
                            .foregroundStyle(CheinColor.textSecondary)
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
                    L06Avatar(id: "me")
                        .scaleEffect(0.64)
                        .frame(width: CheinRadius.l, height: CheinRadius.l)
                    TextField(placeholder, text: $draft, prompt: Text(placeholder).foregroundColor(threadMetadata))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textPrimary)
                        .submitLabel(.send)
                        .focused($writing)
                        .onSubmit(sendReply)
                        .accessibilityLabel(Text(CheinCopy(zh: "添加回复", en: "Add a reply").text(lang)))
                }
                HStack(spacing: CheinRadius.xs) {
                    barIcon("photo", CheinCopy(zh: "图片", en: "Image")) { session.toast("打开相册", "Open Photos", haptic: .selection) }
                    barIcon("GIF", CheinCopy(zh: "GIF", en: "GIF")) { session.toast("搜索 GIF", "Search GIFs", haptic: .selection) }
                    barIcon("arrow.down.left.and.arrow.up.right", CheinCopy(zh: "展开编辑", en: "Expand to edit")) { open("post-compose") }
                }
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            }
            .padding(.leading, CheinRadius.xs)
            .frame(minHeight: CheinHit.minimum + CheinRadius.xs / 2)
            .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.card))
            .overlay(CheinRadius.continuous(CheinRadius.card).strokeBorder(CheinColor.secondaryFill, lineWidth: 0.5))
            .shadow(color: CheinColor.ground.opacity(0.35), radius: CheinRadius.m, y: CheinRadius.xs)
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
                    Image(systemName: name).font(.chein(.title3))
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
            L06MenuItem("分享", "Share") { stageShare() },
            L06MenuItem("收藏", "Save") { session.toast("已收藏，可在「我的收藏」查看", "Saved. Find it in My Saved") },
            session.copyLinkItem,
            L06MenuItem("不感兴趣", "Not interested") { session.toast("将减少此类内容", "You'll see less of this") },
            L06MenuItem("举报", "Report", destructive: true) { session.report(target: item.id == postID ? postTarget : nil) }
        ].compactMap { $0 })
    }

    private func replyMenu(_ reply: ThreadReply) {
        var items = [
            L06MenuItem("复制", "Copy") {
                L06Paste.copy(reply.text.text(lang))
                session.toast("已复制", "Copied")
            }
        ]
        if interactive { items.insert(L06MenuItem("回复", "Reply") { target(reply) }, at: 0) }
        if reply.authorID == "me" {
            items.append(L06MenuItem("删除", "Delete", destructive: true) { deleteReply(reply) })
        } else {
            items.append(L06MenuItem("举报", "Report", destructive: true) { session.report(target: Self.commentTarget(reply)) })
        }
        stageMenu(reply.who, items: items)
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
            .overlay(CheinRadius.continuous(CheinRadius.xs).strokeBorder(CheinColor.secondaryFill, lineWidth: 0.5))
            .overlay { L06PostHeartBurst(trigger: burstTicks[index, default: 0]) }
            .contentShape(Rectangle())
            .onTapGesture(count: 2) {
                guard likes else { return }
                burstTicks[index, default: 0] += 1
                like(force: true)
            }
            .onTapGesture {
                viewerIndex = index
                withAnimation(CheinMotion.push) { showViewer = true }
                session.bump(.light)
            }
            .accessibilityLabel(Text(CheinCopy(zh: "查看大图", en: "View full-size image").text(lang)))
            .accessibilityAddTraits(.isButton)
    }

    private var actionRow: some View {
        HStack(spacing: 0) {
            Button { like(force: false) } label: {
                actionLabel(Image(systemName: liked ? "heart.fill" : "heart").l06PostHeartPop(likeTick), countText(likeCount), tint: liked ? CheinColor.destructive : CheinColor.textSecondary)
            }
            .buttonStyle(L06ChannelViewsPressStyle())
            .accessibilityLabel(Text(CheinCopy(zh: "赞", en: "Like").text(lang)))
            Button {
                replyTarget = nil
                writing = true
            } label: {
                actionLabel(Image(systemName: "bubble.right"), countText(commentCount), tint: CheinColor.textSecondary)
            }
            .buttonStyle(L06ChannelViewsPressStyle())
            .accessibilityLabel(Text(CheinCopy(zh: "回复", en: "Reply").text(lang)))
            if interactive {
                Button { repost() } label: {
                    actionLabel(Image(systemName: "arrow.2.squarepath").l06PostSpin(repostTick), countText(repostCount), tint: reposted ? CheinColor.success : CheinColor.textSecondary)
                }
                .buttonStyle(L06ChannelViewsPressStyle())
                .accessibilityLabel(Text(CheinCopy(zh: "转发", en: "Repost").text(lang)))
            }
            Button { stageShare() } label: {
                actionLabel(Image(systemName: "paperplane"), countText(post.shares), tint: CheinColor.textSecondary)
            }
            .buttonStyle(L06ChannelViewsPressStyle())
            .accessibilityLabel(Text(CheinCopy(zh: "分享", en: "Share").text(lang)))
        }
        .padding(.leading, -CheinRadius.xs)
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
                        Button { legacyAvatar() } label: { L06PostFace(id: item.authorID, path: L06People.picture(item.authorID) ?? "avatar.jpg") }
                            .buttonStyle(L06ChannelViewsPressStyle())
                            .accessibilityLabel(Text(item.name.text(lang)))
                        VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                            L06Label(item.name, weight: .semibold)
                            L06Label(item.when, style: .footnote, color: CheinColor.textSecondary)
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
                        .foregroundStyle(CheinColor.textPrimary)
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
                        Button { open("login") } label: { actionLabel(Image(systemName: "heart"), "", tint: CheinColor.textPrimary) }
                            .buttonStyle(L06ChannelViewsPressStyle())
                            .accessibilityLabel(Text(CheinCopy(zh: "点赞，当前 \(item.likes)", en: "Like, currently \(item.likes)").text(lang)))
                        Button { open("login") } label: { actionLabel(Image(systemName: "bubble.right"), live > 0 ? "\(live)" : "", tint: CheinColor.textPrimary) }
                            .buttonStyle(L06ChannelViewsPressStyle())
                            .accessibilityLabel(Text(CheinCopy(zh: "评论，当前 \(live)", en: "Comments, currently \(live)").text(lang)))
                        Button { open("login") } label: { actionLabel(Image(systemName: "star"), "", tint: CheinColor.textPrimary) }
                            .buttonStyle(L06ChannelViewsPressStyle())
                            .accessibilityLabel(Text(CheinCopy(zh: "收藏帖文", en: "Save post").text(lang)))
                        Button { stageShare() } label: { actionLabel(Image(systemName: "square.and.arrow.up"), "", tint: CheinColor.textPrimary) }
                            .buttonStyle(L06ChannelViewsPressStyle())
                            .accessibilityLabel(Text(CheinCopy(zh: "转发帖文", en: "Repost post").text(lang)))
                    }
                    .padding(.leading, legacyIndent - CheinRadius.xs)
                    hairline
                    ForEach(legacy) { comment in
                        legacyRow(comment)
                            .transition(.opacity)
                    }
                    L06Label(CheinCopy(zh: "— 没有更多评论了 —", en: "— No more comments —"), style: .caption, color: CheinColor.textTertiary)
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
                L06Label(CheinCopy(zh: "该评论已删除", en: "This comment has been deleted"), style: .subhead, color: CheinColor.textTertiary)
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
                                .overlay(Circle().strokeBorder(CheinColor.ground, lineWidth: 2))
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
                        L06Label(comment.time, style: .footnote, color: CheinColor.textTertiary)
                    }
                    L06Label(comment.text)
                    ForEach(comment.subs) { sub in
                        L06Label(CheinCopy(zh: "\(sub.name.zh)：\(sub.text.zh)", en: "\(sub.name.en): \(sub.text.en)"), style: .footnote, color: CheinColor.textSecondary)
                            .padding(CheinRadius.xs)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.xs))
                            .transition(.move(edge: .top).combined(with: .opacity))
                    }
                    HStack(spacing: 0) {
                        Button { likeComment(comment.id) } label: {
                            HStack(spacing: CheinRadius.xs / 2) {
                                Image(systemName: comment.liked ? "heart.fill" : "heart")
                                if comment.likes > 0 { Text("\(comment.likes)").font(.chein(.footnote)).monospacedDigit() }
                            }
                            .foregroundStyle(comment.liked ? CheinColor.destructive : CheinColor.textSecondary)
                            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                        }
                        .buttonStyle(L06ChannelViewsPressStyle())
                        .accessibilityLabel(Text(CheinCopy(zh: "点赞评论，当前 \(comment.likes)", en: "Like comment, currently \(comment.likes)").text(lang)))
                        Button {
                            replyDraft = ""
                            replyID = comment.id
                        } label: {
                            Image(systemName: "bubble.right")
                                .foregroundStyle(CheinColor.textSecondary)
                                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                        }
                        .buttonStyle(L06ChannelViewsPressStyle())
                        .accessibilityLabel(Text(CheinCopy(zh: "回复评论", en: "Reply to comment").text(lang)))
                        if comment.who == "me" {
                            Button { deleteComment(comment) } label: {
                                L06Label(CheinCopy(zh: "删除", en: "Delete"), style: .footnote, color: CheinColor.textSecondary)
                                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                            }
                            .buttonStyle(L06ChannelViewsPressStyle())
                            .accessibilityLabel(Text(CheinCopy(zh: "删除评论", en: "Delete comment").text(lang)))
                        } else {
                            Button { session.report() } label: {
                                L06Label(CheinCopy(zh: "举报", en: "Report"), style: .footnote, color: CheinColor.textSecondary)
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
                L06Label(CheinCopy(zh: "回复 \(L06People.name(comment.who).zh)：\(comment.text.zh)", en: "Reply to \(L06People.name(comment.who).en): \(comment.text.en)"), style: .footnote, color: CheinColor.textSecondary)
            }
            HStack(spacing: CheinRadius.s) {
                L06Avatar(id: "me")
                TextField(CheinCopy(zh: "回复评论", en: "Reply to comment").text(lang), text: $replyDraft)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .submitLabel(.done)
                    .onSubmit(sendLegacyReply)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.secondaryFill, in: Capsule())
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
                await loadLive(liveID)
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

    // MARK: - Live data

    private func loadLive(_ id: Int) async {
        guard let data = L06Live.data else { return }
        let community = context["generation"] != "legacy"
        let result: L06LivePostRead = await data.postDetail(id: id, community: community)
        guard liveID == id else { return }
        switch result {
        case .failed(let failure):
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
            liveGuest = !data.isSignedIn
            likeCount = item.likes
            repostCount = item.reposts
            commentCount = item.comments
            liked = detail.post.liked
            reposted = false
            following = false
            appeared = false
            replies = rows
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
                          topic: CheinCopy(zh: post.topic, en: post.topic), when: CheinCopy(zh: post.when, en: post.when),
                          text: CheinCopy(zh: post.body, en: post.body), images: 0,
                          likes: post.likes ?? 0, comments: post.comments ?? 0, reposts: post.reposts ?? 0, shares: 0, mine: post.mine)
    }

    private static func liveReplies(_ comments: [L06LiveComment]) -> [ThreadReply] {
        var rows: [ThreadReply] = []
        for (offset, comment) in comments.enumerated() {
            let raw: String = comment.authorName.trimmingCharacters(in: .whitespacesAndNewlines)
            let who: CheinCopy = raw.isEmpty ? CheinCopy(zh: "城瘾玩家", en: "Chein player") : CheinCopy(zh: raw, en: raw)
            rows.append(ThreadReply(id: "live-c\(comment.id)", who: who, when: CheinCopy(zh: comment.when, en: comment.when),
                                    text: CheinCopy(zh: comment.body, en: comment.body), likes: comment.likes ?? 0,
                                    liked: comment.liked, authorID: "u\(comment.authorID)", age: (offset + 1) * 600))
        }
        return rows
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

    private func blockAuthor() {
        guard let safety = CheinSafety.data else {
            session.toast("已屏蔽", "Blocked")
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

    /// Likes, reposts, follows and replies on a live post are not wired to a write yet; never fake them locally.
    /// Live posts have no repost, follow, comment-like or comment-reply write, so those entries are not shown.
    private var interactive: Bool { livePost == nil }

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
        if liveInteractionBlocked() { return }
        liked.toggle()
        likeCount = max(0, likeCount + (liked ? 1 : -1))
        if liked { likeTick += 1 }
        session.bump(liked ? .light : .selection)
    }

    private func likeReply(_ id: String) {
        if liveInteractionBlocked() { return }
        guard let index = replies.firstIndex(where: { $0.id == id }) else { return }
        replies[index].liked.toggle()
        replies[index].likes = max(0, replies[index].likes + (replies[index].liked ? 1 : -1))
        if replies[index].liked { replies[index].tick += 1 }
        session.bump(replies[index].liked ? .light : .selection)
    }

    private func target(_ reply: ThreadReply) {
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
        if liveInteractionBlocked() { return }
        following.toggle()
        session.toast(following ? "已关注" : "已取消关注", following ? "Following" : "Unfollowed", haptic: following ? .success : .selection)
    }

    private func sendReply() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        if liveInteractionBlocked() { return }
        if let id = replyTarget, let index = replies.firstIndex(where: { $0.id == id }) {
            let me = L06People.name("me")
            withAnimation(CheinMotion.push) {
                replies[index].text = CheinCopy(zh: replies[index].text.zh + "\n↳ \(me.zh)：\(text)", en: replies[index].text.en + "\n↳ \(me.en): \(text)")
                replies[index].replies += 1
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

    private func navMore() {
        stageMenu(nil, items: [
            session.copyLinkItem,
            L06MenuItem("不感兴趣", "Not interested") { session.toast("将减少此类内容", "You'll see less of this") },
            L06MenuItem("举报", "Report", destructive: true) { session.report(target: postTarget) }
        ].compactMap { $0 })
    }

    private func postMore() {
        if post.mine {
            stageMenu(nil, items: [
                L06MenuItem("编辑", "Edit") { open("post-compose", context: ["edit": postID]) },
                L06MenuItem("分享", "Share") { stageShare() },
                L06MenuItem("删除", "Delete", destructive: true) {
                    if liveInteractionBlocked() { return }
                    stageAsk(CheinCopy(zh: "删除这条帖文？", en: "Delete this post?"), message: CheinCopy(zh: "删除后无法恢复，评论和点赞也会一起清除。", en: "This can't be undone. Comments and likes will be cleared too."), confirm: CheinCopy(zh: "删除", en: "Delete")) {
                        posts?.remove(id: postID)
                        session.toast("动态已删除", "Post deleted")
                        withAnimation(CheinMotion.push) { phase = "empty" }
                    }
                }
            ])
            return
        }
        stageMenu(nil, items: [
            L06MenuItem("保存", "Save") { session.toast("已保存", "Saved") },
            session.copyLinkItem,
            L06MenuItem("不感兴趣", "Not interested") { session.toast("将减少此类内容", "You'll see less of this") },
            L06MenuItem("屏蔽", "Block") { blockAuthor() },
            L06MenuItem("举报", "Report", destructive: true) { session.report(target: postTarget) }
        ].compactMap { $0 })
    }

    private func viewerMore() {
        stageMenu(nil, items: [
            L06MenuItem("保存图片", "Save image") { session.toast("已保存到相册", "Saved to Photos") },
            L06MenuItem("识别图中二维码", "Scan QR code in image") { session.toast("未识别到二维码", "No QR code detected", haptic: .warning) },
            L06MenuItem("举报", "Report") {
                showViewer = false
                session.report(target: postTarget)
            }
        ])
    }

    private func openProfile(_ item: DetailPost) {
        openProfileID(item.authorID)
    }

    private func openProfileID(_ id: String) {
        if id == "me" { open("me") } else { open("friend-profile", context: ["person": id]) }
    }

    private func open(_ id: String, context: [String: String]? = nil) {
        if id == "me", let rootTab { rootTab("me", nil, nil); return }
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
                let extra = comment.subs.map { sub in
                    CheinCopy(zh: "\n↳ \(sub.name.zh)：\(sub.text.zh)", en: "\n↳ \(sub.name.en): \(sub.text.en)")
                }.reduce(CheinCopy(zh: "", en: "")) { partial, next in
                    CheinCopy(zh: partial.zh + next.zh, en: partial.en + next.en)
                }
                return ThreadReply(id: comment.id, who: comment.who == "me" ? L06People.name("me") : L06People.name(comment.who), when: CheinCopy(zh: comment.time.zh.split(separator: " ").last.map(String.init) ?? comment.time.zh, en: comment.time.en.split(separator: " ").last.map(String.init) ?? comment.time.en), text: CheinCopy(zh: comment.text.zh + extra.zh, en: comment.text.en + extra.en), likes: comment.likes, liked: comment.liked, authorID: comment.who, replies: comment.subs.count, age: (offset + 1) * 600, face: L06PostPhoto.replyFace(comment.who, index: offset))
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

@MainActor
struct PostComposeView: View {
    @Environment(\.cheinPosts) private var posts
    let route: L06Route
    @State private var submission: Task<Void, Never>?
    @EnvironmentObject private var session: L06Session
    @Environment(\.cheinRootTab) private var rootTab
    @Environment(\.cheinLang) private var lang
    let state: String
    @State private var phase: String
    @State private var text = ""
    @State private var pics: [L06PostPic] = []
    @State private var place = ""
    @State private var activity = ""
    @State private var topic = ""
    @State private var club = ""
    @State private var visibility = 0
    @State private var editing = false
    @State private var failOnce: Bool
    @State private var sheet: ComposeSheet?
    @State private var viewerIndex = 0
    @State private var showViewer = false
    @State private var showShare = false
    @State private var motionMenu: L06Menu?
    @State private var motionDialog: L06Dialog?
    @State private var arrived = false
    @State private var sealOn = false
    @State private var autoFeed = false
    @State private var customTopic = ""
    @State private var missingNote = false
    @State private var picSerial = 0
    /// Publishing goes through the app's live data (L06MessagesData) instead of the local prototype session.
    @State private var live: Bool
    /// A live publish is prepared and waiting on the guideline dialog; backing out drops it (L06MessagesData.cancelPost).
    @State private var livePrepared = false
    @FocusState private var typing: Bool
    private let vis: [CheinCopy] = [
        CheinCopy(zh: "公开", en: "Public"),
        CheinCopy(zh: "仅关注的人", en: "People you follow only"),
        CheinCopy(zh: "仅俱乐部成员", en: "Club members only"),
        CheinCopy(zh: "仅自己可见", en: "Only visible to you")
    ]

    init(route: L06Route) {
        self.route = route
        state = route.state
        _phase = State(initialValue: route.state)
        _failOnce = State(initialValue: route.state == "failed")
        let liveEdit: Bool = Int(route.params["edit"] ?? "").map { $0 > 0 } ?? false
        _live = State(initialValue: L06Live.data != nil && (route.state == "normal" || liveEdit))
    }

    private var canPublish: Bool { !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || (!editing && !pics.isEmpty) }
    private var topicLabel: String { topic.isEmpty ? club : topic }
    private var busy: Bool { phase == "submitting" }

    var body: some View {
        VStack(spacing: 0) {
            if phase == "signed-out" || phase == "success" || phase == "review" {
                legacyBar
                if phase == "signed-out" {
                    L06PostStateBox(icon: "person", title: CheinCopy(zh: "登录后查看", en: "Log in to view"), detail: CheinCopy(zh: "登录后分享你的城市故事", en: "Log in to share your city story"), actionTitle: CheinCopy(zh: "登录", en: "Log in"), action: { open("login") })
                } else {
                    done
                        .transition(.scale(scale: 0.92).combined(with: .opacity))
                }
                Spacer(minLength: 0)
            } else {
                editor
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .cheinGround(.content)
        .animation(CheinMotion.push, value: phase)
        .onAppear(perform: seed)
        .onDisappear {
            submission?.cancel()
            dropLivePrepared()
        }
        .onChange(of: motionDialog?.id) { _, now in
            if now == nil { dropLivePrepared() }
        }
        .onChange(of: posts.map { ObjectIdentifier($0) }) { _, _ in
            cancelSubmission()
            autoFeed = false
            text = ""
            pics = []
            phase = "signed-out"
        }
        .onChange(of: session.stack.last?.id) { _, top in
            if top != route.id { cancelSubmission() }
        }
        .l06EdgeBack()
        .overlay {
            L06DragSheet(isPresented: composePresented, recessed: motionMenu != nil || motionDialog != nil) {
                if let sheet { composeSheet(sheet) }
            }
            L06DragSheet(isPresented: $showShare, recessed: motionMenu != nil || motionDialog != nil) { L06ShareSurface { showShare = false } }
            if showViewer {
                L06PostViewer(count: pics.count, index: $viewerIndex, close: { showViewer = false }, forward: {
                    showShare = true
                    session.bump(.light)
                }, more: { viewerMore() }, paths: pics.map { L06PostPhoto.picks[abs($0.tone) % L06PostPhoto.picks.count] })
                .transition(.opacity)
            }
            L06MotionChrome(menu: $motionMenu, dialog: $motionDialog)
        }
    }

    private var composePresented: Binding<Bool> {
        Binding(get: { sheet != nil }, set: { if !$0 { sheet = nil } })
    }

    private func stageMenu(_ title: CheinCopy? = nil, items: [L06MenuItem]) {
        typing = false
        motionMenu = L06Menu(title: title, items: items)
        session.bump(.medium)
    }

    private func openSheet(_ item: ComposeSheet) {
        typing = false
        sheet = item
        session.bump(.light)
    }

    // MARK: - signed-out / success / review (post.js render)

    private var legacyBar: some View {
        HStack(spacing: CheinRadius.xs) {
            if phase == "signed-out" {
                Button { session.back() } label: {
                    L06Label(CheinCopy(zh: "取消", en: "Cancel"))
                        .frame(minWidth: CheinSpace.rowHeight, minHeight: CheinHit.minimum, alignment: .leading)
                }
                .buttonStyle(L06ChannelViewsPressStyle())
            } else {
                Color.clear.frame(width: CheinSpace.rowHeight, height: CheinHit.minimum)
            }
            Spacer()
            L06Label(title, style: .subhead, weight: .semibold)
            Spacer()
            if phase == "success" || phase == "review" {
                Button { open("clubs") } label: {
                    L06Label(CheinCopy(zh: "完成", en: "Done"), weight: .semibold)
                        .frame(minWidth: CheinSpace.rowHeight, minHeight: CheinHit.minimum, alignment: .trailing)
                }
                .buttonStyle(L06ChannelViewsPressStyle())
            } else {
                Color.clear.frame(width: CheinSpace.rowHeight, height: CheinHit.minimum)
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var title: CheinCopy {
        if phase == "review" { return CheinCopy(zh: "已提交", en: "Submitted") }
        if phase == "success" { return CheinCopy(zh: "已发布", en: "Published") }
        if editing || phase == "edit" { return CheinCopy(zh: "编辑帖文", en: "Edit post") }
        return CheinCopy(zh: "新建帖文", en: "New post")
    }

    private var done: some View {
        let review = phase == "review"
        return VStack(spacing: CheinRadius.s) {
            Image(systemName: review ? "clock" : "checkmark")
                .font(.chein(.title1, weight: .bold))
                .foregroundStyle(review ? CheinColor.warning : CheinColor.success)
                .frame(width: CheinSpace.rowHeight + CheinRadius.m, height: CheinSpace.rowHeight + CheinRadius.m)
                .background((review ? CheinColor.warning : CheinColor.success).opacity(0.18), in: Circle())
                .scaleEffect(sealOn ? 1 : 0.4)
                .opacity(sealOn ? 1 : 0)
                .onAppear {
                    session.bump(review ? .success : .heavy)
                    withAnimation(CheinMotion.pop) { sealOn = true }
                }
            L06Label(review ? CheinCopy(zh: "内容审核中", en: "Content under review") : CheinCopy(zh: "帖文已发布", en: "Post published"), style: .title3, weight: .bold, alignment: .center)
            L06Label(review ? CheinCopy(zh: "包含图片的帖文需要审核，通常 10 分钟内完成，通过后会出现在广场。", en: "Posts with images need review, usually done within 10 minutes. Once approved, they appear in the Plaza.") : CheinCopy(zh: "已出现在俱乐部 · 帖文的最上面", en: "Now at the top of Club · Posts"), style: .subhead, color: CheinColor.textSecondary, alignment: .center)
            VStack(spacing: CheinRadius.xs) {
                CheinButton(CheinCopy(zh: "去广场看看", en: "Visit the Plaza").text(lang)) { goFeed() }
                CheinButton(CheinCopy(zh: "再发一条", en: "Post another").text(lang), kind: .secondary, haptic: .selection) { reset() }
            }
            .padding(.top, CheinSpace.side)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, CheinSpace.titleToContent)
        .padding(.top, CheinSpace.sectionTop + CheinRadius.s)
        .task {
            guard autoFeed, let routeID = session.stack.last?.id else { return }
            try? await Task.sleep(for: .seconds(1.2))
            guard !Task.isCancelled, autoFeed, phase == "success", session.stack.last?.id == routeID else { return }
            goFeed()
        }
    }

    // MARK: - Editor (threads.js cmp override: sheet card, bar, rail, tools, footer)

    private var editor: some View {
        VStack(spacing: 0) {
            editorBar
            ScrollView {
                VStack(alignment: .leading, spacing: CheinRadius.s) {
                    if phase == "failed" { failedBanner }
                    HStack(alignment: .top, spacing: CheinRadius.s) {
                        rail
                        column
                    }
                    .padding(.horizontal, CheinSpace.side)
                    if !editing {
                        Button { session.toast("已添加一段帖文", "Post block added") } label: {
                            HStack(spacing: CheinRadius.s) {
                                L06Avatar(id: "me")
                                    .scaleEffect(0.41)
                                    .frame(width: CheinRadius.m + 2, height: CheinRadius.m + 2)
                                    .frame(width: CheinHit.minimum)
                                L06Label(CheinCopy(zh: "添加到帖文", en: "Add to post"), style: .footnote, color: CheinColor.textTertiary)
                            }
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(L06ChannelViewsPressStyle())
                        .padding(.horizontal, CheinSpace.side)
                        .opacity(0.6)
                    }
                    Color.clear.frame(height: CheinSpace.rowHeight * 3)
                }
                .padding(.top, CheinRadius.xs)
            }
            .scrollDismissesKeyboard(.interactively)
            footer
        }
        .background(CheinColor.surface, in: UnevenRoundedRectangle(topLeadingRadius: CheinRadius.l, topTrailingRadius: CheinRadius.l, style: .continuous))
        .shadow(color: CheinColor.ground.opacity(0.4), radius: CheinSpace.sectionTop, y: -CheinRadius.s)
        .padding(.top, CheinSpace.titleToContent)
        .offset(y: arrived ? 0 : CheinSpace.rowHeight)
        .opacity(arrived ? 1 : 0.3)
        .onAppear {
            withAnimation(CheinMotion.sheet) { arrived = true }
        }
    }

    private var editorBar: some View {
        HStack(spacing: CheinRadius.xs) {
            Button { cancel() } label: {
                L06Label(CheinCopy(zh: "取消", en: "Cancel"))
                    .frame(minWidth: CheinSpace.rowHeight + CheinRadius.xs, minHeight: CheinHit.minimum, alignment: .leading)
            }
            .buttonStyle(L06ChannelViewsPressStyle())
            L06Label(title, style: .subhead, weight: .semibold, alignment: .center)
                .frame(maxWidth: .infinity)
            HStack(spacing: 0) {
                // Live publishes body and audience only: no sample drafts, schedule, place, event or club.
                if !editing && !live {
                    L06IconButton(systemName: "doc.text", label: CheinCopy(zh: "草稿箱", en: "Drafts")) { openSheet(.drafts) }
                    L06IconButton(systemName: "ellipsis.circle", label: CheinCopy(zh: "更多", en: "More")) { moreMenu() }
                }
            }
            .frame(minWidth: CheinSpace.rowHeight + CheinRadius.xs, alignment: .trailing)
        }
        .padding(.leading, CheinSpace.side)
        .padding(.trailing, CheinRadius.xs)
        .frame(minHeight: CheinSpace.fieldHeight)
    }

    private var failedBanner: some View {
        HStack(alignment: .center, spacing: CheinRadius.xs) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(CheinColor.destructive)
            L06Label(CheinCopy(zh: "发布失败：网络开小差了", en: "Couldn't publish: network hiccup"), style: .footnote, color: CheinColor.textPrimary)
            Spacer(minLength: CheinRadius.xs)
            Button { publish() } label: {
                L06Label(CheinCopy(zh: "重试", en: "Retry"), style: .footnote, weight: .semibold)
                    .padding(.horizontal, CheinRadius.s)
                    .frame(minHeight: CheinRadius.l + 2)
                    .background(CheinColor.secondaryFill, in: Capsule())
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
            }
            .buttonStyle(L06ChannelViewsPressStyle())
            .disabled(busy)
        }
        .padding(.leading, CheinRadius.s)
        .padding(.trailing, CheinRadius.xs)
        .background(CheinColor.destructive.opacity(0.14), in: CheinRadius.continuous(CheinRadius.s))
        .padding(.horizontal, CheinSpace.side)
        .transition(.move(edge: .top).combined(with: .opacity))
    }

    private var rail: some View {
        VStack(spacing: CheinRadius.xs - 2) {
            L06Avatar(id: "me")
            Capsule()
                .fill(CheinColor.secondaryFill)
                .frame(width: 2)
                .frame(minHeight: CheinRadius.l + CheinRadius.s, maxHeight: .infinity)
            L06Avatar(id: "me")
                .scaleEffect(0.41)
                .frame(width: CheinRadius.m + 2, height: CheinRadius.m + 2)
                .opacity(0.45)
        }
        .frame(width: CheinHit.minimum)
    }

    private var column: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            HStack(spacing: CheinRadius.xs / 2) {
                L06Label(L06People.name("me"), weight: .semibold)
                if !editing {
                    Image(systemName: "chevron.right").font(.chein(.caption)).foregroundStyle(CheinColor.textTertiary)
                    Button { openSheet(.topic) } label: {
                        L06Label(topicLabel.isEmpty ? CheinCopy(zh: "社群或话题", en: "Community or topic") : CheinCopy(zh: topicLabel, en: topicLabel), weight: topicLabel.isEmpty ? nil : .semibold, color: topicLabel.isEmpty ? CheinColor.textTertiary : CheinColor.textPrimary)
                            .frame(minHeight: CheinHit.minimum, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(L06ChannelViewsPressStyle())
                    .accessibilityLabel(Text(CheinCopy(zh: "添加话题", en: "Add topic").text(lang)))
                }
            }
            .animation(CheinMotion.glass, value: topicLabel)
            TextField(CheinCopy(zh: "有什么新鲜事？", en: "What's new?").text(lang), text: $text, axis: .vertical)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .lineLimit(3...)
                .focused($typing)
                .disabled(busy)
                .accessibilityLabel(Text(CheinCopy(zh: "帖文内容", en: "Post content").text(lang)))
                .onChange(of: text) { _, value in
                    if value.count > 8000 {
                        text = String(value.prefix(8000))
                        session.toast("正文最多 8000 字", "Body up to 8,000 characters", haptic: .warning)
                    }
                    if canPublish { missingNote = false }
                }
            if editing {
                L06Label(CheinCopy(zh: "编辑时只能修改正文", en: "Only the body text can be edited"), style: .caption, color: CheinColor.textTertiary)
            } else {
                if !pics.isEmpty { picRow }
                chipRow
                toolRow
            }
        }
    }

    private var picRow: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: CheinRadius.xs) {
                    ForEach(Array(pics.enumerated()), id: \.element.id) { index, pic in
                        L06PostPhoto(index: pic.tone)
                            .frame(width: CheinSpace.rowHeight + CheinSpace.titleToContent * 2 - 2, height: CheinSpace.rowHeight * 2 + CheinRadius.m - 2)
                            .clipShape(CheinRadius.continuous(CheinRadius.s))
                            .contentShape(Rectangle())
                            .onTapGesture {
                                viewerIndex = index
                                typing = false
                                withAnimation(CheinMotion.push) { showViewer = true }
                                session.bump(.light)
                            }
                            .accessibilityLabel(Text(CheinCopy(zh: "查看大图", en: "View full-size image").text(lang)))
                            .accessibilityAddTraits(.isButton)
                            .overlay(alignment: .topTrailing) {
                                Button { removePic(pic.id) } label: {
                                    Image(systemName: "xmark")
                                        .font(.chein(.caption, weight: .bold))
                                        .foregroundStyle(CheinColor.textPrimary)
                                        .frame(width: CheinRadius.card, height: CheinRadius.card)
                                        .background(CheinColor.ground.opacity(0.6), in: Circle())
                                        .frame(width: CheinHit.minimum, height: CheinHit.minimum, alignment: .topTrailing)
                                        .padding(CheinRadius.xs / 2)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(L06ChannelViewsPressStyle())
                                .accessibilityLabel(Text(CheinCopy(zh: "删除这张图片", en: "Delete this image").text(lang)))
                            }
                            .id(pic.id)
                            .transition(.scale(scale: 0.6).combined(with: .opacity))
                    }
                }
                .padding(.vertical, CheinRadius.xs / 2)
            }
            .onChange(of: pics.count) { old, new in
                guard new > old, let last = pics.last else { return }
                withAnimation(CheinMotion.push) { proxy.scrollTo(last.id, anchor: .trailing) }
            }
        }
        .transition(.opacity)
    }

    @ViewBuilder
    private var chipRow: some View {
        let chips: [(String, String, String)] = [
            place.isEmpty ? nil : ("place", "mappin", place),
            activity.isEmpty ? nil : ("activity", "flag", activity)
        ].compactMap { $0 }
        if !chips.isEmpty {
            L06PostFlow(spacing: CheinRadius.xs) {
                ForEach(chips, id: \.0) { chip in
                    HStack(spacing: 0) {
                        Button { openChip(chip.0) } label: {
                            HStack(spacing: CheinRadius.xs / 2) {
                                Image(systemName: chip.1).font(.chein(.footnote))
                                L06Label(CheinCopy(zh: chip.2, en: chip.2), style: .footnote)
                            }
                            .frame(minHeight: CheinHit.minimum)
                        }
                        .buttonStyle(L06ChannelViewsPressStyle())
                        Button { clear(chip.0) } label: {
                            Image(systemName: "xmark")
                                .font(.chein(.caption, weight: .bold))
                                .foregroundStyle(CheinColor.textSecondary)
                                .frame(width: CheinHit.minimum - CheinRadius.xs, height: CheinHit.minimum)
                        }
                        .buttonStyle(L06ChannelViewsPressStyle())
                        .accessibilityLabel(Text(CheinCopy(zh: "清除\(chip.2)", en: "Clear \(chip.2)").text(lang)))
                    }
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.leading, CheinRadius.s)
                    .frame(minHeight: CheinSpace.sectionTop)
                    .background(CheinColor.secondaryFill, in: Capsule())
                    .overlay(Capsule().strokeBorder(CheinColor.secondaryFill, lineWidth: 0.5))
                    .transition(.scale(scale: 0.7).combined(with: .opacity))
                }
            }
        }
    }

    private var toolRow: some View {
        HStack(spacing: 0) {
            tool("photo", CheinCopy(zh: "图片", en: "Image")) { addPic() }
            tool("face.smiling", CheinCopy(zh: "贴纸", en: "Stickers")) { addPic() }
            tool("square.grid.2x2", CheinCopy(zh: "GIF", en: "GIF")) { session.toast("搜索 GIF", "Search GIFs", haptic: .selection) }
            tool("music.note", CheinCopy(zh: "音乐", en: "Music")) { session.toast("添加音乐", "Add music", haptic: .selection) }
            if !live {
                tool("ellipsis.circle", CheinCopy(zh: "更多", en: "More")) { placeMenu() }
            }
            Spacer(minLength: 0)
        }
        .padding(.leading, -CheinRadius.xs)
    }

    private func tool(_ icon: String, _ label: CheinCopy, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.chein(.title3))
                .foregroundStyle(CheinColor.textTertiary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(L06PostToolPress())
        .disabled(busy)
        .accessibilityLabel(Text(label.text(lang)))
    }

    private var footer: some View {
        VStack(alignment: .trailing, spacing: CheinRadius.xs / 2) {
            HStack(spacing: CheinRadius.s) {
                Button(action: visibilityMenu) {
                    HStack(spacing: CheinRadius.xs - 2) {
                        Image(systemName: "slider.horizontal.3")
                        L06Label(CheinCopy(zh: "帖子选项", en: "Post options"), style: .footnote, color: CheinColor.textTertiary)
                    }
                    .foregroundStyle(CheinColor.textTertiary)
                    .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(L06ChannelViewsPressStyle())
                if !editing {
                    Button(action: visibilityMenu) {
                        HStack(spacing: CheinRadius.xs / 2) {
                            Image(systemName: visibility == 3 ? "lock" : "globe")
                                .contentTransition(.symbolEffect(.replace))
                            L06Label(vis[visibility], style: .footnote, color: CheinColor.textSecondary)
                        }
                        .foregroundStyle(CheinColor.textSecondary)
                        .padding(.horizontal, CheinRadius.s)
                        .frame(minHeight: CheinRadius.l + CheinRadius.xs / 2)
                        .overlay(Capsule().strokeBorder(CheinColor.secondaryFill, lineWidth: 0.5))
                        .frame(minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(L06ChannelViewsPressStyle())
                    .accessibilityLabel(Text(CheinCopy(zh: "谁可以看", en: "Who can see").text(lang)))
                }
                Spacer(minLength: CheinRadius.xs)
                Text("\(text.count)/8000")
                    .font(.chein(.caption))
                    .monospacedDigit()
                    .foregroundStyle(text.count >= 8000 ? CheinColor.destructive : CheinColor.textTertiary)
                    .contentTransition(.numericText())
                Button(action: publish) {
                    ZStack {
                        if busy {
                            ProgressView()
                                .tint(CheinColor.primaryText)
                        } else {
                            Text((editing ? CheinCopy(zh: "保存", en: "Save") : CheinCopy(zh: "发布", en: "Publish")).text(lang))
                                .font(.chein(.subhead, weight: .semibold))
                                .foregroundStyle(CheinColor.primaryText)
                        }
                    }
                    .padding(.horizontal, CheinSpace.side + 2)
                    .frame(minWidth: CheinSpace.rowHeight + 2, minHeight: CheinRadius.l + CheinRadius.xs)
                    .background(CheinColor.primaryFill, in: Capsule())
                    .opacity(canPublish || busy ? 1 : 0.35)
                    .frame(minHeight: CheinHit.minimum)
                    .animation(CheinMotion.glass, value: canPublish)
                }
                .buttonStyle(L06ChannelViewsPressStyle())
                .accessibilityLabel(Text((editing ? CheinCopy(zh: "保存", en: "Save") : CheinCopy(zh: "发布", en: "Publish")).text(lang)))
                .accessibilityHint(Text(canPublish ? "" : CheinCopy(zh: "写点什么，或者加一张图片", en: "Write something, or add a photo").text(lang)))
            }
            if missingNote && !canPublish {
                L06Label(CheinCopy(zh: "写点什么，或者加一张图片", en: "Write something, or add a photo"), style: .footnote, color: CheinColor.textSecondary)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.s)
        .padding(.bottom, CheinSpace.side)
        .background(
            LinearGradient(colors: [CheinColor.surface.opacity(0), CheinColor.surface.opacity(0.95), CheinColor.surface], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea(edges: .bottom)
        )
        .animation(CheinMotion.glass, value: missingNote)
    }

    // MARK: - Actions (post.js CH.acts.cmp*)

    private func seed() {
        if live, let data = L06Live.data {
            guard data.isSignedIn else {
                phase = "signed-out"
                return
            }
            if let raw = route.params["edit"], let id = Int(raw), id > 0 {
                editing = true
                seedLiveEdit(id, data: data)
                return
            }
        }
        if let clubID = route.params["clubId"], club.isEmpty, let named = L06Lists.club(clubID) {
            club = named.title.text(lang)
        }
        if state == "draft", text.isEmpty, let first = session.drafts.first {
            text = first.text.text(lang)
            pics = (0..<first.pics).map { _ in nextPic() }
            place = first.id == "d1" ? (lang == .en ? "Old Dock" : "老码头") : first.place
        }
        if state == "edit" || route.params["edit"] != nil {
            editing = true
            if let id = route.params["edit"], let local = posts?.post(id: id) {
                text = posts?.edits[id] ?? local.text
                topic = local.topic
                place = local.place
                visibility = local.visibility
                pics = local.photos.compactMap { path in
                    L06PostPhoto.picks.firstIndex(of: path).map { L06PostPic(tone: $0) }
                }
                picSerial = pics.count
                return
            }
            if let id = route.params["edit"], let edited = posts?.edits[id] { text = edited }
            if text.isEmpty {
                text = lang == .en ? "Last night's Bund Night Walk was great. The third clue is at the Old Dock." : "昨晚的外滩夜行路线太好玩了，第三个线索在老码头。"
            }
        }
        if state == "submitting" { finishAfterWait(edit: editing) }
        if state == "normal" {
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(450))
                if phase == "normal" && sheet == nil && motionMenu == nil { typing = true }
            }
        }
    }

    private func nextPic() -> L06PostPic {
        picSerial += 1
        return L06PostPic(tone: picSerial - 1)
    }

    private func addPic() {
        if pics.count >= 9 {
            session.toast("最多 9 张图片", "Up to 9 images", haptic: .warning)
            return
        }
        stageMenu(nil, items: [
            L06MenuItem("从相册选择", "Choose from Photos") { appendPic() },
            L06MenuItem("拍摄", "Shoot") { appendPic() }
        ])
    }

    private func appendPic() {
        let pic = nextPic()
        withAnimation(CheinMotion.pop) { pics.append(pic) }
        missingNote = false
        session.bump(.light)
    }

    private func removePic(_ id: UUID) {
        withAnimation(CheinMotion.pop) { pics.removeAll { $0.id == id } }
        session.bump(.selection)
    }

    private func placeMenu() {
        let spots = [
            ("老码头", "Old Dock"),
            ("外滩源", "Waitanyuan"),
            ("四行仓库", "Four Banks Warehouse"),
            ("豫园", "Yu Garden"),
            ("武康大楼", "Wukang Mansion")
        ]
        stageMenu(CheinCopy(zh: "添加地点", en: "Add place"), items: spots.map { zh, en in
            L06MenuItem(zh, en) {
                withAnimation(CheinMotion.pop) { place = lang == .en ? en : zh }
                session.bump(.selection)
            }
        })
    }

    private func openChip(_ key: String) {
        switch key {
        case "place": placeMenu()
        case "activity": openSheet(.activity)
        case "topic": openSheet(.topic)
        default: openSheet(.club)
        }
    }

    private func clear(_ key: String) {
        withAnimation(CheinMotion.pop) {
            switch key {
            case "place": place = ""
            case "activity": activity = ""
            case "topic": topic = ""
            default: club = ""
            }
        }
        session.bump(.selection)
    }

    private func visibilityMenu() {
        stageMenu(CheinCopy(zh: "谁可以看", en: "Who can see"), items: vis.enumerated().map { index, item in
            L06MenuItem((index == visibility ? "✓ " : "") + item.zh, (index == visibility ? "✓ " : "") + item.en) {
                visibility = index
                session.toast("可见范围：\(item.zh)", "Visible to: \(item.en)", haptic: .selection)
            }
        })
    }

    private func moreMenu() {
        stageMenu(nil, items: [
            L06MenuItem("定时发布", "Scheduled publishing") { session.toast("已设置：今天 19:00 发布", "Set: Publishes today at 19:00") },
            L06MenuItem("添加地点", "Add place") { placeMenu() },
            L06MenuItem("关联活动", "Linked event") { openSheet(.activity) },
            L06MenuItem("发到俱乐部", "Post to club") { openSheet(.club) }
        ])
    }

    private func viewerMore() {
        stageMenu(nil, items: [
            L06MenuItem("保存图片", "Save image") { session.toast("已保存到相册", "Saved to Photos") },
            L06MenuItem("识别图中二维码", "Scan QR code in image") { session.toast("未识别到二维码", "No QR code detected", haptic: .warning) },
            L06MenuItem("举报", "Report") {
                showViewer = false
                session.report()
            }
        ])
    }

    private func cancel() {
        cancelSubmission()
        if editing || !canPublish {
            session.back()
            return
        }
        stageMenu(CheinCopy(zh: "要保存为草稿吗？", en: "Save as draft?"), items: [
            L06MenuItem("保存草稿", "Save draft") {
                session.drafts.insert(L06Draft(id: UUID().uuidString, text: CheinCopy(zh: text.isEmpty ? "（图片）" : text, en: text.isEmpty ? "(Photo)" : text), when: CheinCopy(zh: "刚刚", en: "Just now"), pics: pics.count, place: place), at: 0)
                session.toast("已存入草稿箱", "Saved to Drafts")
                session.back()
            },
            L06MenuItem("不保存", "Don't save", destructive: true) { session.back() }
        ])
    }

    private func publish() {
        guard !busy else { return }
        if live {
            livePublish()
            return
        }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard canPublish else {
            missingNote = true
            session.toast("写点什么，或者加一张图片", "Write something, or add a photo", haptic: .warning)
            return
        }
        if trimmed.count > 8000 {
            session.toast("正文最多 8000 字", "Body up to 8,000 characters", haptic: .warning)
            return
        }
        typing = false
        session.bump(.medium)
        phase = "submitting"
        finishAfterWait(edit: editing)
    }

    // MARK: - Live publishing (L06MessagesData → the session's Square workspace)

    private func seedLiveEdit(_ id: Int, data: any L06MessagesData) {
        Task { @MainActor in
            let result: CheinLoad<String> = await data.editablePost(id: id)
            switch result {
            case .loaded(let body):
                if text.isEmpty { text = body }
            case .loading:
                break
            case .empty, .failed:
                session.toast("没能读取这条帖文", "Couldn't load this post", haptic: .warning)
                session.back()
            }
        }
    }

    private var liveVisibility: L06PostComposeVisibility {
        switch visibility {
        case 1: return .followers
        case 2: return .clubMembers
        case 3: return .onlyMe
        default: return .everyone
        }
    }

    private func livePublish() {
        guard let data = L06Live.data else { return }
        let body = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !body.isEmpty else {
            missingNote = true
            session.toast("写点什么再发布", "Write something before posting", haptic: .warning)
            return
        }
        if !pics.isEmpty {
            session.toast("图片暂时不能随帖发布，请先移除图片", "Photos can't be posted yet. Remove them first.", haptic: .warning)
            return
        }
        if body.count > 5000 {
            session.toast("正文最多 5000 字", "Body up to 5,000 characters", haptic: .warning)
            return
        }
        let audience = liveVisibility
        if audience == .clubMembers {
            session.toast("暂不支持仅俱乐部成员可见，请换一个可见范围", "Club-members-only isn't available yet. Pick another audience.", haptic: .warning)
            return
        }
        let editID: Int? = editing ? route.params["edit"].flatMap { Int($0) } : nil
        typing = false
        session.bump(.medium)
        phase = "submitting"
        submission?.cancel()
        submission = Task { @MainActor in
            let prepared: L06PostComposePrepared = await data.preparePost(body: body, visibility: audience, editingPostID: editID)
            guard !Task.isCancelled, phase == "submitting" else { return }
            submission = nil
            switch prepared {
            case .ready(let guideline):
                if let guideline {
                    // The community guideline must be accepted explicitly before the post goes out.
                    phase = "normal"
                    livePrepared = true
                    let notice: CheinCopy = guideline.text.isEmpty ? CheinCopy(zh: "发布前请阅读并同意社区公约（第 \(guideline.id) 版）。", en: "Read and agree to the community guidelines (version \(guideline.id)) before posting.") : CheinCopy(zh: guideline.text, en: guideline.text)
                    motionDialog = L06Dialog(title: CheinCopy(zh: "社区公约", en: "Community guidelines"), message: notice,
                                             confirm: CheinCopy(zh: "同意并发布", en: "Agree and post")) {
                        liveConfirm(accept: true, data: data)
                    }
                    session.bump(.warning)
                } else {
                    liveConfirm(accept: false, data: data)
                }
            case .signedOut:
                phase = "signed-out"
            case .unavailable:
                phase = "normal"
                session.toast("暂时无法发帖", "Posting isn't available right now", haptic: .warning)
            case .invalid:
                phase = "normal"
                session.toast("帖文内容不符合发布要求", "This post doesn't meet the posting requirements", haptic: .warning)
            case .failed:
                phase = "failed"
                session.toast("发布失败，请重试", "Couldn't publish. Please try again.", haptic: .error)
            }
        }
    }

    private func dropLivePrepared() {
        guard livePrepared else { return }
        livePrepared = false
        L06Live.data?.cancelPost()
    }

    private func liveConfirm(accept: Bool, data: any L06MessagesData) {
        livePrepared = false
        phase = "submitting"
        submission?.cancel()
        let wasEditing = editing
        submission = Task { @MainActor in
            let result: L06PostComposeResult = await data.confirmPost(acceptGuideline: accept)
            guard !Task.isCancelled else { return }
            submission = nil
            switch result {
            case .published, .underReview:
                let review: Bool
                if case .underReview = result { review = true } else { review = false }
                if wasEditing {
                    session.toast("已保存修改", "Changes saved")
                    session.back()
                    return
                }
                sealOn = false
                autoFeed = !review
                phase = review ? "review" : "success"
            case .signedOut:
                phase = "signed-out"
            case .unavailable:
                phase = "normal"
                session.toast("暂时无法发帖", "Posting isn't available right now", haptic: .warning)
            case .stale:
                phase = "normal"
                session.toast("内容有更新，请重新发布", "Something changed. Please post again.", haptic: .warning)
            case .failed:
                phase = "failed"
                session.toast("发布失败，请重试", "Couldn't publish. Please try again.", haptic: .error)
            }
        }
    }

    private func cancelSubmission() {
        submission?.cancel()
        submission = nil
        if busy { phase = "normal" }
    }

    private func finishAfterWait(edit: Bool) {
        submission?.cancel()
        let owner = posts
        let body = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let photos = pics.map { L06PostPhoto(index: $0.tone).path }
        let location = club.isEmpty ? place : club
        submission = Task { @MainActor [visibility, topic] in
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled, session.stack.last?.id == route.id, posts === owner,
                  phase == "submitting" else { return }
            submission = nil
            guard session.edge == 0 else {
                phase = "normal"
                return
            }
            if failOnce {
                failOnce = false
                phase = "failed"
                session.toast("发布失败，请重试", "Couldn't publish. Please try again.", haptic: .error)
                return
            }
            if edit {
                if let id = route.params["edit"], !body.isEmpty { posts?.edit(id: id, text: body) }
                session.toast("已保存修改", "Changes saved")
                session.back()
                return
            }
            let review = visibility == 0 && photos.count > 3
            if !body.isEmpty || !photos.isEmpty {
                posts?.save(CheinLocalPost(id: "np" + UUID().uuidString, text: body, topic: topic,
                                           place: location, photos: photos, visibility: visibility, review: review))
            }
            sealOn = false
            autoFeed = !review
            phase = review ? "review" : "success"
        }
    }

    /// post.js gotoFeed: `P.nav.switchTab('posts')` + 已发布到 帖文 — the 帖文 root (post-feed, L01) opens with the new post on top.
    private func goFeed() {
        autoFeed = false
        let message = CheinCopy(zh: "已发布到 帖文", en: "Published to Posts")
        if let rootTab {
            rootTab("post-feed", nil, message)
        } else {
            session.go(CheinLink.to("post-feed"))
            session.toast(message)
        }
    }

    private func open(_ id: String, outcome: CheinCopy? = nil) {
        if id == "clubs" {
            autoFeed = false
            if let rootTab { rootTab("clubs", nil, outcome); return }
        }
        session.go(CheinLink.to(id), outcome: outcome)
    }

    private func reset() {
        text = ""
        pics = []
        place = ""
        activity = ""
        topic = ""
        club = ""
        visibility = 0
        editing = false
        missingNote = false
        sealOn = false
        phase = "normal"
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(450))
            if phase == "normal" { typing = true }
        }
    }

    // MARK: - Sheets (post.js sheets: drafts / activity / topic / club)

    @ViewBuilder
    private func composeSheet(_ item: ComposeSheet) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            HStack {
                CheinGlassClose { sheet = nil }
                Spacer()
                L06Label(item.title, style: .title3, weight: .bold)
                Spacer()
                Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
            .l06HeaderDrag()
            switch item {
            case .drafts:
                draftsList
            case .activity:
                ForEach(L06Lists.activities) { item in
                    pickRow(icon: "flag", title: item.title, detail: item.detail, on: activity == item.title.text(lang)) {
                        withAnimation(CheinMotion.pop) { activity = item.title.text(lang) }
                        sheet = nil
                        session.bump(.selection)
                    }
                }
                L06Label(CheinCopy(zh: "只显示你参加过或主办的活动", en: "Shows only events you joined or hosted"), style: .footnote, color: CheinColor.textTertiary, alignment: .center)
                    .frame(maxWidth: .infinity)
            case .topic:
                L06PostFlow(spacing: CheinRadius.xs) {
                    ForEach(L06Lists.topicTags, id: \.zh) { tag in
                        Button {
                            topic = tag.text(lang)
                            sheet = nil
                            session.bump(.selection)
                        } label: {
                            L06Label(tag, style: .footnote, weight: .semibold, color: topic == tag.text(lang) ? CheinColor.primaryText : CheinColor.textPrimary)
                                .padding(.horizontal, CheinRadius.m)
                                .frame(minHeight: CheinHit.minimum - CheinRadius.xs / 2)
                                .background(topic == tag.text(lang) ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
                                .frame(minHeight: CheinHit.minimum)
                        }
                        .buttonStyle(L06ChannelViewsPressStyle())
                    }
                }
                L06Editor(prompt: CheinCopy(zh: "自定义话题，例如：城市夜跑", en: "Custom topic, e.g. city night run"), text: $customTopic)
                    .onSubmit(addCustomTopic)
                    .onChange(of: customTopic) { _, value in
                        if value.count > 12 { customTopic = String(value.prefix(12)) }
                    }
                CheinButton(CheinCopy(zh: "添加", en: "Add").text(lang), enabled: !customTopic.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, disabledReason: CheinCopy(zh: "请输入话题", en: "Enter a topic").text(lang)) { addCustomTopic() }
            case .club:
                ForEach(L06Lists.clubs) { item in
                    pickRow(icon: "person.3", title: item.title, detail: item.detail, on: club == item.title.text(lang)) {
                        withAnimation(CheinMotion.pop) { club = item.title.text(lang) }
                        sheet = nil
                        session.bump(.selection)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    @ViewBuilder
    private var draftsList: some View {
        if session.drafts.isEmpty {
            L06PostStateBox(icon: "doc.text", title: CheinCopy(zh: "还没有草稿", en: "No drafts yet"))
                .padding(.horizontal, -CheinSpace.side)
                .transition(.opacity)
        } else {
            VStack(spacing: 0) {
                ForEach(session.drafts) { draft in
                    HStack(spacing: CheinRadius.s) {
                        Button { pickDraft(draft) } label: {
                            VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                                L06Label(draft.text, weight: .semibold)
                                L06Label(CheinCopy(zh: "\(draft.when.zh)\(draft.pics > 0 ? " · \(draft.pics) 张图片" : "")", en: "\(draft.when.en)\(draft.pics > 0 ? " · \(draft.pics) \(draft.pics == 1 ? "photo" : "photos")" : "")"), style: .footnote, color: CheinColor.textSecondary)
                            }
                            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(L06ChannelViewsPressStyle())
                        Button { deleteDraft(draft) } label: {
                            Image(systemName: "trash")
                                .font(.chein(.body))
                                .foregroundStyle(CheinColor.textPrimary)
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                .background(CheinColor.secondaryFill, in: Circle())
                        }
                        .buttonStyle(L06ChannelViewsPressStyle())
                        .accessibilityLabel(Text(CheinCopy(zh: "删除草稿", en: "Delete draft").text(lang)))
                    }
                    .padding(.vertical, CheinRadius.xs / 2)
                    .transition(.asymmetric(insertion: .opacity, removal: .move(edge: .leading).combined(with: .opacity)))
                }
            }
        }
    }

    private func pickRow(icon: String, title: CheinCopy, detail: CheinCopy, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: CheinRadius.s) {
                Image(systemName: icon)
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
                VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                    L06Label(title, weight: .semibold)
                    L06Label(detail, style: .footnote, color: CheinColor.textSecondary)
                }
                Spacer(minLength: CheinRadius.xs)
                if on {
                    Image(systemName: "checkmark")
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                }
            }
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(L06ChannelViewsPressStyle())
    }

    private func pickDraft(_ draft: L06Draft) {
        text = draft.text.text(lang)
        pics = (0..<draft.pics).map { _ in nextPic() }
        place = draft.place
        activity = ""
        sheet = nil
        phase = "normal"
        missingNote = false
        session.toast("已恢复草稿", "Draft restored")
    }

    private func addCustomTopic() {
        let raw = customTopic.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else {
            session.toast("请输入话题", "Enter a topic", haptic: .warning)
            return
        }
        let bare = raw.hasPrefix("#") ? String(raw.dropFirst()) : raw
        topic = "#\(bare)"
        customTopic = ""
        sheet = nil
        session.bump(.selection)
    }

    private func deleteDraft(_ draft: L06Draft) {
        guard let index = session.drafts.firstIndex(where: { $0.id == draft.id }) else { return }
        withAnimation(CheinMotion.push) { session.drafts.remove(at: index) }
        session.offerUndo(CheinCopy(zh: "草稿已删除", en: "Draft deleted")) { [weak session] in
            guard let session else { return }
            withAnimation(CheinMotion.push) { session.drafts.insert(draft, at: min(index, session.drafts.count)) }
        }
    }
}

private struct L06PostPic: Identifiable, Equatable {
    let id = UUID()
    let tone: Int
}

private struct L06PostToolPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.85 : 1)
            .brightness(configuration.isPressed ? 0.25 : 0)
            .animation(CheinMotion.pop, value: configuration.isPressed)
    }
}

struct L06Draft: Identifiable {
    let id: String
    let text: CheinCopy
    let when: CheinCopy
    let pics: Int
    var place = ""
}

private enum ComposeSheet: String, Identifiable {
    case drafts, activity, topic, club
    var id: String { rawValue }
    var title: CheinCopy {
        switch self {
        case .drafts: CheinCopy(zh: "草稿箱", en: "Drafts")
        case .activity: CheinCopy(zh: "选择活动", en: "Choose an event")
        case .topic: CheinCopy(zh: "添加话题", en: "Add topic")
        case .club: CheinCopy(zh: "发到俱乐部", en: "Post to club")
        }
    }
}
