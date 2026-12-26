import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute

// club-roles, club-group-code, club-notify, club-transfer (proto ops.js + zz-club3.js) and club-ai-plan (zz-fix.js).
// Moved out of ClubRest.swift so the owner-tool pages live in one file.

// MARK: - 角色与权限 (club-roles)

struct L08OpAssigned: Identifiable, Equatable {
    let id = UUID()
    let name: CheinCopy
    let role: CheinCopy
    /// Live mode: the server assignment id (revoke target).
    var liveID: String? = nil
}

struct ClubRolesPage: View {
    @EnvironmentObject private var session: L08Session
    @Environment(\.cheinLang) private var lang
    let state: String
    @State private var phase: String
    @State private var reloading = false
    @State private var memberID: String
    @State private var role = ""
    @State private var phoneVisible = false
    @State private var assigned: [L08OpAssigned]
    @State private var picking: String?
    @State private var heldPick = "member"
    @State private var pop: L08Dialog?
    @State private var memberQuery = ""
    @State private var assigning = false
    @State private var token = UUID()
    @State private var picks = 0
    @State private var successes = 0
    /// Live mode only (`L08ClubsData`): the club, the optional session (`params.activityId`) and the server roster.
    let clubID: String?
    @State private var liveActivity: String?
    @State private var liveBoard: L08LiveRoleBoard?
    @State private var liveRoster: [L08Person] = []
    @State private var liveStarted = false
    @State private var preName: String
    @State private var revoking: String?

    private var data: L08ClubsData? { CheinData.resolve(L08ClubsData.self) }

    /// `root`: opened by a link; its `activityId` param (a positive whole number) scopes the roles to one session, and
    /// it reads no hand-over of the lane. Pushed pages: the route's param wins, then the hand-over (as club-notify).
    init(state: String, clubID: String? = nil, root: Bool = false, params: [String: String] = [:]) {
        self.state = state
        self.clubID = clubID
        let live = CheinData.resolve(L08ClubsData.self) != nil
        _phase = State(initialValue: live ? "loading" : state)
        _liveActivity = State(initialValue: L08Launch.pick("activityId", params: params, root: root,
                                                           handOver: L08OpLaunch.activityID))
        // `params.member` from club-members › 权限 preselects 选择成员.
        let pre = root ? "" : L08OpLaunch.member
        _preName = State(initialValue: pre)
        let preID = live ? "" : (L08Data.people.first { $0.name.zh == pre && $0.role != "owner" }?.id ?? "")
        _memberID = State(initialValue: preID)
        if live {
            _assigned = State(initialValue: [])
        } else if state == "event-scope" {
            _assigned = State(initialValue: [
                L08OpAssigned(name: CheinCopy(zh: "Kiki", en: "Kiki"), role: CheinCopy(zh: "活动领队", en: "Event leader"))
            ])
        } else {
            _assigned = State(initialValue: [
                L08OpAssigned(name: CheinCopy(zh: "老周", en: "Lao Zhou"), role: CheinCopy(zh: "俱乐部运营", en: "Club operations")),
                L08OpAssigned(name: CheinCopy(zh: "小满", en: "Xiao Man"), role: CheinCopy(zh: "联合主理人", en: "Co-host"))
            ])
        }
    }

    private var eventScope: Bool { data == nil ? state == "event-scope" : liveActivity != nil }
    private var roster: [L08Person] { data == nil ? L08Data.people.filter { $0.role != "owner" } : liveRoster }

    /// Live roles: `api/club/roles/list` + member names, mapped onto the prototype's states.
    /// `quiet` (pull to refresh): a failed read keeps the roles on screen.
    private func loadLive(quiet: Bool = false) async {
        guard let data else { return }
        guard data.isSignedIn else {
            phase = "signed-out"
            return
        }
        reloading = true
        let result: CheinLoad<L08LiveRoleBoard> = await data.clubRoles(clubID: clubID, activityID: liveActivity)
        reloading = false
        if quiet, case .failed(let message) = result, L08Refresh.keeps(message), liveBoard != nil {
            session.say(L08Refresh.failed)
            return
        }
        switch result {
        case .loaded(let board):
            liveBoard = board
            liveRoster = board.members.map { (member: L08LiveRoleMember) -> L08Person in
                L08Person(id: member.id, name: L08LiveMap.copy(member.name), role: "member", level: 0,
                          joined: CheinCopy(zh: "成员", en: "Member"), avatar: "")
            }
            assigned = board.assignments.map { (row: L08LiveRoleAssignment) -> L08OpAssigned in
                L08OpAssigned(name: L08LiveText.person(row.memberName), role: liveRoleTitle(row), liveID: row.id)
            }
            if !preName.isEmpty, let match = liveRoster.first(where: { (person: L08Person) -> Bool in person.name.zh == preName }) {
                memberID = match.id
            }
            preName = ""
            if board.membersKnown && board.members.isEmpty {
                phase = "empty"
            } else {
                phase = eventScope ? "event-scope" : "normal"
            }
        case .empty:
            phase = "no-permission"
        case .failed(let message):
            switch message {
            case L08LiveFail.signedOut: phase = "signed-out"
            case L08LiveFail.forbidden: phase = "no-permission"
            case L08LiveFail.offline: phase = "offline"
            case L08LiveFail.gone: phase = "expired"
            default: phase = "error"
            }
        case .loading:
            phase = "loading"
        }
    }

    /// Server role name (or the prototype's), plus 可见客户手机号 / 至 MM-DD as the old roles page showed them.
    private func liveRoleTitle(_ row: L08LiveRoleAssignment) -> CheinCopy {
        let base: CheinCopy = row.roleName.map { (name: String) -> CheinCopy in L08LiveMap.copy(name) } ?? roleTitle(row.roleCode)
        var zh = base.zh
        var en = base.en
        if row.phoneVisible {
            zh += " · 可见客户手机号"
            en += " · Customer phones visible"
        }
        if let until = row.until.flatMap({ (raw: String) -> CheinCopy? in L08LiveText.monthDay(raw) }) {
            zh += " · 至 \(until.zh)"
            en += " · until \(until.en)"
        }
        return CheinCopy(zh: zh, en: en)
    }
    private var member: L08Person? { roster.first { $0.id == memberID } }
    private var complete: Bool { member != nil && !role.isEmpty }

