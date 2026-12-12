import SwiftUI
import CheinDesign

fileprivate func channelPerson(_ id: String) -> CheinCopy {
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

fileprivate func channelLevel(_ id: String) -> CheinCopy {
    switch id {
    case "you": CheinCopy(zh: "Lv.4 城市摄影师", en: "Lv.4 City Photographer")
    case "lin": CheinCopy(zh: "Lv.3 城市漫游者", en: "Lv.3 City Roamer")
    case "bei": CheinCopy(zh: "Lv.2 城市探索者", en: "Lv.2 City Explorer")
    case "host": CheinCopy(zh: "Lv.6 俱乐部主理人", en: "Lv.6 Club Host")
    case "hub": CheinCopy(zh: "官方账号", en: "Official account")
    default: CheinCopy(zh: "Lv.1 城市探索者", en: "Lv.1 City Explorer")
    }
}

@MainActor
struct ChannelCreateView: View {
    @EnvironmentObject private var session: L06Session
    @Environment(\.cheinLang) private var lang
    let state: String
    @State private var phase: String
    @State private var name = ""
    @State private var colorIndex = 0
    @State private var picks: [String] = []
    @State private var clubID = ""
    @State private var review = false
    @State private var linkJoin = true
    @State private var query = ""
    @State private var showClubs = false
    @State private var nameIssue: NameIssue = .none
    @State private var createdName = CheinCopy(zh: "周末城市漫游小队", en: "Weekend City Roam Squad")
    @State private var createdCount = 2
    @State private var finishing = false

    init(state: String) {
        self.state = state
        _phase = State(initialValue: state)
        if state == "failed" {
            _name = State(initialValue: "免费送票群")
            _nameIssue = State(initialValue: .sensitive)
        }
    }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var nameOK: Bool { trimmedName.count >= 2 && trimmedName.count <= 20 }

    var body: some View {
        L06Page(title: CheinCopy(zh: "新建群聊", en: "New group chat"), large: false, trailing: {
            if phase == "signed-out" || phase == "success" {
                Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
            } else {
                Button(action: create) {
                    L06Label(
                        CheinCopy(zh: "创建", en: "Create"),
                        weight: .semibold,
                        color: nameOK && phase != "submitting" ? CheinColor.textPrimary : CheinColor.textTertiary
                    )
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                }
                .buttonStyle(.plain)
                .disabled(phase == "submitting")
                .accessibilityLabel(Text(CheinCopy(zh: "创建", en: "Create").text(lang)))
            }
        }) {
            if phase == "signed-out" {
                L06Status(title: CheinCopy(zh: "登录后查看", en: "Log in to view"), detail: CheinCopy(zh: "登录后创建群聊", en: "Log in to create a group chat"), actionTitle: CheinCopy(zh: "登录", en: "Log in")) {
                    open("login")
                }
            } else if phase == "success" {
                success
            } else {
                form
            }
        }
        .onAppear {
            if phase == "submitting" { scheduleFinish() }
        }
        .sheet(isPresented: $showClubs) { clubSheet }
    }

    private var success: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            Image(systemName: "checkmark")
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinColor.success)
                .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                .background(CheinColor.secondaryFill, in: Circle())
            L06Label(CheinCopy(zh: "群聊已创建", en: "Group chat created"), style: .title2, weight: .bold)
            L06Label(CheinCopy(
                zh: "「\(createdName.zh)」· \(createdCount) 位成员",
                en: "“\(createdName.en)” · \(createdCount) \(createdCount == 1 ? "member" : "members")"
            ), color: CheinColor.textSecondary)
            CheinButton(CheinCopy(zh: "进入群聊", en: "Join group chat").text(lang)) {
                open("channel-chat", context: ["channel": "c2"])
            }
            CheinButton(CheinCopy(zh: "邀请更多人", en: "Invite more people").text(lang), kind: .secondary) { session.openShare() }
            CheinButton(CheinCopy(zh: "回到频道", en: "Back to channel").text(lang), kind: .secondary) { open("channel") }
        }
        .padding(CheinSpace.side)
    }

    private var form: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                if phase == "failed" {
                    warnBanner(CheinCopy(zh: "创建失败：群名称包含敏感词，请修改后重试", en: "Couldn't create: the group name contains a sensitive word. Edit it and try again."))
                }
                Button {
                    colorIndex = (colorIndex + 1) % L06Lists.groupColors.count
                    session.bump(.selection)
                } label: {
                    Text(String(trimmedName.isEmpty ? "群" : trimmedName.prefix(1)))
                        .font(.chein(.largeTitle, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                        .background(L06Lists.groupColors[colorIndex], in: Circle())
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(CheinCopy(zh: "更换群头像颜色", en: "Change group avatar color").text(lang)))
                HStack(spacing: CheinRadius.s) {
                    ForEach(Array(L06Lists.groupColors.enumerated()), id: \.offset) { index, color in
                        Button {
                            colorIndex = index
                            session.bump(.selection)
                        } label: {
                            ZStack {
                                if colorIndex == index { Circle().fill(CheinColor.primaryFill) }
                                Circle().fill(color).padding(colorIndex == index ? CheinRadius.xs : 0)
                            }
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text(CheinCopy(zh: "颜色 \(index + 1)", en: "Color \(index + 1)").text(lang)))
                    }
                }
                .frame(maxWidth: .infinity)
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    L06Label(CheinCopy(zh: "群名称", en: "Group name"), style: .footnote, color: CheinColor.textSecondary)
                        .padding(.horizontal, CheinSpace.side)
                    L06Editor(prompt: CheinCopy(zh: "例如：周末城市漫游小队", en: "e.g. Weekend city roam squad"), text: $name)
                        .onChange(of: name) { _, value in
                            if value.count > 20 { name = String(value.prefix(20)) }
                            if phase == "failed" { phase = "normal" }
                            nameIssue = .none
                        }
                    HStack {
                        L06Label(hintCopy, style: .footnote, color: nameIssue == .none ? CheinColor.textSecondary : CheinColor.destructive)
                        Spacer(minLength: CheinRadius.xs)
                        L06Label(CheinCopy(zh: "\(name.count)/20", en: "\(name.count)/20"), style: .footnote, color: CheinColor.textTertiary)
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
                L06Group {
                    L06Line(title: CheinCopy(zh: "关联俱乐部", en: "Linked club"), value: clubTitle, chevron: true) { showClubs = true }
                    L06ToggleRow(title: CheinCopy(zh: "入群需要审核", en: "Joining the group requires approval"), isOn: $review) { _ in
                        session.bump(.selection)
                    }
                    L06ToggleRow(title: CheinCopy(zh: "允许通过链接加入", en: "Allow joining by link"), isOn: $linkJoin) { _ in
                        session.bump(.selection)
                    }
                }
                L06Foot(copy: CheinCopy(zh: "关联俱乐部后，俱乐部成员可以在「频道」里直接找到这个群聊。", en: "Once linked to a club, club members can find this group chat directly in Channels."))
                L06SectionTitle(copy: CheinCopy(zh: "邀请成员 · 已选 \(picks.count)", en: "Invite members · \(picks.count) selected"))
                if phase == "empty" {
                    L06Status(title: CheinCopy(zh: "还没有可以邀请的好友", en: "No friends to invite yet"), detail: CheinCopy(zh: "先去关注一些玩家，或创建后分享邀请链接", en: "Follow some players first, or create one and share the invite link"), actionTitle: CheinCopy(zh: "去发现找人", en: "Find people in Discover")) { open("clubs") }
                } else {
                    friendPicker
                }
                CheinButton(
                    CheinCopy(zh: "创建", en: "Create").text(lang),
                    enabled: phase != "submitting"
                ) { create() }
                .padding(.horizontal, CheinSpace.side)
                .opacity(phase == "submitting" ? 0.35 : 1)
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
    }

    private var friendPicker: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L06Search(prompt: CheinCopy(zh: "搜索好友", en: "Search friends"), text: $query)
            if !picks.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: CheinRadius.s) {
                        ForEach(picks, id: \.self) { id in
                            Button { toggle(id) } label: { L06Avatar(id: id) }
                                .buttonStyle(.plain)
                                .accessibilityLabel(Text(CheinCopy(zh: "移除\(channelPerson(id).zh)", en: "Remove \(channelPerson(id).en)").text(lang)))
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
            }
            if shownFriends.isEmpty {
                L06Status(title: CheinCopy(zh: "没有找到这位好友", en: "Couldn't find this friend"))
            } else {
                L06Group {
                    ForEach(shownFriends, id: \.self) { id in
                        Button { toggle(id) } label: {
                            HStack(spacing: CheinRadius.s) {
                                Image(systemName: picks.contains(id) ? "checkmark.circle.fill" : "circle")
                                    .font(.chein(.title3))
                                    .foregroundStyle(CheinColor.textPrimary)
                                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                L06Avatar(id: id)
                                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                                    L06Label(channelPerson(id))
                                    L06Label(channelLevel(id), style: .footnote, color: CheinColor.textSecondary)
                                }
                                Spacer(minLength: CheinRadius.xs)
                            }
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minHeight: CheinSpace.rowHeight)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(picks.contains(id) ? .isSelected : [])
                    }
                }
            }
        }
    }

    private var shownFriends: [String] {
        L06People.friends.filter { id in
            query.isEmpty || channelPerson(id).text(lang).localizedCaseInsensitiveContains(query)
        }
    }

    private var clubTitle: CheinCopy {
        guard !clubID.isEmpty, let club = L06Lists.club(clubID) else {
            return CheinCopy(zh: "不关联", en: "Not linked")
        }
        return club.title
    }

    private var hintCopy: CheinCopy {
        switch nameIssue {
        case .sensitive: CheinCopy(zh: "请换一个群名称", en: "Choose a different group name")
        case .short: CheinCopy(zh: "请填写 2–20 个字的群名称", en: "Enter a group name of 2–20 characters")
        case .none: CheinCopy(zh: "2–20 个字", en: "2–20 characters")
        }
    }

    private var clubSheet: some View {
        let choices = [
            L06Named(id: "", title: CheinCopy(zh: "不关联", en: "Not linked"), detail: CheinCopy(zh: "只作为普通群聊", en: "Regular group chat only")),
            L06Named(id: "c1", title: CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club"), detail: CheinCopy(zh: "上海 · 26 位成员", en: "Shanghai · 26 members")),
            L06Named(id: "c2", title: CheinCopy(zh: "苏州河摄影社", en: "Suzhou Creek Photo Club"), detail: CheinCopy(zh: "上海 · 58 位成员", en: "Shanghai · 58 members")),
            L06Named(id: "c3", title: CheinCopy(zh: "寻味城市小队", en: "Taste the City squad"), detail: CheinCopy(zh: "上海 · 12 位成员", en: "Shanghai · 12 members"))
        ]
        return VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            sheetHead(CheinCopy(zh: "关联俱乐部", en: "Linked club")) { showClubs = false }
            ForEach(choices) { club in
                Button {
                    clubID = club.id
                    showClubs = false
                    session.bump(.selection)
                } label: {
                    HStack(spacing: CheinRadius.s) {
                        Image(systemName: clubID == club.id ? "checkmark.circle.fill" : "circle")
                            .font(.chein(.title3))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        VStack(alignment: .leading, spacing: CheinRadius.xs) {
                            L06Label(club.title, weight: .semibold)
                            L06Label(club.detail, style: .footnote, color: CheinColor.textSecondary)
                        }
                        Spacer(minLength: CheinRadius.xs)
                    }
                    .frame(minHeight: CheinSpace.rowHeight)
                }
                .buttonStyle(.plain)
            }
            Spacer(minLength: 0)
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinColor.ground)
        .presentationDetents([.large])
    }

    private func toggle(_ id: String) {
        if let index = picks.firstIndex(of: id) { picks.remove(at: index) } else { picks.append(id) }
        session.bump(.selection)
    }

    private func create() {
        guard phase != "submitting" else { return }
        guard trimmedName.count >= 2 else {
            nameIssue = .short
            session.toast("请先填写群名称", "Enter a group name first", haptic: .warning)
            return
        }
        if trimmedName.contains("免费") || trimmedName.contains("送票") || trimmedName.contains("代购") {
            nameIssue = .sensitive
            phase = "failed"
            session.toast("创建失败：群名称包含敏感词，请修改后重试", "Couldn't create: the group name contains a sensitive word. Edit it and try again.", haptic: .error)
            return
        }
        phase = "submitting"
        scheduleFinish()
    }

    private func scheduleFinish() {
        guard !finishing else { return }
        finishing = true
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.1))
            guard phase == "submitting" else { finishing = false; return }
            let title = trimmedName.isEmpty ? "周末城市漫游小队" : trimmedName
            createdName = CheinCopy(zh: title, en: title)
            createdCount = picks.isEmpty ? 2 : picks.count + 1
            phase = "success"
            finishing = false
            session.toast("群聊已创建", "Group chat created")
        }
    }

    private func open(_ id: String, state: String = "normal", context: [String: String]? = nil) {
        session.go(CheinLink.to(id), state: state, context: context)
    }

    private func warnBanner(_ copy: CheinCopy) -> some View {
        HStack(alignment: .top, spacing: CheinRadius.s) {
            Image(systemName: "exclamationmark.triangle")
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.destructive)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
            L06Label(copy, style: .footnote, color: CheinColor.textSecondary)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
    }
}

