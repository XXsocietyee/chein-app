import SwiftUI
import CheinDesign

struct ClubMembersPage: View {
    @EnvironmentObject private var session: L08Session
    @Environment(\.cheinLang) private var lang
    let state: String
    @State private var query = ""
    @State private var chip = 0
    @State private var people: [L08Person]
    @State private var banned: Set<String> = []

    init(state: String) {
        self.state = state
        _people = State(initialValue: L08Data.people)
    }

    private var manage: Bool { state == "manage" }

    private var visible: [L08Person] {
        people.compactMap { person in
            let matchesQuery = query.isEmpty || person.name.zh.contains(query) || person.name.en.localizedCaseInsensitiveContains(query)
            let matchesChip: Bool
            switch chip {
            case 1: matchesChip = person.role == "admin" || person.role == "owner"
            case 2: matchesChip = person.joined.zh.contains("2026-11") || person.joined.zh.contains("2026-12")
            default: matchesChip = true
            }
            return matchesQuery && matchesChip ? person : nil
        }
    }

    var body: some View {
        Group {
            if state == "loading" {
                skeleton
            } else if state == "error" {
                L08StateBox(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "成员列表加载失败", en: "Couldn't load member list"), primary: L08Strings.reload, onPrimary: {})
            } else if state == "no-permission" {
                L08StateBox(
                    symbol: "lock",
                    title: CheinCopy(zh: "加入俱乐部后可查看成员", en: "Join the club to view members"),
                    detail: CheinCopy(zh: "加入后可看成员名单", en: "Visible after joining"),
                    primary: CheinCopy(zh: "去加入", en: "Join"),
                    primaryBack: true
                )
            } else if state == "empty" {
                L08StateBox(
                    symbol: "person.3",
                    title: CheinCopy(zh: "暂无成员", en: "No members yet"),
                    detail: CheinCopy(zh: "把俱乐部分享给朋友，邀请他们加入", en: "Share the club with friends and invite them to join"),
                    primary: CheinCopy(zh: "邀请成员", en: "Invite members"),
                    onPrimary: { session.showShare() }
                )
            } else {
                list
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinColor.ground)
    }