    var body: some View {
        let title = CheinCopy(zh: "角色与权限", en: "Roles and permissions")
        // Pull to refresh on the page's own scroll view: the 选择成员 / 选择角色 sheet does not inherit it.
        L08Scaffold(title: title, forceBack: true, refresh: data == nil ? nil : { await loadLive(quiet: true) }) {
            if eventScope && data == nil {
                L08Text(copy: CheinCopy(zh: "外滩夜行档案 · 12月12日 19:30 场", en: "Bund Night Walk archive · Dec 12 19:30 session"), style: .subhead, color: CheinPaper.ink2)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinRadius.xs / 2)
            }
            content
        }
        .animation(CheinMotion.push, value: phase)
        .onAppear {
            L08OpLaunch.member = ""
            L08OpLaunch.activityID = nil
        }
        .task {
            // Runs again when the sign-in page closes: a signed-out page reads again.
            guard data != nil, !liveStarted || phase == "signed-out" else { return }
            liveStarted = true
            await loadLive()
        }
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
        .cheinHaptic(.selection, trigger: picks)
        .cheinHaptic(.success, trigger: successes)
    }

    @ViewBuilder private var content: some View {
        switch phase {
        case "loading":
            L08OpSkeleton()
        case "expired":
            L08OpStateBox(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "链接已失效", en: "Link has expired"), primary: L08OpCopy.toClub) {
                session.open(CheinLink.to("club-detail"), clubID: clubID)
            }
        case "signed-out":
            L08OpStateBox(symbol: "person", title: CheinCopy(zh: "登录后管理角色", en: "Sign in to manage roles"), primary: L08RsCopy.logIn) {
                session.open("login")
            }
        case "no-permission":
            L08OpStateBox(symbol: "lock", title: CheinCopy(zh: "当前身份不能管理角色", en: "Your current role can't manage roles"), primary: L08OpCopy.toClub) {
                session.open(CheinLink.to("club-detail"), clubID: clubID)
            }
        case "offline":
            L08OpStateBox(
                symbol: "wifi.slash",
                title: CheinCopy(zh: "网络连接失败", en: "Network connection failed"),
                detail: CheinCopy(zh: "检查网络后重试", en: "Check your network and retry"),
                primary: L08Strings.reload,
                busy: reloading,
                action: reload
            )
        case "error":
            L08OpStateBox(
                symbol: "exclamationmark.triangle",
                title: CheinCopy(zh: "加载失败", en: "Couldn't load"),
                primary: L08Strings.retry,
                busy: reloading,
                action: reload
            )
        case "empty":
            L08OpStateBox(
                symbol: "person.2",
                title: CheinCopy(zh: "暂无成员", en: "No members yet"),
                detail: CheinCopy(zh: "有成员加入后才能分配角色", en: "Roles can be assigned once members join"),
                primary: CheinCopy(zh: "邀请成员", en: "Invite members")
            ) { session.showShare() }
        default:
            form
        }
    }

    @ViewBuilder private var form: some View {
        L08OpGroupTitle(copy: CheinCopy(zh: "当前委派", en: "Current assignment"), top: CheinRadius.xs - 2)
        L08Group {
            HStack(spacing: CheinRadius.s) {
                L08OpAvatar(name: ownerName)
                VStack(alignment: .leading, spacing: 0) {
                    L08Text(copy: ownerName, style: .body, weight: .medium)
                    L08Text(copy: L08Strings.host, style: .subhead, color: CheinPaper.ink2)
                }
                Spacer(minLength: CheinSpace.side)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinSpace.rowHeight + CheinRadius.xs)
            ForEach(assigned) { item in
                assignedRow(item)
                    .transition(.l08OpRow)
            }
        }
        .animation(CheinMotion.push, value: assigned)
        .l08OpRise(0)
        L08OpGroupTitle(copy: CheinCopy(zh: "分配固定角色", en: "Assign fixed roles"), top: CheinRadius.xs)
        L08Group {
            CheinRow(
                CheinCopy(zh: "选择成员", en: "Choose members").text(lang),
                value: (member?.name ?? CheinCopy(zh: "未选择", en: "Not selected")).text(lang)
            ) { picking = "member" }
            CheinRow(
                CheinCopy(zh: "角色", en: "Role").text(lang),
                subtitle: role.isEmpty ? nil : roleSummary(role).text(lang),
                value: role.isEmpty ? CheinCopy(zh: "未选择", en: "Not selected").text(lang) : roleTitle(role).text(lang)
            ) { picking = "role" }
            if role == "EVENT_CHECKIN" {
                Toggle(isOn: $phoneVisible) {
                    VStack(alignment: .leading, spacing: 0) {
                        L08Text(copy: CheinCopy(zh: "可见客户手机号", en: "Customer phone numbers visible"))
                        L08Text(copy: CheinCopy(zh: "仅对活动核销员生效，默认关闭", en: "Applies to event checkers only; off by default"), style: .footnote, color: CheinPaper.ink2)
                    }
                }
                .toggleStyle(CheinToggleStyle())
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinSpace.rowHeight)
                .transition(.opacity.combined(with: .move(edge: .top)))
                .cheinHaptic(.selection, trigger: phoneVisible)
            }
        }
        .animation(CheinMotion.push, value: role)
        .l08OpRise(1)
        if eventScope {
            L08Foot(copy: CheinCopy(zh: "仅本场有效", en: "This session only"))
                .padding(.horizontal, CheinSpace.side)
        }
        // `.btn.primary` without aria-disabled: always full white; a missing member or role answers with a toast.
        L08OpPill(title: CheinCopy(zh: "分配", en: "Assign"), kind: .primary, busy: assigning) { assign() }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, 2)
    }

    private var ownerName: CheinCopy {
        guard data != nil else { return CheinCopy(zh: "阿柚", en: "Ayou") }
        return liveBoard?.ownerName.map { (name: String) -> CheinCopy in L08LiveMap.copy(name) } ?? L08Strings.host
    }

    private func assignedRow(_ item: L08OpAssigned) -> some View {
        HStack(alignment: .center, spacing: CheinRadius.s) {
            L08OpAvatar(name: item.name)
            VStack(alignment: .leading, spacing: 0) {
                L08Text(copy: item.name, style: .body, weight: .medium)
                L08Text(copy: item.role, style: .subhead, color: CheinPaper.ink2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            L08OpMini(title: CheinCopy(zh: "撤销", en: "Revoke"), tone: .red, haptic: .light) { askRevoke(item) }
                .accessibilityLabel(Text(CheinCopy(zh: "撤销 \(item.name.zh) 的 \(item.role.zh)", en: "Revoke \(item.name.en)'s \(item.role.en) role").text(lang)))
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinSpace.rowHeight + CheinRadius.xs)
    }

    private func askRevoke(_ item: L08OpAssigned) {
        pop = L08Dialog(
            title: CheinCopy(zh: "撤销「\(item.role.zh)」？", en: "Remove “\(item.role.en)”?"),
            message: CheinCopy(zh: "撤销后对方立即失去这个范围内的权限。", en: "They lose this permission immediately."),
            confirmTitle: CheinCopy(zh: "撤销角色", en: "Remove role"),
            cancelTitle: L08Strings.cancel,
            destructive: true,
            onConfirm: {
                if let liveID = item.liveID {
                    liveRevoke(item, assignmentID: liveID)
                    return
                }
                withAnimation(CheinMotion.push) {
                    assigned.removeAll { $0.id == item.id }
                }
                session.say(CheinCopy(zh: "角色已撤销", en: "Role removed"))
            }
        )
    }

    /// Live revoke through the governance coordinator; the row leaves only once the server accepted it.
    private func liveRevoke(_ item: L08OpAssigned, assignmentID: String) {
        guard let data, let board = liveBoard, revoking == nil else { return }
        revoking = assignmentID
        Task { @MainActor in
            let result: L08WriteResult = await data.revokeRole(clubID: board.clubID, activityID: board.activityID, assignmentID: assignmentID)
            revoking = nil
            if result == .done {
                withAnimation(CheinMotion.push) {
                    assigned.removeAll { $0.id == item.id }
                }
                successes += 1
                session.say(CheinCopy(zh: "角色已撤销", en: "Role removed"))
            } else {
                session.say(L08MembersCopy.writeFailed(result))
                if case .unknown = result { await loadLive() }
            }
        }
    }

    private func reload() {
        guard !reloading else { return }
        if data != nil {
            Task { @MainActor in await loadLive() }
            return
        }
        reloading = true
        let ticket = token
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(900))
            guard ticket == token else { return }
            reloading = false
            successes += 1
            withAnimation(CheinMotion.push) { phase = eventScope ? "event-scope" : "normal" }
        }
    }

    /// Live assign (`api/club/roles/assign` after a fresh roles + member review), then a fresh read of the list.
    private func liveAssign(_ person: L08Person) {
        guard let data, let board = liveBoard else { return }
        assigning = true
        let code = role
        let title = roleTitle(code)
        let phone = phoneVisible
        Task { @MainActor in
            let result: L08WriteResult = await data.assignRole(clubID: board.clubID, activityID: board.activityID,
                                                               memberID: person.id, roleCode: code, phoneVisible: phone)
            assigning = false
            if result == .done {
                successes += 1
                withAnimation(CheinMotion.push) {
                    memberID = ""
                    role = ""
                    phoneVisible = false
                }
                session.say(CheinCopy(zh: "已分配：\(person.name.zh) · \(title.zh)", en: "Assigned: \(person.name.en) · \(title.en)"))
                await loadLive()
            } else {
                session.say(L08MembersCopy.writeFailed(result))
                if case .unknown = result { await loadLive() }
            }
        }
    }

    private func assign() {
        if assigning { return }
        guard let person = member else {
            session.say(CheinCopy(zh: "先选择成员", en: "Select members first"))
            return
        }
        if role.isEmpty {
            session.say(CheinCopy(zh: "先选择角色", en: "Select a role first"))
            return
        }
        if data != nil {
            liveAssign(person)
            return
        }
        assigning = true
        let title = roleTitle(role)
        let ticket = token
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(800))
            guard ticket == token else { return }
            assigning = false
            successes += 1
            withAnimation(CheinMotion.push) {
                assigned.append(L08OpAssigned(name: person.name, role: title))
                memberID = ""
                role = ""
                phoneVisible = false
            }
            session.say(CheinCopy(zh: "已分配：\(person.name.zh) · \(title.zh)", en: "Assigned: \(person.name.en) · \(title.en)"))
        }
    }

    private var roleChoices: [(String, CheinCopy, CheinCopy)] {
        eventScope
            ? [
                ("EVENT_LEAD", CheinCopy(zh: "活动领队", en: "Event leader"), CheinCopy(zh: "仅负责当前场次的现场执行与核销", en: "Handles on-site execution and redemption for the current session only")),
                ("EVENT_CHECKIN", CheinCopy(zh: "活动核销员", en: "Event redeemer"), CheinCopy(zh: "仅负责当前场次核销，不获得成员或财务权限", en: "Handles redemption for the current session only; no member or finance permissions"))
            ]
            : [
                ("CLUB_CO_OWNER", CheinCopy(zh: "联合主理人", en: "Co-host"), CheinCopy(zh: "可维护俱乐部资料、成员与活动；不能分配角色", en: "Can maintain club info, members, and events. Can't assign roles.")),
                ("CLUB_OPERATOR", CheinCopy(zh: "俱乐部运营", en: "Club operations"), CheinCopy(zh: "可管理内容、入会审核与成员通知；活动与现场权限按场次单独委派", en: "Can manage content, join approvals, and member notices. Event and on-site permissions are delegated per session."))
            ]
    }

    private func roleTitle(_ key: String) -> CheinCopy {
        roleChoices.first { $0.0 == key }?.1 ?? CheinCopy(zh: "未选择", en: "Not selected")
    }

    private func roleSummary(_ key: String) -> CheinCopy {
        roleChoices.first { $0.0 == key }?.2 ?? CheinCopy(zh: "", en: "")
    }

    private var filteredRoster: [L08Person] {
        let query = memberQuery.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return roster }
        return roster.filter { $0.name.zh.contains(query) || $0.name.en.localizedCaseInsensitiveContains(query) }
    }

    private func picker(_ kind: String) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                // The kit's close at the leading edge (the pickers had only the drag indicator).
                CheinGlassClose { picking = nil }
                if kind == "member" {
                    L08Text(copy: CheinCopy(zh: "选择成员", en: "Choose members"), style: .title3, weight: .bold)
                    HStack(spacing: CheinRadius.xs) {
                        Image(systemName: "magnifyingglass")
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinPaper.ink2)
                            .accessibilityHidden(true)
                        TextField(CheinCopy(zh: "搜索成员", en: "Search members").text(lang), text: $memberQuery)
                            .font(.chein(.body))
                            .foregroundStyle(CheinPaper.ink)
                            .accessibilityLabel(Text(CheinCopy(zh: "搜索成员", en: "Search members").text(lang)))
                    }
                    .padding(.horizontal, CheinRadius.s)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.s))
                    VStack(spacing: 0) {
                        ForEach(filteredRoster) { person in
                            Button {
                                picks += 1
                                memberID = person.id
                                picking = nil
                            } label: {
                                HStack(spacing: CheinRadius.s) {
                                    L08OpAvatar(name: person.name)
                                    VStack(alignment: .leading, spacing: 0) {
                                        L08Text(copy: person.name, style: .body, weight: .medium)
                                        L08Text(copy: person.joined, style: .footnote, color: CheinPaper.ink2)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    if memberID == person.id {
                                        Image(systemName: "checkmark")
                                            .font(.chein(.body, weight: .semibold))
                                            .foregroundStyle(CheinPaper.ink)
                                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                    }
                                }
                                .padding(.horizontal, CheinSpace.side)
                                .frame(minHeight: CheinSpace.rowHeight)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(L08PressStyle())
                            .accessibilityLabel(Text(CheinCopy(zh: "选择成员 \(person.name.zh)", en: "Choose member \(person.name.en)").text(lang)))
                            .accessibilityAddTraits(memberID == person.id ? .isSelected : [])
                        }
                        if filteredRoster.isEmpty {
                            L08Text(copy: CheinCopy(zh: "没有匹配的成员", en: "No matching members"), style: .subhead, color: CheinPaper.ink2)
                                .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
                        }
                    }
                    .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.card))
                    .animation(CheinMotion.glass, value: memberQuery)
                } else {
                    L08Text(copy: CheinCopy(zh: "选择角色", en: "Choose a role"), style: .title3, weight: .bold)
                    VStack(spacing: 0) {
                        ForEach(roleChoices, id: \.0) { item in
                            Button {
                                picks += 1
                                role = item.0
                                phoneVisible = false
                                picking = nil
                            } label: {
                                HStack(alignment: .center, spacing: CheinRadius.s) {
                                    VStack(alignment: .leading, spacing: 0) {
                                        L08Text(copy: item.1, style: .body, weight: .medium)
                                        L08Text(copy: item.2, style: .footnote, color: CheinPaper.ink2)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    if role == item.0 {
                                        Image(systemName: "checkmark")
                                            .font(.chein(.body, weight: .semibold))
                                            .foregroundStyle(CheinPaper.ink)
                                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                    }
                                }
                                .padding(.horizontal, CheinSpace.side)
                                .padding(.vertical, CheinRadius.s)
                                .frame(minHeight: CheinSpace.rowHeight)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(L08PressStyle())
                            .accessibilityLabel(Text(CheinCopy(zh: "选择角色 \(item.1.zh)", en: "Choose role \(item.1.en)").text(lang)))
                            .accessibilityAddTraits(role == item.0 ? .isSelected : [])
                        }
                    }
                    .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.card))
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.side)
        }
    }
}

// MARK: - 团核销码 (club-group-code)

enum L08GroupSession {
    static var name = CheinCopy(zh: "08-09 外滩夜行 · 19:00 场", en: "08-09 Bund Night Walk · 19:00")
}

struct ClubGroupCodePage: View {
    @EnvironmentObject private var session: L08Session
    @Environment(\.cheinLang) private var lang
    let state: String
    @State private var phase: String
    @State private var code = String(Int.random(in: 100000...999999))
    @State private var seed = UUID().uuidString
    @State private var left = 30
    @State private var fading = false
    @State private var token = UUID()
    @State private var pop: L08Dialog?
    @State private var name: CheinCopy
    @State private var saves = 0
    /// Live data (L08ClubAdminData): the theme's sessions, the chosen session and the issued code.
    private let live: L08GroupCodeLive?
    @State private var liveTopic: String?
    @State private var liveActivity: String?
    @State private var liveSessions: [L08CodeSession] = []
    @State private var liveTicket: L08GroupCodeTicket?
    @State private var liveStarted = false
    @State private var issuing = false
    /// Live, opened without a theme (管理 tab › 出示二维码): the club's running themes to choose from.
    @State private var liveThemes: [L08LiveEvent] = []

    /// `handOver`: false on the lane's root page (opened by a link), which reads no session name of the lane.
    init(state: String, live: L08GroupCodeLive? = nil, handOver: Bool = true) {
        self.state = state
        self.live = live
        // `params.name` (活动 card › 出示团码 / 选择场次) names the session; otherwise SESSIONS[0].
        // Live: no sample session name — the card says just 团核销码 until a real session is picked.
        let blankName: CheinCopy = CheinCopy(zh: "", en: "")
        let handed: CheinCopy? = handOver ? L08OpLaunch.codeName : nil
        _name = State(initialValue: handed ?? (live == nil ? L08GroupSession.name : blankName))
        if let live {
            _liveTopic = State(initialValue: live.topicID)
            _liveActivity = State(initialValue: live.activityID)
            // No session, theme or club → 缺少路线或场次信息 (the old missing-link state).
            _phase = State(initialValue: live.start == .invalid ? "invalid" : "loading")
        } else {
            _phase = State(initialValue: state)
        }
    }

    private let sessions: [CheinCopy] = [
        CheinCopy(zh: "08-09 外滩夜行 · 19:00 场", en: "08-09 Bund Night Walk · 19:00"),
        CheinCopy(zh: "08-10 外滩夜行 · 20:00 场", en: "08-10 Bund Night Walk · 20:00")
    ]

    private var qrSide: CGFloat { 220 }