private enum NameIssue { case none, short, sensitive }

@MainActor
struct ChannelInfoView: View {
    @EnvironmentObject private var session: L06Session
    @Environment(\.cheinLang) private var lang
    let state: String
    @State private var phase = "normal"
    @State private var roomID = "c1"
    @State private var members: [String] = []
    @State private var displayName = CheinCopy(zh: "", en: "")
    @State private var muted = false
    @State private var pinned = false
    @State private var showNames = true
    @State private var review = false
    @State private var ownersOnly = false
    @State private var nickname = ""
    @State private var notice = ""
    @State private var rename = ""
    @State private var sheet: InfoSheet?
    @State private var historyFilter = 0
    @State private var historyQuery = ""
    @State private var memberQuery = ""

    private var owner: Bool { phase == "owner" || roomID == "c2" }
    private var hasClub: Bool { roomID == "c1" || roomID == "c2" }
    private var clubName: CheinCopy { L06Lists.club(roomID)?.title ?? displayName }

    var body: some View {
        L06Page(title: CheinCopy(zh: "频道信息", en: "Channel info"), settings: true) {
            bodyContent
        }
        .onAppear(perform: load)
        .sheet(item: $sheet) { sheetBody($0) }
    }

    @ViewBuilder
    private var bodyContent: some View {
        if phase == "loading" {
            L06Skeleton(rows: 4)
        } else if phase == "error" {
            L06Status(title: CheinCopy(zh: "频道信息加载失败", en: "Couldn't load channel info"), detail: CheinCopy(zh: "网络开小差了，请稍后重试", en: "Connection hiccup. Please try again."), actionTitle: CheinCopy(zh: "重试", en: "Retry")) { retry() }
        } else if phase == "no-permission" {
            L06Status(title: CheinCopy(zh: "你已不在这个频道", en: "You're no longer in this channel"), detail: CheinCopy(zh: "被移出或频道已解散", en: "Removed, or the channel was dissolved"), actionTitle: CheinCopy(zh: "返回", en: "Back")) { session.back() }
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    header
                    quickRow
                    memberStrip
                    L06Group {
                        L06Line(title: CheinCopy(zh: "查看全部成员", en: "View all members"), value: CheinCopy(zh: "\(members.count) 人", en: "\(members.count)"), chevron: true) { sheet = .members }
                    }
                    channelGroup
                    L06SectionTitle(copy: CheinCopy(zh: "通知", en: "Notifications"))
                    L06Group {
                        L06ToggleRow(title: CheinCopy(zh: "消息免打扰", en: "Do not disturb"), subtitle: CheinCopy(zh: "开启后仍会收到 @我 和公告", en: "You'll still get @mentions and announcements"), isOn: $muted) { on in
                            session.toast(on ? "已开启免打扰" : "已关闭免打扰", on ? "Do Not Disturb on" : "Do Not Disturb turned off", haptic: .selection)
                        }
                        L06ToggleRow(title: CheinCopy(zh: "置顶频道", en: "Pinned channel"), isOn: $pinned) { on in
                            session.toast(on ? "已置顶" : "已关闭置顶", on ? "Pinned" : "Pin turned off", haptic: .selection)
                        }
                        L06ToggleRow(title: CheinCopy(zh: "显示成员昵称", en: "Show member nicknames"), isOn: $showNames) { on in
                            session.toast(on ? "已显示昵称" : "已关闭显示昵称", on ? "Nickname shown" : "Nicknames turned off", haptic: .selection)
                        }
                    }
                    if owner { manageGroup }
                    dangerGroup
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
        }
    }