    private var skeleton: some View {
        VStack(spacing: CheinSpace.side) {
            ForEach(0..<4, id: \.self) { _ in
                RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous).fill(CheinColor.surface).frame(height: CheinSpace.rowHeight)
            }
        }
        .padding(CheinSpace.side)
    }

    private var list: some View {
        List {
            if state == "offline" {
                Section { L08InlineNote(title: L08Strings.offline) }
            }
            Section {
                HStack {
                    if manage {
                        L08Text(copy: CheinCopy(zh: "成员管理", en: "Member management"), style: .largeTitle, weight: .bold)
                    } else {
                        L08Text(copy: CheinCopy(zh: "查看成员", en: "View members"), style: .largeTitle, weight: .bold)
                    }
                    Spacer()
                    if manage {
                        L08IconButton(symbol: "plus", label: CheinCopy(zh: "邀请成员", en: "Invite members")) { session.showShare() }
                    }
                }
                CheinField(CheinCopy(zh: "搜索成员昵称", en: "Search member nicknames").text(lang), text: $query)
                HStack {
                    CheinChip(CheinCopy(zh: "全部 \(L08Data.bund.members)", en: "All \(L08Data.bund.members)").text(lang), isOn: chip == 0) { chip = 0 }
                    CheinChip(CheinCopy(zh: "管理员", en: "Admin").text(lang), isOn: chip == 1) { chip = 1 }
                    CheinChip(CheinCopy(zh: "本月新加入", en: "New this month").text(lang), isOn: chip == 2) { chip = 2 }
                }
            }
            Section {
                ForEach(visible) { person in
                    memberRow(person)
                        .swipeActions {
                            if manage && person.role != "owner" {
                                Button(role: .destructive) {
                                    remove(person, undo: true)
                                } label: {
                                    Text(CheinCopy(zh: "移除", en: "Remove").text(lang))
                                }
                            }
                        }
                }
                if visible.isEmpty {
                    L08Text(copy: CheinCopy(zh: "没有找到这位成员", en: "Couldn't find this member"), style: .subhead, color: CheinColor.textSecondary)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
                }
            }
            Section {
                L08Foot(copy: manage
                    ? CheinCopy(zh: "「权限」分配角色；临时封禁 7 天内不能发帖与报名。", en: "Permissions assigns roles. A 7-day ban blocks posts and sign-ups.")
                    : CheinCopy(zh: "只展示成员公开资料。", en: "Shows public member profiles only."))
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(CheinColor.ground)
    }

    private func memberRow(_ person: L08Person) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            Button { session.open("friend-profile") } label: {
                HStack {
                    Image(systemName: person.symbol).font(.chein(.title2)).frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    VStack(alignment: .leading) {
                        HStack {
                            L08Text(copy: person.name, style: .body, weight: .semibold)
                            if person.role == "owner" { L08Text(copy: L08Strings.host, style: .caption, color: CheinColor.textSecondary) }
                            if person.role == "admin" { L08Text(copy: L08Strings.admin, style: .caption, color: CheinColor.textSecondary) }
                        }
                        L08Text(copy: CheinCopy(zh: "Lv.\(person.level) · 公开资料 · \(person.joined.zh)", en: "Lv.\(person.level) · Public profile · \(person.joined.en)"), style: .footnote, color: CheinColor.textSecondary)
                    }
                    Spacer()
                }
            }
            .buttonStyle(.plain)
            .foregroundStyle(CheinColor.textPrimary)
            if manage {
                HStack {
                    if person.role != "owner" {
                        Button { session.open("club-roles") } label: {
                            Text(CheinCopy(zh: "权限", en: "Permissions").text(lang)).frame(minHeight: CheinHit.minimum)
                        }
                        .buttonStyle(.plain)
                    }
                    if person.role != "owner" {
                        Button {
                            guard !banned.contains(person.id) else { return }
                            session.ask(L08Dialog(
                                title: CheinCopy(zh: "临时封禁 \(person.name.zh)？", en: "Temporarily ban \(person.name.en)?"),
                                message: CheinCopy(zh: "封禁 7 天：期间不能发帖、评论和报名本俱乐部活动。", en: "7-day ban: can't post, comment, or sign up for this club's events during this time."),
                                confirmTitle: CheinCopy(zh: "封禁", en: "Ban"),
                                cancelTitle: L08Strings.cancel,
                                destructive: true,
                                onConfirm: {
                                    banned.insert(person.id)
                                    session.say(CheinCopy(zh: "已封禁 7 天", en: "Banned for 7 days"))
                                }
                            ))
                        } label: {
                            Text((banned.contains(person.id) ? CheinCopy(zh: "已封禁", en: "Banned") : CheinCopy(zh: "临时封禁", en: "Temporary ban")).text(lang))
                                .foregroundStyle(CheinColor.warning)
                                .frame(minHeight: CheinHit.minimum)
                        }
                        .buttonStyle(.plain)
                        .disabled(banned.contains(person.id))
                    }
                    if person.role != "owner" {
                        Button {
                            session.ask(L08Dialog(
                                title: CheinCopy(zh: "移除 \(person.name.zh)？", en: "Remove \(person.name.en)?"),
                                message: CheinCopy(zh: "移除后对方需要重新加入，已报名不会自动退款。", en: "They’ll need to rejoin after removal; existing sign-ups are not refunded automatically."),
                                confirmTitle: CheinCopy(zh: "移除", en: "Remove"),
                                cancelTitle: L08Strings.cancel,
                                destructive: true,
                                onConfirm: { remove(person, undo: false) }
                            ))
                        } label: {
                            Text(CheinCopy(zh: "移除", en: "Remove").text(lang))
                                .foregroundStyle(CheinColor.destructive)
                                .frame(minHeight: CheinHit.minimum)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .font(.chein(.footnote, weight: .semibold))
            } else if person.name.zh != "探索者" {
                Button {
                    session.ask(L08Dialog(
                        title: CheinCopy(zh: "举报 \(person.name.zh)？", en: "Report \(person.name.en)?"),
                        message: CheinCopy(zh: "向平台举报该成员，平台将尽快处理。", en: "Report this member to the platform, and we'll handle it as soon as possible."),
                        confirmTitle: CheinCopy(zh: "举报", en: "Report"),
                        cancelTitle: L08Strings.cancel,
                        destructive: true,
                        onConfirm: { session.open("report") }
                    ))
                } label: {
                    Text(CheinCopy(zh: "举报", en: "Report").text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(.plain)
                .foregroundStyle(CheinColor.textSecondary)
            }
        }
        .padding(.vertical, CheinSpace.cardGap)
        .listRowBackground(CheinColor.ground)
    }

    private func remove(_ person: L08Person, undo: Bool) {
        guard let index = people.firstIndex(where: { $0.id == person.id }) else { return }
        let snapshot = people.remove(at: index)
        if undo {
            session.offerUndo(L08Strings.removed) {
                people.insert(snapshot, at: min(index, people.count))
            }
        } else {
            session.say(L08Strings.removed)
        }
    }
}

struct ClubMinePage: View {
    @EnvironmentObject private var session: L08Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.l08Root) private var isRoot
    let state: String

    var body: some View {
        Group {
            if state == "loading" { skeleton }
            else if state == "signed-out" {
                L08StateBox(symbol: "person", title: CheinCopy(zh: "登录后查看我的俱乐部", en: "Sign in to view my clubs"), detail: L08Strings.signInDetail, primary: CheinCopy(zh: "登录", en: "Sign in"), primaryPage: "login")
            } else if state == "no-permission" {
                L08StateBox(symbol: "lock", title: CheinCopy(zh: "当前身份不能查看俱乐部", en: "Your current role can't view the club"), detail: CheinCopy(zh: "商家账号请在商家端查看合作俱乐部", en: "Merchant accounts should view partner clubs on the merchant side"), secondary: L08Strings.back, secondaryBack: true)
            } else if state == "error" {
                L08StateBox(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "俱乐部列表加载失败", en: "Club list failed to load"), primary: L08Strings.reload)
            } else { list }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(CheinColor.ground)
    }

    private var skeleton: some View {
        VStack(spacing: CheinSpace.side) {
            ForEach(0..<4, id: \.self) { _ in
                RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous).fill(CheinColor.surface).frame(height: CheinSpace.rowHeight)
            }
        }.padding(CheinSpace.side)
    }

    private var list: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                HStack {
                    if !isRoot { CheinBackButton { session.back() } }
                    L08Text(copy: CheinCopy(zh: "俱乐部", en: "Clubs"), style: .largeTitle, weight: .bold)
                    Spacer()
                    L08IconButton(symbol: "magnifyingglass", label: CheinCopy(zh: "搜索", en: "Search")) { session.open("search") }
                    L08IconButton(symbol: "plus", label: CheinCopy(zh: "创建俱乐部", en: "Create club")) { session.open("club-create") }
                }
                .padding(.horizontal, CheinSpace.side)
                HStack {
                    linkButton(CheinCopy(zh: "创建俱乐部", en: "Create club"), "club-create")
                    linkButton(CheinCopy(zh: "成为主理人", en: "Become a club host"), "club-apply")
                    linkButton(CheinCopy(zh: "获取通票", en: "Get a combo pass"), "market")
                }
                .padding(.horizontal, CheinSpace.side)
                L08SectionTitle(copy: CheinCopy(zh: "我的", en: "Mine"))
                if state == "mine-empty" {
                    L08StateBox(symbol: "person.3", title: CheinCopy(zh: "还没有俱乐部", en: "No clubs yet"), detail: CheinCopy(zh: "加入一个附近的俱乐部，或者自己建一个", en: "Join a nearby club, or start your own"), primary: CheinCopy(zh: "创建俱乐部", en: "Create club"), primaryPage: "club-create")
                } else {
                    L08Group {
                        clubRow(L08Data.bund, state: "owner")
                        clubRow(L08Data.creek, state: "normal")
                    }
                }
                HStack {
                    L08Text(copy: CheinCopy(zh: "附近", en: "Nearby"), style: .title3, weight: .bold)
                    L08Text(copy: CheinCopy(zh: "上海", en: "Shanghai"), style: .subhead, color: CheinColor.textSecondary)
                    Spacer()
                    Button { session.open("city-picker") } label: {
                        L08Text(copy: CheinCopy(zh: "切换城市", en: "Switch city"), style: .subhead, weight: .semibold)
                            .frame(minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, CheinSpace.side)
                if state == "nearby-empty" {
                    L08StateBox(symbol: "mappin", title: CheinCopy(zh: "本城还没有俱乐部", en: "No clubs in this city yet"), detail: CheinCopy(zh: "换个城市看看，或者成为本城第一个主理人", en: "Try another city, or be this city's first host"), primary: CheinCopy(zh: "成为主理人", en: "Become a club host"), primaryPage: "club-apply")
                } else {
                    L08Group {
                        clubRow(L08Data.taste, state: "guest-review")
                        clubRow(L08Data.wukang, state: "guest")
                    }
                }
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
    }

    private func linkButton(_ title: CheinCopy, _ page: String) -> some View {
        Button { session.open(page) } label: {
            Text(title.text(lang))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .background(CheinColor.secondaryFill, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private func clubRow(_ club: L08Club, state: String) -> some View {
        CheinRow(
            club.name.text(lang),
            subtitle: CheinCopy(zh: "\(club.type.zh) · \(club.members) 名成员 · \(club.policy.zh)", en: "\(club.type.en) · \(club.members) members · \(club.policy.en)").text(lang),
            value: club.owner ? CheinCopy(zh: "主理人", en: "Host").text(lang) : nil
        ) {
            session.open("club-detail", state: state)
        }
    }
}

struct ClubBadgesPage: View {
    @EnvironmentObject private var session: L08Session
    @Environment(\.cheinLang) private var lang
    let state: String
    @State private var badges: [L08Badge]
    @State private var stale: Bool
    @State private var name = ""
    @State private var about = ""
    @State private var nameError = ""
    @State private var createError = ""
    @State private var failLong = true
    @State private var sheet: L08BadgeSheet?

    init(state: String) {
        self.state = state
        _badges = State(initialValue: state == "empty" ? [] : L08Badge.samples)
        _stale = State(initialValue: state == "stale")
    }

    private var owner: Bool { state != "member" }

    var body: some View {
        Group {
            if state == "loading" { skeleton }
            else if state == "error" {
                L08Scaffold(title: CheinCopy(zh: "俱乐部勋章", en: "Club badges"), forceBack: true) {
                    L08StateBox(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "勋章列表没加载成功", en: "Couldn't load badges"), detail: CheinCopy(zh: "网络开小差了，请稍后重试", en: "Connection hiccup. Try again in a moment."), primary: L08Strings.reload, secondary: L08Strings.back, secondaryBack: true)
                }
            } else { list }
        }
        .background(CheinColor.ground)
        .sheet(item: $sheet) { item in badgeSheet(item).presentationDetents([.large]).presentationDragIndicator(.visible) }
    }

    private var skeleton: some View {
        VStack(spacing: CheinSpace.side) {
            ForEach(0..<3, id: \.self) { _ in RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous).fill(CheinColor.surface).frame(height: CheinSpace.rowHeight) }
        }.padding(CheinSpace.side)
    }

    private var list: some View {
        L08Scaffold(title: CheinCopy(zh: "俱乐部勋章", en: "Club badges"), forceBack: true) {
            L08Text(copy: L08Data.bund.name, style: .subhead, color: CheinColor.textSecondary).padding(.horizontal, CheinSpace.side)
            if stale {
                L08InlineNote(title: CheinCopy(zh: "列表没刷新成功", en: "List didn't refresh"), detail: CheinCopy(zh: "显示的是上次读取的勋章", en: "Showing badges from last load"), action: L08Strings.retry) {
                    stale = false
                    session.say(CheinCopy(zh: "已刷新", en: "Refreshed"))
                }
            }
            if owner {
                CheinButton(CheinCopy(zh: "创建勋章", en: "Create badge").text(lang), kind: .secondary) { sheet = .create }
                    .padding(.horizontal, CheinSpace.side)
            }
            if badges.isEmpty {
                L08StateBox(symbol: "medal", title: CheinCopy(zh: "还没有俱乐部勋章", en: "No club badges yet"), detail: owner ? CheinCopy(zh: "创建一枚，颁给为俱乐部出力的成员", en: "Create one to award members who help the club") : nil)
            } else {
                L08Text(copy: CheinCopy(zh: "全部勋章 · \(badges.count) 枚", en: "All badges · \(badges.count)"), style: .footnote, weight: .semibold, color: CheinColor.textSecondary)
                    .padding(.horizontal, CheinSpace.side)
                L08Group {
                    ForEach(badges) { badge in
                        HStack {
                            Image(systemName: "medal").font(.chein(.title3)).frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            VStack(alignment: .leading) {
                                L08Text(copy: badge.name, style: .body, weight: .semibold)
                                L08Text(copy: CheinCopy(zh: "\(badge.detail.zh)已颁发 \(badge.count) 人", en: "\(badge.detail.en) Awarded to \(badge.count)"), style: .footnote, color: CheinColor.textSecondary)
                            }
                            Spacer()
                            if owner {
                                Button {
                                    sheet = .grant(badge.id)
                                } label: {
                                    Text(CheinCopy(zh: "颁发", en: "Award").text(lang))
                                        .font(.chein(.footnote, weight: .semibold))
                                        .foregroundStyle(CheinColor.primaryText)
                                        .frame(minHeight: CheinHit.minimum)
                                        .padding(.horizontal, CheinSpace.side)
                                        .background(CheinColor.primaryFill, in: Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinSpace.rowHeight)
                    }
                }
            }
        }
    }

    @ViewBuilder private func badgeSheet(_ item: L08BadgeSheet) -> some View {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        let complete = !trimmed.isEmpty && nameError.isEmpty
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                if case .create = item {
                    L08Text(copy: CheinCopy(zh: "创建勋章", en: "Create badge"), style: .title3, weight: .bold)
                    L08Text(copy: CheinCopy(zh: "勋章名", en: "Badge name"), style: .subhead, weight: .semibold, color: CheinColor.textSecondary)
                    CheinField(CheinCopy(zh: "例如：开荒元老", en: "e.g. Founding veteran").text(lang), text: $name)
                        .onChange(of: name) { _, _ in nameError = "" }
                    L08Text(copy: CheinCopy(zh: "\(name.count)/12", en: "\(name.count)/12"), style: .caption, color: CheinColor.textTertiary)
                    if !nameError.isEmpty { L08Text(copy: CheinCopy(zh: nameError, en: nameError == "已有同名勋章" ? "A badge with this name already exists" : "Enter a badge name"), style: .footnote, color: CheinColor.destructive) }
                    L08Text(copy: CheinCopy(zh: "说明（选填）", en: "Description (optional)"), style: .subhead, weight: .semibold, color: CheinColor.textSecondary)
                    CheinField(CheinCopy(zh: "这枚勋章颁给谁、为什么", en: "Who this badge is for and why").text(lang), text: $about)
                    if !createError.isEmpty {
                        L08InlineNote(title: CheinCopy(zh: "勋章没有创建", en: "Badge wasn't created"), detail: CheinCopy(zh: createError, en: "The server rejected a name over 6 characters once. Please try again."))
                    }
                    CheinFormConfirm(isComplete: complete, missing: CheinCopy(zh: nameError.isEmpty ? "请填写勋章名" : nameError, en: "Enter a badge name").text(lang)) { createBadge() }
                    CheinButton(CheinCopy(zh: "创建", en: "Create").text(lang)) { createBadge() }
                } else if case .grant(let id) = item, let badge = badges.first(where: { $0.id == id }) {
                    L08Text(copy: CheinCopy(zh: "颁给谁？", en: "Award to whom?"), style: .title3, weight: .bold)
                    L08Text(copy: CheinCopy(zh: "勋章：\(badge.name.zh)", en: "Badge: \(badge.name.en)"), style: .subhead, color: CheinColor.textSecondary)
                    ForEach(L08Data.people) { person in
                        Button {
                            if let index = badges.firstIndex(where: { $0.id == id }) { badges[index].count += 1 }
                            sheet = nil
                            session.say(CheinCopy(zh: "已把「\(badge.name.zh)」颁给 \(person.name.zh)", en: "Awarded “\(badge.name.en)” to \(person.name.en)"))
                        } label: {
                            HStack {
                                L08Text(copy: person.name, style: .body, weight: .semibold)
                                Spacer()
                                L08Text(copy: person.role == "owner" ? L08Strings.host : person.joined, style: .footnote, color: CheinColor.textSecondary)
                            }
                            .frame(minHeight: CheinHit.minimum)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(CheinSpace.side)
        }
        .background(CheinColor.ground)
    }

    private func createBadge() {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty { nameError = "请填写勋章名"; return }
        if badges.contains(where: { $0.name.zh == trimmed }) { nameError = "已有同名勋章"; return }
        if failLong && trimmed.count > 6 {
            failLong = false
            createError = "名称超过 6 个字时服务端拒绝了一次，请再试"
            return
        }
        badges.insert(L08Badge(id: UUID().uuidString, name: CheinCopy(zh: trimmed, en: trimmed), detail: CheinCopy(zh: about.isEmpty ? "" : about + " · ", en: about.isEmpty ? "" : about + " · "), count: 0), at: 0)
        name = ""
        about = ""
        createError = ""
        sheet = nil
        session.say(CheinCopy(zh: "勋章已创建", en: "Badge created"))
    }
}

struct L08Badge: Identifiable {
    let id: String
    var name: CheinCopy
    var detail: CheinCopy
    var count: Int
    static let samples: [L08Badge] = [
        L08Badge(id: "b1", name: CheinCopy(zh: "开荒元老", en: "Pioneer"), detail: CheinCopy(zh: "俱乐部最早的 10 位成员 · ", en: "The club's first 10 members · "), count: 8),
        L08Badge(id: "b2", name: CheinCopy(zh: "夜行十次", en: "Ten Night Walks"), detail: CheinCopy(zh: "参加满 10 次外滩夜行 · ", en: "Join the Bund Night Walk 10 times · "), count: 3),
        L08Badge(id: "b3", name: CheinCopy(zh: "最佳 NPC", en: "Best NPC"), detail: CheinCopy(zh: "在活动里扮演 NPC 获得好评 · ", en: "Play an NPC at an event and earn good reviews · "), count: 1)
    ]
}

enum L08BadgeSheet: Identifiable {
    case create
    case grant(String)
    var id: String {
        switch self {
        case .create: return "create"
        case .grant(let id): return "grant-\(id)"
        }
    }
}

struct ClubEnrollPage: View {
    @EnvironmentObject private var session: L08Session
    @Environment(\.cheinLang) private var lang
    let state: String
    @State private var open: Set<String> = []
    @State private var failed: Set<String> = ["t2"]
    @State private var refreshing: Bool
    @State private var stale: Bool
    @State private var search = false

    init(state: String) {
        self.state = state
        _refreshing = State(initialValue: state == "refreshing")
        _stale = State(initialValue: state == "stale")
    }

    var body: some View {
        Group {
            if state == "loading" {
                L08Scaffold(title: CheinCopy(zh: "报名名册", en: "Sign-up roster"), forceBack: true) { skeleton }
            } else if state == "no-permission" {
                L08Scaffold(title: CheinCopy(zh: "报名名册", en: "Sign-up roster"), forceBack: true) {
                    L08StateBox(symbol: "lock", title: CheinCopy(zh: "没有权限查看报名名册", en: "No permission to view the sign-up roster"), detail: CheinCopy(zh: "仅主理人或管理员可查看报名名册", en: "Only the club host or admins can view the sign-up roster"), primary: L08Strings.back, primaryBack: true)
                }
            } else if state == "error" || state == "offline" {
                L08Scaffold(title: CheinCopy(zh: "报名名册", en: "Sign-up roster"), forceBack: true) {
                    L08StateBox(symbol: state == "offline" ? "wifi.slash" : "exclamationmark.triangle", title: state == "offline" ? CheinCopy(zh: "网络连接失败", en: "Network connection failed") : CheinCopy(zh: "报名名册加载失败", en: "Couldn't load sign-up roster"), primary: L08Strings.reload)
                }
            } else if state == "empty" {
                L08Scaffold(title: CheinCopy(zh: "报名名册", en: "Sign-up roster"), forceBack: true) {
                    L08StateBox(symbol: "flag", title: CheinCopy(zh: "还没有城市定向团", en: "No City Orienteering groups yet"), detail: L08Data.bund.name, primary: L08Strings.back, primaryBack: true)
                }
            } else { list }
        }
        .background(CheinColor.ground)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                L08IconButton(symbol: "magnifyingglass", label: CheinCopy(zh: "搜索报名人", en: "Search registrants")) { search = true }
            }
        }
        .sheet(isPresented: $search) { searchSheet.presentationDetents([.medium, .large]).presentationDragIndicator(.visible) }
    }

    private var skeleton: some View {
        VStack(spacing: CheinSpace.side) {
            ForEach(0..<3, id: \.self) { _ in RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous).fill(CheinColor.surface).frame(height: CheinSpace.rowHeight) }
        }
    }

    private var list: some View {
        L08Scaffold(title: CheinCopy(zh: "报名名册", en: "Sign-up roster"), forceBack: true) {
            L08Text(copy: CheinCopy(zh: "\(L08Data.bund.name.zh) · 2 个团", en: "\(L08Data.bund.name.en) · 2 groups"), style: .subhead, color: CheinColor.textSecondary).padding(.horizontal, CheinSpace.side)
            if refreshing {
                HStack {
                    L08Text(copy: CheinCopy(zh: "正在更新报名名册…", en: "Updating sign-up roster…"), style: .footnote, color: CheinColor.textSecondary)
                    Button(CheinCopy(zh: "完成更新", en: "Finish update").text(lang)) { refreshing = false }.buttonStyle(.plain).frame(minHeight: CheinHit.minimum)
                }.padding(.horizontal, CheinSpace.side)
            }
            if stale {
                L08InlineNote(title: CheinCopy(zh: "报名名册暂未更新", en: "Sign-up roster not updated yet"), detail: CheinCopy(zh: "显示的是 3 分钟前的名册", en: "Showing the roster from 3 minutes ago"), action: CheinCopy(zh: "重试更新", en: "Retry update")) {
                    stale = false
                    session.say(CheinCopy(zh: "名册已更新", en: "Roster updated"))
                }
            }
            team("t1", CheinCopy(zh: "外滩夜行档案", en: "Bund Night Walk archive"), CheinCopy(zh: "2026-08-09 · 已报名 6 人", en: "2026-08-09 · 6 signed up"), summary: CheinCopy(zh: "已支付 6 人 · 可退款 4 人 · 截止 08-09 18:00", en: "6 paid · 4 refundable · Deadline 08-09 18:00"))
            team("t2", CheinCopy(zh: "寻宝猎人 · 豫园篇", en: "Treasure Hunter · Yu Garden edition"), CheinCopy(zh: "2026-12-14 · 已报名 12 人", en: "2026-12-14 · 12 signed up"), summary: CheinCopy(zh: "已支付 12 人 · 可退款 12 人", en: "12 paid · 12 refundable"))
        }
    }

    private func team(_ id: String, _ name: CheinCopy, _ meta: CheinCopy, summary: CheinCopy) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            Button {
                if open.contains(id) { open.remove(id) } else { open.insert(id) }
            } label: {
                HStack {
                    VStack(alignment: .leading) {
                        L08Text(copy: name, style: .body, weight: .bold)
                        L08Text(copy: meta, style: .footnote, color: CheinColor.textSecondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").foregroundStyle(CheinColor.textTertiary)
                }
                .frame(minHeight: CheinSpace.rowHeight)
            }
            .buttonStyle(.plain)
            .foregroundStyle(CheinColor.textPrimary)
            if open.contains(id) {
                if failed.contains(id) {
                    L08InlineNote(title: CheinCopy(zh: "报名详情加载失败", en: "Couldn't load sign-up details"), action: L08Strings.retry) { failed.remove(id) }
                } else if id == "t2" {
                    L08Text(copy: summary, style: .footnote, color: CheinColor.textSecondary)
                    L08Text(copy: CheinCopy(zh: "该团暂无票种", en: "This group has no ticket types yet"), style: .footnote, color: CheinColor.textTertiary)
                } else {
                    L08Text(copy: summary, style: .footnote, color: CheinColor.textSecondary)
                    money(CheinCopy(zh: "08-09 19:00 场", en: "08-09 19:00"), received: "¥408.00", refunded: "¥68.00", net: "¥340.00", cancelled: false)
                    money(CheinCopy(zh: "08-10 20:00 场", en: "08-10 20:00"), received: "¥0.00", refunded: "¥0.00", net: "¥0.00", cancelled: true)
                    ticket(CheinCopy(zh: "单人票", en: "Solo ticket"), count: "5 / 20", rows: [("阿柚", "A-You", true), ("Kiki", "Kiki", true), ("夜猫子", "Night owl", false), ("小满", "Xiao Man", false), ("城瘾玩家", "Chein player", false)])
                    ticket(CheinCopy(zh: "成员票", en: "Member ticket"), count: "1 / 4", rows: [("老周", "Lao Zhou", true)])
                    ticket(CheinCopy(zh: "早鸟票", en: "Early bird ticket"), count: CheinCopy(zh: "0 人", en: "0 people").text(lang), rows: [])
                }
            }
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
    }

    private func money(_ title: CheinCopy, received: String, refunded: String, net: String, cancelled: Bool) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            HStack {
                L08Text(copy: title, style: .body, weight: .semibold)
                if cancelled { L08Text(copy: CheinCopy(zh: "已取消", en: "Cancelled"), style: .caption, color: CheinColor.textSecondary) }
            }
            L08Text(copy: CheinCopy(zh: "实收 \(received) · 已退 \(refunded) · 实收减退款 \(net)", en: "Received \(received) · Refunded \(refunded) · Received minus refunds \(net)"), style: .footnote, color: CheinColor.textSecondary)
        }
    }

    private func ticket(_ name: CheinCopy, count: String, rows: [(String, String, Bool)]) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            HStack {
                L08Text(copy: name, style: .subhead, weight: .semibold)
                Spacer()
                Text(count).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
            }
            if rows.isEmpty {
                L08Text(copy: CheinCopy(zh: "还没有人报名", en: "No one has signed up yet"), style: .footnote, color: CheinColor.textTertiary)
            }
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack {
                    Button { session.open("club-checkin") } label: {
                        Text(row.0).font(.chein(.body)).foregroundStyle(CheinColor.textPrimary).frame(minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(.plain)
                    Spacer()
                    Button { session.open("club-checkin", state: row.2 ? "normal" : "pending") } label: {
                        Text((row.2 ? CheinCopy(zh: "已核销", en: "Redeemed") : CheinCopy(zh: "待核销", en: "Awaiting redemption")).text(lang))
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(row.2 ? CheinColor.success : CheinColor.textSecondary)
                            .frame(minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var searchSheet: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L08Text(copy: CheinCopy(zh: "搜索报名人", en: "Search registrants"), style: .title3, weight: .bold)
            CheinField(CheinCopy(zh: "昵称或手机号后四位", en: "Nickname or last four digits").text(lang), text: .constant(""))
            L08Group {
                ForEach(["阿柚", "Kiki", "夜猫子"], id: \.self) { name in
                    CheinRow(name, subtitle: CheinCopy(zh: "外滩夜行档案 · 单人票", en: "Bund Night Walk archive · Solo ticket").text(lang)) { session.open("club-checkin") }
                }
            }
        }
        .padding(CheinSpace.side)
        .background(CheinColor.ground)
    }
}

struct ClubJoinRequestsPage: View {
    @EnvironmentObject private var session: L08Session
    @Environment(\.cheinLang) private var lang
    let state: String
    @State private var rows: [L08JoinRequest]
    @State private var phase: String
    @State private var rejecting: L08JoinRequest?

    init(state: String) {
        self.state = state
        _phase = State(initialValue: state)
        _rows = State(initialValue: state == "normal" ? L08JoinRequest.samples : [])
    }

    var body: some View {
        L08Scaffold(title: CheinCopy(zh: "入会申请", en: "Join request"), forceBack: true) {
            if rows.isEmpty {
                L08StateBox(
                    symbol: "person.3",
                    title: phase == "all-done" || state == "all-done"
                        ? CheinCopy(zh: "都处理完了", en: "All done")
                        : CheinCopy(zh: "没有待处理的申请", en: "No pending requests"),
                    detail: CheinCopy(zh: "新的入会申请会出现在这里，也会在频道 #公告 提醒管理员", en: "New requests show up here and ping admins in the channel #announcements")
                )
            } else {
                HStack {
                    L08Text(copy: CheinCopy(zh: "\(rows.count) 条待处理", en: "\(rows.count) pending"), style: .subhead, color: CheinColor.textSecondary)
                    Spacer()
                    Button {
                        rows.removeAll()
                        phase = "all-done"
                        session.say(CheinCopy(zh: "已全部通过", en: "All approved"))
                    } label: {
                        Text(CheinCopy(zh: "全部通过", en: "Approve all").text(lang))
                            .font(.chein(.subhead, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, CheinSpace.side)
                L08Group {
                    ForEach(rows) { row in
                        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                            HStack(alignment: .top) {
                                VStack(alignment: .leading) {
                                    L08Text(copy: CheinCopy(zh: "\(row.name.zh) · \(row.when.zh)", en: "\(row.name.en) · \(row.when.en)"), style: .body, weight: .semibold)
                                    L08Text(copy: row.note.zh.isEmpty ? CheinCopy(zh: "没有留言", en: "No notes") : row.note, style: .subhead, color: CheinColor.textSecondary)
                                    if !row.mutual.zh.isEmpty { L08Text(copy: row.mutual, style: .caption, color: CheinColor.textTertiary) }
                                }
                                Spacer()
                                VStack {
                                    Button {
                                        reject(row)
                                    } label: {
                                        Text(CheinCopy(zh: "拒绝", en: "Decline").text(lang))
                                            .font(.chein(.footnote, weight: .semibold))
                                            .foregroundStyle(CheinColor.textPrimary)
                                            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                                            .background(CheinColor.secondaryFill, in: Capsule())
                                    }
                                    .buttonStyle(.plain)
                                    Button {
                                        approve(row)
                                    } label: {
                                        Text(CheinCopy(zh: "通过", en: "Approve").text(lang))
                                            .font(.chein(.footnote, weight: .semibold))
                                            .foregroundStyle(CheinColor.primaryText)
                                            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                                            .padding(.horizontal, CheinSpace.side)
                                            .background(CheinColor.primaryFill, in: Capsule())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        .padding(CheinSpace.side)
                    }
                }
                L08Foot(copy: CheinCopy(zh: "通过后对方会收到通知，并自动加入俱乐部频道。拒绝时可以选择理由。", en: "After approval they're notified and join the club channels automatically. When declining, you can choose a reason."))
            }
        }
        .background(CheinColor.ground)
        .confirmationDialog(
            CheinCopy(zh: "拒绝理由（会告诉对方）", en: "Decline reason (shared with them)").text(lang),
            isPresented: Binding(get: { rejecting != nil }, set: { if !$0 { rejecting = nil } }),
            titleVisibility: .visible
        ) {
            ForEach(reasons, id: \.zh) { reason in
                Button(reason.text(lang)) {
                    if let row = rejecting { finishReject(row) }
                }
            }
            Button(L08Strings.cancel.text(lang), role: .cancel) { rejecting = nil }
        }
    }

    private var reasons: [CheinCopy] {
        [
            CheinCopy(zh: "名额已满", en: "Sold out"),
            CheinCopy(zh: "和俱乐部方向不符", en: "Doesn't match the club's focus"),
            CheinCopy(zh: "信息不完整", en: "Incomplete information"),
            CheinCopy(zh: "不说明理由", en: "No reason given")
        ]
    }

    private func approve(_ row: L08JoinRequest) {
        rows.removeAll { $0.id == row.id }
        if rows.isEmpty { phase = "all-done" }
        session.say(CheinCopy(zh: "已通过", en: "Approved"))
    }

    private func reject(_ row: L08JoinRequest) { rejecting = row }

    private func finishReject(_ row: L08JoinRequest) {
        rows.removeAll { $0.id == row.id }
        rejecting = nil
        if rows.isEmpty { phase = "all-done" }
        session.say(CheinCopy(zh: "已拒绝", en: "Declined"))
    }
}

struct L08JoinRequest: Identifiable {
    let id: String
    let name: CheinCopy
    let when: CheinCopy
    let note: CheinCopy
    let mutual: CheinCopy
    static let samples: [L08JoinRequest] = [
        L08JoinRequest(id: "r1", name: CheinCopy(zh: "小满", en: "Xiao Man"), when: CheinCopy(zh: "10 分钟前", en: "10 minutes ago"), note: CheinCopy(zh: "想拍外滩夜景，周五晚上都有空", en: "Want to shoot the Bund at night. Free every Friday evening."), mutual: CheinCopy(zh: "阿柚 等 2 位成员是好友", en: "Friends with A-You and 2 other members")),
        L08JoinRequest(id: "r2", name: CheinCopy(zh: "Kiki", en: "Kiki"), when: CheinCopy(zh: "1 小时前", en: "1 hour ago"), note: CheinCopy(zh: "苏州河摄影社的，想一起走夜行线", en: "From the Suzhou Creek photo club, wants to join the night walk"), mutual: CheinCopy(zh: "", en: "")),
        L08JoinRequest(id: "r3", name: CheinCopy(zh: "阿北", en: "A-Bei"), when: CheinCopy(zh: "昨天", en: "Yesterday"), note: CheinCopy(zh: "", en: ""), mutual: CheinCopy(zh: "杭州 · 第一次来上海", en: "Hangzhou · First time in Shanghai"))
    ]
}

struct ClubRolesPage: View {
    @EnvironmentObject private var session: L08Session
    @Environment(\.cheinLang) private var lang
    let state: String
    @State private var member = ""
    @State private var role = ""
    @State private var summary = ""
    @State private var phoneVisible = false
    @State private var assigned: [(String, String)]
    @State private var picking: String?

    init(state: String) {
        self.state = state
        _assigned = State(initialValue: state == "event-scope" ? [("Kiki", "活动领队")] : [("老周", "俱乐部运营"), ("小满", "联合主理人")])
    }

    private var eventScope: Bool { state == "event-scope" }

    var body: some View {
        Group {
            if state == "loading" { note(CheinCopy(zh: "角色与权限", en: "Roles and permissions"), nil) }
            else if state == "expired" {
                L08Scaffold(title: CheinCopy(zh: "角色与权限", en: "Roles and permissions"), forceBack: true) {
                    L08StateBox(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "链接已失效", en: "Link has expired"), primary: L08Strings.back, primaryBack: true)
                }
            } else if state == "no-permission" {
                L08Scaffold(title: CheinCopy(zh: "角色与权限", en: "Roles and permissions"), forceBack: true) {
                    L08StateBox(symbol: "lock", title: CheinCopy(zh: "当前身份不能管理角色", en: "Your current role can't manage roles"), primary: L08Strings.back, primaryBack: true)
                }
            } else if state == "offline" || state == "error" {
                L08Scaffold(title: CheinCopy(zh: "角色与权限", en: "Roles and permissions"), forceBack: true) {
                    L08StateBox(symbol: state == "offline" ? "wifi.slash" : "exclamationmark.triangle", title: state == "offline" ? CheinCopy(zh: "网络连接失败", en: "Network connection failed") : CheinCopy(zh: "角色管理暂时不可用", en: "Role management is unavailable right now"), detail: CheinCopy(zh: "服务暂时不可用", en: "The service is temporarily unavailable"), primary: L08Strings.reload)
                }
            } else if state == "empty" {
                L08Scaffold(title: CheinCopy(zh: "角色与权限", en: "Roles and permissions"), forceBack: true) {
                    L08StateBox(symbol: "person.3", title: CheinCopy(zh: "暂无成员", en: "No members yet"), detail: CheinCopy(zh: "有成员加入后才能分配角色", en: "You can assign roles after members join"), primary: CheinCopy(zh: "邀请成员", en: "Invite members"), onPrimary: { session.showShare() })
                }
            } else { form }
        }
        .background(CheinColor.ground)
        .sheet(item: Binding(get: { picking.map { L08Pick(id: $0) } }, set: { picking = $0?.id })) { pick in
            picker(pick.id).presentationDetents([.large]).presentationDragIndicator(.visible)
        }
    }

    private func note(_ title: CheinCopy, _ detail: CheinCopy?) -> some View {
        L08Scaffold(title: title, forceBack: true) {
            if state == "loading" {
                RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous).fill(CheinColor.surface).frame(height: CheinSpace.rowHeight)
            }
        }
    }

    private var form: some View {
        L08Scaffold(title: CheinCopy(zh: "角色与权限", en: "Roles and permissions"), forceBack: true) {
            if eventScope {
                L08Text(copy: CheinCopy(zh: "外滩夜行档案 · 12月12日 19:30 场", en: "Bund Night Walk archive · Dec 12, 19:30"), style: .subhead, color: CheinColor.textSecondary).padding(.horizontal, CheinSpace.side)
            }
            L08SectionTitle(copy: CheinCopy(zh: "当前委派", en: "Current assignment"))
            L08Group {
                HStack {
                    L08Text(copy: CheinCopy(zh: "阿柚", en: "A-You"), style: .body, weight: .semibold)
                    Spacer()
                    L08Text(copy: L08Strings.host, style: .footnote, color: CheinColor.textSecondary)
                }
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinSpace.rowHeight)
                ForEach(Array(assigned.enumerated()), id: \.offset) { index, item in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(item.0).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                            Text(roleTitle(item.1).text(lang)).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                        }
                        Spacer()
                        Button {
                            session.ask(L08Dialog(
                                title: CheinCopy(zh: "撤销 \(item.0) 的 \(item.1)？", en: "Revoke \(item.0)'s \(roleTitle(item.1).en)?"),
                                message: CheinCopy(zh: "撤销后对方立刻失去这个角色的权限", en: "They lose this role immediately"),
                                confirmTitle: CheinCopy(zh: "撤销", en: "Revoke"),
                                cancelTitle: L08Strings.cancel,
                                destructive: true,
                                onConfirm: {
                                    assigned.remove(at: index)
                                    session.say(CheinCopy(zh: "已撤销", en: "Revoked"))
                                }
                            ))
                        } label: {
                            Text(CheinCopy(zh: "撤销", en: "Revoke").text(lang))
                                .font(.chein(.footnote, weight: .semibold))
                                .foregroundStyle(CheinColor.destructive)
                                .frame(minHeight: CheinHit.minimum)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
            }
            L08SectionTitle(copy: CheinCopy(zh: "分配固定角色", en: "Assign fixed roles"))
            L08Group {
                CheinRow(CheinCopy(zh: "选择成员", en: "Choose members").text(lang), value: member.isEmpty ? CheinCopy(zh: "未选择", en: "Not selected").text(lang) : member) { picking = "member" }
                CheinRow(CheinCopy(zh: "角色", en: "Role").text(lang), subtitle: summary.isEmpty ? nil : summary, value: role.isEmpty ? CheinCopy(zh: "未选择", en: "Not selected").text(lang) : roleTitle(role).text(lang)) { picking = "role" }
                if role == "EVENT_CHECKIN" || role == "活动核销员" {
                    Toggle(isOn: $phoneVisible) {
                        VStack(alignment: .leading) {
                            L08Text(copy: CheinCopy(zh: "可见客户手机号", en: "Customer phone numbers visible"))
                            L08Text(copy: CheinCopy(zh: "仅对活动核销员生效，默认关闭", en: "Applies to event checkers only; off by default"), style: .footnote, color: CheinColor.textSecondary)
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinSpace.rowHeight)
                }
            }
            L08Foot(copy: eventScope
                ? CheinCopy(zh: "场次角色只在本场有效，结束后自动收回。", en: "Session roles are valid only for this session and are revoked automatically when it ends.")
                : CheinCopy(zh: "活动与现场权限按场次单独委派：在「项目 › 场次工具」里分配。", en: "Event and on-site permissions are assigned per session in Project > Session tools."))
            CheinFormConfirm(isComplete: !member.isEmpty && !role.isEmpty, missing: member.isEmpty ? CheinCopy(zh: "先选择成员", en: "Select members first").text(lang) : CheinCopy(zh: "先选择角色", en: "Select a role first").text(lang)) { assign() }
                .frame(maxWidth: .infinity)
            CheinButton(CheinCopy(zh: "分配", en: "Assign").text(lang)) { assign() }
                .padding(.horizontal, CheinSpace.side)
        }
    }

    private func assign() {
        if member.isEmpty { session.say(CheinCopy(zh: "先选择成员", en: "Select members first")); return }
        if role.isEmpty { session.say(CheinCopy(zh: "先选择角色", en: "Select a role first")); return }
        assigned.append((member, role))
        session.say(CheinCopy(zh: "已分配：\(member) · \(role)", en: "Assigned: \(member) · \(roleTitle(role).en)"))
        member = ""
        role = ""
        summary = ""
        phoneVisible = false
    }

    private func roleTitle(_ raw: String) -> CheinCopy {
        switch raw {
        case "联合主理人", "CLUB_CO_OWNER": return CheinCopy(zh: "联合主理人", en: "Co-host")
        case "俱乐部运营", "CLUB_OPERATOR": return CheinCopy(zh: "俱乐部运营", en: "Club operations")
        case "活动领队", "EVENT_LEAD": return CheinCopy(zh: "活动领队", en: "Event leader")
        default: return CheinCopy(zh: "活动核销员", en: "Event redeemer")
        }
    }

    private func picker(_ kind: String) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                if kind == "member" {
                    L08Text(copy: CheinCopy(zh: "选择成员", en: "Choose members"), style: .title3, weight: .bold)
                    ForEach(L08Data.people.filter { $0.role != "owner" }) { person in
                        Button {
                            member = person.name.text(lang)
                            picking = nil
                        } label: {
                            HStack {
                                L08Text(copy: person.name, style: .body, weight: .semibold)
                                Spacer()
                                L08Text(copy: person.joined, style: .footnote, color: CheinColor.textSecondary)
                            }
                            .frame(minHeight: CheinHit.minimum)
                        }
                        .buttonStyle(.plain)
                    }
                } else {
                    L08Text(copy: CheinCopy(zh: "选择角色", en: "Choose a role"), style: .title3, weight: .bold)
                    let roles: [(String, CheinCopy, CheinCopy)] = eventScope
                        ? [("EVENT_LEAD", CheinCopy(zh: "活动领队", en: "Event leader"), CheinCopy(zh: "仅负责当前场次的现场执行与核销", en: "Runs this session on site and checks people in")),
                           ("EVENT_CHECKIN", CheinCopy(zh: "活动核销员", en: "Event redeemer"), CheinCopy(zh: "仅负责当前场次核销，不获得成员或财务权限", en: "Checks this session in only. No member or finance access"))]
                        : [("CLUB_CO_OWNER", CheinCopy(zh: "联合主理人", en: "Co-host"), CheinCopy(zh: "可维护俱乐部资料、成员与活动；不能分配角色", en: "Can edit the club, members, and events. Can't assign roles")),
                           ("CLUB_OPERATOR", CheinCopy(zh: "俱乐部运营", en: "Club operations"), CheinCopy(zh: "可管理内容、入会审核与成员通知；活动与现场权限按场次单独委派", en: "Can manage content, join approvals, and member notices. Event and on-site permissions are delegated per session."))]
                    ForEach(roles, id: \.0) { item in
                        Button {
                            role = item.0
                            summary = item.2.text(lang)
                            if item.0 != "EVENT_CHECKIN" { phoneVisible = false }
                            picking = nil
                        } label: {
                            VStack(alignment: .leading) {
                                L08Text(copy: item.1, style: .body, weight: .semibold)
                                L08Text(copy: item.2, style: .footnote, color: CheinColor.textSecondary)
                            }
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(CheinSpace.side)
        }
        .background(CheinColor.ground)
    }
}

struct ClubGroupCodePage: View {
    @EnvironmentObject private var session: L08Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.l08Root) private var isRoot
    let state: String
    @State private var code = "186420"
    @State private var left = 30

    var body: some View {
        Group {
            switch state {
            case "empty":
                L08Scaffold(title: CheinCopy(zh: "选择场次", en: "Choose a session"), forceBack: true) {
                    L08StateBox(symbol: "calendar", title: CheinCopy(zh: "暂无可带队的场次", en: "No sessions available to lead"), detail: CheinCopy(zh: "在俱乐部管理里发布主题、开一场后再来", en: "Publish a theme and host a session in club management, then come back"))
                }
            case "invalid":
                L08Scaffold(title: CheinCopy(zh: "团核销码", en: "Group redemption code"), forceBack: true) {
                    L08StateBox(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "缺少路线或场次信息", en: "Route or session info is missing"), primary: CheinCopy(zh: "进入俱乐部管理", en: "Open club management"), primaryPage: "club-detail")
                }
            case "no-permission":
                L08Scaffold(title: CheinCopy(zh: "团核销码", en: "Group redemption code"), forceBack: true) {
                    L08StateBox(symbol: "lock", title: CheinCopy(zh: "当前身份不能出码", en: "Your current role can't issue codes"), primary: CheinCopy(zh: "进入俱乐部管理", en: "Open club management"), primaryPage: "club-detail")
                }
            case "normal":
                L08Scaffold(title: CheinCopy(zh: "选择场次", en: "Choose a session"), forceBack: true) {
                    L08Group {
                        CheinRow(CheinCopy(zh: "08-09 外滩夜行 · 19:00 场", en: "08-09 Bund Night Walk · 19:00").text(lang)) { session.open("club-group-code", state: "ready") }
                        CheinRow(CheinCopy(zh: "08-10 外滩夜行 · 20:00 场", en: "08-10 Bund Night Walk · 20:00").text(lang)) { session.open("club-group-code", state: "ready") }
                    }
                }
            default:
                ready
            }
        }
        .background(CheinColor.ground)
        .task(id: code) {
            guard state == "ready" else { return }
            while left > 0 && !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                left -= 1
            }
            if left <= 0 { refresh() }
        }
    }

    private var ready: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                HStack {
                    if state == "ready" || state == "loading" || state == "error" {
                        CheinGlassClose { session.back() }
                    } else if !isRoot {
                        CheinBackButton { session.back() }
                    }
                    L08Text(copy: CheinCopy(zh: "活动核验团码", en: "Event group code verification"), style: .largeTitle, weight: .bold)
                }
                .padding(.horizontal, CheinSpace.side)
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    L08Text(copy: CheinCopy(zh: "08-09 外滩夜行 · 19:00 场 · 团核销码", en: "08-09 Bund Night Walk · 19:00 · Group redemption code"), style: .title3, weight: .bold)
                    L08Text(copy: CheinCopy(zh: "合作商家扫码登记", en: "Partner merchants scan to register"), style: .footnote, color: CheinColor.textSecondary)
                    if state == "loading" {
                        RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous).fill(CheinColor.surface).frame(height: CheinSpace.rowHeight + CheinSpace.rowHeight + CheinSpace.rowHeight)
                    } else if state == "error" {
                        L08Text(copy: CheinCopy(zh: "出码失败", en: "Couldn't generate code"), style: .body, weight: .semibold)
                        CheinButton(L08Strings.retry.text(lang), kind: .secondary) { session.open("club-group-code", state: "ready") }
                    } else {
                        Image(systemName: "qrcode")
                            .font(.chein(.largeTitle))
                            .frame(width: CheinSpace.rowHeight + CheinSpace.rowHeight + CheinSpace.rowHeight, height: CheinSpace.rowHeight + CheinSpace.rowHeight + CheinSpace.rowHeight)
                            .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.m))
                            .foregroundStyle(CheinColor.primaryText)
                            .accessibilityLabel(Text(CheinCopy(zh: "团核销码", en: "Group redemption code").text(lang)))
                        Text(code).font(.chein(.title2, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                        L08Text(copy: CheinCopy(zh: "\(left)s 后自动刷新", en: "Auto-refreshes in \(left)s"), style: .footnote, color: CheinColor.textSecondary)
                    }
                }
                .padding(CheinSpace.side)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                .padding(.horizontal, CheinSpace.side)
                if state == "ready" {
                    HStack {
                        CheinButton(CheinCopy(zh: "保存到相册", en: "Save to Photos").text(lang), kind: .secondary) {
                            session.ask(L08Dialog(
                                title: CheinCopy(zh: "保存到相册？", en: "Save to Photos?"),
                                message: CheinCopy(zh: "城瘾想把团核销码保存为图片", en: "Chein wants to save the group code as an image"),
                                confirmTitle: CheinCopy(zh: "保存", en: "Save"),
                                cancelTitle: L08Strings.cancel,
                                destructive: false,
                                onConfirm: { session.say(L08Strings.savedPhotos) }
                            ))
                        }
                        CheinButton(CheinCopy(zh: "刷新", en: "Refresh").text(lang), kind: .secondary) { refresh() }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    L08Foot(copy: CheinCopy(zh: "有些玩法要把码打印出来贴在站点上，现场靠纸质码核销", en: "Some games need printed codes posted at stops. Redemption happens on site with the paper code"))
                }
            }
        }
    }

    private func refresh() {
        code = code == "186420" ? "240186" : "186420"
        left = 30
    }
}

struct ClubNotifyPage: View {
    @EnvironmentObject private var session: L08Session
    @Environment(\.cheinLang) private var lang
    let state: String
    @State private var audience = 0
    @State private var titleText: String
    @State private var bodyText: String
    @State private var previewed: Bool
    @State private var titleError = ""
    @State private var bodyError = ""
    @State private var phase: String
    @State private var previewFail = true

    private let audiences: [(CheinCopy, Bool, Int)] = [
        (CheinCopy(zh: "全部成员", en: "All members"), false, 26),
        (CheinCopy(zh: "管理员", en: "Admin"), false, 2),
        (CheinCopy(zh: "本场已报名", en: "Signed up for this session"), true, 6),
        (CheinCopy(zh: "本场候补", en: "This session's waitlist"), true, 0),
        (CheinCopy(zh: "本场未到场", en: "No-shows this session"), true, 1),
        (CheinCopy(zh: "近 90 天未活跃", en: "Inactive for 90 days"), false, 9)
    ]

    init(state: String) {
        self.state = state
        let filled = state != "normal" && !["loading", "error", "offline", "no-permission"].contains(state)
        _titleText = State(initialValue: filled ? "周五集合点改到老码头东门" : "")
        _bodyText = State(initialValue: filled ? "本周五 19:30 老码头东门集合，记得带充电宝和一件外套，江边风大。" : "")
        _previewed = State(initialValue: filled)
        _phase = State(initialValue: state)
    }

    var body: some View {
        Group {
            if state == "loading" {
                L08Scaffold(title: CheinCopy(zh: "群发通知", en: "Broadcast notification"), forceBack: true) {
                    RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous).fill(CheinColor.surface).frame(height: CheinSpace.rowHeight)
                }
            } else if state == "no-permission" {
                L08Scaffold(title: CheinCopy(zh: "群发通知", en: "Broadcast notification"), forceBack: true) {
                    L08StateBox(symbol: "lock", title: CheinCopy(zh: "当前身份不能发通知", en: "Your current role can't send notices"), primary: L08Strings.back, primaryBack: true)
                }
            } else if state == "offline" || state == "error" {
                L08Scaffold(title: CheinCopy(zh: "群发通知", en: "Broadcast notification"), forceBack: true) {
                    L08StateBox(symbol: state == "offline" ? "wifi.slash" : "exclamationmark.triangle", title: state == "offline" ? CheinCopy(zh: "网络连接失败", en: "Network connection failed") : CheinCopy(zh: "通知工具暂时不可用", en: "Notification tool unavailable right now"), detail: CheinCopy(zh: "检查网络后重试", en: "Check the connection and try again"), primary: L08Strings.reload)
                }
            } else { form }
        }
        .background(CheinColor.ground)
    }

    private var form: some View {
        let count = audiences[audience].2
        return L08Scaffold(title: CheinCopy(zh: "群发通知", en: "Broadcast notification"), forceBack: true) {
            L08SectionTitle(copy: CheinCopy(zh: "选择受众", en: "Choose an audience"))
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                ForEach(Array(audiences.enumerated()), id: \.offset) { index, item in
                    if item.1 {
                        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                            Text(item.0.text(lang))
                                .font(.chein(.footnote, weight: .semibold))
                                .foregroundStyle(CheinColor.textTertiary)
                                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                                .background(CheinColor.secondaryFill, in: Capsule())
                            L08Text(copy: CheinCopy(zh: "仅在场次通知里可选", en: "Selectable only in session notices"), style: .caption, color: CheinColor.textSecondary)
                        }
                    } else {
                        CheinChip(item.0.text(lang), isOn: audience == index) {
                            audience = index
                            previewed = false
                        }
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
            L08Foot(copy: CheinCopy(zh: "「本场」三类受众只在场次工具里发通知时可选", en: "The three “this session” audiences are only available when notifying from session tools"))
            L08SectionTitle(copy: CheinCopy(zh: "内容", en: "Content"))
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L08Text(copy: CheinCopy(zh: "标题", en: "Title"), style: .subhead, weight: .semibold, color: CheinColor.textSecondary)
                CheinField(CheinCopy(zh: "例如：周六集合提醒", en: "e.g. Saturday meetup reminder").text(lang), text: $titleText)
                    .onChange(of: titleText) { _, _ in titleError = ""; previewed = false }
                L08Text(copy: CheinCopy(zh: "\(titleText.count)/80", en: "\(titleText.count)/80"), style: .caption, color: titleError.isEmpty ? CheinColor.textTertiary : CheinColor.destructive)
                if !titleError.isEmpty { L08Text(copy: CheinCopy(zh: titleError, en: "Title must be 1-80 characters"), style: .footnote, color: CheinColor.destructive) }
                L08Text(copy: CheinCopy(zh: "内容", en: "Content"), style: .subhead, weight: .semibold, color: CheinColor.textSecondary)
                TextEditor(text: $bodyText)
                    .font(.chein(.body))
                    .frame(minHeight: CheinSpace.rowHeight + CheinSpace.fieldHeight)
                    .padding(CheinSpace.side)
                    .scrollContentBackground(.hidden)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                    .onChange(of: bodyText) { _, _ in bodyError = ""; previewed = false }
                L08Text(copy: CheinCopy(zh: "\(bodyText.count)/1000", en: "\(bodyText.count)/1000"), style: .caption, color: bodyError.isEmpty ? CheinColor.textTertiary : CheinColor.destructive)
                if !bodyError.isEmpty { L08Text(copy: CheinCopy(zh: bodyError, en: "Content must be 1–1000 characters"), style: .footnote, color: CheinColor.destructive) }
            }
            .padding(.horizontal, CheinSpace.side)
            CheinButton(CheinCopy(zh: "预览受众", en: "Preview audience").text(lang), kind: .secondary) { preview() }
                .padding(.horizontal, CheinSpace.side)
            if previewed {
                L08Group {
                    HStack {
                        L08Text(copy: audiences[audience].0)
                        Spacer()
                        L08Text(copy: count == 0 ? CheinCopy(zh: "该分群暂无成员", en: "This segment has no members yet") : CheinCopy(zh: "\(count) 人", en: "\(count) people"), weight: .bold)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinSpace.rowHeight)
                }
            }
            if phase == "sending" || phase == "delivered" || phase == "partial-failed" {
                delivery(count: count)
            }
            CheinFormConfirm(isComplete: previewed && count > 0, missing: CheinCopy(zh: "先预览受众，确认发给多少人", en: "Preview the audience first and confirm how many it will reach").text(lang)) { send(count) }
                .frame(maxWidth: .infinity)
            CheinButton(CheinCopy(zh: "发送站内通知", en: "Send in-app notice").text(lang)) { send(count) }
                .padding(.horizontal, CheinSpace.side)
            L08Foot(copy: CheinCopy(zh: "站内通知会出现在成员的消息中心；不会发微信订阅消息", en: "In-app notifications appear in members’ message center; no WeChat subscription messages are sent"))
        }
    }

    private func delivery(count: Int) -> some View {
        let failed = phase == "partial-failed" ? 3 : 0
        let status = phase == "sending" ? CheinCopy(zh: "投递中", en: "Delivering") : (failed > 0 ? CheinCopy(zh: "部分失败", en: "Partly failed") : CheinCopy(zh: "已送达", en: "Delivered"))
        let done = phase == "sending" ? 0 : max(0, count - failed)
        return VStack(alignment: .leading, spacing: CheinSpace.side) {
            L08SectionTitle(copy: CheinCopy(zh: "投递状态", en: "Delivery status"))
            L08Group {
                row(CheinCopy(zh: "状态", en: "Status"), status)
                row(CheinCopy(zh: "总人数", en: "Total people"), CheinCopy(zh: "\(count) 人", en: "\(count) people"))
                row(CheinCopy(zh: "已送达站内", en: "Delivered in app"), CheinCopy(zh: "\(done)", en: "\(done)"))
                row(CheinCopy(zh: "待投递", en: "Awaiting delivery"), CheinCopy(zh: "\(max(0, count - done - failed))", en: "\(max(0, count - done - failed))"))
                row(CheinCopy(zh: "失败", en: "Failed"), CheinCopy(zh: "\(phase == "sending" ? 0 : failed)", en: "\(phase == "sending" ? 0 : failed)"))
            }
            if failed > 0 && phase != "sending" {
                CheinButton(CheinCopy(zh: "只重试失败项", en: "Retry failed items only").text(lang), kind: .secondary) {
                    phase = "delivered"
                    session.say(CheinCopy(zh: "失败项已重新送达", en: "Failed items were redelivered"))
                }
                .padding(.horizontal, CheinSpace.side)
            }
        }
    }

    private func row(_ title: CheinCopy, _ value: CheinCopy) -> some View {
        HStack {
            L08Text(copy: title, color: CheinColor.textSecondary)
            Spacer()
            L08Text(copy: value, weight: .semibold)
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinSpace.rowHeight)
    }

    private func valid() -> Bool {
        let title = titleText.trimmingCharacters(in: .whitespacesAndNewlines)
        let body = bodyText.trimmingCharacters(in: .whitespacesAndNewlines)
        titleError = (title.isEmpty || title.count > 80) ? "标题需为 1–80 字" : ""
        bodyError = (body.isEmpty || body.count > 1000) ? "内容需为 1–1000 字" : ""
        return titleError.isEmpty && bodyError.isEmpty
    }

    private func preview() {
        guard valid() else { return }
        if previewFail && state == "normal" && audience == 5 {
            previewFail = false
            session.say(CheinCopy(zh: "受众预览失败", en: "Audience preview failed"))
            return
        }
        previewed = audiences[audience].2 > 0
        if audiences[audience].2 == 0 {
            session.say(CheinCopy(zh: "该分群暂无成员", en: "This segment has no members yet"))
        }
    }

    private func send(_ count: Int) {
        guard previewed else {
            if valid() { session.say(CheinCopy(zh: "先预览受众，确认发给多少人", en: "Preview the audience first and confirm how many it will reach")) }
            return
        }
        session.ask(L08Dialog(
            title: CheinCopy(zh: "发送给 \(count) 人？", en: "Send to \(count) people?"),
            message: CheinCopy(zh: "发出后不能撤回", en: "Can't be recalled once sent"),
            confirmTitle: CheinCopy(zh: "发送", en: "Send"),
            cancelTitle: L08Strings.cancel,
            destructive: false,
            onConfirm: {
                phase = state == "partial-failed" ? "partial-failed" : "delivered"
                if phase == "delivered" { session.say(CheinCopy(zh: "已送达 \(count) 人", en: "Delivered to \(count) people")) }
            }
        ))
    }
}

struct ClubTransferPage: View {
    @EnvironmentObject private var session: L08Session
    @Environment(\.cheinLang) private var lang
    let state: String
    @State private var selected = 0
    @State private var done: Bool

    private let people: [(CheinCopy, CheinCopy)] = [
        (CheinCopy(zh: "阿柚", en: "A-You"), CheinCopy(zh: "管理员 · 带队 34 次", en: "Admin · Led 34 times")),
        (CheinCopy(zh: "林野", en: "Lin Ye"), CheinCopy(zh: "领队 · 带队 12 次", en: "Lead · Led 12 times")),
        (CheinCopy(zh: "老周", en: "Lao Zhou"), CheinCopy(zh: "成员 · 加入 1 年", en: "Member · Joined 1 year ago"))
    ]

    init(state: String) {
        self.state = state
        _done = State(initialValue: state == "done")
    }

    var body: some View {
        Group {
            if done || state == "done" {
                L08StateBox(
                    symbol: "checkmark.circle",
                    title: CheinCopy(zh: "已发起转让", en: "Transfer started"),
                    detail: CheinCopy(zh: "阿柚确认后生效，48 小时内未确认会自动取消。", en: "Takes effect after A-You confirms. Auto-cancels if unconfirmed in 48 hours."),
                    primary: CheinCopy(zh: "完成", en: "Done"),
                    primaryBack: true
                )
            } else {
                L08Scaffold(title: CheinCopy(zh: "转让主理人", en: "Transfer club host"), forceBack: true) {
                    HStack(alignment: .top, spacing: CheinSpace.side) {
                        Image(systemName: "exclamationmark.triangle").foregroundStyle(CheinColor.warning).frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        L08Text(copy: CheinCopy(zh: "转让后你会变成管理员，俱乐部收入和结算账户也会交给新主理人。", en: "After the transfer you'll become an admin, and club income and the settlement account go to the new host."), style: .subhead, color: CheinColor.textSecondary)
                    }
                    .padding(CheinSpace.side)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                    .padding(.horizontal, CheinSpace.side)
                    L08SectionTitle(copy: CheinCopy(zh: "选择新主理人", en: "Choose new host"))
                    L08Group {
                        ForEach(Array(people.enumerated()), id: \.offset) { index, person in
                            Button { selected = index } label: {
                                HStack {
                                    VStack(alignment: .leading) {
                                        L08Text(copy: person.0, style: .body, weight: .semibold)
                                        L08Text(copy: person.1, style: .footnote, color: CheinColor.textSecondary)
                                    }
                                    Spacer()
                                    Image(systemName: selected == index ? "largecircle.fill.circle" : "circle")
                                        .foregroundStyle(CheinColor.textPrimary)
                                }
                                .padding(.horizontal, CheinSpace.side)
                                .frame(minHeight: CheinSpace.rowHeight)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    L08Foot(copy: CheinCopy(zh: "只能转让给已加入 30 天以上的成员。对方需要完成实名认证。", en: "Can only be transferred to members who joined 30+ days ago. The recipient must complete identity verification."))
                    L08DangerButton(title: CheinCopy(zh: "转让", en: "Transfer")) { ask() }
                        .padding(.horizontal, CheinSpace.side)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinColor.ground)
        .onAppear {
            if state == "confirm" { ask() }
        }
    }

    private func ask() {
        let person = people[selected]
        session.ask(L08Dialog(
            title: CheinCopy(zh: "把俱乐部转让给\(person.0.zh)？", en: "Transfer the club to \(person.0.en)?"),
            message: CheinCopy(zh: "对方确认后立即生效，不能撤回。", en: "Takes effect once they confirm. Can't be undone."),
            confirmTitle: CheinCopy(zh: "确认转让", en: "Confirm transfer"),
            cancelTitle: L08Strings.cancel,
            destructive: true,
            onConfirm: { done = true }
        ))
    }
}

struct ClubAIPlanPage: View {
    @EnvironmentObject private var session: L08Session
    @Environment(\.cheinLang) private var lang
    let state: String
    @State private var phase: String
    @State private var idea: String
    @State private var count: String
    @State private var showPublish = false

    init(state: String) {
        self.state = state
        _phase = State(initialValue: state)
        _idea = State(initialValue: "周五晚上带新人走一次外滩，轻松一点，结束能拍合照")
        _count = State(initialValue: "15")
    }

    var body: some View {
        Group {
            if phase == "generating" {
                VStack(spacing: CheinSpace.side) {
                    Image(systemName: "sparkles").font(.chein(.title2)).foregroundStyle(CheinColor.accent).frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    L08Text(copy: CheinCopy(zh: "正在策划…", en: "Planning…"), style: .title3, weight: .bold)
                    L08Text(copy: CheinCopy(zh: "参考俱乐部过去 6 场活动和附近的主题路线", en: "Based on the club's last 6 events and nearby theme routes"), style: .subhead, color: CheinColor.textSecondary)
                    CheinButton(CheinCopy(zh: "查看方案", en: "See the plans").text(lang)) { phase = "result" }
                        .padding(.horizontal, CheinSpace.side)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if phase == "error" {
                L08StateBox(
                    symbol: "exclamationmark.triangle",
                    title: CheinCopy(zh: "策划没有完成", en: "Planning didn't finish"),
                    detail: CheinCopy(zh: "网络不稳定，你的想法已保留，点重试再来一次", en: "Unstable connection — your idea is saved. Tap retry."),
                    primary: L08Strings.retry,
                    onPrimary: { phase = "generating" }
                )
            } else if phase == "result" {
                result
            } else {
                form
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinColor.ground)
        .sheet(isPresented: $showPublish) {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L08Text(copy: CheinCopy(zh: "发布模板", en: "Publish a template"), style: .title3, weight: .bold)
                CheinRow(CheinCopy(zh: "发布主题", en: "Publish theme").text(lang), subtitle: CheinCopy(zh: "用模板组织一条城市路线", en: "Use a template to build a city route").text(lang)) { showPublish = false; session.open("club-topic-detail") }
                CheinRow(CheinCopy(zh: "发布玩法模板", en: "Publish a game template").text(lang), subtitle: CheinCopy(zh: "设计谜题、任务和奖励", en: "Design puzzles, tasks, and rewards").text(lang)) { showPublish = false; session.open("publish-template") }
            }
            .padding(CheinSpace.side)
            .background(CheinColor.ground)
            .presentationDetents([.medium])
            .presentationDragIndicator(.visible)
        }
    }

    private var form: some View {
        let complete = !idea.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !count.trimmingCharacters(in: .whitespaces).isEmpty
        return ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                HStack {
                    CheinBackButton { session.back() }
                    L08Text(copy: CheinCopy(zh: "AI 策划", en: "AI planner"), style: .title3, weight: .bold)
                    Spacer()
                    CheinFormConfirm(isComplete: complete, missing: CheinCopy(zh: "先写下活动想法和预计人数", en: "Add the idea and how many people").text(lang)) { phase = "result" }
                }
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    L08Text(copy: CheinCopy(zh: "让 AI 帮你策划一场活动", en: "Let AI plan an event for you"), style: .title3, weight: .bold)
                    L08Text(copy: CheinCopy(zh: "说说想办什么样的活动，几个人、什么时候、什么氛围。会给你两份可以直接发布的方案。", en: "Say what you want to host, how many people, when, and the mood. You'll get two plans you can publish."), style: .subhead, color: CheinColor.textSecondary)
                }
                .padding(CheinSpace.side)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                L08Text(copy: CheinCopy(zh: "活动想法", en: "Event idea"), style: .subhead, weight: .semibold, color: CheinColor.textSecondary)
                TextEditor(text: $idea)
                    .font(.chein(.body))
                    .frame(minHeight: CheinSpace.rowHeight + CheinSpace.fieldHeight)
                    .padding(CheinSpace.side)
                    .scrollContentBackground(.hidden)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                L08Text(copy: CheinCopy(zh: "越具体，方案越贴合", en: "The more specific, the better the plan"), style: .footnote, color: CheinColor.textSecondary)
                L08Text(copy: CheinCopy(zh: "预计人数", en: "Expected people"), style: .subhead, weight: .semibold, color: CheinColor.textSecondary)
                CheinField("15", text: $count)
                CheinButton(CheinCopy(zh: "生成方案", en: "Generate plans").text(lang)) {
                    guard complete else { return }
                    phase = "result"
                }
            }
            .padding(CheinSpace.side)
        }
    }

    private var result: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L08Text(copy: CheinCopy(zh: "两份方案", en: "Two plans"), style: .title3, weight: .bold)
                plan(
                    CheinCopy(zh: "周五夜行 · 外滩到北外滩", en: "Friday night walk · the Bund to North Bund"),
                    [CheinCopy(zh: "周五 19:30", en: "Fri 19:30"), CheinCopy(zh: "2.5 小时", en: "2.5 hours"), CheinCopy(zh: "12–20 人", en: "12–20 people"), CheinCopy(zh: "¥0 起", en: "from ¥0")],
                    [
                        CheinCopy(zh: "老码头集合，发每人一张线索卡", en: "Meet at Old Dock — everyone gets a clue card"),
                        CheinCopy(zh: "沿中山东二路三站解谜，组队计分", en: "Three puzzle stops along E. Zhongshan Rd No.2, team scoring"),
                        CheinCopy(zh: "外白渡桥拍合照，盖俱乐部印章", en: "Group photo at Waibaidu Bridge, stamp the club seal"),
                        CheinCopy(zh: "北外滩收尾，最快小队得限定邮票", en: "Finish at North Bund — fastest team wins a limited stamp")
                    ]
                )
                plan(
                    CheinCopy(zh: "周末胶片散步 · 苏州河", en: "Weekend film walk · Suzhou Creek"),
                    [CheinCopy(zh: "周六 14:00", en: "Sat 14:00"), CheinCopy(zh: "3 小时", en: "3 hours"), CheinCopy(zh: "8–12 人", en: "8–12 people"), CheinCopy(zh: "¥39 含胶卷", en: "¥39 incl. film")],
                    [
                        CheinCopy(zh: "四行仓库集合，领一卷胶片", en: "Meet at Sihang Warehouse and pick up a roll of film"),
                        CheinCopy(zh: "沿河四个机位，每站拍 6 张", en: "Four spots along the creek, 6 shots each"),
                        CheinCopy(zh: "在合作咖啡店冲扫", en: "Develop and scan at a partner café"),
                        CheinCopy(zh: "帖文里发作品，评出本周封面", en: "Post your work — we pick this week's cover")
                    ]
                )
                CheinButton(CheinCopy(zh: "换个想法", en: "Try another idea").text(lang), kind: .secondary) { phase = "normal" }
            }
            .padding(CheinSpace.side)
        }
    }

    private func plan(_ title: CheinCopy, _ meta: [CheinCopy], _ steps: [CheinCopy]) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L08Text(copy: title, style: .title3, weight: .bold)
            L08Text(copy: CheinCopy(zh: meta.map(\.zh).joined(separator: " · "), en: meta.map(\.en).joined(separator: " · ")), style: .footnote, color: CheinColor.textSecondary)
            ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                L08Text(copy: CheinCopy(zh: "\(index + 1). \(step.zh)", en: "\(index + 1). \(step.en)"), style: .subhead, color: CheinColor.textSecondary)
            }
            HStack {
                CheinButton(CheinCopy(zh: "存草稿", en: "Save draft").text(lang), kind: .secondary) {
                    session.say(CheinCopy(zh: "已存为草稿", en: "Saved as draft"))
                }
                CheinButton(CheinCopy(zh: "用这份发布", en: "Publish this one").text(lang)) { showPublish = true }
            }
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
    }
}
