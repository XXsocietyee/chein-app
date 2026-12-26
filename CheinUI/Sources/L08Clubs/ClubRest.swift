import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute

/// 成员 (`proto/pages/clubs-a/detail.js` › club-members): 查看成员 / 成员管理.
struct ClubMembersPage: View {
    @EnvironmentObject private var session: L08Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    let state: String
    @State private var phase: String
    @State private var query = ""
    @State private var chip = 0
    @State private var people: [L08Person]
    @State private var banned: Set<String> = []
    @State private var leaving: Set<String> = []
    @State private var pushed: L08DtPush?
    @State private var pushes = 0
    @State private var reporting: L08Person?
    /// Live mode only (`L08ClubsData`): the club the list belongs to.
    let clubID: String?
    @State private var liveClub: L08LiveClub?
    @State private var liveStarted = false

    private var data: L08ClubsData? { CheinData.resolve(L08ClubsData.self) }

    init(state: String, clubID: String? = nil) {
        self.state = state
        self.clubID = clubID
        let live = CheinData.resolve(L08ClubsData.self) != nil
        _phase = State(initialValue: live ? "loading" : state)
        _people = State(initialValue: live ? [] : L08Data.people)
    }

    /// Live: 成员管理 only when the server says the viewer governs this club.
    private var manage: Bool {
        guard state == "manage" else { return false }
        guard data != nil else { return true }
        return liveClub.map { (club: L08LiveClub) -> Bool in club.owner || club.admin } ?? false
    }

    private var canRemove: Bool { data == nil || liveClub?.owner == true }

    private var memberCount: Int { data == nil ? L08Data.bund.members : (liveClub?.members ?? people.count) }
    private var joinPolicy: Int { data == nil ? L08Data.bund.joinPolicy : (liveClub?.joinPolicy ?? 0) }

    /// 邀请成员: share this club (its name, and 发给朋友 with the live club), as the club page's share does.
    private func invite() {
        guard let liveClub else {
            session.showShare()
            return
        }
        let club: L08Club = L08LiveMap.club(liveClub)
        let line = CheinCopy(zh: "在城瘾搜索「\(club.name.zh)」加入俱乐部", en: "Search “\(club.name.en)” in Chein to join the club")
        session.showShare(line, friend: L08SendToChat.request(clubID: liveClub.id, club: club, picture: liveClub.coverURL, lang: lang))
    }

    /// "yyyy-MM" of this month for 本月新加入 (live rows carry the server's join date).
    private static var monthPrefix: String {
        let parts = Calendar(identifier: .gregorian).dateComponents([.year, .month], from: Date())
        return String(format: "%04d-%02d", parts.year ?? 0, parts.month ?? 0)
    }

    private func loadLive(quiet: Bool = false) async {
        guard let data else { return }
        guard data.isSignedIn else {
            phase = "signed-out"
            return
        }
        guard let clubID, !clubID.isEmpty else {
            phase = "error"
            return
        }
        if !quiet { phase = "loading" }
        let result: CheinLoad<L08LiveMembers> = await data.clubMembers(clubID: clubID)
        // Pull to refresh: a connection or server failure keeps the members on screen when the read fails.
        if quiet, case .failed(let message) = result, L08Refresh.keeps(message), !people.isEmpty {
            session.say(L08Refresh.failed)
            return
        }
        switch result {
        case .loaded(let value):
            liveClub = value.club
            people = value.members.map { (member: L08LiveMember) -> L08Person in L08LiveMap.person(member) }
            if value.listUnavailable {
                phase = "error"
            } else {
                phase = people.isEmpty ? "empty" : "normal"
            }
        case .empty:
            people = []
            phase = "empty"
        case .failed(let message):
            switch message {
            case L08LiveFail.forbidden: phase = "no-permission"
            case L08LiveFail.signedOut: phase = "signed-out"
            case L08LiveFail.offline: phase = "offline-error"
            default: phase = "error"
            }
        case .loading:
            phase = "loading"
        }
    }

    private var visible: [L08Person] {
        let needle = query.trimmingCharacters(in: .whitespaces)
        return people.filter { person in
            let matchesQuery = needle.isEmpty || person.name.zh.contains(needle) || person.name.en.localizedCaseInsensitiveContains(needle)
            let matchesChip: Bool
            switch chip {
            case 1: matchesChip = person.role == "admin" || person.role == "owner"
            case 2:
                matchesChip = data == nil
                    ? person.joined.zh.contains("2026-11") || person.joined.zh.contains("2026-12")
                    : person.joinedMonth == Self.monthPrefix
            default: matchesChip = true
            }
            return matchesQuery && matchesChip
        }
    }

