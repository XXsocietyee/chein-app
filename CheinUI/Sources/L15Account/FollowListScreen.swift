import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI

struct FollowListScreen: View {
    @EnvironmentObject private var hub: AccountHub
    @Environment(\.dynamicTypeSize) private var typeSize
    let state: String
    let params: [String: String]
    @State private var phase: String
    @State private var tab = 0
    @State private var query = ""
    @State private var busyID: String?
    /// Live rows for the current tab (nil = sample data: previews, CheinHost, tests).
    @State private var liveRows: [L15APerson]?
    @State private var liveHasMore = false
    @State private var liveLoadingMore = false
    @State private var liveSelf: L15ASelfProfile?
    @State private var reloadTick = 0
    /// Counts the first-page reads. Each one starts the list anew, so a 加载更多 from before it has no place in it.
    @State private var listRead = 0

    init(state: String, params: [String: String]) {
        self.state = state
        self.params = params
        _phase = State(initialValue: state)
        _tab = State(initialValue: params["tab"] == "1" ? 1 : 0)
    }

    private var who: CheinCopy {
        if let liveSelf, params["who"] == nil || params["who"]?.isEmpty == true {
            if liveSelf.name.isEmpty { return C("城瘾玩家", "Chein player") }
            return C(liveSelf.name, liveSelf.name)
        }
        let raw = params["who"].flatMap { $0.isEmpty ? nil : $0 } ?? hub.profile.name
        if let person = AccountSample.people.first(where: { $0.name.zh == raw || $0.name.en == raw }) {
            return person.name
        }
        if raw.isEmpty || raw == "城瘾玩家" { return C("城瘾玩家", "Chein player") }
        return C(raw, raw)
    }

    var body: some View {
        AccountScreen(ground: .content) {
            // proto nav title renders as the shell's large title (compare/proto/follow-list.jpg).
            AccountNav()
            if phase == "signed-out" {
                // proto follow-list@signed-out: the large title stays above the sign-in box.
                ScrollView {
                    AccountLargeTitle(title: who)
                    AccountStatus(
                        systemImage: "person",
                        title: C("登录后查看", "Sign in to view"),
                        detail: C("登录后查看关注和粉丝", "Sign in to view following and followers"),
                        actionTitle: C("登录", "Sign in")
                    ) { hub.go("login") }
                }
            } else {
                ScrollView {
                    VStack(spacing: 0) {
                        AccountLargeTitle(title: who)
                        AccountTabs(
                            titles: tabTitles,
                            selection: $tab
                        )
                        search
                        list(fans: tab == 1)
                            .id(tab)
                            .transition(.opacity)
                        if liveRows != nil, liveHasMore, phase == "normal", query.isEmpty || visible.isEmpty {
                            moreButton
                        }
                    }
                }
                .scrollDismissesKeyboard(.immediately)
                .refreshable { await liveLoad(showLoading: false) }
            }
        }
        .accessibilityInputLabels([Text(hub.text(C("关注与粉丝", "Following and followers")))])
        .task(id: "\(tab)-\(reloadTick)") { await liveLoad(showLoading: true) }
    }

    private var tabTitles: [CheinCopy] {
        guard L15ALive.data != nil else {
            return [C("关注 12", "Following 12"), C("粉丝 34", "Followers 34")]
        }
        let following: String = liveSelf?.following.map { " \($0)" } ?? ""
        let followers: String = liveSelf?.followers.map { " \($0)" } ?? ""
        return [C("关注" + following, "Following" + following), C("粉丝" + followers, "Followers" + followers)]
    }

