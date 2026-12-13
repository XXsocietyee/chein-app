import SwiftUI
import CheinDesign

@MainActor
struct PostDetailView: View {
    @EnvironmentObject private var session: L06Session
    @Environment(\.cheinLang) private var lang
    let state: String
    @State private var phase = "normal"
    @State private var postID = "th-a"
    @State private var liked = false
    @State private var likeCount = 0
    @State private var reposted = false
    @State private var repostCount = 0
    @State private var commentCount = 0
    @State private var following = false
    @State private var faved = false
    @State private var sortNewest = false
    @State private var draft = ""
    @State private var replies: [ThreadReply] = []
    @State private var legacy: [L06Comment] = []
    @State private var showViewer = false
    @State private var viewerIndex = 0
    @State private var replyID: String?
    @State private var replyDraft = ""
    @State private var showShare = false
    @State private var motionMenu: L06Menu?
    @State private var motionDialog: L06Dialog?
    @State private var viewerOn = false
    @State private var heartPop = false
    @FocusState private var writing: Bool

    private var showsThreads: Bool {
        !["loading", "error", "gone", "missing", "closed", "empty", "signed-out"].contains(phase)
    }

    var body: some View {
        L06Page(title: CheinCopy(zh: "帖文", en: "Post"), large: false, trailing: {
            if showsThreads {
                HStack(spacing: 0) {
                    L06IconButton(systemName: "bell", label: CheinCopy(zh: "通知", en: "Notifications")) {
                        session.toast("已开启这条帖文的通知", "Notifications on for this post")
                    }
                    L06IconButton(systemName: "ellipsis", label: CheinCopy(zh: "更多", en: "More")) { navMore() }
                }
            } else {
                EmptyView()
            }
        }) {
            if showsStatus {
                statusView
            } else if phase == "signed-out" {
                legacyThread
            } else {
                threads
            }
        }
        .onAppear(perform: load)
        .l06EdgeBack()
        .overlay {
            L06DragSheet(isPresented: $showViewer, recessed: motionMenu != nil || motionDialog != nil || showShare) { viewer }
            L06DragSheet(isPresented: replyPresented, recessed: motionMenu != nil || motionDialog != nil) { replySheet }
            L06DragSheet(isPresented: $showShare, recessed: motionMenu != nil || motionDialog != nil) { L06ShareSurface { showShare = false } }
            L06MotionChrome(menu: $motionMenu, dialog: $motionDialog)
        }
        .onChange(of: showViewer) { _, on in
            viewerOn = false
            if on { withAnimation(CheinMotion.push) { viewerOn = true } }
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

    private var showsStatus: Bool {
        ["loading", "error", "gone", "missing", "closed", "empty"].contains(phase)
    }

    @ViewBuilder
    private var statusView: some View {
        switch phase {
        case "loading":
            L06Skeleton(rows: 4)
        case "error":
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L06Label(CheinCopy(zh: "动态加载失败", en: "Couldn't load updates"), style: .title3, weight: .bold)
                L06Label(CheinCopy(zh: "网络开小差了，请稍后重试", en: "Connection hiccup. Please try again."), style: .body, color: CheinColor.textSecondary)
                CheinButton(CheinCopy(zh: "重试", en: "Retry").text(lang)) { retryFromError() }
                CheinButton(CheinCopy(zh: "返回上一页", en: "Back to previous page").text(lang), kind: .secondary) { session.back() }
            }
            .padding(CheinSpace.side)
        case "gone":
            L06Status(title: CheinCopy(zh: "链接已失效", en: "Link has expired"), actionTitle: CheinCopy(zh: "返回", en: "Back")) { session.back() }
        case "missing":
            L06Status(title: CheinCopy(zh: "没有找到这条帖文", en: "Couldn't find this post"), actionTitle: CheinCopy(zh: "返回上一页", en: "Back to previous page")) { session.back() }
        case "closed":
            L06Status(title: CheinCopy(zh: "社区暂未开放", en: "Community isn’t open yet"), actionTitle: CheinCopy(zh: "返回上一页", en: "Back to previous page")) { session.back() }
        default:
            L06Status(title: CheinCopy(zh: "这条帖文暂不可用", en: "This post is unavailable right now"), actionTitle: CheinCopy(zh: "返回上一页", en: "Back to previous page")) { session.back() }
        }
    }

    private var threads: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    L06Label(CheinCopy(zh: "\(viewCount) 次浏览", en: "\(viewCount) views"), style: .caption, color: CheinColor.textTertiary)
                        .frame(maxWidth: .infinity)
                    threadPost(post, reply: false)
                    topicRow
                    sortRow
                    replyList
                }
                .padding(.bottom, CheinSpace.side)
            }
            replyBar
        }
    }

    private var topicRow: some View {
        Button { open("search") } label: {
            HStack(spacing: CheinRadius.xs) {
                Image(systemName: "magnifyingglass")
                L06Label(post.topic, style: .footnote, weight: .semibold)
                L06Label(CheinCopy(zh: "· 5,143 篇帖文", en: "· 5,143 posts"), style: .footnote, color: CheinColor.textTertiary)
                Spacer(minLength: CheinRadius.xs)
                Image(systemName: "chevron.right")
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            .foregroundStyle(CheinColor.textPrimary)
            .padding(.vertical, CheinRadius.s)
            .frame(minHeight: CheinHit.minimum)
        }
        .buttonStyle(L06ChannelViewsPressStyle())
        .padding(.horizontal, CheinSpace.side)
    }

    private var sortRow: some View {
        HStack {
            Button {
                stageMenu(CheinCopy(zh: "排序方式", en: "Sort by"), items: [
                    L06MenuItem("最相关", "Most relevant") {
                        sortNewest = false
                        session.toast("按最相关排序", "Sort by most relevant", haptic: .selection)
                    },
                    L06MenuItem("最新", "Newest") {
                        sortNewest = true
                        session.toast("按最新排序", "Sort by newest", haptic: .selection)
                    }
                ])
            } label: {
                HStack(spacing: CheinRadius.xs) {
                    L06Label(sortNewest ? CheinCopy(zh: "最新", en: "Newest") : CheinCopy(zh: "最相关", en: "Most relevant"), weight: .semibold)
                    Image(systemName: "chevron.down").font(.chein(.caption, weight: .semibold))
                }
                .foregroundStyle(CheinColor.textPrimary)
                .frame(minHeight: CheinHit.minimum)
            }
            .buttonStyle(L06ChannelViewsPressStyle())
            Spacer()
            Button { open("notifications") } label: {
                HStack(spacing: CheinRadius.xs) {
                    L06Label(CheinCopy(zh: "查看动态", en: "View updates"), style: .footnote, color: CheinColor.textTertiary)
                    Image(systemName: "chevron.right").font(.chein(.caption)).foregroundStyle(CheinColor.textTertiary)
                }
                .frame(minHeight: CheinHit.minimum)
            }
            .buttonStyle(L06ChannelViewsPressStyle())
        }
        .padding(.horizontal, CheinSpace.side)
    }

    @ViewBuilder
    private var replyList: some View {
        if phase == "comments-empty" && replies.isEmpty {
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                L06Label(CheinCopy(zh: "还没有回复", en: "No replies yet"), style: .subhead, weight: .semibold)
                L06Label(CheinCopy(zh: "来做第一个回复的人", en: "Be the first to reply"), style: .footnote, color: CheinColor.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(CheinSpace.side)
        } else if phase == "comments-error" && replies.isEmpty {
            L06Status(title: CheinCopy(zh: "回复没能加载", en: "Couldn't load replies"), actionTitle: CheinCopy(zh: "重试", en: "Retry")) {
                phase = "normal"
                replies = Self.replies(for: postID)
            }
        } else {
            ForEach(replies) { reply in
                threadPost(replyPost(reply), reply: true)
            }
        }
    }

    private var replyBar: some View {
        HStack(spacing: CheinRadius.s) {
            L06Avatar(id: "me")
            TextField(CheinCopy(zh: "回复 \(post.name.zh)…", en: "Reply to \(post.name.en)…").text(lang), text: $draft)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .submitLabel(.send)
                .focused($writing)
                .onSubmit(sendReply)
                .accessibilityLabel(Text(CheinCopy(zh: "添加回复", en: "Add a reply").text(lang)))
            barIcon("photo", CheinCopy(zh: "图片", en: "Image")) { session.toast("打开相册", "Open Photos") }
            barIcon("gift", CheinCopy(zh: "GIF", en: "GIF")) { session.toast("搜索 GIF", "Search GIFs") }
            barIcon("arrow.up.left.and.arrow.down.right", CheinCopy(zh: "展开编辑", en: "Expand to edit")) { open("post-compose") }
        }
        .padding(.horizontal, CheinRadius.s)
        .padding(.vertical, CheinRadius.xs)
        .background(.ultraThinMaterial, in: Capsule())
        .padding(.horizontal, CheinRadius.s)
        .padding(.bottom, CheinRadius.s)
    }

    private func barIcon(_ name: String, _ label: CheinCopy, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: name)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
        }
        .buttonStyle(L06ChannelViewsPressStyle())
        .accessibilityLabel(Text(label.text(lang)))
    }

    private func threadPost(_ item: DetailPost, reply: Bool) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            HStack(alignment: .center, spacing: CheinRadius.s) {
                ZStack(alignment: .bottomTrailing) {
                    Button { openProfile(item) } label: { L06Avatar(id: item.authorID) }
                        .buttonStyle(L06ChannelViewsPressStyle())
                    if !item.mine && !reply {
                        Button { toggleFollow() } label: {
                            Image(systemName: following ? "checkmark" : "plus")
                                .font(.chein(.caption, weight: .bold))
                                .foregroundStyle(following ? CheinColor.textPrimary : CheinColor.primaryText)
                                .frame(width: CheinRadius.card, height: CheinRadius.card)
                                .background(following ? CheinColor.accent : CheinColor.primaryFill, in: Circle())
                                .rotationEffect(.degrees(following ? 360 : 0))
                                .animation(CheinMotion.pop, value: following)
                                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                        }
                        .buttonStyle(L06ChannelViewsPressStyle())
                        .offset(x: CheinRadius.xs, y: CheinRadius.xs)
                        .accessibilityLabel(Text(CheinCopy(zh: "关注 \(item.name.zh)", en: "Follow \(item.name.en)").text(lang)))
                    }
                }
                Button { openProfile(item) } label: {
                    HStack(spacing: CheinRadius.xs) {
                        L06Label(item.name, weight: .semibold)
                        if item.verified {
                            Image(systemName: "checkmark.seal.fill").foregroundStyle(CheinColor.accent)
                        }
                        if !item.topic.zh.isEmpty && !reply {
                            Image(systemName: "chevron.right").font(.chein(.caption)).foregroundStyle(CheinColor.textTertiary)
                            L06Label(item.topic, weight: .semibold)
                        }
                        L06Label(item.when, style: .footnote, color: CheinColor.textTertiary)
                    }
                }
                .buttonStyle(L06ChannelViewsPressStyle())
                Spacer(minLength: CheinRadius.xs)
                if !reply {
                    L06IconButton(systemName: "ellipsis", label: CheinCopy(zh: "更多", en: "More")) { postMore() }
                }
            }
            L06Label(item.text)
            if item.images > 0 && phase != "no-media" {
                mediaRow(count: item.images)
                if !reply {
                    L06Label(item.topic, style: .caption, color: CheinColor.textTertiary)
                }
            }
            if reply {
                likeOnly(item)
            } else {
                actionRow
            }
        }
        .padding(CheinSpace.side)
        .l06Hold { holdMenu(item) }
    }

    private func holdMenu(_ item: DetailPost) {
        stageMenu(item.name, items: [
            L06MenuItem("分享", "Share") { stageShare() },
            L06MenuItem("收藏", "Save") { session.toast("已收藏，可在 我的 → 收藏 查看", "Saved. Find it in Me → Saved") },
            L06MenuItem("复制链接", "Copy link") { session.copyLink() },
            L06MenuItem("不感兴趣", "Not interested") { session.toast("将减少类似内容", "You'll see less like this") },
            L06MenuItem("举报", "Report", destructive: true) { open("report") }
        ])
    }

    private func mediaRow(count: Int) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: CheinRadius.xs) {
                ForEach(0..<count, id: \.self) { index in
                    Image(systemName: Self.symbols[index % Self.symbols.count])
                        .font(.chein(.title2))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: count == 1 ? CheinSpace.rowHeight * 4 + CheinRadius.m : CheinSpace.side * 10, height: count == 1 ? CheinSpace.rowHeight * 3 + CheinRadius.s : CheinSpace.sectionTop * 7)
                        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
                        .onTapGesture(count: 2) { like(force: true) }
                        .onTapGesture(count: 1) {
                            viewerIndex = index
                            showViewer = true
                        }
                        .accessibilityLabel(Text(CheinCopy(zh: "查看大图", en: "View full-size image").text(lang)))
                        .accessibilityAddTraits(.isButton)
                }
            }
        }
    }

    private var actionRow: some View {
        HStack(spacing: CheinRadius.xs) {
            countButton(liked ? "heart.fill" : "heart", countText(likeCount), CheinCopy(zh: "赞", en: "Like"), tint: liked ? CheinColor.destructive : CheinColor.textSecondary) { like(force: false) }
            countButton("bubble.right", countText(commentCount), CheinCopy(zh: "回复", en: "Reply"), tint: CheinColor.textSecondary) { writing = true }
            countButton("arrow.triangle.2.circlepath", countText(repostCount), CheinCopy(zh: "转发", en: "Repost"), tint: reposted ? CheinColor.success : CheinColor.textSecondary) { repost() }
            countButton("paperplane", countText(post.shares), CheinCopy(zh: "分享", en: "Share"), tint: CheinColor.textSecondary) { stageShare() }
        }
    }

    private func likeOnly(_ item: DetailPost) -> some View {
        Button {
            guard let index = replies.firstIndex(where: { $0.id == item.id }) else { return }
            replies[index].liked.toggle()
            replies[index].likes += replies[index].liked ? 1 : -1
            session.bump(.light)
        } label: {
            HStack(spacing: CheinRadius.xs) {
                Image(systemName: (replies.first { $0.id == item.id }?.liked ?? false) ? "heart.fill" : "heart")
                Text(countText(replies.first { $0.id == item.id }?.likes ?? item.likes))
                    .font(.chein(.footnote))
            }
            .foregroundStyle((replies.first { $0.id == item.id }?.liked ?? false) ? CheinColor.destructive : CheinColor.textSecondary)
            .frame(minHeight: CheinHit.minimum)
        }
        .buttonStyle(L06ChannelViewsPressStyle())
        .accessibilityLabel(Text(CheinCopy(zh: "赞", en: "Like").text(lang)))
    }

    private func countButton(_ icon: String, _ value: String, _ label: CheinCopy, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: CheinRadius.xs) {
                Image(systemName: icon)
                    .scaleEffect(icon.contains("heart") && liked ? 1.28 : 1)
                    .rotationEffect(.degrees(icon.contains("arrow.triangle") && reposted ? 360 : 0))
                    .animation(CheinMotion.pop, value: liked)
                    .animation(CheinMotion.pop, value: reposted)
                if !value.isEmpty { Text(value).font(.chein(.footnote)) }
            }
            .foregroundStyle(tint)
            .frame(minHeight: CheinHit.minimum)
        }
        .buttonStyle(L06ChannelViewsPressStyle())
        .accessibilityLabel(Text(label.text(lang)))
    }

    private var legacyThread: some View {
        let item = legacyPost
        return ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                HStack(spacing: CheinRadius.s) {
                    Button { legacyAvatar() } label: { L06Avatar(id: item.authorID) }.buttonStyle(L06ChannelViewsPressStyle())
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        L06Label(item.name, weight: .semibold)
                        L06Label(item.when, style: .footnote, color: CheinColor.textSecondary)
                    }
                    Spacer(minLength: CheinRadius.xs)
                    if !item.mine {
                        CheinButton(CheinCopy(zh: "关注", en: "Follow").text(lang)) { open("login") }
                    }
                    L06IconButton(systemName: "ellipsis", label: CheinCopy(zh: "更多操作", en: "More actions")) { open("login") }
                }
                L06Label(item.text)
                if item.images > 0 {
                    mediaRow(count: item.images)
                }
                HStack(spacing: CheinSpace.side) {
                    countButton("heart", "", CheinCopy(zh: "点赞", en: "Like"), tint: CheinColor.textPrimary) { open("login") }
                    countButton("bubble.right", countText(legacy.filter { !$0.deleted }.count), CheinCopy(zh: "评论", en: "Comment"), tint: CheinColor.textPrimary) { open("login") }
                    countButton(faved ? "star.fill" : "star", "", CheinCopy(zh: "收藏帖文", en: "Save post"), tint: CheinColor.textPrimary) { open("login") }
                    countButton("square.and.arrow.up", "", CheinCopy(zh: "转发帖文", en: "Repost post"), tint: CheinColor.textPrimary) { stageShare() }
                }
                ForEach(legacy) { comment in
                    legacyRow(comment)
                }
                L06Label(CheinCopy(zh: "— 没有更多评论了 —", en: "— No more comments —"), style: .footnote, color: CheinColor.textTertiary)
                    .frame(maxWidth: .infinity)
                CheinButton(CheinCopy(zh: "登录后参与评论", en: "Log in to join the comments").text(lang), kind: .secondary) { open("login") }
            }
            .padding(CheinSpace.side)
        }
    }

    private func legacyRow(_ comment: L06Comment) -> some View {
        HStack(alignment: .top, spacing: CheinRadius.s) {
            if comment.deleted {
                L06Label(CheinCopy(zh: "该评论已删除", en: "This comment has been deleted"), color: CheinColor.textSecondary)
            } else {
                L06Avatar(id: comment.who)
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    HStack {
                        L06Label(comment.who == "me" ? L06People.name("me") : L06People.name(comment.who), weight: .semibold)
                        L06Label(comment.time, style: .footnote, color: CheinColor.textTertiary)
                    }
                    L06Label(comment.text)
                    if !comment.subs.isEmpty {
                        ForEach(comment.subs) { sub in
                            L06Label(CheinCopy(zh: "\(sub.name.zh)：\(sub.text.zh)", en: "\(sub.name.en): \(sub.text.en)"), style: .footnote)
                        }
                    }
                    HStack(spacing: CheinRadius.s) {
                        Button { likeComment(comment.id) } label: {
                            Image(systemName: comment.liked ? "heart.fill" : "heart")
                                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                        }
                        .buttonStyle(L06ChannelViewsPressStyle())
                        .accessibilityLabel(Text(CheinCopy(zh: "点赞评论，当前 \(comment.likes)", en: "Like comment, currently \(comment.likes)").text(lang)))
                        Button {
                            replyDraft = ""
                            replyID = comment.id
                        } label: {
                            Image(systemName: "bubble.right")
                                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                        }
                        .buttonStyle(L06ChannelViewsPressStyle())
                        .accessibilityLabel(Text(CheinCopy(zh: "回复评论", en: "Reply to comment").text(lang)))
                        if comment.who == "me" {
                            Button { deleteComment(comment) } label: {
                                L06Label(CheinCopy(zh: "删除", en: "Delete"), style: .footnote)
                                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                            }
                            .buttonStyle(L06ChannelViewsPressStyle())
                            .accessibilityLabel(Text(CheinCopy(zh: "删除评论", en: "Delete comment").text(lang)))
                        } else {
                            if !comment.follow {
                                Button { followComment(comment) } label: {
                                    Image(systemName: "plus")
                                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                                }
                                .buttonStyle(L06ChannelViewsPressStyle())
                                .accessibilityLabel(Text(CheinCopy(zh: "关注：\(L06People.name(comment.who).zh)", en: "Follow: \(L06People.name(comment.who).en)").text(lang)))
                            }
                            Button { open("report") } label: {
                                L06Label(CheinCopy(zh: "举报", en: "Report"), style: .footnote)
                                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                            }
                            .buttonStyle(L06ChannelViewsPressStyle())
                            .accessibilityLabel(Text(CheinCopy(zh: "举报评论", en: "Report comment").text(lang)))
                        }
                    }
                }
            }
        }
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
            TextField(CheinCopy(zh: "回复评论", en: "Reply to comment").text(lang), text: $replyDraft)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .accessibilityLabel(Text(CheinCopy(zh: "回复内容", en: "Reply").text(lang)))
            CheinButton(CheinCopy(zh: "完成", en: "Done").text(lang)) { sendLegacyReply() }
            Spacer(minLength: 0)
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinColor.ground)
        .presentationDetents([.large])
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
            items.append(L06MenuItem("关注", "Follow") {
                following = true
                session.toast("已关注", "Following")
            })
        }
        items.append(L06MenuItem("访问个人主页", "View profile") {
            if item.mine { open("me") } else { open("friend-profile", context: ["person": item.authorID]) }
        })
        if !item.mine {
            items.append(L06MenuItem("发私信", "Send direct message") { open("im-chat", context: ["peer": item.authorID]) })
        }
        stageMenu(item.name, items: items)
    }

    private var viewer: some View {
        VStack(spacing: CheinSpace.cardGap) {
            HStack {
                CheinGlassClose { showViewer = false }
                Spacer()
                L06Label(CheinCopy(zh: "\(viewerIndex + 1) / \(max(post.images, 1))", en: "\(viewerIndex + 1) / \(max(post.images, 1))"), style: .footnote, color: CheinColor.textSecondary)
                Spacer()
                L06IconButton(systemName: "ellipsis", label: CheinCopy(zh: "更多", en: "More")) { viewerMore() }
            }
            .l06HeaderDrag()
            Image(systemName: Self.symbols[viewerIndex % Self.symbols.count])
                .font(.chein(.largeTitle))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 3)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.l))
                .scaleEffect(viewerOn ? 1 : 0.9)
                .accessibilityLabel(Text(CheinCopy(zh: "查看大图", en: "View full-size image").text(lang)))
            CheinButton(CheinCopy(zh: "保存图片", en: "Save image").text(lang)) { session.toast("已保存到相册", "Saved to Photos") }
            CheinButton(CheinCopy(zh: "转发", en: "Repost").text(lang), kind: .secondary) {
                showViewer = false
                stageShare()
            }
            Spacer(minLength: 0)
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinColor.ground)
        .presentationDetents([.large])
    }

    private var post: DetailPost { makePost(defaultID: "th-a") }
    private var legacyPost: DetailPost { makePost(defaultID: "hub1") }

    private func makePost(defaultID: String) -> DetailPost {
        let id = postID.isEmpty ? defaultID : postID
        var item = Self.catalog(id)
        if phase == "long-value" { item.text = Self.longText }
        if phase == "no-media" { item.images = 0 }
        return item
    }

    private var viewCount: String {
        let likes = max(post.likes, 1)
        let raw = max(1200, post.likes == 0 ? 28 : likes * 28)
        return countText(max(1200, raw))
    }

    private func retryFromError() {
        phase = "normal"
        let item = Self.catalog(postID)
        likeCount = item.likes
        repostCount = item.reposts
        commentCount = item.comments
        replies = Self.replies(for: postID)
        session.bump(.selection)
    }

    private func load() {
        phase = state
        let fallback = showsThreads ? "th-a" : "hub1"
        postID = session.context["post"].flatMap { $0.isEmpty ? nil : $0 } ?? fallback
        let item = Self.catalog(postID)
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
    }

    private func like(force: Bool) {
        if force && liked { return }
        liked.toggle()
        likeCount = max(0, likeCount + (liked ? 1 : -1))
        session.bump(.light)
    }

    private func repost() {
        if reposted {
            reposted = false
            repostCount = max(0, repostCount - 1)
            session.toast("已取消转发", "Repost canceled")
            return
        }
        reposted = true
        repostCount += 1
        stageMenu(nil, items: [
            L06MenuItem("转发", "Repost") { session.toast("已转发", "Reposted") },
            L06MenuItem("引用", "Quote") { open("post-compose") }
        ])
    }

    private func toggleFollow() {
        following.toggle()
        session.toast(following ? "已关注" : "已取消关注", following ? "Following" : "Unfollowed")
    }

    private func sendReply() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        replies.insert(ThreadReply(id: UUID().uuidString, who: L06People.name("me"), when: CheinCopy(zh: "刚刚", en: "Just now"), text: CheinCopy(zh: text, en: text), likes: 0, liked: false, authorID: "me"), at: 0)
        draft = ""
        commentCount += 1
        if phase == "comments-empty" || phase == "comments-error" { phase = "normal" }
        session.toast("已回复", "Replied")
    }

    private func navMore() {
        stageMenu(nil, items: [
            L06MenuItem("复制链接", "Copy link") { session.toast("链接已复制", "Link copied") },
            L06MenuItem("不感兴趣", "Not interested") { session.toast("将减少此类内容", "You'll see less of this") },
            L06MenuItem("举报", "Report", destructive: true) { open("report") }
        ])
    }

    private func postMore() {
        stageMenu(nil, items: [
            L06MenuItem("保存", "Save") { session.toast("已保存", "Saved") },
            L06MenuItem("复制链接", "Copy link") { session.toast("链接已复制", "Link copied") },
            L06MenuItem("不感兴趣", "Not interested") { session.toast("将减少此类内容", "You'll see less of this") },
            L06MenuItem("屏蔽", "Block") { session.toast("已屏蔽", "Blocked") },
            L06MenuItem("举报", "Report", destructive: true) { open("report") }
        ])
    }

    private func viewerMore() {
        stageMenu(nil, items: [
            L06MenuItem("保存图片", "Save image") { session.toast("已保存到相册", "Saved to Photos") },
            L06MenuItem("识别图中二维码", "Scan QR code in image") { session.toast("未识别到二维码", "No QR code detected") },
            L06MenuItem("举报", "Report") { showViewer = false; open("report") }
        ])
    }

    private func openProfile(_ item: DetailPost) {
        if item.mine { open("me") } else { open("friend-profile", context: ["person": item.authorID]) }
    }

    private func open(_ id: String, context: [String: String]? = nil) {
        session.go(CheinLink.to(id), context: context)
    }

    private func replyPost(_ reply: ThreadReply) -> DetailPost {
        DetailPost(id: reply.id, authorID: reply.authorID, name: reply.who, verified: false, topic: CheinCopy(zh: "", en: ""), when: reply.when, text: reply.text, images: 0, likes: reply.likes, comments: 0, reposts: 0, shares: 0, mine: reply.authorID == "me")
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

    private static let symbols = ["moon.stars", "photo", "camera", "map"]

    private static func catalog(_ id: String) -> DetailPost {
        switch id {
        case "p1":
            return DetailPost(id: "p1", authorID: "me", name: L06People.name("me"), verified: false, topic: CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club"), when: CheinCopy(zh: "2小时", en: "2 h"), text: CheinCopy(zh: "昨晚的外滩夜行路线太好玩了，第三个线索在老码头。", en: "Last night's Bund Night Walk was great. The third clue is at the Old Dock."), images: 1, likes: 23, comments: 5, reposts: 4, shares: 3, mine: true)
        case "p2":
            return DetailPost(id: "p2", authorID: "you", name: L06People.name("you"), verified: false, topic: CheinCopy(zh: "苏州河摄影社", en: "Suzhou Creek Photo Club"), when: CheinCopy(zh: "昨天", en: "Yesterday"), text: CheinCopy(zh: "胶片计划第二站，光线刚刚好。", en: "Second stop of the film project. The light was just right."), images: 1, likes: 41, comments: 9, reposts: 7, shares: 5, mine: false)
        case "hub1":
            return DetailPost(id: "hub1", authorID: "hub", name: L06People.name("hub"), verified: false, topic: CheinCopy(zh: "城市漫游", en: "City Roam"), when: CheinCopy(zh: "405天前", en: "405 days ago"), text: CheinCopy(zh: "发现小程序的“路线智能规划”太懂上海了！输入外滩、豫园两个目的地，自动生成“老城厢逛吃 + 外滩夜景”一日游路线，还标了豫园里必吃的南翔小笼窗口，懒人直接抄作业～", en: "The route planner really gets Shanghai. Bund and Yu Garden become a day of old-town snacks and a night view, with the must-try Xiaolongbao window marked."), images: 1, likes: 0, comments: 2, reposts: 0, shares: 0, mine: false)
        default:
            return DetailPost(id: "th-a", authorID: "hub", name: CheinCopy(zh: "chein.official", en: "chein.official"), verified: true, topic: CheinCopy(zh: "城市夜行", en: "City night walk"), when: CheinCopy(zh: "23小时", en: "23 h"), text: CheinCopy(zh: "外滩夜行本周更新：第 3 站换到老码头，夜里江面的灯最好看。你还记得第一次走这条线是哪天吗？", en: "Bund Night Walk update this week: stop 3 moves to Old Dock, where the river lights look best at night. Remember what day you first walked this route?"), images: 3, likes: 2935, comments: 50, reposts: 136, shares: 476, mine: false)
        }
    }

    private static func replies(for id: String) -> [ThreadReply] {
        if id == "p1" || id == "p2" {
            return seed(id).filter { !$0.deleted }.map { comment in
                let extra = comment.subs.map { sub in
                    CheinCopy(zh: "\n↳ \(sub.name.zh)：\(sub.text.zh)", en: "\n↳ \(sub.name.en): \(sub.text.en)")
                }.reduce(CheinCopy(zh: "", en: "")) { partial, next in
                    CheinCopy(zh: partial.zh + next.zh, en: partial.en + next.en)
                }
                return ThreadReply(id: comment.id, who: comment.who == "me" ? L06People.name("me") : L06People.name(comment.who), when: CheinCopy(zh: comment.time.zh.split(separator: " ").last.map(String.init) ?? comment.time.zh, en: comment.time.en.split(separator: " ").last.map(String.init) ?? comment.time.en), text: CheinCopy(zh: comment.text.zh + extra.zh, en: comment.text.en + extra.en), likes: comment.likes, liked: comment.liked, authorID: comment.who)
            }
        }
        return [
            ThreadReply(id: "r1", who: CheinCopy(zh: "lemira_88", en: "lemira_88"), when: CheinCopy(zh: "2小时", en: "2 h"), text: CheinCopy(zh: "每年都想来一次，这条线越走越喜欢 ❤️", en: "Want to come every year. I love this route more the further I go ❤️"), likes: 12, liked: false, authorID: "lin"),
            ThreadReply(id: "r2", who: CheinCopy(zh: "parkera16", en: "parkera16"), when: CheinCopy(zh: "3小时", en: "3 h"), text: CheinCopy(zh: "Wow these are amazing", en: "Wow these are amazing"), likes: 4, liked: false, authorID: "you"),
            ThreadReply(id: "r3", who: CheinCopy(zh: "matt.ong", en: "matt.ong"), when: CheinCopy(zh: "5小时", en: "5 h"), text: CheinCopy(zh: "第三张是哪里拍的？", en: "Where was the third photo taken?"), likes: 1, liked: false, authorID: "bei")
        ]
    }

    private static func seed(_ id: String) -> [L06Comment] {
        [
            L06Comment(id: id + "c1", who: "lin", text: CheinCopy(zh: "今天沿着街区找到了一处新的城市细节。", en: "Found a new city detail along the block today."), time: CheinCopy(zh: "08-05 10:00", en: "08-05 10:00"), likes: 3, liked: false, follow: false, deleted: false, subs: []),
            L06Comment(id: id + "c2", who: "you", text: CheinCopy(zh: "收藏了，周末就去抄作业 🥟", en: "Saved this. I'll copy it this weekend."), time: CheinCopy(zh: "08-06 21:13", en: "08-06 21:13"), likes: 12, liked: true, follow: true, deleted: false, subs: [L06Reply(name: L06People.name("hub"), text: CheinCopy(zh: "记得避开周末中午排队高峰～", en: "Skip the weekend lunch rush."))]),
            L06Comment(id: id + "c3", who: "me", text: CheinCopy(zh: "小笼窗口在九曲桥边上，排队 20 分钟左右。", en: "The Xiaolongbao window is by the zigzag bridge. About a 20-minute line."), time: CheinCopy(zh: "昨天 18:20", en: "Yesterday 18:20"), likes: 1, liked: false, follow: false, deleted: false, subs: []),
            L06Comment(id: id + "c4", who: "lin", text: CheinCopy(zh: "", en: ""), time: CheinCopy(zh: "", en: ""), likes: 0, liked: false, follow: false, deleted: true, subs: [])
        ]
    }

    private static let longText = CheinCopy(
        zh: "周六跟着「苏州河胶片计划」走了一整天，记录一下。\n\n第一站四行仓库：西墙的弹孔在下午三点的斜光里特别清楚，建议 400 度的胶卷，光圈 f/8，站在河对岸往回拍。\n\n第二站沿河往西走到 M50，老厂房和涂鸦很多，路线里标的那家咖啡馆二楼窗边能看到河。\n\n第三站长寿路桥，日落时分桥下的倒影绝了。\n\n终点天已经黑了，河边的灯一盏盏亮起来。最后打卡拿到了限定印章，下次想试试夜间版本！",
        en: "Spent Saturday on the Suzhou Creek Film Project.\n\nStop one, Four Banks Warehouse: the bullet marks on the west wall show up in the 3pm light. Try 400 film at f/8 from across the river.\n\nStop two, west along the creek to M50: old factories, graffiti, and a café whose upstairs window looks over the water.\n\nStop three, Changshou Road Bridge: the reflection under the bridge at sunset.\n\nBy the finish it was dark and the lamps along the creek came on. The check-in stamp is a limited one. Next time, the night version."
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
    @EnvironmentObject private var session: L06Session
    @Environment(\.cheinLang) private var lang
    let state: String
    @State private var phase: String
    @State private var text = ""
    @State private var pics: [String] = []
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
    @State private var motionMenu: L06Menu?
    @State private var motionDialog: L06Dialog?
    @State private var arrived = false
    @State private var sealOn = false
    @State private var customTopic = ""
    @State private var drafts: [L06Draft] = [
        L06Draft(id: "d1", text: CheinCopy(zh: "外滩夜行第三站的线索，我觉得在老码头附近……", en: "The third Bund Night Walk clue feels like it's near the Old Dock…"), when: CheinCopy(zh: "昨天 22:14", en: "Yesterday 22:14"), pics: 1),
        L06Draft(id: "d2", text: CheinCopy(zh: "胶片计划第二站，光线刚刚好。", en: "Second stop of the film project. The light was just right."), when: CheinCopy(zh: "12月6日", en: "Dec 6"), pics: 0)
    ]

    private let symbols = ["moon.stars", "photo", "camera", "fork.knife", "map", "sun.max", "figure.walk", "house", "person.3"]
    private let vis: [CheinCopy] = [
        CheinCopy(zh: "公开", en: "Public"),
        CheinCopy(zh: "仅关注的人", en: "People you follow only"),
        CheinCopy(zh: "仅俱乐部成员", en: "Club members only"),
        CheinCopy(zh: "仅自己可见", en: "Only visible to you")
    ]

    init(state: String) {
        self.state = state
        _phase = State(initialValue: state)
        _failOnce = State(initialValue: state == "failed")
    }

    private var canPublish: Bool { !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !pics.isEmpty }
    private var topicLabel: String { topic.isEmpty ? club : topic }

    var body: some View {
        VStack(spacing: 0) {
            if phase == "signed-out" || phase == "success" || phase == "review" {
                legacyBar
                if phase == "signed-out" {
                    L06Status(title: CheinCopy(zh: "登录后查看", en: "Log in to view"), detail: CheinCopy(zh: "登录后分享你的城市故事", en: "Log in to share your city story"), actionTitle: CheinCopy(zh: "登录", en: "Log in")) { open("login") }
                } else {
                    done
                }
            } else {
                editor
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .offset(y: arrived || phase == "signed-out" ? 0 : CheinSpace.sectionTop)
        .cheinGround(.content)
        .onAppear {
            seed()
            withAnimation(CheinMotion.sheet) { arrived = true }
        }
        .l06EdgeBack()
        .overlay {
            L06DragSheet(isPresented: composePresented, recessed: motionMenu != nil || motionDialog != nil || showViewer) {
                if let sheet { composeSheet(sheet) }
            }
            L06DragSheet(isPresented: $showViewer, recessed: motionMenu != nil || motionDialog != nil) { picViewer }
            L06MotionChrome(menu: $motionMenu, dialog: $motionDialog)
        }
    }

    private var composePresented: Binding<Bool> {
        Binding(get: { sheet != nil }, set: { if !$0 { sheet = nil } })
    }

    private func stageMenu(_ title: CheinCopy? = nil, items: [L06MenuItem]) {
        motionMenu = L06Menu(title: title, items: items)
        session.bump(.medium)
    }

    private var legacyBar: some View {
        HStack(spacing: CheinRadius.xs) {
            if phase == "signed-out" {
                Button { session.back() } label: {
                    L06Label(CheinCopy(zh: "取消", en: "Cancel"), weight: .semibold)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                }
                .buttonStyle(L06ChannelViewsPressStyle())
            } else {
                Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
            Spacer()
            L06Label(title, style: .title3, weight: .bold)
            Spacer()
            if phase == "success" || phase == "review" {
                Button { open("clubs") } label: {
                    L06Label(CheinCopy(zh: "完成", en: "Done"), weight: .semibold)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                }
                .buttonStyle(L06ChannelViewsPressStyle())
            } else {
                Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinSpace.titleToContent)
    }

    private var title: CheinCopy {
        if phase == "review" { return CheinCopy(zh: "已提交", en: "Submitted") }
        if phase == "success" { return CheinCopy(zh: "已发布", en: "Published") }
        if editing || phase == "edit" { return CheinCopy(zh: "编辑帖文", en: "Edit post") }
        return CheinCopy(zh: "新建帖文", en: "New post")
    }

    private var done: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            Image(systemName: phase == "review" ? "clock" : "checkmark")
                .font(.chein(.title1, weight: .bold))
                .foregroundStyle(phase == "review" ? CheinColor.warning : CheinColor.success)
                .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                .background(CheinColor.secondaryFill, in: Circle())
                .scaleEffect(sealOn ? 1 : 0.4)
                .onAppear {
                    if phase == "success" { session.bump(.heavy) }
                    withAnimation(CheinMotion.pop) { sealOn = true }
                }
            L06Label(phase == "review" ? CheinCopy(zh: "内容审核中", en: "Content under review") : CheinCopy(zh: "帖文已发布", en: "Post published"), style: .title2, weight: .bold)
            L06Label(phase == "review" ? CheinCopy(zh: "包含图片的帖文需要审核，通常 10 分钟内完成，通过后会出现在广场。", en: "Posts with images need review, usually done within 10 minutes. Once approved, they appear in the Plaza.") : CheinCopy(zh: "已出现在俱乐部 · 帖文的最上面", en: "Now at the top of Club · Posts"), color: CheinColor.textSecondary)
            CheinButton(CheinCopy(zh: "去广场看看", en: "Visit the Plaza").text(lang)) { goFeed() }
            CheinButton(CheinCopy(zh: "再发一条", en: "Post another").text(lang), kind: .secondary) { reset() }
        }
        .padding(CheinSpace.side)
    }

    private var editor: some View {
        VStack(spacing: 0) {
            HStack(spacing: CheinRadius.xs) {
                Button { cancel() } label: {
                    L06Label(CheinCopy(zh: "取消", en: "Cancel"))
                        .frame(minWidth: CheinSpace.rowHeight + CheinRadius.xs, minHeight: CheinHit.minimum, alignment: .leading)
                }
                .buttonStyle(L06ChannelViewsPressStyle())
                L06Label(title, style: .subhead, weight: .semibold)
                    .frame(maxWidth: .infinity)
                HStack(spacing: 0) {
                    if editing {
                        Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    } else {
                        L06IconButton(systemName: "doc", label: CheinCopy(zh: "草稿箱", en: "Drafts")) { sheet = .drafts }
                        L06IconButton(systemName: "ellipsis.circle", label: CheinCopy(zh: "更多", en: "More")) { moreMenu() }
                    }
                }
                .frame(minWidth: CheinSpace.rowHeight + CheinRadius.xs, alignment: .trailing)
            }
            .padding(.horizontal, CheinSpace.side)
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    if phase == "failed" {
                        HStack(alignment: .center, spacing: CheinRadius.s) {
                            Image(systemName: "exclamationmark.triangle")
                                .foregroundStyle(CheinColor.destructive)
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            L06Label(CheinCopy(zh: "发布失败：网络开小差了", en: "Couldn't publish: network hiccup"), style: .footnote, color: CheinColor.textSecondary)
                            Spacer(minLength: CheinRadius.xs)
                            Button { publish() } label: {
                                L06Label(CheinCopy(zh: "重试", en: "Retry"), style: .footnote, weight: .semibold)
                                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                            }
                            .buttonStyle(L06ChannelViewsPressStyle())
                        }
                        .padding(.horizontal, CheinSpace.side)
                        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                        .padding(.horizontal, CheinSpace.side)
                    }
                    HStack(alignment: .top, spacing: CheinRadius.s) {
                        VStack(spacing: CheinRadius.xs) {
                            L06Avatar(id: "me")
                            Capsule().fill(CheinColor.secondaryFill).frame(width: 2).frame(minHeight: 40)
                            L06Avatar(id: "me").frame(width: 18, height: 18).opacity(0.45)
                        }
                        VStack(alignment: .leading, spacing: CheinRadius.xs) {
                            HStack(spacing: CheinRadius.xs) {
                                L06Label(L06People.name("me"), weight: .semibold)
                                if !editing {
                                    Image(systemName: "chevron.right").font(.chein(.caption)).foregroundStyle(CheinColor.textTertiary)
                                    Button { sheet = .topic } label: {
                                        L06Label(topicLabel.isEmpty ? CheinCopy(zh: "社群或话题", en: "Community or topic") : CheinCopy(zh: topicLabel, en: topicLabel), color: topicLabel.isEmpty ? CheinColor.textTertiary : CheinColor.accent)
                                            .frame(minHeight: CheinHit.minimum, alignment: .leading)
                                    }
                                    .buttonStyle(L06ChannelViewsPressStyle())
                                }
                            }
                            TextField(CheinCopy(zh: "有什么新鲜事？", en: "What's new?").text(lang), text: $text, axis: .vertical)
                                .font(.chein(.body))
                                .foregroundStyle(CheinColor.textPrimary)
                                .lineLimit(3...16)
                                .accessibilityLabel(Text(CheinCopy(zh: "帖文内容", en: "Post content").text(lang)))
                                .onChange(of: text) { _, value in
                                    if value.count > 8000 {
                                        text = String(value.prefix(8000))
                                        session.toast("正文最多 8000 字", "Body up to 8,000 characters", haptic: .warning)
                                    }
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
                    .padding(.horizontal, CheinSpace.side)
                    if !editing {
                        Button { session.toast("已添加一段帖文", "Post block added") } label: {
                            L06Label(CheinCopy(zh: "添加到帖文", en: "Add to post"), style: .footnote, color: CheinColor.textTertiary)
                                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                        }
                        .buttonStyle(L06ChannelViewsPressStyle())
                        .padding(.horizontal, CheinSpace.side)
                    }
                }
            }
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                HStack(spacing: CheinRadius.s) {
                    Button(action: visibilityMenu) {
                        HStack(spacing: CheinRadius.xs) {
                            Image(systemName: "slider.horizontal.3")
                            L06Label(CheinCopy(zh: "帖子选项", en: "Post options"), style: .footnote, color: CheinColor.textSecondary)
                        }
                        .frame(minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(L06ChannelViewsPressStyle())
                    if !editing {
                        Button(action: visibilityMenu) {
                            HStack(spacing: CheinRadius.xs) {
                                Image(systemName: visibility == 3 ? "lock" : "globe")
                                L06Label(vis[visibility], style: .footnote)
                            }
                            .foregroundStyle(CheinColor.textSecondary)
                            .padding(.horizontal, CheinRadius.s)
                            .frame(minHeight: CheinHit.minimum)
                            .overlay(Capsule().strokeBorder(CheinColor.secondaryFill))
                        }
                        .buttonStyle(L06ChannelViewsPressStyle())
                        .accessibilityLabel(Text(CheinCopy(zh: "谁可以看", en: "Who can see").text(lang)))
                    }
                    Spacer(minLength: CheinRadius.xs)
                    L06Label(CheinCopy(zh: "\(text.count)/8000", en: "\(text.count)/8000"), style: .caption, color: CheinColor.textTertiary)
                    Button(action: publish) {
                        L06Label(editing ? CheinCopy(zh: "保存", en: "Save") : CheinCopy(zh: "发布", en: "Publish"), weight: .semibold, color: CheinColor.primaryText)
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minWidth: CheinSpace.rowHeight, minHeight: CheinHit.minimum)
                            .background(CheinColor.primaryFill, in: Capsule())
                            .opacity(canPublish && phase != "submitting" ? 1 : 0.35)
                    }
                    .buttonStyle(L06ChannelViewsPressStyle())
                }
                if !canPublish {
                    L06Label(CheinCopy(zh: "写点什么，或者加一张图片", en: "Write something, or add a photo"), style: .footnote, color: CheinColor.textSecondary)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.side)
        }
    }

    private var picRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: CheinRadius.xs) {
                ForEach(Array(pics.enumerated()), id: \.offset) { index, symbol in
                    ZStack(alignment: .topTrailing) {
                        Button {
                            viewerIndex = index
                            showViewer = true
                        } label: {
                            Image(systemName: symbol)
                                .font(.chein(.title3))
                                .foregroundStyle(CheinColor.textPrimary)
                                .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
                        }
                        .buttonStyle(L06ChannelViewsPressStyle())
                        Button { pics.remove(at: index) } label: {
                            Image(systemName: "xmark")
                                .font(.chein(.caption, weight: .bold))
                                .foregroundStyle(CheinColor.primaryText)
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                .background(CheinColor.primaryFill, in: Circle())
                        }
                        .buttonStyle(L06ChannelViewsPressStyle())
                        .accessibilityLabel(Text(CheinCopy(zh: "删除这张图片", en: "Delete this photo").text(lang)))
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var chipRow: some View {
        let chips: [(String, String, String)] = [
            place.isEmpty ? nil : ("place", "mappin", place),
            activity.isEmpty ? nil : ("activity", "flag", activity)
        ].compactMap { $0 }
        if !chips.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: CheinRadius.xs) {
                    ForEach(chips, id: \.0) { chip in
                        HStack(spacing: CheinRadius.xs) {
                            Button { openChip(chip.0) } label: {
                                HStack(spacing: CheinRadius.xs) {
                                    Image(systemName: chip.1).font(.chein(.footnote))
                                    L06Label(CheinCopy(zh: chip.2, en: chip.2), style: .footnote)
                                }
                                .frame(minHeight: CheinHit.minimum)
                            }
                            .buttonStyle(L06ChannelViewsPressStyle())
                            Button { clear(chip.0) } label: {
                                Image(systemName: "xmark").font(.chein(.caption, weight: .bold)).frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            }
                            .buttonStyle(L06ChannelViewsPressStyle())
                            .accessibilityLabel(Text(CheinCopy(zh: "清除\(chip.2)", en: "Clear \(chip.2)").text(lang)))
                        }
                        .padding(.leading, CheinRadius.s)
                        .background(CheinColor.secondaryFill, in: Capsule())
                    }
                }
            }
        }
    }

    private var toolRow: some View {
        HStack(spacing: CheinRadius.xs) {
            tool("photo", CheinCopy(zh: "图片", en: "Image")) { addPic() }
            tool("face.smiling", CheinCopy(zh: "贴纸", en: "Stickers")) { addPic() }
            tool("gift", CheinCopy(zh: "GIF", en: "GIF")) { session.toast("搜索 GIF", "Search GIFs") }
            tool("music.note", CheinCopy(zh: "音乐", en: "Music")) { session.toast("添加音乐", "Add music") }
            tool("ellipsis.circle", CheinCopy(zh: "更多", en: "More")) { placeMenu() }
        }
    }

    private func tool(_ icon: String, _ label: CheinCopy, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textTertiary)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
        }
        .buttonStyle(L06ChannelViewsPressStyle())
        .accessibilityLabel(Text(label.text(lang)))
    }

    private var picViewer: some View {
        VStack(spacing: CheinSpace.cardGap) {
            HStack {
                CheinGlassClose { showViewer = false }
                Spacer()
                L06Label(CheinCopy(zh: "查看大图", en: "View full-size image"), style: .title3, weight: .bold)
                Spacer()
                Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
            .l06HeaderDrag()
            Image(systemName: pics.isEmpty ? "photo" : pics[min(viewerIndex, pics.count - 1)])
                .font(.chein(.largeTitle))
                .frame(maxWidth: .infinity, minHeight: CheinSpace.sectionTop * 7 + CheinRadius.s)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.l))
            CheinButton(CheinCopy(zh: "保存图片", en: "Save image").text(lang)) { session.toast("已保存到相册", "Saved to Photos") }
            Spacer(minLength: 0)
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinColor.ground)
        .presentationDetents([.large])
    }

    private func seed() {
        if let clubID = session.context["clubId"], club.isEmpty, let named = L06Lists.club(clubID) {
            club = named.title.text(lang)
        }
        if state == "draft", text.isEmpty, let first = drafts.first {
            text = first.text.text(lang)
            pics = ["moon.stars"]
            place = lang == .en ? "Old Dock" : "老码头"
        }
        if state == "edit" || session.context["edit"] != nil {
            editing = true
            if text.isEmpty {
                text = lang == .en ? "Last night's Bund Night Walk was great. The third clue is at the Old Dock." : "昨晚的外滩夜行路线太好玩了，第三个线索在老码头。"
            }
        }
        if state == "submitting" { finishAfterWait(edit: editing) }
    }

    private func addPic() {
        if pics.count >= 9 {
            session.toast("最多 9 张图片", "Up to 9 images", haptic: .warning)
            return
        }
        stageMenu(CheinCopy(zh: "添加图片", en: "Add image"), items: [
            L06MenuItem("从相册选择", "Choose from Photos") { pics.append(symbols[pics.count % symbols.count]) },
            L06MenuItem("拍摄", "Shoot") { pics.append(symbols[pics.count % symbols.count]) }
        ])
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
                place = lang == .en ? en : zh
                session.bump(.selection)
            }
        })
    }

    private func openChip(_ key: String) {
        switch key {
        case "place": placeMenu()
        case "activity": sheet = .activity
        default: break
        }
    }

    private func clear(_ key: String) {
        switch key {
        case "place": place = ""
        case "activity": activity = ""
        case "topic": topic = ""
        default: club = ""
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
            L06MenuItem("关联活动", "Linked event") { sheet = .activity },
            L06MenuItem("发到俱乐部", "Post to club") { sheet = .club }
        ])
    }

    private func cancel() {
        if editing || !canPublish {
            session.back()
            return
        }
        stageMenu(CheinCopy(zh: "要保存为草稿吗？", en: "Save as draft?"), items: [
            L06MenuItem("保存草稿", "Save draft") {
                drafts.insert(L06Draft(id: UUID().uuidString, text: CheinCopy(zh: text.isEmpty ? "（图片）" : text, en: text.isEmpty ? "(Photo)" : text), when: CheinCopy(zh: "刚刚", en: "Just now"), pics: pics.count), at: 0)
                session.toast("已存入草稿箱", "Saved to Drafts")
                session.back()
            },
            L06MenuItem("不保存", "Don't save", destructive: true) { session.back() }
        ])
    }

    private func publish() {
        guard phase != "submitting" else { return }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty || !pics.isEmpty else {
            session.toast("写点什么，或者加一张图片", "Write something, or add a photo", haptic: .warning)
            return
        }
        if trimmed.count > 8000 {
            session.toast("正文最多 8000 字", "Body up to 8,000 characters", haptic: .warning)
            return
        }
        phase = "submitting"
        finishAfterWait(edit: editing)
    }

    private func finishAfterWait(edit: Bool) {
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1))
            guard phase == "submitting" else { return }
            if failOnce {
                failOnce = false
                phase = "failed"
                session.toast("发布失败，请重试", "Couldn't publish. Please try again.", haptic: .error)
                return
            }
            if edit {
                session.toast("已保存修改", "Changes saved")
                session.back()
                return
            }
            let review = visibility == 0 && pics.count > 3
            phase = review ? "review" : "success"
            session.toast(review ? "内容审核中" : "帖文已发布", review ? "Content under review" : "Post published")
            if !review {
                Task { @MainActor in
                    try? await Task.sleep(for: .seconds(1.2))
                    if phase == "success" { goFeed() }
                }
            }
        }
    }

    private func goFeed() {
        open("posts", outcome: CheinCopy(zh: "已发布到 帖文", en: "Published to Posts"))
    }

    private func open(_ id: String, outcome: CheinCopy? = nil) {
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
        phase = "normal"
    }

    @ViewBuilder
    private func composeSheet(_ item: ComposeSheet) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            HStack {
                CheinGlassClose { sheet = nil }
                    .l06HeaderDrag()
                Spacer()
                L06Label(item.title, style: .title3, weight: .bold)
                Spacer()
                if item == .topic {
                    CheinFormConfirm(isComplete: !customTopic.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, missing: CheinCopy(zh: "请输入话题", en: "Enter a topic").text(lang)) { addCustomTopic() }
                } else {
                    Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
                }
            }
            switch item {
            case .drafts:
                if drafts.isEmpty {
                    L06Status(title: CheinCopy(zh: "还没有草稿", en: "No drafts yet"))
                } else {
                    ForEach(drafts) { draft in
                        HStack {
                            Button {
                                text = draft.text.text(lang)
                                pics = draft.pics > 0 ? ["moon.stars"] : []
                                sheet = nil
                                phase = "normal"
                                session.toast("已恢复草稿", "Draft restored")
                            } label: {
                                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                                    L06Label(draft.text, weight: .semibold)
                                    L06Label(CheinCopy(zh: "\(draft.when.zh)\(draft.pics > 0 ? " · \(draft.pics) 张图片" : "")", en: "\(draft.when.en)\(draft.pics > 0 ? " · \(draft.pics) photos" : "")"), style: .footnote, color: CheinColor.textSecondary)
                                }
                                .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                            }
                            .buttonStyle(L06ChannelViewsPressStyle())
                            Button { deleteDraft(draft) } label: {
                                Image(systemName: "trash").frame(width: CheinHit.minimum, height: CheinHit.minimum).foregroundStyle(CheinColor.textPrimary)
                            }
                            .buttonStyle(L06ChannelViewsPressStyle())
                            .accessibilityLabel(Text(CheinCopy(zh: "删除草稿", en: "Delete draft").text(lang)))
                        }
                    }
                }
            case .activity:
                ForEach(Array(activityChoices.enumerated()), id: \.offset) { _, item in
                    Button {
                        activity = item.0.text(lang)
                        sheet = nil
                        session.bump(.selection)
                    } label: {
                        VStack(alignment: .leading, spacing: CheinRadius.xs) {
                            L06Label(item.0, weight: .semibold)
                            L06Label(item.1, style: .footnote, color: CheinColor.textSecondary)
                        }
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                    }
                    .buttonStyle(L06ChannelViewsPressStyle())
                }
                L06Label(CheinCopy(zh: "只显示你参加过或主办的活动", en: "Shows only events you joined or hosted"), style: .footnote, color: CheinColor.textSecondary)
                    .frame(maxWidth: .infinity)
            case .topic:
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: CheinRadius.xs) {
                        ForEach(topicChoices, id: \.zh) { tag in
                            Button {
                                topic = tag.text(lang)
                                sheet = nil
                                session.bump(.selection)
                            } label: {
                                L06Label(tag, style: .footnote, weight: .semibold)
                                    .padding(.horizontal, CheinSpace.side)
                                    .frame(minHeight: CheinHit.minimum)
                                    .background(CheinColor.secondaryFill, in: Capsule())
                            }
                            .buttonStyle(L06ChannelViewsPressStyle())
                        }
                    }
                }
                L06Editor(prompt: CheinCopy(zh: "自定义话题，例如：城市夜跑", en: "Custom topic, e.g. city night run"), text: $customTopic)
                    .onSubmit(addCustomTopic)
                CheinButton(CheinCopy(zh: "添加", en: "Add").text(lang), enabled: !customTopic.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, disabledReason: CheinCopy(zh: "请输入话题", en: "Enter a topic").text(lang)) { addCustomTopic() }
            case .club:
                ForEach(Array(clubChoices.enumerated()), id: \.offset) { _, item in
                    Button {
                        self.club = item.0.text(lang)
                        sheet = nil
                        session.bump(.selection)
                    } label: {
                        VStack(alignment: .leading, spacing: CheinRadius.xs) {
                            L06Label(item.0, weight: .semibold)
                            L06Label(item.1, style: .footnote, color: CheinColor.textSecondary)
                        }
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                    }
                    .buttonStyle(L06ChannelViewsPressStyle())
                }
            }
            Spacer(minLength: 0)
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinColor.ground)
        .presentationDetents([.large])
    }

    private var topicChoices: [CheinCopy] {
        [
            CheinCopy(zh: "#外滩夜行", en: "#BundNightWalk"),
            CheinCopy(zh: "#城市漫步", en: "#CityWalk"),
            CheinCopy(zh: "#胶片计划", en: "#FilmProject"),
            CheinCopy(zh: "#街头寻味", en: "#StreetFlavor"),
            CheinCopy(zh: "#圣诞颂歌", en: "#ChristmasCarol"),
            CheinCopy(zh: "#周末去哪儿", en: "#WeekendPlans")
        ]
    }

    private var activityChoices: [(CheinCopy, CheinCopy)] {
        [
            (CheinCopy(zh: "外滩夜行", en: "Bund Night Walk"), CheinCopy(zh: "今晚 19:30 · 你参加过", en: "Tonight 19:30 · You joined")),
            (CheinCopy(zh: "城市相机漫步", en: "City Camera Walk"), CheinCopy(zh: "周六 14:00 · 你参加过", en: "Sat 14:00 · You joined")),
            (CheinCopy(zh: "寻宝猎人", en: "Treasure Hunter"), CheinCopy(zh: "周日 10:00 · 你参加过", en: "Sun 10:00 · You joined"))
        ]
    }

    private var clubChoices: [(CheinCopy, CheinCopy)] {
        [
            (CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club"), CheinCopy(zh: "26 位成员", en: "26 members")),
            (CheinCopy(zh: "苏州河摄影社", en: "Suzhou Creek Photo Club"), CheinCopy(zh: "58 位成员", en: "58 members")),
            (CheinCopy(zh: "寻味城市小队", en: "Taste the City squad"), CheinCopy(zh: "12 位成员", en: "12 members"))
        ]
    }

    private func addCustomTopic() {
        let raw = customTopic.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else {
            session.toast("请输入话题", "Enter a topic", haptic: .warning)
            return
        }
        topic = raw.hasPrefix("#") ? raw : "#\(raw)"
        customTopic = ""
        sheet = nil
        session.bump(.selection)
    }

    private func deleteDraft(_ draft: L06Draft) {
        drafts.removeAll { $0.id == draft.id }
        session.toast("草稿已删除", "Draft deleted", haptic: .selection)
    }
}

private struct L06Draft: Identifiable {
    let id: String
    let text: CheinCopy
    let when: CheinCopy
    let pics: Int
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