    var body: some View {
        Group {
            switch phase {
            case "normal":
                L08Scaffold(title: CheinCopy(zh: "选择场次", en: "Choose a session"), forceBack: true,
                            refresh: live == nil ? nil : { await liveRefresh() }) {
                    L08Group {
                        VStack(alignment: .leading, spacing: 0) {
                            if live != nil {
                                ForEach(Array(liveSessions.enumerated()), id: \.offset) { index, item in
                                    L08OpPickRow(title: L08LiveText.codeSession(item).text(lang)) { livePick(item) }
                                        .l08OpRise(index)
                                }
                            } else {
                                ForEach(Array(sessions.enumerated()), id: \.offset) { index, item in
                                    L08OpPickRow(title: item.text(lang)) { pick(item) }
                                        .l08OpRise(index)
                                }
                            }
                        }
                        .padding(.vertical, 6)
                    }
                }
            case "themes":
                L08Scaffold(title: CheinCopy(zh: "选择主题", en: "Choose a theme"), forceBack: true) {
                    L08Group {
                        VStack(alignment: .leading, spacing: 0) {
                            ForEach(Array(liveThemes.enumerated()), id: \.offset) { index, item in
                                L08OpPickRow(title: item.name) { livePickTheme(item) }
                                    .l08OpRise(index)
                            }
                        }
                        .padding(.vertical, 6)
                    }
                }
            case "empty":
                L08Scaffold(title: CheinCopy(zh: "选择场次", en: "Choose a session"), forceBack: true) {
                    L08OpStateBox(
                        symbol: "calendar",
                        title: CheinCopy(zh: "暂无可带队的场次", en: "No sessions available to lead")
                    )
                }
            case "themes-error":
                // Live: the club's themes could not be read (E: 加载失败 with 重试, not 缺少路线或场次信息).
                L08Scaffold(title: CheinCopy(zh: "选择主题", en: "Choose a theme"), forceBack: true) {
                    L08OpStateBox(
                        symbol: "exclamationmark.triangle",
                        title: CheinCopy(zh: "加载失败", en: "Couldn't load"),
                        primary: L08Strings.retry
                    ) {
                        withAnimation(CheinMotion.glass) { phase = "loading" }
                        Task { @MainActor in await liveLoadThemes() }
                    }
                }
            case "invalid":
                L08Scaffold(title: CheinCopy(zh: "团核销码", en: "Group redemption code"), forceBack: true) {
                    L08OpStateBox(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "缺少路线或场次信息", en: "Route or session info is missing"))
                    L08Group {
                        CheinRow(CheinCopy(zh: "进入俱乐部管理", en: "Open club management").text(lang)) {
                            session.open(CheinLink.to("club-detail"), state: "owner", clubID: live?.clubID)
                        }
                    }
                    .l08OpRise(1)
                }
            case "no-permission":
                L08Scaffold(title: CheinCopy(zh: "团核销码", en: "Group redemption code"), forceBack: true) {
                    L08OpStateBox(
                        symbol: "lock",
                        title: CheinCopy(zh: "当前身份不能出码", en: "Your current role can't issue codes"),
                        primary: CheinCopy(zh: "进入俱乐部管理", en: "Open club management")
                    ) { session.open(CheinLink.to("club-detail"), state: "owner", clubID: live?.clubID) }
                }
            default:
                ready
            }
        }
        .background(CheinPaper.ground)
        .l08EdgeBack()
        .l08Pop($pop)
        .animation(CheinMotion.glass, value: phase)
        .task(id: phase) {
            guard phase == "ready" else { return }
            let ticket = token
            while !Task.isCancelled && ticket == token && phase == "ready" {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled, ticket == token, phase == "ready" else { return }
                withAnimation(CheinMotion.glass) { left = Self.tick(left) }
                if left <= 0 { refresh() }
            }
        }
        .task { await liveStart() }
        .onAppear {
            L08OpLaunch.codeName = nil
            L08AdminLaunch.topicID = nil
            L08AdminLaunch.activityID = nil
        }
        .onDisappear { token = UUID() }
        .cheinHaptic(.success, trigger: saves)
    }

    /// One second of the countdown. It stops at 0: while a live code is still being issued (a slow network) the
    /// line keeps 0s instead of counting below zero; each tick at 0 asks again, and `liveIssue` lets only one run.
    static func tick(_ left: Int) -> Int { max(0, left - 1) }

    // MARK: live (L08ClubAdminData)

    /// First appearance: the opener's session is issued straight away, with or without its theme (a session link has
    /// none); otherwise the theme's sessions are listed (one session is issued directly), else the club's themes.
    private func liveStart() async {
        guard let live, !liveStarted else { return }
        liveStarted = true
        switch live.start {
        case .issue: await liveIssue()
        case .sessions: await liveLoadSessions()
        case .themes: await liveLoadThemes()
        case .invalid: break
        }
    }

    /// The theme's sessions (first load, and 重试 after the list itself failed — there is no session to issue for yet).
    private func liveLoadSessions() async {
        guard let live, let topic = liveTopic else { return }
        if phase == "error" { withAnimation(CheinMotion.glass) { phase = "loading" } }
        let load: CheinLoad<[L08CodeSession]> = await live.data.codeSessions(clubID: live.clubID, topicID: topic)
        switch load {
        case .loaded(let rows):
            liveSessions = rows
            if rows.count == 1, let only = rows.first {
                livePick(only)
            } else {
                withAnimation(CheinMotion.glass) { phase = "normal" }
            }
        case .empty, .loading:
            withAnimation(CheinMotion.glass) { phase = "empty" }
        case .failed(let message):
            withAnimation(CheinMotion.glass) {
                phase = message == L08LiveFail.forbidden ? "no-permission" : "error"
            }
        }
    }

    /// Pull to refresh: a new code while the old one stays shown (a failed read keeps it while it has time left), or
    /// 选择场次 read again.
    private func liveRefresh() async {
        guard live != nil else { return }
        if phase == "ready" {
            await liveIssue(pulled: true)
        } else if phase == "normal" {
            await liveRefreshSessions()
        }
    }

    /// Pull to refresh on 选择场次: the list is read again and stays when the read fails; one session is not opened.
    private func liveRefreshSessions() async {
        guard let live, let topic = liveTopic else { return }
        let load: CheinLoad<[L08CodeSession]> = await live.data.codeSessions(clubID: live.clubID, topicID: topic)
        if case .loaded(let rows) = load { liveSessions = rows }
    }

    /// No theme from the opener: the club's themes that are not over (`L08ClubsData.clubEvents`). One theme goes
    /// straight to its sessions; several show 选择主题; none shows the empty state, a failed read 加载失败 with 重试.
    private func liveLoadThemes() async {
        guard let live, let club = live.clubID, let clubs = CheinData.resolve(L08ClubsData.self) else {
            withAnimation(CheinMotion.glass) { phase = "invalid" }
            return
        }
        let load: CheinLoad<[L08LiveEvent]> = await clubs.clubEvents(clubID: club)
        var open: [L08LiveEvent] = []
        if case .failed(let message) = load {
            withAnimation(CheinMotion.glass) {
                phase = message == L08LiveFail.forbidden ? "no-permission" : "themes-error"
            }
            return
        }
        if case .loaded(let rows) = load {
            open = rows.filter { (event: L08LiveEvent) -> Bool in event.status != "ended" }
        }
        if open.count == 1, let only = open.first {
            livePickTheme(only)
        } else if open.isEmpty {
            withAnimation(CheinMotion.glass) { phase = "empty" }
        } else {
            liveThemes = open
            withAnimation(CheinMotion.glass) { phase = "themes" }
        }
    }

    private func livePickTheme(_ item: L08LiveEvent) {
        liveTopic = item.id
        if name.zh.isEmpty { name = CheinCopy(zh: item.name, en: item.name) }
        withAnimation(CheinMotion.glass) { phase = "loading" }
        Task { @MainActor in await liveLoadSessions() }
    }

    private func livePick(_ item: L08CodeSession) {
        liveActivity = item.id
        name = L08LiveText.codeSession(item)
        Task { @MainActor in await liveIssue() }
    }

    /// `api/verify/groupcode/issue`; a refresh or an expired code issues a fresh one (never replays the old receipt).
    /// `pulled` (pull to refresh): a connection or server failure keeps a code that still has seconds left (a leader in
    /// front of a queue keeps it until its own time is over) and says so; a refusal still changes the page.
    private func liveIssue(pulled: Bool = false) async {
        guard let live, let activity = liveActivity, !issuing else { return }
        issuing = true
        if liveTicket == nil { withAnimation(CheinMotion.glass) { phase = "loading" } } else { fading = true }
        let result: L08GroupCodeResult = await live.data.issueGroupCode(clubID: live.clubID, topicID: liveTopic, activityID: activity)
        issuing = false
        fading = false
        switch result {
        case .issued(let ticket):
            // The first code of this page (not each 30 s refresh): the success haptic.
            if liveTicket == nil { saves += 1 }
            liveTicket = ticket
            code = ticket.code
            left = ticket.seconds
            withAnimation(CheinMotion.glass) { phase = "ready" }
        case .noPermission:
            liveTicket = nil
            withAnimation(CheinMotion.glass) { phase = "no-permission" }
        case .failed where pulled && liveTicket != nil && left > 0:
            session.say(L08Refresh.failed)
        case .signedOut, .failed:
            liveTicket = nil
            withAnimation(CheinMotion.glass) { phase = "error" }
        }
    }

    /// Picking a session replaces this screen with its code (prototype: pop, then push the ready state).
    private func pick(_ item: CheinCopy) {
        L08GroupSession.name = item
        L08OpLaunch.codeName = item
        let next = L08Route(pageID: "club-group-code", state: "ready")
        if session.path.isEmpty {
            session.path.append(next)
        } else {
            session.path[session.path.count - 1] = next
        }
    }

    /// ready / loading / error: the large title 团核销码 on the system bar, system back (no hand-drawn ✕ in the content).
    private var ready: some View {
        L08Scaffold(title: CheinCopy(zh: "团核销码", en: "Group redemption code"), forceBack: true,
                    refresh: live == nil ? nil : { await liveRefresh() }) {
                card
                    .l08OpRise(0)
                if phase == "ready" {
                    HStack(spacing: CheinRadius.s) {
                        // Live and Release: no save-to-Photos path yet, so the pill is not offered (it would toast a save that never happened).
                        if live == nil && CheinData.samplesAllowed {
                        L08OpPill(title: CheinCopy(zh: "保存到相册", en: "Save to Photos"), symbol: "arrow.down.to.line", haptic: .light, outlined: true) {
                            pop = L08Dialog(
                                title: CheinCopy(zh: "保存到相册？", en: "Save to Photos?"),
                                message: CheinCopy(zh: "城瘾想把团核销码保存为图片", en: "Chein wants to save the group redemption code as an image"),
                                confirmTitle: CheinCopy(zh: "保存", en: "Save"),
                                cancelTitle: L08Strings.cancel,
                                destructive: false,
                                onConfirm: {
                                    saves += 1
                                    session.say(L08Strings.savedPhotos)
                                }
                            )
                        }
                        }
                        L08OpPill(title: CheinCopy(zh: "刷新", en: "Refresh"), haptic: .light, outlined: true) { refresh() }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .l08OpRise(1)
                }
        }
    }

    private var card: some View {
        VStack(alignment: .center, spacing: CheinRadius.xs) {
            // The page title already says 团核销码: the card names the session, or nothing.
            if !name.zh.isEmpty {
                L08Text(copy: name, style: .body, weight: .bold)
                    .multilineTextAlignment(.center)
            }
            L08Text(copy: CheinCopy(zh: "合作商家扫码登记", en: "Partner merchants scan to register"), style: .footnote, color: CheinPaper.ink2)
                .multilineTextAlignment(.center)
            if phase == "loading" {
                L08OpSkeletonSquare(side: qrSide)
                    .padding(.vertical, CheinRadius.xs - 2)
            } else if phase == "error" {
                VStack(spacing: CheinRadius.xs) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.chein(.title1))
                        .foregroundStyle(CheinPaper.ink)
                        .accessibilityHidden(true)
                    L08Text(copy: CheinCopy(zh: "出码失败", en: "Couldn't generate code"), style: .body)
                        .padding(.bottom, CheinRadius.xs / 2)
                    // `btn secondary small` → data-state="ready": the code comes back with its 30 s countdown.
                    L08OpPill(title: L08Strings.retry, compact: true, haptic: .light) {
                        if live != nil {
                            if liveActivity == nil {
                                Task { @MainActor in await liveLoadSessions() }
                            } else {
                                Task { @MainActor in await liveIssue() }
                            }
                            return
                        }
                        left = 30
                        seed = UUID().uuidString
                        code = String(Int.random(in: 100000...999999))
                        withAnimation(CheinMotion.glass) { phase = "ready" }
                    }
                }
                .frame(maxWidth: .infinity, minHeight: qrSide)
            } else {
                Group {
                    if let liveTicket {
                        L08GroupCodeImage(ticket: liveTicket)
                    } else {
                        L08OpQR(seed: seed)
                    }
                }
                    .padding(CheinRadius.s - 2)
                    .frame(width: qrSide, height: qrSide)
                    .background(CheinPaper.primary, in: CheinRadius.continuous(CheinRadius.m))
                    .opacity(fading ? 0.15 : 1)
                    .animation(CheinMotion.glass, value: fading)
                    .padding(.vertical, CheinRadius.xs - 2)
                    .accessibilityLabel(Text(CheinCopy(zh: "团核销码", en: "Group redemption code").text(lang)))
                // A live code is a long signed token: only a short, human-readable one gets its line under the picture.
                if code.count <= 12 {
                    Text(code)
                        .font(.chein(.title2, weight: .bold).monospaced())
                        .tracking(4)
                        .foregroundStyle(CheinPaper.ink)
                        .contentTransition(.numericText())
                        .animation(CheinMotion.glass, value: code)
                }
                Text(CheinCopy(zh: "\(left)s 后自动刷新", en: "Refreshes in \(left)s").text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinPaper.ink2)
                    .contentTransition(.numericText(countsDown: true))
            }
        }
        .padding(CheinSpace.side + 4)
        .frame(maxWidth: .infinity)
        .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
    }

    private func refresh() {
        if live != nil {
            Task { @MainActor in await liveIssue() }
            return
        }
        left = 30
        fading = true
        let ticket = token
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(250))
            guard ticket == token else { return }
            seed = UUID().uuidString
            code = String(Int.random(in: 100000...999999))
            fading = false
        }
    }
}

