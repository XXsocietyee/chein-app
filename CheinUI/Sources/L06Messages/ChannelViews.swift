import SwiftUI
import CheinDesign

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
    @State private var createdName = CheinCopy(zh: "周末城市漫游小队", en: "Weekend City Roam Squad")
    @State private var createdCount = 2

    init(state: String) {
        self.state = state
        _phase = State(initialValue: state)
        if state == "failed" { _name = State(initialValue: "免费送票群") }
    }

    private var nameOK: Bool {
        let count = name.trimmingCharacters(in: .whitespacesAndNewlines).count
        return count >= 2 && count <= 20
    }

    var body: some View {
        L06Page(title: CheinCopy(zh: "新建群聊", en: "New group chat"), large: false, trailing: {
            CheinFormConfirm(isComplete: nameOK && phase != "submitting", missing: CheinCopy(zh: "请先填写群名称", en: "Enter a group name first").text(lang)) {
                create()
            }
        }) {
            if phase == "signed-out" {
                L06Status(title: CheinCopy(zh: "登录后查看", en: "Log in to view"), detail: CheinCopy(zh: "登录后创建群聊", en: "Log in to create a group chat"), actionTitle: CheinCopy(zh: "登录", en: "Log in")) { session.go("login") }
            } else if phase == "success" {
                success
            } else {
                form
            }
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
            L06Label(CheinCopy(zh: "「\(createdName.zh)」· \(createdCount) 位成员", en: "“\(createdName.en)” · \(createdCount) members"), color: CheinColor.textSecondary)
            CheinButton(CheinCopy(zh: "进入群聊", en: "Join group chat").text(lang)) {
                session.go("channel-chat", context: ["channel": "c2"])
            }
            CheinButton(CheinCopy(zh: "邀请更多人", en: "Invite more people").text(lang), kind: .secondary) { session.openShare() }
            CheinButton(CheinCopy(zh: "回到频道", en: "Back to channel").text(lang), kind: .secondary) { session.go("channel") }
        }
        .padding(CheinSpace.side)
    }

    private var form: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                if phase == "failed" {
                    L06Banner(text: CheinCopy(zh: "创建失败：群名称包含敏感词，请修改后重试", en: "Couldn't create: the group name contains a sensitive word. Edit it and try again."))
                }
                if phase == "submitting" {
                    L06Banner(text: CheinCopy(zh: "正在创建", en: "Creating…"))
                }
                Text(String(name.prefix(1).isEmpty ? "群" : name.prefix(1)))
                    .font(.chein(.largeTitle, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                    .background(L06Lists.groupColors[colorIndex], in: Circle())
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel(Text(CheinCopy(zh: "更换群头像颜色", en: "Change group avatar color").text(lang)))
                    .onTapGesture { colorIndex = (colorIndex + 1) % L06Lists.groupColors.count; session.bump(.selection) }
                HStack(spacing: CheinRadius.s) {
                    ForEach(Array(L06Lists.groupColors.enumerated()), id: \.offset) { index, color in
                        Button {
                            colorIndex = index
                            session.bump(.selection)
                        } label: {
                            Circle().fill(color)
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                .overlay { if colorIndex == index { Circle().strokeBorder(CheinColor.primaryFill) } }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text(CheinCopy(zh: "群头像颜色", en: "Group color").text(lang)))
                    }
                }
                .frame(maxWidth: .infinity)
                L06Editor(prompt: CheinCopy(zh: "例如：周末城市漫游小队", en: "e.g. Weekend city roam squad"), text: $name)
                    .padding(.horizontal, CheinSpace.side)
                    .onChange(of: name) { _, value in
                        if value.count > 20 { name = String(value.prefix(20)) }
                        if phase == "failed" { phase = "normal" }
                    }
                HStack {
                    L06Label(phase == "failed" ? CheinCopy(zh: "请换一个群名称", en: "Choose a different group name") : CheinCopy(zh: "2–20 个字", en: "2–20 characters"), style: .footnote, color: phase == "failed" ? CheinColor.destructive : CheinColor.textSecondary)
                    Spacer()
                    L06Label(CheinCopy(zh: "\(name.count)/20", en: "\(name.count)/20"), style: .footnote, color: CheinColor.textTertiary)
                }
                .padding(.horizontal, CheinSpace.side)
                L06Group {
                    L06Line(title: CheinCopy(zh: "关联俱乐部", en: "Linked club"), value: clubID.isEmpty ? CheinCopy(zh: "不关联", en: "Not linked") : (L06Lists.club(clubID)?.title ?? CheinCopy(zh: "不关联", en: "Not linked")), chevron: true) { showClubs = true }
                    L06ToggleRow(title: CheinCopy(zh: "入群需要审核", en: "Joining the group requires approval"), isOn: $review) { _ in session.bump(.selection) }
                    L06ToggleRow(title: CheinCopy(zh: "允许通过链接加入", en: "Allow joining by link"), isOn: $linkJoin) { _ in session.bump(.selection) }
                }
                L06Foot(copy: CheinCopy(zh: "关联俱乐部后，俱乐部成员可以在「频道」里直接找到这个群聊。", en: "Once linked to a club, club members can find this group chat directly in Channels."))
                Group {
                L06SectionTitle(copy: CheinCopy(zh: "邀请成员 · 已选 \(picks.count)", en: "Invite members · \(picks.count) selected"))
                if phase == "empty" {
                    L06Status(title: CheinCopy(zh: "还没有可以邀请的好友", en: "No friends to invite yet"), detail: CheinCopy(zh: "先去关注一些玩家，或创建后分享邀请链接", en: "Follow some players first, or create one and share the invite link"), actionTitle: CheinCopy(zh: "去发现找人", en: "Find people in Discover")) { session.go("clubs") }
                } else {
                    L06Search(prompt: CheinCopy(zh: "搜索好友", en: "Search friends"), text: $query)
                    let shown = L06People.friends.filter { friend in
                        query.isEmpty || L06People.name(friend).text(lang).localizedCaseInsensitiveContains(query)
                    }
                    if shown.isEmpty {
                        L06Status(title: CheinCopy(zh: "没有找到这位好友", en: "Couldn't find this friend"))
                    } else {
                        L06Group {
                            ForEach(shown, id: \.self) { id in
                                Button { toggle(id) } label: {
                                    HStack(spacing: CheinRadius.s) {
                                        Image(systemName: picks.contains(id) ? "checkmark.circle.fill" : "circle")
                                            .font(.chein(.title3))
                                            .foregroundStyle(CheinColor.textPrimary)
                                        L06Avatar(id: id)
                                        VStack(alignment: .leading, spacing: CheinRadius.xs) {
                                            L06Label(L06People.name(id))
                                            L06Label(L06People.level(id), style: .footnote, color: CheinColor.textSecondary)
                                        }
                                        Spacer()
                                    }
                                    .padding(.horizontal, CheinSpace.side)
                                    .frame(minHeight: CheinSpace.rowHeight)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                CheinButton(phase == "submitting" ? CheinCopy(zh: "正在创建", en: "Creating…").text(lang) : CheinCopy(zh: "创建", en: "Create").text(lang), enabled: nameOK && phase != "submitting", disabledReason: nameOK ? nil : CheinCopy(zh: "请先填写群名称", en: "Enter a group name first").text(lang)) {
                    create()
                }
                .padding(.horizontal, CheinSpace.side)
                }
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
    }

    private var clubSheet: some View {
        let choices = [L06Named(id: "", title: CheinCopy(zh: "不关联", en: "Not linked"), detail: CheinCopy(zh: "只作为普通群聊", en: "Regular group chat only"))] + L06Lists.clubs
        return VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            HStack {
                CheinGlassClose { showClubs = false }
                Spacer()
                L06Label(CheinCopy(zh: "关联俱乐部", en: "Linked club"), style: .title3, weight: .bold)
                Spacer()
                Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
            ForEach(choices) { club in
                Button {
                    clubID = club.id
                    showClubs = false
                    session.bump(.selection)
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: CheinRadius.xs) {
                            L06Label(club.title, weight: .semibold)
                            L06Label(club.detail, style: .footnote, color: CheinColor.textSecondary)
                        }
                        Spacer()
                        if clubID == club.id { Image(systemName: "checkmark").foregroundStyle(CheinColor.textPrimary) }
                    }
                    .padding(.horizontal, CheinSpace.side)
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
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else {
            session.toast("请先填写群名称", "Enter a group name first", haptic: .warning)
            return
        }
        if trimmed.contains("免费") || trimmed.contains("送票") || trimmed.contains("代购") {
            phase = "failed"
            session.bump(.error)
            return
        }
        createdName = CheinCopy(zh: trimmed, en: trimmed)
        createdCount = max(2, picks.count + 1)
        phase = "success"
        session.toast("群聊已创建", "Group chat created")
    }
}

@MainActor
struct ChannelInfoView: View {
    @EnvironmentObject private var session: L06Session
    @Environment(\.cheinLang) private var lang
    let state: String
    @State private var phase = "normal"
    @State private var roomID = "c1"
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
    @State private var memberQuery = ""

    private var owner: Bool { phase == "owner" || roomID == "c2" }
    private var room: L06ChatBox.Room { L06ChatBox.room(owner && phase == "owner" ? "c2" : roomID) }

    var body: some View {
        L06Page(title: CheinCopy(zh: "频道信息", en: "Channel info"), settings: true) {
            bodyContent
        }
        .onAppear {
            phase = state
            roomID = state == "owner" ? "c2" : (session.context["channel"] ?? "c1")
            let current = L06ChatBox.room(state == "owner" ? "c2" : (session.context["channel"] ?? "c1"))
            notice = current.notice?.text(lang) ?? ""
            rename = current.name.text(lang)
            nickname = L06People.name("me").text(lang)
            ownersOnly = current.readonly
        }
        .sheet(item: $sheet) { sheetBody($0) }
    }

    @ViewBuilder
    private var bodyContent: some View {
        if phase == "loading" {
            L06Skeleton(rows: 4)
        } else if phase == "error" {
            L06Status(title: CheinCopy(zh: "频道信息加载失败", en: "Couldn't load channel info"), actionTitle: CheinCopy(zh: "重试", en: "Retry")) { phase = "normal" }
        } else if phase == "no-permission" {
            L06Status(title: CheinCopy(zh: "你已不在这个频道", en: "You're no longer in this channel"), detail: CheinCopy(zh: "被移出或频道已解散", en: "Removed, or the channel was dissolved"))
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    VStack(spacing: CheinRadius.xs) {
                        Text(L06People.letter(owner && phase == "owner" ? "c2" : roomID))
                            .font(.chein(.largeTitle, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                            .background(L06People.color(owner && phase == "owner" ? "c2" : roomID), in: Circle())
                        L06Label(room.name, style: .title3, weight: .bold)
                        L06Label(CheinCopy(zh: "\(room.members.count) 位成员", en: "\(room.members.count) members"), style: .footnote, color: CheinColor.textSecondary)
                    }
                    .frame(maxWidth: .infinity)
                    HStack(spacing: CheinRadius.xs) {
                        quick(CheinCopy(zh: "发消息", en: "Send message"), "bubble.left") { session.go("channel-chat", context: ["channel": roomID]) }
                        quick(muted ? CheinCopy(zh: "已免打扰", en: "Muted") : CheinCopy(zh: "免打扰", en: "Do not disturb"), muted ? "bell.slash" : "bell") { toggleMute() }
                        quick(CheinCopy(zh: "查找记录", en: "Find records"), "magnifyingglass") { sheet = .history }
                        quick(CheinCopy(zh: "分享", en: "Share"), "square.and.arrow.up") { session.openShare() }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    L06SectionTitle(copy: CheinCopy(zh: "成员", en: "Members"))
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: CheinSpace.side) {
                            ForEach(room.members, id: \.self) { id in
                                Button { memberMenu(id) } label: {
                                    VStack(spacing: CheinRadius.xs) {
                                        L06Avatar(id: id)
                                        L06Label(id == "me" ? CheinCopy(zh: "我", en: "Me") : L06People.name(id), style: .caption, color: CheinColor.textSecondary)
                                    }
                                    .frame(minWidth: CheinHit.minimum)
                                }
                                .buttonStyle(.plain)
                            }
                            Button { sheet = .invite } label: {
                                VStack(spacing: CheinRadius.xs) {
                                    Image(systemName: "plus").frame(width: CheinHit.minimum, height: CheinHit.minimum).foregroundStyle(CheinColor.textPrimary)
                                    L06Label(CheinCopy(zh: "邀请", en: "Invite"), style: .caption)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, CheinSpace.side)
                    }
                    L06Group {
                        L06Line(title: CheinCopy(zh: "查看全部成员", en: "View all members"), value: CheinCopy(zh: "\(room.members.count) 人", en: "\(room.members.count)"), chevron: true) { sheet = .members }
                    }
                    L06SectionTitle(copy: CheinCopy(zh: "频道", en: "Channels"))
                    L06Group {
                        L06Line(title: CheinCopy(zh: "频道名称", en: "Channel name"), value: room.name, chevron: owner) {
                            if owner { sheet = .rename } else { session.toast("只有群主可以修改名称", "Only the group owner can change the name", haptic: .warning) }
                        }
                        L06Line(title: CheinCopy(zh: "置顶公告", en: "Pinned announcement"), subtitle: notice.isEmpty ? CheinCopy(zh: "暂无公告", en: "No announcements yet") : CheinCopy(zh: notice, en: notice), chevron: true) { sheet = .notice }
                        L06Line(title: CheinCopy(zh: "我在本频道的昵称", en: "My nickname in this channel"), value: CheinCopy(zh: nickname, en: nickname), chevron: true) { sheet = .nick }
                        if roomID == "c1" || (phase == "owner" && roomID == "c2") {
                            L06Line(title: CheinCopy(zh: "所属俱乐部", en: "Club"), value: room.name, chevron: true) { session.go("club-detail") }
                        }
                    }
                    L06SectionTitle(copy: CheinCopy(zh: "通知", en: "Notifications"))
                    L06Group {
                        L06ToggleRow(title: CheinCopy(zh: "消息免打扰", en: "Do not disturb"), subtitle: CheinCopy(zh: "开启后仍会收到 @我 和公告", en: "You'll still get @mentions and announcements"), isOn: $muted) { on in
                            session.toast(on ? "已开启免打扰" : "已关闭免打扰", on ? "Do Not Disturb on" : "Do Not Disturb turned off", haptic: .selection)
                        }
                        L06ToggleRow(title: CheinCopy(zh: "置顶频道", en: "Pinned channel"), isOn: $pinned) { on in
                            session.toast(on ? "已置顶" : "已取消置顶", on ? "Pinned" : "Unpinned", haptic: .selection)
                        }
                        L06ToggleRow(title: CheinCopy(zh: "显示成员昵称", en: "Show member nicknames"), isOn: $showNames) { on in
                            session.toast(on ? "已显示昵称" : "已隐藏昵称", on ? "Nickname shown" : "Nicknames hidden", haptic: .selection)
                        }
                    }
                    Group {
                    if owner {
                        L06SectionTitle(copy: CheinCopy(zh: "管理", en: "Manage"))
                        L06Group {
                            L06ToggleRow(title: CheinCopy(zh: "入群需要审核", en: "Joining the group requires approval"), isOn: $review) { _ in session.bump(.selection) }
                            L06ToggleRow(title: CheinCopy(zh: "仅群主和管理员可以发言", en: "Only the group owner and admins can speak"), isOn: $ownersOnly) { _ in session.bump(.selection) }
                            L06Line(title: CheinCopy(zh: "入群申请", en: "Group join request"), value: CheinCopy(zh: "2", en: "2"), chevron: true) { session.go("club-join-requests") }
                            L06Line(title: CheinCopy(zh: "设置管理员", en: "Set admins"), chevron: true) { sheet = .members }
                        }
                    }
                    L06Group {
                        L06Line(title: CheinCopy(zh: "清空聊天记录", en: "Clear chat history"), destructive: true) { clearHistory() }
                        L06Line(title: CheinCopy(zh: "举报", en: "Report")) { session.go("report") }
                        L06Line(title: owner ? CheinCopy(zh: "解散频道", en: "Disband channel") : CheinCopy(zh: "退出频道", en: "Leave channel"), destructive: true) { leave() }
                    }
                    .padding(.top, CheinSpace.sectionTop)
                    }
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
        }
    }

    private func quick(_ title: CheinCopy, _ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: CheinRadius.xs) {
                Image(systemName: icon).font(.chein(.body)).foregroundStyle(CheinColor.textPrimary)
                L06Label(title, style: .caption)
            }
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
        }
        .buttonStyle(.plain)
    }

    private func toggleMute() {
        muted.toggle()
        session.toast(muted ? "已开启免打扰" : "已关闭免打扰", muted ? "Do Not Disturb on" : "Do Not Disturb turned off", haptic: .selection)
    }

    private func memberMenu(_ id: String) {
        guard id != "me" else { session.go("me"); return }
        var items = [
            L06MenuItem("查看主页", "View profile") { session.go("friend-profile", context: ["person": id]) },
            L06MenuItem("发私信", "Send direct message") { session.go("im-chat", context: ["peer": id]) },
            L06MenuItem("@ TA", "@ them") { session.go("channel-chat", context: ["channel": roomID, "draft": "@\(L06People.name(id).text(lang)) "]) }
        ]
        if owner {
            items += [
                L06MenuItem("设为管理员", "Set as admin") { session.toast("已设为管理员", "Set as admin") },
                L06MenuItem("禁言 1 小时", "Mute for 1 hour") { session.toast("已禁言 1 小时", "Muted for 1 hour") },
                L06MenuItem("移出频道", "Remove from channel", destructive: true) {
                    session.ask(CheinCopy(zh: "把 \(L06People.name(id).zh) 移出频道？", en: "Remove \(L06People.name(id).en) from the channel?"), confirm: CheinCopy(zh: "移出", en: "Remove")) {
                        session.toast("已移出", "Removed", haptic: .medium)
                    }
                }
            ]
        } else {
            items.append(L06MenuItem("举报", "Report", destructive: true) { session.go("report") })
        }
        session.showMenu(L06People.name(id), items: items)
    }

    private func clearHistory() {
        session.ask(CheinCopy(zh: "清空聊天记录？", en: "Clear chat history?"), message: CheinCopy(zh: "只会清空你设备上的记录。", en: "This only clears records on your device."), confirm: CheinCopy(zh: "清空", en: "Clear")) {
            session.clearedRooms.insert(roomID)
            session.toast("已清空聊天记录", "Chat history cleared", haptic: .medium)
        }
    }

    private func leave() {
        let title = owner ? CheinCopy(zh: "解散「\(room.name.zh)」？", en: "Disband “\(room.name.en)”?") : CheinCopy(zh: "退出「\(room.name.zh)」？", en: "Leave “\(room.name.en)”?")
        let message = owner ? CheinCopy(zh: "解散后所有成员都会被移出，聊天记录不可恢复。", en: "Everyone is removed and the history can't be restored.") : CheinCopy(zh: "退出后将不再接收这个频道的消息。", en: "You won't receive messages from this channel.")
        session.ask(title, message: message, confirm: owner ? CheinCopy(zh: "解散", en: "Disband") : CheinCopy(zh: "退出", en: "Leave")) {
            session.toast(owner ? "已解散频道" : "已退出「\(room.name.zh)」", owner ? "Channel disbanded" : "Left “\(room.name.en)”", haptic: .warning)
            session.go("channel")
        }
    }

    @ViewBuilder
    private func sheetBody(_ item: InfoSheet) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            HStack {
                CheinGlassClose { sheet = nil }
                Spacer()
                L06Label(item.title, style: .title3, weight: .bold)
                Spacer()
                if item == .notice && owner {
                    CheinFormConfirm(isComplete: !notice.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, missing: CheinCopy(zh: "写一条所有成员都会看到的公告", en: "Write an announcement every member will see").text(lang)) {
                        session.toast("公告已发布，已通知全体成员", "Announcement posted; all members notified")
                        sheet = nil
                    }
                } else if item == .rename {
                    CheinFormConfirm(isComplete: rename.trimmingCharacters(in: .whitespacesAndNewlines).count >= 2, missing: CheinCopy(zh: "名称至少 2 个字", en: "Name must be at least 2 characters").text(lang)) {
                        session.toast("已修改频道名称", "Channel name changed")
                        sheet = nil
                    }
                } else if item == .nick {
                    CheinFormConfirm(isComplete: true, missing: "") {
                        if nickname.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { nickname = L06People.name("me").text(lang) }
                        session.toast("已保存", "Saved")
                        sheet = nil
                    }
                } else {
                    Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
                }
            }
            switch item {
            case .notice:
                if owner {
                    L06Editor(prompt: CheinCopy(zh: "写一条所有成员都会看到的公告", en: "Write an announcement every member will see"), text: $notice, axis: .vertical)
                    L06Label(CheinCopy(zh: "发布后会在频道顶部置顶", en: "Pinned at the top of the channel once posted"), style: .footnote, color: CheinColor.textSecondary)
                    CheinButton(CheinCopy(zh: "撤下公告", en: "Take down announcement").text(lang), kind: .secondary) {
                        notice = ""
                        session.toast("公告已撤下", "Announcement taken down")
                        sheet = nil
                    }
                } else {
                    L06Label(CheinCopy(zh: "群主·老陈 · 今天 17:40", en: "Group owner · Lao Chen · Today 17:40"), style: .footnote, color: CheinColor.textTertiary)
                    L06Label(notice.isEmpty ? CheinCopy(zh: "暂无公告", en: "No announcements yet") : CheinCopy(zh: notice, en: notice))
                    CheinButton(CheinCopy(zh: "知道了", en: "Got it").text(lang), kind: .secondary) { sheet = nil }
                }
            case .rename:
                L06Editor(prompt: CheinCopy(zh: "频道名称", en: "Channel name"), text: $rename)
            case .nick:
                L06Editor(prompt: CheinCopy(zh: "只在这个频道里显示", en: "Shown only in this channel"), text: $nickname)
                L06Label(CheinCopy(zh: "只在这个频道里显示", en: "Shown only in this channel"), style: .footnote, color: CheinColor.textSecondary)
            case .history:
                HStack(spacing: CheinRadius.xs) {
                    ForEach(Array(historyFilters.enumerated()), id: \.offset) { index, title in
                        CheinChip(title.text(lang), isOn: historyFilter == index) {
                            historyFilter = index
                            session.bump(.selection)
                        }
                    }
                }
                let rows = historyRows
                if rows.isEmpty {
                    L06Status(title: CheinCopy(zh: "没有相关记录", en: "No related records"))
                } else {
                    ForEach(rows) { row in
                        Button {
                            sheet = nil
                            session.go("channel-chat", context: ["channel": roomID])
                        } label: {
                            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                                L06Label(row.title, weight: .semibold)
                                L06Label(row.detail, style: .footnote, color: CheinColor.textSecondary)
                            }
                            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                        }
                        .buttonStyle(.plain)
                    }
                }
            case .members:
                L06Search(prompt: CheinCopy(zh: "搜索成员", en: "Search members"), text: $memberQuery)
                ForEach(room.members.filter { memberQuery.isEmpty || L06People.name($0).text(lang).localizedCaseInsensitiveContains(memberQuery) }, id: \.self) { id in
                    Button { memberMenu(id) } label: {
                        HStack {
                            L06Avatar(id: id)
                            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                                L06Label(id == "me" ? CheinCopy(zh: "我", en: "Me") : L06People.name(id), weight: .semibold)
                                L06Label((id == "host" || (id == "me" && owner)) ? CheinCopy(zh: "群主", en: "Owner") : CheinCopy(zh: "成员", en: "Members"), style: .footnote, color: CheinColor.textSecondary)
                            }
                            Spacer()
                        }
                        .frame(minHeight: CheinSpace.rowHeight)
                    }
                    .buttonStyle(.plain)
                }
            case .invite:
                let outside = L06People.friends.filter { !room.members.contains($0) }
                if outside.isEmpty {
                    L06Status(title: CheinCopy(zh: "好友都已经在频道里了", en: "Your friends are already in the channel"))
                } else {
                    ForEach(outside, id: \.self) { id in
                        HStack {
                            L06Avatar(id: id)
                            L06Label(L06People.name(id))
                            Spacer()
                            Button {
                                session.toast("已邀请 \(L06People.name(id).zh)", "Invited \(L06People.name(id).en)")
                            } label: {
                                L06Label(CheinCopy(zh: "邀请", en: "Invite"), style: .footnote, weight: .semibold, color: CheinColor.primaryText)
                                    .padding(.horizontal, CheinSpace.side)
                                    .frame(minHeight: CheinHit.minimum)
                                    .background(CheinColor.primaryFill, in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                        .frame(minHeight: CheinSpace.rowHeight)
                    }
                }
                CheinButton(CheinCopy(zh: "分享邀请链接", en: "Share invite link").text(lang), kind: .secondary) { session.openShare() }
            }
            Spacer(minLength: 0)
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinColor.ground)
        .presentationDetents([.large])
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

    private var historyRows: [L06Named] {
        let all = L06ChatBox.roomMessages(roomID).map {
            L06Named(id: $0.id, title: $0.author == "me" ? CheinCopy(zh: "我", en: "Me") : L06People.name($0.author), detail: $0.text)
        }
        switch historyFilter {
        case 1: return all.filter { $0.detail.zh == "图片" }
        case 2: return all.filter { $0.id.contains("3") || $0.detail.zh.contains("码头") || $0.detail.zh.contains("仓库") }
        case 3: return all.filter { $0.detail.zh.contains("逃生") || $0.detail.zh.contains("胶片") }
        case 4: return []
        default: return all
        }
    }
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
        case .members: CheinCopy(zh: "全部成员", en: "Members")
        case .invite: CheinCopy(zh: "邀请成员", en: "Invite members")
        }
    }
}