    /// Live read of the selected tab; does nothing without a registered provider (sample data stays).
    @MainActor private func liveLoad(showLoading: Bool) async {
        guard let data = L15ALive.data else { return }
        guard data.isSignedIn else {
            phase = "signed-out"
            return
        }
        if showLoading || liveRows == nil { phase = "loading" }
        // Pull to refresh is not cancelled by a tap on the other tab: an answer counts only for the tab that asked.
        let asked = tab
        listRead += 1
        liveLoadingMore = false
        let firstRead = liveSelf == nil
        if firstRead { await readCounts(data) }
        guard !Task.isCancelled, asked == tab else { return }
        let result: CheinLoad<L15AFollowPage> = await data.followPage(followers: asked == 1, more: false)
        guard !Task.isCancelled, asked == tab else { return }
        applyLive(result)
        if !firstRead { await readCounts(data) }
    }

    /// The name and the numbers on the tabs.
    @MainActor private func readCounts(_ data: any L15AccountProfileData) async {
        if case .loaded(let me) = await data.selfProfile() { liveSelf = me }
    }

    @MainActor private func applyLive(_ result: CheinLoad<L15AFollowPage>) {
        switch result {
        case .loading:
            phase = "loading"
        case .loaded(let page):
            liveRows = page.rows
            liveHasMore = page.hasMore
            // The server's word replaces what was tapped before: the person may have been followed or not elsewhere since.
            for row in page.rows where row.id != busyID { hub.following[row.id] = nil }
            phase = page.rows.isEmpty ? "empty" : "normal"
        case .empty:
            liveRows = []
            liveHasMore = false
            phase = "empty"
        case .failed(let message):
            // Pull to refresh: a failed read keeps the rows on screen and says so once.
            if message != "unavailable", liveRows != nil, phase == "normal" || phase == "empty" {
                hub.say(C("刷新失败，请重试", "Couldn't refresh. Try again"), haptic: .warning)
                return
            }
            // The host has no list route for this account: retrying cannot help, so it is not a network error.
            phase = message == "unavailable" ? "unavailable" : "error"
        }
    }