    private var title: CheinCopy {
        manage ? CheinCopy(zh: "成员管理", en: "Member management") : CheinCopy(zh: "查看成员", en: "View members")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Pull to refresh on the page's own list, inside the report sheet's modifier.
            content
                .l08Refreshable(data == nil ? nil : { await loadLive(quiet: true) })
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinPaper.ground)
        .navigationTitle(title.text(lang))
        .l08LargeTitle()
        .l08RsNav(forceBack: true) {
            if manage {
                L08IconButton(symbol: "plus", label: CheinCopy(zh: "邀请成员", en: "Invite members")) { invite() }
            }
        }
        .l08RsPushes($pushed)
        .l08ReportReason($reporting, lang: lang) { person, reason in report(person, reason: reason) }
        .task {
            guard data != nil, !liveStarted else { return }
            liveStarted = true
            await loadLive()
        }
    }

    /// `data-push="friend-profile" data-params={name}`.
    /// Live: only a row with a real member id opens a page (member-profile); friend-profile by name finds nobody.
    private func hasProfile(_ person: L08Person) -> Bool {
        data == nil || Int(person.id).map { (value: Int) -> Bool in value > 0 } == true
    }

    private func openProfile(_ person: L08Person) {
        guard hasProfile(person) else { return }
        pushes += 1
        pushed = data == nil
            ? L08DtPush(page: "friend-profile", state: "normal", params: ["name": person.name.zh], token: pushes)
            : L08DtPush(page: "member-profile", state: "normal", params: ["id": person.id], token: pushes)
    }

    @ViewBuilder private var content: some View {
        if phase == "loading" {
            boxed { L08RsSkeleton() }
        } else if phase == "error" || phase == "offline-error" {
            boxed {
                L08RsRetryBox(
                    symbol: phase == "offline-error" ? "wifi.slash" : "exclamationmark.triangle",
                    title: phase == "offline-error"
                        ? CheinCopy(zh: "网络连接失败", en: "Network connection failed")
                        : CheinCopy(zh: "成员列表加载失败", en: "Couldn't load member list")
                ) {
                    if data != nil {
                        Task { @MainActor in await loadLive() }
                    } else {
                        phase = "normal"
                    }
                }
            }
        } else if phase == "signed-out" {
            boxed {
                L08RsBox(
                    symbol: "person",
                    title: CheinCopy(zh: "登录后查看成员", en: "Sign in to view members"),
                    actions: [L08RsBoxAction(title: L08RsCopy.logIn, run: { session.open("login") })]
                )
            }
        } else if phase == "no-permission" {
            boxed {
                L08RsBox(
                    symbol: "lock",
                    title: CheinCopy(zh: "加入俱乐部后可查看成员", en: "Join the club to view members"),
                    detail: joinPolicy == 1
                        ? CheinCopy(zh: "通过审核后可看成员名单", en: "The member list is visible after approval")
                        : CheinCopy(zh: "加入后可看成员名单", en: "Member list visible after joining"),
                    actions: [L08RsBoxAction(title: CheinCopy(zh: "去加入", en: "Join"), run: { session.back() })]
                )
            }
        } else if phase == "empty" || people.isEmpty {
            boxed {
                L08RsBox(
                    symbol: "person.2",
                    title: CheinCopy(zh: "暂无成员", en: "No members yet"),
                    actions: [L08RsBoxAction(title: CheinCopy(zh: "邀请成员", en: "Invite members"), run: { invite() })]
                )
            }
        } else {
            list
        }
    }

    private func boxed<Inner: View>(@ViewBuilder _ inner: () -> Inner) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                inner()
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
    }

    private var plainRow: EdgeInsets {
        EdgeInsets(top: 0, leading: 0, bottom: CheinRadius.xs + CheinRadius.xs / 4, trailing: 0)
    }

    private var list: some View {
        List {
            Section {
                if phase == "offline" {
                    L08RsOffline()
                        .listRowBackground(CheinPaper.ground)
                        .listRowSeparator(.hidden)
                        .listRowInsets(plainRow)
                }
                L08RsSearchField(placeholder: CheinCopy(zh: "搜索成员昵称", en: "Search member nicknames"), text: $query, inset: false)
                    .listRowBackground(CheinPaper.ground)
                    .listRowSeparator(.hidden)
                    .listRowInsets(plainRow)
                chips
                    .listRowBackground(CheinPaper.ground)
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets())
            }
            Section {
                ForEach(Array(visible.enumerated()), id: \.element.id) { index, person in
                    memberRow(person)
                        .opacity(leaving.contains(person.id) ? 0 : 1)
                        .offset(x: leaving.contains(person.id) ? CheinSpace.sectionTop + CheinRadius.s - 2 : 0)
                        .l08RsRise(index, step: 0.04)
                        .listRowBackground(CheinPaper.card)
                        .listRowSeparator(.hidden)
                        .listRowInsets(EdgeInsets(top: 0, leading: CheinSpace.side, bottom: 0, trailing: CheinSpace.side))
                        // Live: a removal is real and has no undo, so the swipe asks first like the ⋯ menu.
                        .swipeActions(edge: .trailing, allowsFullSwipe: data == nil) {
                            if manage && person.role != "owner" && canRemove {
                                Button(role: .destructive) {
                                    if data == nil { remove(person, undo: true) } else { askRemove(person) }
                                } label: {
                                    Label(CheinCopy(zh: "移除", en: "Remove").text(lang), systemImage: "person.fill.xmark")
                                }
                            }
                        }
                }
                if visible.isEmpty {
                    L08Text(copy: CheinCopy(zh: "没有找到这位成员", en: "Couldn't find this member"), style: .subhead, color: CheinPaper.ink3)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight + CheinSpace.side)
                        .listRowBackground(CheinPaper.ground)
                        .listRowSeparator(.hidden)
                        .transition(.opacity)
                }
            } footer: {
                if manage {
                    L08Text(copy: CheinCopy(zh: "封禁 7 天内不能发帖与报名", en: "Banned members can't post or sign up for 7 days"), style: .footnote, color: CheinPaper.ink3)
                        .padding(.top, CheinRadius.xs)
                }
            }
        }
        .listStyle(.insetGrouped)
        .contentMargins(.top, 0, for: .scrollContent)
        .contentMargins(.horizontal, CheinSpace.side, for: .scrollContent)
        .listSectionSpacing(0)
        .scrollContentBackground(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .background(CheinPaper.ground)
        .animation(CheinMotion.push, value: visible.map(\.id))
        .animation(CheinMotion.push, value: leaving)
    }

    /// `ui.seg([...], 0, null, 'segmented')`: 全部 N · 管理员 · 本月新加入 as one full-width paper segmented control.
    private var chips: some View {
        CheinPaperSegmented([
            CheinCopy(zh: "全部 \(memberCount)", en: "All \(memberCount)").text(lang),
            CheinCopy(zh: "管理员", en: "Admin").text(lang),
            CheinCopy(zh: "本月新加入", en: "New this month").text(lang)
        ], selected: chip) { pick($0) }
        .padding(.top, 4)
        .padding(.bottom, 6)
    }

    private func pick(_ index: Int) {
        withAnimation(CheinMotion.push) { chip = index }
    }

    /// `.clubs-a-member`: 40 pt avatar, name + role tag, meta; actions inline (zh) or wrapped under the name (en, longer labels).
    private func memberRow(_ person: L08Person) -> some View {
        // At accessibility sizes the manage buttons go under the name instead of squeezing it.
        let layout: AnyLayout = manage && typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.xs))
            : AnyLayout(HStackLayout(spacing: CheinRadius.s))
        return layout {
            identity(person)
            if manage {
                acts(person)
            } else if data?.viewerMemberID != person.id {
                // `.glass-btn.plain` ⋯ → action sheet 查看主页 / 举报 (one trailing control per row, Telegram list).
                Menu {
                    if hasProfile(person) {
                        Button { openProfile(person) } label: {
                            Label(CheinCopy(zh: "查看主页", en: "View profile").text(lang), systemImage: "person.crop.circle")
                        }
                    }
                    Button(role: .destructive) { reporting = person } label: {
                        Label(CheinCopy(zh: "举报", en: "Report").text(lang), systemImage: "exclamationmark.bubble")
                    }
                } label: {
                    moreGlyph
                }
                .accessibilityLabel(Text(CheinCopy(zh: "\(person.name.zh) 更多操作", en: "More for \(person.name.en)").text(lang)))
            }
        }
    }

    private var moreGlyph: some View {
        Image(systemName: "ellipsis")
            .font(.chein(.body, weight: .semibold))
            .foregroundStyle(CheinPaper.ink3)
            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
            .contentShape(Rectangle())
    }

    private func identity(_ person: L08Person) -> some View {
        Button { openProfile(person) } label: {
            HStack(spacing: CheinRadius.s) {
                L08RsAvatar(name: person.name, size: CheinHit.minimum, path: person.avatar)
                VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                    HStack(spacing: CheinRadius.xs * 0.75) {
                        L08Text(copy: person.name, style: .body, weight: .semibold)
                        if person.role == "owner" { roleTag(L08Strings.host, fill: CheinPaper.seal.opacity(0.16), ink: CheinPaper.accent) }
                        if person.role == "admin" { roleTag(L08Strings.admin, fill: CheinPaper.ink.opacity(0.07), ink: CheinPaper.ink2) }
                    }
                    L08Text(copy: meta(person), style: .caption, color: CheinPaper.ink3)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.vertical, CheinRadius.s)
            .frame(minHeight: CheinSpace.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(L08RsPress(scale: 0.98))
        .foregroundStyle(CheinPaper.ink)
        .disabled(!hasProfile(person))
        .accessibilityLabel(Text(hasProfile(person)
            ? CheinCopy(zh: "查看 \(person.name.zh) 的主页", en: "View \(person.name.en)'s profile").text(lang)
            : person.name.text(lang)))
        // The role tag and the meta line are read too, not only the name.
        .accessibilityValue(Text(memberValue(person).text(lang)))
    }

    private func memberValue(_ person: L08Person) -> CheinCopy {
        let line: CheinCopy = meta(person)
        switch person.role {
        case "owner": return CheinCopy(zh: "\(L08Strings.host.zh)，\(line.zh)", en: "\(L08Strings.host.en), \(line.en)")
        case "admin": return CheinCopy(zh: "\(L08Strings.admin.zh)，\(line.zh)", en: "\(L08Strings.admin.en), \(line.en)")
        default: return line
        }
    }

    /// `.clubs-a-member .role`: 12 pt medium on a radius-8 tint (主理人 seal 16 %, 管理员 ink 7 %).
    private func roleTag(_ copy: CheinCopy, fill: Color, ink: Color) -> some View {
        Text(copy.text(lang))
            .font(.chein(.caption, weight: .medium))
            .foregroundStyle(ink)
            .padding(.horizontal, 6)
            .padding(.vertical, 1)
            .background(fill, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    /// Manage row: 权限 mini (owner) and one ⋯ action sheet with 临时封禁 7 天 / 移出俱乐部 (detail.js memberRow).
    private func acts(_ person: L08Person) -> some View {
        HStack(spacing: CheinRadius.xs * 0.75) {
            // Prototype: 权限 only for the owner (`c.owner`); live admins manage members without assigning roles.
            if canRemove {
                L08RsMini(title: CheinCopy(zh: "权限", en: "Permissions"), haptic: .selection, label: CheinCopy(zh: "\(person.name.zh) 的权限", en: "Permissions for \(person.name.en)")) {
                    L08OpLaunch.member = person.name.zh
                    L08OpLaunch.activityID = nil
                    session.open("club-roles", clubID: liveClub?.id ?? clubID)
                }
            }
            if person.role != "owner" {
                Menu {
                    if hasProfile(person) {
                        Button { openProfile(person) } label: {
                            Label(CheinCopy(zh: "查看主页", en: "View profile").text(lang), systemImage: "person.crop.circle")
                        }
                    }
                    Button(role: .destructive) { ban(person) } label: {
                        Label(banned.contains(person.id)
                              ? CheinCopy(zh: "已封禁", en: "Banned").text(lang)
                              : CheinCopy(zh: "临时封禁 7 天", en: "Suspend for 7 days").text(lang), systemImage: "hand.raised")
                    }
                    .disabled(banned.contains(person.id))
                    // Live: `api/club/remove-member` is owner-only (ClubManagementSnapshot.allows(.remove)).
                    if canRemove {
                        Button(role: .destructive) {
                            askRemove(person)
                        } label: {
                            Label(CheinCopy(zh: "移出俱乐部", en: "Remove from club").text(lang), systemImage: "person.fill.xmark")
                        }
                    }
                } label: {
                    moreGlyph
                }
                .accessibilityLabel(Text(CheinCopy(zh: "\(person.name.zh) 更多操作", en: "More for \(person.name.en)").text(lang)))
            }
        }
        .fixedSize()
    }

    private func meta(_ person: L08Person) -> CheinCopy {
        let level = person.level > 0 ? "Lv.\(person.level) · " : ""
        let joinedEn = person.role == "owner" ? "Created the club" : person.joined.en
        return CheinCopy(zh: "\(level)\(person.joined.zh)", en: "\(level)\(joinedEn)")
    }

    private func report(_ person: L08Person, reason: String) {
        guard let data, let clubID else {
            // Only previews / CheinHost keep the prototype receipt.
            return session.say(CheinData.samplesAllowed ? L08Strings.reported : CheinCopy(zh: "这里暂时还不能举报", en: "Reporting isn't available here yet"))
        }
        Task { @MainActor in
            let result: L08WriteResult = await data.reportMember(clubID: clubID, memberID: person.id, reason: reason)
            session.say(result == .done ? L08Strings.reported : L08MembersCopy.writeFailed(result))
        }
    }

    private func ban(_ person: L08Person) {
        guard !banned.contains(person.id) else { return }
        session.ask(L08Dialog(
            title: CheinCopy(zh: "临时封禁 \(person.name.zh)？", en: "Temporarily ban \(person.name.en)?"),
            message: CheinCopy(zh: "封禁 7 天：期间不能发帖、评论和报名本俱乐部活动。", en: "7-day ban: can't post, comment, or sign up for this club's events during this time."),
            confirmTitle: CheinCopy(zh: "封禁", en: "Ban"),
            cancelTitle: L08Strings.cancel,
            destructive: true,
            onConfirm: {
                guard let data, let clubID else {
                    withAnimation(CheinMotion.push) { _ = banned.insert(person.id) }
                    session.say(CheinCopy(zh: "已封禁 7 天", en: "Banned for 7 days"))
                    return
                }
                Task { @MainActor in
                    let result: L08WriteResult = await data.banMember(clubID: clubID, memberID: person.id, days: 7)
                    if result == .done {
                        withAnimation(CheinMotion.push) { _ = banned.insert(person.id) }
                        session.say(CheinCopy(zh: "已封禁 7 天", en: "Banned for 7 days"))
                    } else {
                        session.say(L08MembersCopy.writeFailed(result))
                    }
                }
            }
        ))
    }

    /// Confirmed remove: the row slides out (`clubs-a-leaving`, 400 ms) and then leaves the list.
    /// Swipe remove: the row goes at once and the undo capsule holds it for 4 s.
    private func askRemove(_ person: L08Person) {
        session.ask(L08Dialog(
            title: CheinCopy(zh: "移除 \(person.name.zh)？", en: "Remove \(person.name.en)?"),
            message: CheinCopy(zh: "移除后对方需要重新加入，已报名不会自动退款。", en: "They’ll need to rejoin after removal; existing sign-ups are not refunded automatically."),
            confirmTitle: CheinCopy(zh: "移除", en: "Remove"),
            cancelTitle: L08Strings.cancel,
            destructive: true,
            onConfirm: { remove(person, undo: false) }
        ))
    }

    private func remove(_ person: L08Person, undo: Bool) {
        guard let index = people.firstIndex(where: { $0.id == person.id }) else { return }
        let snapshot = people[index]
        if let data, let clubID {
            // Live: the write goes first (no undo window for a real removal); the row leaves once it is done.
            Task { @MainActor in
                let result: L08WriteResult = await data.removeMember(clubID: clubID, memberID: person.id)
                guard result == .done else {
                    session.say(L08MembersCopy.writeFailed(result))
                    return
                }
                withAnimation(CheinMotion.push) { _ = leaving.insert(person.id) }
                session.say(L08Strings.removed)
                try? await Task.sleep(for: .milliseconds(400))
                withAnimation(CheinMotion.push) {
                    people.removeAll { $0.id == person.id }
                    leaving.remove(person.id)
                }
            }
            return
        }
        if undo {
            withAnimation(CheinMotion.push) { _ = people.remove(at: index) }
            session.offerUndo(L08Strings.removed) {
                withAnimation(CheinMotion.push) { people.insert(snapshot, at: min(index, people.count)) }
            }
            return
        }
        withAnimation(CheinMotion.push) { _ = leaving.insert(person.id) }
        session.say(L08Strings.removed)
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(400))
            withAnimation(CheinMotion.push) {
                people.removeAll { $0.id == person.id }
                leaving.remove(person.id)
            }
        }
    }
}

enum L08MembersCopy {
    static func writeFailed(_ result: L08WriteResult) -> CheinCopy {
        switch result {
        case .done:
            return CheinCopy(zh: "已完成", en: "Done")
        case .signedOut:
            return CheinCopy(zh: "请先登录", en: "Please sign in first")
        case .rejected(let message):
            return message.map { (text: String) -> CheinCopy in L08LiveMap.server(text, english: "Not accepted. Try again later") }
                ?? CheinCopy(zh: "操作未通过，请稍后重试", en: "Not accepted. Try again later")
        case .notSent(let message):
            return message.map { (text: String) -> CheinCopy in L08LiveMap.server(text, english: "Not sent. Check your connection and try again") }
                ?? CheinCopy(zh: "没有发送，请检查网络后重试", en: "Not sent. Check your connection and try again")
        case .unknown:
            return CheinCopy(zh: "结果未确认，请稍后刷新查看", en: "Result not confirmed. Refresh later to check")
        }
    }
}

/// 我的 / 附近俱乐部 (`proto/pages/clubs-a/ops.js` › club-mine).
struct ClubMinePage: View {
    @EnvironmentObject private var session: L08Session
    @Environment(\.cheinLang) private var lang
    let state: String
    @State private var phase: String
    @State private var pushed: L08DtPush?
    @State private var pushes = 0
    /// Live mode only (`L08ClubsData`): `api/club/home`.
    @State private var home: L08LiveClubHome?
    @State private var liveStarted = false
    /// Live: creation is closed for this build (`createEligibility` says `.closed`): no 创建俱乐部 entry at all.
    @State private var createClosed = false

    private var data: L08ClubsData? { CheinData.resolve(L08ClubsData.self) }

    init(state: String) {
        self.state = state
        _phase = State(initialValue: CheinData.resolve(L08ClubsData.self) != nil ? "loading" : state)
    }

    private var mineRows: [L08LiveClub] { (home?.owned ?? []) + (home?.joined ?? []) }
    private var nearbyRows: [L08LiveClub] { home?.nearby ?? [] }

    /// The city of the nearby list (server text), nil when unknown.
    private var nearbyCity: CheinCopy? {
        guard data != nil else { return CheinCopy(zh: "上海", en: "Shanghai") }
        guard let city = nearbyRows.first(where: { !$0.city.isEmpty })?.city else { return nil }
        return L08LiveMap.copy(city)
    }

    /// `returned`: the page is shown again after a club's own page (joined or left there): a failed read says nothing.
    private func loadLive(quiet: Bool = false, returned: Bool = false) async {
        guard let data else { return }
        guard data.isSignedIn else {
            phase = "signed-out"
            return
        }
        if !quiet { phase = "loading" }
        let eligibility = await data.createEligibility()
        // A page opened over this one cancels the read: that is no failure, the return reads again.
        guard !Task.isCancelled else { return }
        if case .loaded(.closed) = eligibility { createClosed = true } else { createClosed = false }
        let result: CheinLoad<L08LiveClubHome> = await data.clubHome()
        guard !Task.isCancelled else { return }
        // Pull to refresh: a connection or server failure keeps the clubs on screen when the read fails.
        if quiet, case .failed(let message) = result, L08Refresh.keeps(message), home != nil {
            if !returned { session.say(L08Refresh.failed) }
            return
        }
        switch result {
        case .loaded(let value):
            home = value
            if value.owned.isEmpty && value.joined.isEmpty {
                phase = "mine-empty"
            } else if value.nearby.isEmpty {
                phase = "nearby-empty"
            } else {
                phase = "normal"
            }
        case .empty:
            home = L08LiveClubHome(owned: [], joined: [], nearby: [])
            phase = "mine-empty"
        case .failed(let message):
            switch message {
            case L08LiveFail.signedOut: phase = "signed-out"
            case L08LiveFail.forbidden: phase = "no-permission"
            default: phase = "error"
            }
        case .loading:
            phase = "loading"
        }
    }

    var body: some View {
        L08RsPage(title: CheinCopy(zh: "俱乐部", en: "Clubs"), forceBack: false, refresh: data == nil ? nil : { await loadLive(quiet: true) }) {
            // The bar gives the glass; a disc of their own would lie inside it, cut off.
            HStack(spacing: 0) {
                L08IconButton(symbol: "magnifyingglass", label: CheinCopy(zh: "搜索", en: "Search")) {
                    pushes += 1
                    pushed = L08DtPush(page: "search", state: "normal", params: ["scope": "club"], token: pushes)
                }
                if !createClosed {
                    L08IconButton(symbol: "plus", label: CheinCopy(zh: "创建俱乐部", en: "Create club")) { session.open("club-create") }
                }
            }
        } content: {
            content
        }
        .l08RsPushes($pushed)
        .task {
            guard data != nil else { return }
            // The task runs again when a page opened from here is closed: the clubs may have changed there.
            let first: Bool = !liveStarted
            liveStarted = true
            if first || home == nil { await loadLive() } else { await loadLive(quiet: true, returned: true) }
        }
    }

    @ViewBuilder private var content: some View {
        if phase == "loading" {
            L08RsSkeleton()
        } else if phase == "signed-out" {
            L08RsBox(
                symbol: "person",
                title: CheinCopy(zh: "登录后查看我的俱乐部", en: "Sign in to view my clubs"),
                actions: [L08RsBoxAction(title: L08RsCopy.logIn, run: { session.open("login") })]
            )
        } else if phase == "no-permission" {
            L08RsBox(
                symbol: "lock",
                title: CheinCopy(zh: "当前身份不能查看俱乐部", en: "Your current role can't view the club"),
                actions: [L08RsBoxAction(title: L08Strings.back, run: { session.back() })]
            )
        } else if phase == "error" {
            L08RsRetryBox(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "俱乐部列表加载失败", en: "Club list failed to load")) {
                if data != nil {
                    Task { @MainActor in await loadLive() }
                } else {
                    phase = "normal"
                }
            }
        } else {
            list
        }
    }

    @ViewBuilder private var list: some View {
        header(CheinCopy(zh: "我的", en: "Mine"), city: nil,
               link: CheinCopy(zh: "成为主理人", en: "Become a club host"), symbol: nil, page: "club-apply")
        if phase == "mine-empty" || (data != nil && mineRows.isEmpty) {
            L08RsBox(
                symbol: "person.2",
                title: CheinCopy(zh: "还没有俱乐部", en: "No clubs yet"),
                actions: createClosed ? [] : [L08RsBoxAction(title: CheinCopy(zh: "创建俱乐部", en: "Create club"), run: { session.open("club-create") })]
            )
        } else if data != nil {
            group {
                ForEach(Array(mineRows.enumerated()), id: \.element.id) { index, row in
                    clubRow(L08LiveMap.club(row), state: L08LiveMap.roleState(row), index: index)
                }
            }
        } else {
            group {
                clubRow(L08Data.bund, state: "owner", index: 0)
                clubRow(L08Data.creek, state: "normal", index: 1)
            }
        }
        // Live: `api/club/home` takes no city, so 切换城市 would change nothing (E): no link.
        header(CheinCopy(zh: "附近", en: "Nearby"), city: nearbyCity,
               link: data == nil ? CheinCopy(zh: "切换城市", en: "Switch city") : nil, symbol: "mappin", page: "city-picker")
        if phase == "nearby-empty" || (data != nil && nearbyRows.isEmpty) {
            L08RsBox(
                symbol: "mappin.and.ellipse",
                title: CheinCopy(zh: "本城还没有俱乐部", en: "No clubs in this city yet"),
                actions: [L08RsBoxAction(title: CheinCopy(zh: "成为主理人", en: "Become a club host"), run: { session.open("club-apply") })]
            )
        } else if data != nil {
            group {
                ForEach(Array(nearbyRows.enumerated()), id: \.element.id) { index, row in
                    clubRow(L08LiveMap.club(row), state: L08LiveMap.roleState(row), index: mineRows.count + index)
                }
            }
        } else {
            group {
                clubRow(L08Data.taste, state: "guest-review", index: 2)
                clubRow(L08Data.wukang, state: "guest", index: 3)
            }
        }
        Color.clear.frame(height: CheinSpace.titleToContent)
    }

    private func group<Inner: View>(@ViewBuilder _ inner: () -> Inner) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            inner()
        }
        .padding(.vertical, CheinRadius.xs * 0.75)
        .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
    }

    /// `.sec`: 20 pt title, the city in grey (hidden in English like `html[lang=en] .sec h3 span`), and a grey
    /// `button.link` on the right (我的 › 成为主理人, 附近 › 📍切换城市).
    private func header(_ title: CheinCopy, city: CheinCopy?, link: CheinCopy?, symbol: String?, page: String) -> some View {
        HStack(alignment: .center, spacing: CheinRadius.s) {
            HStack(alignment: .firstTextBaseline, spacing: CheinRadius.s) {
                L08Text(copy: title, style: .title3, weight: .semibold)
                if let city, !city.zh.isEmpty, lang == .zh {
                    L08Text(copy: city, style: .subhead, weight: .semibold, color: CheinPaper.ink3)
                }
            }
            Spacer(minLength: CheinSpace.side)
            if let link {
                Button { session.open(page) } label: {
                    HStack(spacing: CheinRadius.xs / 4) {
                        if symbol == "mappin" {
                            CheinPin(style: .footnote)
                        } else if let symbol {
                            Image(systemName: symbol)
                                .font(.chein(.footnote, weight: .semibold))
                        }
                        Text(link.text(lang))
                            .font(.chein(.subhead))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .foregroundStyle(CheinPaper.ink2)
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L08RsPress(scale: 0.96))
            }
        }
        .frame(minHeight: CheinHit.minimum)
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, -CheinRadius.s)
    }

    /// `.clubs-a-clubrow`: 64 pt logo (radius 16), name, members · policy, `r3.dot('live','主理人')`, chevron.
    private func clubRow(_ club: L08Club, state: String, index: Int) -> some View {
        Button { session.open("club-detail", state: state, clubID: club.id) } label: {
            HStack(spacing: CheinRadius.s) {
                L08Thumb(path: club.logo.isEmpty ? "clubs-a/d_logo.png" : club.logo, width: 64, height: 64, radius: CheinRadius.m)
                VStack(alignment: .leading, spacing: CheinRadius.xs / 2 - 1) {
                    L08Text(copy: club.name, style: .body, weight: .semibold)
                    // ops.js clubRow: 需审核 / 公开加入 (the detail header keeps 需审核加入).
                    L08Text(copy: CheinCopy(zh: "\(club.members) 名成员 · \(club.joinPolicy == 1 ? "需审核" : club.policy.zh)", en: "\(club.members) \(club.members == 1 ? "member" : "members") · \(club.policy.en)"), style: .footnote, color: CheinPaper.ink3)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if club.owner {
                    CheinPaperDot(L08Strings.host.text(lang), color: CheinPaper.ink, style: .subhead)
                }
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink3)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinRadius.s)
            .contentShape(Rectangle())
        }
        .buttonStyle(L08PressStyle())
        // One element that reads the name, members · policy and 主理人, not only the name.
        .accessibilityElement(children: .combine)
        .l08RsRise(index)
    }
}

