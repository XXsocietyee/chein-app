import SwiftUI
import CheinDesign

struct L02Square: View {
    let state: String
    @EnvironmentObject private var session: L02Session
    @Environment(\.cheinLang) private var lang
    @State private var mode = ""
    @State private var liked = false
    @State private var likeCount = 0
    @State private var saved = false
    @State private var followed = false
    @State private var comment = ""
    @State private var comments: [L02Comment] = []
    @State private var sending = false
    @State private var sheet: Sheet?
    @State private var reason = ""
    @State private var reply = ""
    @State private var replyWho = ""
    @State private var editText = ""
    @State private var menu = false
    @State private var person = false
    @State private var confirmDeletePost = false
    @State private var pendingComment: String?
    @State private var viewer = 0
    @State private var actionTaps = 0

    private enum Sheet: String, Identifiable { case report, reply, viewer, edit; var id: String { rawValue } }
    private var live: String { mode.isEmpty ? state : mode }
    private var own: Bool { live == "owner" }

    var body: some View {
        ZStack {
            Group {
                if live == "loading" {
                    VStack(spacing: CheinSpace.side) {
                        L02Skeleton()
                        L02Skeleton(tall: true)
                    }
                    .padding(CheinSpace.side)
                } else if live == "error" {
                    VStack(alignment: .leading, spacing: CheinSpace.side) {
                        L02StateBox(title: CheinCopy(zh: "动态加载失败", en: "Couldn't load updates").text(lang), detail: L02Copy.net.text(lang), action: { mode = "normal" }, actionTitle: L02Copy.retry.text(lang))
                        CheinButton(CheinCopy(zh: "返回上一页", en: "Back to previous page").text(lang), kind: .secondary) { session.pop() }
                            .padding(.horizontal, CheinSpace.side)
                    }
                } else if let gone = goneCopy {
                    L02StateBox(title: gone.0.text(lang), detail: nil, action: { session.pop() }, actionTitle: gone.1.text(lang), primary: false)
                } else if live == "normal" || live == "no-media" || live == "long-value" || live == "owner" || live == "comments-empty" || live == "comments-error" || live == "submitting" {
                    thread
                }
            }
            if menu { menuSheet }
            if person { personSheet }
            if let sheet { sheetView(sheet, covered: shareFlag) }
            if confirmDeletePost {
                L02ConfirmCard(
                    title: CheinCopy(zh: "删除这条帖文？", en: "Delete this post?").text(lang),
                    message: CheinCopy(zh: "删除后其他人将看不到它，评论也会一起移除。", en: "Once deleted, others can no longer see it, and its comments are removed too.").text(lang),
                    confirm: L02Copy.delete.text(lang),
                    cancel: L02Copy.cancel.text(lang),
                    danger: true,
                    onConfirm: {
                        confirmDeletePost = false
                        mode = "unavailable"
                    },
                    onCancel: { confirmDeletePost = false }
                )
            }
            if shareFlag {
                L02SharePanel(onClose: { shareFlag = false }) { outcome in
                    shareFlag = false
                    session.say(outcome, lang)
                }
            }
            if let id = pendingComment {
                L02ConfirmCard(
                    title: CheinCopy(zh: "删除这条评论？", en: "Delete this comment?").text(lang),
                    message: CheinCopy(zh: "删除后无法恢复。", en: "This can't be undone.").text(lang),
                    confirm: L02Copy.delete.text(lang),
                    cancel: L02Copy.cancel.text(lang),
                    danger: true,
                    onConfirm: {
                        if let index = comments.firstIndex(where: { $0.id == id }) {
                            comments[index].removed = true
                            comments[index].text = CheinCopy(zh: "该评论已删除", en: "This comment has been deleted")
                        }
                        pendingComment = nil
                        session.say(CheinCopy(zh: "评论已删除", en: "Comment deleted"), lang)
                    },
                    onCancel: { pendingComment = nil }
                )
            }
        }
        .l02Screen()
        .onAppear {
            if mode.isEmpty { mode = state }
            likeCount = live == "owner" ? 0 : 0
            comments = live == "comments-empty" ? [] : seed
            editText = post.text(lang)
            sending = state == "submitting"
        }
        .task(id: sending) {
            guard sending, state == "submitting" else { return }
            try? await Task.sleep(nanoseconds: L02Timing.toast)
            sending = false
            mode = "normal"
            session.say(CheinCopy(zh: "评论已发布", en: "Comment posted"), lang)
        }
    }