    private var header: some View {
        VStack(spacing: CheinRadius.xs) {
            Button {
                if owner { sheet = .rename } else { session.bump(.selection) }
            } label: {
                Text(String(displayName.text(lang).prefix(1)))
                    .font(.chein(.largeTitle, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                    .background(L06People.color(roomID), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(displayName.text(lang)))
            L06Label(displayName, style: .title3, weight: .bold)
            L06Label(memberLine, style: .footnote, color: CheinColor.textSecondary)
        }
        .frame(maxWidth: .infinity)
    }

    private var memberLine: CheinCopy {
        let count = "\(members.count)"
        if hasClub {
            return CheinCopy(zh: "\(count) 位成员 · 俱乐部频道", en: "\(count) members · Club channel")
        }
        return CheinCopy(zh: "\(count) 位成员", en: "\(count) members")
    }

    private var quickRow: some View {
        HStack(spacing: CheinRadius.xs) {
            quick(CheinCopy(zh: "发消息", en: "Send message"), "bubble.left") { sendMessage() }
            quick(muted ? CheinCopy(zh: "已免打扰", en: "Muted") : CheinCopy(zh: "免打扰", en: "Do not disturb"), muted ? "bell.slash" : "bell") { toggleMute() }
            quick(CheinCopy(zh: "查找记录", en: "Find records"), "magnifyingglass") { sheet = .history }
            quick(CheinCopy(zh: "分享", en: "Share"), "square.and.arrow.up") { session.openShare() }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var memberStrip: some View {
        VStack(alignment: .leading, spacing: 0) {
            L06SectionTitle(copy: CheinCopy(zh: "成员", en: "Members"))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: CheinSpace.side) {
                    ForEach(Array(members.prefix(owner ? 8 : 9)), id: \.self) { id in
                        Button { memberTap(id) } label: {
                            VStack(spacing: CheinRadius.xs) {
                                ZStack(alignment: .topTrailing) {
                                    L06Avatar(id: id)
                                    if isOwner(id) {
                                        Text("主")
                                            .font(.chein(.caption, weight: .bold))
                                            .foregroundStyle(CheinColor.primaryText)
                                            .frame(width: CheinRadius.card, height: CheinRadius.card)
                                            .background(CheinColor.warning, in: Circle())
                                            .offset(x: CheinRadius.xs, y: -CheinRadius.xs)
                                    }
                                }
                                L06Label(id == "me" ? CheinCopy(zh: "我", en: "Me") : channelPerson(id), style: .caption, color: CheinColor.textSecondary)
                                    .multilineTextAlignment(.center)
                                    .frame(maxWidth: CheinSpace.rowHeight + CheinRadius.s)
                            }
                            .frame(minWidth: CheinHit.minimum)
                        }
                        .buttonStyle(.plain)
                    }
                    stripAction("plus", CheinCopy(zh: "邀请", en: "Invite")) { sheet = .invite }
                    if owner {
                        stripAction("minus", CheinCopy(zh: "移除", en: "Remove"), access: CheinCopy(zh: "移除成员", en: "Remove member")) { sheet = .members }
                    }
                }
                .padding(.horizontal, CheinSpace.side)
            }
        }
    }

    private var channelGroup: some View {
        VStack(alignment: .leading, spacing: 0) {
            L06SectionTitle(copy: CheinCopy(zh: "频道", en: "Channels"))
            L06Group {
                L06Line(title: CheinCopy(zh: "频道名称", en: "Channel name"), value: displayName, chevron: owner) {
                    if owner { sheet = .rename } else { session.toast("只有群主可以修改名称", "Only the group owner can change the name", haptic: .warning) }
                }
                L06Line(title: CheinCopy(zh: "置顶公告", en: "Pinned announcement"), subtitle: notice.isEmpty ? CheinCopy(zh: "暂无公告", en: "No announcements yet") : CheinCopy(zh: notice, en: notice), chevron: true) { sheet = .notice }
                L06Line(title: CheinCopy(zh: "我在本频道的昵称", en: "My nickname in this channel"), value: CheinCopy(zh: nickname, en: nickname), chevron: true) { sheet = .nick }
                if hasClub {
                    L06Line(title: CheinCopy(zh: "所属俱乐部", en: "Club"), value: clubName, chevron: true) { open("club-detail") }
                }
            }
        }
    }

    private var manageGroup: some View {
        VStack(alignment: .leading, spacing: 0) {
            L06SectionTitle(copy: CheinCopy(zh: "管理", en: "Manage"))
            L06Group {
                L06ToggleRow(title: CheinCopy(zh: "入群需要审核", en: "Joining the group requires approval"), isOn: $review) { _ in
                    session.bump(.selection)
                }
                L06ToggleRow(title: CheinCopy(zh: "仅群主和管理员可以发言", en: "Only the group owner and admins can speak"), isOn: $ownersOnly) { _ in
                    session.bump(.selection)
                }
                L06Line(title: CheinCopy(zh: "入群申请", en: "Group join request"), value: CheinCopy(zh: "2", en: "2"), chevron: true) { open("club-join-requests") }
                L06Line(title: CheinCopy(zh: "设置管理员", en: "Set admins"), chevron: true) { sheet = .members }
            }
        }
    }

    private var dangerGroup: some View {
        L06Group {
            L06Line(title: CheinCopy(zh: "清空聊天记录", en: "Clear chat history"), destructive: true) { clearHistory() }
            L06Line(title: CheinCopy(zh: "举报", en: "Report")) { report() }
            L06Line(title: owner ? CheinCopy(zh: "解散频道", en: "Disband channel") : CheinCopy(zh: "退出频道", en: "Leave channel"), destructive: true) { leave() }
        }
        .padding(.top, CheinSpace.sectionTop)
    }

    private func quick(_ title: CheinCopy, _ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: CheinRadius.xs) {
                Image(systemName: icon).font(.chein(.body)).foregroundStyle(CheinColor.textPrimary)
                L06Label(title, style: .caption)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
        }
        .buttonStyle(.plain)
    }

    private func stripAction(_ icon: String, _ title: CheinCopy, access: CheinCopy? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: CheinRadius.xs) {
                Image(systemName: icon)
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .background(CheinColor.secondaryFill, in: Circle())
                L06Label(title, style: .caption)
            }
            .frame(minWidth: CheinHit.minimum)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text((access ?? title).text(lang)))
    }