/// 俱乐部勋章 (`proto/pages/clubs-a/ops.js` › club-badges).
struct ClubBadgesPage: View {
    @EnvironmentObject private var session: L08Session
    @Environment(\.cheinLang) private var lang
    let state: String
    @State private var phase: String
    @State private var badges: [L08Badge]
    @State private var stale: Bool
    @State private var createUnknown: Bool
    @State private var name = ""
    @State private var about = ""
    @State private var nameError: CheinCopy?
    @State private var createError = false
    @State private var failLong = true
    @State private var creating = false
    @State private var granting: String?
    @State private var created = 0
    @State private var sheet: L08BadgeSheet?
    /// Live mode only (`L08ClubsData`): the club, its badge board, the grant roster and the pending second confirmation.
    let clubID: String?
    @State private var liveBoard: L08LiveBadgeBoard?
    @State private var liveStarted = false
    @State private var liveNotice: String?
    @State private var liveMembers: [L08Person] = []
    @State private var membersPhase = "loading"
    @State private var pop: L08Dialog?
    /// Live: readable copy for a failed read (signed out / offline) instead of the provider's fail code.
    @State private var liveFail: CheinCopy?
    /// Live: the club's name: the opening club page's hand-over (`L08OpLaunch.clubName`), else read once with
    /// `clubDetail` (opened directly). Nothing under the title until it is known.
    @State private var liveClubName: CheinCopy?

    private var data: L08ClubsData? { CheinData.resolve(L08ClubsData.self) }

    /// `handOver`: false on the lane's root page (opened directly), which reads no name handed over in the lane.
    init(state: String, clubID: String? = nil, handOver: Bool = true) {
        self.state = state
        self.clubID = clubID
        let live = CheinData.resolve(L08ClubsData.self) != nil
        _liveClubName = State(initialValue: handOver ? L08OpLaunch.clubName : nil)
        _phase = State(initialValue: live ? "loading" : state)
        _badges = State(initialValue: live || state == "empty" ? [] : L08Badge.samples)
        _stale = State(initialValue: !live && state == "stale")
        _createUnknown = State(initialValue: !live && state == "create-unknown")
    }

    /// Live: create / grant only when the flow says the viewer owns the club and writes are open.
    private var owner: Bool { data == nil ? state != "member" : liveBoard?.canManage == true }

    /// Opened without the club page's hand-over: the club's name, read once.
    private func readClubName(_ data: L08ClubsData, clubID: String) async {
        guard liveClubName == nil, case .loaded(let club) = await data.clubDetail(clubID: clubID) else { return }
        let name: CheinCopy = L08LiveMap.copy(club.name)
        if !name.zh.isEmpty { liveClubName = name }
    }

