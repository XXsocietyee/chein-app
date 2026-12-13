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
            .buttonStyle(L08ClubFormsPressStyle())
            .foregroundStyle(CheinColor.textPrimary)
            if manage {
                HStack {
                    if person.role != "owner" {
                        Button { session.open("club-roles") } label: {
                            Text(CheinCopy(zh: "权限", en: "Permissions").text(lang)).frame(minHeight: CheinHit.minimum)
                        }
                        .buttonStyle(L08ClubFormsPressStyle())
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
                        .buttonStyle(L08ClubFormsPressStyle())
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
                        .buttonStyle(L08ClubFormsPressStyle())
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
                .buttonStyle(L08ClubFormsPressStyle())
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
                    .buttonStyle(L08ClubFormsPressStyle())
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
        .buttonStyle(L08ClubFormsPressStyle())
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
                                .buttonStyle(L08ClubFormsPressStyle())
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
                        .buttonStyle(L08ClubFormsPressStyle())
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
    @State private var loading: Set<String> = []
    @State private var failed: Set<String> = []
    @State private var failOnce = true
    @State private var refreshing: Bool
    @State private var stale: Bool
    @State private var search = false
    @State private var query = ""
    @State private var recovered = false
    @State private var token = UUID()

    init(state: String) {
        self.state = state
        _refreshing = State(initialValue: state == "refreshing")
        _stale = State(initialValue: state == "stale")
    }

    private var clubLine: CheinCopy {
        CheinCopy(zh: "\(L08Data.bund.name.zh) · 2 个团", en: "\(L08Data.bund.name.en) · 2 groups")
    }

    var body: some View {
        Group {
            if !recovered && state == "loading" {
                L08Scaffold(title: CheinCopy(zh: "报名名册", en: "Sign-up roster"), forceBack: true) { skeleton }
            } else if state == "no-permission" {
                L08Scaffold(title: CheinCopy(zh: "报名名册", en: "Sign-up roster"), forceBack: true) {
                    L08StateBox(
                        symbol: "lock",
                        title: CheinCopy(zh: "没有权限查看报名名册", en: "No permission to view the sign-up roster"),
                        detail: CheinCopy(zh: "仅主理人或管理员可查看报名名册", en: "Only the club manager or admins can view the sign-up roster"),
                        primary: L08Strings.back,
                        primaryBack: true
                    )
                }
            } else if !recovered && (state == "error" || state == "offline") {
                L08Scaffold(title: CheinCopy(zh: "报名名册", en: "Sign-up roster"), forceBack: true) {
                    L08StateBox(
                        symbol: state == "offline" ? "wifi.slash" : "exclamationmark.triangle",
                        title: state == "offline" ? CheinCopy(zh: "网络连接失败", en: "Network connection failed") : CheinCopy(zh: "报名名册加载失败", en: "Couldn't load sign-up roster"),
                        detail: L08ClubCopy.hiccup,
                        primary: CheinCopy(zh: "重新加载", en: "Reload"),
                        onPrimary: { recovered = true }
                    )
                }
            } else if state == "empty" {
                L08Scaffold(title: CheinCopy(zh: "报名名册", en: "Sign-up roster"), forceBack: true) {
                    L08StateBox(symbol: "flag", title: CheinCopy(zh: "还没有城市定向团", en: "No City Orienteering groups yet"), detail: L08Data.bund.name, primary: L08Strings.back, primaryBack: true)
                }
            } else {
                list
            }
        }
        .background(CheinColor.ground)
        .l08EdgeBack()
        .animation(CheinMotion.push, value: open)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                L08IconButton(symbol: "magnifyingglass", label: CheinCopy(zh: "搜索报名人", en: "Search registrants")) { search = true }
            }
        }
        .overlay {
            L08DragSheet(presented: search, full: true, onDismiss: { search = false }) {
                searchSheet
            }
        }
        .onAppear {
            guard refreshing else { return }
            let ticket = token
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(1600))
                guard ticket == token else { return }
                refreshing = false
            }
        }
        .onDisappear { token = UUID() }
    }

    private var skeleton: some View {
        VStack(spacing: CheinSpace.side) {
            ForEach(0..<3, id: \.self) { _ in
                RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous).fill(CheinColor.surface).frame(height: CheinSpace.rowHeight)
            }
        }
    }

    private var list: some View {
        L08Scaffold(title: CheinCopy(zh: "报名名册", en: "Sign-up roster"), forceBack: true) {
            L08Text(copy: clubLine, style: .subhead, color: CheinColor.textSecondary).padding(.horizontal, CheinSpace.side)
            if refreshing {
                HStack(spacing: CheinSpace.cardGap) {
                    ProgressView().tint(CheinColor.textSecondary)
                    L08Text(copy: CheinCopy(zh: "正在更新报名名册…", en: "Updating sign-up roster…"), style: .footnote, color: CheinColor.textSecondary)
                }
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinHit.minimum)
            }
            if stale {
                L08InlineNote(
                    title: CheinCopy(zh: "报名名册暂未更新", en: "Sign-up roster not updated yet"),
                    detail: CheinCopy(zh: "显示的是 3 分钟前的名册", en: "Showing the roster from 3 minutes ago"),
                    action: CheinCopy(zh: "重试更新", en: "Retry update")
                ) {
                    stale = false
                    session.say(CheinCopy(zh: "名册已更新", en: "Roster updated"))
                }
            }
            team(
                "t1",
                CheinCopy(zh: "外滩夜行档案", en: "Bund Night Walk archive"),
                CheinCopy(zh: "2026-08-09 · 已报名 6 人", en: "2026-08-09 · Signed up 6"),
                summary: CheinCopy(zh: "已支付 6 人 · 可退款 4 人 · 截止 08-09 18:00", en: "6 paid · 4 refundable · Deadline 08-09 18:00")
            )
            team(
                "t2",
                CheinCopy(zh: "寻宝猎人 · 豫园篇", en: "Treasure Hunter · Yu Garden edition"),
                CheinCopy(zh: "2026-12-14 · 已报名 12 人", en: "2026-12-14 · Signed up 12"),
                summary: CheinCopy(zh: "已支付 12 人 · 可退款 12 人", en: "12 paid · 12 refundable")
            )
        }
    }

    private func team(_ id: String, _ name: CheinCopy, _ meta: CheinCopy, summary: CheinCopy) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            Button {
                toggle(id)
            } label: {
                HStack(alignment: .center, spacing: CheinSpace.side) {
                    RoundedRectangle(cornerRadius: CheinRadius.s, style: .continuous)
                        .fill(CheinColor.secondaryFill)
                        .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                    VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                        L08Text(copy: name, style: .body, weight: .bold)
                        L08Text(copy: meta, style: .footnote, color: CheinColor.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.right")
                        .foregroundStyle(CheinColor.textTertiary)
                        .rotationEffect(.degrees(open.contains(id) ? 90 : 0))
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                }
                .frame(minHeight: CheinSpace.rowHeight)
            }
            .buttonStyle(L08ClubFormsPressStyle())
            .foregroundStyle(CheinColor.textPrimary)
            .accessibilityLabel(Text(CheinCopy(zh: "展开 \(name.zh) 报名详情", en: "Expand \(name.en) sign-up details").text(lang)))
            if open.contains(id) {
                if loading.contains(id) {
                    RoundedRectangle(cornerRadius: CheinRadius.s, style: .continuous).fill(CheinColor.secondaryFill).frame(height: CheinSpace.rowHeight)
                } else if failed.contains(id) {
                    L08InlineNote(title: CheinCopy(zh: "报名详情加载失败", en: "Couldn't load sign-up details"), action: L08Strings.retry) {
                        failed.remove(id)
                        reveal(id, fail: false)
                    }
                } else if id == "t2" {
                    L08Text(copy: summary, style: .footnote, color: CheinColor.textSecondary)
                    money(CheinCopy(zh: "12-14 14:00 场", en: "12-14 14:00"), received: "¥1,056.00", refunded: "¥0.00", net: "¥1,056.00", cancelled: false)
                    L08Text(copy: CheinCopy(zh: "该团暂无票种", en: "This group has no ticket types yet"), style: .footnote, color: CheinColor.textTertiary)
                        .frame(maxWidth: .infinity)
                } else {
                    L08Text(copy: summary, style: .footnote, color: CheinColor.textSecondary)
                    money(CheinCopy(zh: "08-09 19:00 场", en: "08-09 19:00"), received: "¥408.00", refunded: "¥68.00", net: "¥340.00", cancelled: false)
                    money(CheinCopy(zh: "08-10 20:00 场", en: "08-10 20:00"), received: "¥0.00", refunded: "¥0.00", net: "¥0.00", cancelled: true)
                    ticket(CheinCopy(zh: "单人票", en: "Solo ticket"), count: "5 / 20", rows: [
                        (CheinCopy(zh: "阿柚", en: "Ayou"), true),
                        (CheinCopy(zh: "Kiki", en: "Kiki"), true),
                        (CheinCopy(zh: "夜猫子", en: "Night owl"), false),
                        (CheinCopy(zh: "小满", en: "Xiao Man"), false),
                        (CheinCopy(zh: "城瘾玩家", en: "Chein player"), false)
                    ])
                    ticket(CheinCopy(zh: "成员票", en: "Member ticket"), count: "1 / 4", rows: [(CheinCopy(zh: "老周", en: "Lao Zhou"), true)])
                    ticket(CheinCopy(zh: "早鸟票", en: "Early bird ticket"), count: CheinCopy(zh: "0 人", en: "0 people").text(lang), rows: [])
                }
            }
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
    }

    private func toggle(_ id: String) {
        if open.contains(id) {
            open.remove(id)
            return
        }
        open.insert(id)
        let shouldFail = id == "t2" && failOnce
        if shouldFail { failOnce = false }
        reveal(id, fail: shouldFail)
    }

    private func reveal(_ id: String, fail: Bool) {
        loading.insert(id)
        let ticket = token
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(600))
            guard ticket == token else { return }
            loading.remove(id)
            if fail { failed.insert(id) }
        }
    }

    private func money(_ title: CheinCopy, received: String, refunded: String, net: String, cancelled: Bool) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            HStack {
                L08Text(copy: title, style: .body, weight: .semibold)
                if cancelled { L08Text(copy: CheinCopy(zh: "已取消", en: "Canceled"), style: .caption, color: CheinColor.textSecondary) }
            }
            L08WrapLayout(spacing: CheinSpace.side) {
                L08Text(copy: CheinCopy(zh: "实收 \(received)", en: "Received \(received)"), style: .footnote, color: CheinColor.textSecondary)
                L08Text(copy: CheinCopy(zh: "已退 \(refunded)", en: "Refunded \(refunded)"), style: .footnote, color: CheinColor.textSecondary)
                L08Text(copy: CheinCopy(zh: "实收减退款 \(net)", en: "Received minus refunds \(net)"), style: .footnote, color: CheinColor.textPrimary)
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.ground, in: CheinRadius.continuous(CheinRadius.s))
    }

    private func ticket(_ name: CheinCopy, count: String, rows: [(CheinCopy, Bool)]) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            HStack {
                L08Text(copy: name, style: .subhead, weight: .semibold)
                Spacer(minLength: CheinSpace.side)
                Text(count).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
            }
            if rows.isEmpty {
                L08Text(copy: CheinCopy(zh: "还没有人报名", en: "Nobody has signed up yet"), style: .footnote, color: CheinColor.textTertiary)
            }
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                HStack(spacing: CheinSpace.side) {
                    Button { session.open(CheinLink.to("club-checkin")) } label: {
                        Text(row.0.text(lang))
                            .font(.chein(.body))
                            .foregroundStyle(CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                    }
                    .buttonStyle(L08ClubFormsPressStyle())
                    .accessibilityLabel(Text(CheinCopy(zh: "查看 \(row.0.zh) 的报名与退款", en: "View \(row.0.en) sign-up and refund").text(lang)))
                    Button { session.open(CheinLink.to("club-checkin"), state: row.1 ? "normal" : "pending") } label: {
                        Text((row.1 ? CheinCopy(zh: "已核销", en: "Redeemed") : CheinCopy(zh: "待核销", en: "Awaiting redemption")).text(lang))
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(row.1 ? CheinColor.success : CheinColor.warning)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(L08ClubFormsPressStyle())
                    .accessibilityLabel(Text(CheinCopy(zh: "查看 \(row.0.zh) 的核销详情", en: "View \(row.0.en) redemption details").text(lang)))
                }
                .accessibilityIdentifier("reg-\(index)")
            }
        }
    }

    private var hits: [(CheinCopy, String)] {
        [
            (CheinCopy(zh: "阿柚", en: "Ayou"), "外滩夜行档案 · 单人票"),
            (CheinCopy(zh: "Kiki", en: "Kiki"), "外滩夜行档案 · 单人票"),
            (CheinCopy(zh: "夜猫子", en: "Night owl"), "外滩夜行档案 · 单人票")
        ]
    }

    private var searchSheet: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L08Text(copy: CheinCopy(zh: "搜索报名人", en: "Search registrants"), style: .title3, weight: .bold)
                L08Field(title: CheinCopy(zh: "昵称或手机号后四位", en: "Nickname or last 4 digits of phone number").text(lang), text: $query, limit: 20)
                L08Group {
                    ForEach(Array(hits.enumerated()), id: \.offset) { _, hit in
                        CheinRow(hit.0.text(lang), subtitle: CheinCopy(zh: "外滩夜行档案 · 单人票", en: "Bund Night Walk archive · Solo ticket").text(lang)) {
                            search = false
                            session.open(CheinLink.to("club-checkin"))
                        }
                    }
                }
            }
            .padding(CheinSpace.side)
        }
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
                    detail: CheinCopy(zh: "新的入会申请会出现在这里，也会在频道 #公告 提醒管理员", en: "New join requests appear here, and admins are alerted in #announcements")
                )
            } else {
                HStack(alignment: .center) {
                    L08Text(copy: CheinCopy(zh: "\(rows.count) 条待处理", en: "\(rows.count) pending"), style: .subhead, color: CheinColor.textSecondary)
                    Spacer(minLength: CheinSpace.side)
                    Button {
                        rows.removeAll()
                        phase = "all-done"
                        session.say(CheinCopy(zh: "已全部通过", en: "All approved"))
                    } label: {
                        Text(CheinCopy(zh: "全部通过", en: "Approve all").text(lang))
                            .font(.chein(.subhead, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(L08ClubFormsPressStyle())
                }
                .padding(.horizontal, CheinSpace.side)
                L08Group {
                    ForEach(rows) { row in
                        requestRow(row)
                    }
                }
                L08Foot(copy: CheinCopy(zh: "通过后对方会收到通知，并自动加入俱乐部频道。拒绝时可以选择理由。", en: "After approval they're notified and join the club channels automatically. When declining, you can choose a reason."))
            }
        }
        .background(CheinColor.ground)
        .l08EdgeBack()
        .animation(CheinMotion.push, value: rows.count)
        .overlay {
            L08PopMenu(presented: rejecting != nil, onDismiss: { rejecting = nil }) {
                rejectSheet(rejecting ?? L08JoinRequest.samples[0])
            }
        }
    }

    private func requestRow(_ row: L08JoinRequest) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            HStack(alignment: .top, spacing: CheinSpace.side) {
                Image(systemName: "person.crop.circle.fill")
                    .font(.chein(.title2))
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    L08Text(copy: CheinCopy(zh: "\(row.name.zh) \(row.when.zh)", en: "\(row.name.en) \(row.when.en)"), style: .body, weight: .semibold)
                    L08Text(copy: row.note.zh.isEmpty ? CheinCopy(zh: "没有留言", en: "No notes") : CheinCopy(zh: "“\(row.note.zh)”", en: "“\(row.note.en)”"), style: .subhead, color: CheinColor.textSecondary)
                    if !row.mutual.zh.isEmpty {
                        L08Text(copy: row.mutual, style: .caption, color: CheinColor.textTertiary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                VStack(spacing: CheinSpace.cardGap) {
                    Button {
                        rows.removeAll { $0.id == row.id }
                        if rows.isEmpty { phase = "all-done" }
                        rejecting = row
                    } label: {
                        Text(CheinCopy(zh: "拒绝", en: "Decline").text(lang))
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                            .padding(.horizontal, CheinSpace.side)
                            .background(CheinColor.secondaryFill, in: Capsule())
                    }
                    .buttonStyle(L08ClubFormsPressStyle())
                    .accessibilityLabel(Text(CheinCopy(zh: "拒绝 \(row.name.zh)", en: "Decline \(row.name.en)").text(lang)))
                    Button { approve(row) } label: {
                        Text(CheinCopy(zh: "通过", en: "Approved").text(lang))
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinColor.primaryText)
                            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                            .padding(.horizontal, CheinSpace.side)
                            .background(CheinColor.primaryFill, in: Capsule())
                    }
                    .buttonStyle(L08ClubFormsPressStyle())
                    .accessibilityLabel(Text(CheinCopy(zh: "通过 \(row.name.zh)", en: "Approve \(row.name.en)").text(lang)))
                }
            }
        }
        .padding(CheinSpace.side)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(CheinCopy(zh: "\(row.name.zh) 的入会申请", en: "\(row.name.en) join request").text(lang)))
    }

    private func rejectSheet(_ row: L08JoinRequest) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L08Text(copy: CheinCopy(zh: "拒绝理由（会告诉对方）", en: "Decline reason (shared with them)"), style: .title3, weight: .bold)
                ForEach(reasons, id: \.zh) { reason in
                    Button {
                        finishReject()
                    } label: {
                        L08Text(copy: reason, style: .body, weight: .semibold)
                            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                            .padding(.horizontal, CheinSpace.side)
                            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                    }
                    .buttonStyle(L08ClubFormsPressStyle())
                }
                L08ReadyButton(title: L08Strings.cancel, kind: .secondary) { rejecting = nil }
            }
            .padding(CheinSpace.side)
        }
        .background(CheinColor.ground)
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

    private func finishReject() {
        rejecting = nil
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
        L08JoinRequest(id: "r1", name: CheinCopy(zh: "小满", en: "Xiao Man"), when: CheinCopy(zh: "10 分钟前", en: "10 min ago"), note: CheinCopy(zh: "想拍外滩夜景，周五晚上都有空", en: "Want to shoot the Bund at night. Free every Friday evening."), mutual: CheinCopy(zh: "阿柚 等 2 位成员是好友", en: "A-You and 2 other members are friends")),
        L08JoinRequest(id: "r2", name: CheinCopy(zh: "Kiki", en: "Kiki"), when: CheinCopy(zh: "1 小时前", en: "1h ago"), note: CheinCopy(zh: "苏州河摄影社的，想一起走夜行线", en: "From the Suzhou Creek photo club, wants to join the night walk"), mutual: CheinCopy(zh: "", en: "")),
        L08JoinRequest(id: "r3", name: CheinCopy(zh: "阿北", en: "A-Bei"), when: CheinCopy(zh: "昨天", en: "Yesterday"), note: CheinCopy(zh: "", en: ""), mutual: CheinCopy(zh: "杭州 · 第一次来上海", en: "Hangzhou · First time in Shanghai"))
    ]
}