    private var moreButton: some View {
        Button {
            guard !liveLoadingMore, let data = L15ALive.data else { return }
            liveLoadingMore = true
            hub.pulse(.light)
            let asked = tab
            let read = listRead
            Task { @MainActor in
                let result: CheinLoad<L15AFollowPage> = await data.followPage(followers: asked == 1, more: true)
                guard read == listRead else { return }
                liveLoadingMore = false
                guard asked == tab else { return }
                if case .loaded(let page) = result {
                    withAnimation(CheinMotion.glass) {
                        liveRows = page.rows
                        liveHasMore = page.hasMore
                    }
                } else if case .failed = result {
                    hub.say(C("加载失败，请稍后重试", "Couldn't load. Try again in a moment"), haptic: .warning)
                }
            }
        } label: {
            HStack(spacing: AccountMetrics.stackGap) {
                if liveLoadingMore { AccountSpinner(size: CheinRadius.m) }
                Text(hub.text(C("加载更多", "Load more")))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
            }
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(AccountPressStyle())
        .padding(.vertical, AccountMetrics.tight)
    }

    /// proto .searchf (zz override): 48 pt, 22 pt corners, rgba(118,118,128,.24) fill, 16 pt glyph 6 pt from the field.
    private var search: some View {
        HStack(spacing: AccountMetrics.stackGap) {
            Image(systemName: "magnifyingglass")
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textTertiary)
                .accessibilityHidden(true)
            TextField(hub.text(C("搜索", "Search")), text: $query)
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textPrimary)
                .submitLabel(.search)
                .accessibilityLabel(Text(hub.text(C("搜索关注与粉丝", "Search following and followers"))))
            if !query.isEmpty {
                Button {
                    withAnimation(CheinMotion.glass) { query = "" }
                    hub.pulse(.selection)
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textTertiary)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                }
                .buttonStyle(AccountPressStyle())
                .accessibilityLabel(Text(hub.text(C("清除", "Clear"))))
                .transition(.opacity)
            }
        }
        .padding(.leading, CheinRadius.s - 2)
        .frame(minHeight: CheinSpace.cta - 4)
        .background(CheinPaper.searchFill, in: Capsule())
        .padding(.horizontal, CheinPaper.side)
        .padding(.top, CheinRadius.s - 2)
        .padding(.bottom, AccountMetrics.hair)
    }

    @ViewBuilder private func list(fans: Bool) -> some View {
        if phase == "loading" {
            AccountSkeleton()
        } else if phase == "error" {
            AccountStatus(
                systemImage: "exclamationmark.triangle",
                title: C("列表加载失败", "Couldn't load list"),
                detail: C("网络异常，请稍后重试", "Network error. Please try again later."),
                actionTitle: C("重试", "Retry")
            ) {
                if L15ALive.data != nil { reloadTick += 1 } else { phase = "normal" }
            }
        } else if phase == "unavailable" {
            AccountStatus(
                systemImage: "person.2.slash",
                title: C("名单暂不可用", "List not available yet"),
                detail: C("请稍后再来", "Check back later"),
                actionTitle: C("返回", "Back")
            ) { hub.back() }
        } else if phase == "empty" {
            AccountStatus(
                systemImage: "person.2",
                title: fans ? C("还没有粉丝", "No followers yet") : C("还没有关注任何人", "You're not following anyone yet"),
                actionTitle: C("去发现", "Discover")
            ) { hub.go("clubs") }
        } else if phase == "normal", liveRows != nil, visible.isEmpty, !query.isEmpty {
            // The search looks through the rows read so far; 加载更多 below reads the next ones.
            AccountStatus(systemImage: "magnifyingglass", title: C("没有找到这位玩家", "Can't find this player"))
        } else if phase == "normal" {
            VStack(spacing: 0) {
                ForEach(Array(visible.enumerated()), id: \.element.id) { index, person in
                    row(person, fans: fans)
                        .accountRise(index)
                        .transition(.opacity)
                }
            }
            .animation(CheinMotion.glass, value: query)
        }
    }

    private var people: [AccountPerson] {
        guard let liveRows else { return L15ALive.data != nil ? [] : AccountSample.people }
        return liveRows.map { row in
            AccountPerson(
                id: row.id,
                name: row.name.isEmpty ? C("城瘾玩家", "Chein player") : C(row.name, row.name),
                sub: C("", ""),
                mutual: row.followed,
                avatar: row.avatarURL ?? "member/avatar-default.webp"
            )
        }
    }

    private var visible: [AccountPerson] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return people }
        return people.filter { hub.text($0.name).localizedStandardContains(q) || $0.name.zh.contains(q) }
    }

    private func isOn(_ person: AccountPerson, fans: Bool) -> Bool {
        if fans || liveRows != nil {
            return hub.following[person.id] == true || (hub.following[person.id] == nil && person.mutual)
        }
        return hub.following[person.id] != false
    }

    /// A live row's id is the server's member id: it opens the app's member page, as the feed and the clubs do.
    /// `user-profile` is the sample page; in the live app it only knows the signed-in player (else 链接已失效).
    nonisolated static func profilePage(live: Bool) -> String { live ? "member-profile" : "user-profile" }

    private func row(_ person: AccountPerson, fans: Bool) -> some View {
        let large = typeSize.isAccessibilitySize
        let layout = large
            ? AnyLayout(VStackLayout(spacing: AccountMetrics.stackGap))
            : AnyLayout(HStackLayout(spacing: AccountMetrics.tight))
        return layout {
            Button {
                hub.go(Self.profilePage(live: liveRows != nil), params: ["id": person.id])
            } label: {
                HStack(alignment: large ? .top : .center, spacing: AccountMetrics.tight) {
                    // proto .member-urow img: the person's own 46 pt round avatar.
                    // `.r5a .member-urow img`: 48 pt.
                    AccountAvatar(path: person.avatar, size: AccountMetrics.rowPhoto + 2)
                        .background(CheinColor.surface, in: Circle())
                    // `.member-urow .tx`: 600 15 pt name, 4 pt over the 12 pt line.
                    VStack(alignment: .leading, spacing: AccountMetrics.thumbGap) {
                        Text(hub.text(person.name))
                            .font(.chein(.subhead, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        if !person.sub.zh.isEmpty {
                            Text(hub.text(person.sub))
                                .font(.chein(.caption))
                                .foregroundStyle(CheinColor.textTertiary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .buttonStyle(AccountPressStyle())
            followButton(person, fans: fans)
                .layoutPriority(1)
        }
        // `.r5a .member-urow`: 70 pt rows; larger text brings its own room above and below.
        .padding(.vertical, large ? AccountMetrics.hair : 0)
        .frame(minHeight: AccountMetrics.personRow)
        .padding(.horizontal, CheinPaper.side)
        .overlay(alignment: .bottom) {
            // proto .member-urow .tx: .5 pt --line under the text column only.
            Rectangle()
                .fill(CheinColor.textPrimary.opacity(AccountMetrics.ruleAlpha * 1.5))
                .frame(height: AccountMetrics.rule / 2)
                .padding(.leading, CheinPaper.side + AccountMetrics.rowPhoto + 2 + AccountMetrics.tight)
                .padding(.trailing, CheinPaper.side)
        }
    }

    private func followButton(_ person: AccountPerson, fans: Bool) -> some View {
        let on = isOn(person, fans: fans)
        let title: CheinCopy = on
            ? (fans ? C("互相关注", "Mutual follows") : C("已关注", "Following"))
            : (fans ? C("回关", "Follow back") : C("关注", "Follow"))
        let busy = busyID == person.id
        return Button {
            guard busyID == nil else { return }
            if on {
                hub.choose(C("不再关注？", "Unfollow?"), [
                    AccountAction(title: C("取消关注", "Unfollow"), destructive: true) {
                        flip(person, to: false)
                    }
                ])
            } else {
                flip(person, to: true)
            }
        } label: {
            // proto .member-fbtn: 32 pt pill, at least 76 wide, 600 13 pt, 14 pt sides; .on = 10 % white; .busy dims to 60 %.
            Text(hub.text(title))
                .font(.chein(.footnote, weight: .semibold))
                .fixedSize(horizontal: false, vertical: true)
                .multilineTextAlignment(.center)
                .contentTransition(.opacity)
                .foregroundStyle(on ? CheinColor.textPrimary : CheinColor.primaryText)
                .frame(maxWidth: typeSize.isAccessibilitySize ? .infinity : nil, minHeight: CheinSpace.hit - CheinRadius.s)
                .padding(.horizontal, CheinRadius.s + 2)
                .frame(minWidth: 76)
                .background(on ? CheinColor.textPrimary.opacity(0.1) : CheinColor.primaryFill, in: Capsule())
                .opacity(busy ? 0.6 : 1)
                .padding(.vertical, AccountMetrics.stackGap)
                .contentShape(Rectangle())
                .animation(CheinMotion.pop, value: on)
                .animation(CheinMotion.press, value: busy)
        }
        .buttonStyle(AccountPressStyle())
        .accessibilityLabel(Text("\(hub.text(title)) \(hub.text(person.name))"))
        .cheinMenuSource()
    }

    /// proto followRow: M.busy(500), then the pill flips and the outcome toasts.
    private func flip(_ person: AccountPerson, to next: Bool) {
        guard busyID == nil else { return }
        busyID = person.id
        hub.pulse(.light)
        if let data = L15ALive.data {
            Task { @MainActor in
                let result: L15AWriteResult = await data.setFollow(memberID: person.id, follow: next)
                busyID = nil
                if result == .done {
                    hub.following[person.id] = next
                    hub.say(next ? C("已关注", "Following") : C("已取消关注", "Unfollowed"))
                    await readCounts(data)
                } else {
                    hub.say(L15ALive.copy(result), haptic: .warning)
                }
            }
            return
        }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.5))
            busyID = nil
            hub.following[person.id] = next
            hub.say(next ? C("已关注", "Following") : C("已取消关注", "Unfollowed"))
        }
    }
}
