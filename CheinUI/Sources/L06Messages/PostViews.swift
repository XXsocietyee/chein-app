import SwiftUI
import CheinDesign

@MainActor
struct PostDetailView: View {
    @EnvironmentObject private var session: L06Session
    @Environment(\.cheinLang) private var lang
    let state: String
    @State private var phase = "normal"
    @State private var postID = "hub1"
    @State private var following = false
    @State private var liked = false
    @State private var likes = 0
    @State private var faved = false
    @State private var comments: [L06Comment] = []
    @State private var draft = ""
    @State private var reply = ""
    @State private var replyID: String?
    @State private var showReply = false
    @State private var showViewer = false
    @FocusState private var writing: Bool

    private var mine: Bool { postID == "p1" || authorID == "me" }
    private var authorID: String { postID == "p2" ? "you" : postID == "p1" ? "me" : "hub" }
    private var authorName: CheinCopy { authorID == "me" ? L06People.name("me") : L06People.name(authorID) }

    var body: some View {
        L06Page(title: CheinCopy(zh: "帖文", en: "Post"), large: false, trailing: {
            if showsThread {
                L06IconButton(systemName: "ellipsis", label: CheinCopy(zh: "更多操作", en: "More actions")) { more() }
            } else {
                EmptyView()
            }
        }) {
            Group {
                if phase == "loading" {
                    L06Skeleton(rows: 4)
                } else if let status = status {
                    status
                } else {
                    thread
                }
            }
        }
        .onAppear { load() }
        .sheet(isPresented: $showReply) { replySheet }
        .sheet(isPresented: $showViewer) { viewer }
    }

    private var showsThread: Bool {
        !["loading", "error", "gone", "missing", "closed", "empty"].contains(phase)
    }

    private var status: L06Status? {
        switch phase {
        case "error":
            return L06Status(title: CheinCopy(zh: "动态加载失败", en: "Couldn’t load post"), detail: CheinCopy(zh: "网络开小差了，请稍后重试", en: "Connection hiccup. Try again in a moment."), actionTitle: CheinCopy(zh: "返回上一页", en: "Back to previous page")) { session.back() }
        case "gone":
            return L06Status(title: CheinCopy(zh: "链接已失效", en: "This link has expired"), actionTitle: CheinCopy(zh: "返回", en: "Back")) { session.back() }
        case "missing":
            return L06Status(title: CheinCopy(zh: "没有找到这条帖文", en: "Couldn't find this post"), actionTitle: CheinCopy(zh: "返回上一页", en: "Back to previous page")) { session.back() }
        case "closed":
            return L06Status(title: CheinCopy(zh: "社区暂未开放", en: "Community isn't open yet"), actionTitle: CheinCopy(zh: "返回上一页", en: "Back to previous page")) { session.back() }
        case "empty":
            return L06Status(title: CheinCopy(zh: "这条帖文暂不可用", en: "This post isn't available right now"), actionTitle: CheinCopy(zh: "返回上一页", en: "Back to previous page")) { session.back() }
        default:
            return nil
        }
    }