struct ClubRolesPage: View {
    @EnvironmentObject private var session: L08Session
    @Environment(\.cheinLang) private var lang
    let state: String
    @State private var member = ""
    @State private var memberLabel = CheinCopy(zh: "", en: "")
    @State private var role = ""
    @State private var summary = CheinCopy(zh: "", en: "")
    @State private var phoneVisible = false
    @State private var assigned: [(CheinCopy, CheinCopy)]
    @State private var picking: String?
    @State private var heldPick = "member"
    @State private var pop: L08Dialog?
    @State private var share = false
    @State private var memberQuery = ""
    @State private var recovered = false
    @State private var assigning = false
    @State private var token = UUID()

    init(state: String) {
        self.state = state
        if state == "event-scope" {
            _assigned = State(initialValue: [(CheinCopy(zh: "Kiki", en: "Kiki"), CheinCopy(zh: "活动领队", en: "Event leader"))])
        } else {
            _assigned = State(initialValue: [
                (CheinCopy(zh: "老周", en: "Lao Zhou"), CheinCopy(zh: "俱乐部运营", en: "Club operations")),
                (CheinCopy(zh: "小满", en: "Xiao Man"), CheinCopy(zh: "联合主理人", en: "Co-manager"))
            ])
        }
    }

    private var eventScope: Bool { state == "event-scope" }
    var body: some View {
        Group {
            if !recovered && state == "loading" {
                L08Scaffold(title: CheinCopy(zh: "角色与权限", en: "Roles and permissions"), forceBack: true) {
                    RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous).fill(CheinColor.surface).frame(height: CheinSpace.rowHeight)
                }
            } else if state == "expired" {
                L08Scaffold(title: CheinCopy(zh: "角色与权限", en: "Roles and permissions"), forceBack: true) {
                    L08StateBox(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "链接已失效", en: "Link has expired"), primary: L08Strings.back, primaryBack: true)
                }
            } else if state == "no-permission" {
                L08Scaffold(title: CheinCopy(zh: "角色与权限", en: "Roles and permissions"), forceBack: true) {
                    L08StateBox(symbol: "lock", title: CheinCopy(zh: "当前身份不能管理角色", en: "Your current role can't manage roles"), primary: L08Strings.back, primaryBack: true)
                }
            } else if !recovered && (state == "offline" || state == "error") {
                L08Scaffold(title: CheinCopy(zh: "角色与权限", en: "Roles and permissions"), forceBack: true) {
                    L08StateBox(
                        symbol: state == "offline" ? "wifi.slash" : "exclamationmark.triangle",
                        title: state == "offline" ? CheinCopy(zh: "网络连接失败", en: "Network connection failed") : CheinCopy(zh: "角色管理暂时不可用", en: "Role management is unavailable right now"),
                        detail: state == "offline" ? CheinCopy(zh: "检查网络后重试", en: "Check your network and retry") : CheinCopy(zh: "服务暂时不可用", en: "Service temporarily unavailable"),
                        primary: CheinCopy(zh: "重新加载", en: "Reload"),
                        onPrimary: { recovered = true }
                    )
                }
            } else if state == "empty" {
                L08Scaffold(title: CheinCopy(zh: "角色与权限", en: "Roles and permissions"), forceBack: true) {
                    L08StateBox(
                        symbol: "person.3",
                        title: CheinCopy(zh: "暂无成员", en: "No members yet"),
                        detail: CheinCopy(zh: "有成员加入后才能分配角色", en: "Roles can be assigned once members join"),
                        primary: CheinCopy(zh: "邀请成员", en: "Invite members"),
                        onPrimary: { share = true }
                    )
                }
            } else {
                form
            }
        }
        .background(CheinColor.ground)
        .onDisappear { token = UUID() }
        .l08EdgeBack()
        .l08Pop($pop)
        .onChange(of: picking) { _, next in
            if let next { heldPick = next }
        }
        .overlay {
            L08DragSheet(presented: picking != nil, full: heldPick == "member", onDismiss: { picking = nil }) {
                picker(heldPick)
            }
        }
        .overlay {
            L08DragSheet(presented: share, onDismiss: { share = false }) {
                shareSheet
            }
        }
    }

    private var form: some View {
        L08Scaffold(title: CheinCopy(zh: "角色与权限", en: "Roles and permissions"), forceBack: true) {
            if eventScope {
                L08Text(copy: CheinCopy(zh: "外滩夜行档案 · 12月12日 19:30 场", en: "Bund Night Walk archive · Dec 12 19:30 session"), style: .subhead, color: CheinColor.textSecondary)
                    .padding(.horizontal, CheinSpace.side)
            }
            L08SectionTitle(copy: CheinCopy(zh: "当前委派", en: "Current assignment"))
            L08Group {
                HStack(spacing: CheinSpace.side) {
                    Image(systemName: "person.crop.circle.fill")
                        .font(.chein(.title2))
                        .foregroundStyle(CheinColor.textSecondary)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    VStack(alignment: .leading, spacing: 0) {
                        L08Text(copy: CheinCopy(zh: "阿柚", en: "Ayou"), style: .body, weight: .semibold)
                        L08Text(copy: CheinCopy(zh: "主理人", en: "Host"), style: .footnote, color: CheinColor.textSecondary)
                    }
                    Spacer(minLength: CheinSpace.side)
                }
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinSpace.rowHeight)
                ForEach(Array(assigned.enumerated()), id: \.offset) { index, item in
                    HStack(alignment: .center, spacing: CheinSpace.side) {
                        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                            L08Text(copy: item.0, style: .body, weight: .semibold)
                            L08Text(copy: item.1, style: .footnote, color: CheinColor.textSecondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        Button {
                            pop = L08Dialog(
                                title: CheinCopy(zh: "撤销 \(item.0.zh) 的 \(item.1.zh)？", en: "Undo \(item.0.en)'s \(item.1.en)?"),
                                message: CheinCopy(zh: "撤销后对方立刻失去这个角色的权限", en: "Once revoked, they immediately lose this role's permissions"),
                                confirmTitle: CheinCopy(zh: "撤销", en: "Undo"),
                                cancelTitle: L08Strings.cancel,
                                destructive: true,
                                onConfirm: {
                                    assigned.remove(at: index)
                                    session.say(CheinCopy(zh: "已撤销", en: "Revoked"))
                                }
                            )
                        } label: {
                            Text(CheinCopy(zh: "撤销", en: "Undo").text(lang))
                                .font(.chein(.footnote, weight: .semibold))
                                .foregroundStyle(CheinColor.destructive)
                                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                        }
                        .buttonStyle(L08ClubFormsPressStyle())
                        .accessibilityLabel(Text(CheinCopy(zh: "撤销 \(item.0.zh) 的 \(item.1.zh)", en: "Undo \(item.0.en)'s \(item.1.en)").text(lang)))
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
            }
            L08SectionTitle(copy: CheinCopy(zh: "分配固定角色", en: "Assign fixed roles"))
            L08Group {
                CheinRow(CheinCopy(zh: "选择成员", en: "Choose members").text(lang), value: member.isEmpty ? CheinCopy(zh: "未选择", en: "Not selected").text(lang) : memberLabel.text(lang)) { picking = "member" }
                CheinRow(
                    CheinCopy(zh: "角色", en: "Role").text(lang),
                    subtitle: summary.zh.isEmpty ? nil : summary.text(lang),
                    value: role.isEmpty ? CheinCopy(zh: "未选择", en: "Not selected").text(lang) : roleTitle(role).text(lang)
                ) { picking = "role" }
                if role == "EVENT_CHECKIN" {
                    Toggle(isOn: $phoneVisible) {
                        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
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
                : CheinCopy(zh: "活动与现场权限按场次单独委派：在「项目 › 场次工具」里分配。", en: "Event and on-site permissions are assigned per session in \"Project > Session tools.\""))
            L08ReadyButton(title: CheinCopy(zh: "分配", en: "Assign"), busy: assigning) { assign() }
                .padding(.horizontal, CheinSpace.side)
        }
    }

    private func assign() {
        if assigning { return }
        if member.isEmpty {
            session.say(CheinCopy(zh: "先选择成员", en: "Select members first"))
            return
        }
        if role.isEmpty {
            session.say(CheinCopy(zh: "先选择角色", en: "Select a role first"))
            return
        }
        assigning = true
        let label = memberLabel
        let title = roleTitle(role)
        let ticket = token
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(800))
            guard ticket == token else { return }
            assigning = false
            assigned.append((label, title))
            session.say(CheinCopy(zh: "已分配：\(label.zh) · \(title.zh)", en: "Assigned: \(label.en) · \(title.en)"))
            member = ""
            memberLabel = CheinCopy(zh: "", en: "")
            role = ""
            summary = CheinCopy(zh: "", en: "")
            phoneVisible = false
        }
    }

    private func roleTitle(_ raw: String) -> CheinCopy {
        switch raw {
        case "联合主理人", "CLUB_CO_OWNER": return CheinCopy(zh: "联合主理人", en: "Co-manager")
        case "俱乐部运营", "CLUB_OPERATOR": return CheinCopy(zh: "俱乐部运营", en: "Club operations")
        case "活动领队", "EVENT_LEAD": return CheinCopy(zh: "活动领队", en: "Event leader")
        default: return CheinCopy(zh: "活动核销员", en: "Event redeemer")
        }
    }

    private var roleChoices: [(String, CheinCopy, CheinCopy)] {
        eventScope
            ? [
                ("EVENT_LEAD", CheinCopy(zh: "活动领队", en: "Event leader"), CheinCopy(zh: "仅负责当前场次的现场执行与核销", en: "Handles on-site execution and redemption for the current session only")),
                ("EVENT_CHECKIN", CheinCopy(zh: "活动核销员", en: "Event redeemer"), CheinCopy(zh: "仅负责当前场次核销，不获得成员或财务权限", en: "Handles redemption for the current session only; no member or finance permissions"))
            ]
            : [
                ("CLUB_CO_OWNER", CheinCopy(zh: "联合主理人", en: "Co-manager"), CheinCopy(zh: "可维护俱乐部资料、成员与活动；不能分配角色", en: "Can maintain club info, members, and events. Can't assign roles.")),
                ("CLUB_OPERATOR", CheinCopy(zh: "俱乐部运营", en: "Club operations"), CheinCopy(zh: "可管理内容、入会审核与成员通知；活动与现场权限按场次单独委派", en: "Can manage content, join approvals, and member notices. Event and on-site permissions are delegated per session."))
            ]
    }

    private var roster: [L08Person] {
        [
            L08Person(id: "m2", name: CheinCopy(zh: "老周", en: "Lao Zhou"), role: "admin", level: 4, joined: CheinCopy(zh: "加入 2026-03-02", en: "Joined 2026-03-02")),
            L08Person(id: "m3", name: CheinCopy(zh: "小满", en: "Xiao Man"), role: "member", level: 3, joined: CheinCopy(zh: "加入 2026-05-18", en: "Joined 2026-05-18")),
            L08Person(id: "m4", name: CheinCopy(zh: "Kiki", en: "Kiki"), role: "member", level: 2, joined: CheinCopy(zh: "加入 2026-08-09", en: "Joined 2026-08-09")),
            L08Person(id: "m5", name: CheinCopy(zh: "夜猫子", en: "Night owl"), role: "member", level: 1, joined: CheinCopy(zh: "加入 2026-11-30", en: "Joined 2026-11-30")),
            L08Person(id: "m6", name: CheinCopy(zh: "城瘾玩家", en: "Chein player"), role: "member", level: 0, joined: CheinCopy(zh: "加入 2026-12-08", en: "Joined 2026-12-08"))
        ]
    }

    private func picker(_ kind: String) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                if kind == "member" {
                    L08Text(copy: CheinCopy(zh: "选择成员", en: "Choose members"), style: .title3, weight: .bold)
                    L08Field(title: CheinCopy(zh: "搜索成员", en: "Search members").text(lang), text: $memberQuery)
                    ForEach(roster.filter { person in
                        memberQuery.isEmpty || person.name.zh.contains(memberQuery) || person.name.en.localizedCaseInsensitiveContains(memberQuery)
                    }) { person in
                        Button {
                            member = person.id
                            memberLabel = person.name
                            picking = nil
                        } label: {
                            HStack {
                                L08Text(copy: person.name, style: .body, weight: .semibold)
                                Spacer(minLength: CheinSpace.side)
                                L08Text(copy: person.joined, style: .footnote, color: CheinColor.textSecondary)
                                if member == person.id { Image(systemName: "checkmark").foregroundStyle(CheinColor.textPrimary) }
                            }
                            .frame(minHeight: CheinHit.minimum)
                        }
                        .buttonStyle(L08ClubFormsPressStyle())
                        .accessibilityLabel(Text(CheinCopy(zh: "选择成员 \(person.name.zh)", en: "Choose member \(person.name.en)").text(lang)))
                    }
                } else {
                    L08Text(copy: CheinCopy(zh: "选择角色", en: "Choose a role"), style: .title3, weight: .bold)
                    ForEach(roleChoices, id: \.0) { item in
                        Button {
                            role = item.0
                            summary = item.2
                            if item.0 != "EVENT_CHECKIN" { phoneVisible = false }
                            picking = nil
                        } label: {
                            HStack(alignment: .top) {
                                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                                    L08Text(copy: item.1, style: .body, weight: .semibold)
                                    L08Text(copy: item.2, style: .footnote, color: CheinColor.textSecondary)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                if role == item.0 { Image(systemName: "checkmark").frame(width: CheinHit.minimum, height: CheinHit.minimum) }
                            }
                            .frame(minHeight: CheinHit.minimum)
                        }
                        .buttonStyle(L08ClubFormsPressStyle())
                        .foregroundStyle(CheinColor.textPrimary)
                        .accessibilityLabel(Text(CheinCopy(zh: "选择角色 \(item.1.zh)", en: "Choose role \(item.1.en)").text(lang)))
                    }
                }
            }
            .padding(CheinSpace.side)
        }
        .background(CheinColor.ground)
    }

    private var shareSheet: some View {
        let items: [(CheinCopy, String, CheinCopy)] = [
            (CheinCopy(zh: "微信好友", en: "WeChat friends"), "message", CheinCopy(zh: "已发送给微信好友", en: "Sent to WeChat friend")),
            (CheinCopy(zh: "朋友圈", en: "Moments"), "sparkles", CheinCopy(zh: "已分享到朋友圈", en: "Shared to Moments")),
            (CheinCopy(zh: "复制链接", en: "Copy link"), "link", CheinCopy(zh: "已复制链接", en: "Link copied")),
            (CheinCopy(zh: "生成海报", en: "Create poster"), "photo", CheinCopy(zh: "海报已生成，长按可保存", en: "Poster is ready. Press and hold to save")),
            (CheinCopy(zh: "保存图片", en: "Save image"), "square.and.arrow.down", CheinCopy(zh: "已保存到相册", en: "Saved to Photos"))
        ]
        return ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L08Text(copy: CheinCopy(zh: "分享", en: "Share"), style: .title3, weight: .bold)
                ForEach(items, id: \.0.zh) { item in
                    Button {
                        share = false
                        session.say(item.2)
                    } label: {
                        HStack(spacing: CheinSpace.side) {
                            Image(systemName: item.1)
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            L08Text(copy: item.0, style: .body, weight: .semibold)
                            Spacer(minLength: 0)
                        }
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                    }
                    .buttonStyle(L08ClubFormsPressStyle())
                    .foregroundStyle(CheinColor.textPrimary)
                }
            }
            .padding(CheinSpace.side)
        }
        .background(CheinColor.ground)
    }
}