    private func loadLive(quiet: Bool = false) async {
        guard let data else { return }
        guard data.isSignedIn else {
            liveFail = nil
            phase = "signed-out"
            return
        }
        guard let clubID, !clubID.isEmpty else {
            liveFail = nil
            phase = "error"
            return
        }
        liveFail = nil
        if liveBoard == nil { phase = "loading" }
        let result: CheinLoad<L08LiveBadgeBoard> = await data.clubBadges(clubID: clubID)
        // Pull to refresh: a connection or server failure keeps the badges on screen when the read fails.
        if quiet, case .failed(let message) = result, L08Refresh.keeps(message), liveBoard != nil {
            session.say(L08Refresh.failed)
            return
        }
        switch result {
        case .loaded(let board):
            liveBoard = board
            badges = board.badges.map { (badge: L08LiveBadge) -> L08Badge in
                L08Badge(id: badge.id, name: L08LiveMap.copy(badge.name),
                         detail: L08LiveMap.copy(badge.detail.isEmpty ? "" : badge.detail + " · "), count: 0, counted: false)
            }
            liveNotice = board.notice
            stale = board.notice != nil
            phase = "normal"
            await readClubName(data, clubID: clubID)
        case .empty:
            badges = []
            phase = "normal"
            await readClubName(data, clubID: clubID)
        case .failed(let message):
            // Fail codes (`L08LiveFail.*`) are never shown as text.
            let codes: [String] = [L08LiveFail.unavailable, L08LiveFail.signedOut, L08LiveFail.forbidden, L08LiveFail.gone, L08LiveFail.offline]
            liveNotice = codes.contains(message) ? nil : message
            if message == L08LiveFail.signedOut {
                liveFail = nil
                phase = "signed-out"
                return
            } else if message == L08LiveFail.offline {
                liveFail = CheinCopy(zh: "检查网络后重试", en: "Check your network and retry")
            } else {
                liveFail = nil
            }
            phase = "error"
        case .loading:
            // Another read of this board is already running and will answer: badges on screen stay.
            if liveBoard == nil { phase = "loading" }
        }
    }

    /// Live grant sheet: fresh owner check + roster from the badge flow.
    private func loadMembers(_ badgeID: String) {
        guard let data, let board = liveBoard else { return }
        membersPhase = "loading"
        liveMembers = []
        Task { @MainActor in
            switch await data.badgeMembers(clubID: board.clubID, badgeID: badgeID) {
            case .loaded(let rows):
                liveMembers = rows.map { (row: L08LiveBadgeMember) -> L08Person in
                    L08Person(id: row.id, name: L08LiveText.person(row.name), role: row.owner ? "owner" : "member", level: 0,
                              joined: CheinCopy(zh: "成员", en: "Member"), avatar: row.avatarURL)
                }
                membersPhase = "normal"
            case .empty:
                membersPhase = "empty"
            case .failed, .loading:
                membersPhase = "error"
            }
        }
    }

    private func liveWriteNote(_ result: L08BadgeWriteResult) -> CheinCopy {
        switch result {
        case .done(let message):
            return message.map { (text: String) -> CheinCopy in L08LiveMap.server(text, english: "Done") } ?? CheinCopy(zh: "已完成", en: "Done")
        case .signedOut:
            return CheinCopy(zh: "请先登录", en: "Please sign in first")
        case .needsReview(let message), .notSent(let message):
            return message.map { (text: String) -> CheinCopy in L08LiveMap.server(text, english: "Not completed. Refresh and try again") }
                ?? CheinCopy(zh: "没有完成，请刷新后重试", en: "Not completed. Refresh and try again")
        case .unknown(let message):
            return message.map { (text: String) -> CheinCopy in L08LiveMap.server(text, english: "Result not confirmed. It won't be resubmitted automatically") }
                ?? CheinCopy(zh: "结果未确认，不会自动重复提交", en: "Result not confirmed. It won't be resubmitted automatically")
        }
    }

    var body: some View {
        // Live: the board carries no club name; the opening club page hands it over (L08OpLaunch.clubName).
        let subtitle: CheinCopy? = data == nil ? L08Data.bund.name : liveClubName
        return L08RsPage(title: CheinCopy(zh: "俱乐部勋章", en: "Club badges"), subtitle: subtitle,
                         refresh: data == nil ? nil : { await loadLive(quiet: true) }) {
            if phase == "loading" {
                L08RsSkeleton()
            } else if phase == "signed-out" {
                L08RsBox(
                    symbol: "person",
                    title: CheinCopy(zh: "登录后查看勋章", en: "Sign in to view badges"),
                    actions: [L08RsBoxAction(title: L08RsCopy.logIn, run: { session.open("login") })]
                )
            } else if phase == "error" {
                L08RsRetryBox(
                    symbol: "exclamationmark.triangle",
                    title: CheinCopy(zh: "加载失败", en: "Couldn't load"),
                    detail: liveFail ?? liveNotice.map { (text: String) -> CheinCopy in L08LiveMap.server(text, english: "Couldn't load. Try again.") } ?? L08RsCopy.hiccup,
                    showsBack: true
                ) {
                    if data != nil {
                        Task { @MainActor in await loadLive() }
                    } else {
                        phase = "normal"
                    }
                }
            } else {
                list
            }
        }
        .animation(CheinMotion.push, value: stale)
        .animation(CheinMotion.push, value: createUnknown)
        .animation(CheinMotion.push, value: badges.map(\.id))
        .l08Pop($pop)
        .cheinHaptic(.success, trigger: created)
        .task {
            guard data != nil, !liveStarted else { return }
            liveStarted = true
            await loadLive()
        }
        .sheet(item: $sheet) { item in
            badgeSheet(item)
                // A typed name or description: swipe-down asks before it is lost.
                .cheinDirtyGuard(Binding<Bool>(get: { badgeDraft(item) }, set: { _ in }))
                .cheinPresentation(.tall)
                .interactiveDismissDisabled(creating || granting != nil)
        }
    }

