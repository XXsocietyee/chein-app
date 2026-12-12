import SwiftUI
import CheinDesign

@MainActor
struct IMNewView: View {
    @EnvironmentObject private var session: L06Session
    let state: String
    @State private var query = ""

    private var people: [(String, CheinCopy)] {
        state == "empty" ? [] : [
            ("you", CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club")),
            ("lin", CheinCopy(zh: "常一起走", en: "Often walk together")),
            ("host", CheinCopy(zh: "外滩夜行俱乐部 · 群主", en: "Bund Night Walk Club · Owner")),
            ("bei", CheinCopy(zh: "杭州", en: "Hangzhou"))
        ]
    }

    var body: some View {
        L06Page(title: CheinCopy(zh: "新消息", en: "New messages")) {
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    L06Search(prompt: CheinCopy(zh: "搜索好友或俱乐部成员", en: "Search friends or club members"), text: $query)
                    L06Group {
                        L06Line(title: CheinCopy(zh: "新建群聊", en: "New group chat"), chevron: true) { session.go("channel-create") }
                        L06Line(title: CheinCopy(zh: "扫码添加好友", en: "Scan to add friend"), chevron: true) { session.go("scan-entry") }
                    }
                    L06SectionTitle(copy: CheinCopy(zh: "好友", en: "Friends"))
                    if filtered.isEmpty {
                        L06Status(title: CheinCopy(zh: "还没有好友", en: "No friends yet"), detail: CheinCopy(zh: "在俱乐部里认识新朋友吧", en: "Meet new friends in clubs"))
                    } else {
                        L06Group {
                            ForEach(filtered, id: \.0) { person in
                                Button {
                                    session.go("im-chat", context: ["peer": person.0])
                                } label: {
                                    HStack(spacing: CheinRadius.s) {
                                        L06Avatar(id: person.0)
                                        VStack(alignment: .leading, spacing: CheinRadius.xs) {
                                            L06Label(L06People.name(person.0), weight: .semibold)
                                            L06Label(person.1, style: .footnote, color: CheinColor.textSecondary)
                                        }
                                        Spacer()
                                    }
                                    .padding(.horizontal, CheinSpace.side)
                                    .frame(minHeight: CheinSpace.rowHeight)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(Text(CheinCopy(zh: "给 \(L06People.name(person.0).zh) 发消息", en: "Message \(L06People.name(person.0).en)").text(lang)))
                            }
                        }
                    }
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
        }
    }

    @Environment(\.cheinLang) private var lang

    private var filtered: [(String, CheinCopy)] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return people }
        return people.filter {
            L06People.name($0.0).text(lang).localizedCaseInsensitiveContains(q) || $0.1.text(lang).localizedCaseInsensitiveContains(q)
        }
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

    var body: some View {
        L06Page(title: CheinCopy(zh: "主页", en: "Profile"), large: false) {
            if phase == "missing" {
                L06Status(title: CheinCopy(zh: "链接参数不完整", en: "Link parameters are incomplete"), detail: CheinCopy(zh: "没有找到这位玩家", en: "Couldn't find this player"), actionTitle: CheinCopy(zh: "返回", en: "Back")) { session.back() }
            } else if phase == "loading" {
                L06Skeleton(rows: 3)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                        HStack(alignment: .center, spacing: CheinSpace.side) {
                            Button { sheet = .avatar } label: { L06Avatar(id: person) }
                                .buttonStyle(.plain)
                                .accessibilityLabel(Text(CheinCopy(zh: "查看头像", en: "View photo").text(lang)))
                            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                                L06Label(L06People.name(person), style: .title3, weight: .bold)
                                L06Label(phase == "empty" ? CheinCopy(zh: "Lv.1 城市探索者", en: "Lv.1 City explorer") : L06People.level(person), style: .footnote, color: CheinColor.textSecondary)
                                L06Label(L06People.city(person), style: .footnote, color: CheinColor.textSecondary)
                            }
                        }
                        .padding(.horizontal, CheinSpace.side)
                        HStack(spacing: CheinSpace.sectionTop) {
                            stat(CheinCopy(zh: "关注", en: "Following"), phase == "empty" ? 0 : L06People.following(person)) { session.go("follow-list", context: ["tab": "0"]) }
                            stat(CheinCopy(zh: "粉丝", en: "Followers"), fans) { session.go("follow-list", context: ["tab": "1"]) }
                        }
                        .padding(.horizontal, CheinSpace.side)
                        if phase == "blocked" {
                            L06Banner(text: CheinCopy(zh: "你已拉黑对方", en: "You've blocked them"), actionTitle: CheinCopy(zh: "解除", en: "Unblock")) {
                                session.ask(CheinCopy(zh: "解除拉黑？", en: "Unblock?"), confirm: CheinCopy(zh: "解除", en: "Unblock")) {
                                    phase = "normal"
                                    session.toast("已解除拉黑", "Unblocked")
                                }
                            }
                        }
                        HStack(spacing: CheinRadius.s) {
                            CheinButton((following ? CheinCopy(zh: "已关注", en: "Following") : CheinCopy(zh: "关注", en: "Follow")).text(lang), haptic: .success) { follow() }
                            L06IconButton(systemName: "ellipsis", label: CheinCopy(zh: "更多", en: "More")) { more() }
                        }
                        .padding(.horizontal, CheinSpace.side)
                        HStack(spacing: CheinRadius.xs) {
                            chip(CheinCopy(zh: "帖文", en: "Posts"), 0)
                            chip(CheinCopy(zh: "成就", en: "Achievements"), 1)
                            chip(CheinCopy(zh: "关于", en: "About"), 2)
                        }
                        .padding(.horizontal, CheinSpace.side)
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
            person = session.context["person"] ?? "you"
            following = state == "following"
            fans = (state == "empty" ? 0 : L06People.fans(person)) + (following ? 1 : 0)
        }
        .sheet(item: $sheet) { item in
            profileSheet(item)
        }
    }

    private func stat(_ title: CheinCopy, _ value: Int, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                Text("\(value)").font(.chein(.title3, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                L06Label(title, style: .footnote, color: CheinColor.textSecondary)
            }
            .frame(minHeight: CheinHit.minimum, alignment: .leading)
        }
        .buttonStyle(.plain)
    }

    private func chip(_ title: CheinCopy, _ index: Int) -> some View {
        CheinChip(title.text(lang), isOn: tab == index) {
            tab = index
            session.bump(.selection)
        }
    }

    @ViewBuilder
    private var posts: some View {
        if phase == "empty" || (person != "you" && person != "me") {
            L06Status(title: CheinCopy(zh: "还没有帖文", en: "No posts yet"))
        } else {
            Button {
                session.go("post-detail", context: ["post": person == "me" ? "p1" : "p2"])
            } label: {
                CheinThreadPost(
                    name: L06People.name(person).text(lang),
                    body: (person == "me" ? CheinCopy(zh: "昨晚的外滩夜行路线太好玩了，第三个线索在老码头。", en: "Last night's Bund Night Walk was great. The third clue is at the Old Dock.") : CheinCopy(zh: "胶片计划第二站，光线刚刚好。", en: "Second stop of the film project. The light was just right.")).text(lang),
                    meta: (person == "me" ? CheinCopy(zh: "外滩夜行俱乐部 · 2 小时前", en: "Bund Night Walk Club · 2 hours ago") : CheinCopy(zh: "苏州河摄影社 · 昨天", en: "Suzhou Creek Photo Club · Yesterday")).text(lang)
                )
            }
            .buttonStyle(.plain)
            .padding(.horizontal, CheinSpace.side)
        }
    }

    @ViewBuilder
    private var achievements: some View {
        if phase == "empty" {
            L06Status(title: CheinCopy(zh: "还没有成就", en: "No achievements yet"))
        } else {
            L06Group {
                L06Line(title: CheinCopy(zh: "城市点亮 8%", en: "City lit up 8%"), subtitle: CheinCopy(zh: "\(L06People.city(person).zh) · 已点亮 21 个街区", en: "\(L06People.city(person).en) · Lit up 21 districts")) {
                    session.toast("仅本人可查看详细点亮地图", "Only you can view the detailed lit-up map", haptic: .selection)
                }
                L06Line(title: CheinCopy(zh: "徽章", en: "Badges"), subtitle: CheinCopy(zh: "已获得 4 枚", en: "Earned 4"), chevron: true) { sheet = .badges }
            }
        }
    }

    private var about: some View {
        L06Group {
            L06Line(title: CheinCopy(zh: "个人简介", en: "Bio"), subtitle: phase == "empty" ? CheinCopy(zh: "这个人很懒，什么都没写", en: "This person hasn't written a bio yet.") : L06People.bio(person))
            L06Line(title: CheinCopy(zh: "常驻城市", en: "Home city"), value: L06People.city(person))
            L06Line(title: CheinCopy(zh: "加入城瘾", en: "Joined Chein"), value: CheinCopy(zh: "2025年3月", en: "March 2025"))
        }
    }

    private func follow() {
        if phase == "signed-out" { session.go("login"); return }
        if phase == "blocked" { session.toast("已拉黑，无法关注", "Blocked; can't follow", haptic: .warning); return }
        if following {
            session.ask(CheinCopy(zh: "不再关注 \(L06People.name(person).zh)？", en: "Unfollow \(L06People.name(person).en)?"), confirm: CheinCopy(zh: "不再关注", en: "Unfollow")) {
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

    private func more() {
        if phase == "signed-out" { session.go("login"); return }
        let blocked = phase == "blocked"
        session.showMenu(nil, items: [
            L06MenuItem("发私信", "Send direct message") { session.go("im-chat", context: ["peer": person]) },
            L06MenuItem("分享主页", "Share profile") { session.openShare() },
            L06MenuItem("举报", "Report", destructive: true) { session.go("report") },
            L06MenuItem(blocked ? "解除拉黑" : "拉黑", blocked ? "Unblock" : "Block", destructive: !blocked) {
                if blocked {
                    session.ask(CheinCopy(zh: "解除拉黑？", en: "Unblock?"), confirm: CheinCopy(zh: "解除", en: "Unblock")) {
                        phase = "normal"
                        session.toast("已解除拉黑", "Unblocked")
                    }
                } else {
                    session.ask(CheinCopy(zh: "拉黑 \(L06People.name(person).zh)？", en: "Block \(L06People.name(person).en)?"), message: CheinCopy(zh: "拉黑后对方无法关注你、给你发消息，也看不到你的动态。", en: "Once blocked, they can't follow you, message you, or see your updates."), confirm: CheinCopy(zh: "拉黑", en: "Block")) {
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
                Spacer()
                L06Label(item == .avatar ? L06People.name(person) : CheinCopy(zh: "TA 的徽章", en: "Their badges"), style: .title3, weight: .bold)
                Spacer()
                Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
            if item == .avatar {
                ZStack {
                    Circle().fill(L06People.color(person))
                    Text(L06People.letter(person)).font(.chein(.largeTitle, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                }
                .frame(width: CheinSpace.rowHeight * 2, height: CheinSpace.rowHeight * 2)
            } else {
                let badges = [
                    CheinCopy(zh: "夜行者", en: "Night walker"),
                    CheinCopy(zh: "胶片人", en: "Film photographer"),
                    CheinCopy(zh: "寻味家", en: "Taste Seeker"),
                    CheinCopy(zh: "初次漫游", en: "First Roam")
                ]
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 2), spacing: CheinSpace.cardGap) {
                    ForEach(Array(badges.enumerated()), id: \.offset) { _, badge in
                        Button {
                            sheet = nil
                            session.go("badge-3d")
                        } label: {
                            VStack(spacing: CheinRadius.xs) {
                                Image(systemName: "seal")
                                    .font(.chein(.title3))
                                    .foregroundStyle(CheinColor.textPrimary)
                                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                    .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.m))
                                L06Label(badge, style: .caption)
                            }
                            .frame(minHeight: CheinHit.minimum)
                        }
                        .buttonStyle(.plain)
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
}

private enum ProfileSheet: String, Identifiable {
    case avatar, badges
    var id: String { rawValue }
}

@MainActor
struct BlockedUsersView: View {
    @EnvironmentObject private var session: L06Session
    let state: String
    @State private var people: [BlockedPerson] = [
        BlockedPerson(id: "spam", name: CheinCopy(zh: "刷屏的小号", en: "Spam accounts"), detail: CheinCopy(zh: "12月3日 · 来自 #闲聊", en: "Dec 3 · from #chat"), letter: "刷"),
        BlockedPerson(id: "scalper", name: CheinCopy(zh: "路线黄牛", en: "Route scalper"), detail: CheinCopy(zh: "11月20日 · 来自私信", en: "Nov 20 · from a direct message"), letter: "黄")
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
                                    Circle().fill(CheinColor.destructive)
                                    Text(person.letter).font(.chein(.body, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                                }
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                                    L06Label(person.name, weight: .semibold)
                                    L06Label(person.detail, style: .footnote, color: CheinColor.textSecondary)
                                }
                                Spacer()
                                Button {
                                    remove(person)
                                } label: {
                                    L06Label(CheinCopy(zh: "移出", en: "Remove"), style: .footnote, weight: .semibold, color: CheinColor.primaryText)
                                        .padding(.horizontal, CheinSpace.side)
                                        .frame(minHeight: CheinHit.minimum)
                                        .background(CheinColor.primaryFill, in: Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minHeight: CheinSpace.rowHeight)
                        }
                    }
                    L06Foot(copy: CheinCopy(zh: "被拉黑的人不能私信你、评论你的帖文，也看不到你的漫游动态。对方不会收到通知。", en: "Blocked people can't message you, comment on your posts, or see your roam activity. They won't be notified."))
                }
            }
        }
    }

    private func remove(_ person: BlockedPerson) {
        people.removeAll { $0.id == person.id }
        session.offerUndo(CheinCopy(zh: "已移出黑名单", en: "Removed from blocked list")) {
            people.append(person)
        }
    }
}

private struct BlockedPerson: Identifiable {
    let id: String
    let name: CheinCopy
    let detail: CheinCopy
    let letter: String
}

@MainActor
struct SocialPrivacyView: View {
    @EnvironmentObject private var session: L06Session
    @Environment(\.cheinLang) private var lang
    @State private var dm = 2
    @State private var comments = CheinCopy(zh: "所有人", en: "Everyone")
    @State private var showCity = true
    @State private var remix = true
    @State private var mapStatus = true
    @State private var nearby = false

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
                            session.toast("已改为\(option.zh)", "Now: \(option.en)", haptic: .selection)
                        } label: {
                            HStack {
                                L06Label(option, weight: dm == index ? .semibold : .regular)
                                Spacer()
                                if dm == index {
                                    Image(systemName: "checkmark")
                                        .font(.chein(.body, weight: .bold))
                                        .foregroundStyle(CheinColor.textPrimary)
                                }
                            }
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minHeight: CheinSpace.rowHeight)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                L06SectionTitle(copy: CheinCopy(zh: "帖文", en: "Posts"))
                L06Group {
                    L06Line(title: CheinCopy(zh: "谁能评论我的帖文", en: "Who can comment on my posts"), value: comments, chevron: true) {
                        session.showMenu(CheinCopy(zh: "谁能评论", en: "Who can comment"), items: ["所有人", "我关注的人", "关闭评论"].enumerated().map { _, zh in
                            let en = zh == "所有人" ? "Everyone" : zh == "我关注的人" ? "People I follow" : "Turn off comments"
                            return L06MenuItem(zh, en) {
                                comments = CheinCopy(zh: zh, en: en)
                                session.toast("评论权限：\(zh)", "Comment permission: \(en)", haptic: .selection)
                            }
                        })
                    }
                    L06ToggleRow(title: CheinCopy(zh: "在帖文里显示我的城市", en: "Show my city in posts"), isOn: $showCity) { _ in session.bump(.selection) }
                    L06ToggleRow(title: CheinCopy(zh: "允许别人改编我的玩法", en: "Allow others to remix my gameplay"), subtitle: CheinCopy(zh: "改编会注明出处", en: "Remixes credit the original"), isOn: $remix) { _ in session.bump(.selection) }
                }
                L06SectionTitle(copy: CheinCopy(zh: "漫游", en: "Roam"))
                L06Group {
                    L06ToggleRow(title: CheinCopy(zh: "在地图上显示我的状态", en: "Show my status on the map"), subtitle: CheinCopy(zh: "关闭后不显示实时位置，打卡匿名", en: "When off, your live location isn't shown and check-ins are anonymous"), isOn: $mapStatus) { _ in session.bump(.selection) }
                    L06ToggleRow(title: CheinCopy(zh: "附近的人可以看到我", en: "People nearby can see me"), isOn: $nearby) { _ in session.bump(.selection) }
                }
                L06Group {
                    L06Line(title: CheinCopy(zh: "黑名单", en: "Blocked"), value: CheinCopy(zh: "2", en: "2"), chevron: true) { session.go("blocked-users") }
                }
                .padding(.top, CheinSpace.sectionTop)
            }
        }
    }
}