    private func retry() {
        phase = "normal"
        applyRoom()
        session.bump(.selection)
    }

    private func load() {
        phase = state
        applyRoom()
    }

    private func applyRoom() {
        roomID = state == "owner" ? "c2" : (session.context["channel"] ?? "c1")
        let current = L06ChatBox.room(roomID)
        members = current.members
        displayName = current.name
        notice = current.notice?.text(lang) ?? ""
        rename = current.name.text(lang)
        nickname = channelPerson("me").text(lang)
        ownersOnly = current.readonly
    }

    private func isOwner(_ id: String) -> Bool {
        (id == "host" && !owner) || (id == "me" && owner)
    }

    private func memberTap(_ id: String) {
        if id == "me" { open("me"); return }
        memberMenu(id)
    }

    private func sendMessage() {
        session.back()
    }

    private func toggleMute() {
        muted.toggle()
        session.toast(muted ? "已开启免打扰" : "已关闭免打扰", muted ? "Do Not Disturb on" : "Do Not Disturb turned off", haptic: .selection)
    }

    private func memberMenu(_ id: String) {
        var items = [
            L06MenuItem("查看主页", "View profile") { open("friend-profile", context: ["person": id]) },
            L06MenuItem("发私信", "Send direct message") { open("im-chat", context: ["peer": id]) },
            L06MenuItem("@ TA", "@ them") { open("channel-chat", context: ["channel": roomID, "draft": "@\(channelPerson(id).text(lang)) "]) }
        ]
        if owner {
            items += [
                L06MenuItem("设为管理员", "Set as admin") { session.toast("已设为管理员", "Set as admin") },
                L06MenuItem("禁言 1 小时", "Muted for 1 hour") { session.toast("已禁言 1 小时", "Muted for 1 hour") },
                L06MenuItem("移出频道", "Remove from channel", destructive: true) {
                    session.ask(CheinCopy(zh: "把 \(channelPerson(id).zh) 移出频道？", en: "Remove \(channelPerson(id).en) from the channel?"), confirm: CheinCopy(zh: "移出", en: "Remove")) {
                        members.removeAll { $0 == id }
                        session.toast("已移出", "Removed", haptic: .medium)
                    }
                }
            ]
        } else {
            items.append(L06MenuItem("举报", "Report") { report() })
        }
        session.showMenu(channelPerson(id), items: items)
    }