    private func badgeDraft(_ item: L08BadgeSheet) -> Bool {
        guard case .create = item else { return false }
        return !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !about.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    @ViewBuilder private var list: some View {
        if !stale, let board = liveBoard, board.unconfirmed {
            L08RsErrorNote(
                title: CheinCopy(zh: "上次操作的结果未确认", en: "Last result not confirmed"),
                detail: board.canManage
                    ? CheinCopy(zh: "请先核对下面的勋章和成员，再继续", en: "Check the badges and members first")
                    : CheinCopy(zh: "请稍后刷新查看", en: "Refresh in a few minutes"),
                action: CheinCopy(zh: "刷新", en: "Refresh")
            ) {
                Task { @MainActor in await loadLive() }
            }
            .transition(.opacity)
        }
        if stale {
            L08RsErrorNote(
                title: CheinCopy(zh: "列表没刷新成功", en: "List didn't refresh"),
                detail: liveNotice.map { (text: String) -> CheinCopy in L08LiveMap.server(text, english: "Showing badges from last load") }
                    ?? CheinCopy(zh: "显示的是上次读取的勋章", en: "Showing badges from last load"),
                action: L08Strings.retry
            ) {
                if data != nil {
                    Task { @MainActor in await loadLive() }
                    return
                }
                stale = false
                session.say(CheinCopy(zh: "已刷新", en: "Refreshed"))
            }
            .transition(.opacity)
        }
        if createUnknown {
            L08RsErrorNote(
                title: CheinCopy(zh: "创建结果未确认", en: "The create result isn't confirmed"),
                detail: CheinCopy(zh: "网络中断，结果未确认，正在刷新列表，确认前不能再次提交", en: "The network dropped and the result isn't confirmed. The list is refreshing. Don't submit again until you've checked."),
                action: CheinCopy(zh: "我已确认", en: "I've checked"),
                delay: 0
            ) {
                createUnknown = false
            }
            .transition(.opacity)
        }
        if owner {
            L08RsWideButton(symbol: "plus", title: CheinCopy(zh: "创建勋章", en: "Create badge"), haptic: .light) { openCreate() }
                .opacity(createUnknown ? 0.4 : 1)
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinRadius.xs / 2)
                .l08RsRise()
        }
        if badges.isEmpty {
            L08RsBox(
                symbol: "medal",
                title: CheinCopy(zh: "还没有俱乐部勋章", en: "No club badges yet"),
                detail: owner ? CheinCopy(zh: "创建一枚，颁给为俱乐部出力的成员", en: "Create one to award members who help the club") : nil
            )
            .transition(.opacity)
        } else {
            Text(CheinCopy(zh: "全部勋章 · \(badges.count) 枚", en: "All badges · \(badges.count)").text(lang))
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinPaper.ink2)
                .contentTransition(.numericText())
                .padding(.horizontal, CheinSpace.side + CheinRadius.m)
                .padding(.top, CheinRadius.xs)
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(badges.enumerated()), id: \.element.id) { index, badge in
                    if index > 0 {
                        Divider().overlay(CheinColor.secondaryFill).padding(.leading, CheinRadius.s + CheinRadius.xs / 4)
                    }
                    badgeRow(badge)
                        .l08RsRise(index)
                        .transition(.asymmetric(insertion: .move(edge: .top).combined(with: .opacity), removal: .opacity))
                }
            }
            .padding(.vertical, CheinRadius.xs * 0.75)
            .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.card))
            .padding(.horizontal, CheinSpace.side)
        }
    }

    /// `.clubs-a-badge`: 44 pt vermilion seal tile (radius 10, `--r3-seal` / `--r3-on-seal`), name, "说明 · 已颁发 N 人", white 颁发 mini.
    private func badgeRow(_ badge: L08Badge) -> some View {
        HStack(spacing: CheinRadius.s) {
            Image(systemName: "medal.fill")
                .font(.chein(.title3, weight: .semibold))
                .foregroundStyle(CheinPaper.onSeal)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(CheinPaper.seal, in: CheinRadius.continuous(CheinRadius.xs + 2))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                L08Text(copy: badge.name, style: .body, weight: .semibold)
                Text(badge.counted
                    ? CheinCopy(zh: "\(badge.detail.zh)已颁发 \(badge.count) 人", en: "\(badge.detail.en)Awarded to \(badge.count)").text(lang)
                    : CheinCopy(zh: String(badge.detail.zh.dropLast(3)), en: String(badge.detail.en.dropLast(3))).text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinPaper.ink3)
                    .fixedSize(horizontal: false, vertical: true)
                    .contentTransition(.numericText())
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if owner {
                L08RsMini(
                    title: CheinCopy(zh: "颁发", en: "Award"),
                    tone: .primary,
                    haptic: .selection,
                    label: CheinCopy(zh: "把 \(badge.name.zh) 颁给成员", en: "Award \(badge.name.en) to a member")
                ) {
                    sheet = .grant(badge.id)
                    if data != nil { loadMembers(badge.id) }
                }
            }
        }
        .padding(.horizontal, CheinRadius.s + CheinRadius.xs / 4)
        .padding(.vertical, CheinRadius.s)
        .frame(minHeight: CheinSpace.rowHeight)
        .accessibilityElement(children: .contain)
    }

    private func openCreate() {
        if createUnknown {
            session.say(CheinCopy(zh: "先核对上次的创建结果", en: "Check the last create result first"))
            return
        }
        name = ""
        about = ""
        nameError = nil
        createError = false
        creating = false
        sheet = .create
    }

    @ViewBuilder private func badgeSheet(_ item: L08BadgeSheet) -> some View {
        switch item {
        case .create: createSheet
        case .grant(let id): grantSheet(id)
        }
    }

    private var createReady: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty && !creating
    }

    private var createSheet: some View {
        L08RsSheetFrame(title: CheinCopy(zh: "创建勋章", en: "Create badge"), onClose: { sheet = nil }) {
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    L08RsField(
                        label: CheinCopy(zh: "勋章名", en: "Badge name"),
                        placeholder: CheinCopy(zh: "例如：开荒元老", en: "e.g. Founding veteran"),
                        text: $name,
                        limit: 12,
                        error: nameError
                    )
                    .onChange(of: name) { _, _ in
                        if nameError != nil { withAnimation(CheinMotion.press) { nameError = nil } }
                    }
                    L08RsField(
                        label: CheinCopy(zh: "说明（选填）", en: "Description (optional)"),
                        placeholder: CheinCopy(zh: "这枚勋章颁给谁、为什么", en: "Who this badge is for and why"),
                        text: $about,
                        limit: 60,
                        multiline: true,
                        showsCount: false
                    )
                    if createError {
                        L08RsErrorNote(
                            title: CheinCopy(zh: "勋章没有创建", en: "Badge wasn't created"),
                            detail: CheinCopy(zh: "名称超过 6 个字时服务端拒绝了一次，请再试", en: "The server rejected a name over 6 characters once. Please try again.")
                        )
                        .padding(.horizontal, -CheinSpace.side)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinSpace.side)
                .animation(CheinMotion.push, value: createError)
                .animation(CheinMotion.push, value: nameError)
            }
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                createButton
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, CheinSpace.side)
                    .cheinBottomFade(ground: CheinColor.surface)
            }
        }
    }

    /// The sheet's `btn primary` 创建: spins for 900 ms (`A.busy`).
    private var createButton: some View {
        ZStack {
            CheinButton(CheinCopy(zh: "创建", en: "Create").text(lang), haptic: .light) { createBadge() }
                .opacity(creating ? 0 : (createReady ? 1 : 0.38))
            if creating {
                ProgressView()
                    .tint(CheinPaper.onPrimary)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                    .background(CheinPaper.primary, in: Capsule())
            }
        }
        .padding(.top, CheinRadius.xs / 2)
    }

    private func grantSheet(_ id: String) -> some View {
        let badge = badges.first(where: { $0.id == id })
        return L08RsSheetFrame(title: CheinCopy(zh: "颁给谁？", en: "Award to whom?"), onClose: { sheet = nil }) {
            ScrollView {
                VStack(alignment: .leading, spacing: CheinRadius.s) {
                    if let badge {
                        L08Text(copy: CheinCopy(zh: "勋章：\(badge.name.zh)", en: "Badge: \(badge.name.en)"), style: .subhead, color: CheinPaper.ink2)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                            .padding(.top, -CheinRadius.xs)
                    }
                    if data != nil && membersPhase != "normal" {
                        grantState(id)
                    }
                    VStack(spacing: 0) {
                        ForEach(Array(grantPeople.enumerated()), id: \.element.id) { index, person in
                            if index > 0 {
                                Divider().overlay(CheinColor.secondaryFill).padding(.leading, CheinSpace.side * 2 + CheinHit.minimum - CheinRadius.s)
                            }
                            grantRow(id, person: person)
                                .l08RsRise(index, step: 0.04)
                        }
                    }
                    .padding(.vertical, CheinRadius.xs * 0.75)
                    .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.card))
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinSpace.side)
            }
        }
    }

    private var grantPeople: [L08Person] { data == nil ? L08Data.people : liveMembers }

    @ViewBuilder private func grantState(_ id: String) -> some View {
        if membersPhase == "loading" {
            ProgressView()
                .tint(CheinPaper.ink2)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
        } else if membersPhase == "empty" {
            L08Text(copy: CheinCopy(zh: "还没有可以颁发的成员", en: "No members to award yet"), style: .subhead, color: CheinPaper.ink2)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
        } else {
            L08RsErrorNote(
                title: CheinCopy(zh: "成员列表加载失败", en: "Couldn't load members"),
                detail: L08RsCopy.hiccup,
                action: L08Strings.retry
            ) { loadMembers(id) }
            .padding(.horizontal, -CheinSpace.side)
        }
    }

    /// Live grant after the second confirmation; the journalled original request decides the outcome.
    private func liveGrant(_ badgeID: String, to person: L08Person) {
        guard let data, let board = liveBoard, granting == nil else { return }
        granting = person.id
        Task { @MainActor in
            let result: L08BadgeWriteResult = await data.grantBadge(clubID: board.clubID, badgeID: badgeID, memberID: person.id)
            granting = nil
            sheet = nil
            if case .done = result {
                created += 1
                session.say(CheinCopy(zh: "勋章已颁发", en: "Badge awarded"))
            } else {
                session.say(liveWriteNote(result))
            }
            await loadLive()
        }
    }

    private func grantRow(_ id: String, person: L08Person) -> some View {
        Button { grant(id, to: person) } label: {
            HStack(spacing: CheinRadius.s) {
                L08RsAvatar(name: person.name, size: CheinHit.minimum - CheinRadius.s, path: person.avatar)
                VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                    L08Text(copy: person.name, style: .body, weight: .semibold)
                    L08Text(copy: person.role == "owner" ? L08Strings.host : person.joined, style: .footnote, color: CheinPaper.ink3)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if granting == person.id {
                    ProgressView().controlSize(.small).tint(CheinPaper.ink2)
                } else {
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink3)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinSpace.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(L08PressStyle())
        .disabled(granting != nil)
        .opacity(granting != nil && granting != person.id ? 0.6 : 1)
        .accessibilityLabel(Text(CheinCopy(zh: "颁给 \(person.name.zh)", en: "Award to \(person.name.en)").text(lang)))
    }

    private func grant(_ id: String, to person: L08Person) {
        guard granting == nil, let badge = badges.first(where: { $0.id == id }) else { return }
        sheet = nil
        let ticket = id
        let member = person
        let badgeName = badge.name
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(320))
            pop = L08Dialog(
                title: CheinCopy(zh: "把「\(badgeName.zh)」颁给 \(member.name.zh)？", en: "Award “\(badgeName.en)” to \(member.name.en)?"),
                message: CheinCopy(zh: "颁发后对方会拿到这枚俱乐部勋章。", en: "They receive this club badge."),
                confirmTitle: CheinCopy(zh: "颁发勋章", en: "Award badge"),
                cancelTitle: L08Strings.cancel,
                destructive: false,
                onConfirm: {
                    if data != nil {
                        liveGrant(ticket, to: member)
                    } else {
                        finishGrant(ticket)
                    }
                }
            )
        }
    }

    private func finishGrant(_ id: String) {
        granting = id
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(600))
            granting = nil
            withAnimation(CheinMotion.push) {
                if let index = badges.firstIndex(where: { $0.id == id }) { badges[index].count += 1 }
            }
            created += 1
            session.say(CheinCopy(zh: "勋章已颁发", en: "Badge awarded"))
        }
    }

    private func createBadge() {
        guard !creating else { return }
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        let detail = about.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            withAnimation(CheinMotion.press) { nameError = CheinCopy(zh: "请填写勋章名", en: "Enter a badge name") }
            return
        }
        if badges.contains(where: { $0.name.zh == trimmed || $0.name.en == trimmed }) {
            withAnimation(CheinMotion.press) { nameError = CheinCopy(zh: "已有同名勋章", en: "A badge with this name already exists") }
            return
        }
        createError = false
        creating = true
        if let data, let board = liveBoard {
            Task { @MainActor in
                let result: L08BadgeWriteResult = await data.createBadge(clubID: board.clubID, name: trimmed, about: detail)
                creating = false
                if case .done = result {
                    sheet = nil
                    created += 1
                    session.say(CheinCopy(zh: "勋章已创建", en: "Badge created"))
                    await loadLive()
                } else {
                    session.say(liveWriteNote(result))
                    if case .unknown = result {
                        sheet = nil
                        await loadLive()
                    }
                }
            }
            return
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(900))
            creating = false
            if failLong && trimmed.count > 6 {
                failLong = false
                createError = true
                return
            }
            sheet = nil
            try? await Task.sleep(for: .milliseconds(240))
            withAnimation(CheinMotion.push) {
                badges.insert(L08Badge(id: UUID().uuidString, name: CheinCopy(zh: trimmed, en: trimmed), detail: CheinCopy(zh: detail.isEmpty ? "" : detail + " · ", en: detail.isEmpty ? "" : detail + " · "), count: 0), at: 0)
            }
            created += 1
            session.say(CheinCopy(zh: "勋章已创建", en: "Badge created"))
        }
    }
}