    private var thread: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    HStack(spacing: CheinRadius.s) {
                        Button { avatarMenu() } label: { L06Avatar(id: authorID) }.buttonStyle(.plain)
                        VStack(alignment: .leading, spacing: CheinRadius.xs) {
                            L06Label(authorName, weight: .semibold)
                            L06Label(CheinCopy(zh: postID == "hub1" ? "405天前" : "2 小时前", en: postID == "hub1" ? "405 days ago" : "2 hours ago"), style: .footnote, color: CheinColor.textSecondary)
                        }
                        Spacer()
                        if !mine {
                            CheinButton((following ? CheinCopy(zh: "已关注", en: "Following") : CheinCopy(zh: "关注", en: "Follow")).text(lang), haptic: .success) { toggleFollow() }
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    L06Label(bodyCopy)
                        .padding(.horizontal, CheinSpace.side)
                    if phase != "no-media" {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: CheinRadius.xs) {
                                ForEach(media, id: \.self) { symbol in
                                    Button { showViewer = true } label: {
                                        Image(systemName: symbol)
                                            .font(.chein(.title2))
                                            .foregroundStyle(CheinColor.textPrimary)
                                            .frame(width: CheinSpace.rowHeight * 2, height: CheinSpace.rowHeight * 2)
                                            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel(Text(CheinCopy(zh: "查看大图", en: "View full image").text(lang)))
                                }
                            }
                            .padding(.horizontal, CheinSpace.side)
                        }
                    }
                    HStack(spacing: CheinSpace.side) {
                        act(liked ? "heart.fill" : "heart", liked ? "\(likes)" : (likes == 0 ? "" : "\(likes)"), CheinCopy(zh: "点赞", en: "Like")) { like() }
                        act("bubble.right", "\(liveCount)", CheinCopy(zh: "评论", en: "Comment")) { writing = true }
                        act(faved ? "star.fill" : "star", "", CheinCopy(zh: faved ? "取消收藏" : "收藏帖文", en: faved ? "Remove from saved" : "Save post")) { fav() }
                        act("square.and.arrow.up", "", CheinCopy(zh: "转发帖文", en: "Forward post")) { session.openShare() }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    commentList
                }
                .padding(.bottom, CheinSpace.side)
            }
            if phase == "signed-out" {
                CheinButton(CheinCopy(zh: "登录后参与评论", en: "Log in to join the conversation").text(lang), kind: .secondary) { session.go("login") }
                    .padding(CheinSpace.side)
            } else {
                HStack(spacing: CheinRadius.s) {
                    L06Avatar(id: "me")
                    L06Editor(prompt: CheinCopy(zh: "留下你的评论", en: "Leave a comment"), text: $draft)
                        .focused($writing)
                        .onSubmit { sendComment() }
                    Button { sendComment() } label: {
                        L06Label(CheinCopy(zh: "发送", en: "Send"), style: .footnote, weight: .semibold, color: CheinColor.primaryText)
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minHeight: CheinHit.minimum)
                            .background(CheinColor.primaryFill, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(CheinCopy(zh: "发送", en: "Send").text(lang)))
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.vertical, CheinRadius.xs)
            }
        }
    }

    @ViewBuilder
    private var commentList: some View {
        if phase == "comments-empty" {
            L06Status(title: CheinCopy(zh: "还没有评论", en: "No comments yet"), detail: CheinCopy(zh: "来说点什么吧", en: "Say something"))
        } else if phase == "comments-error" {
            L06Status(title: CheinCopy(zh: "评论加载失败", en: "Couldn't load comments"), actionTitle: CheinCopy(zh: "重试", en: "Retry")) {
                phase = "normal"
                comments = Self.seed(postID)
            }
        } else {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                ForEach(comments) { comment in
                    commentRow(comment)
                }
                L06Label(CheinCopy(zh: "— 没有更多评论了 —", en: "— No more comments —"), style: .footnote, color: CheinColor.textTertiary)
                    .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private func commentRow(_ comment: L06Comment) -> some View {
        HStack(alignment: .top, spacing: CheinRadius.s) {
            if comment.deleted {
                L06Label(CheinCopy(zh: "该评论已删除", en: "This comment was deleted"), color: CheinColor.textSecondary)
            } else {
                L06Avatar(id: comment.who)
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    HStack {
                        L06Label(comment.who == "me" ? L06People.name("me") : L06People.name(comment.who), weight: .semibold)
                        L06Label(comment.time, style: .footnote, color: CheinColor.textTertiary)
                    }
                    L06Label(comment.text)
                    ForEach(comment.subs) { sub in
                        L06Label(CheinCopy(zh: "\(sub.name.zh)：\(sub.text.zh)", en: "\(sub.name.en): \(sub.text.en)"), style: .footnote, color: CheinColor.textSecondary)
                    }
                    HStack(spacing: CheinSpace.side) {
                        Button { likeComment(comment.id) } label: {
                            Label("\(comment.likes)", systemImage: comment.liked ? "heart.fill" : "heart")
                                .font(.chein(.footnote))
                                .foregroundStyle(CheinColor.textSecondary)
                                .frame(minHeight: CheinHit.minimum)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text(CheinCopy(zh: "点赞评论", en: "Like comment").text(lang)))
                        Button {
                            replyID = comment.id
                            showReply = true
                        } label: {
                            Image(systemName: "bubble.right").font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary).frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text(CheinCopy(zh: "回复评论", en: "Reply to comment").text(lang)))
                        if comment.who == "me" {
                            Button { deleteComment(comment.id) } label: {
                                L06Label(CheinCopy(zh: "删除", en: "Delete"), style: .footnote, color: CheinColor.destructive)
                                    .frame(minHeight: CheinHit.minimum)
                            }
                            .buttonStyle(.plain)
                        } else {
                            Button { session.go("report") } label: {
                                L06Label(CheinCopy(zh: "举报", en: "Report"), style: .footnote, color: CheinColor.textSecondary)
                                    .frame(minHeight: CheinHit.minimum)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    private func act(_ icon: String, _ value: String, _ label: CheinCopy, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: CheinRadius.xs) {
                Image(systemName: icon).font(.chein(.body))
                if !value.isEmpty { Text(value).font(.chein(.footnote)) }
            }
            .foregroundStyle(CheinColor.textPrimary)
            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(label.text(lang)))
    }

    private var bodyCopy: CheinCopy {
        if phase == "long-value" { return Self.longText }
        if postID == "p2" { return CheinCopy(zh: "胶片计划第二站，光线刚刚好。", en: "Second stop of the film project. The light was just right.") }
        if postID == "p1" { return CheinCopy(zh: "昨晚的外滩夜行路线太好玩了，第三个线索在老码头。", en: "Last night's Bund Night Walk was great. The third clue is at the Old Dock.") }
        return CheinCopy(zh: "发现小程序的“路线智能规划”太懂上海了！输入外滩、豫园两个目的地，自动生成“老城厢逛吃 + 外滩夜景”一日游路线，还标了豫园里必吃的南翔小笼窗口，懒人直接抄作业～", en: "The route planner really gets Shanghai. Bund and Yu Garden become a day of old-town snacks and a night view, with the must-try Xiaolongbao window marked.")
    }

    private var media: [String] {
        phase == "long-value" ? ["photo", "camera", "moon.stars"] : ["map"]
    }

    private var liveCount: Int { comments.filter { !$0.deleted }.count }

    private func load() {
        phase = state
        postID = session.context["post"] ?? "hub1"
        likes = postID == "hub1" ? 0 : 12
        comments = (state == "comments-empty" || state == "comments-error") ? [] : Self.seed(postID)
    }

    private func toggleFollow() {
        if phase == "signed-out" { session.go("login"); return }
        following.toggle()
        session.toast(following ? "已关注" : "已取消关注", following ? "Following" : "Unfollowed")
    }

    private func like() {
        if phase == "signed-out" { session.go("login"); return }
        liked.toggle()
        likes += liked ? 1 : -1
        session.bump(.light)
    }

    private func fav() {
        if phase == "signed-out" { session.go("login"); return }
        faved.toggle()
        session.toast(faved ? "已收藏，可在「我的收藏」查看" : "已取消收藏", faved ? "Saved. Find it in Saved." : "Removed from saved")
    }

    private func sendComment() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { session.bump(.warning); return }
        comments.insert(L06Comment(id: UUID().uuidString, who: "me", text: CheinCopy(zh: text, en: text), time: CheinCopy(zh: "刚刚", en: "Just now"), likes: 0, liked: false, follow: true, deleted: false, subs: []), at: 0)
        draft = ""
        if phase == "comments-empty" || phase == "comments-error" { phase = "normal" }
        session.toast("评论已发布", "Comment posted")
    }

    private func likeComment(_ id: String) {
        guard let index = comments.firstIndex(where: { $0.id == id }) else { return }
        comments[index].liked.toggle()
        comments[index].likes += comments[index].liked ? 1 : -1
        session.bump(.light)
    }

    private func deleteComment(_ id: String) {
        session.ask(CheinCopy(zh: "删除这条评论？", en: "Delete this comment?"), confirm: CheinCopy(zh: "删除", en: "Delete")) {
            guard let index = comments.firstIndex(where: { $0.id == id }) else { return }
            comments[index].deleted = true
            session.toast("评论已删除", "Comment deleted", haptic: .medium)
        }
    }

    private func more() {
        if phase == "signed-out" { session.go("login"); return }
        if mine {
            session.showMenu(nil, items: [
                L06MenuItem("编辑", "Edit") { session.go("post-compose", state: "edit", context: ["edit": postID]) },
                L06MenuItem("分享", "Share") { session.openShare() },
                L06MenuItem("删除", "Delete", destructive: true) {
                    session.ask(CheinCopy(zh: "删除这条帖文？", en: "Delete this post?"), message: CheinCopy(zh: "删除后无法恢复，评论和点赞也会一起清除。", en: "This can't be undone. Comments and likes are removed too."), confirm: CheinCopy(zh: "删除", en: "Delete")) {
                        phase = "empty"
                        session.toast("动态已删除", "Post deleted", haptic: .medium)
                    }
                }
            ])
        } else {
            session.showMenu(nil, items: [
                L06MenuItem("分享", "Share") { session.openShare() },
                L06MenuItem("复制链接", "Copy link") { session.copyLink() },
                L06MenuItem("不感兴趣", "Not interested") { session.toast("将减少此类内容推荐", "We'll show less like this") },
                L06MenuItem("举报", "Report", destructive: true) { session.go("report") }
            ])
        }
    }

    private func avatarMenu() {
        var items: [L06MenuItem] = []
        if !mine && !following {
            items.append(L06MenuItem("关注", "Follow") { toggleFollow() })
        }
        items.append(L06MenuItem("访问个人主页", "Visit profile") {
            if mine { session.go("me") } else { session.go("friend-profile", context: ["person": authorID]) }
        })
        if !mine {
            items.append(L06MenuItem("发私信", "Send direct message") { session.go("im-chat", context: ["peer": authorID]) })
        }
        session.showMenu(authorName, items: items)
    }

    private var replySheet: some View {
        let target = comments.first { $0.id == replyID }
        return VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            HStack {
                CheinGlassClose { showReply = false }
                Spacer()
                L06Label(CheinCopy(zh: "回复评论", en: "Reply to comment"), style: .title3, weight: .bold)
                Spacer()
                CheinFormConfirm(isComplete: !reply.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, missing: CheinCopy(zh: "请输入回复内容", en: "Enter a reply").text(lang)) {
                    sendReply()
                }
            }
            if let target, !target.deleted {
                L06Label(CheinCopy(zh: "回复 \(L06People.name(target.who).zh)：\(target.text.zh)", en: "Reply to \(L06People.name(target.who).en): \(target.text.en)"), style: .footnote, color: CheinColor.textSecondary)
            }
            L06Editor(prompt: CheinCopy(zh: "回复评论", en: "Reply to comment"), text: $reply)
                .onSubmit { sendReply() }
            Spacer(minLength: 0)
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinColor.ground)
        .presentationDetents([.large])
    }

    private func sendReply() {
        let text = reply.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, let id = replyID, let index = comments.firstIndex(where: { $0.id == id }) else {
            session.toast("请输入回复内容", "Enter a reply", haptic: .warning)
            return
        }
        comments[index].subs.append(L06Reply(name: L06People.name("me"), text: CheinCopy(zh: text, en: text)))
        reply = ""
        showReply = false
        session.toast("回复已发送", "Reply sent")
    }

    private var viewer: some View {
        VStack(spacing: CheinSpace.cardGap) {
            HStack {
                CheinGlassClose { showViewer = false }
                Spacer()
                L06Label(CheinCopy(zh: "查看大图", en: "View full image"), style: .title3, weight: .bold)
                Spacer()
                Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
            Image(systemName: media.first ?? "photo")
                .font(.chein(.largeTitle))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 3)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.l))
            CheinButton(CheinCopy(zh: "保存到相册", en: "Save to Photos").text(lang)) { session.toast("已保存到相册", "Saved to Photos") }
            CheinButton(CheinCopy(zh: "分享", en: "Share").text(lang), kind: .secondary) { session.openShare() }
            CheinButton(CheinCopy(zh: "举报", en: "Report").text(lang), kind: .secondary) { showViewer = false; session.go("report") }
            Spacer(minLength: 0)
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinColor.ground)
        .presentationDetents([.large])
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
        zh: "周六跟着「苏州河胶片计划」走了一整天，记录一下。\n\n第一站四行仓库：西墙的弹孔在下午三点的斜光里特别清楚，建议用 400 度的胶卷，光圈 f/8，站在河对岸的光复路往回拍，能把整面墙和河面一起收进来。\n\n第二站：沿着河往西走到 M50，这段路有很多老厂房和涂鸦，路线里标的那家咖啡馆真的不错，二楼窗边可以看到河。\n\n第三站在长寿路桥，日落时分桥下的倒影绝了。我在这里拍完了第一卷。\n\n第四站是这次的终点，天已经黑了，河边的灯一盏盏亮起来，整条苏州河都变得很温柔。最后在终点打卡拿到了限定印章，下次想试试夜间版本！",
        en: "Spent Saturday on the Suzhou Creek Film Project.\n\nStop one, Four Banks Warehouse: the bullet marks on the west wall show up in the 3pm light. Try 400 film at f/8 from Guangfu Road across the river.\n\nStop two, west to M50: old factories, graffiti, and a café whose upstairs window looks over the creek.\n\nStop three, Changshou Road Bridge: the reflection under the bridge at sunset. I finished the first roll here.\n\nStop four was the end. The lamps came on and the creek went quiet. The finish stamp is a limited one. Next time, the night version."
    )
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
    @State private var sheet: ComposeSheet?
    @State private var customTopic = ""
    @State private var drafts: [L06Draft] = [
        L06Draft(id: "d1", text: CheinCopy(zh: "外滩夜行第三站的线索，我觉得在老码头附近……", en: "The third Bund Night Walk clue feels like it's near the Old Dock…"), when: CheinCopy(zh: "昨天 22:14", en: "Yesterday 22:14"), pics: 1),
        L06Draft(id: "d2", text: CheinCopy(zh: "胶片计划第二站，光线刚刚好。", en: "Second stop of the film project. The light was just right."), when: CheinCopy(zh: "12月6日", en: "Dec 6"), pics: 0)
    ]

    private let symbols = ["moon.stars", "photo", "camera", "fork.knife", "map", "sun.max", "figure.walk", "house", "person.3"]
    private let vis: [CheinCopy] = [
        CheinCopy(zh: "公开", en: "Public"),
        CheinCopy(zh: "仅关注的人", en: "People I follow"),
        CheinCopy(zh: "仅俱乐部成员", en: "Club members only"),
        CheinCopy(zh: "仅自己可见", en: "Only me")
    ]

    init(state: String) {
        self.state = state
        _phase = State(initialValue: state)
    }

    private var canPublish: Bool { !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !pics.isEmpty }

    var body: some View {
        VStack(spacing: 0) {
            bar
            Group {
                if phase == "signed-out" {
                    L06Status(title: CheinCopy(zh: "登录后查看", en: "Log in to view"), detail: CheinCopy(zh: "登录后分享你的城市故事", en: "Log in to share your city story"), actionTitle: CheinCopy(zh: "登录", en: "Log in")) { session.go("login") }
                } else if phase == "success" || phase == "review" {
                    done
                } else {
                    editor
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .cheinGround(.content)
        .onAppear(perform: seed)
        .sheet(item: $sheet) { composeSheet($0) }
    }

    private var bar: some View {
        HStack(spacing: CheinRadius.xs) {
            if phase == "success" || phase == "review" {
                Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
            } else {
                Button { cancel() } label: {
                    L06Label(CheinCopy(zh: "取消", en: "Cancel"), weight: .semibold)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                }
                .buttonStyle(.plain)
            }
            Spacer()
            L06Label(title, style: .title3, weight: .bold)
            Spacer()
            if phase == "success" || phase == "review" {
                Button { session.go("clubs") } label: {
                    L06Label(CheinCopy(zh: "完成", en: "Done"), weight: .semibold)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                }
                .buttonStyle(.plain)
            } else if editing || phase == "signed-out" {
                Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
            } else {
                L06IconButton(systemName: "doc", label: CheinCopy(zh: "草稿箱", en: "Drafts")) { sheet = .drafts }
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
            L06Label(phase == "review" ? CheinCopy(zh: "内容审核中", en: "Content in review") : CheinCopy(zh: "帖文已发布", en: "Post published"), style: .title2, weight: .bold)
            L06Label(phase == "review" ? CheinCopy(zh: "包含图片的帖文需要审核，通常 10 分钟内完成，通过后会出现在广场。", en: "Posts with photos need a review. It usually finishes within 10 minutes, then shows up on the square.") : CheinCopy(zh: "已出现在俱乐部 · 帖文的最上面", en: "It's at the top of the club's Posts."), color: CheinColor.textSecondary)
            CheinButton(CheinCopy(zh: "去广场看看", en: "See it on the square").text(lang)) {
                session.go("post-feed", outcome: CheinCopy(zh: "已发布到 帖文", en: "Published to Posts"))
            }
            CheinButton(CheinCopy(zh: "再发一条", en: "Write another").text(lang), kind: .secondary) { reset() }
        }
        .padding(CheinSpace.side)
    }

    private var editor: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    if phase == "failed" {
                        L06Banner(text: CheinCopy(zh: "发布失败：网络开小差了", en: "Couldn't publish. Connection hiccup."), actionTitle: CheinCopy(zh: "重试", en: "Retry")) { publish() }
                    }
                    if phase == "submitting" {
                        L06Banner(text: CheinCopy(zh: "正在发布", en: "Publishing…"))
                    }
                    HStack(alignment: .top, spacing: CheinRadius.s) {
                        L06Avatar(id: "me")
                        VStack(alignment: .leading, spacing: CheinRadius.xs) {
                            L06Label(L06People.name("me"), weight: .semibold)
                            L06Editor(prompt: CheinCopy(zh: "有什么新鲜好玩的分享吗？", en: "Got something fun to share?"), text: $text, axis: .vertical)
                                .onChange(of: text) { _, value in
                                    if value.count > 8000 {
                                        text = String(value.prefix(8000))
                                        session.toast("正文最多 8000 字", "Posts can be up to 8,000 characters", haptic: .warning)
                                    }
                                }
                            if editing {
                                L06Label(CheinCopy(zh: "编辑时只能修改正文，图片、地点和关联活动保持不变", en: "While editing you can only change the text. Photos, place, and linked event stay as they are."), style: .footnote, color: CheinColor.textSecondary)
                            }
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    if !editing {
                        if !pics.isEmpty {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: CheinRadius.xs) {
                                    ForEach(Array(pics.enumerated()), id: \.offset) { index, symbol in
                                        ZStack(alignment: .topTrailing) {
                                            Image(systemName: symbol)
                                                .font(.chein(.title3))
                                                .foregroundStyle(CheinColor.textPrimary)
                                                .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                                                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
                                            Button { pics.remove(at: index) } label: {
                                                Image(systemName: "xmark")
                                                    .font(.chein(.caption, weight: .bold))
                                                    .foregroundStyle(CheinColor.primaryText)
                                                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                                    .background(CheinColor.primaryFill, in: Circle())
                                            }
                                            .buttonStyle(.plain)
                                            .accessibilityLabel(Text(CheinCopy(zh: "删除这张图片", en: "Delete this photo").text(lang)))
                                        }
                                    }
                                }
                                .padding(.horizontal, CheinSpace.side)
                            }
                        }
                        chipRow
                        HStack(spacing: CheinRadius.xs) {
                            tool("photo", CheinCopy(zh: "添加图片", en: "Add photo")) { addPic() }
                            tool("mappin", CheinCopy(zh: "添加地点", en: "Add place")) { sheet = .place }
                            tool("flag", CheinCopy(zh: "选择活动", en: "Choose event")) { sheet = .activity }
                            tool("number", CheinCopy(zh: "添加话题", en: "Add topic")) { sheet = .topic }
                            tool("person.3", CheinCopy(zh: "发到俱乐部", en: "Post to a club")) { sheet = .club }
                        }
                        .padding(.horizontal, CheinSpace.side)
                    }
                }
            }
            HStack(spacing: CheinRadius.s) {
                L06Avatar(id: "me")
                L06Label(CheinCopy(zh: "\(text.count)/8000", en: "\(text.count)/8000"), style: .footnote, color: CheinColor.textSecondary)
                Spacer()
                if !editing {
                    Button { visibilityMenu() } label: {
                        HStack(spacing: CheinRadius.xs) {
                            Image(systemName: visibility == 3 ? "lock" : "globe")
                            L06Label(vis[visibility], style: .footnote, weight: .semibold)
                        }
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(CheinCopy(zh: "谁可以看", en: "Who can see this").text(lang)))
                }
                CheinFormConfirm(isComplete: canPublish && phase != "submitting", missing: (canPublish ? CheinCopy(zh: "正在发布", en: "Publishing…") : CheinCopy(zh: "写点什么，或者加一张图片", en: "Write something, or add a photo")).text(lang)) {
                    publish()
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    @ViewBuilder
    private var chipRow: some View {
        let chips: [(String, String, CheinCopy)] = [
            place.isEmpty ? nil : ("place", "mappin", CheinCopy(zh: place, en: place)),
            activity.isEmpty ? nil : ("activity", "flag", CheinCopy(zh: activity, en: activity)),
            topic.isEmpty ? nil : ("topic", "number", CheinCopy(zh: topic, en: topic)),
            club.isEmpty ? nil : ("club", "person.3", CheinCopy(zh: club, en: club))
        ].compactMap { $0 }
        if !chips.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: CheinRadius.xs) {
                    ForEach(chips, id: \.0) { chip in
                        HStack(spacing: CheinRadius.xs) {
                            Image(systemName: chip.1).font(.chein(.footnote))
                            L06Label(chip.2, style: .footnote)
                            Button { clear(chip.0) } label: {
                                Image(systemName: "xmark").font(.chein(.caption, weight: .bold)).frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Text(CheinCopy(zh: "清除", en: "Clear").text(lang)))
                        }
                        .padding(.leading, CheinRadius.s)
                        .background(CheinColor.secondaryFill, in: Capsule())
                    }
                }
                .padding(.horizontal, CheinSpace.side)
            }
        }
    }

    private func tool(_ icon: String, _ label: CheinCopy, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(label.text(lang)))
    }

    private func seed() {
        if state == "draft", text.isEmpty {
            text = drafts[0].text.text(lang)
            pics = ["moon.stars"]
            place = lang == .en ? "Old Dock" : "老码头"
        }
        if state == "edit" || session.context["edit"] != nil {
            editing = true
            if text.isEmpty {
                text = lang == .en ? "Last night's Bund Night Walk was great. The third clue is at the Old Dock." : "昨晚的外滩夜行路线太好玩了，第三个线索在老码头。"
            }
        }
    }

    private func addPic() {
        if pics.count >= 9 {
            session.toast("最多 9 张图片", "Up to 9 photos", haptic: .warning)
            return
        }
        session.showMenu(CheinCopy(zh: "添加图片", en: "Add photo"), items: [
            L06MenuItem("从相册选择", "Choose from library") { pics.append(symbols[pics.count % symbols.count]) },
            L06MenuItem("拍摄", "Take photo") { pics.append(symbols[pics.count % symbols.count]) }
        ])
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
        session.showMenu(CheinCopy(zh: "谁可以看", en: "Who can see this"), items: vis.enumerated().map { index, item in
            L06MenuItem((index == visibility ? "✓ " : "") + item.zh, (index == visibility ? "✓ " : "") + item.en) {
                visibility = index
                session.toast("可见范围：\(item.zh)", "Visibility: \(item.en)", haptic: .selection)
            }
        })
    }

    private func cancel() {
        if editing || (!canPublish) {
            session.back()
            return
        }
        session.showMenu(CheinCopy(zh: "要保存为草稿吗？", en: "Save this as a draft?"), items: [
            L06MenuItem("保存草稿", "Save draft") {
                drafts.insert(L06Draft(id: UUID().uuidString, text: CheinCopy(zh: text.isEmpty ? "（图片）" : text, en: text.isEmpty ? "(Photo)" : text), when: CheinCopy(zh: "刚刚", en: "Just now"), pics: pics.count), at: 0)
                session.toast("已存入草稿箱", "Saved to drafts")
                session.back()
            },
            L06MenuItem("不保存", "Don't save", destructive: true) { session.back() }
        ])
    }

    private func publish() {
        guard phase != "submitting" || state != "submitting" else { return }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty || !pics.isEmpty else {
            session.toast("写点什么，或者加一张图片", "Write something, or add a photo", haptic: .warning)
            return
        }
        if trimmed.count > 8000 {
            session.toast("正文最多 8000 字", "Posts can be up to 8,000 characters", haptic: .warning)
            return
        }
        if editing {
            session.toast("已保存修改", "Changes saved")
            session.back()
            return
        }
        if phase == "failed" {
            phase = "normal"
        }
        phase = visibility == 0 && pics.count > 3 ? "review" : "success"
        session.toast(phase == "review" ? "内容审核中" : "帖文已发布", phase == "review" ? "Content in review" : "Post published")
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
                Spacer()
                L06Label(item.title, style: .title3, weight: .bold)
                Spacer()
                Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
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
                            .buttonStyle(.plain)
                            Button { deleteDraft(draft) } label: {
                                Image(systemName: "trash").frame(width: CheinHit.minimum, height: CheinHit.minimum).foregroundStyle(CheinColor.textPrimary)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Text(CheinCopy(zh: "删除草稿", en: "Delete draft").text(lang)))
                        }
                    }
                }
            case .place:
                ForEach(["老码头", "外滩源", "四行仓库", "豫园", "武康大楼"], id: \.self) { name in
                    let en = ["老码头": "Old Dock", "外滩源": "Waitanyuan", "四行仓库": "Four Banks Warehouse", "豫园": "Yu Garden", "武康大楼": "Wukang Mansion"][name] ?? name
                    Button {
                        place = lang == .en ? en : name
                        sheet = nil
                        session.bump(.selection)
                    } label: {
                        L06Label(CheinCopy(zh: name, en: en)).frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                }
            case .activity:
                ForEach(L06Lists.activities) { item in
                    Button {
                        activity = item.title.text(lang)
                        sheet = nil
                        session.bump(.selection)
                    } label: {
                        VStack(alignment: .leading, spacing: CheinRadius.xs) {
                            L06Label(item.title, weight: .semibold)
                            L06Label(item.detail, style: .footnote, color: CheinColor.textSecondary)
                        }
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                }
                L06Label(CheinCopy(zh: "只显示你参加过或主办的活动", en: "Only events you joined or hosted"), style: .footnote, color: CheinColor.textSecondary)
            case .topic:
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: CheinRadius.xs) {
                        ForEach(L06Lists.topicTags, id: \.zh) { tag in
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
                            .buttonStyle(.plain)
                        }
                    }
                }
                L06Editor(prompt: CheinCopy(zh: "自定义话题，例如：城市夜跑", en: "Custom topic, e.g. night run"), text: $customTopic)
                CheinFormConfirm(isComplete: !customTopic.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, missing: CheinCopy(zh: "请输入话题", en: "Enter a topic").text(lang)) {
                    let raw = customTopic.trimmingCharacters(in: .whitespacesAndNewlines)
                    topic = raw.hasPrefix("#") ? raw : "#\(raw)"
                    customTopic = ""
                    sheet = nil
                    session.bump(.selection)
                }
            case .club:
                ForEach(L06Lists.clubs) { club in
                    Button {
                        self.club = club.title.text(lang)
                        sheet = nil
                        session.bump(.selection)
                    } label: {
                        VStack(alignment: .leading, spacing: CheinRadius.xs) {
                            L06Label(club.title, weight: .semibold)
                            L06Label(club.detail, style: .footnote, color: CheinColor.textSecondary)
                        }
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinColor.ground)
        .presentationDetents([.large])
    }

    private func deleteDraft(_ draft: L06Draft) {
        drafts.removeAll { $0.id == draft.id }
        session.offerUndo(CheinCopy(zh: "草稿已删除", en: "Draft deleted")) { drafts.append(draft) }
    }
}

private struct L06Draft: Identifiable {
    let id: String
    let text: CheinCopy
    let when: CheinCopy
    let pics: Int
}

private enum ComposeSheet: String, Identifiable {
    case drafts, place, activity, topic, club
    var id: String { rawValue }
    var title: CheinCopy {
        switch self {
        case .drafts: CheinCopy(zh: "草稿箱", en: "Drafts")
        case .place: CheinCopy(zh: "添加地点", en: "Add place")
        case .activity: CheinCopy(zh: "选择活动", en: "Choose event")
        case .topic: CheinCopy(zh: "添加话题", en: "Add topic")
        case .club: CheinCopy(zh: "发到俱乐部", en: "Post to a club")
        }
    }
}
