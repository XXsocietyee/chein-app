import SwiftUI
import CheinDesign

@MainActor
struct IMNewView: View {
    @EnvironmentObject private var session: L06Session
    @Environment(\.cheinLang) private var lang
    let state: String
    @State private var query = ""

    private var people: [(String, CheinCopy, CheinCopy)] {
        state == "empty" ? [] : [
            ("you", CheinCopy(zh: "阿柚", en: "Ayou"), CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club")),
            ("lin", CheinCopy(zh: "林野", en: "Lin Ye"), CheinCopy(zh: "常一起走", en: "Often walk together")),
            ("host", CheinCopy(zh: "老周", en: "Lao Zhou"), CheinCopy(zh: "外滩夜行俱乐部 · 群主", en: "Bund Night Walk Club · Owner")),
            ("bei", CheinCopy(zh: "小北", en: "Xiao Bei"), CheinCopy(zh: "杭州", en: "Hangzhou"))
        ]
    }

    var body: some View {
        L06Page(title: CheinCopy(zh: "新消息", en: "New messages")) {
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    L06Search(prompt: CheinCopy(zh: "搜索好友或俱乐部成员", en: "Search friends or club members"), text: $query)
                        .accessibilityLabel(Text(CheinCopy(zh: "搜索联系人", en: "Search contacts").text(lang)))
                    L06Group {
                        L06Line(title: CheinCopy(zh: "新建群聊", en: "New group chat"), chevron: true) { open("channel-create") }
                        L06Line(title: CheinCopy(zh: "扫码添加好友", en: "Scan to add friend"), chevron: true) { open("scan-entry") }
                    }
                    L06SectionTitle(copy: CheinCopy(zh: "好友", en: "Friends"))
                    if people.isEmpty {
                        L06Status(title: CheinCopy(zh: "还没有好友", en: "No friends yet"), detail: CheinCopy(zh: "在俱乐部里认识新朋友吧", en: "Meet new friends in clubs"))
                    } else if filtered.isEmpty {
                        L06Status(title: CheinCopy(zh: "没有找到这位好友", en: "Couldn't find this friend"))
                    } else {
                        L06Group {
                            ForEach(filtered, id: \.0) { person in
                                Button {
                                    open("im-chat", context: ["peer": person.0])
                                } label: {
                                    HStack(spacing: CheinRadius.s) {
                                        L06Avatar(id: person.0)
                                        VStack(alignment: .leading, spacing: CheinRadius.xs) {
                                            L06Label(person.1, weight: .semibold)
                                            L06Label(person.2, style: .footnote, color: CheinColor.textSecondary)
                                        }
                                        Spacer(minLength: CheinRadius.xs)
                                    }
                                    .padding(.horizontal, CheinSpace.side)
                                    .frame(minHeight: CheinSpace.rowHeight)
                                }
                                .buttonStyle(L06ChannelViewsPressStyle())
                                .accessibilityLabel(Text(CheinCopy(zh: "给 \(person.1.zh) 发消息", en: "Message \(person.1.en)").text(lang)))
                            }
                        }
                    }
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
        }
        .l06EdgeBack()
    }

    private var filtered: [(String, CheinCopy, CheinCopy)] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return people }
        return people.filter {
            $0.1.text(lang).localizedCaseInsensitiveContains(q) || $0.2.text(lang).localizedCaseInsensitiveContains(q)
        }
    }

    private func open(_ id: String, context: [String: String]? = nil) {
        session.go(CheinLink.to(id), context: context)
    }
}

@MainActor
struct FriendProfileView: View {
    @EnvironmentObject private var session: L06Session
    @Environment(\.cheinLang) private var lang
    let state: String
    @State private var person = "you"
    @State private var phase = "normal"
    @State private var tab = 0
    @State private var following = false
    @State private var fans = 0
    @State private var sheet: ProfileSheet?
    @State private var showShare = false
    @State private var motionMenu: L06Menu?
    @State private var motionDialog: L06Dialog?