struct L08Badge: Identifiable {
    let id: String
    var name: CheinCopy
    var detail: CheinCopy
    var count: Int
    /// False for live badges: the server sends no award count, so the row shows only the description.
    var counted: Bool = true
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
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.cheinLang) private var lang
    let state: String
    @State private var phase: String
    @State private var open: Set<String> = []
    /// Team id → how many 60 pt skeleton blocks show while its body loads (2 on open, 1 on retry).
    @State private var loading: [String: Int] = [:]
    @State private var requests: [String: UUID] = [:]
    @State private var failed: Set<String> = []
    @State private var failOnce = true
    /// Live: the club's own cover, for a team the server sends without a picture (read once, when one needs it).
    @State private var clubCover: String?
    @State private var refreshing: Bool
    @State private var stale: Bool
    @State private var search = false
    @State private var token = UUID()
    @State private var pushed: L08DtPush?
    @State private var pushes = 0
    /// Live mode only (`L08ClubsData`): the roster board, each opened team's detail, and registrant avatars.
    let clubID: String?
    @State private var board: L08EnrollBoard?
    @State private var liveTeams: [L08RsTeam] = []
    @State private var liveDetail: [String: L08RsTeam] = [:]
    @State private var liveAvatars: [String: String] = [:]
    @State private var noClub = false
    @State private var liveStarted = false

    private var data: L08ClubsData? { CheinData.resolve(L08ClubsData.self) }

    init(state: String, clubID: String? = nil) {
        self.state = state
        self.clubID = clubID
        // Live: start on the skeleton (not an empty list) until the roster board has been read.
        _phase = State(initialValue: CheinData.resolve(L08ClubsData.self) != nil ? "loading" : state)
        _refreshing = State(initialValue: state == "refreshing")
        _stale = State(initialValue: state == "stale")
    }

    private var teams: [L08RsTeam] {
        data == nil ? L08RsTeam.all : liveTeams.map { liveDetail[$0.id] ?? $0 }
    }

    private var clubName: CheinCopy {
        guard data != nil else { return L08Data.bund.name }
        let name = board?.clubName ?? ""
        return CheinCopy(zh: name, en: name)
    }

    private var subtitle: CheinCopy {
        let name = clubName
        if name.zh.isEmpty { return CheinCopy(zh: "\(teams.count) 个团", en: cheinCount(teams.count, "group", "groups")) }
        return CheinCopy(zh: "\(name.zh) · \(teams.count) 个团", en: "\(name.en) · " + cheinCount(teams.count, "group", "groups"))
    }

    private var showsList: Bool {
        !["loading", "signed-out", "no-permission", "error", "offline", "empty"].contains(phase)
    }

    var body: some View {
        L08RsPage(
            title: CheinCopy(zh: "报名名册", en: "Sign-up roster"),
            subtitle: showsList ? subtitle : nil,
            refresh: data == nil ? nil : { await loadBoard(quiet: true) }
        ) {
            L08IconButton(symbol: "magnifyingglass", label: CheinCopy(zh: "搜索报名人", en: "Search registrants")) { search = true }
        } content: {
            if phase == "loading" {
                L08RsSkeleton()
            } else if phase == "signed-out" {
                L08RsBox(
                    symbol: "person",
                    title: CheinCopy(zh: "登录后查看报名名册", en: "Sign in to view the sign-up roster"),
                    actions: [L08RsBoxAction(title: L08RsCopy.logIn, run: { session.open("login") })]
                )
            } else if phase == "no-permission" {
                L08RsBox(
                    symbol: "lock",
                    title: CheinCopy(zh: "没有权限查看报名名册", en: "No permission to view the sign-up roster"),
                    detail: CheinCopy(zh: "仅主理人或管理员可查看报名名册", en: "Only the club host or admins can view the sign-up roster"),
                    actions: [L08RsBoxAction(title: CheinCopy(zh: "回到俱乐部", en: "Back to the club"), run: { session.back() })]
                )
            } else if phase == "error" || phase == "offline" {
                L08RsRetryBox(
                    symbol: phase == "offline" ? "wifi.slash" : "exclamationmark.triangle",
                    title: phase == "offline" ? CheinCopy(zh: "网络连接失败", en: "Network connection failed") : CheinCopy(zh: "报名名册加载失败", en: "Couldn't load sign-up roster")
                ) {
                    if data != nil {
                        Task { @MainActor in await loadBoard() }
                    } else {
                        phase = "normal"
                    }
                }
            } else if phase == "empty" {
                L08RsBox(
                    symbol: "flag",
                    title: noClub
                        ? CheinCopy(zh: "你还没有自己的俱乐部", en: "You don't have a club yet")
                        : CheinCopy(zh: "还没有城市定向团", en: "No City Orienteering groups yet"),
                    detail: clubName.zh.isEmpty ? nil : clubName,
                    actions: [L08RsBoxAction(title: CheinCopy(zh: "回到俱乐部", en: "Back to the club"), run: { session.back() })]
                )
            } else {
                list
            }
        }
        .animation(CheinMotion.push, value: open)
        .animation(CheinMotion.push, value: loading)
        .animation(CheinMotion.push, value: failed)
        .animation(CheinMotion.push, value: refreshing)
        .animation(CheinMotion.push, value: stale)
        .sheet(isPresented: $search) {
            L08RsRosterSearch(teams: teams, onClose: { search = false }) { reg in
                search = false
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(320))
                    checkin(registration: registrationID(reg), redeemed: true)
                }
            }
            .cheinPresentation(.tall)
        }
        .task {
            // Runs again when the sign-in page closes: a signed-out roster reads again.
            guard data != nil, !liveStarted || phase == "signed-out" else { return }
            liveStarted = true
            await loadBoard()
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
        .onDisappear {
            token = UUID()
            open.subtract(loading.keys)
            loading.removeAll()
            requests.removeAll()
        }
        .l08RsPushes($pushed)
    }

    /// `data-push="club-checkin" data-params={registrationId} data-pstate`: the 核销 page of the club-office lane.
    private func checkin(registration: String, redeemed: Bool) {
        pushes += 1
        var params: [String: String] = ["registrationId": registration]
        if let club: String = board?.clubID ?? clubID { params["clubId"] = club }
        pushed = L08DtPush(page: CheinLink.to("club-checkin"), state: redeemed ? "normal" : "pending", params: params, token: pushes)
    }

    /// The prototype numbers registrations by their position inside their ticket (`j + 1`).
    private func registrationID(_ reg: L08RsReg) -> String {
        if data != nil { return reg.id }
        for team in teams {
            for ticket in team.tickets {
                if let index = ticket.regs.firstIndex(where: { $0.id == reg.id }) { return String(index + 1) }
            }
        }
        return "1"
    }

    @ViewBuilder private var list: some View {
        if refreshing {
            HStack(spacing: CheinRadius.xs) {
                ProgressView().controlSize(.small).tint(CheinPaper.ink2)
                L08Text(copy: CheinCopy(zh: "正在更新报名名册…", en: "Updating sign-up roster…"), style: .footnote, weight: .semibold, color: CheinPaper.ink2)
            }
            .padding(.horizontal, CheinRadius.s)
            .frame(minHeight: CheinSpace.sectionTop)
            .background(CheinPaper.card, in: Capsule())
            .padding(.horizontal, CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .transition(.scale(scale: 0.9, anchor: .leading).combined(with: .opacity))
            .accessibilityElement(children: .combine)
        }
        if stale {
            L08RsErrorNote(
                title: CheinCopy(zh: "报名名册暂未更新", en: "Sign-up roster not updated yet"),
                detail: CheinCopy(zh: "显示的是 3 分钟前的名册", en: "Showing the roster from 3 minutes ago"),
                action: CheinCopy(zh: "重试更新", en: "Retry update")
            ) {
                stale = false
                session.say(CheinCopy(zh: "名册已更新", en: "Roster updated"))
            }
            .transition(.opacity)
        }
        ForEach(Array(teams.enumerated()), id: \.element.id) { index, team in
            teamCard(team)
                .l08RsRise(index, step: 0.07)
        }
    }

    private func teamCard(_ team: L08RsTeam) -> some View {
        let isOpen = open.contains(team.id)
        return VStack(alignment: .leading, spacing: 0) {
            Button { toggle(team.id) } label: {
                // At accessibility sizes the picture sits over the name instead of squeezing it.
                let layout: AnyLayout = typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.s))
                    : AnyLayout(HStackLayout(alignment: .center, spacing: CheinRadius.s))
                layout {
                    L08Thumb(path: teamPicture(team), width: 91, height: 91, radius: CheinRadius.s)
                    VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                        L08Text(copy: team.name, style: .body, weight: .bold)
                        L08Text(copy: teamLine(team), style: .footnote, color: CheinPaper.ink3)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.right")
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink3)
                        .rotationEffect(.degrees(isOpen ? 90 : 0))
                        .animation(CheinMotion.pop, value: isOpen)
                        .frame(width: CheinHit.minimum / 2, height: CheinHit.minimum)
                        .accessibilityHidden(true)
                }
                .padding(CheinRadius.s + CheinRadius.xs / 4)
                .contentShape(Rectangle())
            }
            .buttonStyle(L08PressStyle())
            .foregroundStyle(CheinPaper.ink)
            // Name, date and sign-ups are read; what the tap does is the hint.
            .accessibilityElement(children: .combine)
            .accessibilityValue(Text(isOpen ? CheinCopy(zh: "已展开", en: "Expanded").text(lang) : CheinCopy(zh: "已收起", en: "Collapsed").text(lang)))
            .accessibilityHint(Text(CheinCopy(zh: "展开或收起报名详情", en: "Shows or hides the sign-up details").text(lang)))
            .cheinHaptic(.selection, trigger: isOpen)
            if isOpen {
                teamBody(team)
                    .padding(.horizontal, CheinRadius.s + CheinRadius.xs / 4)
                    .padding(.bottom, CheinRadius.s + CheinRadius.xs / 4)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.m))
        .clipShape(CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
    }

    @ViewBuilder private func teamBody(_ team: L08RsTeam) -> some View {
        if let blocks = loading[team.id] {
            VStack(spacing: CheinRadius.xs) {
                ForEach(0..<blocks, id: \.self) { _ in
                    CheinRadius.continuous(CheinRadius.s)
                        .fill(CheinColor.secondaryFill)
                        .frame(height: CheinSpace.rowHeight - CheinRadius.xs / 4)
                }
            }
            .transition(.opacity)
        } else if failed.contains(team.id) {
            L08RsErrorNote(title: CheinCopy(zh: "报名详情加载失败", en: "Couldn't load sign-up details"), action: L08Strings.retry, delay: 0) {
                if data != nil {
                    loadDetail(team.id, blocks: 1)
                } else {
                    reveal(team.id, fail: false, blocks: 1)
                }
            }
            .padding(.horizontal, -CheinSpace.side)
        } else {
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                L08Text(copy: team.summary, style: .footnote, color: CheinPaper.ink2)
                ForEach(team.money) { row in money(row) }
                if team.tickets.isEmpty {
                    L08Text(copy: CheinCopy(zh: "该团暂无票种", en: "This group has no ticket types yet"), style: .footnote, color: CheinPaper.ink3)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, CheinRadius.xs)
                } else {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(team.tickets) { item in ticket(item) }
                    }
                }
            }
            .l08RsRise()
        }
    }

    private func toggle(_ id: String) {
        if open.contains(id) {
            open.remove(id)
            requests[id] = nil
            loading[id] = nil
            return
        }
        open.insert(id)
        if data != nil {
            if liveDetail[id] == nil { loadDetail(id, blocks: 2) }
            return
        }
        reveal(id, fail: id == "t2" && failOnce)
    }

    private func reveal(_ id: String, fail: Bool, blocks: Int = 2) {
        let request = UUID()
        requests[id] = request
        failed.remove(id)
        loading[id] = blocks
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(600))
            guard requests[id] == request else { return }
            requests[id] = nil
            loading[id] = nil
            if fail {
                failOnce = false
                failed.insert(id)
            }
        }
    }

    private func money(_ row: L08RsMoney) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
            HStack(spacing: CheinRadius.xs) {
                L08Text(copy: row.title, style: .caption, weight: .bold)
                if row.cancelled {
                    L08RsTag(copy: CheinCopy(zh: "已取消", en: "Canceled"))
                }
            }
            L08RsWrap(spacing: CheinRadius.s) {
                L08Text(copy: CheinCopy(zh: "实收 \(row.received)", en: "Received \(row.received)"), style: .caption, color: CheinPaper.ink3)
                L08Text(copy: CheinCopy(zh: "已退 \(row.refunded)", en: "Refunded \(row.refunded)"), style: .caption, color: CheinPaper.ink3)
                L08Text(copy: CheinCopy(zh: "实收减退款 \(row.net)", en: "Received minus refunds \(row.net)"), style: .caption, weight: .semibold, color: CheinPaper.ink)
            }
        }
        .padding(.horizontal, CheinRadius.s)
        .padding(.vertical, CheinRadius.s - CheinRadius.xs / 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinPaper.ground.opacity(0.6), in: CheinRadius.continuous(CheinRadius.s))
    }

    private func ticket(_ item: L08RsTicket) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Divider().overlay(CheinColor.secondaryFill)
            HStack(alignment: .firstTextBaseline) {
                L08Text(copy: item.name, style: .subhead, weight: .semibold)
                Spacer(minLength: CheinSpace.side)
                L08Text(copy: item.count, style: .footnote, color: CheinPaper.ink2)
            }
            .padding(.top, CheinRadius.s)
            .padding(.bottom, CheinRadius.xs / 2)
            if item.regs.isEmpty {
                L08Text(copy: CheinCopy(zh: "还没有人报名", en: "Nobody has signed up yet"), style: .footnote, color: CheinPaper.ink3)
                    .padding(.vertical, CheinRadius.xs)
            }
            ForEach(Array(item.regs.enumerated()), id: \.element.id) { index, reg in
                HStack(spacing: CheinRadius.s) {
                    Button { checkin(registration: registrationID(reg), redeemed: true) } label: {
                        HStack(spacing: CheinRadius.s) {
                            L08RsAvatar(name: reg.name, size: CheinHit.minimum - CheinRadius.m + CheinRadius.xs / 4, path: avatar(reg))
                            L08Text(copy: reg.name, style: .body)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .frame(minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(L08PressStyle())
                    .accessibilityLabel(Text(CheinCopy(zh: "查看 \(reg.name.zh) 的报名与退款", en: "View \(reg.name.en) sign-up and refund").text(lang)))
                    Button { checkin(registration: registrationID(reg), redeemed: reg.redeemed) } label: {
                        Text((reg.redeemed ? CheinCopy(zh: "已核销", en: "Redeemed") : CheinCopy(zh: "待核销", en: "Awaiting redemption")).text(lang))
                            .font(.chein(.caption, weight: .semibold))
                            .foregroundStyle(reg.redeemed ? CheinColor.success : CheinColor.warning)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, CheinRadius.xs + 1)
                            .padding(.vertical, CheinRadius.xs / 2)
                            .background((reg.redeemed ? CheinColor.success : CheinColor.warning).opacity(0.16), in: CheinRadius.continuous(CheinRadius.xs))
                            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(L08RsPress())
                    .accessibilityLabel(Text(CheinCopy(zh: "查看 \(reg.name.zh) 的核销详情", en: "View \(reg.name.en) redemption details").text(lang)))
                }
            }
        }
    }
    /// Only read when `signups >= 0`; an unknown count shows the date alone.
    private func signupText(_ team: L08RsTeam) -> String {
        String(max(team.signups, 0))
    }

    private func avatar(_ reg: L08RsReg) -> String {
        if data != nil { return liveAvatars[reg.id] ?? "" }
        return (L08Data.people.first { $0.name.zh == reg.name.zh } ?? L08Data.people[5]).avatar
    }

    // MARK: live data

    /// Roster permission (`club/access/me`) → the club's teams (`api/club/topics`).
    private func loadBoard(quiet: Bool = false) async {
        guard let data else { return }
        guard data.isSignedIn else {
            phase = "signed-out"
            return
        }
        if !quiet { phase = "loading" }
        let result: CheinLoad<L08EnrollBoard> = await data.enrollBoard(clubID: clubID)
        // Pull to refresh: a connection or server failure keeps the roster on screen when the read fails.
        if quiet, case .failed(let message) = result, L08Refresh.keeps(message), board != nil {
            session.say(L08Refresh.failed)
            return
        }
        switch result {
        case .loaded(let value):
            board = value
            noClub = false
            liveDetail = [:]
            open = []
            liveTeams = value.teams.map { row in
                L08RsTeam(id: row.id, name: L08LiveMap.copy(row.name), date: row.date, signups: row.signups ?? -1,
                          symbol: "flag", summary: CheinCopy(zh: "", en: ""), money: [], tickets: [], picture: row.imageURL)
            }
            if clubCover == nil, value.teams.contains(where: { (row: L08EnrollTeamRow) -> Bool in row.imageURL.isEmpty }),
               case .loaded(let club) = await data.clubDetail(clubID: value.clubID) {
                clubCover = club.coverURL
            }
            if !value.permitted {
                phase = "no-permission"
            } else if liveTeams.isEmpty {
                phase = "empty"
            } else {
                phase = "normal"
            }
        case .empty:
            noClub = true
            phase = "empty"
        case .loading:
            break
        case .failed(let message):
            switch message {
            case L08LiveFail.offline: phase = "offline"
            case L08LiveFail.signedOut: phase = "signed-out"
            case L08LiveFail.forbidden: phase = "no-permission"
            default: phase = "error"
            }
        }
    }

    /// One team's registrations (`api/club/topic-registrations`).
    private func loadDetail(_ id: String, blocks: Int) {
        guard let data, let clubID = board?.clubID, let base = liveTeams.first(where: { $0.id == id }) else { return }
        let request = UUID()
        requests[id] = request
        failed.remove(id)
        loading[id] = blocks
        Task { @MainActor in
            let result = await data.enrollRoster(clubID: clubID, teamID: id)
            guard requests[id] == request else { return }
            requests[id] = nil
            loading[id] = nil
            switch result {
            case .loaded(let roster):
                liveDetail[id] = team(base, roster: roster)
            case .empty:
                liveDetail[id] = team(base, roster: L08EnrollRoster(paidCount: 0, refundableCount: 0, deadline: nil, money: [], tickets: []))
            case .loading:
                break
            case .failed:
                failed.insert(id)
            }
        }
    }

    /// A team without its own picture: the club's cover, else the default cover (never an empty hole in the card).
    private func teamPicture(_ team: L08RsTeam) -> String {
        guard team.picture.isEmpty, data != nil else { return team.picture }
        if let cover = clubCover, !cover.isEmpty { return cover }
        return "clubs-a/club_cover_default.jpg"
    }

    /// `2026-08-09 · 已报名 6 人` (ops.js): the day as the HTML writes it, and only the parts that are there.
    private func teamLine(_ team: L08RsTeam) -> CheinCopy {
        let date: CheinCopy? = L08LiveText.isoDay(team.date, withTime: true)
            ?? (team.date.isEmpty || L08LiveText.isFiller(team.date) ? nil : CheinCopy(zh: team.date, en: team.date))
        let count: CheinCopy? = team.signups >= 0
            ? CheinCopy(zh: "已报名 \(signupText(team)) 人", en: "\(signupText(team)) signed up") : nil
        return L08LiveText.joined([date, count])
    }

    private func team(_ base: L08RsTeam, roster: L08EnrollRoster) -> L08RsTeam {
        // No "—" placeholder: an unknown refundable count is left out of the line.
        var zh = "已支付 \(roster.paidCount) 人"
        var en = "\(roster.paidCount) paid"
        if let refundable = roster.refundableCount {
            zh += " · 可退款 \(refundable) 人"
            en += " · \(refundable) refundable"
        }
        if let deadline = roster.deadline.flatMap({ (raw: String) -> CheinCopy? in L08LiveText.deadline(raw) }) {
            zh += " · 截止 \(deadline.zh)"
            en += " · Deadline \(deadline.en)"
        }
        let money: [L08RsMoney] = roster.money.map { row in
            L08RsMoney(id: row.id, title: CheinCopy(zh: row.label ?? "场次", en: row.label ?? "Session"),
                       received: row.received, refunded: row.refunded, net: row.net, cancelled: row.cancelled)
        }
        var avatars = liveAvatars
        let tickets: [L08RsTicket] = roster.tickets.map { ticket in
            let count: CheinCopy
            if let capacity = ticket.capacity, capacity > 0 {
                count = CheinCopy(zh: "\(ticket.signups) / \(capacity)", en: "\(ticket.signups) / \(capacity)")
            } else {
                count = CheinCopy(zh: "\(ticket.signups) 人", en: "\(cheinCount(ticket.signups, "person", "people"))")
            }
            let regs: [L08RsReg] = ticket.registrants.map { person in
                avatars[person.id] = person.avatarURL
                return L08RsReg(id: person.id, name: L08LiveText.person(person.nickname), redeemed: person.redeemed)
            }
            // No ticket name from the server: no stand-in dash (the count still says what it is).
            return L08RsTicket(id: ticket.id, name: L08LiveMap.copy(ticket.name), count: count, regs: regs)
        }
        liveAvatars = avatars
        return L08RsTeam(id: base.id, name: base.name, date: base.date, signups: base.signups, symbol: base.symbol,
                         summary: CheinCopy(zh: zh, en: en), money: money, tickets: tickets, picture: base.picture)
    }
}