    private var goneCopy: (CheinCopy, CheinCopy)? {
        switch live {
        case "gone": return (.init(zh: "链接已失效", en: "Link has expired"), .init(zh: "返回", en: "Back"))
        case "missing-param": return (.init(zh: "没有找到这条帖文", en: "Couldn't find this post"), .init(zh: "返回上一页", en: "Back to previous page"))
        case "closed": return (.init(zh: "社区暂未开放", en: "Community isn’t open yet"), .init(zh: "返回上一页", en: "Back to previous page"))
        case "unavailable": return (.init(zh: "这条帖文暂不可用", en: "This post is unavailable right now"), .init(zh: "返回上一页", en: "Back to previous page"))
        default: return nil
        }
    }

    private var post: CheinCopy {
        live == "long-value" ? L02SquareCopy.long : L02SquareCopy.hub
    }

    private var author: CheinCopy {
        own ? CheinCopy(zh: "探索者", en: "Explorer") : CheinCopy(zh: "城瘾Hub", en: "Chein Hub")
    }

    private var when: CheinCopy {
        own ? CheinCopy(zh: "2 小时前", en: "2h ago") : CheinCopy(zh: "405天前", en: "405d ago")
    }

    private var seed: [L02Comment] {
        [
            .init(id: "c1", who: .init(zh: "林野", en: "Lin Ye"), when: .init(zh: "08-05 10:00", en: "Aug 5 10:00"), text: .init(zh: "今天沿着街区找到了一处新的城市细节。", en: "Found a new city detail along the neighborhood today."), likes: 3, liked: false, followed: false, mine: false, removed: false),
            .init(id: "c2", who: .init(zh: "阿柚", en: "Ayou"), when: .init(zh: "08-06 21:13", en: "Aug 6 21:13"), text: .init(zh: "南翔小笼那个窗口真的要排很久，建议工作日去。", en: "The Nanxiang soup dumpling window really has a long line. Go on a weekday."), likes: 1, liked: false, followed: true, mine: false, removed: false)
        ]
    }