struct L08OpSkeletonSquare: View {
    let side: CGFloat
    @State private var dim = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
            .fill(CheinColor.secondaryFill)
            .frame(width: side, height: side)
            .opacity(dim ? 0.45 : 1)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(CheinMotion.sheet.speed(0.25).repeatForever(autoreverses: true)) { dim = true }
            }
    }
}

// MARK: - 群发通知 (club-notify)

struct ClubNotifyPage: View {
    @EnvironmentObject private var session: L08Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    let state: String
    @State private var phase: String
    @State private var reloading = false
    @State private var audience = 0
    @State private var titleText: String
    @State private var bodyText: String
    @State private var previewed: Bool
    @State private var titleBad = false
    @State private var bodyBad = false
    @State private var pop: L08Dialog?
    @State private var previewFail = true
    @State private var previewing = false
    @State private var previewToken = UUID()
    @State private var previewNote: CheinCopy?
    @State private var delivered = 0
    @State private var failedCount = 0
    @State private var deliveryStatus: CheinCopy?
    @State private var sending = false
    @State private var retrying = false
    /// The last 只重试失败项 had no clear answer: 查看结果 reads the campaign before anything else.
    @State private var retryUnconfirmed = false
    /// The last 发送 had no clear answer: 查看结果 sends the first notice again (the server answers with it).
    @State private var sendUnconfirmed = false
    /// 查看结果 had no answer yet.
    @State private var checkNote: CheinCopy?
    @State private var token = UUID()
    @State private var localized = false
    @State private var successes = 0
    /// `params.activityId`: opened from 场次工具 › 通知本场成员 — the three 本场 audiences are selectable.
    @State private var eventMode: Bool
    /// The notice went out; 发送 stays dim until the content or audience changes.
    @State private var sent = false
    /// Total shown on the delivery card (the campaign's own total in live mode).
    @State private var deliveryTotal = 0
    /// Live mode only (`L08ClubsData`): club, optional session, audience counts, preview count and the sent campaign.
    let clubID: String?
    @State private var liveActivity: String?
    @State private var liveBoard: L08NotifyBoard?
    @State private var liveStarted = false
    @State private var liveRecipients: Int?
    @State private var liveCampaign: String?

    private var data: L08ClubsData? { CheinData.resolve(L08ClubsData.self) }

    /// Wire ids in the prototype's chip order.
    private static let audienceIDs: [String] = ["ALL_MEMBERS", "ADMINS", "REGISTERED", "WAITLIST", "NO_SHOW", "INACTIVE"]

    private static let sampleTitle = "周五集合点改到老码头东门"
    private static let sampleBody = "本周五 19:30 老码头东门集合，记得带充电宝和一件外套，江边风大。"

    private let audiences: [(CheinCopy, Bool, Int)] = [
        (CheinCopy(zh: "全部成员", en: "All members"), false, 26),
        (CheinCopy(zh: "管理员", en: "Admin"), false, 2),
        (CheinCopy(zh: "本场已报名", en: "Signed up for this session"), true, 6),
        (CheinCopy(zh: "本场候补", en: "This session's waitlist"), true, 0),
        (CheinCopy(zh: "本场未到场", en: "No-shows this session"), true, 1),
        (CheinCopy(zh: "近 90 天未活跃", en: "Inactive for 90 days"), false, 9)
    ]

    /// `root`: the lane's root page, opened by a link; its `activityId` param (a positive whole number) scopes the
    /// notice, and it reads no hand-over of the lane. Pushed pages: the route's param wins, then the hand-over.
    init(state: String, clubID: String? = nil, root: Bool = false, params: [String: String] = [:]) {
        self.state = state
        self.clubID = clubID
        let live = CheinData.resolve(L08ClubsData.self) != nil
        let blocked = ["loading", "error", "offline", "no-permission"].contains(state)
        let filled = !live && state != "normal" && !blocked
        _titleText = State(initialValue: filled ? ClubNotifyPage.sampleTitle : "")
        _bodyText = State(initialValue: filled ? ClubNotifyPage.sampleBody : "")
        _previewed = State(initialValue: filled)
        _phase = State(initialValue: live ? "loading" : state)
        let activity: String? = L08Launch.pick("activityId", params: params, root: root, handOver: L08OpLaunch.activityID)
        let sampleEvent: Bool = params["activityId"] != nil ? activity != nil : (!root && L08OpLaunch.activity)
        _liveActivity = State(initialValue: activity)
        _eventMode = State(initialValue: live ? activity != nil : sampleEvent)
    }

    private var count: Int {
        guard data != nil else { return audiences[audience].2 }
        if previewed, let recipients = liveRecipients { return recipients }
        let id = ClubNotifyPage.audienceIDs[audience]
        return liveBoard?.audiences.first(where: { (row: L08NotifyAudience) -> Bool in row.id == id })?.count ?? 0
    }

    /// Live: audience counts + `club:notify:send` for the club (and session when opened from 场次工具).
    private func loadLive() async {
        guard let data else { return }
        guard data.isSignedIn else {
            phase = "signed-out"
            return
        }
        reloading = true
        let result: CheinLoad<L08NotifyBoard> = await data.notifyBoard(clubID: clubID, activityID: liveActivity)
        reloading = false
        switch result {
        case .loaded(let board):
            liveBoard = board
            phase = "normal"
        case .empty:
            phase = "no-permission"
        case .failed(let message):
            switch message {
            case L08LiveFail.signedOut: phase = "signed-out"
            case L08LiveFail.forbidden: phase = "no-permission"
            case L08LiveFail.offline: phase = "offline"
            default: phase = "error"
            }
        case .loading:
            phase = "loading"
        }
    }

    /// Paints the server campaign on the delivery card; keeps reading the status while it is still delivering.
    private func applyCampaign(_ campaign: L08NotifyCampaign, announce: Bool) {
        liveCampaign = campaign.id
        deliveryTotal = campaign.total
        delivered = campaign.delivered
        failedCount = campaign.failed
        sent = true
        if !campaign.finished {
            sending = true
            deliveryStatus = CheinCopy(zh: "投递中", en: "Delivering")
            phase = "sending"
            pollCampaign(campaign.id)
            return
        }
        sending = false
        deliveryStatus = campaign.failed > 0 ? CheinCopy(zh: "部分失败", en: "Partly failed") : CheinCopy(zh: "已送达", en: "Delivered")
        phase = campaign.failed > 0 ? "partial-failed" : "delivered"
        if campaign.failed == 0 {
            successes += 1
            if announce { session.say(CheinCopy(zh: "已送达 \(campaign.total) 人", en: "Delivered to \(cheinCount(campaign.total, "person", "people"))")) }
        }
    }

    private func pollCampaign(_ id: String) {
        guard let data, let board = liveBoard else { return }
        let ticket = UUID()
        token = ticket
        Task { @MainActor in
            for _ in 0..<15 {
                try? await Task.sleep(for: .seconds(2))
                guard ticket == token else { return }
                if case .loaded(let campaign) = await data.notifyStatus(clubID: board.clubID, activityID: board.activityID, campaignID: id) {
                    guard ticket == token else { return }
                    deliveryTotal = campaign.total
                    delivered = campaign.delivered
                    failedCount = campaign.failed
                    if campaign.finished {
                        applyCampaign(campaign, announce: true)
                        return
                    }
                }
            }
            guard ticket == token else { return }
            // Still delivering in the background: stop polling, keep the numbers shown.
            sending = false
            deliveryStatus = CheinCopy(zh: "后台投递中", en: "Delivering in the background")
        }
    }

    private func liveSendResult(_ result: L08NotifySendResult, retry: Bool) {
        switch result {
        case .sent(let campaign):
            applyCampaign(campaign, announce: !retry)
            if retry && campaign.finished && campaign.failed == 0 {
                session.say(CheinCopy(zh: "失败项已重新送达", en: "Failed items were redelivered"))
            } else if retry && campaign.finished {
                session.say(CheinCopy(zh: "仍有 \(campaign.failed) 项失败", en: "\(cheinCount(campaign.failed, "item", "items")) still failed"))
            }
        case .sentUnread:
            sending = false
            sent = true
            deliveryStatus = CheinCopy(zh: "未确认", en: "Not confirmed")
            phase = "delivered"
            successes += 1
        case .signedOut:
            sending = false
            if !retry { clearDelivery() }
            session.say(L08MembersCopy.writeFailed(.signedOut))
        case .rejected(let message):
            sending = false
            if !retry {
                phase = "normal"
                clearDelivery()
            }
            let refused: String = retry ? "Retry not sent" : "Not sent"
            session.say(message.map { (text: String) -> CheinCopy in L08LiveMap.server(text, english: refused) }
                ?? L08MembersCopy.writeFailed(.rejected(message: nil)))
        case .notSent(let message):
            sending = false
            if !retry {
                phase = "normal"
                clearDelivery()
                invalidatePreview()
            }
            // Our own words, never the server's sentence.
            _ = message
            // A retry keeps the notice and its 只重试失败项: nothing to preview again.
            session.say(retry
                ? CheinCopy(zh: "重试没有发出，请稍后再试", en: "Retry not sent. Try again later")
                : CheinCopy(zh: "没有发送，请重新预览受众后再发", en: "Not sent. Preview the audience again, then send"))
        case .unknown:
            // Never offer a blind resend: the coordinator keeps this notice locked until its outcome is known.
            sending = false
            sent = true
            if retry {
                deliveryStatus = CheinCopy(zh: "未确认", en: "Not confirmed")
                retryUnconfirmed = true
            } else {
                // No notice to show: the card stays out until 查看结果 has an answer.
                deliveryStatus = nil
                checkNote = nil
                sendUnconfirmed = true
            }
            session.say(L08MembersCopy.writeFailed(.unknown(message: nil)))
        }
    }
    /// Live: the preview answered without a count (`recipientCount` not sent): unknown, never 0 people.
    private var countUnknown: Bool { data != nil && previewed && liveRecipients == nil }
    private var canSend: Bool { previewed && (countUnknown || count > 0) && !sending && !sent }
    private var showsForm: Bool { ["normal", "previewed", "sending", "delivered", "partial-failed"].contains(phase) }