/// 入会申请 — the winning registration is `proto/pages/clubs-a/zz-club3.js` (normal / empty / all-done), plus the
/// restored state-gap conditions loading / error / offline / action-failed / no-permission.
struct ClubJoinRequestsPage: View {
    @EnvironmentObject private var session: L08Session
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.cheinLang) private var lang
    let state: String
    @State private var rows: [L08JoinRequest]
    @State private var phase: String
    @State private var leaving: [String: CGFloat] = [:]
    /// Live: rows whose review write is out; they take no second tap until it answers.
    @State private var sending: Set<String> = []
    /// Live: rows whose answer was lost. They may already be handled, so they take no tap until the list is read again.
    @State private var unsure: Set<String> = []
    @State private var rejecting: L08JoinRequest?
    @State private var rejectNote = ""
    @State private var pop: L08Dialog?
    /// Live mode only (`L08ClubsData`): the club whose requests are listed.
    let clubID: String?
    @State private var liveClubID: String?
    @State private var liveStarted = false
    @State private var failedName: String?

    private var data: L08ClubsData? { CheinData.resolve(L08ClubsData.self) }

    init(state: String, clubID: String? = nil) {
        self.state = state
        self.clubID = clubID
        let live = CheinData.resolve(L08ClubsData.self) != nil
        _phase = State(initialValue: live ? "loading" : state)
        _rows = State(initialValue: !live && ["normal", "action-failed"].contains(state) ? L08JoinRequest.samples : [])
    }

    private func loadLive(quiet: Bool = false) async {
        guard let data else { return }
        guard data.isSignedIn else {
            phase = "no-permission"
            return
        }
        if !quiet { phase = "loading" }
        let result: CheinLoad<L08LiveJoinBoard> = await data.joinRequests(clubID: clubID)
        // Pull to refresh: a connection or server failure keeps the requests on screen when the read fails.
        if quiet, case .failed(let message) = result, L08Refresh.keeps(message), !rows.isEmpty {
            session.say(L08Refresh.failed)
            return
        }
        switch result {
        case .loaded(let board):
            liveClubID = board.clubID
            guard board.canReview else {
                rows = []
                phase = "no-permission"
                return
            }
            rows = board.requests.map { (request: L08LiveJoinRequest) -> L08JoinRequest in
                L08JoinRequest(id: request.id, name: L08LiveText.person(request.name),
                               when: L08LiveText.requestTime(request.when) ?? L08LiveMap.copy(""),
                               note: L08LiveMap.copy(request.note), mutual: L08LiveMap.copy(""), avatar: request.avatarURL)
            }
            unsure = []
            phase = "normal"
        case .empty:
            rows = []
            phase = "no-permission"
        case .failed(let message):
            rows = []
            switch message {
            case L08LiveFail.forbidden, L08LiveFail.signedOut: phase = "no-permission"
            case L08LiveFail.offline: phase = "offline"
            default: phase = "error"
            }
        case .loading:
            phase = "loading"
        }
    }

    /// Live review of one or more rows, one write at a time; rows leave only once the server accepted them.
    private func liveReview(_ ids: [String], approve: Bool, reason: String?) {
        guard let data, let club = liveClubID else { return }
        let dx: CGFloat = approve ? CheinSpace.sectionTop + CheinRadius.s - 2 : -(CheinSpace.sectionTop + CheinRadius.s - 2)
        sending.formUnion(ids)
        Task { @MainActor in
            var done: [String] = []
            for id in ids {
                let result: L08WriteResult = await data.reviewJoin(clubID: club, memberID: id, approve: approve, reason: reason)
                if result == .done {
                    done.append(id)
                } else {
                    // An answer that never came is not a refusal: only the toast (结果未确认), no 请重试 banner.
                    if L08JoinReview.showsFailure(result) {
                        failedName = rows.first(where: { $0.id == id })?.name.zh
                        withAnimation(CheinMotion.push) { phase = "action-failed" }
                    }
                    if case .unknown = result { unsure.insert(id) }
                    session.say(L08MembersCopy.writeFailed(result))
                    break
                }
            }
            sending.subtract(ids)
            if !done.isEmpty {
                if done.count == ids.count, phase == "action-failed" { phase = "normal" }
                leave(done, dx: dx)
                session.say(approve
                    ? (ids.count > 1 && done.count == ids.count ? CheinCopy(zh: "已全部通过", en: "All approved") : CheinCopy(zh: "已通过", en: "Approved"))
                    : CheinCopy(zh: "已拒绝", en: "Declined"))
            }
        }
    }

    private var pending: Int { rows.filter { leaving[$0.id] == nil && !sending.contains($0.id) && !unsure.contains($0.id) }.count }
    /// `.banner.err` 未能通过「小满」，请重试 — live names the failed applicant, or none when it is unknown.
    private var failedCopy: CheinCopy {
        guard data != nil else { return CheinCopy(zh: "未能通过「小满」，请重试", en: "Couldn't approve Xiao Man. Try again.") }
        guard let name = failedName, !name.isEmpty else { return CheinCopy(zh: "未能处理这条申请，请重试", en: "Couldn't process this request. Try again.") }
        return CheinCopy(zh: "未能处理「\(name)」的申请，请重试", en: "Couldn't process \(name)'s request. Try again.")
    }

    private func reload() {
        if data != nil {
            Task { @MainActor in await loadLive() }
            return
        }
        phase = "loading"
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(800))
            withAnimation(CheinMotion.push) {
                rows = L08JoinRequest.samples
                phase = "normal"
            }
        }
    }

    var body: some View {
        L08RsPage(title: CheinCopy(zh: "入会申请", en: "Join requests"), refresh: data == nil ? nil : { await loadLive(quiet: true) }) {
            if phase == "loading" {
                L08RsSkeleton()
                    .accessibilityLabel(Text(CheinCopy(zh: "正在加载入会申请", en: "Loading join requests").text(lang)))
            } else if phase == "error" || phase == "offline" {
                // zz-club3.js: `ui.error` for both; the button spins, then reloads.
                L08RsRetryBox(
                    symbol: phase == "offline" ? "wifi.slash" : "exclamationmark.triangle",
                    title: phase == "offline"
                        ? CheinCopy(zh: "网络连接失败", en: "Network connection failed")
                        : CheinCopy(zh: "入会申请加载失败", en: "Couldn't load join requests"),
                    detail: phase == "offline"
                        ? CheinCopy(zh: "网络没有连上", en: "Not connected")
                        : CheinCopy(zh: "入会申请暂时不可用", en: "Join requests are unavailable right now")
                ) { reload() }
            } else if phase == "no-permission" {
                L08RsBox(
                    symbol: "lock",
                    title: CheinCopy(zh: "仅主理人和管理员可审核", en: "Only hosts and admins can review"),
                    detail: L08RsCopy.membersOnly,
                    actions: [L08RsBoxAction(title: CheinCopy(zh: "返回俱乐部", en: "Back to the club"), run: { session.back() })]
                )
            } else if phase == "missing-param" {
                L08RsBox(
                    symbol: "exclamationmark.triangle",
                    title: CheinCopy(zh: "链接已失效", en: "Link has expired"),
                    actions: [L08RsBoxAction(title: L08Strings.back, primary: false, run: { session.back() })]
                )
            } else if rows.isEmpty {
                L08RsBox(
                    symbol: "person.2",
                    title: phase == "all-done"
                        ? CheinCopy(zh: "都处理完了", en: "All done")
                        : CheinCopy(zh: "暂无待审申请", en: "No pending requests")
                )
                .transition(.opacity)
            } else {
                if phase == "action-failed" {
                    L08GapBanner(copy: failedCopy, symbol: "exclamationmark.triangle")
                        .padding(.horizontal, CheinSpace.side)
                }
                head
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                        requestRow(row)
                            .offset(x: leaving[row.id] ?? 0)
                            .opacity(leaving[row.id] == nil ? 1 : 0)
                            .l08RsRise(index)
                    }
                }
                .padding(.vertical, CheinRadius.xs * 0.75)
                .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.card))
                .padding(.horizontal, CheinSpace.side)
            }
        }
        .animation(CheinMotion.push, value: rows.map(\.id))
        .task {
            guard data != nil, !liveStarted else { return }
            liveStarted = true
            await loadLive()
        }
        .l08Pop($pop)
        .sheet(item: $rejecting, onDismiss: { rejectNote = "" }) { row in
            rejectSheet(row)
                // A typed reason: Close and swipe-down ask before it is lost.
                .cheinDirtyGuard(Binding<Bool>(get: { !rejectNote.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }, set: { _ in }))
                .cheinPresentation(.medium)
        }
    }

    /// zz-club3 reject sheet: the question as the sheet's headline, the optional reason, 确认拒绝. Close leading.
    private func rejectSheet(_ row: L08JoinRequest) -> some View {
        let name = row.name
        return L08RsSheetFrame(title: CheinCopy(zh: "拒绝申请", en: "Decline request"), large: false, onClose: { rejecting = nil }) {
            ScrollView {
                rejectBody(name)
            }
            .scrollDismissesKeyboard(.interactively)
        }
    }

    private func rejectBody(_ name: CheinCopy) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L08Text(
                copy: CheinCopy(zh: "拒绝「\(name.zh)」的入会申请？", en: "Decline “\(name.en)”’s request to join?"),
                style: .title3,
                weight: .bold
            )
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, CheinSpace.side)
            L08Area(
                title: CheinCopy(zh: "会随未通过通知告诉对方，可不填", en: "Sent with the decline. Optional.").text(lang),
                text: $rejectNote,
                limit: 500
            )
            .padding(.horizontal, CheinSpace.side)
            L08ReadyButton(title: CheinCopy(zh: "确认拒绝", en: "Decline")) {
                confirmDecline()
            }
            .padding(.horizontal, CheinSpace.side)
        }
        .padding(.vertical, CheinSpace.side)
    }

    /// `.between`: "N 条待处理" on the left, 全部通过 as `button.link.small` (accent ink, never system blue) on the right.
    private var head: some View {
        HStack(alignment: .center, spacing: CheinSpace.side) {
            Text(CheinCopy(zh: "\(pending) 条待处理", en: "\(pending) pending").text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinPaper.ink2)
                .contentTransition(.numericText())
                .fixedSize(horizontal: false, vertical: true)
                .animation(CheinMotion.push, value: pending)
            Spacer(minLength: CheinSpace.side)
            Button { askApproveAll() } label: {
                Text(CheinCopy(zh: "全部通过", en: "Approve all").text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinPaper.accent)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum, alignment: .trailing)
                    .contentShape(Rectangle())
            }
            .buttonStyle(L08RsPress(scale: 0.96))
            .disabled(pending == 0)
            .opacity(pending > 0 ? 1 : 0.5)
        }
        .padding(.horizontal, CheinSpace.side)
        // Reference: the card starts ~18 pt under the line; the 44 pt 全部通过 hit area must not push it down.
        .padding(.bottom, -(CheinRadius.s + CheinRadius.xs))
    }

    /// `.cell.jr-row`: 44 pt avatar, name + time, quoted note or 没有留言, mutual line, and a column of 拒绝 / 通过.
    private func requestRow(_ row: L08JoinRequest) -> some View {
        let busy = leaving[row.id] != nil || sending.contains(row.id) || unsure.contains(row.id)
        // At accessibility sizes 拒绝 / 通过 go in a row under the text instead of squeezing the name and note.
        let ax: Bool = typeSize.isAccessibilitySize
        let outer: AnyLayout = ax
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.s))
            : AnyLayout(HStackLayout(alignment: .top, spacing: CheinRadius.s))
        let buttons: AnyLayout = ax
            ? AnyLayout(HStackLayout(spacing: CheinRadius.s))
            : AnyLayout(VStackLayout(alignment: .trailing, spacing: 0))
        return outer {
            L08RsAvatar(name: row.name, size: CheinHit.minimum, path: row.avatar)
            VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs * 0.75) {
                    L08Text(copy: row.name, style: .body, weight: .semibold)
                    L08Text(copy: row.when, style: .caption, color: CheinPaper.ink3)
                }
                L08Text(copy: row.note.zh.isEmpty ? CheinCopy(zh: "没有留言", en: "No notes") : CheinCopy(zh: "“\(row.note.zh)”", en: "“\(row.note.en)”"), style: .subhead, color: CheinPaper.ink2)
                if !row.mutual.zh.isEmpty {
                    L08Text(copy: row.mutual, style: .subhead, color: CheinPaper.ink2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, CheinRadius.xs / 2)
            buttons {
                L08RsSmall(title: CheinCopy(zh: "拒绝", en: "Decline"), enabled: !busy, haptic: .selection, label: CheinCopy(zh: "拒绝 \(row.name.zh)", en: "Decline \(row.name.en)")) {
                    rejecting = row
                }
                L08RsSmall(title: CheinCopy(zh: "通过", en: "Approve"), primary: true, enabled: !busy, haptic: .light, label: CheinCopy(zh: "通过 \(row.name.zh)", en: "Approve \(row.name.en)")) {
                    askApprove(row)
                }
            }
            .fixedSize()
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.s)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(CheinCopy(zh: "\(row.name.zh) 的入会申请", en: "\(row.name.en) join request").text(lang)))
    }

    private func askApprove(_ row: L08JoinRequest) {
        guard leaving[row.id] == nil, !sending.contains(row.id) else { return }
        let named = row.name.zh == "城瘾玩家" || row.name.zh == "城瘾用户"
        let when = row.when.zh.trimmingCharacters(in: .whitespacesAndNewlines)
        let timeZH = named && !when.isEmpty ? "申请于 \(when)。" : ""
        let timeEN = named && !when.isEmpty ? "Applied \(row.when.en). " : ""
        pop = L08Dialog(
            title: CheinCopy(zh: "通过「\(row.name.zh)」的入会申请", en: "Approve “\(row.name.en)”’s request to join"),
            message: CheinCopy(
                zh: timeZH + "通过后，对方将成为正式成员，可查看成员名单并使用成员功能。",
                en: timeEN + "They become a member and can use member features."
            ),
            confirmTitle: CheinCopy(zh: "通过", en: "Approve"),
            cancelTitle: L08Strings.cancel,
            destructive: false,
            onConfirm: { approve(row) }
        )
    }

    private func approve(_ row: L08JoinRequest) {
        guard leaving[row.id] == nil, !sending.contains(row.id) else { return }
        if data != nil {
            liveReview([row.id], approve: true, reason: nil)
            return
        }
        leave([row.id], dx: CheinSpace.sectionTop + CheinRadius.s - 2)
        session.say(CheinCopy(zh: "已通过", en: "Approved"))
    }

    /// `data-jr-all`: the same confirm as a single approval, then every pending row leaves.
    private func askApproveAll() {
        guard pending > 0 else { return }
        pop = L08Dialog(
            title: CheinCopy(zh: "通过全部入会申请", en: "Approve all join requests"),
            message: CheinCopy(zh: "通过后，对方将成为正式成员，可查看成员名单并使用成员功能。", en: "They become members and can use member features."),
            confirmTitle: CheinCopy(zh: "通过", en: "Approve"),
            cancelTitle: L08Strings.cancel,
            destructive: false,
            onConfirm: { approveAll() }
        )
    }

    private func approveAll() {
        let ids = rows.map(\.id).filter { leaving[$0] == nil && !sending.contains($0) && !unsure.contains($0) }
        guard !ids.isEmpty else { return }
        if data != nil {
            liveReview(ids, approve: true, reason: nil)
            return
        }
        leave(ids, dx: CheinSpace.sectionTop + CheinRadius.s - 2)
        session.say(CheinCopy(zh: "已全部通过", en: "All approved"))
    }

    private func confirmDecline() {
        guard let row = rejecting, !sending.contains(row.id) else { return }
        let text = rejectNote.trimmingCharacters(in: .whitespacesAndNewlines)
        rejecting = nil
        rejectNote = ""
        if data != nil {
            liveReview([row.id], approve: false, reason: text.isEmpty ? nil : text)
            return
        }
        leave([row.id], dx: -(CheinSpace.sectionTop + CheinRadius.s - 2))
        session.say(CheinCopy(zh: "已拒绝", en: "Declined"))
    }

    /// `.jr-row.gone.ok / .no`: translateX(±40) and fade over 350 ms, then the row is removed and the count updates.
    private func leave(_ ids: [String], dx: CGFloat) {
        withAnimation(CheinMotion.push) {
            for id in ids { leaving[id] = dx }
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(360))
            withAnimation(CheinMotion.push) {
                rows.removeAll { ids.contains($0.id) }
                for id in ids { leaving[id] = nil }
                if rows.isEmpty { phase = "all-done" }
            }
        }
    }
}