enum L08GroupSession {
    static var name = CheinCopy(zh: "08-09 外滩夜行 · 19:00 场", en: "08-09 Bund Night Walk · 19:00")
}

struct ClubGroupCodePage: View {
    @EnvironmentObject private var session: L08Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.l08Root) private var isRoot
    let state: String
    @State private var phase: String
    @State private var code = "186420"
    @State private var left = 30
    @State private var token = UUID()
    @State private var pop: L08Dialog?

    init(state: String) {
        self.state = state
        _phase = State(initialValue: state)
    }

    private let sessions: [CheinCopy] = [
        CheinCopy(zh: "08-09 外滩夜行 · 19:00 场", en: "08-09 Bund Night Walk · 19:00"),
        CheinCopy(zh: "08-10 外滩夜行 · 20:00 场", en: "08-10 Bund Night Walk · 20:00")
    ]

    var body: some View {
        Group {
            switch phase {
            case "empty":
                L08Scaffold(title: CheinCopy(zh: "选择场次", en: "Choose a session"), forceBack: true) {
                    L08StateBox(
                        symbol: "calendar",
                        title: CheinCopy(zh: "暂无可带队的场次", en: "No sessions available to lead"),
                        detail: CheinCopy(zh: "在俱乐部管理里发布主题、开一场后再来", en: "Publish a theme in club management and host a session first, then come back")
                    )
                }
            case "invalid":
                L08Scaffold(title: CheinCopy(zh: "团核销码", en: "Group redemption code"), forceBack: true) {
                    L08StateBox(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "缺少路线或场次信息", en: "Route or session info is missing"))
                    L08Group {
                        CheinRow(CheinCopy(zh: "进入俱乐部管理", en: "Open club management").text(lang)) {
                            session.open(CheinLink.to("club-detail"), state: "owner")
                        }
                    }
                }
            case "no-permission":
                L08Scaffold(title: CheinCopy(zh: "团核销码", en: "Group redemption code"), forceBack: true) {
                    L08StateBox(
                        symbol: "lock",
                        title: CheinCopy(zh: "当前身份不能出码", en: "Your current role can't issue codes"),
                        primary: CheinCopy(zh: "进入俱乐部管理", en: "Open club management"),
                        onPrimary: { session.open(CheinLink.to("club-detail"), state: "owner") }
                    )
                }
            case "normal":
                L08Scaffold(title: CheinCopy(zh: "选择场次", en: "Choose a session"), forceBack: true) {
                    L08Group {
                        ForEach(sessions, id: \.zh) { item in
                            CheinRow(item.text(lang)) {
                                L08GroupSession.name = item
                                session.back()
                                session.open(CheinLink.to("club-group-code"), state: "ready")
                            }
                        }
                    }
                }
            default:
                ready
            }
        }
        .background(CheinColor.ground)
        .l08EdgeBack()
        .l08Pop($pop)
        .animation(CheinMotion.glass, value: phase)
        .task(id: phase) {
            guard phase == "ready" else { return }
            let ticket = token
            while !Task.isCancelled && ticket == token && phase == "ready" {
                try? await Task.sleep(for: .seconds(1))
                guard ticket == token, phase == "ready" else { return }
                left -= 1
                if left <= 0 { refresh() }
            }
        }
        .onDisappear { token = UUID() }
    }

    private var ready: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                HStack {
                    if phase == "ready" || phase == "loading" || phase == "error" || !isRoot {
                        CheinGlassClose { session.back() }
                    }
                    L08Text(copy: CheinCopy(zh: "活动核验团码", en: "Event group code verification"), style: .largeTitle, weight: .bold)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.horizontal, CheinSpace.side)
                VStack(alignment: .center, spacing: CheinSpace.cardGap) {
                    L08Text(copy: CheinCopy(zh: "\(L08GroupSession.name.zh) · 团核销码", en: "\(L08GroupSession.name.en) · Group redemption code"), style: .title3, weight: .bold)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    L08Text(copy: CheinCopy(zh: "合作商家扫码登记", en: "Partner merchants scan to register"), style: .footnote, color: CheinColor.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if phase == "loading" {
                        RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
                            .fill(CheinColor.secondaryFill)
                            .frame(width: CheinSpace.rowHeight * 3, height: CheinSpace.rowHeight * 3)
                    } else if phase == "error" {
                        VStack(spacing: CheinSpace.side) {
                            Image(systemName: "exclamationmark.triangle").font(.chein(.title2)).foregroundStyle(CheinColor.warning)
                            L08Text(copy: CheinCopy(zh: "出码失败", en: "Couldn't generate code"), style: .body, weight: .semibold)
                            L08ReadyButton(title: L08Strings.retry, kind: .secondary) { phase = "ready" }
                        }
                        .frame(minHeight: CheinSpace.rowHeight * 3)
                    } else {
                        Image(systemName: "qrcode")
                            .resizable()
                            .scaledToFit()
                            .padding(CheinSpace.side)
                            .frame(width: CheinSpace.rowHeight * 3, height: CheinSpace.rowHeight * 3)
                            .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.m))
                            .foregroundStyle(CheinColor.primaryText)
                            .accessibilityLabel(Text(CheinCopy(zh: "团核销码", en: "Group redemption code").text(lang)))
                        Text(code)
                            .font(.chein(.title2, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .tracking(CheinRadius.xs / 2)
                        L08Text(copy: CheinCopy(zh: "\(left)s 后自动刷新", en: "\(left) s Auto-refreshes in"), style: .footnote, color: CheinColor.textSecondary)
                    }
                }
                .padding(CheinSpace.side)
                .frame(maxWidth: .infinity)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                .padding(.horizontal, CheinSpace.side)
                if phase == "ready" {
                    HStack(spacing: CheinSpace.side) {
                        L08ReadyButton(title: CheinCopy(zh: "保存到相册", en: "Save to Photos"), kind: .secondary) {
                            pop = L08Dialog(
                                title: CheinCopy(zh: "保存到相册？", en: "Save to Photos?"),
                                message: CheinCopy(zh: "城瘾想把团核销码保存为图片", en: "Chein wants to save the group redemption code as an image"),
                                confirmTitle: CheinCopy(zh: "保存", en: "Save"),
                                cancelTitle: L08Strings.cancel,
                                destructive: false,
                                onConfirm: { session.say(CheinCopy(zh: "已保存到相册", en: "Saved to Photos")) }
                            )
                        }
                        L08ReadyButton(title: CheinCopy(zh: "刷新", en: "Refresh"), kind: .secondary) { refresh() }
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
    @State private var pop: L08Dialog?
    @State private var previewFail = true
    @State private var previewing = false
    @State private var previewToken = UUID()
    @State private var previewNote: CheinCopy?
    @State private var delivered = 0
    @State private var failedCount = 0
    @State private var deliveryStatus: CheinCopy?
    @State private var token = UUID()
    @State private var recovered = false
    @State private var localized = false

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
        let blocked = ["loading", "error", "offline", "no-permission"].contains(state)
        let filled = state != "normal" && !blocked
        _titleText = State(initialValue: filled ? "周五集合点改到老码头东门" : "")
        _bodyText = State(initialValue: filled ? "本周五 19:30 老码头东门集合，记得带充电宝和一件外套，江边风大。" : "")
        _previewed = State(initialValue: filled)
        _phase = State(initialValue: state)
    }

    private var count: Int { audiences[audience].2 }
    private var canSend: Bool { previewed && count > 0 }

    var body: some View {
        Group {
            if !recovered && state == "loading" {
                L08Scaffold(title: CheinCopy(zh: "群发通知", en: "Broadcast notification"), forceBack: true) {
                    RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous).fill(CheinColor.surface).frame(height: CheinSpace.rowHeight)
                }
            } else if state == "no-permission" {
                L08Scaffold(title: CheinCopy(zh: "群发通知", en: "Broadcast notification"), forceBack: true) {
                    L08StateBox(symbol: "lock", title: CheinCopy(zh: "当前身份不能发通知", en: "Your current role can't send notices"), primary: L08Strings.back, primaryBack: true)
                }
            } else if !recovered && (state == "offline" || state == "error") {
                L08Scaffold(title: CheinCopy(zh: "群发通知", en: "Broadcast notification"), forceBack: true) {
                    L08StateBox(
                        symbol: state == "offline" ? "wifi.slash" : "exclamationmark.triangle",
                        title: state == "offline" ? CheinCopy(zh: "网络连接失败", en: "Network connection failed") : CheinCopy(zh: "通知工具暂时不可用", en: "Notification tool unavailable right now"),
                        detail: state == "offline" ? CheinCopy(zh: "检查网络后重试", en: "Check your network and retry") : CheinCopy(zh: "服务暂时不可用", en: "Service temporarily unavailable"),
                        primary: CheinCopy(zh: "重新加载", en: "Reload"),
                        onPrimary: { recovered = true }
                    )
                }
            } else if state == "normal" || state == "previewed" || state == "sending" || state == "delivered" || state == "partial-failed" {
                form
            }
        }
        .background(CheinColor.ground)
        .onAppear {
            localize()
            if state == "previewed" {
                previewed = true
            }
            if state == "sending" || state == "delivered" || state == "partial-failed" {
                beginDelivery(fail: state == "partial-failed", announce: false)
            }
        }
        .onDisappear {
            token = UUID()
            session.toast = nil
        }
        .l08EdgeBack()
        .l08Pop($pop)
        .animation(CheinMotion.push, value: phase)
    }

    private var form: some View {
        L08Scaffold(title: CheinCopy(zh: "群发通知", en: "Broadcast notification"), forceBack: true) {
            L08SectionTitle(copy: CheinCopy(zh: "选择受众", en: "Choose an audience"))
            L08WrapLayout(spacing: CheinSpace.cardGap) {
                ForEach(Array(audiences.enumerated()), id: \.offset) { index, item in
                    if item.1 {
                        Button {
                            session.say(CheinCopy(zh: "仅在场次通知里可选", en: "Selectable only in session notices"))
                        } label: {
                            Text(item.0.text(lang))
                                .font(.chein(.footnote, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.horizontal, CheinSpace.side)
                                .frame(minHeight: CheinHit.minimum)
                                .background(CheinColor.secondaryFill, in: Capsule())
                                .opacity(0.35)
                        }
                        .buttonStyle(L08ClubFormsPressStyle())
                    } else {
                        CheinChip(item.0.text(lang), isOn: audience == index) {
                            audience = index
                            invalidatePreview()
                        }
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
            L08Foot(copy: CheinCopy(zh: "「本场」三类受众只在场次工具里发通知时可选", en: "\"This session\": the three audience types are only selectable when sending notices from session tools"))
            L08SectionTitle(copy: CheinCopy(zh: "内容", en: "Content"))
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L08Text(copy: CheinCopy(zh: "标题", en: "Title"), style: .footnote, weight: .medium, color: CheinColor.textSecondary)
                L08Field(title: CheinCopy(zh: "例如：周六集合提醒", en: "e.g. Saturday meetup reminder").text(lang), text: $titleText, limit: 90)
                    .onChange(of: titleText) { old, newValue in
                        if old == "周五集合点改到老码头东门" && newValue.hasPrefix("Friday meeting point") { return }
                        titleError = ""
                        invalidatePreview()
                    }
                HStack {
                    if !titleError.isEmpty {
                        L08Text(copy: CheinCopy(zh: titleError, en: "Title must be 1-80 characters"), style: .footnote, color: CheinColor.destructive)
                    }
                    Spacer(minLength: CheinSpace.side)
                    L08Text(copy: CheinCopy(zh: "\(titleText.count)/80", en: "\(titleText.count)/80"), style: .caption, color: titleError.isEmpty ? CheinColor.textTertiary : CheinColor.destructive)
                }
                L08Text(copy: CheinCopy(zh: "内容", en: "Content"), style: .footnote, weight: .medium, color: CheinColor.textSecondary)
                L08Area(title: CheinCopy(zh: "写清集合时间、地点与需要准备的物品", en: "Specify the meeting time, place, and what to bring").text(lang), text: $bodyText, limit: 1100)
                    .onChange(of: bodyText) { old, newValue in
                        if old == "本周五 19:30 老码头东门集合，记得带充电宝和一件外套，江边风大。" && newValue.hasPrefix("This Friday") { return }
                        bodyError = ""
                        invalidatePreview()
                    }
                HStack {
                    if !bodyError.isEmpty {
                        L08Text(copy: CheinCopy(zh: bodyError, en: "Content must be 1–1000 characters"), style: .footnote, color: CheinColor.destructive)
                    }
                    Spacer(minLength: CheinSpace.side)
                    L08Text(copy: CheinCopy(zh: "\(bodyText.count)/1000", en: "\(bodyText.count)/1000"), style: .caption, color: bodyError.isEmpty ? CheinColor.textTertiary : CheinColor.destructive)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            L08ReadyButton(title: CheinCopy(zh: "预览受众", en: "Preview audience"), busy: previewing, kind: .secondary) { preview() }
                .padding(.horizontal, CheinSpace.side)
            if previewing {
                L08Group {
                    HStack(spacing: CheinSpace.side) {
                        RoundedRectangle(cornerRadius: CheinRadius.s, style: .continuous)
                            .fill(CheinColor.surface)
                            .frame(width: CheinSpace.rowHeight * 2, height: CheinSpace.side)
                        Spacer(minLength: CheinSpace.side)
                        RoundedRectangle(cornerRadius: CheinRadius.s, style: .continuous)
                            .fill(CheinColor.surface)
                            .frame(width: CheinSpace.rowHeight, height: CheinSpace.side)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinSpace.rowHeight)
                }
            }
            if let previewNote {
                L08InlineNote(title: CheinCopy(zh: "受众预览失败", en: "Audience preview failed"), detail: previewNote, action: L08Strings.retry, onAction: preview)
            }
            if previewed {
                previewCard
            }
            if deliveryStatus != nil {
                delivery
            }
            L08ReadyButton(title: CheinCopy(zh: "发送站内通知", en: "Send in-app notice"), ready: canSend) { send() }
                .padding(.horizontal, CheinSpace.side)
            L08Foot(copy: CheinCopy(zh: "站内通知会出现在成员的消息中心；不会发微信订阅消息", en: "In-app notifications appear in members’ message center; no WeChat subscription messages are sent"))
        }
    }

    private var previewCard: some View {
        L08Group {
            HStack(alignment: .firstTextBaseline) {
                L08Text(copy: count == 0 ? CheinCopy(zh: "0 人", en: "0 people") : audiences[audience].0)
                Spacer(minLength: CheinSpace.side)
                L08Text(copy: count == 0 ? CheinCopy(zh: "该分群暂无成员", en: "This segment has no members yet") : CheinCopy(zh: "\(count) 人", en: "\(count) people"), weight: .bold)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinSpace.rowHeight)
            if count > 0 {
                HStack(spacing: CheinSpace.cardGap) {
                    ForEach(0..<min(count, 6), id: \.self) { _ in
                        Image(systemName: "person.crop.circle.fill")
                            .font(.chein(.title3))
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinSpace.side)
            }
        }
    }

    private var delivery: some View {
        let total = count
        let pending = max(0, total - delivered - failedCount)
        return VStack(alignment: .leading, spacing: CheinSpace.side) {
            L08SectionTitle(copy: CheinCopy(zh: "投递状态", en: "Delivery status"))
            L08Group {
                metric(CheinCopy(zh: "状态", en: "Status"), deliveryStatus ?? CheinCopy(zh: "投递中", en: "Delivering"))
                metric(CheinCopy(zh: "总人数", en: "Total people"), CheinCopy(zh: "\(total) 人", en: "\(total) people"))
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(CheinColor.secondaryFill)
                    Capsule()
                        .fill(CheinColor.success)
                        .frame(width: total == 0 ? geo.size.width : geo.size.width * CGFloat(delivered) / CGFloat(max(total, 1)))
                }
            }
            .frame(height: CheinRadius.xs)
            .padding(.horizontal, CheinSpace.side)
            HStack(alignment: .top, spacing: CheinSpace.cardGap) {
                stat(CheinCopy(zh: "\(delivered)", en: "\(delivered)"), CheinCopy(zh: "已送达站内", en: "Delivered in app"), CheinColor.textPrimary)
                stat(CheinCopy(zh: "\(pending)", en: "\(pending)"), CheinCopy(zh: "待投递", en: "Awaiting delivery"), CheinColor.textPrimary)
                stat(CheinCopy(zh: "\(failedCount)", en: "\(failedCount)"), CheinCopy(zh: "失败", en: "Failed"), failedCount > 0 ? CheinColor.destructive : CheinColor.textPrimary)
            }
            .padding(.horizontal, CheinSpace.side)
            if failedCount > 0 {
                L08ReadyButton(title: CheinCopy(zh: "只重试失败项", en: "Retry failed items only"), kind: .secondary) {
                    delivered = count
                    failedCount = 0
                    deliveryStatus = CheinCopy(zh: "已送达", en: "Delivered")
                    session.say(CheinCopy(zh: "失败项已重新送达", en: "Failed items were redelivered"))
                }
                .padding(.horizontal, CheinSpace.side)
            }
        }
    }

    private func metric(_ title: CheinCopy, _ value: CheinCopy) -> some View {
        HStack(alignment: .firstTextBaseline) {
            L08Text(copy: title, color: CheinColor.textSecondary)
            Spacer(minLength: CheinSpace.side)
            L08Text(copy: value, weight: .semibold)
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinSpace.rowHeight)
    }

    private func stat(_ value: CheinCopy, _ label: CheinCopy, _ color: Color) -> some View {
        VStack(spacing: CheinSpace.cardGap) {
            L08Text(copy: value, style: .title3, weight: .bold, color: color)
            L08Text(copy: label, style: .caption, color: CheinColor.textSecondary)
        }
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
        .padding(.vertical, CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
    }

    private func localize() {
        guard lang == .en, !localized else { return }
        localized = true
        if titleText == "周五集合点改到老码头东门" { titleText = "Friday meeting point moved to the east gate of Old Dock" }
        if bodyText == "本周五 19:30 老码头东门集合，记得带充电宝和一件外套，江边风大。" {
            bodyText = "This Friday 19:30 at the Old Dock east gate. Bring a power bank and a jacket. It's windy by the river."
        }
    }

    private func invalidatePreview() {
        previewed = false
        previewNote = nil
        previewing = false
        previewToken = UUID()
    }

    private func valid() -> Bool {
        let title = titleText.trimmingCharacters(in: .whitespacesAndNewlines)
        let body = bodyText.trimmingCharacters(in: .whitespacesAndNewlines)
        titleError = (title.isEmpty || title.count > 80) ? "标题需为 1–80 字" : ""
        bodyError = (body.isEmpty || body.count > 1000) ? "内容需为 1–1000 字" : ""
        return titleError.isEmpty && bodyError.isEmpty
    }

    private func preview() {
        guard valid(), !previewing else { return }
        previewNote = nil
        previewed = false
        previewing = true
        let ticket = previewToken
        let fail = previewFail && state == "normal" && audience == 5
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(700))
            guard ticket == previewToken else { return }
            previewing = false
            if fail {
                previewFail = false
                previewNote = CheinCopy(zh: "受众预览不可用", en: "Audience preview unavailable")
                return
            }
            previewed = count > 0
        }
    }

    private func send() {
        guard canSend else {
            if valid() {
                session.say(CheinCopy(zh: "先预览受众，确认发给多少人", en: "Preview the audience first and confirm how many it will reach"))
            }
            return
        }
        let total = count
        pop = L08Dialog(
            title: CheinCopy(zh: "发送给 \(total) 人？", en: "Send to \(total) people?"),
            message: CheinCopy(zh: "发出后不能撤回", en: "Can't be recalled once sent"),
            confirmTitle: CheinCopy(zh: "发送", en: "Send"),
            cancelTitle: L08Strings.cancel,
            destructive: false,
            onConfirm: { beginDelivery(fail: state == "partial-failed", announce: true) }
        )
    }

    private func beginDelivery(fail: Bool, announce: Bool) {
        let total = count
        let bad = fail ? min(3, total) : 0
        delivered = 0
        failedCount = 0
        deliveryStatus = CheinCopy(zh: "投递中", en: "Delivering")
        phase = "sending"
        let ticket = token
        Task { @MainActor in
            let steps = 4
            for step in 1...steps {
                try? await Task.sleep(for: .milliseconds(250))
                guard ticket == token else { return }
                delivered = Int(Double(max(total - bad, 0)) * Double(step) / Double(steps))
            }
            guard ticket == token else { return }
            delivered = max(0, total - bad)
            failedCount = bad
            deliveryStatus = bad > 0 ? CheinCopy(zh: "部分失败", en: "Partly failed") : CheinCopy(zh: "已送达", en: "Delivered")
            phase = bad > 0 ? "partial-failed" : "delivered"
            if announce && bad == 0 {
                session.say(CheinCopy(zh: "已送达 \(total) 人", en: "Delivered to \(total) people"))
            }
        }
    }
}

struct ClubTransferPage: View {
    @EnvironmentObject private var session: L08Session
    @Environment(\.cheinLang) private var lang
    let state: String
    @State private var selected = 0
    @State private var done: Bool
    @State private var pop: L08Dialog?

    private let people: [(CheinCopy, CheinCopy)] = [
        (CheinCopy(zh: "阿柚", en: "Ayou"), CheinCopy(zh: "管理员 · 带队 34 次", en: "Admin · Led 34 times")),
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
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    CheinBackButton { session.back() }
                        .padding(.horizontal, CheinSpace.side)
                    L08StateBox(
                        symbol: "checkmark.circle",
                        title: CheinCopy(zh: "已发起转让", en: "Transfer started"),
                        detail: CheinCopy(zh: "阿柚确认后生效，48 小时内未确认会自动取消。", en: "Takes effect after A-You confirms. Auto-cancels if unconfirmed in 48 hours."),
                        primary: CheinCopy(zh: "完成", en: "Done"),
                        primaryBack: true
                    )
                }
            } else if state == "normal" || state == "confirm" {
                L08Scaffold(title: CheinCopy(zh: "转让主理人", en: "Transfer club manager"), forceBack: true) {
                    HStack(alignment: .top, spacing: CheinSpace.side) {
                        Image(systemName: "exclamationmark.triangle")
                            .foregroundStyle(CheinColor.warning)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        L08Text(copy: CheinCopy(zh: "转让后你会变成管理员，俱乐部收入和结算账户也会交给新主理人。", en: "After the transfer you'll become an admin, and club income and the settlement account go to the new host."), style: .subhead, color: CheinColor.textSecondary)
                    }
                    .padding(CheinSpace.side)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                    .padding(.horizontal, CheinSpace.side)
                    L08SectionTitle(copy: CheinCopy(zh: "选择新主理人", en: "Choose new host"))
                    L08Group {
                        ForEach(Array(people.enumerated()), id: \.offset) { index, person in
                            Button { selected = index } label: {
                                HStack(alignment: .center, spacing: CheinSpace.side) {
                                    VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                                        L08Text(copy: person.0, style: .body, weight: .semibold)
                                        L08Text(copy: person.1, style: .footnote, color: CheinColor.textSecondary)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    Image(systemName: selected == index ? "largecircle.fill.circle" : "circle")
                                        .foregroundStyle(CheinColor.textPrimary)
                                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                }
                                .padding(.horizontal, CheinSpace.side)
                                .frame(minHeight: CheinSpace.rowHeight)
                            }
                            .buttonStyle(L08ClubFormsPressStyle())
                            .accessibilityLabel(Text(CheinCopy(zh: "选择 \(person.0.zh)", en: "Choose \(person.0.en)").text(lang)))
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
        .l08EdgeBack()
        .l08Pop($pop)
    }

    private func ask() {
        pop = L08Dialog(
            title: CheinCopy(zh: "把俱乐部转让给阿柚？", en: "Transfer the club to A-You?"),
            message: CheinCopy(zh: "对方确认后立即生效，不能撤回。", en: "Takes effect once they confirm. Can't be undone."),
            confirmTitle: CheinCopy(zh: "确认转让", en: "Confirm transfer"),
            cancelTitle: L08Strings.cancel,
            destructive: true,
            onConfirm: { done = true }
        )
    }
}

struct ClubAIPlanPage: View {
    @EnvironmentObject private var session: L08Session
    @Environment(\.cheinLang) private var lang
    let state: String
    @State private var phase: String
    @State private var idea: String
    @State private var count: String
    @State private var sheet: L08AISheet?
    @State private var themeName = ""
    @State private var font = 0
    @State private var color = 0
    @State private var busy = false
    @State private var token = UUID()
    @State private var localized = false

    private let fonts: [CheinCopy] = [
        CheinCopy(zh: "经典", en: "Classic"),
        CheinCopy(zh: "优雅", en: "Elegant"),
        CheinCopy(zh: "趣味", en: "Fun"),
        CheinCopy(zh: "打字机", en: "Typewriter"),
        CheinCopy(zh: "窄体", en: "Condensed")
    ]
    private let swatches: [Color] = [
        CheinColor.success, CheinColor.accent, CheinColor.textSecondary, CheinColor.primaryFill,
        CheinColor.warning, CheinColor.destructive, CheinColor.sealInk, CheinColor.secondaryFill
    ]

    init(state: String) {
        self.state = state
        _phase = State(initialValue: state)
        _idea = State(initialValue: "周五晚上带新人走一次外滩，轻松一点，结束能拍合照")
        _count = State(initialValue: "15")
    }

    var body: some View {
        Group {
            if phase == "generating" {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    header
                    VStack(spacing: CheinSpace.side) {
                        ProgressView().tint(CheinColor.accent).frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        L08Text(copy: CheinCopy(zh: "正在策划…", en: "Planning…"), style: .title3, weight: .bold)
                        L08Text(copy: CheinCopy(zh: "参考俱乐部过去 6 场活动和附近的主题路线", en: "Based on the club's last 6 events and nearby theme routes"), style: .subhead, color: CheinColor.textSecondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(CheinSpace.side)
                }
            } else if phase == "error" {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    header
                    L08StateBox(
                        symbol: "exclamationmark.triangle",
                        title: CheinCopy(zh: "策划没有完成", en: "Planning didn't finish"),
                        detail: CheinCopy(zh: "网络不稳定，你的想法已保留，点重试再来一次", en: "Unstable connection — your idea is saved. Tap retry."),
                        primary: L08Strings.retry,
                        onPrimary: { phase = "generating" }
                    )
                }
            } else if phase == "result" {
                result
            } else {
                form
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinColor.ground)
        .onAppear(perform: localize)
        .onDisappear { token = UUID() }
        .l08EdgeBack()
        .animation(CheinMotion.push, value: phase)
        .animation(CheinMotion.glass, value: sheet == .theme)
        .overlay {
            L08DragSheet(presented: sheet == .publish || sheet == .theme, buried: sheet == .theme, onDismiss: { sheet = nil }) {
                sheetBody(.publish)
            }
        }
        .overlay {
            L08DragSheet(presented: sheet == .theme, full: true, cover: true, onDismiss: { sheet = .publish }) {
                sheetBody(.theme)
            }
        }
    }

    private var header: some View {
        HStack {
            CheinBackButton { session.back() }
            L08Text(copy: CheinCopy(zh: "AI 策划", en: "AI planned"), style: .title3, weight: .bold)
            Spacer(minLength: CheinSpace.side)
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var form: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                HStack {
                    CheinBackButton { session.back() }
                    L08Text(copy: CheinCopy(zh: "AI 策划", en: "AI planned"), style: .title3, weight: .bold)
                    Spacer(minLength: CheinSpace.side)
                }
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    L08Text(copy: CheinCopy(zh: "让 AI 帮你策划一场活动", en: "Let AI plan an event for you"), style: .title3, weight: .bold)
                    L08Text(copy: CheinCopy(zh: "说说想办什么样的活动，几个人、什么时候、什么氛围。会给你两份可以直接发布的方案。", en: "Describe the event — how many people, when, what vibe. You'll get two plans ready to publish."), style: .subhead, color: CheinColor.textSecondary)
                }
                .padding(CheinSpace.side)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    LinearGradient(colors: [CheinColor.accent.opacity(0.35), CheinColor.surface], startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: CheinRadius.continuous(CheinRadius.card)
                )
                L08Text(copy: CheinCopy(zh: "活动想法", en: "Event idea"), style: .footnote, weight: .medium, color: CheinColor.textSecondary)
                L08Area(title: CheinCopy(zh: "例如：周五晚上带新人走一次外滩，轻松一点，结束能拍合照", en: "e.g. A relaxed Friday night walk on the Bund for newcomers, with a group photo at the end").text(lang), text: $idea, limit: 400)
                L08Text(copy: CheinCopy(zh: "越具体，方案越贴合", en: "The more specific, the better the plan"), style: .footnote, color: CheinColor.textSecondary)
                L08Text(copy: CheinCopy(zh: "预计人数", en: "Expected people"), style: .footnote, weight: .medium, color: CheinColor.textSecondary)
                L08Field(title: "15", text: $count, limit: 5)
                L08ReadyButton(title: CheinCopy(zh: "生成方案", en: "Generate plans"), ready: !busy, busy: busy) { generate() }
            }
            .padding(CheinSpace.side)
        }
    }

    private var result: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                header
                L08Text(copy: CheinCopy(zh: "两份方案", en: "Two plans"), style: .title3, weight: .bold)
                    .padding(.horizontal, CheinSpace.side)
                plan(
                    CheinCopy(zh: "周五夜行 · 外滩到北外滩", en: "Friday night walk · the Bund to North Bund"),
                    [
                        CheinCopy(zh: "周五 19:30", en: "Fri 19:30"),
                        CheinCopy(zh: "2.5 小时", en: "2.5 hours"),
                        CheinCopy(zh: "12–20 人", en: "12–20 people"),
                        CheinCopy(zh: "¥0 起", en: "from ¥0")
                    ],
                    [
                        CheinCopy(zh: "老码头集合，发每人一张线索卡", en: "Meet at Old Dock — everyone gets a clue card"),
                        CheinCopy(zh: "沿中山东二路三站解谜，组队计分", en: "Three puzzle stops along E. Zhongshan Rd No.2, team scoring"),
                        CheinCopy(zh: "外白渡桥拍合照，盖俱乐部印章", en: "Group photo at Waibaidu Bridge, stamp the club seal"),
                        CheinCopy(zh: "北外滩收尾，最快小队得限定邮票", en: "Finish at North Bund — fastest team wins a limited stamp")
                    ]
                )
                plan(
                    CheinCopy(zh: "周末胶片散步 · 苏州河", en: "Weekend film walk · Suzhou Creek"),
                    [
                        CheinCopy(zh: "周六 14:00", en: "Sat 14:00"),
                        CheinCopy(zh: "3 小时", en: "3 hours"),
                        CheinCopy(zh: "8–12 人", en: "8–12 people"),
                        CheinCopy(zh: "¥39 含胶卷", en: "¥39, film included")
                    ],
                    [
                        CheinCopy(zh: "四行仓库集合，领一卷胶片", en: "Meet at Sihang Warehouse and pick up a roll of film"),
                        CheinCopy(zh: "沿河四个机位，每站拍 6 张", en: "Four spots along the creek, 6 shots each"),
                        CheinCopy(zh: "在合作咖啡店冲扫", en: "Develop and scan at a partner café"),
                        CheinCopy(zh: "帖文里发作品，评出本周封面", en: "Post your work — we pick this week's cover")
                    ]
                )
                L08ReadyButton(title: CheinCopy(zh: "换个想法", en: "Try another idea"), kind: .secondary) { phase = "normal" }
                    .padding(.horizontal, CheinSpace.side)
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
    }

    private func plan(_ title: CheinCopy, _ meta: [CheinCopy], _ steps: [CheinCopy]) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L08Text(copy: title, style: .title3, weight: .bold)
            L08WrapLayout(spacing: CheinSpace.side) {
                ForEach(meta, id: \.zh) { item in
                    L08Text(copy: item, style: .footnote, color: CheinColor.textSecondary)
                }
            }
            ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                L08Text(copy: CheinCopy(zh: "\(index + 1). \(step.zh)", en: "\(index + 1). \(step.en)"), style: .subhead, color: CheinColor.textSecondary)
            }
            HStack(spacing: CheinSpace.side) {
                L08ReadyButton(title: CheinCopy(zh: "存草稿", en: "Save draft"), kind: .secondary) {
                    session.say(CheinCopy(zh: "已存为草稿", en: "Saved as draft"))
                }
                L08ReadyButton(title: CheinCopy(zh: "用这份发布", en: "Publish this one")) { sheet = .publish }
            }
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
    }

    @ViewBuilder private func sheetBody(_ item: L08AISheet) -> some View {
        switch item {
        case .publish:
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    L08Text(copy: CheinCopy(zh: "发布模板", en: "Publish"), style: .title3, weight: .bold)
                    Button { sheet = .theme } label: {
                        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                            L08Text(copy: CheinCopy(zh: "发布主题", en: "Publish theme"), style: .body, weight: .semibold)
                            L08Text(copy: CheinCopy(zh: "用模板组织一条城市路线", en: "Organize a city route with a template"), style: .footnote, color: CheinColor.textSecondary)
                        }
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                        .padding(.horizontal, CheinSpace.side)
                        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                    }
                    .buttonStyle(L08ClubFormsPressStyle())
                    Button {
                        sheet = nil
                        session.open(CheinLink.to("publish-template"))
                    } label: {
                        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                            L08Text(copy: CheinCopy(zh: "发布玩法模板", en: "Publish game"), style: .body, weight: .semibold)
                            L08Text(copy: CheinCopy(zh: "设计谜题、任务和奖励", en: "Design puzzles, tasks, and rewards"), style: .footnote, color: CheinColor.textSecondary)
                        }
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                        .padding(.horizontal, CheinSpace.side)
                        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                    }
                    .buttonStyle(L08ClubFormsPressStyle())
                }
                .padding(CheinSpace.side)
            }
            .background(CheinColor.ground)
        case .theme:
            themeSheet
        }
    }

    private var themeReady: Bool { !themeName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    private var themeFont: Font {
        font == 4 ? .chein(.title3, weight: .semibold) : .chein(.title2, weight: .semibold)
    }

    private var themeSheet: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                HStack {
                    CheinGlassClose { sheet = .publish }
                    Spacer(minLength: CheinSpace.side)
                    L08ReadyButton(title: CheinCopy(zh: "创建", en: "Create"), ready: themeReady) { createTheme() }
                        .frame(maxWidth: CheinSpace.rowHeight * 3)
                }
                L08Text(copy: CheinCopy(zh: "新建主题", en: "New theme"), style: .footnote, color: CheinColor.textSecondary)
                    .frame(maxWidth: .infinity)
                TextField(CheinCopy(zh: "主题名称", en: "Theme name").text(lang), text: $themeName, axis: .vertical)
                    .lineLimit(1...2)
                    .font(themeFont)
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .frame(minHeight: CheinSpace.fieldHeight)
                    .onChange(of: themeName) { _, newValue in
                        if newValue.count > 16 { themeName = String(newValue.prefix(16)) }
                    }
                L08WrapLayout {
                    ForEach(Array(fonts.enumerated()), id: \.offset) { index, item in
                        CheinChip(item.text(lang), isOn: font == index) { font = index }
                    }
                }
                L08WrapLayout {
                    ForEach(Array(swatches.enumerated()), id: \.offset) { index, swatch in
                        Button { color = index } label: {
                            Circle()
                                .fill(swatch)
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                .overlay(Circle().strokeBorder(color == index ? CheinColor.primaryFill : Color.clear, lineWidth: CheinSpace.side / 8))
                        }
                        .buttonStyle(L08ClubFormsPressStyle())
                        .accessibilityLabel(Text(CheinCopy(zh: "颜色", en: "Color").text(lang)))
                    }
                }
            }
            .padding(CheinSpace.side)
        }
        .background {
            ZStack {
                swatches[color]
                CheinColor.ground.opacity(0.35)
            }
        }
    }

    private func localize() {
        guard lang == .en, !localized else { return }
        localized = true
        if idea == "周五晚上带新人走一次外滩，轻松一点，结束能拍合照" {
            idea = "A relaxed Friday night walk on the Bund for newcomers, with a group photo at the end"
        }
    }

    private func generate() {
        guard !busy else { return }
        busy = true
        let ticket = token
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(700))
            guard ticket == token else { return }
            busy = false
            phase = "result"
        }
    }

    private func createTheme() {
        let trimmed = themeName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            session.say(CheinCopy(zh: "先给主题起个名字", en: "Name your theme first"))
            return
        }
        sheet = nil
        session.say(CheinCopy(zh: "已创建「\(trimmed)」", en: "Created “\(trimmed)”"))
        session.open(CheinLink.to("publish-topic"))
    }
}

enum L08AISheet: Identifiable {
    case publish
    case theme
    var id: String {
        switch self {
        case .publish: return "publish"
        case .theme: return "theme"
        }
    }
}