    var body: some View {
        let title = CheinCopy(zh: "群发通知", en: "Broadcast notification")
        // System back while there is nothing to lose; with an unsent draft, Cancel (`.cancellationAction`) asks first.
        L08Scaffold(title: title, forceBack: true, onBack: guardsLeave ? { askLeave() } : nil) {
            // Live: the board names no session, so the sample session line is fixture-only (as on club-roles).
            if eventMode && data == nil {
                L08Text(copy: CheinCopy(zh: "外滩夜行档案 · 12月12日 19:30 场", en: "Bund Night Walk archive · Dec 12 19:30 session"), style: .subhead, color: CheinPaper.ink2)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, -CheinRadius.s)
            }
            content
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            // QA-150: inside a stack the bar takes no height before the preview.
            VStack(spacing: 0) {
                if showsForm && previewed { bottomBar }
            }
        }
        .onAppear {
            L08OpLaunch.activity = false
            L08OpLaunch.activityID = nil
            localize()
            if data == nil && (state == "sending" || state == "delivered" || state == "partial-failed") {
                beginDelivery(fail: state == "partial-failed", announce: false)
            }
        }
        .task {
            // Runs again when the sign-in page closes: a signed-out page reads again.
            guard data != nil, !liveStarted || phase == "signed-out" else { return }
            liveStarted = true
            await loadLive()
        }
        .onDisappear {
            token = UUID()
            session.toast = nil
        }
        .l08EdgeBack()
        .l08Pop($pop)
        .animation(CheinMotion.push, value: phase)
        .animation(CheinMotion.push, value: previewed)
        .animation(CheinMotion.push, value: previewing)
        .cheinHaptic(.success, trigger: successes)
    }

    @ViewBuilder private var content: some View {
        switch phase {
        case "loading":
            L08OpSkeleton()
        case "signed-out":
            L08OpStateBox(symbol: "person", title: CheinCopy(zh: "登录后发通知", en: "Sign in to send notices"), primary: L08RsCopy.logIn) {
                session.open("login")
            }
        case "no-permission":
            L08OpStateBox(symbol: "lock", title: CheinCopy(zh: "当前身份不能发通知", en: "Your current role can't send notices"), primary: L08OpCopy.toClub) {
                session.open(CheinLink.to("club-detail"), clubID: clubID)
            }
        case "offline":
            L08OpStateBox(
                symbol: "wifi.slash",
                title: CheinCopy(zh: "网络连接失败", en: "Network connection failed"),
                detail: CheinCopy(zh: "检查网络后重试", en: "Check your network and retry"),
                primary: L08Strings.reload,
                busy: reloading,
                action: reload
            )
        case "error":
            L08OpStateBox(
                symbol: "exclamationmark.triangle",
                title: CheinCopy(zh: "加载失败", en: "Couldn't load"),
                primary: L08Strings.retry,
                busy: reloading,
                action: reload
            )
        default:
            VStack(alignment: .leading, spacing: CheinRadius.xs) { form }
        }
    }

    @ViewBuilder private var form: some View {
        L08OpGroupTitle(copy: CheinCopy(zh: "选择受众", en: "Choose an audience"), top: CheinRadius.xs)
        // The three 本场 audiences exist only in a session notice (场次工具 › 通知本场成员); club-wide they are not drawn.
        L08WrapLayout(spacing: CheinRadius.xs) {
            ForEach(Array(audiences.enumerated()), id: \.offset) { index, item in
                if eventMode || !item.1 {
                    L08OpChip(title: item.0, on: audience == index) {
                        if audience != index {
                            audience = index
                            invalidatePreview()
                        }
                    }
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .l08OpRise(0)
        L08OpGroupTitle(copy: CheinCopy(zh: "内容", en: "Content"), top: CheinRadius.s)
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            VStack(alignment: .leading, spacing: 0) {
                L08Text(copy: CheinCopy(zh: "标题", en: "Title"), style: .footnote, weight: .medium, color: CheinPaper.ink2)
                    .padding(.horizontal, 18)
                    .padding(.top, CheinRadius.s - 2)
                L08Field(title: CheinCopy(zh: "例如：周六集合提醒", en: "e.g. Saturday meetup reminder").text(lang), text: $titleText, limit: 90, embedded: true)
                    .onChange(of: titleText) { old, newValue in
                        if old == ClubNotifyPage.sampleTitle && newValue.hasPrefix("Friday meeting point") { return }
                        titleBad = false
                        invalidatePreview()
                    }
            }
            .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.card))
            .overlay(
                RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous)
                    .strokeBorder(CheinColor.destructive, lineWidth: titleBad ? 1 : 0)
            )
            counter(bad: titleBad, error: CheinCopy(zh: "标题需为 1–80 字", en: "Title must be 1–80 characters"), count: titleText.count, max: 80)
            VStack(alignment: .leading, spacing: 0) {
                L08Text(copy: CheinCopy(zh: "内容", en: "Content"), style: .footnote, weight: .medium, color: CheinPaper.ink2)
                    .padding(.horizontal, 18)
                    .padding(.top, CheinRadius.s - 2)
                L08Area(title: CheinCopy(zh: "写清集合时间、地点与需要准备的物品", en: "Specify the meeting time, place, and what to bring").text(lang), text: $bodyText, limit: 1100, embedded: true)
                    .onChange(of: bodyText) { old, newValue in
                        if old == ClubNotifyPage.sampleBody && newValue.hasPrefix("This Friday") { return }
                        bodyBad = false
                        invalidatePreview()
                    }
            }
            .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.card))
            .overlay(
                RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous)
                    .strokeBorder(CheinColor.destructive, lineWidth: bodyBad ? 1 : 0)
            )
            counter(bad: bodyBad, error: CheinCopy(zh: "内容需为 1–1000 字", en: "Content must be 1–1000 characters"), count: bodyText.count, max: 1000)
        }
        .padding(.horizontal, CheinSpace.side)
        .l08OpRise(1)
        L08OpPill(title: CheinCopy(zh: "预览受众", en: "Preview audience"), busy: previewing, haptic: .light, outlined: true) { preview() }
            .padding(.horizontal, CheinSpace.side)
        if previewing {
            RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
                .fill(CheinPaper.card)
                .frame(height: CheinSpace.fieldHeight)
                .padding(.horizontal, CheinSpace.side)
                .transition(.opacity)
        }
        if sendUnconfirmed {
            L08OpInlineErr(title: CheinCopy(zh: "未确认", en: "Not confirmed"), detail: checkNote,
                           action: CheinCopy(zh: "查看结果", en: "Check result"), busy: retrying, onAction: checkRetry)
                .transition(.l08OpRow)
        } else if let previewNote {
            L08OpInlineErr(title: CheinCopy(zh: "受众预览失败", en: "Audience preview failed"), detail: previewNote, action: L08Strings.retry, busy: previewing, onAction: preview)
                .transition(.l08OpRow)
        }
        if previewed {
            previewCard
                .transition(.l08OpRow)
        }
        if !previewed { sendButton }
        if deliveryStatus != nil {
            delivery
                .transition(.l08OpRow)
        }
    }

    /// `.field .hint`: the error (when any) then the counter, leading under the field.
    private func counter(bad: Bool, error: CheinCopy, count: Int, max: Int) -> some View {
        HStack(alignment: .top, spacing: CheinRadius.xs) {
            if bad {
                L08Text(copy: error, style: .footnote, color: CheinColor.destructive)
                    .transition(.opacity)
            }
            Text(verbatim: "\(count)/\(max)")
                .font(.chein(.caption).monospacedDigit())
                .foregroundStyle(bad ? CheinColor.destructive : CheinPaper.ink3)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, CheinRadius.s - 2)
        // The reference keeps ~26 pt between a counter and the next field / 预览受众.
        .padding(.bottom, CheinRadius.s - 2)
        .animation(CheinMotion.glass, value: bad)
    }

    /// 发送站内通知: in the form until the audience is previewed (about 20 pt under 预览受众, as in the reference), then
    /// in the bottom bar. Only the bar carries the kit's fade: its band would push the button down inside the form.
    private var sendButton: some View {
        L08OpPill(title: CheinCopy(zh: "发送站内通知", en: "Send in-app notice"), kind: .primary, ready: canSend) { send() }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.s)
            .padding(.bottom, CheinRadius.xs)
    }

    private var bottomBar: some View {
        sendButton.cheinBottomFade(overlapping: CheinRadius.s)
    }

    private var previewCard: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            pairLayout {
                L08Text(copy: count == 0 && !countUnknown ? CheinCopy(zh: "0 人", en: "0 people") : audiences[audience].0, color: CheinPaper.ink2)
                if !typeSize.isAccessibilitySize { Spacer(minLength: CheinSpace.side) }
                if !countUnknown {
                    L08Text(copy: count == 0 ? CheinCopy(zh: "该分群暂无成员", en: "This segment has no members yet") : CheinCopy(zh: "\(count) 人", en: "\(cheinCount(count, "person", "people"))"), weight: .bold)
                }
            }
            if count > 0 && data == nil {
                HStack(spacing: -CheinRadius.xs + 2) {
                    ForEach(Array(L08Data.people.prefix(min(count, 6)).enumerated()), id: \.offset) { _, person in
                        L08OpAvatar(name: person.name, size: CheinSpace.titleToContent + 2)
                            .overlay(Circle().strokeBorder(CheinPaper.card, lineWidth: 2))
                    }
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.s)
        .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
    }

    private var delivery: some View {
        let total = deliveryTotal
        let pending = max(0, total - delivered - failedCount)
        let fraction: CGFloat = total == 0 ? 1 : CGFloat(delivered) / CGFloat(total)
        return VStack(alignment: .leading, spacing: CheinRadius.s) {
            L08OpGroupTitle(copy: CheinCopy(zh: "投递状态", en: "Delivery status"), top: CheinRadius.s)
            VStack(spacing: 0) {
                metric(CheinCopy(zh: "状态", en: "Status"), deliveryStatus ?? CheinCopy(zh: "投递中", en: "Delivering"))
                // Not known yet (the preview sent no count): left out until the server's campaign says it.
                if total > 0 || data == nil {
                    metric(CheinCopy(zh: "总人数", en: "Total people"), CheinCopy(zh: "\(total) 人", en: "\(cheinCount(total, "person", "people"))"))
                }
            }
            .padding(.vertical, CheinRadius.xs)
            .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.m))
            .padding(.horizontal, CheinSpace.side)
            // `.clubs-a-bar`: the filled share grows from the leading edge (scaled, so no GeometryReader is needed).
            Capsule()
                .fill(CheinColor.secondaryFill)
                .frame(maxWidth: .infinity)
                .frame(height: 6)
                .overlay(alignment: .leading) {
                    Capsule()
                        .fill(CheinColor.success)
                        .scaleEffect(x: max(fraction, 0.001), y: 1, anchor: .leading)
                        .animation(CheinMotion.push, value: delivered)
                }
                .clipShape(Capsule())
                .padding(.horizontal, CheinSpace.side)
            statsLayout {
                stat(delivered, CheinCopy(zh: "已送达站内", en: "Delivered in app"), CheinPaper.ink)
                stat(pending, CheinCopy(zh: "待投递", en: "Awaiting delivery"), CheinPaper.ink)
                stat(failedCount, CheinCopy(zh: "失败", en: "Failed"), failedCount > 0 ? CheinColor.destructive : CheinPaper.ink)
            }
            .padding(.horizontal, CheinSpace.side)
            if retryUnconfirmed {
                L08OpPill(title: CheinCopy(zh: "查看结果", en: "Check result"), busy: retrying) { checkRetry() }
                    .padding(.horizontal, CheinSpace.side)
                    .transition(.opacity)
            } else if failedCount > 0 {
                L08OpPill(title: CheinCopy(zh: "只重试失败项", en: "Retry failed items only"), busy: retrying) { retryFailed() }
                    .padding(.horizontal, CheinSpace.side)
                    .transition(.opacity)
            }
        }
        .animation(CheinMotion.push, value: failedCount)
    }

    /// A label and its value side by side; stacked at the accessibility sizes so neither is squeezed.
    private var pairLayout: AnyLayout {
        typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
    }

    /// Three tiles in a row; one under the other at the accessibility sizes.
    private var statsLayout: AnyLayout {
        typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: CheinRadius.xs))
            : AnyLayout(HStackLayout(alignment: .top, spacing: CheinRadius.xs))
    }

    private func metric(_ title: CheinCopy, _ value: CheinCopy) -> some View {
        pairLayout {
            L08Text(copy: title, color: CheinPaper.ink2)
            if !typeSize.isAccessibilitySize { Spacer(minLength: CheinSpace.side) }
            L08Text(copy: value, weight: .semibold)
                .contentTransition(.opacity)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinHit.minimum)
    }

    private func stat(_ value: Int, _ label: CheinCopy, _ color: Color) -> some View {
        VStack(spacing: 2) {
            Text("\(value)")
                .font(.chein(.title3, weight: .bold).monospacedDigit())
                .foregroundStyle(color)
                .contentTransition(.numericText())
                .animation(CheinMotion.push, value: value)
            L08Text(copy: label, style: .caption, color: CheinPaper.ink2)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
        .padding(.vertical, CheinRadius.xs)
        .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.s))
    }

    private func localize() {
        guard lang == .en, !localized else { return }
        localized = true
        if titleText == ClubNotifyPage.sampleTitle { titleText = "Friday meeting point moved to the east gate of Old Dock" }
        if bodyText == ClubNotifyPage.sampleBody {
            bodyText = "This Friday 19:30 at the Old Dock east gate. Bring a power bank and a jacket. It's windy by the river."
        }
    }

    private func reload() {
        guard !reloading else { return }
        if data != nil {
            Task { @MainActor in await loadLive() }
            return
        }
        reloading = true
        let ticket = token
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(900))
            guard ticket == token else { return }
            reloading = false
            successes += 1
            phase = "normal"
        }
    }

    private func invalidatePreview() {
        liveRecipients = nil
        previewed = false
        sent = false
        previewNote = nil
        previewing = false
        previewToken = UUID()
    }

    private func valid() -> Bool {
        let title = titleText.trimmingCharacters(in: .whitespacesAndNewlines)
        let body = bodyText.trimmingCharacters(in: .whitespacesAndNewlines)
        withAnimation(CheinMotion.glass) {
            titleBad = title.isEmpty || title.count > 80
            bodyBad = body.isEmpty || body.count > 1000
        }
        return !titleBad && !bodyBad
    }

    private func preview() {
        guard !previewing else { return }
        guard valid() else {
            session.say(titleBad ? CheinCopy(zh: "标题需为 1–80 字", en: "Title must be 1–80 characters") : CheinCopy(zh: "内容需为 1–1000 字", en: "Content must be 1–1000 characters"))
            return
        }
        previewNote = nil
        previewed = false
        previewing = true
        let ticket = previewToken
        if let data, let board = liveBoard {
            let audienceID = ClubNotifyPage.audienceIDs[audience]
            let title = titleText
            let content = bodyText
            Task { @MainActor in
                let result: L08NotifyPreview = await data.notifyPreview(clubID: board.clubID, activityID: board.activityID,
                                                                        audience: audienceID, title: title, content: content)
                guard ticket == previewToken else { return }
                previewing = false
                switch result {
                case .ready(let recipients):
                    liveRecipients = recipients
                    previewed = true
                case .signedOut:
                    session.say(L08MembersCopy.writeFailed(.signedOut))
                case .failed(let message):
                    // Our own words, never the server's sentence.
                    _ = message
                    previewNote = CheinCopy(zh: "受众预览不可用", en: "Audience preview unavailable")
                case .unconfirmed:
                    checkNote = nil
                    sendUnconfirmed = true
                }
            }
            return
        }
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
            previewed = true
        }
    }

    private var guardsLeave: Bool {
        let draft = !titleText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !bodyText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let unsent = !sending && !sent && phase != "sending" && phase != "delivered" && phase != "partial-failed"
        return draft && unsent
    }

    private func askLeave() {
        guard guardsLeave else {
            session.back()
            return
        }
        pop = L08Dialog(
            title: CheinCopy(zh: "放弃未发送的通知？", en: "Leave this unsent notice?"),
            message: CheinCopy(zh: "已填写的标题和正文不会保留。", en: "The title and body you wrote won't be kept."),
            confirmTitle: CheinCopy(zh: "放弃", en: "Leave"),
            cancelTitle: CheinCopy(zh: "继续编辑", en: "Continue editing"),
            destructive: true,
            onConfirm: { session.back() }
        )
    }

    private func send() {
        guard canSend else {
            if sending { return }
            if sent {
                session.say(CheinCopy(zh: "这条通知已发出，改动内容或受众后才能再发", en: "This notice was sent. Change the content or audience to send again"))
                return
            }
            if !valid() {
                session.say(titleBad ? CheinCopy(zh: "标题需为 1–80 字", en: "Title must be 1–80 characters") : CheinCopy(zh: "内容需为 1–1000 字", en: "Content must be 1–1000 characters"))
            } else if previewed && count == 0 && !countUnknown {
                session.say(CheinCopy(zh: "该分群暂无成员", en: "This segment has no members yet"))
            } else {
                session.say(CheinCopy(zh: "先预览受众，确认发给多少人", en: "Preview the audience first and confirm how many it will reach"))
            }
            return
        }
        let total = count
        pop = L08Dialog(
            title: countUnknown ? CheinCopy(zh: "发送通知？", en: "Send this notice?")
                : CheinCopy(zh: "发送给 \(total) 人？", en: "Send to \(cheinCount(total, "person", "people"))?"),
            message: CheinCopy(zh: "发出后不能撤回", en: "Can't be recalled once sent"),
            confirmTitle: CheinCopy(zh: "发送", en: "Send"),
            cancelTitle: L08Strings.cancel,
            destructive: false,
            onConfirm: {
                if data != nil {
                    liveSend()
                } else {
                    beginDelivery(fail: state == "partial-failed", announce: true)
                }
            }
        )
    }

    /// A refused first send: no 投递状态 card, nothing went out.
    private func clearDelivery() {
        deliveryStatus = nil
        deliveryTotal = 0
    }

    /// Live send: confirms exactly the previewed notice (`api/club/event-notification/send`).
    private func liveSend() {
        guard let data, let board = liveBoard, !sending else { return }
        sending = true
        delivered = 0
        failedCount = 0
        deliveryTotal = countUnknown ? 0 : count
        deliveryStatus = CheinCopy(zh: "投递中", en: "Delivering")
        phase = "sending"
        let audienceID = ClubNotifyPage.audienceIDs[audience]
        let title = titleText
        let content = bodyText
        Task { @MainActor in
            let result: L08NotifySendResult = await data.notifySend(clubID: board.clubID, activityID: board.activityID,
                                                                    audience: audienceID, title: title, content: content)
            liveSendResult(result, retry: false)
        }
    }

    /// Prototype `deliver()`: 350 ms ticks of ceil(total / 6) until everyone but the failures is reached.
    private func beginDelivery(fail: Bool, announce: Bool) {
        let total = count
        deliveryTotal = total
        let bad = fail ? min(3, total) : 0
        let target = max(0, total - bad)
        let step = max(1, Int((Double(total) / 6).rounded(.up)))
        delivered = 0
        failedCount = 0
        sending = true
        deliveryStatus = CheinCopy(zh: "投递中", en: "Delivering")
        phase = "sending"
        let ticket = UUID()
        token = ticket
        Task { @MainActor in
            while delivered < target {
                try? await Task.sleep(for: .milliseconds(350))
                guard ticket == token else { return }
                delivered = min(target, delivered + step)
            }
            guard ticket == token else { return }
            failedCount = bad
            sending = false
            sent = true
            deliveryStatus = bad > 0 ? CheinCopy(zh: "部分失败", en: "Partly failed") : CheinCopy(zh: "已送达", en: "Delivered")
            phase = bad > 0 ? "partial-failed" : "delivered"
            if bad == 0 {
                successes += 1
                if announce { session.say(CheinCopy(zh: "已送达 \(total) 人", en: "Delivered to \(cheinCount(total, "person", "people"))")) }
            }
        }
    }

    /// 查看结果 after an unconfirmed retry: reads the campaign status and shows it; nothing is sent.
    private func checkRetry() {
        guard !retrying, let data, let board = liveBoard else { return }
        if sendUnconfirmed {
            retrying = true
            let audienceID = ClubNotifyPage.audienceIDs[audience]
            let title = titleText
            let content = bodyText
            Task { @MainActor in
                let check: L08NotifyCheck = await data.notifyCheckSend(clubID: board.clubID, activityID: board.activityID,
                                                                       audience: audienceID, title: title, content: content)
                retrying = false
                checkNote = check == .noResult ? L08NotifyCheckCopy.line(check) : nil
                switch check {
                case .sent(let result):
                    sendUnconfirmed = false
                    liveSendResult(result, retry: false)
                case .earlierSent:
                    // Title, text and audience stay as typed; 发送 is ready again after a fresh preview (a new request).
                    sendUnconfirmed = false
                    sending = false
                    deliveryStatus = nil
                    invalidatePreview()
                    phase = "normal"
                    if let line = L08NotifyCheckCopy.line(check) { session.say(line) }
                    preview()
                case .noResult:
                    return
                }
            }
            return
        }
        guard let campaign = liveCampaign else { return }
        retrying = true
        Task { @MainActor in
            let settled: Bool = await data.notifyCheckRetry(clubID: board.clubID, activityID: board.activityID, campaignID: campaign)
            guard settled else {
                retrying = false
                session.say(L08NotifyCheckCopy.noResult)
                return
            }
            let status: CheinLoad<L08NotifyCampaign> = await data.notifyStatus(clubID: board.clubID, activityID: board.activityID, campaignID: campaign)
            retrying = false
            retryUnconfirmed = false
            if case .loaded(let row) = status { applyCampaign(row, announce: false) }
        }
    }

    private func retryFailed() {
        guard !retrying else { return }
        if let data, let board = liveBoard {
            guard let campaign = liveCampaign else { return }
            retrying = true
            Task { @MainActor in
                let result: L08NotifySendResult = await data.notifyRetry(clubID: board.clubID, activityID: board.activityID, campaignID: campaign)
                retrying = false
                liveSendResult(result, retry: true)
            }
            return
        }
        retrying = true
        let ticket = token
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(900))
            guard ticket == token else { return }
            retrying = false
            delivered = deliveryTotal
            failedCount = 0
            deliveryStatus = CheinCopy(zh: "已送达", en: "Delivered")
            phase = "delivered"
            successes += 1
            session.say(CheinCopy(zh: "失败项已重新送达", en: "Failed items were redelivered"))
        }
    }
}