    private var thread: some View {
        ScrollViewReader { proxy in
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                HStack {
                    CheinBackButton { session.pop() }
                    Spacer()
                }
                .padding(.horizontal, CheinSpace.side)
                HStack(spacing: CheinSpace.side) {
                    Button { person = true } label: {
                        Text(String(author.text(lang).prefix(1)))
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(CheinColor.primaryText)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            .background(CheinColor.secondaryFill, in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(CheinCopy(zh: "打开用户主页", en: "Open user profile").text(lang)))
                    VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                        Text(author.text(lang))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                        Text(when.text(lang))
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textTertiary)
                    }
                    Spacer()
                    if !own {
                        L02Pill(title: followed ? L02Copy.following.text(lang) : L02Copy.follow.text(lang), filled: !followed) {
                            followed.toggle()
                            session.say(followed ? CheinCopy(zh: "已关注", en: "Following") : L02Copy.unfollowed, lang)
                        }
                    }
                    L02IconButton(system: "ellipsis", label: CheinCopy(zh: "更多操作", en: "More actions")) { menu = true }
                }
                .padding(.horizontal, CheinSpace.side)
                CheinThreadPost(name: author.text(lang), body: post.text(lang), meta: when.text(lang))
                    .padding(.leading, CheinHit.minimum + CheinSpace.cardGap)
                    .padding(.trailing, CheinSpace.side)
                if live != "no-media" {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: CheinSpace.cardGap) {
                            ForEach(pics.indices, id: \.self) { index in
                                Button {
                                    viewer = index
                                    sheet = .viewer
                                } label: {
                                    CheinColor.surface
                                        .frame(width: CheinSpace.rowHeight * 3, height: CheinSpace.rowHeight * 2)
                                        .clipShape(CheinRadius.continuous(CheinRadius.s))
                                        .overlay(alignment: .bottomLeading) {
                                            Text(CheinCopy(zh: "帖文图片 \(index + 1)", en: "Post images \(index + 1)").text(lang))
                                                .font(.chein(.caption))
                                                .foregroundStyle(CheinColor.textSecondary)
                                                .padding(CheinSpace.side)
                                        }
                                }
                                .buttonStyle(L02PressStyle())
                            }
                        }
                        .padding(.leading, CheinHit.minimum + CheinSpace.cardGap)
                        .padding(.trailing, CheinSpace.side)
                    }
                }
                if live == "long-value" {
                    VStack(alignment: .leading, spacing: CheinSpace.side) {
                        CheinColor.surface
                            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 2)
                        Text(CheinCopy(zh: "苏州河胶片计划", en: "Suzhou Creek Film Project").text(lang))
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                        Text(CheinCopy(zh: "已完成 · 4 个节点 · 9.4 km", en: "Completed · 4 nodes · 9.4 km").text(lang))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                            .l02Wrap()
                        HStack(spacing: CheinSpace.cardGap) {
                            L02Pill(title: CheinCopy(zh: "用这个模板", en: "Use this template").text(lang), filled: false) { session.open(CheinLink.to("template-detail")) }
                            L02Pill(title: CheinCopy(zh: "去玩", en: "Play").text(lang)) { session.open(CheinLink.to("roam-start")) }
                        }
                    }
                    .padding(CheinSpace.side)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                    .padding(.leading, CheinHit.minimum + CheinSpace.cardGap)
                    .padding(.trailing, CheinSpace.side)
                    .onTapGesture { session.open(CheinLink.to("topic-detail")) }
                }
                HStack(spacing: CheinSpace.side) {
                    countButton(liked ? "heart.fill" : "heart", count: likeCount, label: CheinCopy(zh: "点赞，当前 \(likeCount)", en: "Like, currently \(likeCount)"), tint: liked ? CheinColor.destructive : CheinColor.textPrimary) {
                        liked.toggle()
                        likeCount += liked ? 1 : -1
                    }
                    countButton("bubble.left", count: comments.filter { !$0.removed }.count, label: CheinCopy(zh: "评论，当前 \(comments.filter { !$0.removed }.count)", en: "Comment, currently \(comments.filter { !$0.removed }.count)"), tint: CheinColor.textPrimary) {
                        withAnimation(CheinMotion.push) { proxy.scrollTo("composer", anchor: .bottom) }
                    }
                    L02IconButton(system: saved ? "star.fill" : "star", label: saved ? CheinCopy(zh: "取消收藏", en: "Remove from favorites") : CheinCopy(zh: "收藏帖文", en: "Saved posts"), haptic: .medium) {
                        saved.toggle()
                        session.say(saved ? CheinCopy(zh: "已收藏，可在「我的收藏」查看", en: "Saved; find it in My Saved") : CheinCopy(zh: "已取消收藏", en: "Removed from saved"), lang)
                    }
                    .foregroundStyle(saved ? CheinColor.warning : CheinColor.textPrimary)
                    L02IconButton(system: "square.and.arrow.up", label: CheinCopy(zh: "转发帖文", en: "Repost post")) { shareOpen() }
                }
                .padding(.leading, CheinHit.minimum + CheinSpace.cardGap)
                .padding(.trailing, CheinSpace.side)
                if live == "comments-error" {
                    L02StateBox(title: CheinCopy(zh: "评论加载失败", en: "Couldn't load comments").text(lang), action: { mode = "normal" }, actionTitle: L02Copy.retry.text(lang))
                } else if comments.isEmpty {
                    L02StateBox(title: CheinCopy(zh: "还没有评论", en: "No comments yet").text(lang), detail: CheinCopy(zh: "来说第一句吧", en: "Say the first thing").text(lang), action: nil, actionTitle: nil)
                } else {
                    ForEach(comments) { item in
                        commentRow(item)
                    }
                }
                Color.clear.frame(height: 1).id("composer")
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            composer
                .background(CheinColor.ground)
        }
        }
    }

    private var pics: [Int] { live == "long-value" ? [0, 1, 2] : [0, 1] }

    private func commentRow(_ item: L02Comment) -> some View {
        HStack(alignment: .top, spacing: CheinSpace.side) {
            ZStack(alignment: .bottomTrailing) {
                Text(String(item.who.text(lang).prefix(1)))
                    .font(.chein(.caption, weight: .bold))
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .background(CheinColor.secondaryFill, in: Circle())
                    .foregroundStyle(CheinColor.textPrimary)
                if !item.mine && !item.followed && !item.removed {
                    Button {
                        actionTaps += 1
                        if let index = comments.firstIndex(where: { $0.id == item.id }) {
                            comments[index].followed = true
                        }
                        session.say(CheinCopy(zh: "已关注", en: "Following"), lang)
                    } label: {
                        Image(systemName: "plus")
                            .font(.chein(.caption, weight: .bold))
                            .foregroundStyle(CheinColor.primaryText)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            .background(CheinColor.primaryFill, in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(CheinCopy(zh: "关注：\(item.who.text(lang))", en: "Follow \(item.who.text(lang))").text(lang)))
                    .cheinHaptic(.selection, trigger: actionTaps)
                    .offset(x: CheinSpace.side, y: CheinSpace.side)
                }
            }
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                HStack(alignment: .firstTextBaseline) {
                    Text(item.who.text(lang))
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l02Wrap()
                    Spacer(minLength: CheinSpace.side)
                    Text(item.when.text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                        .l02Wrap()
                }
                Text(item.text.text(lang))
                    .font(item.removed ? .chein(.body).italic() : .chein(.body))
                    .foregroundStyle(item.removed ? CheinColor.textTertiary : CheinColor.textPrimary)
                    .l02Wrap()
                if !item.removed {
                    HStack(spacing: CheinSpace.side) {
                        countButton(item.liked ? "heart.fill" : "heart", count: item.likes + (item.liked ? 1 : 0), label: CheinCopy(zh: "点赞评论，当前 \(item.likes)", en: "Like comment, currently \(item.likes)"), tint: item.liked ? CheinColor.destructive : CheinColor.textTertiary) {
                            if let index = comments.firstIndex(where: { $0.id == item.id }) {
                                comments[index].liked.toggle()
                            }
                        }
                        L02IconButton(system: "bubble.left", label: CheinCopy(zh: "回复评论", en: "Reply to comment")) {
                            replyWho = item.who.text(lang)
                            sheet = .reply
                        }
                        if item.mine {
                            L02TextButton(title: CheinCopy(zh: "删除", en: "Delete").text(lang)) { pendingComment = item.id }
                                .accessibilityLabel(Text(CheinCopy(zh: "删除评论", en: "Delete comment").text(lang)))
                        } else {
                            L02TextButton(title: CheinCopy(zh: "举报", en: "Report").text(lang)) { sheet = .report }
                                .accessibilityLabel(Text(CheinCopy(zh: "举报评论", en: "Report comment").text(lang)))
                        }
                    }
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func countButton(_ system: String, count: Int, label: CheinCopy, tint: Color, action: @escaping () -> Void) -> some View {
        L02BurstButton(system: system, count: count, label: label.text(lang), tint: tint, action: action)
    }

    private var composer: some View {
        HStack(spacing: CheinSpace.side) {
            Circle().fill(CheinColor.secondaryFill).frame(width: CheinHit.minimum, height: CheinHit.minimum)
            CheinField(sending ? CheinCopy(zh: "正在发送…", en: "Sending…").text(lang) : CheinCopy(zh: "留下你的评论", en: "Leave your comment").text(lang), text: $comment)
                .disabled(sending)
                .accessibilityLabel(Text(CheinCopy(zh: "评论内容，输入后按发送键提交", en: "Comment text. Press Send to submit").text(lang)))
            if sending {
                Text(CheinCopy(zh: "发送中", en: "Sending").text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l02Wrap()
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
            } else {
                L02IconButton(system: "paperplane", label: CheinCopy(zh: "发送", en: "Send"), haptic: .medium) { send() }
                    .scaleEffect(comment.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.6 : 1)
                    .opacity(comment.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0 : 1)
                    .animation(CheinMotion.pop, value: comment.isEmpty)
                    .accessibilityLabel(Text(CheinCopy(zh: "发送", en: "Send").text(lang)))
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func send() {
        let text = comment.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            session.say(CheinCopy(zh: "先写点什么吧", en: "Write something first"), lang)
            return
        }
        sending = true
        comment = ""
        Task {
            try? await Task.sleep(nanoseconds: L02Timing.toast)
            comments.insert(.init(id: UUID().uuidString, who: .init(zh: "探索者", en: "Explorer"), when: .init(zh: "刚刚", en: "Just now"), text: .init(zh: text, en: text), likes: 0, liked: false, followed: true, mine: true, removed: false), at: 0)
            sending = false
            session.say(CheinCopy(zh: "评论已发布", en: "Comment posted"), lang)
        }
    }

    private func shareOpen() {
        sheet = nil
        menu = false
        person = false
        DispatchQueue.main.async { sheet = nil }
        shareFlag = true
    }

    @State private var shareFlag = false

    private var menuSheet: some View {
        L02Menu(
            title: CheinCopy(zh: "帖文操作", en: "Post actions").text(lang),
            rows: own
                ? [
                    (CheinCopy(zh: "编辑", en: "Edit").text(lang), false, { menu = false; editText = post.text(lang); sheet = .edit }),
                    (L02Copy.delete.text(lang), true, { menu = false; confirmDeletePost = true })
                ]
                : [
                    (L02Copy.share.text(lang), false, { menu = false; shareFlag = true }),
                    (CheinCopy(zh: "举报", en: "Report").text(lang), false, { menu = false; sheet = .report })
                ],
            onClose: { menu = false }
        )
    }

    private var personSheet: some View {
        L02Menu(
            title: author.text(lang),
            rows: [
                (CheinCopy(zh: "查看主页", en: "View profile").text(lang), false, { person = false; session.open(CheinLink.to("friend-profile")) }),
                (CheinCopy(zh: "发私信", en: "Send direct message").text(lang), false, { person = false; session.open(CheinLink.to("im-chat")) }),
                (L02Copy.follow.text(lang), false, { person = false; session.say(CheinCopy(zh: "已关注 \(author.zh)", en: "Following \(author.en)"), lang) })
            ],
            onClose: { person = false }
        )
    }

    private func submitReport() {
        guard !reason.isEmpty else { return }
        sheet = nil
        reason = ""
        session.say(CheinCopy(zh: "举报已提交，我们会尽快处理", en: "Report submitted. We'll handle it soon"), lang)
    }

    private func submitReply() {
        guard !reply.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        sheet = nil
        reply = ""
        session.say(CheinCopy(zh: "回复已发送", en: "Reply sent"), lang)
    }

    private func submitEdit() {
        guard !editText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        sheet = nil
        session.say(CheinCopy(zh: "已保存修改", en: "Changes saved"), lang)
    }

    @ViewBuilder
    private func sheetView(_ kind: Sheet, covered: Bool) -> some View {
        switch kind {
        case .report:
            L02Cover(
                title: CheinCopy(zh: "选择举报原因", en: "Choose a report reason").text(lang),
                confirm: { submitReport() },
                confirmReady: !reason.isEmpty,
                missing: CheinCopy(zh: "请选择举报原因", en: "Choose a report reason").text(lang),
                covered: covered,
                onClose: { sheet = nil }
            ) {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    ForEach(L02SquareCopy.reasons) { item in
                        CheinRow(item.text(lang), value: reason == item.zh ? "✓" : nil) { reason = item.zh }
                    }
                    CheinButton(CheinCopy(zh: "提交举报", en: "Submit report").text(lang), enabled: !reason.isEmpty, disabledReason: CheinCopy(zh: "请选择举报原因", en: "Choose a report reason").text(lang)) {
                        submitReport()
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
            }
        case .reply:
            L02Cover(
                title: CheinCopy(zh: "回复评论", en: "Reply to comment").text(lang),
                confirm: { submitReply() },
                confirmReady: !reply.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                missing: CheinCopy(zh: "先写点什么吧", en: "Write something first").text(lang),
                covered: covered,
                onClose: { sheet = nil }
            ) {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    CheinField(CheinCopy(zh: "回复 \(replyWho)", en: "Reply to \(replyWho)").text(lang), text: $reply)
                        .accessibilityLabel(Text(CheinCopy(zh: "回复内容", en: "Reply content").text(lang)))
                    CheinButton(CheinCopy(zh: "完成", en: "Done").text(lang), enabled: !reply.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, disabledReason: CheinCopy(zh: "先写点什么吧", en: "Write something first").text(lang)) {
                        submitReply()
                    }
                }
                .padding(CheinSpace.side)
            }
        case .viewer:
            L02Cover(
                title: CheinCopy(zh: "\(viewer + 1) / \(pics.count)", en: "\(viewer + 1) / \(pics.count)").text(lang),
                covered: covered,
                onClose: { sheet = nil }
            ) {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    CheinColor.surface
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 5)
                        .clipShape(CheinRadius.continuous(CheinRadius.card))
                        .accessibilityLabel(Text(CheinCopy(zh: "大图", en: "Large image").text(lang)))
                    CheinButton(CheinCopy(zh: "保存", en: "Save").text(lang), kind: .secondary) {
                        session.say(L02Copy.savedPhotos, lang)
                    }
                    CheinButton(L02Copy.share.text(lang), kind: .secondary) { shareFlag = true }
                }
                .padding(CheinSpace.side)
            }
        case .edit:
            L02Cover(
                title: CheinCopy(zh: "编辑帖文", en: "Edit post").text(lang),
                confirm: { submitEdit() },
                confirmReady: !editText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                missing: CheinCopy(zh: "先写点什么吧", en: "Write something first").text(lang),
                covered: covered,
                onClose: { sheet = nil }
            ) {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    CheinField(CheinCopy(zh: "正文", en: "Body").text(lang), text: $editText)
                    HStack(alignment: .firstTextBaseline) {
                        Text(CheinCopy(zh: "只改正文，图片、地点和关联保留", en: "Edits text only. Images, places, and links are kept").text(lang))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                            .l02Wrap()
                        Spacer(minLength: CheinSpace.side)
                        Text("500")
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textTertiary)
                    }
                    CheinButton(L02Copy.save.text(lang), enabled: !editText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, disabledReason: CheinCopy(zh: "先写点什么吧", en: "Write something first").text(lang)) {
                        submitEdit()
                    }
                }
                .padding(CheinSpace.side)
            }
        }
    }
}

private struct L02BurstButton: View {
    let system: String
    let count: Int
    let label: String
    let tint: Color
    let action: () -> Void
    @State private var pulse = false
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            pulse = true
            action()
            Task {
                try? await Task.sleep(nanoseconds: L02Timing.beat)
                pulse = false
            }
        } label: {
            HStack(spacing: CheinSpace.cardGap / 4) {
                Image(systemName: system)
                    .font(.chein(.body))
                if count > 0 {
                    Text("\(count)")
                        .font(.chein(.footnote, weight: .semibold))
                        .l02Wrap()
                }
            }
            .foregroundStyle(tint)
            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
            .scaleEffect(pulse ? 1.35 : 1)
            .animation(CheinMotion.pop, value: pulse)
        }
        .buttonStyle(L02PressStyle())
        .accessibilityLabel(Text(label))
        .cheinHaptic(.light, trigger: taps)
    }
}