/// club-join-requests: which review answers show the `action-failed` banner (未能处理…请重试).
enum L08JoinReview {
    /// A refusal or a write that was not sent; never a lost answer (`.unknown`), which may have gone through.
    static func showsFailure(_ result: L08WriteResult) -> Bool {
        switch result {
        case .done, .unknown: return false
        case .signedOut, .rejected, .notSent: return true
        }
    }
}

/// State-gap notice: red glyph and copy on a red 14 % wash (`.banner.err`), e.g. offline or a failed action.
struct L08GapBanner: View {
    let copy: CheinCopy
    var symbol: String = "wifi.slash"

    var body: some View {
        HStack(alignment: .center, spacing: CheinRadius.xs) {
            Image(systemName: symbol)
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.destructive)
                .accessibilityHidden(true)
            L08Text(copy: copy, style: .footnote, color: CheinColor.destructive)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, CheinRadius.s)
        .padding(.horizontal, CheinRadius.s + CheinRadius.xs / 4)
        .background(CheinColor.destructive.opacity(0.14), in: CheinRadius.continuous(CheinRadius.s))
        .accessibilityElement(children: .combine)
    }
}

struct L08JoinRequest: Identifiable {
    let id: String
    let name: CheinCopy
    let when: CheinCopy
    let note: CheinCopy
    let mutual: CheinCopy
    var avatar: String = ""
    static let samples: [L08JoinRequest] = [
        L08JoinRequest(id: "r1", name: CheinCopy(zh: "小满", en: "Xiao Man"), when: CheinCopy(zh: "10 分钟前", en: "10 min ago"), note: CheinCopy(zh: "想拍外滩夜景，周五晚上都有空", en: "Want to shoot the Bund at night. Free every Friday evening."), mutual: CheinCopy(zh: "阿柚 等 2 位成员是好友", en: "A-You and 2 other members are friends"), avatar: "member/memoji-2.webp"),
        L08JoinRequest(id: "r2", name: CheinCopy(zh: "Kiki", en: "Kiki"), when: CheinCopy(zh: "1 小时前", en: "1h ago"), note: CheinCopy(zh: "苏州河摄影社的，想一起走夜行线", en: "From the Suzhou Creek photo club, wants to join the night walk"), mutual: CheinCopy(zh: "", en: ""), avatar: "member/memoji-1.webp"),
        L08JoinRequest(id: "r3", name: CheinCopy(zh: "阿北", en: "A-Bei"), when: CheinCopy(zh: "昨天", en: "Yesterday"), note: CheinCopy(zh: "", en: ""), mutual: CheinCopy(zh: "杭州 · 第一次来上海", en: "Hangzhou · First time in Shanghai"), avatar: "avatar.jpg")
    ]
}

// club-roles, club-group-code, club-notify, club-transfer and club-ai-plan live in L08OpPages.swift.