// MARK: - 转让主理人 (club-transfer)

struct ClubTransferPage: View {
    @EnvironmentObject private var session: L08Session
    @Environment(\.cheinLang) private var lang
    let state: String
    /// Nobody is picked in advance (U3 12-22): 转让 stays disabled until the owner chooses someone.
    @State private var selected: Int?
    @State private var done: Bool
    @State private var pop: L08Dialog?
    @State private var picks = 0
    @State private var successes = 0
    @State private var asked = false

    private let people: [(CheinCopy, CheinCopy)] = [
        (CheinCopy(zh: "阿柚", en: "Ayou"), CheinCopy(zh: "管理员 · 带队 34 次", en: "Admin · Led 34 times")),
        (CheinCopy(zh: "林野", en: "Lin Ye"), CheinCopy(zh: "领队 · 带队 12 次", en: "Lead · Led 12 times")),
        (CheinCopy(zh: "老周", en: "Lao Zhou"), CheinCopy(zh: "成员 · 加入 1 年", en: "Member · Joined 1 year ago"))
    ]
    /// zz-club3 transfer candidates' memoji, in the same order as `people`.
    private let faces: [String] = ["member/memoji-2.webp", "member/memoji-1.webp", "member/memoji-3.webp"]

    @State private var phase: String

    init(state: String) {
        self.state = state
        _done = State(initialValue: state == "done")
        _phase = State(initialValue: state)
        // The states after a pick (confirm / done / pending) show the person the preview picked.
        _selected = State(initialValue: Self.preselected(state: state))
    }

    /// Only states that are past the pick carry a person; `normal` and `failed` start with nobody chosen.
    static func preselected(state: String) -> Int? {
        ["confirm", "done", "pending"].contains(state) ? 0 : nil
    }

    static func canTransfer(selected: Int?) -> Bool { selected != nil }

    private var chosen: CheinCopy { people[selected ?? 0].0 }
    private var title: CheinCopy { CheinCopy(zh: "转让主理人", en: "Transfer host role") }