    private func clearHistory() {
        session.ask(CheinCopy(zh: "清空聊天记录？", en: "Clear chat history?"), message: CheinCopy(zh: "只会清空你设备上的记录。", en: "This only clears records on your device."), confirm: CheinCopy(zh: "清空", en: "Clear")) {
            session.clearedRooms.insert(roomID)
            session.toast("已清空聊天记录", "Chat history cleared", haptic: .medium)
        }
    }

    private func leave() {
        let title = owner
            ? CheinCopy(zh: "解散「\(displayName.zh)」？", en: "Disband “\(displayName.en)”?")
            : CheinCopy(zh: "退出「\(displayName.zh)」？", en: "Leave “\(displayName.en)”?")
        let message = owner
            ? CheinCopy(zh: "解散后所有成员都会被移出，聊天记录不可恢复。", en: "Everyone is removed and the history can't be restored.")
            : CheinCopy(zh: "退出后将不再接收这个频道的消息。", en: "You won't receive messages from this channel.")
        let confirm = owner ? CheinCopy(zh: "解散", en: "Disband") : CheinCopy(zh: "退出", en: "Leave")
        session.ask(title, message: message, confirm: confirm) {
            session.toast("已退出「\(displayName.zh)」", "Left “\(displayName.en)”", haptic: .warning)
            open("channel")
        }
    }

