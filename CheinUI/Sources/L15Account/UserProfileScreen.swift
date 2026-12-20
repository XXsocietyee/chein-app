import CheinRoute
import CheinAssets
import CheinDesign
import SwiftUI

struct UserProfileScreen: View {
    @EnvironmentObject private var hub: AccountHub
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.cheinSessionPage) private var sessionPage
    let state: String
    let params: [String: String]
    @State private var phase: String
    @State private var tab = 0
    @State private var following = false
    /// Live own profile and posts (nil = sample data: previews, CheinHost, tests).
    @State private var liveSelf: L15ASelfProfile?
    @State private var livePosts: [L15APost]?
    @State private var livePostsFailed = false
    @State private var reloadTick = 0

    init(state: String, params: [String: String]) {
        self.state = state
        self.params = params
        _phase = State(initialValue: state)
    }

    /// QA-173: live sessions have no follow list to open (the backend has no `api/user/follow-list`).
    private var canSelectMember: Bool {
        L15ALive.data == nil && sessionPage != nil && CheinSessionPage.path(for: "follow-list") != nil
    }

    private var isSelf: Bool { phase == "self" || params["self"] == "1" }

    private var person: AccountPerson {
        if let id = params["id"], let found = AccountSample.people.first(where: { $0.id == id }) {
            return found
        }
        return AccountSample.people[0]
    }

    var body: some View {
        AccountScreen(ground: .content) {
            ZStack(alignment: .top) {
                CheinAmbientGround()
                ScrollView {
                    if phase == "missing-param" {
                        AccountLargeTitle(title: C("个人主页", "Profile"))
                        AccountStatus(
                            systemImage: "person",
                            title: C("链接已失效", "Link has expired"),
                            detail: C("这个主页链接缺少用户信息", "This profile link is missing user info"),
                            actionTitle: canSelectMember ? C("查看关注与粉丝", "View following and followers") : C("返回", "Back")
                        ) {
                            if canSelectMember { hub.go("follow-list") }
                            else { hub.back() }
                        }
                    } else if phase == "signed-out" {
                        AccountLargeTitle(title: C("个人主页", "Profile"))
                        AccountStatus(
                            systemImage: "person",
                            title: C("登录后查看", "Sign in to view"),
                            detail: C("登录后查看你的个人主页", "Sign in to view your profile"),
                            actionTitle: C("登录", "Sign in")
                        ) { hub.go("login") }
                    } else if phase == "loading" {
                        profileSkeleton
                    } else if phase == "error" {
                        AccountStatus(
                            systemImage: "exclamationmark.triangle",
                            title: C("资料加载失败", "Couldn't load info"),
                            detail: C("网络开小差了，请稍后重试", "Connection hiccup. Try again in a moment."),
                            actionTitle: C("重试", "Retry")
                        ) {
                            if isLive { reloadTick += 1 } else { phase = "normal" }
                        }
                    } else if phase == "blocked" {
                        header(dimmed: true)
                        AccountStatus(
                            systemImage: "lock",
                            title: C("你已拉黑对方", "You've blocked them"),
                            detail: C("对方不能关注你或给你发消息", "They can't follow you or message you"),
                            actionTitle: C("解除拉黑", "Unblock")
                        ) { unblock() }
                    } else if phase == "normal" || phase == "self" || phase == "empty" {
                        VStack(spacing: AccountMetrics.thumbGap) {
                            header(dimmed: false)
                            stats
                            actions
                            // user-profile reference 12-20: the system segmented control, 16 pt margins.
                            CheinSegmentedChoice(
                                hub.text(C("主页内容", "Profile sections")),
                                selection: $tab,
                                options: [(0, hub.text(C("帖文", "Posts"))), (1, hub.text(C("成就", "Achievements"))), (2, hub.text(C("关于", "About")))]
                            )
                            .padding(.horizontal, CheinSpace.side)
                            pane
                        }
                    }
                }
                .padding(.top, CheinHit.minimum - AccountMetrics.hair)
                // proto nav: share + more are hidden only for the missing-param and self states (a ?self=1 preview keeps them).
                AccountNav(showsBack: true, trailing: phase == "missing-param" || phase == "self" || phase == "signed-out" ? nil : AnyView(navButtons))
                    .padding(.top, -(CheinSpace.rowHeight - CheinHit.minimum) / 2)
            }
        }
        .task(id: reloadTick) { await liveLoad() }
    }

    /// Live data applies only to the viewer's own profile; another member's page keeps the sample.
    private var isLive: Bool { isSelf && L15ALive.data != nil }

    @MainActor private func liveLoad() async {
        guard isSelf, let data = L15ALive.data else { return }
        guard data.isSignedIn else {
            phase = "signed-out"
            return
        }
        if liveSelf == nil { phase = "loading" }
        let result: CheinLoad<L15ASelfProfile> = await data.selfProfile()
        guard !Task.isCancelled else { return }
        switch result {
        case .loaded(let me):
            liveSelf = me
            phase = "self"
        case .loading:
            phase = "loading"
        case .empty, .failed:
            phase = "error"
            return
        }
        let posts: CheinLoad<[L15APost]> = await data.selfPosts()
        guard !Task.isCancelled else { return }
        switch posts {
        case .loaded(let rows):
            livePosts = rows
            livePostsFailed = false
        case .empty:
            livePosts = []
            livePostsFailed = false
        case .failed:
            livePosts = nil
            livePostsFailed = true
        case .loading:
            break
        }
    }

    private var navButtons: some View {
        HStack(spacing: AccountMetrics.hair) {
            AccountIconButton(systemImage: "square.and.arrow.up", label: C("分享", "Share")) { hub.share() }
            AccountIconButton(systemImage: "ellipsis", label: C("更多", "More")) { more() }
        }
    }

    private func header(dimmed: Bool) -> some View {
        VStack(spacing: AccountMetrics.stackGap) {
            // proto .member-ptop img: 96 pt round photo on #F5D9A8 with a 2 pt --purple ring; grayscale when blocked.
            AccountAvatar(path: isSelf ? (liveSelf?.avatarURL ?? hub.profile.avatar) : person.avatar, size: CheinProfile.avatarSize, gray: dimmed)
                .background(AccountTint.photoGround, in: Circle())
                .overlay(Circle().stroke(AccountTint.ring, lineWidth: AccountMetrics.ring).padding(-AccountMetrics.ring / 2))
            Text(hub.text(isSelf ? selfName : person.name))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .modifier(AccountHeroTitle(title: isSelf ? selfName : person.name))
            if !dimmed {
                Text(hub.text(isSelf ? selfLevel : person.sub))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textPrimary.opacity(0.8))
                    .fixedSize(horizontal: false, vertical: true)
                if let city = cityCopy {
                    Label(hub.text(city), systemImage: "mappin")
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textPrimary.opacity(0.67))
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, AccountMetrics.ring)
        .padding(.bottom, CheinSpace.side)
    }

    private var selfLevel: CheinCopy {
        guard let liveSelf else { return C("Lv.1 城市探索者", "Lv.1 City Explorer") }
        guard let level = liveSelf.level else { return C("城市探索者", "City Explorer") }
        return C("Lv.\(level) 城市探索者", "Lv.\(level) City Explorer")
    }

    private var cityCopy: CheinCopy? {
        guard isSelf, let liveSelf else { return C("上海", "Shanghai") }
        guard let city = liveSelf.city, !city.isEmpty else { return nil }
        return C(city, city)
    }

    private func count(_ value: Int?) -> String {
        guard let value else { return "—" }
        return value.formatted()
    }

    private var selfName: CheinCopy {
        let name = liveSelf?.name ?? hub.profile.name
        if name.isEmpty || name == "城瘾玩家" { return C("城瘾玩家", "Chein player") }
        return C(name, name)
    }

    private var followed: Bool { hub.following[person.id] == true }

    /// user-profile reference 12-20: 30 pt counts (digit height 22 pt), left-aligned over 13 pt labels.
    @ScaledMetric(relativeTo: .title2) private var statSize: CGFloat = 30

    private var statLayout: AnyLayout {
        typeSize.isAccessibilitySize
            ? AnyLayout(HStackLayout(spacing: AccountMetrics.tight))
            : AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
    }

    private var stats: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: AccountMetrics.tight))
            : AnyLayout(HStackLayout(spacing: 0))
        return layout {
            stat(isSelf ? (liveSelf != nil ? count(liveSelf?.following) : "12") : "86", C("关注", "Following")) { hub.go("follow-list", params: ["who": whoName]) }
            stat(fans, C("粉丝", "Followers")) { hub.go("follow-list", params: ["who": whoName, "tab": "1"]) }
            statLayout {
                Text(isSelf && liveSelf != nil ? count(liveSelf?.likes) : "1,024")
                    .font(CheinProfile.statFont(size: statSize))
                    .monospacedDigit()
                    .fixedSize(horizontal: true, vertical: false)
                    .foregroundStyle(CheinColor.textPrimary)
                Text(hub.text(C("获赞", "Likes received")))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var whoName: String {
        let name = isSelf ? (liveSelf?.name ?? hub.profile.name) : person.name.zh
        return name.isEmpty ? "城瘾玩家" : name
    }

    private var hairline: some View {
        Rectangle()
            .fill(CheinColor.textPrimary.opacity(AccountMetrics.ruleAlpha * 1.5))
            .frame(width: AccountMetrics.rule / 2)
    }

    private var fans: String {
        if isSelf { return liveSelf != nil ? count(liveSelf?.followers) : "34" }
        return followed ? "213" : "212"
    }

    private func stat(_ value: String, _ label: CheinCopy, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            statLayout {
                Text(value)
                    .font(CheinProfile.statFont(size: statSize))
                    .monospacedDigit()
                    .fixedSize(horizontal: true, vertical: false)
                    .foregroundStyle(CheinColor.textPrimary)
                    .contentTransition(.numericText())
                    .animation(CheinMotion.pop, value: value)
                Text(hub.text(label))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
        }
        .buttonStyle(AccountPressStyle())
        // MP cy-profile shows counts only; the server has no follow-list route (QA-173: also while the live profile loads).
        .disabled(liveSelf != nil || L15ALive.data != nil)
    }

    private var actions: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: AccountMetrics.tight))
            : AnyLayout(HStackLayout(spacing: AccountMetrics.tight))
        return layout {
            if isSelf {
                CheinButton(hub.text(C("编辑资料", "Edit profile"))) { hub.go("profile-edit") }
            } else {
                labeledButton(
                    followed ? C("已关注", "Following") : C("关注", "Follow"),
                    systemImage: followed ? "checkmark" : nil,
                    primary: !followed,
                    busy: following
                ) {
                    guard !following else { return }
                    following = true
                    hub.pulse(.light)
                    // proto M.busy(600) before the follow state flips.
                    Task { @MainActor in
                        try? await Task.sleep(for: .seconds(0.6))
                        following = false
                        withAnimation(CheinMotion.pop) { hub.following[person.id] = !followed }
                        hub.say(hub.following[person.id] == true ? C("已关注", "Following") : C("已取消关注", "Unfollowed"))
                    }
                }
                labeledButton(C("发消息", "Send message"), systemImage: "bubble.left.fill", primary: false, busy: false) {
                    hub.go("im-chat", params: ["name": hub.text(person.name)])
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side + AccountMetrics.stackGap)
        .padding(.bottom, CheinSpace.side - AccountMetrics.stackGap)
    }

    @ViewBuilder private var pane: some View {
        paneBody
            .id(tab)
            .transition(.opacity)
    }

    @ViewBuilder private var paneBody: some View {
        if tab == 0 {
            if isLive, livePostsFailed {
                AccountStatus(
                    systemImage: "exclamationmark.triangle",
                    title: C("帖文加载失败", "Couldn't load posts"),
                    detail: C("网络开小差了，请稍后重试", "Connection hiccup. Try again in a moment."),
                    actionTitle: C("重试", "Retry")
                ) { reloadTick += 1 }
            } else if isLive, let livePosts {
                if livePosts.isEmpty {
                    AccountStatus(systemImage: "bubble.left", title: C("还没有帖文", "No posts yet"))
                } else {
                    VStack(spacing: AccountMetrics.tight) {
                        ForEach(Array(livePosts.enumerated()), id: \.element.id) { index, post in
                            PostCard(post: (id: post.id, whereWhen: C(post.whereWhen, post.whereWhen), text: C(post.text, post.text), picture: post.pictureURL ?? ""))
                                .accountRise(index)
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinSpace.side)
                }
            } else if isLive {
                AccountSkeleton()
            } else if phase == "empty" {
                AccountStatus(systemImage: "bubble.left", title: C("还没有帖文", "No posts yet"))
            } else {
                VStack(spacing: AccountMetrics.tight) {
                    ForEach(Array(AccountSample.posts.enumerated()), id: \.element.id) { index, post in
                        PostCard(post: post)
                            .accountRise(index)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.side)
            }
        } else if tab == 1, isLive {
            AccountGroup(rise: 0) {
                AccountRow(title: C("徽章", "Badges"), systemImage: "medal", action: { hub.go("badges") })
                AccountRow(title: C("排行榜", "Leaderboard"), systemImage: "trophy", action: { hub.go("leaderboard") })
            }
            .padding(.top, CheinSpace.side)
        } else if tab == 1 {
            AccountGroup(rise: 0) {
                AccountRow(title: C("徽章 6 枚", "6 badges"), subtitle: C("夜行者 · 初探 · 开始在场", "Night walker · First look · Start on site"), systemImage: "medal", action: { hub.go("badges") })
                AccountRow(title: C("总积分榜 · 第 4 名", "#4 on the points leaderboard"), subtitle: C("本周 +320 EXP", "This week +320 XP"), systemImage: "trophy", action: { hub.go("leaderboard") })
            }
            .padding(.top, CheinSpace.side)
        } else {
            AccountGroup {
                AccountRow(
                    title: C("个人介绍", "Bio"),
                    subtitle: isSelf ? (selfIntro.isEmpty ? C("未填写", "Not set") : C(selfIntro, selfIntro)) : C("喜欢胶片和老街的人。", "For people who love film and old streets."),
                    action: aboutBio
                )
                AccountRow(title: C("路线偏好", "Route preferences"), value: prefValue, action: { hub.go("topic-list") })
                if !isLive {
                    AccountRow(title: C("加入俱乐部", "Join club"), value: C("苏州河摄影社", "Suzhou Creek Photo Club"), action: { hub.go("club-detail", params: ["id": "c2"]) })
                }
            }
            .padding(.top, CheinSpace.side)
        }
    }

    private var selfIntro: String { liveSelf?.intro ?? hub.profile.intro }

    private var prefValue: CheinCopy {
        if !isSelf { return C("摄影 · 夜游", "Photography · Night tours") }
        if let liveSelf {
            let joined = liveSelf.interests.joined(separator: " · ")
            return joined.isEmpty ? C("未填写", "Not set") : C(joined, joined)
        }
        let zh = hub.profile.prefs.joined(separator: " · ")
        let en = hub.profile.prefs.map { ProfilePrefs.english[$0] ?? $0 }.joined(separator: " · ")
        return C(zh.isEmpty ? "未填写" : zh, en.isEmpty ? "Not set" : en)
    }

    private func aboutBio() {
        if isSelf {
            hub.go("profile-edit")
        } else {
            hub.choose(nil, [
                AccountAction(title: C("复制简介", "Copy description")) { hub.say(C("已复制简介", "Bio copied")) }
            ])
        }
    }

    /// Server member id, when the page was opened from live content.
    private var memberID: Int? { params["memberID"].flatMap { Int($0) }.flatMap { $0 > 0 ? $0 : nil } }

    /// Live sessions report and block through the server; a sample profile (no member id) says it can't.
    private func liveSafety(_ work: @escaping @MainActor (any CheinSafetyData, Int) async -> CheinSafetyResult,
                            then done: @escaping @MainActor () -> Void) {
        guard let safety = CheinSafety.data else { return done() }
        guard let memberID else {
            return hub.say(C("这里暂时还不能操作", "This isn't available here yet"), haptic: .warning)
        }
        Task { @MainActor in
            let result = await work(safety, memberID)
            guard result == .done else {
                let text = CheinSafety.failureText(result)
                return hub.say(C(text.zh, text.en), haptic: .warning)
            }
            done()
        }
    }

    private func reportReasons() {
        let reasons = ["垃圾广告或引流", "辱骂或人身攻击", "色情或低俗", "诈骗或虚假信息", "冒充他人", "其他"]
        let english = ["Spam or lead generation", "Abuse or personal attacks", "Sexual or vulgar content", "Scam or misinformation", "Impersonation", "Other"]
        hub.choose(C("选择举报原因", "Choose a report reason"), reasons.indices.map { index in
            AccountAction(title: C(reasons[index], english[index])) {
                liveSafety({ safety, id in await safety.report(.member(id: id), reason: reasons[index], note: "") }) {
                    hub.say(C("举报已提交，我们会尽快处理", "Report submitted. We'll handle it soon"))
                }
            }
        })
    }

    private func more() {
        hub.choose(nil, [
            AccountAction(title: C("举报", "Report")) {
                if CheinSafety.data == nil { hub.go("report", params: ["target": "用户"]) } else { reportReasons() }
            },
            AccountAction(title: C("拉黑", "Block"), destructive: true) {
                hub.ask(
                    blockTitle,
                    message: C("拉黑后对方不能关注你、给你发消息，也看不到你的帖文", "Once blocked, they can't follow you, message you, or see your posts"),
                    confirm: C("拉黑", "Block"),
                    destructive: true
                ) {
                    let label = person.name.zh
                    liveSafety({ safety, id in await safety.block(memberID: id, name: label) }) {
                        withAnimation(CheinMotion.pop) { phase = "blocked" }
                        hub.say(C("已拉黑", "Blocked"), haptic: .warning)
                    }
                }
            }
        ])
    }

    private var blockTitle: CheinCopy {
        if person.name.zh == "阿柚" { return C("拉黑阿柚？", "Block A-You?") }
        return C("拉黑\(person.name.zh)？", "Block \(person.name.en)?")
    }

    private func unblock() {
        hub.ask(C("解除拉黑？", "Unblock?"), confirm: C("解除", "Unblock")) {
            liveSafety({ safety, id in await safety.unblock(memberID: id) }) {
                withAnimation(CheinMotion.pop) { phase = "normal" }
                hub.say(C("已解除拉黑", "Unblocked"))
            }
        }
    }

    private var profileSkeleton: some View {
        VStack(alignment: .leading, spacing: AccountMetrics.tight) {
            HStack(spacing: AccountMetrics.tight) {
                Circle()
                    .fill(CheinColor.surface)
                    .frame(width: CheinSpace.rowHeight + CheinRadius.s, height: CheinSpace.rowHeight + CheinRadius.s)
                VStack(alignment: .leading, spacing: AccountMetrics.tight) {
                    RoundedRectangle(cornerRadius: CheinRadius.s, style: .continuous)
                        .fill(CheinColor.surface)
                        .frame(width: AccountMetrics.hero / 2, height: CheinSpace.titleToContent)
                    RoundedRectangle(cornerRadius: CheinRadius.s, style: .continuous)
                        .fill(CheinColor.surface)
                        .frame(width: AccountMetrics.hero / 3, height: CheinSpace.side)
                }
            }
            RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
                .fill(CheinColor.surface)
                .frame(height: CheinSpace.cta)
            RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous)
                .fill(CheinColor.surface)
                .frame(height: CheinSpace.sectionTop * 4 + CheinSpace.side)
        }
        .padding(CheinSpace.side)
        .padding(.top, CheinSpace.sectionTop)
    }

    private func labeledButton(_ title: CheinCopy, systemImage: String?, primary: Bool, busy: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: AccountMetrics.tight) {
                if busy {
                    AccountSpinner(color: primary ? CheinColor.primaryText : CheinColor.textPrimary, size: CheinRadius.m)
                } else if let systemImage {
                    Image(systemName: systemImage)
                        .font(.chein(.body, weight: .semibold))
                        .transition(.scale.combined(with: .opacity))
                }
                Text(hub.text(title))
                    .font(.chein(.body, weight: .semibold))
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.center)
                    .contentTransition(.opacity)
            }
            .foregroundStyle(primary ? CheinColor.primaryText : CheinColor.textPrimary)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
            .padding(.horizontal, AccountMetrics.tight)
            .background(primary ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
        }
        .buttonStyle(AccountPressStyle())
    }
}