    private func reload() {
        phase = "loading"
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(800))
            withAnimation(CheinMotion.push) { phase = "normal" }
        }
    }

    /// State-gap conditions (loading / error / empty / pending / no-permission), one forward action each.
    private var gapState: Bool { ["loading", "error", "empty", "pending", "no-permission"].contains(phase) }

    @ViewBuilder private var gapBody: some View {
        switch phase {
        case "loading":
            // L08OpSkeleton carries its own 16 pt side inset (club-transfer@loading showed it doubled).
            L08OpSkeleton()
                .accessibilityLabel(Text(CheinCopy(zh: "正在加载可转让的成员", en: "Loading eligible members").text(lang)))
        case "error":
            L08OpStateBox(
                symbol: "exclamationmark.triangle",
                title: CheinCopy(zh: "成员名单没能加载", en: "Couldn't load the member list"),
                detail: L08RsCopy.hiccup,
                primary: L08Strings.reload
            ) { reload() }
        case "empty":
            L08OpStateBox(
                symbol: "person.2",
                title: CheinCopy(zh: "暂时没有可转让的成员", en: "No one can take over yet"),
                detail: CheinCopy(zh: "需加入满 30 天并实名", en: "Member for 30+ days and verified"),
                primary: CheinCopy(zh: "邀请成员", en: "Invite members")
            ) { session.showShare() }
        case "no-permission":
            L08OpStateBox(
                symbol: "lock",
                title: CheinCopy(zh: "仅主理人可转让", en: "Only the host can transfer"),
                detail: L08RsCopy.membersOnly,
                primary: CheinCopy(zh: "返回俱乐部", en: "Back to the club")
            ) { session.back() }
        default:
            L08OpStateBox(
                symbol: "clock",
                title: CheinCopy(zh: "等待\(chosen.zh)确认", en: "Waiting for \(chosen.en)"),
                detail: CheinCopy(zh: "48 小时内有效", en: "Valid for 48 hours"),
                primary: CheinCopy(zh: "撤回转让", en: "Withdraw transfer"),
                secondaryStyle: true
            ) { askWithdraw() }
        }
    }

    private func askWithdraw() {
        pop = L08Dialog(
            title: CheinCopy(zh: "撤回这次转让？", en: "Withdraw this transfer?"),
            message: CheinCopy(zh: "撤回后\(chosen.zh)会收到通知，你可以稍后重新发起。", en: "\(chosen.en) will be notified. You can start a new transfer later."),
            confirmTitle: CheinCopy(zh: "撤回转让", en: "Withdraw transfer"),
            cancelTitle: L08Strings.cancel,
            destructive: true,
            onConfirm: {
                withAnimation(CheinMotion.push) { phase = "normal" }
            }
        )
    }

    var body: some View {
        Group {
            if gapState {
                L08Scaffold(title: title, forceBack: true) {
                    gapBody
                }
                .transition(.opacity)
            } else if done {
                // zz-club3 `done`: the large title stays; a state-box with the bare check icon and 完成 (data-back).
                L08Scaffold(title: CheinCopy(zh: "转让主理人", en: "Transfer host role"), forceBack: true) {
                    L08OpStateBox(
                        symbol: "checkmark",
                        title: CheinCopy(zh: "已发起转让", en: "Transfer started"),
                        detail: CheinCopy(zh: "\(chosen.zh)确认后生效", en: "Takes effect when \(chosen.en) accepts"),
                        primary: CheinCopy(zh: "完成", en: "Done"),
                        bare: true
                    ) { session.back() }
                }
                .transition(.opacity.combined(with: .scale(scale: 0.96)))
            } else {
                L08Scaffold(title: title, forceBack: true) {
                    if phase == "failed" {
                        L08GapBanner(
                            copy: CheinCopy(zh: "\(people[0].0.zh)未实名，换一位成员", en: "\(people[0].0.en) is not verified — pick someone else"),
                            symbol: "exclamationmark.triangle"
                        )
                        .padding(.horizontal, CheinSpace.side)
                    }
                    L08OpGroupTitle(copy: CheinCopy(zh: "选择新主理人", en: "Choose new host"), top: phase == "failed" ? CheinRadius.s : CheinRadius.xs - 2)
                    L08Group {
                        ForEach(Array(people.enumerated()), id: \.offset) { index, person in
                            Button {
                                if selected != index { picks += 1 }
                                withAnimation(CheinMotion.glass) { selected = index }
                            } label: {
                                HStack(alignment: .center, spacing: CheinRadius.s) {
                                    L08OpAvatar(name: person.0, size: CheinSpace.titleToContent + CheinRadius.s, path: faces[index % faces.count])
                                    VStack(alignment: .leading, spacing: 0) {
                                        L08Text(copy: person.0, style: .body, weight: .medium)
                                        L08Text(copy: person.1, style: .subhead, color: CheinPaper.ink2)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    L08OpRadio(on: selected == index)
                                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                }
                                .padding(.leading, CheinSpace.side)
                                .padding(.trailing, CheinRadius.xs)
                                .frame(minHeight: CheinSpace.rowHeight + CheinRadius.xs)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(L08PressStyle())
                            .accessibilityLabel(Text(CheinCopy(zh: "选择 \(person.0.zh)", en: "Choose \(person.0.en)").text(lang)))
                            .accessibilityAddTraits(selected == index ? .isSelected : [])
                        }
                    }
                    .l08OpRise(1)
                    L08Foot(copy: CheinCopy(zh: "收入与结算账户一并转交", en: "Income and payout account transfer too"))
                        .padding(.horizontal, CheinSpace.side)
                    // `.cta` + `btn danger` (red ink on a red wash) right under the list, as on the reference.
                    L08OpDangerPill(title: CheinCopy(zh: "转让", en: "Transfer")) { ask() }
                        .disabled(!Self.canTransfer(selected: selected))
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.top, CheinRadius.xs / 2)
                        .l08OpRise(2)
                }
                .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinPaper.ground)
        .animation(CheinMotion.push, value: done)
        .animation(CheinMotion.push, value: phase)
        .l08EdgeBack()
        .l08Pop($pop)
        .cheinHaptic(.selection, trigger: picks)
        .cheinHaptic(.success, trigger: successes)
        .task {
            // `confirm` state (also opened by link): the dialog is asked for once the push has finished, so the
            // system alert is not dropped while the navigation transition is still running.
            guard state == "confirm", !asked else { return }
            try? await Task.sleep(for: .milliseconds(450))
            guard !Task.isCancelled, !asked else { return }
            asked = true
            ask()
        }
    }

    private func ask() {
        guard selected != nil else { return }
        let name = chosen
        pop = L08Dialog(
            title: CheinCopy(zh: "把俱乐部转让给\(name.zh)？", en: "Transfer the club to \(name.en)?"),
            message: CheinCopy(zh: "对方确认后立即生效，不能撤回。", en: "Takes effect once they confirm. Can't be undone."),
            confirmTitle: CheinCopy(zh: "确认转让", en: "Confirm transfer"),
            cancelTitle: L08Strings.cancel,
            destructive: true,
            onConfirm: {
                successes += 1
                withAnimation(CheinMotion.push) { done = true }
            }
        )
    }
}

// MARK: - AI 策划 (club-ai-plan)

private struct L08OpPlan {
    let title: CheinCopy
    let meta: [CheinCopy]
    let steps: [CheinCopy]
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
    @State private var successes = 0
    @State private var picks = 0

    private static let sampleIdea = "周五晚上带新人走一次外滩，轻松一点，结束能拍合照"

    private let fonts: [CheinCopy] = [
        CheinCopy(zh: "经典", en: "Classic"),
        CheinCopy(zh: "优雅", en: "Elegant"),
        CheinCopy(zh: "趣味", en: "Fun"),
        CheinCopy(zh: "打字机", en: "Typewriter"),
        CheinCopy(zh: "窄体", en: "Condensed")
    ]
    private let swatches: [Color] = [
        CheinColor.success, CheinColor.accent, CheinPaper.ink2, CheinPaper.primary,
        CheinColor.warning, CheinColor.strong, CheinPaper.seal, CheinColor.secondaryFill
    ]

    private let plans: [L08OpPlan] = [
        L08OpPlan(
            title: CheinCopy(zh: "周五夜行 · 外滩到北外滩", en: "Friday night walk · the Bund to North Bund"),
            meta: [
                CheinCopy(zh: "周五 19:30", en: "Fri 19:30"),
                CheinCopy(zh: "2.5 小时", en: "2.5 hours"),
                CheinCopy(zh: "12–20 人", en: "12–20 people"),
                CheinCopy(zh: "¥0 起", en: "from ¥0")
            ],
            steps: [
                CheinCopy(zh: "老码头集合，发每人一张线索卡", en: "Meet at Old Dock — everyone gets a clue card"),
                CheinCopy(zh: "沿中山东二路三站解谜，组队计分", en: "Three puzzle stops along E. Zhongshan Rd No.2, team scoring"),
                CheinCopy(zh: "外白渡桥拍合照，盖俱乐部印章", en: "Group photo at Waibaidu Bridge, stamp the club seal"),
                CheinCopy(zh: "北外滩收尾，最快小队得限定邮票", en: "Finish at North Bund — fastest team wins a limited stamp")
            ]
        ),
        L08OpPlan(
            title: CheinCopy(zh: "周末胶片散步 · 苏州河", en: "Weekend film walk · Suzhou Creek"),
            meta: [
                CheinCopy(zh: "周六 14:00", en: "Sat 14:00"),
                CheinCopy(zh: "3 小时", en: "3 hours"),
                CheinCopy(zh: "8–12 人", en: "8–12 people"),
                CheinCopy(zh: "¥39 含胶卷", en: "¥39, film included")
            ],
            steps: [
                CheinCopy(zh: "四行仓库集合，领一卷胶片", en: "Meet at Sihang Warehouse and pick up a roll of film"),
                CheinCopy(zh: "沿河四个机位，每站拍 6 张", en: "Four spots along the creek, 6 shots each"),
                CheinCopy(zh: "在合作咖啡店冲扫", en: "Develop and scan at a partner café"),
                CheinCopy(zh: "帖文里发作品，评出本周封面", en: "Post your work — we pick this week's cover")
            ]
        )
    ]

    /// Live data (L08ClubAdminData): plans come from ClubAIDesignFlow instead of the two samples.
    private let live: L08AIPlanLive?
    @State private var livePlans: [L08OpPlan]?
    @State private var liveFailure: CheinCopy?

    init(state: String, live: L08AIPlanLive? = nil) {
        self.state = state
        self.live = live
        _phase = State(initialValue: live == nil ? state : "normal")
        // Live: the idea field starts empty (the sample idea is prototype copy, not the owner's).
        _idea = State(initialValue: live == nil ? ClubAIPlanPage.sampleIdea : "")
        _count = State(initialValue: live == nil ? "15" : "")
    }

    private var shownPlans: [L08OpPlan] { livePlans ?? (live == nil ? plans : []) }

    private var ideaReady: Bool { !idea.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        VStack(spacing: 0) {
            Group {
                switch phase {
                case "generating":
                    generating
                        .transition(.opacity)
                case "error":
                    ScrollView {
                        L08OpStateBox(
                            symbol: "exclamationmark.triangle",
                            title: CheinCopy(zh: "策划没有完成", en: "Planning didn't finish"),
                            detail: liveFailure ?? CheinCopy(zh: "想法已保留", en: "Your idea is saved"),
                            primary: L08Strings.retry
                        ) { startGenerating() }
                    }
                    .transition(.opacity)
                case "result":
                    result
                        .transition(.opacity)
                default:
                    form
                        .transition(.opacity)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinPaper.ground)
        .l08FormChrome(CheinCopy(zh: "AI 策划", en: "AI planned"), guarded: false) { session.back(fromForm: true) }
        .onAppear(perform: localize)
        .onDisappear { token = UUID() }
        .l08EdgeBack()
        .animation(CheinMotion.push, value: phase)
        .animation(CheinMotion.glass, value: sheet == .theme)
        .cheinHaptic(.success, trigger: successes)
        .cheinHaptic(.selection, trigger: picks)
        .overlay {
            L08DragSheet(presented: sheet == .publish || sheet == .theme, onDismiss: { sheet = nil }) {
                sheetBody(.publish)
                    .overlay {
                        L08DragSheet(presented: sheet == .theme, full: true, cover: true, onDismiss: { sheet = .publish }) {
                            sheetBody(.theme)
                        }
                    }
            }
        }
    }

    private var generating: some View {
        VStack(spacing: CheinRadius.s + 2) {
            L08OpSpinner()
            L08Text(copy: CheinCopy(zh: "正在策划…", en: "Planning…"), style: .body, weight: .bold)
        }
        .padding(.horizontal, CheinSpace.titleToContent)
        .padding(.vertical, CheinSpace.rowHeight - 2)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .l08OpRise()
    }

    /// `.cz-ai` form: two filled fields with the label inside (活动想法 / 预计人数), then 生成方案 right under them.
    private var form: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side + 4) {
                VStack(alignment: .leading, spacing: 0) {
                    fieldLabel(CheinCopy(zh: "活动想法", en: "Event idea"))
                    L08Area(title: CheinCopy(zh: "例如：周五晚上带新人走一次外滩，轻松一点，结束能拍合照", en: "e.g. A relaxed Friday night walk on the Bund for newcomers, with a group photo at the end").text(lang), text: $idea, limit: 400, embedded: true)
                }
                .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.card))
                .l08OpRise(0)
                VStack(alignment: .leading, spacing: 0) {
                    fieldLabel(CheinCopy(zh: "预计人数", en: "Expected people"))
                    countField
                }
                .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.card))
                .l08OpRise(1)
                // `.cta`: 生成方案 (data-busy → state result).
                L08OpPill(title: CheinCopy(zh: "生成方案", en: "Generate plans"), symbol: "sparkles", kind: .primary, ready: ideaReady, busy: busy) { generate() }
                    .padding(.top, CheinRadius.xs + 2)
                    .l08OpRise(2)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.xs / 2)
            .padding(.bottom, CheinSpace.sectionTop)
        }
    }

    private func fieldLabel(_ copy: CheinCopy) -> some View {
        L08Text(copy: copy, style: .footnote, weight: .medium, color: CheinPaper.ink2)
            .padding(.horizontal, 18)
            .padding(.top, CheinRadius.s - 2)
    }

    @ViewBuilder private var countField: some View {
        #if os(iOS)
        TextField("15", text: $count)
            .keyboardType(.numberPad)
            .font(.chein(.body))
            .foregroundStyle(CheinPaper.ink)
            .frame(minHeight: CheinHit.minimum, alignment: .leading)
            .padding(.horizontal, 18)
            .padding(.bottom, CheinRadius.xs / 2)
            .accessibilityLabel(Text(CheinCopy(zh: "预计人数", en: "Expected people").text(lang)))
            .onChange(of: count) { _, next in
                let digits = String(next.filter(\.isNumber).prefix(4))
                if digits != next { count = digits }
            }
        #else
        L08Field(title: "15", text: $count, limit: 4, embedded: true)
        #endif
    }

    /// 两份方案 first, one grey line that says they are AI-made, the plans, then 换个想法 at the end (approved HTML).
    private var result: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                L08OpGroupTitle(copy: shownPlans.count == 2 ? CheinCopy(zh: "两份方案", en: "Two plans") : CheinCopy(zh: "策划方案", en: "Plan"), top: CheinSpace.side)
                L08Foot(copy: Self.aiNote)
                ForEach(Array(shownPlans.enumerated()), id: \.offset) { index, item in
                    planCard(item)
                        .l08OpRise(index)
                }
                L08OpPill(title: CheinCopy(zh: "换个想法", en: "Try another idea"), haptic: .light, outlined: true) {
                    withAnimation(CheinMotion.push) { phase = "normal" }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinRadius.xs)
                .l08OpRise(shownPlans.count)
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
    }

    static let aiNote = CheinCopy(zh: "AI 生成，请核对", en: "AI-generated. Please check.")

    /// 存草稿 only without live data (no plan-draft store exists); 用这份发布 opens the real publish flow everywhere.
    static func offersDraft(live: Bool) -> Bool { !live }

    private func planCard(_ item: L08OpPlan) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            L08Text(copy: item.title, style: .body, weight: .bold)
            L08WrapLayout(spacing: CheinRadius.xs) {
                ForEach(item.meta, id: \.zh) { meta in
                    L08Text(copy: meta, style: .footnote, color: CheinPaper.ink2)
                        .padding(.trailing, CheinRadius.xs - 2)
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                ForEach(Array(item.steps.enumerated()), id: \.offset) { index, step in
                    HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs) {
                        Text("\(index + 1).")
                            .font(.chein(.footnote).monospacedDigit())
                            .foregroundStyle(CheinPaper.ink2)
                        L08Text(copy: step, style: .footnote, color: CheinPaper.ink2)
                    }
                }
            }
            HStack(spacing: CheinRadius.xs) {
                // Live: there is no plan-draft store, so 存草稿 is not offered (it would claim a save).
                if Self.offersDraft(live: live != nil) {
                    L08OpPill(title: CheinCopy(zh: "存草稿", en: "Save draft"), compact: true, haptic: .light, outlined: true) {
                        session.say(CheinCopy(zh: "已存为草稿", en: "Saved as draft"))
                    }
                }
                L08OpPill(title: CheinCopy(zh: "用这份发布", en: "Publish this one"), kind: .primary, compact: true) {
                    sheet = .publish
                }
                Spacer(minLength: 0)
            }
            .padding(.top, CheinRadius.xs)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
    }

    @ViewBuilder private func sheetBody(_ item: L08AISheet) -> some View {
        switch item {
        case .publish:
            ScrollView {
                VStack(alignment: .leading, spacing: CheinRadius.s) {
                    L08Text(copy: CheinCopy(zh: "发布模板", en: "Publish"), style: .title3, weight: .bold)
                    publishOption(
                        symbol: "flag",
                        title: CheinCopy(zh: "发布主题", en: "Publish theme"),
                        detail: CheinCopy(zh: "用模板组织一条城市路线", en: "Organize a city route with a template")
                    ) { sheet = .theme }
                    publishOption(
                        symbol: "sparkles",
                        title: CheinCopy(zh: "发布玩法模板", en: "Publish game"),
                        detail: CheinCopy(zh: "设计谜题、任务和奖励", en: "Design puzzles, tasks, and rewards")
                    ) {
                        sheet = nil
                        session.open(CheinLink.to("publish-template"))
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinSpace.side)
            }
        case .theme:
            themeSheet
        }
    }

    private func publishOption(symbol: String, title: CheinCopy, detail: CheinCopy, action: @escaping () -> Void) -> some View {
        Button {
            picks += 1
            action()
        } label: {
            HStack(spacing: CheinRadius.s) {
                Image(systemName: symbol)
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
                VStack(alignment: .leading, spacing: 0) {
                    L08Text(copy: title, style: .body, weight: .semibold)
                    L08Text(copy: detail, style: .footnote, color: CheinPaper.ink2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, CheinRadius.s)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
            .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.m))
            .contentShape(Rectangle())
        }
        .buttonStyle(L08PressStyle())
    }

    private var themeReady: Bool { !themeName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    private var themeDesign: Font.Design {
        switch font {
        case 1: return .serif
        case 2: return .rounded
        case 3: return .monospaced
        default: return .default
        }
    }

    private var themeSheet: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                HStack {
                    CheinGlassClose { sheet = .publish }
                    Spacer(minLength: CheinSpace.side)
                    L08OpPill(title: CheinCopy(zh: "创建", en: "Create"), kind: .primary, compact: true, ready: themeReady) { createTheme() }
                }
                L08Text(copy: CheinCopy(zh: "新建主题", en: "New theme"), style: .footnote, color: CheinPaper.ink2)
                    .frame(maxWidth: .infinity)
                TextField(CheinCopy(zh: "主题名称", en: "Theme name").text(lang), text: $themeName, axis: .vertical)
                    .lineLimit(1...2)
                    .font(font == 4 ? .chein(.title3, weight: .semibold) : .chein(.title2, weight: .semibold))
                    .fontDesign(themeDesign)
                    .foregroundStyle(CheinPaper.ink)
                    .multilineTextAlignment(.center)
                    .frame(minHeight: CheinSpace.fieldHeight)
                    .accessibilityLabel(Text(CheinCopy(zh: "主题名称", en: "Theme name").text(lang)))
                    .onChange(of: themeName) { _, newValue in
                        if newValue.count > 16 { themeName = String(newValue.prefix(16)) }
                    }
                L08WrapLayout(spacing: CheinRadius.xs) {
                    ForEach(Array(fonts.enumerated()), id: \.offset) { index, item in
                        CheinChip(item.text(lang), isOn: font == index) {
                            picks += 1
                            withAnimation(CheinMotion.glass) { font = index }
                        }
                    }
                }
                L08WrapLayout(spacing: CheinRadius.xs) {
                    ForEach(Array(swatches.enumerated()), id: \.offset) { index, swatch in
                        Button {
                            picks += 1
                            withAnimation(CheinMotion.glass) { color = index }
                        } label: {
                            Circle()
                                .fill(swatch)
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                .overlay(Circle().strokeBorder(color == index ? CheinPaper.primary : Color.clear, lineWidth: 2))
                                .scaleEffect(color == index ? 1.08 : 1)
                        }
                        .buttonStyle(L08OpPressStyle())
                        .accessibilityLabel(Text(CheinCopy(zh: "颜色 \(index + 1)", en: "Color \(index + 1)").text(lang)))
                        .accessibilityAddTraits(color == index ? .isSelected : [])
                    }
                }
            }
            .padding(CheinSpace.side)
        }
        .background {
            ZStack {
                swatches[color]
                CheinPaper.ground.opacity(0.85)
            }
            .animation(CheinMotion.glass, value: color)
        }
    }

    private func localize() {
        guard lang == .en, !localized else { return }
        localized = true
        if idea == ClubAIPlanPage.sampleIdea {
            idea = "A relaxed Friday night walk on the Bund for newcomers, with a group photo at the end"
        }
    }

    /// 生成方案 (`data-busy`): the button spins 900 ms, then the two plans come in with a success tap.
    private func generate() {
        guard !busy else { return }
        guard ideaReady else {
            session.say(CheinCopy(zh: "先说说想办什么样的活动", en: "Describe the event you want first"))
            return
        }
        busy = true
        let ticket = token
        if live != nil {
            Task { @MainActor in
                await liveGenerate(ticket: ticket)
                busy = false
            }
            return
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(900))
            guard ticket == token else { return }
            busy = false
            successes += 1
            withAnimation(CheinMotion.push) { phase = "result" }
        }
    }

    /// One ClubAIDesignFlow generation; the result card or the error state (idea kept).
    private func liveGenerate(ticket: UUID) async {
        guard let live else { return }
        let people: Int? = Int(count.trimmingCharacters(in: .whitespacesAndNewlines))
        let result: L08AIPlanResult = await live.data.aiPlan(clubID: live.clubID, idea: idea, people: people)
        guard ticket == token else { return }
        switch result {
        case .plans(let cards):
            livePlans = cards.map { (card: L08AIPlanCard) -> L08OpPlan in
                L08OpPlan(
                    title: CheinCopy(zh: card.title, en: card.title),
                    meta: card.meta.map { (text: String) -> CheinCopy in CheinCopy(zh: text, en: text) },
                    steps: card.steps.map { (text: String) -> CheinCopy in CheinCopy(zh: text, en: text) }
                )
            }
            liveFailure = nil
            successes += 1
            withAnimation(CheinMotion.push) { phase = "result" }
        case .quota:
            liveFailure = CheinCopy(zh: "今天的 AI 策划次数已用完，明天再来", en: "Today's AI planning quota is used up. Try again tomorrow.")
            withAnimation(CheinMotion.push) { phase = "error" }
        case .signedOut:
            liveFailure = CheinCopy(zh: "登录状态已变化，请重新登录后再试", en: "Your sign-in changed. Sign in again and retry.")
            withAnimation(CheinMotion.push) { phase = "error" }
        case .unavailable:
            liveFailure = CheinCopy(zh: "AI 策划暂不可用，你的想法已保留", en: "AI planning isn't available right now — your idea is saved.")
            withAnimation(CheinMotion.push) { phase = "error" }
        case .failed:
            liveFailure = nil
            withAnimation(CheinMotion.push) { phase = "error" }
        }
    }

    /// 重试 from the error state shows 正在策划… and then lands on the plans.
    private func startGenerating() {
        withAnimation(CheinMotion.push) { phase = "generating" }
        let ticket = token
        if live != nil {
            Task { @MainActor in await liveGenerate(ticket: ticket) }
            return
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(1600))
            guard ticket == token, phase == "generating" else { return }
            successes += 1
            withAnimation(CheinMotion.push) { phase = "result" }
        }
    }

    private func createTheme() {
        let trimmed = themeName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            session.say(CheinCopy(zh: "先给主题起个名字", en: "Name your theme first"))
            return
        }
        sheet = nil
        let ticket = token
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(250))
            guard ticket == token else { return }
            session.open(CheinLink.to("publish-topic"), params: seedParams(name: trimmed))
            session.say(CheinCopy(zh: "已创建「\(trimmed)」", en: "Created “\(trimmed)”"))
        }
    }
}

