import CheinDesign
import SwiftUI

struct FollowListScreen: View {
    @EnvironmentObject private var hub: AccountHub
    let state: String
    let params: [String: String]
    @State private var phase: String
    @State private var tab = 0
    @State private var query = ""
    @State private var busyID: String?

    init(state: String, params: [String: String]) {
        self.state = state
        self.params = params
        _phase = State(initialValue: state)
        _tab = State(initialValue: params["tab"] == "1" ? 1 : 0)
    }

    private var who: CheinCopy {
        let raw = params["who"].flatMap { $0.isEmpty ? nil : $0 } ?? hub.profile.name
        if let person = AccountSample.people.first(where: { $0.name.zh == raw || $0.name.en == raw }) {
            return person.name
        }
        if raw.isEmpty || raw == "城瘾玩家" { return C("城瘾玩家", "Chein player") }
        return C(raw, raw)
    }

    var body: some View {
        AccountScreen(ground: .content) {
            AccountNav(title: who)
            if phase == "signed-out" {
                AccountStatus(
                    systemImage: "person",
                    title: C("登录后查看", "Sign in to view"),
                    detail: C("登录后查看关注和粉丝", "Sign in to view following and followers"),
                    actionTitle: C("登录", "Sign in")
                ) { hub.go("login") }
            } else {
                ScrollView {
                    AccountTabs(
                        titles: [
                            C("关注 12", "Following 12"),
                            C("粉丝 34", "Followers 34")
                        ],
                        selection: $tab
                    )
                    search
                    list(fans: tab == 1)
                        .id(tab)
                        .transition(.opacity)
                }
                .scrollDismissesKeyboard(.immediately)
            }
        }
        .accessibilityInputLabels([Text(hub.text(C("关注与粉丝", "Following and followers")))])
    }

    private var search: some View {
        HStack(spacing: AccountMetrics.tight) {
            Image(systemName: "magnifyingglass")
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
            TextField(hub.text(C("搜索", "Search")), text: $query)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .accessibilityLabel(Text(hub.text(C("搜索关注与粉丝", "Search following and followers"))))
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinSpace.cta)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, AccountMetrics.tight)
    }

    @ViewBuilder private func list(fans: Bool) -> some View {
        if phase == "loading" {
            AccountSkeleton()
        } else if phase == "error" {
            AccountStatus(
                systemImage: "exclamationmark.triangle",
                title: C("列表加载失败", "Couldn't load list"),
                detail: C("网络开小差了，请稍后重试", "Connection hiccup. Try again in a moment."),
                actionTitle: C("重试", "Retry")
            ) { phase = "normal" }
        } else if phase == "empty" {
            AccountStatus(
                systemImage: "person.2",
                title: fans ? C("还没有粉丝", "No followers yet") : C("还没有关注任何人", "You're not following anyone yet"),
                detail: fans
                    ? C("多发帖文、参加活动，让更多人认识你", "Post more and join events so more people get to know you")
                    : C("去俱乐部和广场找找有趣的人", "Find interesting people in clubs and the Plaza"),
                actionTitle: C("去发现", "Discover")
            ) { hub.go("clubs") }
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

    private var visible: [AccountPerson] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return AccountSample.people }
        return AccountSample.people.filter { hub.text($0.name).localizedStandardContains(q) || $0.name.zh.contains(q) }
    }

    private func isOn(_ person: AccountPerson, fans: Bool) -> Bool {
        if fans {
            return hub.following[person.id] == true || (hub.following[person.id] == nil && person.mutual)
        }
        return hub.following[person.id] != false
    }

    private func row(_ person: AccountPerson, fans: Bool) -> some View {
        HStack(spacing: AccountMetrics.tight) {
            Button {
                hub.go("user-profile", params: ["id": person.id])
            } label: {
                HStack(spacing: AccountMetrics.tight) {
                    Image(systemName: "person.crop.circle.fill")
                        .font(.chein(.title2))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: AccountMetrics.listPhoto, height: AccountMetrics.listPhoto)
                    VStack(alignment: .leading, spacing: AccountMetrics.hair) {
                        Text(hub.text(person.name))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(hub.text(person.sub))
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textTertiary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .buttonStyle(AccountPressStyle())
            followButton(person, fans: fans)
                .layoutPriority(1)
        }
        .frame(minHeight: CheinSpace.rowHeight)
        .padding(.horizontal, CheinSpace.side)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(CheinColor.textTertiary.opacity(AccountMetrics.dim))
                .frame(height: AccountMetrics.rule)
                .padding(.leading, CheinSpace.side + AccountMetrics.listPhoto + AccountMetrics.tight)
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
            ZStack {
                Text(hub.text(title))
                    .font(.chein(.footnote, weight: .semibold))
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.center)
                    .opacity(busy ? 0 : 1)
                    .contentTransition(.opacity)
                if busy {
                    ProgressView()
                        .tint(on ? CheinColor.textPrimary : CheinColor.primaryText)
                }
            }
            .foregroundStyle(on ? CheinColor.textPrimary : CheinColor.primaryText)
            .frame(minHeight: CheinHit.minimum)
            .padding(.horizontal, CheinSpace.side)
            .background(on ? CheinColor.secondaryFill : CheinColor.primaryFill, in: Capsule())
            .animation(CheinMotion.pop, value: on)
        }
        .buttonStyle(AccountPressStyle())
        .accessibilityLabel(Text("\(hub.text(title)) \(hub.text(person.name))"))
    }

    /// proto followRow: M.busy(500), then the pill flips and the outcome toasts.
    private func flip(_ person: AccountPerson, to next: Bool) {
        busyID = person.id
        hub.pulse(.light)
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.5))
            busyID = nil
            hub.following[person.id] = next
            hub.say(next ? C("已关注", "Following") : C("已取消关注", "Unfollowed"))
        }
    }
}