    var body: some View {
        L06Page(title: CheinCopy(zh: "主页", en: "Profile"), large: false) {
            if phase == "missing" {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    L06Label(CheinCopy(zh: "个人主页", en: "Profile"), style: .largeTitle, weight: .bold)
                        .padding(.horizontal, CheinSpace.side)
                    L06Status(title: CheinCopy(zh: "链接参数不完整", en: "Link parameters are incomplete"), detail: CheinCopy(zh: "没有找到这位玩家", en: "Couldn't find this player"), actionTitle: CheinCopy(zh: "返回", en: "Back")) { session.back() }
                }
            } else if phase == "loading" {
                L06Skeleton(rows: 3)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                        hero
                        identity
                        stats
                        if phase == "blocked" { blockedBanner }
                        actions
                        tabs
                        if tab == 0 { posts }
                        if tab == 1 { achievements }
                        if tab == 2 { about }
                    }
                    .padding(.bottom, CheinSpace.sectionTop)
                }
            }
        }
        .onAppear {
            phase = state
            person = session.context["person"] ?? session.context["id"] ?? "you"
            following = state == "following"
            fans = (state == "empty" ? 0 : L06People.fans(person)) + (following ? 1 : 0)
        }
        .l06EdgeBack()
        .overlay {
            L06DragSheet(isPresented: sheetPresented, recessed: motionMenu != nil || motionDialog != nil) {
                if let sheet { profileSheet(sheet) }
            }
            L06DragSheet(isPresented: $showShare, recessed: motionMenu != nil || motionDialog != nil) { L06ShareSurface { showShare = false } }
            L06MotionChrome(menu: $motionMenu, dialog: $motionDialog)
        }
    }

    private var sheetPresented: Binding<Bool> {
        Binding(get: { sheet != nil }, set: { if !$0 { sheet = nil } })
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

    private var hero: some View {
            LinearGradient(colors: [L06People.color(person), CheinColor.ground], startPoint: .top, endPoint: .bottom)
            .frame(height: CheinSpace.sectionTop * 6)
            .overlay(alignment: .bottom) {
                LinearGradient(colors: [.clear, CheinColor.ground], startPoint: .top, endPoint: .bottom)
                    .frame(height: CheinSpace.side * 5)
            }
            .accessibilityHidden(true)
    }

    private var identity: some View {
        HStack(alignment: .center, spacing: CheinSpace.side) {
            Button { sheet = .avatar } label: {
                ZStack(alignment: .bottomTrailing) {
                    L06Avatar(id: person)
                        .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                    ZStack {
                        Circle().fill(CheinColor.ground)
                        Circle()
                            .fill(phase == "blocked" ? CheinColor.textTertiary : CheinColor.success)
                            .frame(width: CheinRadius.s, height: CheinRadius.s)
                    }
                    .frame(width: CheinRadius.m, height: CheinRadius.m)
                }
            }
            .buttonStyle(L06ChannelViewsPressStyle())
            .accessibilityLabel(Text(CheinCopy(zh: "查看头像", en: "View avatar").text(lang)))
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                L06Label(profileName(person), style: .title3, weight: .bold)
                L06Label(phase == "empty" ? CheinCopy(zh: "Lv.1 城市探索者", en: "Lv.1 City explorer") : profileLevel(person), style: .footnote, color: CheinColor.textSecondary)
                HStack(spacing: CheinRadius.xs) {
                    Image(systemName: "location.north.line")
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textSecondary)
                    L06Label(profileCity(person), style: .footnote, color: CheinColor.textSecondary)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, -CheinRadius.l)
    }

    private var stats: some View {
        HStack(spacing: CheinSpace.sectionTop) {
            stat(CheinCopy(zh: "关注", en: "Following"), phase == "empty" ? 0 : L06People.following(person)) { open("follow-list", context: ["tab": "0"]) }
            stat(CheinCopy(zh: "粉丝", en: "Followers"), fans) { open("follow-list", context: ["tab": "1"]) }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var blockedBanner: some View {
        HStack(spacing: CheinRadius.s) {
            Image(systemName: "lock")
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.destructive)
            L06Label(CheinCopy(zh: "你已拉黑对方", en: "You've blocked them"), style: .footnote, color: CheinColor.textSecondary)
            Spacer(minLength: CheinRadius.xs)
            Button(action: confirmUnblock) {
                L06Label(CheinCopy(zh: "解除", en: "Remove"), style: .footnote, weight: .semibold)
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
            }
            .buttonStyle(L06ChannelViewsPressStyle())
        }
        .padding(.horizontal, CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
    }

    private var actions: some View {
        HStack(spacing: CheinRadius.s) {
            CheinButton((following ? CheinCopy(zh: "已关注", en: "Following") : CheinCopy(zh: "关注", en: "Follow")).text(lang), haptic: .success) { follow() }
            Button(action: more) {
                Image(systemName: "ellipsis")
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
            }
            .buttonStyle(L06ChannelViewsPressStyle())
            .accessibilityLabel(Text(CheinCopy(zh: "更多", en: "More").text(lang)))
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var tabs: some View {
        HStack(spacing: 0) {
            tabButton(CheinCopy(zh: "帖文", en: "Posts"), 0)
            tabButton(CheinCopy(zh: "成就", en: "Achievements"), 1)
            tabButton(CheinCopy(zh: "关于", en: "About"), 2)
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func tabButton(_ title: CheinCopy, _ index: Int) -> some View {
        Button {
            tab = index
            session.bump(.selection)
        } label: {
            VStack(spacing: CheinRadius.xs) {
                L06Label(title, style: .subhead, weight: tab == index ? .semibold : .regular, color: tab == index ? CheinColor.textPrimary : CheinColor.textSecondary)
                Capsule()
                    .fill(tab == index ? CheinColor.textPrimary : .clear)
                    .frame(width: CheinRadius.sheet, height: CheinRadius.xs)
            }
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
        }
        .buttonStyle(L06ChannelViewsPressStyle())
    }

    private func stat(_ title: CheinCopy, _ value: Int, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                Text("\(value)").font(.chein(.title3, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                L06Label(title, style: .footnote, color: CheinColor.textSecondary)
            }
            .frame(minHeight: CheinHit.minimum, alignment: .leading)
        }
        .buttonStyle(L06ChannelViewsPressStyle())
    }

    @ViewBuilder
    private var posts: some View {
        let items = phase == "empty" ? [] : profilePosts
        if items.isEmpty {
            L06Label(CheinCopy(zh: "还没有帖文", en: "No posts yet"), style: .subhead, weight: .semibold)
                .frame(maxWidth: .infinity)
                .padding(.vertical, CheinRadius.sheet)
        } else {
            ForEach(items) { post in
                Button { open("post-detail", context: ["post": post.id]) } label: {
                    VStack(alignment: .leading, spacing: CheinRadius.s) {
                        L06Label(CheinCopy(zh: "\(post.place.zh) · \(post.when.zh)", en: "\(post.place.en) · \(post.when.en)"), style: .caption, color: CheinColor.textTertiary)
                        L06Label(post.text)
                        HStack(spacing: CheinSpace.side) {
                            Label("\(post.likes)", systemImage: "heart")
                            Label("\(post.comments)", systemImage: "bubble.right")
                        }
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(CheinSpace.side)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                }
                .buttonStyle(L06ChannelViewsPressStyle())
                .padding(.horizontal, CheinSpace.side)
            }
        }
    }

    private var profilePosts: [ProfilePost] {
        switch person {
        case "you":
            return [ProfilePost(id: "p2", place: CheinCopy(zh: "苏州河摄影社", en: "Suzhou Creek Photo Club"), when: CheinCopy(zh: "昨天", en: "Yesterday"), text: CheinCopy(zh: "胶片计划第二站，光线刚刚好。", en: "Second stop of the film project. The light was just right."), likes: 41, comments: 9)]
        case "me":
            return [ProfilePost(id: "p1", place: CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club"), when: CheinCopy(zh: "2 小时前", en: "2 hours ago"), text: CheinCopy(zh: "昨晚的外滩夜行路线太好玩了，第三个线索在老码头。", en: "Last night's Bund Night Walk was great. The third clue is at the Old Dock."), likes: 23, comments: 5)]
        default:
            return []
        }
    }

    @ViewBuilder
    private var achievements: some View {
        if phase == "empty" {
            L06Label(CheinCopy(zh: "还没有成就", en: "No achievements yet"), style: .subhead, weight: .semibold)
                .frame(maxWidth: .infinity)
                .padding(.vertical, CheinRadius.sheet)
        } else {
            L06Group {
                L06Line(title: CheinCopy(zh: "城市点亮 8%", en: "City lit up 8%"), subtitle: CheinCopy(zh: "\(profileCity(person).zh) · 已点亮 21 个街区", en: "\(profileCity(person).en) · Lit up 21 districts")) {
                    session.toast("仅本人可查看详细点亮地图", "Only you can view the detailed lit-up map", haptic: .selection)
                }
                L06Line(title: CheinCopy(zh: "徽章", en: "Badges"), subtitle: CheinCopy(zh: "已获得 4 枚", en: "Earned 4"), chevron: true) { sheet = .badges }
            }
        }
    }

    private var about: some View {
        L06Group {
            L06Line(title: CheinCopy(zh: "个人简介", en: "Bio"), subtitle: phase == "empty" ? CheinCopy(zh: "这个人很懒，什么都没写", en: "This person is lazy and wrote nothing") : profileBio(person))
            L06Line(title: CheinCopy(zh: "常驻城市", en: "Home city"), value: profileCity(person))
            L06Line(title: CheinCopy(zh: "加入城瘾", en: "Joined Chein"), value: CheinCopy(zh: "2025年3月", en: "March 2025"))
        }
    }

    private func follow() {
        if phase == "signed-out" { open("login"); return }
        if phase == "blocked" { session.toast("已拉黑，无法关注", "Blocked; can't follow", haptic: .warning); return }
        if following {
            stageAsk(CheinCopy(zh: "不再关注 \(profileName(person).zh)？", en: "Unfollow \(profileName(person).en)?"), confirm: CheinCopy(zh: "不再关注", en: "Unfollow")) {
                following = false
                fans = max(0, fans - 1)
                session.toast("已取消关注", "Unfollowed")
            }
        } else {
            following = true
            fans += 1
            session.toast("已关注", "Following")
        }
    }

    private func confirmUnblock() {
        stageAsk(CheinCopy(zh: "解除拉黑？", en: "Unblock?"), confirm: CheinCopy(zh: "解除", en: "Remove")) {
            phase = "normal"
            session.toast("已解除拉黑", "Unblocked")
        }
    }

    private func more() {
        if phase == "signed-out" { open("login"); return }
        let blocked = phase == "blocked"
        stageMenu(nil, items: [
            L06MenuItem("发私信", "Send direct message") { open("im-chat", context: ["peer": person]) },
            L06MenuItem("分享主页", "Share profile") { stageShare() },
            L06MenuItem("举报", "Report") { open("report") },
            L06MenuItem(blocked ? "解除拉黑" : "拉黑", blocked ? "Unblock" : "Block", destructive: !blocked) {
                if blocked {
                    confirmUnblock()
                } else {
                    stageAsk(CheinCopy(zh: "拉黑 \(profileName(person).zh)？", en: "Block \(profileName(person).en)?"), message: CheinCopy(zh: "拉黑后对方无法关注你、给你发消息，也看不到你的动态。", en: "Once blocked, they can't follow you, message you, or see your updates."), confirm: CheinCopy(zh: "拉黑", en: "Block")) {
                        phase = "blocked"
                        following = false
                        session.toast("已拉黑", "Blocked", haptic: .warning)
                    }
                }
            }
        ])
    }

    @ViewBuilder
    private func profileSheet(_ item: ProfileSheet) -> some View {
        VStack(spacing: CheinSpace.cardGap) {
            HStack {
                CheinGlassClose { sheet = nil }
                    .l06HeaderDrag()
                Spacer()
                L06Label(item == .avatar ? profileName(person) : CheinCopy(zh: "TA 的徽章", en: "Their badges"), style: .title3, weight: .bold)
                Spacer()
                Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
            if item == .avatar {
                ZStack {
                    Circle().fill(L06People.color(person))
                    Text(L06People.letter(person)).font(.chein(.largeTitle, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                }
                .frame(width: CheinSpace.sectionTop * 7 + CheinRadius.s, height: CheinSpace.sectionTop * 7 + CheinRadius.s)
            } else {
                let badges: [(CheinCopy, Color)] = [
                    (CheinCopy(zh: "夜行者", en: "Night walker"), CheinColor.success),
                    (CheinCopy(zh: "胶片人", en: "Film photographer"), CheinColor.accent),
                    (CheinCopy(zh: "寻味家", en: "Taste Seeker"), CheinColor.warning),
                    (CheinCopy(zh: "初次漫游", en: "First Roam"), CheinColor.sealInk)
                ]
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CheinRadius.s), count: 4), spacing: CheinSpace.cardGap) {
                    ForEach(Array(badges.enumerated()), id: \.offset) { _, badge in
                        Button {
                            sheet = nil
                            open("badge-3d", context: ["n": badge.0.zh])
                        } label: {
                            VStack(spacing: CheinRadius.xs) {
                                Image(systemName: "seal")
                                    .font(.chein(.title3))
                                    .foregroundStyle(CheinColor.textPrimary)
                                    .frame(width: CheinSpace.fieldHeight, height: CheinSpace.fieldHeight)
                                    .background(badge.1, in: CheinRadius.continuous(CheinRadius.m))
                                L06Label(badge.0, style: .caption)
                                    .multilineTextAlignment(.center)
                            }
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        }
                        .buttonStyle(L06ChannelViewsPressStyle())
                        .accessibilityLabel(Text(CheinCopy(zh: "\(badge.0.zh) · 已获得，查看徽章", en: "\(badge.0.en), earned. View badge").text(lang)))
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinColor.ground)
        .presentationDetents([.large])
    }

    private func open(_ id: String, context: [String: String]? = nil) {
        session.go(CheinLink.to(id), context: context)
    }
}

private struct ProfilePost: Identifiable {
    let id: String
    let place: CheinCopy
    let when: CheinCopy
    let text: CheinCopy
    let likes: Int
    let comments: Int
}

private enum ProfileSheet: String, Identifiable {
    case avatar, badges
    var id: String { rawValue }
}

private func profileName(_ id: String) -> CheinCopy {
    switch id {
    case "me": CheinCopy(zh: "探索者", en: "Explorer")
    case "you": CheinCopy(zh: "阿柚", en: "Ayou")
    case "lin": CheinCopy(zh: "林野", en: "Lin Ye")
    case "bei": CheinCopy(zh: "小北", en: "Xiao Bei")
    case "host": CheinCopy(zh: "群主·老陈", en: "Lao Chen")
    case "mo": CheinCopy(zh: "墨墨", en: "Mo Mo")
    case "hub": CheinCopy(zh: "城瘾Hub", en: "Chein Hub")
    default: CheinCopy(zh: id, en: id)
    }
}

private func profileLevel(_ id: String) -> CheinCopy {
    switch id {
    case "you": CheinCopy(zh: "Lv.4 城市摄影师", en: "Lv.4 City Photographer")
    case "lin": CheinCopy(zh: "Lv.3 城市漫游者", en: "Lv.3 City Roamer")
    case "bei": CheinCopy(zh: "Lv.2 城市探索者", en: "Lv.2 City Explorer")
    case "host": CheinCopy(zh: "Lv.6 俱乐部主理人", en: "Lv.6 Club Host")
    case "hub": CheinCopy(zh: "官方账号", en: "Official account")
    default: CheinCopy(zh: "Lv.1 城市探索者", en: "Lv.1 City Explorer")
    }
}

private func profileCity(_ id: String) -> CheinCopy {
    id == "bei" ? CheinCopy(zh: "杭州", en: "Hangzhou") : CheinCopy(zh: "上海", en: "Shanghai")
}

private func profileBio(_ id: String) -> CheinCopy {
    switch id {
    case "you": CheinCopy(zh: "用胶片记住每一条街。", en: "Remember every street on film.")
    case "lin": CheinCopy(zh: "今天沿着街区找到了一处新的城市细节。", en: "Found a new city detail along the neighborhood today.")
    case "host": CheinCopy(zh: "外滩夜行俱乐部主理人。", en: "Bund Night Walk Club manager.")
    case "hub": CheinCopy(zh: "城瘾官方。", en: "Chein Official.")
    default: CheinCopy(zh: "这个人很懒，什么都没写", en: "This person is lazy and wrote nothing")
    }
}

@MainActor
struct BlockedUsersView: View {
    @EnvironmentObject private var session: L06Session
    let state: String
    @State private var people: [BlockedPerson] = [
        BlockedPerson(id: "spam", name: CheinCopy(zh: "刷屏的小号", en: "Spam accounts"), detail: CheinCopy(zh: "12月3日 · 来自 #闲聊", en: "Dec 3 · from #chat"), letter: "刷", tint: CheinColor.destructive),
        BlockedPerson(id: "scalper", name: CheinCopy(zh: "路线黄牛", en: "Route scalper"), detail: CheinCopy(zh: "11月20日 · 来自私信", en: "Nov 20 · from a direct message"), letter: "黄", tint: CheinColor.accent)
    ]

    var body: some View {
        L06Page(title: CheinCopy(zh: "黑名单", en: "Blocked"), settings: true) {
            if state == "empty" || people.isEmpty {
                L06Status(title: CheinCopy(zh: "黑名单是空的", en: "Blocked list is empty"), detail: CheinCopy(zh: "在用户主页或消息的长按菜单里可以拉黑", en: "Block people from the long-press menu on a profile or message"))
            } else {
                ScrollView {
                    L06SectionTitle(copy: CheinCopy(zh: "已拉黑 \(people.count) 人", en: "Blocked \(people.count)"))
                    L06Group {
                        ForEach(people) { person in
                            HStack(spacing: CheinRadius.s) {
                                ZStack {
                                    Circle().fill(person.tint)
                                    Text(person.letter).font(.chein(.body, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                                }
                                .frame(width: CheinRadius.sheet, height: CheinRadius.sheet)
                                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                                    L06Label(person.name, weight: .semibold)
                                    L06Label(person.detail, style: .footnote, color: CheinColor.textSecondary)
                                }
                                Spacer(minLength: CheinRadius.xs)
                                Button { remove(person) } label: {
                                    L06Label(CheinCopy(zh: "移出", en: "Remove"), style: .footnote, weight: .semibold)
                                        .padding(.horizontal, CheinSpace.side)
                                        .frame(minHeight: CheinHit.minimum)
                                        .background(CheinColor.secondaryFill, in: Capsule())
                                }
                                .buttonStyle(L06ChannelViewsPressStyle())
                            }
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minHeight: CheinSpace.rowHeight)
                            .accessibilityElement(children: .contain)
                            .accessibilityLabel(Text(person.name.zh))
                        }
                    }
                    L06Foot(copy: CheinCopy(zh: "被拉黑的人不能私信你、评论你的帖文，也看不到你的漫游动态。对方不会收到通知。", en: "Blocked people can't message you, comment on your posts, or see your roam activity. They won't be notified."))
                }
            }
        }
        .l06EdgeBack()
        .animation(CheinMotion.push, value: people.count)
    }

    private func remove(_ person: BlockedPerson) {
        people.removeAll { $0.id == person.id }
        session.toast("已移出黑名单", "Removed from blocked list", haptic: .selection)
    }
}

private struct BlockedPerson: Identifiable {
    let id: String
    let name: CheinCopy
    let detail: CheinCopy
    let letter: String
    let tint: Color
}

@MainActor
struct SocialPrivacyView: View {
    @EnvironmentObject private var session: L06Session
    @State private var dm = 2
    @State private var comments = CheinCopy(zh: "所有人", en: "Everyone")
    @State private var showCity = true
    @State private var remix = true
    @State private var mapStatus = true
    @State private var nearby = false
    @State private var motionMenu: L06Menu?
    @State private var motionDialog: L06Dialog?

    private let dmOptions: [CheinCopy] = [
        CheinCopy(zh: "所有人", en: "Everyone"),
        CheinCopy(zh: "我关注的人", en: "People I follow"),
        CheinCopy(zh: "同俱乐部成员", en: "Same-club members"),
        CheinCopy(zh: "不允许", en: "Don't Allow")
    ]

    var body: some View {
        L06Page(title: CheinCopy(zh: "私信与帖文隐私", en: "DM and post privacy"), settings: true) {
            ScrollView {
                L06SectionTitle(copy: CheinCopy(zh: "谁可以私信我", en: "Who can message me"))
                L06Group {
                    ForEach(Array(dmOptions.enumerated()), id: \.offset) { index, option in
                        Button {
                            dm = index
                            session.bump(.selection)
                        } label: {
                            HStack {
                                L06Label(option, weight: dm == index ? .semibold : .regular)
                                Spacer(minLength: CheinRadius.xs)
                                if dm == index {
                                    Image(systemName: "checkmark")
                                        .font(.chein(.body, weight: .bold))
                                        .foregroundStyle(CheinColor.accent)
                                }
                            }
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minHeight: CheinSpace.rowHeight)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(L06ChannelViewsPressStyle())
                        .accessibilityAddTraits(dm == index ? .isSelected : [])
                    }
                }
                L06SectionTitle(copy: CheinCopy(zh: "帖文", en: "Posts"))
                L06Group {
                    L06Line(title: CheinCopy(zh: "谁能评论我的帖文", en: "Who can comment on my posts"), value: comments, chevron: true) { commentMenu() }
                    L06ToggleRow(title: CheinCopy(zh: "在帖文里显示我的城市", en: "Show my city in posts"), isOn: $showCity) { _ in
                        session.bump(.selection)
                    }
                    L06ToggleRow(title: CheinCopy(zh: "允许别人改编我的玩法", en: "Allow others to remix my gameplay"), subtitle: CheinCopy(zh: "改编会注明出处", en: "Remixes credit the original"), isOn: $remix) { _ in
                        session.bump(.selection)
                    }
                }
                L06SectionTitle(copy: CheinCopy(zh: "漫游", en: "Roam"))
                L06Group {
                    L06ToggleRow(title: CheinCopy(zh: "在地图上显示我的状态", en: "Show my status on the map"), subtitle: CheinCopy(zh: "关闭后不显示实时位置，打卡匿名", en: "When off, your live location isn't shown and check-ins are anonymous"), isOn: $mapStatus) { _ in
                        session.bump(.selection)
                    }
                    L06ToggleRow(title: CheinCopy(zh: "附近的人可以看到我", en: "People nearby can see me"), isOn: $nearby) { _ in
                        session.bump(.selection)
                    }
                }
                L06Group {
                    L06Line(title: CheinCopy(zh: "黑名单", en: "Blocked"), value: CheinCopy(zh: "2", en: "2"), chevron: true) {
                        session.go(CheinLink.to("blocked-users"))
                    }
                }
                .padding(.top, CheinSpace.sectionTop)
            }
        }
        .l06EdgeBack()
        .overlay { L06MotionChrome(menu: $motionMenu, dialog: $motionDialog) }
    }

    private func stageMenu(_ title: CheinCopy? = nil, items: [L06MenuItem]) {
        motionMenu = L06Menu(title: title, items: items)
        session.bump(.medium)
    }

    private func commentMenu() {
        let choices = [
            ("所有人", "Everyone"),
            ("我关注的人", "People I follow"),
            ("关闭评论", "Turn off comments")
        ]
        stageMenu(CheinCopy(zh: "谁能评论", en: "Who can comment"), items: choices.map { zh, en in
            L06MenuItem(zh, en) {
                comments = CheinCopy(zh: zh, en: en)
                session.toast("评论权限：\(zh)", "Comment permission: \(en)", haptic: .selection)
            }
        })
    }
}