extension ClubAIPlanPage {
    /// publish-topic seed: the theme name, and in live mode the generated plan as the theme description
    /// (title, meta and route stops) so the editor does not start blank. Previews keep the name only.
    fileprivate func seedParams(name: String) -> [String: String] {
        var params: [String: String] = ["name": name]
        guard let plan: L08OpPlan = livePlans?.first else { return params }
        var lines: [String] = [plan.title.zh]
        let meta: [String] = plan.meta.map { (copy: CheinCopy) -> String in copy.zh }
        if !meta.isEmpty { lines.append(meta.joined(separator: " · ")) }
        let steps: [String] = plan.steps.map { (copy: CheinCopy) -> String in copy.zh }
        if !steps.isEmpty { lines.append(steps.joined(separator: " → ")) }
        params["desc"] = lines.joined(separator: "\n")
        return params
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

/// `.cz-ai .think i`: a 44 pt ring (3 pt, white 15 %) whose top quarter is accent blue, one turn a second.
/// Driven by the frame clock; it holds still under Reduce Motion.
struct L08OpSpinner: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cheinLang) private var lang

    var body: some View {
        TimelineView(.animation(minimumInterval: nil, paused: reduceMotion)) { context in
            let turn: Double = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1)
            ZStack {
                Circle()
                    .stroke(CheinPaper.ink.opacity(0.15), lineWidth: 3)
                Circle()
                    .trim(from: 0, to: 0.25)
                    .stroke(CheinColor.accent, style: StrokeStyle(lineWidth: 3, lineCap: .butt))
                    .rotationEffect(.degrees(turn * 360 - 135))
            }
            .padding(1.5)
            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
        }
        .accessibilityLabel(Text(CheinCopy(zh: "正在策划", en: "Planning").text(lang)))
    }
}

/// 选择场次 / 选择主题 rows: 17 pt semibold ink title, trailing chevron, 62 pt rows (the reference list).
private struct L08OpPickRow: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: CheinRadius.s) {
                Text(title)
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink3)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 18)
            .frame(minHeight: CheinSpace.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(L08PressStyle())
    }
}
