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
    @State private var tab: Int
    @State private var following = false
    /// Live own profile and posts (nil = sample data: previews, CheinHost, tests).
    @State private var liveSelf: L15ASelfProfile?
    /// The exploration level, the one 我的 and the passport show; nil until it was read.
    @State private var explorationLevel: Int?
    @State private var livePosts: [L15APost]?
    @State private var livePostsFailed = false
    @State private var reloadTick = 0
    /// Live: another player (`params["id"]`, a server member id). Nil until the server answered.
    @State private var liveMember: L15AMemberProfile?
    /// 已关注 as the server last confirmed it.
    @State private var memberFollowed = false
    @State private var memberPosts: [L15APost]?
    @State private var memberPostsHasMore = false
    @State private var memberPostsFailed = false
    @State private var memberPostsSignedOut = false
    @State private var memberPostsLoadingMore = false
    /// The next page of 帖文 failed: the list keeps its rows and ends in a 重试 row.
    @State private var memberPostsMoreFailed = false
    /// Live, own profile: what the viewer posted in clubs, after the community posts; nil until it was read.
    @State private var clubPosts: [L15APost]?
    @State private var chatBusy = false
    @State private var showsWorks = false

    /// The source for another player: the registered one, or (CheinHost `user-profile@live-member`, DEBUG) scripted.
    private let memberSource: (any L15AccountMemberData)?

    init(state: String, params: [String: String], memberSource: (any L15AccountMemberData)? = nil) {
        self.state = state
        self.params = params
        self.memberSource = memberSource
        _phase = State(initialValue: state)
        _tab = State(initialValue: L15AMember.tab(params: params))
    }

    @MainActor private var memberData: (any L15AccountMemberData)? { L15AMember.data ?? memberSource }

    /// The signed-in account's own lists (QA-173 closed this while the server had no route).
    private var canSelectMember: Bool {
        sessionPage != nil && CheinSessionPage.path(for: "follow-list") != nil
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
                            detail: C("主页链接无效", "Invalid profile link"),
                            actionTitle: canSelectMember ? C("查看关注与粉丝", "View following and followers") : C("返回", "Back")
                        ) {
                            if canSelectMember { hub.go("follow-list") }
                            else { hub.back() }
                        }
                    } else if phase == "not-found" {
                        // Live: the server knows no player with this id.
                        AccountLargeTitle(title: C("个人主页", "Profile"))
                        AccountStatus(
                            systemImage: "person",
                            title: C("找不到这个玩家", "Player not found"),
                            actionTitle: C("返回", "Back")
                        ) { hub.back() }
                    } else if phase == "signed-out" {
                        AccountLargeTitle(title: C("个人主页", "Profile"))
                        AccountStatus(
                            systemImage: "person",
                            title: C("登录后查看", "Sign in to view"),
                            detail: isLiveMember ? nil : C("登录后查看你的个人主页", "Sign in to view your profile"),
                            actionTitle: C("登录", "Sign in")
                        ) { hub.go("login") }
                    } else if phase == "loading" {
                        profileSkeleton
                    } else if phase == "error" {
                        AccountStatus(
                            systemImage: "exclamationmark.triangle",
                            title: C("资料加载失败", "Couldn't load profile"),
                            detail: C("网络异常，请稍后重试", "Network error. Please try again later."),
                            actionTitle: C("重试", "Retry")
                        ) {
                            if isLive || isLiveMember { reloadTick += 1 } else { phase = "normal" }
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
                            if isLiveMember { memberStats } else { stats }
                            actions
                            AccountTabs(titles: [C("帖文", "Posts"), C("成就", "Achievements"), C("关于", "About")], selection: $tab)
                            pane
                        }
                    }
                }
                // proto nav: share + more are hidden only for the missing-param and self states (a ?self=1 preview keeps them).
                // Live, another player: only once the server sent the profile (normal, blocked).
                AccountNav(showsBack: true, trailing: showsNavButtons ? AnyView(navButtons) : nil)
            }
        }
        .task(id: reloadTick) { await liveLoad() }
        .task(id: reloadTick) { await loadLevel() }
        .refreshable {
            await liveLoad()
            await loadLevel()
        }
        .cheinCover(isPresented: $showsWorks) {
            MemberWorksPager(urls: liveMember?.workPictureURLs ?? [])
        }
    }

    /// 14 pt between the tabs and what they show; 4 of them are the page stack's.
    private static let paneTop: CGFloat = 10
    /// `.r5-post`: 14 pt between two cards.
    private static let postGap: CGFloat = 14

    private var showsNavButtons: Bool {
        if isLiveMember { return liveMember != nil && (phase == "normal" || phase == "blocked") }
        return !(phase == "missing-param" || phase == "self" || phase == "signed-out" || phase == "not-found")
    }

    /// Live: the server member id of the other player this page shows (digits only); nil for the own profile and samples.
    private var liveMemberID: Int? {
        guard !isSelf, memberData != nil, let raw = params["id"] else { return nil }
        return L15AMember.canonicalID(raw)
    }

    private var isLiveMember: Bool { liveMemberID != nil }

    /// Whose 帖文 are read page by page: the other player's, or live the viewer's own.
    private var pagedPostsID: Int? { liveMemberID ?? (isLive ? memberData?.viewerID : nil) }

    /// Live data applies only to the viewer's own profile; another member's page keeps the sample.
    private var isLive: Bool { isSelf && L15ALive.data != nil }

    /// A failed read keeps the level already shown.
    @MainActor private func loadLevel() async {
        guard isSelf, let data = L15ALive.data, data.isSignedIn else { return }
        guard let level = await data.explorationLevel(), !Task.isCancelled else { return }
        explorationLevel = level
    }

    @MainActor private func liveLoad() async {
        if let id = liveMemberID, let member = memberData {
            await memberLoad(id: id, data: member)
            return
        }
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
            // Pull to refresh: a failed read keeps the profile on screen and says so once (no answer is a failure
            // of the first read only).
            if case .failed = result, liveSelf != nil, phase == "self" {
                hub.say(C("刷新失败，请重试", "Couldn't refresh. Try again"), haptic: .warning)
                return
            }
            phase = "error"
            return
        }
        // The own posts come page by page like another player's: `selfPosts` holds the first page only.
        if let id = pagedPostsID, let paged = memberData {
            await loadMemberPosts(id: id, data: paged, more: false)
            let clubs: [L15APost]? = await data.selfClubPosts()
            guard !Task.isCancelled else { return }
            // A failed read keeps the ones already shown and says nothing: the community posts own the messages.
            clubPosts = clubs ?? clubPosts ?? []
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
            // Posts already shown stay; only a page without them shows the failure row.
            if livePosts == nil { livePostsFailed = true } else { hub.say(C("刷新失败，请重试", "Couldn't refresh. Try again"), haptic: .warning) }
        case .loading:
            break
        }
    }

    /// Another player: the profile, then (not blocked) the first page of 帖文. A fact the server did not send stays out.
    @MainActor private func memberLoad(id: Int, data: any L15AccountMemberData) async {
        if liveMember == nil { phase = "loading" }
        let result = await data.memberProfile(id: id)
        guard !Task.isCancelled else { return }
        // A failed refresh keeps the profile on screen; no such player or a sign-in still change the page.
        if result == .failed, liveMember != nil, phase == "normal" || phase == "blocked" {
            hub.say(C("刷新失败，请重试", "Couldn't refresh. Try again"), haptic: .warning)
            return
        }
        if case .loaded(let profile) = result {
            liveMember = profile
            memberFollowed = profile.isFollowed == true
        }
        let blocked = CheinBlocked.shared.contains(id)
        phase = L15AMember.phase(result, blocked: blocked)
        guard case .loaded = result, !blocked else { return }
        await loadMemberPosts(id: id, data: data, more: false)
    }

    @MainActor private func loadMemberPosts(id: Int, data: any L15AccountMemberData, more: Bool) async {
        let result: CheinLoad<L15AMemberPosts> = await data.memberPosts(id: id, more: more)
        guard !Task.isCancelled else { return }
        switch result {
        case .loaded(let page):
            memberPosts = page.rows
            memberPostsHasMore = page.hasMore
            memberPostsMoreFailed = false
            memberPostsFailed = false
            memberPostsSignedOut = false
        case .empty:
            if more {
                memberPostsHasMore = false
                memberPostsMoreFailed = false
            } else {
                memberPosts = []
                memberPostsHasMore = false
                memberPostsMoreFailed = false
                memberPostsFailed = false
                memberPostsSignedOut = false
            }
        case .failed(let message):
            if more {
                // The rows already read stay, and so does the next page: a 重试 row reads it again.
                memberPostsMoreFailed = true
            } else if memberPosts != nil, message != "signed-out" {
                // Pull to refresh: the posts already shown stay, and the failure is said once.
                hub.say(C("刷新失败，请重试", "Couldn't refresh. Try again"), haptic: .warning)
            } else {
                memberPostsMoreFailed = false
                memberPosts = nil
                memberPostsSignedOut = message == "signed-out"
                memberPostsFailed = !memberPostsSignedOut
            }
        case .loading:
            break
        }
    }

    /// The next page when the last card appears; after a failure only the 重试 row (`retry`) reads it again.
    private func loadMoreMemberPosts(retry: Bool = false) {
        guard let id = pagedPostsID, let data = memberData, memberPostsHasMore, !memberPostsLoadingMore else { return }
        guard retry || !memberPostsMoreFailed else { return }
        memberPostsMoreFailed = false
        memberPostsLoadingMore = true
        Task { @MainActor in
            await loadMemberPosts(id: id, data: data, more: true)
            memberPostsLoadingMore = false
        }
    }

    @ViewBuilder private var navButtons: some View {
        HStack(spacing: AccountMetrics.hair) {
            if isLiveMember {
                // The player's public link through the system share sheet (old 分享主页: 「<昵称> 的城市主页」).
                if let id = liveMemberID, let url = memberData?.shareURL(id: id) {
                    MemberShareButton(url: url, title: shareTitle, label: hub.text(C("分享", "Share")))
                }
            } else if CheinData.samplesAllowed {
                // Sample pages only: a live page without the player's own public link draws no 分享 (batch 28).
                AccountIconButton(systemImage: "square.and.arrow.up", label: C("分享", "Share")) { hub.share() }
            }
            AccountIconButton(systemImage: "ellipsis", label: C("更多", "More")) { more() }
                .cheinMenuSource()
        }
    }

    private var shareTitle: String {
        let name = hub.text(memberName)
        return hub.lang == .zh ? "\(name) 的城市主页" : "\(name)'s city page"
    }

    private func header(dimmed: Bool) -> some View {
        VStack(spacing: AccountMetrics.stackGap) {
            // proto .member-ptop img: 96 pt round photo on #F5D9A8 with a 2 pt --purple ring; grayscale when blocked.
            AccountAvatar(path: avatarPath, size: CheinProfile.avatarSize, gray: dimmed)
                .background(AccountTint.photoGround, in: Circle())
                .overlay(Circle().stroke(AccountTint.ring, lineWidth: AccountMetrics.ring).padding(-AccountMetrics.ring / 2))
            Text(hub.text(headName))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .multilineTextAlignment(.center)
                .modifier(AccountHeroTitle(title: headName))
            if !dimmed {
                if let sub = subCopy {
                    Text(hub.text(sub))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinPaper.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.center)
                }
                if let city = cityCopy {
                    // The HTML's drop pin (`ic('pin')`), not SF `mappin`.
                    Label { Text(hub.text(city)) } icon: { CheinPin(style: .caption) }
                        .font(.chein(.caption))
                        .foregroundStyle(CheinPaper.ink3)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, CheinPaper.side)
        .padding(.top, AccountMetrics.ring)
        // `.member-ptop` to the counts: 36 pt (4 of them are the page stack's); a blocked player's state box brings its own.
        .padding(.bottom, dimmed ? CheinSpace.side : CheinSpace.side * 2)
    }

    private var avatarPath: String {
        if isSelf { return liveSelf?.avatarURL ?? hub.profile.avatar }
        if isLiveMember { return liveMember?.avatarURL ?? "" }
        return person.avatar
    }

    private var headName: CheinCopy {
        if isSelf { return selfName }
        if isLiveMember { return memberName }
        return person.name
    }

    /// A player without a nickname is 探索者, as on the old page.
    private var memberName: CheinCopy {
        guard let name = liveMember?.name else { return C("探索者", "Explorer") }
        return C(name, name)
    }

    /// Under the name: the own level, another player's role mark (CLUB / 官方; a player has none), or the sample line.
    private var subCopy: CheinCopy? {
        if isSelf { return selfLevel }
        if isLiveMember {
            switch liveMember?.badge {
            case .club?: return C("CLUB", "CLUB")
            case .official?: return C("官方", "Official")
            case nil: return nil
            }
        }
        return person.sub
    }

    private var selfLevel: CheinCopy {
        guard liveSelf != nil else { return C("Lv.1 城市探索者", "Lv.1 City Explorer") }
        // Never the profile's own `level`: that is the account level, another number.
        guard let level = explorationLevel else { return C("城市探索者", "City Explorer") }
        return C("Lv.\(level) 城市探索者", "Lv.\(level) City Explorer")
    }

    private var cityCopy: CheinCopy? {
        if isLiveMember {
            guard let city = liveMember?.city else { return nil }
            return ProfileCityName.copy(city)
        }
        guard isSelf, let liveSelf else { return C("上海", "Shanghai") }
        guard let city = liveSelf.city, !city.isEmpty else { return nil }
        return ProfileCityName.copy(city)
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

    /// `.member-stat b`: 30 pt counts, left-aligned in three equal columns (no rules between them).
    @ScaledMetric(relativeTo: .title2) private var statSize: CGFloat = CheinProfile.statSize + 6

    private var statLayout: AnyLayout {
        typeSize.isAccessibilitySize
            ? AnyLayout(HStackLayout(spacing: AccountMetrics.tight))
            : AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
    }

    /// `.r5-stats`: a 30 pt figure, 2 pt over a 13 pt --ink2 label. A figure wider than its column gets smaller instead of
    /// reaching the next one.
    private func statCell(_ value: String, _ label: CheinCopy) -> some View {
        statLayout {
            Text(value)
                .font(CheinProfile.statFont(size: statSize))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .foregroundStyle(CheinColor.textPrimary)
                .contentTransition(.numericText())
            Text(hub.text(label))
                .font(.chein(.footnote))
                .foregroundStyle(CheinPaper.ink2)
                .fixedSize(horizontal: false, vertical: true)
                .multilineTextAlignment(.leading)
        }
        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
    }

    private var stats: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: AccountMetrics.tight))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
        return layout {
            stat(isSelf ? (liveSelf != nil ? count(liveSelf?.following) : "12") : "86", C("关注", "Following")) { hub.go("follow-list", params: ["who": whoName]) }
            stat(fans, C("粉丝", "Followers")) { hub.go("follow-list", params: ["who": whoName, "tab": "1"]) }
            statCell(isSelf && liveSelf != nil ? count(liveSelf?.likes) : "1,024", C("获赞", "Likes received"))
                .accessibilityElement(children: .combine)
        }
        .padding(.horizontal, CheinPaper.side)
    }

    /// Another player: 关注 / 粉丝 / 获赞 as the server sent them (a missing count is left out, never 0). Not buttons:
    /// the server lists follows for the signed-in account only.
    private var memberStats: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: AccountMetrics.tight))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
        let items: [MemberStatItem] = memberStatItems
        return layout {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                statCell(item.value, item.label)
                    .accessibilityElement(children: .combine)
            }
            // Three equal columns as drawn, also when a count is missing.
            if !typeSize.isAccessibilitySize, !items.isEmpty, items.count < 3 {
                ForEach(0..<(3 - items.count), id: \.self) { _ in
                    Color.clear.frame(maxWidth: .infinity, minHeight: 1).accessibilityHidden(true)
                }
            }
        }
        .padding(.horizontal, CheinPaper.side)
    }

    private var memberStatItems: [MemberStatItem] {
        guard let liveMember else { return [] }
        return L15AMember.stats(liveMember).map { (row: L15AMember.Stat) -> MemberStatItem in
            switch row.kind {
            case .following: return MemberStatItem(value: count(row.value), label: C("关注", "Following"))
            case .followers: return MemberStatItem(value: count(row.value), label: C("粉丝", "Followers"))
            case .likes: return MemberStatItem(value: count(row.value), label: C("获赞", "Likes received"))
            }
        }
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
            statCell(value, label)
                .animation(CheinMotion.pop, value: value)
                .contentShape(Rectangle())
        }
        .buttonStyle(AccountPressStyle())
        // The server lists follows for the signed-in account only, so another person's counts stay counts.
        .disabled(!isSelf && L15ALive.data != nil)
    }

    private var actions: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: AccountMetrics.tight))
            : AnyLayout(HStackLayout(spacing: 10))
        return layout {
            if isSelf {
                CheinButton(hub.text(C("编辑资料", "Edit profile"))) { hub.go("profile-edit") }
            } else if isLiveMember {
                labeledButton(
                    memberFollowed ? C("已关注", "Following") : C("关注", "Follow"),
                    systemImage: memberFollowed ? "checkmark" : nil,
                    primary: !memberFollowed,
                    busy: following
                ) { memberFollow() }
                if showsMemberMessage {
                    labeledButton(C("发消息", "Message"), systemImage: "bubble.left.fill", primary: false, busy: chatBusy) {
                        memberMessage()
                    }
                }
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
                labeledButton(C("发消息", "Message"), systemImage: "bubble.left.fill", primary: false, busy: false) {
                    hub.go("im-chat", params: ["name": hub.text(person.name)])
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        // 22 pt under the counts, 24 pt over the tabs; 4 of each are the page stack's.
        .padding(.top, 18)
        .padding(.bottom, 20)
    }

    /// A guest sees 发消息 and is asked to sign in; a signed-in viewer sees it where the server can open a chat.
    private var showsMemberMessage: Bool {
        guard let id = liveMemberID, let data = memberData else { return false }
        return !data.isSignedIn || data.messageOffered(id: id)
    }

    /// 关注 / 已关注: the label changes only after the server confirmed it; the counts are read again after it.
    private func memberFollow() {
        guard !following, let id = liveMemberID else { return }
        guard let data = L15ALive.data, data.isSignedIn else { return hub.go("login") }
        following = true
        hub.pulse(.light)
        let next = !memberFollowed
        Task { @MainActor in
            let result = await data.setFollow(memberID: String(id), follow: next)
            following = false
            switch result {
            case .done:
                withAnimation(CheinMotion.pop) { memberFollowed = next }
                hub.say(next ? C("已关注", "Following") : C("已取消关注", "Unfollowed"))
                await rereadMember(id: id, followed: next)
            case .signedOut:
                hub.go("login")
            default:
                hub.say(L15ALive.copy(result), haptic: .warning)
            }
        }
    }

    /// The counts after a confirmed follow change, read from the server as the old page did.
    @MainActor private func rereadMember(id: Int, followed: Bool) async {
        guard let member = memberData, case .loaded(let profile) = await member.memberProfile(id: id) else { return }
        liveMember = profile
        memberFollowed = profile.isFollowed ?? followed
    }

    /// 发消息: the server opens (or finds) the conversation, then the chat opens on it.
    private func memberMessage() {
        guard !chatBusy, let id = liveMemberID, let data = memberData else { return }
        guard data.isSignedIn else { return hub.go("login") }
        chatBusy = true
        Task { @MainActor in
            let result = await data.startChat(id: id)
            chatBusy = false
            switch result {
            case .opened(let conversation):
                hub.go("im-chat", params: ["conversation": String(conversation)])
            case .signedOut:
                hub.go("login")
            case .failed:
                hub.say(C("没能打开会话，请重试", "Couldn't open the chat. Try again."), haptic: .warning)
            }
        }
    }

    @ViewBuilder private var pane: some View {
        paneBody
            .id(tab)
            .transition(.opacity)
    }

    @ViewBuilder private var paneBody: some View {
        if isLiveMember {
            memberPane
        } else if tab == 0, pagedPostsID != nil {
            pagedPosts
        } else if tab == 0 {
            if isLive, livePostsFailed {
                AccountStatus(
                    systemImage: "exclamationmark.triangle",
                    title: C("帖文加载失败", "Couldn't load posts"),
                    detail: C("网络异常，请稍后重试", "Network error. Please try again later."),
                    actionTitle: C("重试", "Retry")
                ) { reloadTick += 1 }
            } else if isLive, let livePosts {
                if livePosts.isEmpty {
                    AccountStatus(systemImage: "bubble.left", title: C("还没有帖文", "No posts yet"))
                } else {
                    VStack(spacing: Self.postGap) {
                        ForEach(Array(livePosts.enumerated()), id: \.element.id) { index, post in
                            PostCard(post: (id: post.id, whereWhen: post.whereWhen, text: C(post.text, post.text), picture: post.pictureURL ?? ""))
                                .accountRise(index)
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, Self.paneTop)
                }
            } else if isLive {
                AccountSkeleton()
            } else if phase == "empty" {
                AccountStatus(systemImage: "bubble.left", title: C("还没有帖文", "No posts yet"))
            } else {
                VStack(spacing: Self.postGap) {
                    ForEach(Array(AccountSample.posts.enumerated()), id: \.element.id) { index, post in
                        PostCard(post: post)
                            .accountRise(index)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, Self.paneTop)
            }
        } else if tab == 1, isLive {
            AccountGroup(rise: 0) {
                AccountRow(title: C("徽章", "Badges"), systemImage: "medal", tint: CheinPaper.seal, action: { hub.go("badges") })
                AccountRow(title: C("排行榜", "Leaderboard"), systemImage: "trophy", tint: CheinPaper.tintGold, action: { hub.go("leaderboard") })
            }
            .padding(.top, Self.paneTop)
        } else if tab == 1 {
            AccountGroup(rise: 0) {
                AccountRow(title: C("徽章 6 枚", "6 badges"), subtitle: C("夜行者 · 初探 · 开始在场", "Night walker · First look · Start on site"), systemImage: "medal", tint: CheinPaper.seal, action: { hub.go("badges") })
                AccountRow(title: C("总积分榜 · 第 4 名", "#4 on the points leaderboard"), subtitle: C("本周 +320 EXP", "+320 XP this week"), systemImage: "trophy", tint: CheinPaper.tintGold, action: { hub.go("leaderboard") })
            }
            .padding(.top, Self.paneTop)
        } else {
            VStack(spacing: AboutMetrics.quoteGap) {
                AboutQuote(text: aboutIntro)
                AboutFacts {
                    AboutFact(title: C("路线偏好", "Route preferences"), value: prefValue) { hub.go("topic-list") }
                    if !isLive {
                        AboutFact(title: C("俱乐部", "Club"), value: C("苏州河摄影社", "Suzhou Creek Photo Club")) {
                            hub.go("club-detail", params: ["id": "c2"])
                        }
                    }
                    if let city = cityCopy { AboutFact(title: C("城市", "City"), value: city) }
                }
            }
            .padding(.top, Self.paneTop)
        }
    }

    /// The own club posts stand under the last community post, as in the mini-program.
    private var shownClubPosts: [L15APost] {
        guard isSelf, !memberPostsHasMore else { return [] }
        return clubPosts ?? []
    }

    /// 帖文 read page by page: another player's, and live the own ones.
    @ViewBuilder private var pagedPosts: some View {
        if memberPostsSignedOut {
            AccountStatus(systemImage: "bubble.left", title: C("登录后查看", "Sign in to view"), actionTitle: C("登录", "Sign in")) {
                hub.go("login")
            }
        } else if memberPostsFailed {
            AccountStatus(
                systemImage: "exclamationmark.triangle",
                title: C("帖文加载失败", "Couldn't load posts"),
                detail: C("网络异常，请稍后重试", "Network error. Please try again later."),
                actionTitle: C("重试", "Retry")
            ) { reloadTick += 1 }
        } else if let memberPosts {
            if memberPosts.isEmpty, isSelf, clubPosts == nil {
                // Nothing in the community, the clubs are still being read: not "no posts" yet.
                AccountSkeleton()
            } else if memberPosts.isEmpty, shownClubPosts.isEmpty {
                AccountStatus(systemImage: "bubble.left", title: C("还没有帖文", "No posts yet"))
            } else {
                LazyVStack(spacing: Self.postGap) {
                    ForEach(Array(memberPosts.enumerated()), id: \.element.id) { index, post in
                        PostCard(post: (id: post.id, whereWhen: post.whereWhen, text: C(post.text, post.text), picture: post.pictureURL ?? ""))
                            .accountRise(index)
                            .onAppear { if index == memberPosts.count - 1 { loadMoreMemberPosts() } }
                    }
                    if memberPostsLoadingMore {
                        AccountSpinner(color: CheinColor.textSecondary, size: CheinRadius.m)
                            .frame(minHeight: CheinHit.minimum)
                    } else if memberPostsMoreFailed {
                        Button { loadMoreMemberPosts(retry: true) } label: {
                            Text(hub.text(C("重试", "Retry")))
                                .font(.chein(.subhead, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.horizontal, CheinSpace.side)
                                .frame(minHeight: CheinHit.minimum)
                                .background(CheinColor.secondaryFill, in: Capsule())
                        }
                        .buttonStyle(AccountPressStyle())
                        .accessibilityHint(Text(hub.text(C("再次读取更多帖文", "Tries again to load more posts"))))
                    }
                    ForEach(shownClubPosts) { post in
                        PostCard(post: (id: post.id, whereWhen: post.whereWhen, text: C(post.text, post.text), picture: post.pictureURL ?? ""),
                                 clubID: post.clubID)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, Self.paneTop)
            }
        } else {
            AccountSkeleton()
        }
    }

    /// Another player, live: 帖文 from the server, 成就 and 关于 with what the server sent.
    @ViewBuilder private var memberPane: some View {
        if tab == 0 {
            pagedPosts
        } else if tab == 1 {
            // The server sends another player's 发布内容 count, no badges or ranks: one row that opens 帖文.
            if let published = liveMember?.published {
                AccountGroup(rise: 0) {
                    AccountRow(title: C("发布内容", "Published"), value: C(count(published), count(published)), systemImage: "square.and.pencil") {
                        withAnimation(CheinMotion.pop) { tab = 0 }
                    }
                }
                .padding(.top, Self.paneTop)
            } else {
                AccountStatus(systemImage: "medal", title: C("暂无公开成就", "No public achievements"))
            }
        } else {
            memberAbout
        }
    }

    /// 关于: 个人介绍, 路线偏好, 城市 and 探索作品, each only when the server sent it.
    @ViewBuilder private var memberAbout: some View {
        let profile = liveMember
        let intro = profile?.intro
        let interests = profile?.interests ?? []
        let works = profile?.workPictureURLs ?? []
        if intro == nil, interests.isEmpty, profile?.city == nil, works.isEmpty {
            AccountStatus(systemImage: "person.text.rectangle", title: C("还没有个人介绍", "No bio yet"))
        } else {
            VStack(spacing: AboutMetrics.quoteGap) {
                if let intro {
                    Button { bioMenu(intro) } label: { AboutQuote(text: C(intro, intro)) }
                        .buttonStyle(AccountPressStyle())
                        .cheinMenuSource()
                }
                if !interests.isEmpty || profile?.city != nil || !works.isEmpty {
                    AboutFacts {
                        if !interests.isEmpty {
                            AboutFact(title: C("路线偏好", "Route preferences"), value: ProfilePrefs.line(interests)) { hub.go("topic-list") }
                        }
                        if let city = profile?.city {
                            AboutFact(title: C("城市", "City"), value: ProfileCityName.copy(city))
                        }
                        if !works.isEmpty {
                            AboutFact(title: C("探索作品", "Showcase"), value: Self.photoCount(works.count)) { showsWorks = true }
                        }
                    }
                }
            }
            .padding(.top, Self.paneTop)
        }
    }

    nonisolated static func photoCount(_ count: Int) -> CheinCopy {
        C("\(count) 张", count == 1 ? "1 photo" : "\(count) photos")
    }

    private var selfIntro: String { liveSelf?.intro ?? hub.profile.intro }

    private var prefValue: CheinCopy {
        if !isSelf { return C("摄影 · 夜游", "Photography · Night tours") }
        let names: [String] = liveSelf?.interests ?? hub.profile.prefs
        return names.isEmpty ? C("未填写", "Not set") : ProfilePrefs.line(names)
    }

    /// A tap on another player's bio offers to copy it.
    private func bioMenu(_ intro: String) {
        hub.choose(nil, [
            AccountAction(title: C("复制简介", "Copy bio")) {
                CheinShareTargets.copy(intro)
                hub.say(C("已复制简介", "Bio copied"), haptic: .selection)
            }
        ])
    }

    /// The bio in the 关于 bubble.
    private var aboutIntro: CheinCopy {
        guard isSelf else { return C("喜欢胶片和老街的人。", "Someone who loves film and old streets.") }
        return selfIntro.isEmpty ? C("未填写", "Not set") : C(selfIntro, selfIntro)
    }

    /// Server member id, when the page was opened from live content.
    private var memberID: Int? { params["memberID"].flatMap { Int($0) }.flatMap { $0 > 0 ? $0 : nil } ?? liveMemberID }

    /// Live sessions report and block through the server; a sample profile (no member id) says it can't.
    private func liveSafety(_ work: @escaping @MainActor (any CheinSafetyData, Int) async -> CheinSafetyResult,
                            then done: @escaping @MainActor () -> Void) {
        guard let safety = CheinSafety.data else { return done() }
        guard let memberID else {
            return hub.say(C("暂不可用", "Not available yet"), haptic: .warning)
        }
        Task { @MainActor in
            let result = await work(safety, memberID)
            // Signed out (also when the sign-in ended while the request ran): the sign-in page, as 举报 does.
            if result == .signedOut { return hub.go("login") }
            guard result == .done else {
                let text = CheinSafety.failureText(result)
                return hub.say(C(text.zh, text.en), haptic: .warning)
            }
            done()
        }
    }

    /// QA-256: 举报 opens the 举报用户 page (reasons, optional note, 提交举报, confirmation, 知道了 back here), as the
    /// approved prototype does. A live profile passes its server member id, which the page submits against; a live
    /// profile without one cannot be reported and says so instead of opening a page that can't submit.
    private func report() {
        guard let safety = CheinSafety.data else { return hub.go("report", params: ["target": "用户"]) }
        guard safety.isSignedIn else { return hub.go("login") }
        guard let memberID else {
            return hub.say(C("暂不可用", "Not available yet"), haptic: .warning)
        }
        hub.go("report", params: ["target": "用户", "memberID": String(memberID)])
    }

    private func more() {
        if isLiveMember {
            return memberMore()
        }
        hub.choose(nil, [
            AccountAction(title: C("举报", "Report")) { report() },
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

    /// Live, another player: 举报 and 拉黑 (Apple 1.2), or 举报 alone once blocked (解除拉黑 is on the page).
    private func memberMore() {
        var items = [AccountAction(title: C("举报", "Report")) { report() }]
        if phase != "blocked" {
            items.append(AccountAction(title: C("拉黑", "Block"), destructive: true) {
                guard CheinSafety.data?.isSignedIn == true else { return hub.go("login") }
                hub.ask(
                    blockTitle,
                    message: C("拉黑后对方不能关注你、给你发消息，也看不到你的帖文", "Once blocked, they can't follow you, message you, or see your posts"),
                    confirm: C("拉黑", "Block"),
                    destructive: true
                ) {
                    let label = liveMember?.name ?? ""
                    liveSafety({ safety, id in await safety.block(memberID: id, name: label) }) {
                        withAnimation(CheinMotion.pop) { phase = "blocked" }
                        hub.say(C("已拉黑", "Blocked"), haptic: .warning)
                    }
                }
            })
        }
        hub.choose(nil, items)
    }

    private var blockTitle: CheinCopy {
        if isLiveMember {
            let name = memberName
            return C("拉黑\(name.zh)？", "Block \(name.en)?")
        }
        if person.name.zh == "阿柚" { return C("拉黑阿柚？", "Block A-You?") }
        return C("拉黑\(person.name.zh)？", "Block \(person.name.en)?")
    }

    private func unblock() {
        hub.ask(C("解除拉黑？", "Unblock?"), confirm: C("解除", "Unblock")) {
            liveSafety({ safety, id in await safety.unblock(memberID: id) }) {
                withAnimation(CheinMotion.pop) { phase = "normal" }
                hub.say(C("已解除拉黑", "Unblocked"))
                // The posts were not read while the player was blocked, and 已关注 may no longer be true: read both.
                if isLiveMember { reloadTick += 1 }
            }
        }
    }

    /// proto ui.skeleton('profile') under the bar.
    private var profileSkeleton: some View {
        AccountSkeleton(kind: .profile)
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
                        // The text beside it names the button.
                        .accessibilityHidden(true)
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
            .background(primary ? CheinColor.primaryFill : CheinPaper.ink.opacity(0.08), in: Capsule())
            .overlay {
                // `.btn.secondary`: a half-point edge.
                if !primary { Capsule().strokeBorder(CheinPaper.ink.opacity(0.12), lineWidth: 0.5) }
            }
        }
        .buttonStyle(AccountPressStyle())
    }
}

/// Long-press lifts the card over a blurred backdrop with the glass menu (proto zz-ix `.pcard`): 分享 收藏 复制链接 预览 不感兴趣.
private struct PostCard: View {
    @EnvironmentObject private var hub: AccountHub
    @Environment(\.accountZoom) private var zoom
    let post: (id: String, whereWhen: CheinCopy, text: CheinCopy, picture: String)
    /// A club post opens and shares its club (`L01PostFeed.openPost`); `post-detail` knows community posts only.
    var clubID: Int? = nil

    /// Live data (the own profile or another player's): the menu keeps only what works.
    private var isLive: Bool { L15ALive.data != nil }

    private var postBody: String { hub.text(post.text).trimmingCharacters(in: .whitespacesAndNewlines) }

    private var postLink: String? {
        if let clubID { return CheinShareLink.link("pages/club/detail/index?id=\(clubID)&postId=\(post.id)") }
        return CheinShareLink.link("pages/square/detail/index?id=\(post.id)")
    }

    /// A live post with neither text nor a link has nothing to share, so it offers no 分享 (#1064).
    private var sharesPost: Bool { !isLive || !postBody.isEmpty || postLink != nil }

    /// A live post shares its own link and text, as the post feed builds them (`pages/square/detail/index?id=`).
    private func sharePost() {
        guard isLive else {
            hub.share()
            return
        }
        let body: String = postBody
        let name: String = body.isEmpty ? hub.text(C("城瘾", "Chein")) : String(body.prefix(30))
        hub.share(
            title: C(name, name),
            text: String(body.prefix(80)),
            link: postLink
        )
    }

    private func openPost() {
        if let clubID {
            hub.go("club-detail", params: ["id": String(clubID)])
            return
        }
        hub.cardZoom = post.id
        hub.go("post-detail", params: ["id": post.id])
    }

    var body: some View {
        Button(action: openPost) { card }
        .buttonStyle(AccountPressStyle())
        .modifier(AccountCardZoom(id: zoom == nil || clubID != nil ? nil : "post-\(post.id)", namespace: zoom))
        .contextMenu {
            if sharesPost {
                if isLive {
                    // The post's share sheet would hold only 分享到… and 复制链接: the system share sheet at once.
                    let body: String = postBody
                    let name: String = body.isEmpty ? hub.text(C("城瘾", "Chein")) : String(body.prefix(30))
                    CheinShareNow(title: name, text: String(body.prefix(80)), link: postLink) {
                        Label(hub.text(C("分享", "Share")), systemImage: "square.and.arrow.up")
                    }
                } else {
                    Button { sharePost() } label: { Label(hub.text(C("分享", "Share")), systemImage: "square.and.arrow.up") }
                }
            }
            // 收藏 and 复制链接 save and copy nothing here (a post has no public link yet): previews only, never live.
            if !isLive, CheinData.samplesAllowed {
                Button {
                    hub.say(C("已收藏，可在 我的 → 收藏 查看", "Saved. Find it under Me → Saved"))
                } label: { Label(hub.text(C("收藏", "Save")), systemImage: "star") }
                Button {
                    hub.say(C("已复制链接", "Link copied"), haptic: .selection)
                } label: { Label(hub.text(C("复制链接", "Copy link")), systemImage: "link") }
            }
            Button(action: openPost) { Label(hub.text(C("预览", "Preview")), systemImage: "eye") }
            if !isLive {
                Button {
                    hub.say(C("将减少类似内容", "We'll show less like this"), haptic: .selection)
                } label: { Label(hub.text(C("不感兴趣", "Not interested")), systemImage: "xmark") }
            }
        } preview: {
            card
                .environmentObject(hub)
        }
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: AccountMetrics.stackGap) {
            Text(hub.text(post.whereWhen))
                .font(.chein(.caption))
                .foregroundStyle(CheinPaper.ink3)
                .fixedSize(horizontal: false, vertical: true)
            Text(hub.text(post.text))
                .font(.chein(.subhead))
                .lineSpacing(AccountMetrics.thumbGap)
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .multilineTextAlignment(.leading)
                .padding(.bottom, AccountMetrics.thumbGap)
            // A post without a photo has no media block.
            if !post.picture.isEmpty { media }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
    }

    /// shortcut: one masked blur approximates v36’s four layers. Compare the bottom 58% before tuning.
    private var media: some View {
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
}

private struct MemberStatItem {
    let value: String
    let label: CheinCopy
}

/// The nav share button for another player's page: the system share sheet with the page's public link, drawn as the
/// glass icon button next to ⋯.
private struct MemberShareButton: View {
    let url: URL
    let title: String
    let label: String

    var body: some View {
        ShareLink(item: url, subject: Text(title), message: Text(title)) {
            // In the bar (`navButtons`): a plain symbol, the system draws the glass (pictures 27).
            Image(systemName: "square.and.arrow.up")
                .foregroundStyle(CheinColor.textPrimary)
        }
        .accessibilityLabel(Text(label))
    }
}

private enum AboutMetrics {
    /// Between the bio bubble and the facts.
    static let quoteGap: CGFloat = 18
    /// `.r5-quote`: 18 pt corners, 6 pt at the lower leading one.
    static let quote: CGFloat = 18
    static let quoteTail: CGFloat = 6
    /// `.r5-kv`: 22 pt corners, 52 pt rows.
    static let facts: CGFloat = 22
    static let fact: CGFloat = 52
}

/// 关于, the bio (`P.r5.quote`): a bubble on --card2.
private struct AboutQuote: View {
    @EnvironmentObject private var hub: AccountHub
    let text: CheinCopy

    private var bubble: UnevenRoundedRectangle {
        UnevenRoundedRectangle(topLeadingRadius: AboutMetrics.quote, bottomLeadingRadius: AboutMetrics.quoteTail,
                               bottomTrailingRadius: AboutMetrics.quote, topTrailingRadius: AboutMetrics.quote,
                               style: .continuous)
    }

    var body: some View {
        Text(hub.text(text))
            .font(.cheinFigure(16, weight: .regular, relativeTo: .callout))
            .lineSpacing(AccountMetrics.thumbGap)
            .foregroundStyle(CheinPaper.ink)
            .fixedSize(horizontal: false, vertical: true)
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 14)
            .padding(.horizontal, CheinSpace.side)
            .background(CheinPaper.raised, in: bubble)
            .padding(.horizontal, CheinPaper.side)
            .accessibilityLabel(Text(hub.text(C("个人介绍", "Bio"))))
            .accessibilityValue(Text(hub.text(text)))
    }
}

/// 关于, the facts (`P.r5.kv`): one card; every row draws the hairline over itself, and the first one is cut off.
private struct AboutFacts<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0) { content() }
            .padding(.top, -0.5)
            .background(CheinPaper.card)
            .clipShape(RoundedRectangle(cornerRadius: AboutMetrics.facts, style: .continuous))
            .padding(.horizontal, CheinPaper.side)
    }
}

/// `.r5-kvr`: a 15 pt --ink2 name, the value in medium ink, and a chevron only where the row opens something.
private struct AboutFact: View {
    @EnvironmentObject private var hub: AccountHub
    @Environment(\.dynamicTypeSize) private var typeSize
    let title: CheinCopy
    let value: CheinCopy
    var action: (() -> Void)? = nil

    var body: some View {
        if let action {
            Button(action: action) { row }
                .buttonStyle(AccountPressStyle())
        } else {
            row.accessibilityElement(children: .combine)
        }
    }

    private var row: some View {
        HStack(alignment: .center, spacing: 10) {
            AccountRowLayout.line(typeSize, spacing: 10).callAsFunction {
                Text(hub.text(title))
                    .foregroundStyle(CheinPaper.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(hub.text(value))
                    .fontWeight(.medium)
                    .foregroundStyle(CheinPaper.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(typeSize.isAccessibilitySize ? .leading : .trailing)
            }
            .font(.chein(.subhead))
            if action != nil {
                Image(systemName: "chevron.right")
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink.opacity(0.4))
                    .accessibilityHidden(true)
            }
        }
        .padding(.vertical, AccountMetrics.tight)
        .padding(.horizontal, 18)
        .frame(minHeight: AboutMetrics.fact)
        .contentShape(Rectangle())
        .overlay(alignment: .top) {
            Rectangle()
                .fill(CheinPaper.line)
                .frame(height: 0.5)
                .padding(.leading, 18)
                .accessibilityHidden(true)
        }
    }
}

/// 探索作品 full screen: swipe between the player's pictures; the cover's × closes it.
private struct MemberWorksPager: View {
    @EnvironmentObject private var hub: AccountHub
    let urls: [String]

    var body: some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 0) {
                ForEach(Array(urls.enumerated()), id: \.offset) { index, url in
                    L15ARemotePicture(path: url)
                        .aspectRatio(contentMode: .fit)
                        .containerRelativeFrame([.horizontal, .vertical])
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text(hub.text(C("探索作品", "Showcase"))))
                        .accessibilityValue(Text(hub.text(C("第 \(index + 1) 张，共 \(urls.count) 张", "\(index + 1) of \(urls.count)"))))
                        .accessibilityAddTraits(.isImage)
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging)
        .scrollIndicators(.hidden)
        .background(CheinColor.ground.ignoresSafeArea())
    }
}