    private func report() {
        open("report")
    }

    private func open(_ id: String, state: String = "normal", context: [String: String]? = nil) {
        session.go(CheinLink.to(id), state: state, context: context)
    }

    @ViewBuilder
    private func sheetBody(_ item: InfoSheet) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            HStack {
                CheinGlassClose { sheet = nil }
                Spacer()
                L06Label(item == .members ? CheinCopy(zh: "全部成员 · \(members.count)", en: "All members · \(members.count)") : item.title, style: .title3, weight: .bold)
                    .multilineTextAlignment(.center)
                Spacer()
                sheetConfirm(item)
            }
            switch item {
            case .notice: noticeBody
            case .rename:
                L06Editor(prompt: CheinCopy(zh: "频道名称", en: "Channel name"), text: $rename)
            case .nick:
                L06Editor(prompt: CheinCopy(zh: "只在这个频道里显示", en: "Shown only in this channel"), text: $nickname)
                L06Label(CheinCopy(zh: "只在这个频道里显示", en: "Shown only in this channel"), style: .footnote, color: CheinColor.textSecondary)
            case .history: historyBody
            case .members: membersBody
            case .invite: inviteBody
            }
            Spacer(minLength: 0)
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinColor.ground)
        .presentationDetents([.large])
    }

    @ViewBuilder
    private func sheetConfirm(_ item: InfoSheet) -> some View {
        switch item {
        case .notice where owner:
            CheinFormConfirm(isComplete: !notice.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, missing: CheinCopy(zh: "写一条所有成员都会看到的公告", en: "Write an announcement every member will see").text(lang)) {
                publishNotice(clear: false)
            }
        case .rename:
            CheinFormConfirm(isComplete: rename.trimmingCharacters(in: .whitespacesAndNewlines).count >= 2, missing: CheinCopy(zh: "名称至少 2 个字", en: "Name must be at least 2 characters").text(lang)) {
                saveRename()
            }
        case .nick:
            CheinFormConfirm(isComplete: true, missing: "") { saveNick() }
        default:
            Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
        }
    }

    @ViewBuilder
    private var noticeBody: some View {
        if owner {
            L06Editor(prompt: CheinCopy(zh: "写一条所有成员都会看到的公告", en: "Write an announcement every member will see"), text: $notice, axis: .vertical)
            L06Label(CheinCopy(zh: "发布后会在频道顶部置顶", en: "Pinned at the top of the channel once posted"), style: .footnote, color: CheinColor.textSecondary)
            CheinButton(CheinCopy(zh: "发布", en: "Publish").text(lang), enabled: !notice.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, disabledReason: CheinCopy(zh: "写一条所有成员都会看到的公告", en: "Write an announcement every member will see").text(lang)) {
                publishNotice(clear: false)
            }
            CheinButton(CheinCopy(zh: "撤下公告", en: "Take down announcement").text(lang), kind: .secondary) {
                publishNotice(clear: true)
            }
        } else {
            L06Label(CheinCopy(zh: "群主·老陈 · 今天 17:40", en: "Group owner · Lao Chen · today 17:40"), style: .footnote, color: CheinColor.textTertiary)
            L06Label(notice.isEmpty ? CheinCopy(zh: "暂无公告", en: "No announcements yet") : CheinCopy(zh: notice, en: notice))
            CheinButton(CheinCopy(zh: "知道了", en: "Got it").text(lang), kind: .secondary) { sheet = nil }
        }
    }

    private var historyBody: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L06Search(prompt: CheinCopy(zh: "搜索", en: "Search"), text: $historyQuery)
                .accessibilityLabel(Text(CheinCopy(zh: "搜索聊天记录", en: "Search chat history").text(lang)))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: CheinRadius.xs) {
                    ForEach(Array(historyFilters.enumerated()), id: \.offset) { index, title in
                        CheinChip(title.text(lang), isOn: historyFilter == index) {
                            historyFilter = index
                            session.bump(.selection)
                        }
                    }
                }
            }
            if historyRows.isEmpty {
                L06Status(title: CheinCopy(zh: "没有相关记录", en: "No related records"))
            } else {
                ForEach(historyRows) { row in
                    Button {
                        sheet = nil
                        open("channel-chat", context: ["channel": roomID, "jump": row.id])
                    } label: {
                        HStack(spacing: CheinRadius.s) {
                            if row.image {
                                Image(systemName: "photo")
                                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
                            }
                            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                                L06Label(row.title, weight: .semibold)
                                L06Label(row.detail, style: .footnote, color: CheinColor.textSecondary)
                            }
                            Spacer(minLength: 0)
                        }
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var membersBody: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L06Search(prompt: CheinCopy(zh: "搜索成员", en: "Search members"), text: $memberQuery)
            ForEach(filteredMembers, id: \.self) { id in
                Button { memberTap(id) } label: {
                    HStack(spacing: CheinRadius.s) {
                        L06Avatar(id: id)
                        VStack(alignment: .leading, spacing: CheinRadius.xs) {
                            L06Label(memberTitle(id), weight: .semibold)
                            L06Label(isOwner(id) ? CheinCopy(zh: "群主", en: "Owner") : CheinCopy(zh: "成员", en: "Members"), style: .footnote, color: CheinColor.textSecondary)
                        }
                        Spacer(minLength: 0)
                    }
                    .frame(minHeight: CheinSpace.rowHeight)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var inviteBody: some View {
        let outside = L06People.friends.filter { !members.contains($0) }
        return VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            if outside.isEmpty {
                L06Status(title: CheinCopy(zh: "好友都已经在频道里了", en: "Your friends are already in the channel"))
            } else {
                ForEach(outside, id: \.self) { id in
                    HStack(spacing: CheinRadius.s) {
                        L06Avatar(id: id)
                        VStack(alignment: .leading, spacing: CheinRadius.xs) {
                            L06Label(channelPerson(id), weight: .semibold)
                            L06Label(channelLevel(id), style: .footnote, color: CheinColor.textSecondary)
                        }
                        Spacer(minLength: CheinRadius.xs)
                        Button {
                            if !members.contains(id) { members.append(id) }
                            session.toast("已邀请 \(channelPerson(id).zh)", "Invited \(channelPerson(id).en)")
                        } label: {
                            L06Label(CheinCopy(zh: "邀请", en: "Invite"), style: .footnote, weight: .semibold)
                                .padding(.horizontal, CheinSpace.side)
                                .frame(minHeight: CheinHit.minimum)
                                .background(CheinColor.secondaryFill, in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                    .frame(minHeight: CheinSpace.rowHeight)
                }
            }
            CheinButton(CheinCopy(zh: "分享邀请链接", en: "Share invite link").text(lang), kind: .secondary) { session.openShare() }
        }
    }

    private var filteredMembers: [String] {
        members.filter { memberQuery.isEmpty || channelPerson($0).text(lang).localizedCaseInsensitiveContains(memberQuery) || ($0 == "me" && (memberQuery == "我" || memberQuery.localizedCaseInsensitiveContains("me"))) }
    }

    private func memberTitle(_ id: String) -> CheinCopy {
        if id == "me" {
            return CheinCopy(zh: "\(channelPerson("me").zh)（我）", en: "\(channelPerson("me").en) (Me)")
        }
        return channelPerson(id)
    }

    private func publishNotice(clear: Bool) {
        if clear {
            notice = ""
            session.toast("公告已撤下", "Announcement taken down")
        } else {
            let text = notice.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else {
                session.toast("写一条所有成员都会看到的公告", "Write an announcement every member will see", haptic: .warning)
                return
            }
            notice = text
            session.toast("公告已发布，已通知全体成员", "Announcement posted; all members notified")
        }
        sheet = nil
    }

    private func saveRename() {
        let text = rename.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.count >= 2 else {
            session.toast("名称至少 2 个字", "Name must be at least 2 characters", haptic: .warning)
            return
        }
        displayName = CheinCopy(zh: text, en: text)
        session.toast("已修改频道名称", "Channel name changed")
        sheet = nil
    }

    private func saveNick() {
        if nickname.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            nickname = channelPerson("me").text(lang)
        }
        session.toast("已保存", "Saved")
        sheet = nil
    }

    private var historyFilters: [CheinCopy] {
        [
            CheinCopy(zh: "全部", en: "All"),
            CheinCopy(zh: "图片", en: "Image"),
            CheinCopy(zh: "位置", en: "Location"),
            CheinCopy(zh: "路线", en: "Route"),
            CheinCopy(zh: "语音", en: "Voice")
        ]
    }

    private var historyRows: [HistoryRow] {
        let allowed: [L06Bubble.Kind]
        switch historyFilter {
        case 1: allowed = [.image]
        case 2: allowed = [.location]
        case 3: allowed = [.route]
        case 4: allowed = [.voice]
        default: allowed = [.text, .image, .location, .route, .voice]
        }
        return L06ChatBox.roomMessages(roomID).filter { allowed.contains($0.kind) }.compactMap { bubble in
            let detail = preview(bubble)
            let title = bubble.author == "me" ? CheinCopy(zh: "我", en: "Me") : channelPerson(bubble.author)
            let blob = title.text(lang) + detail.text(lang)
            guard historyQuery.isEmpty || blob.localizedCaseInsensitiveContains(historyQuery) else { return nil }
            return HistoryRow(id: bubble.id, title: title, detail: detail, image: bubble.kind == .image)
        }
    }

    private func preview(_ bubble: L06Bubble) -> CheinCopy {
        switch bubble.kind {
        case .image: CheinCopy(zh: "[图片]", en: "[Image]")
        case .voice: CheinCopy(zh: "[语音]", en: "[Voice]")
        case .location: CheinCopy(zh: "[位置] \(bubble.text.zh)", en: "[Location] \(bubble.text.en)")
        case .route: CheinCopy(zh: "[路线] \(bubble.text.zh)", en: "[Route] \(bubble.text.en)")
        default: bubble.text
        }
    }
}

private struct HistoryRow: Identifiable {
    let id: String
    let title: CheinCopy
    let detail: CheinCopy
    let image: Bool
}

private enum InfoSheet: String, Identifiable {
    case notice, rename, nick, history, members, invite
    var id: String { rawValue }
    var title: CheinCopy {
        switch self {
        case .notice: CheinCopy(zh: "置顶公告", en: "Pinned announcement")
        case .rename: CheinCopy(zh: "修改频道名称", en: "Channel name")
        case .nick: CheinCopy(zh: "我在本频道的昵称", en: "My nickname in this channel")
        case .history: CheinCopy(zh: "查找聊天记录", en: "Search chat history")
        case .members: CheinCopy(zh: "全部成员", en: "All members")
        case .invite: CheinCopy(zh: "邀请成员", en: "Invite members")
        }
    }
}

@MainActor
private func sheetHead(_ title: CheinCopy, close: @escaping () -> Void) -> some View {
    HStack {
        CheinGlassClose(action: close)
        Spacer()
        L06Label(title, style: .title3, weight: .bold)
        Spacer()
        Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
    }
}