/// Long-press lifts the card over a blurred backdrop with the glass menu (proto zz-ix `.pcard`): 分享 收藏 复制链接 预览 不感兴趣.
private struct PostCard: View {
    @EnvironmentObject private var hub: AccountHub
    @Environment(\.accountZoom) private var zoom
    let post: (id: String, whereWhen: CheinCopy, text: CheinCopy, picture: String)

    var body: some View {
        Button {
            hub.cardZoom = post.id
            hub.go("post-detail", params: ["id": post.id])
        } label: {
            card
        }
        .buttonStyle(AccountPressStyle())
        .modifier(AccountCardZoom(id: zoom == nil ? nil : "post-\(post.id)", namespace: zoom))
        .contextMenu {
            Button { hub.share() } label: { Label(hub.text(C("分享", "Share")), systemImage: "square.and.arrow.up") }
            Button {
                hub.say(C("已收藏，可在 我的 → 收藏 查看", "Saved. Find it under Me → Saved"))
            } label: { Label(hub.text(C("收藏", "Save")), systemImage: "star") }
            Button {
                hub.say(C("已复制链接", "Link copied"), haptic: .selection)
            } label: { Label(hub.text(C("复制链接", "Copy link")), systemImage: "link") }
            Button {
                hub.cardZoom = post.id
                hub.go("post-detail", params: ["id": post.id])
            } label: { Label(hub.text(C("预览", "Preview")), systemImage: "eye") }
            Button {
                hub.say(C("将减少类似内容", "We'll show less like this"), haptic: .selection)
            } label: { Label(hub.text(C("不感兴趣", "Not interested")), systemImage: "xmark") }
        } preview: {
            card
                .environmentObject(hub)
        }
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: AccountMetrics.stackGap) {
            Text(hub.text(post.whereWhen))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textPrimary.opacity(0.67))
                .fixedSize(horizontal: false, vertical: true)
            Text(hub.text(post.text))
                .font(.chein(.subhead))
                .lineSpacing(AccountMetrics.thumbGap)
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .multilineTextAlignment(.leading)
                .padding(.bottom, AccountMetrics.thumbGap)
            // shortcut: one masked blur approximates v36’s four layers. Compare the bottom 58% before tuning.
            L15ARemotePicture(path: post.picture)
                .frame(maxWidth: .infinity)
                .frame(height: CheinProfile.mediaHeight)
                .overlay {
                    L15ARemotePicture(path: post.picture)
                        .blur(radius: CheinRadius.s, opaque: true)
                        .mask(LinearGradient(stops: [
                            .init(color: .clear, location: 0.42),
                            .init(color: CheinColor.ground, location: 0.8)
                        ], startPoint: .top, endPoint: .bottom))
                    LinearGradient(stops: [
                        .init(color: .clear, location: 0.45),
                        .init(color: CheinColor.primaryText.opacity(0.42), location: 1)
                    ], startPoint: .top, endPoint: .bottom)
                }
                .clipShape(CheinRadius.continuous(CheinRadius.m))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
    }
}
