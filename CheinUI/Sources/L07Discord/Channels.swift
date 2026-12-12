import SwiftUI
import CheinDesign

struct DiscordChannelCreatePage: View {
    let state: String
    let showsBack: Bool

    @EnvironmentObject private var session: DiscordSession
    @Environment(\.cheinLang) private var lang

    private var saving: Bool { state == "saving" }
    private var ready: Bool { !session.channelName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    private var missing: CheinCopy { CheinCopy(zh: "频道名称不能为空", en: "Channel name can't be empty") }
    private var categories: [CheinCopy] {
        [
            CheinCopy(zh: "信息", en: "Info"),
            CheinCopy(zh: "聊天", en: "Chat"),
            CheinCopy(zh: "语音", en: "Voice")
        ] + session.extraCategories
    }

    private func channelKindCopy(_ index: Int) -> (title: CheinCopy, detail: CheinCopy) {
        switch index {
        case 0:
            (CheinCopy(zh: "文字", en: "Text"), CheinCopy(zh: "发送消息、图片、表情和 GIF", en: "Send messages, photos, emoji, and GIFs"))
        case 1:
            (CheinCopy(zh: "语音", en: "Voice"), CheinCopy(zh: "一起语音聊天、集合时报位置", en: "Voice chat together and share your location when meeting up"))
        case 2:
            (CheinCopy(zh: "公告", en: "Announcements"), CheinCopy(zh: "只有管理员发言，成员可关注", en: "Only admins can post. Members can follow."))
        default:
            (CheinCopy(zh: "活动", en: "Events"), CheinCopy(zh: "集中发布和讨论俱乐部活动", en: "Post and discuss club events in one place"))
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                DiscordSubtitle(copy: CheinCopy(zh: "在 \(DiscordData.server.zh) 中", en: "In \(DiscordData.server.en)"))
                DiscordSectionTitle(copy: CheinCopy(zh: "频道类型", en: "Channel type"))
                VStack(spacing: CheinRadius.s) {
                    ForEach(DiscordData.channelKinds.indices, id: \.self) { index in
                        let kind = DiscordData.channelKinds[index]
                        let copy = channelKindCopy(index)
                        DiscordChoice(title: copy.title, detail: copy.detail, symbol: kind.symbol, selected: session.channelType == index) {
                            session.channelType = index
                        }
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinRadius.s)

                DiscordField(
                    label: CheinCopy(zh: "频道名称", en: "Channel name"),
                    hint: session.channelNameError ? nil : CheinCopy(zh: "只能包含文字、数字和连字符", en: "Letters, numbers, and hyphens only"),
                    error: session.channelNameError ? missing : nil,
                    counter: "\(session.channelName.count)/20"
                ) {
                    HStack(spacing: CheinRadius.s) {
                        Image(systemName: DiscordData.channelKinds[session.channelType].symbol)
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textSecondary)
                        TextField(CheinCopy(zh: "新频道", en: "New channel").text(lang), text: session.binding(\.channelName))
                            .font(.chein(.body))
                            .foregroundStyle(CheinColor.textPrimary)
                            .textFieldStyle(.plain)
                    }
                    .discordInput()
                    .onChange(of: session.channelName) { value in
                        if value.count > 20 { session.channelName = String(value.prefix(20)) }
                        if !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            session.channelNameError = false
                        }
                    }
                }

                DiscordSectionTitle(copy: CheinCopy(zh: "分类", en: "Category"))
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: CheinRadius.s) {
                        ForEach(categories.indices, id: \.self) { index in
                            CheinChip(categories[index].text(lang), isOn: session.channelCategory == index) {
                                session.channelCategory = index
                            }
                        }
                        Button {
                            session.open(CheinLink.to("dc-category-create"))
                        } label: {
                            HStack(spacing: CheinRadius.xs) {
                                Image(systemName: "plus")
                                    .font(.chein(.footnote, weight: .bold))
                                Text(CheinCopy(zh: "新分类", en: "New category").text(lang))
                                    .font(.chein(.footnote, weight: .semibold))
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .foregroundStyle(CheinColor.textPrimary)
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minHeight: CheinHit.minimum)
                            .background(CheinColor.secondaryFill, in: Capsule())
                        }
                        .buttonStyle(DiscordPress())
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
                .padding(.top, CheinRadius.s)
                .cheinHaptic(.selection, trigger: session.channelCategory)

                DiscordGroup {
                    DiscordRow(
                        title: CheinCopy(zh: "私密频道", en: "Private channel"),
                        subtitle: CheinCopy(zh: "只有选定的成员和身份组可以查看", en: "Only selected members and role groups can view"),
                        symbol: "lock",
                        toggle: session.binding(\.channelPrivate)
                    )
                }
                Color.clear.frame(height: CheinSpace.sectionTop)
            }
        }
        .safeAreaInset(edge: .bottom) {
            DiscordPrimaryBar(title: CheinCopy(zh: "创建频道", en: "Create channel"), isComplete: ready, missing: missing, saving: saving, onIncomplete: { session.channelNameError = true }) {
                submitChannel()
            }
            .padding(CheinSpace.side)
            .background(CheinColor.ground)
        }
        .discordChrome(title: CheinCopy(zh: "创建频道", en: "Create channel").text(lang), showsBack: showsBack)
        .toolbar {
            ToolbarItem(placement: DiscordBar.trailing) {
                DiscordFormCheck(isComplete: ready && !saving, missing: missing) {
                    submitChannel()
                }
            }
        }
        .onAppear {
            switch state {
            case "private":
                session.channelPrivate = true
            case "error":
                session.channelNameError = true
            case "saving":
                session.channelNameError = false
            case "normal":
                session.channelNameError = false
            default:
                session.channelNameError = false
            }
        }
    }

    private func submitChannel() {
        let name = session.channelName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else {
            session.channelNameError = true
            return
        }
        session.show(CheinCopy(zh: "已创建 #\(name)", en: "Created #\(name)"))
        session.createChannel()
        session.pop()
    }
}

struct DiscordCategoryCreatePage: View {
    let state: String
    let showsBack: Bool

    @EnvironmentObject private var session: DiscordSession
    @Environment(\.cheinLang) private var lang

    private var saving: Bool { state == "saving" }
    private var ready: Bool { !session.categoryName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    private var missing: CheinCopy { CheinCopy(zh: "请填写分类名称", en: "Enter a category name") }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                DiscordSubtitle(copy: CheinCopy(zh: "在 \(DiscordData.server.zh) 中", en: "In \(DiscordData.server.en)"))
                DiscordField(label: CheinCopy(zh: "分类名称", en: "Category name"), error: session.categoryNameError ? missing : nil) {
                    TextField(CheinCopy(zh: "例如：路线讨论", en: "e.g. Route discussion").text(lang), text: session.binding(\.categoryName))
                        .discordInput()
                        .onChange(of: session.categoryName) { value in
                            if value.count > 20 { session.categoryName = String(value.prefix(20)) }
                            if !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                session.categoryNameError = false
                            }
                        }
                }
                DiscordGroup {
                    DiscordRow(
                        title: CheinCopy(zh: "私密分类", en: "Private category"),
                        subtitle: CheinCopy(zh: "新建在这个分类下的频道默认私密", en: "Channels created in this category are private by default"),
                        symbol: "lock",
                        toggle: session.binding(\.categoryPrivate)
                    )
                }
                Color.clear.frame(height: CheinSpace.sectionTop)
            }
        }
        .safeAreaInset(edge: .bottom) {
            DiscordPrimaryBar(title: CheinCopy(zh: "创建分类", en: "Create category"), isComplete: ready, missing: missing, saving: saving, onIncomplete: { session.categoryNameError = true }) {
                submitCategory()
            }
            .padding(CheinSpace.side)
            .background(CheinColor.ground)
        }
        .discordChrome(title: CheinCopy(zh: "创建分类", en: "Create category").text(lang), showsBack: showsBack)
        .onAppear {
            switch state {
            case "saving":
                session.categoryNameError = false
            case "normal":
                session.categoryNameError = false
            default:
                session.categoryNameError = false
            }
        }
        .toolbar {
            ToolbarItem(placement: DiscordBar.trailing) {
                DiscordFormCheck(isComplete: ready && !saving, missing: missing) {
                    submitCategory()
                }
            }
        }
    }

    private func submitCategory() {
        let name = session.categoryName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else {
            session.categoryNameError = true
            return
        }
        session.extraCategories.append(CheinCopy(zh: name, en: name))
        session.show(CheinCopy(zh: "已创建分类「\(name)」", en: "Created category “\(name)”"))
        session.categoryName = ""
        session.pop()
    }
}

struct DiscordChannelSettingsPage: View {
    let state: String
    let showsBack: Bool

    @EnvironmentObject private var session: DiscordSession
    @Environment(\.cheinLang) private var lang

    private var saving: Bool { state == "saving" }
    private var ready: Bool { !session.settingsName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    private var missing: CheinCopy { CheinCopy(zh: "频道名称不能为空", en: "Channel name can't be empty") }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                DiscordSubtitle(copy: CheinCopy(
                    zh: "#\(channelNameZH) · \(DiscordData.server.zh)",
                    en: "#\(channelNameEN) · \(DiscordData.server.en)"
                ))
                DiscordField(
                    label: CheinCopy(zh: "频道名称", en: "Channel name"),
                    error: session.settingsNameError ? missing : nil
                ) {
                    HStack(spacing: CheinRadius.s) {
                        Image(systemName: "number")
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textSecondary)
                        TextField("", text: session.binding(\.settingsName))
                            .font(.chein(.body))
                            .foregroundStyle(CheinColor.textPrimary)
                            .textFieldStyle(.plain)
                    }
                    .discordInput()
                }
                DiscordField(label: CheinCopy(zh: "频道主题", en: "Channel theme")) {
                    TextField(
                        CheinCopy(zh: "让大家知道这个频道聊什么", en: "Let everyone know what this channel is about").text(lang),
                        text: session.binding(\.settingsTopic),
                        axis: .vertical
                    )
                    .lineLimit(3...6)
                    .discordInput()
                }
                DiscordGroup {
                    DiscordRow(title: CheinCopy(zh: "已标记消息", en: "Message marked"), value: "2", symbol: "pin", chevron: true) {
                        session.show(CheinCopy(zh: "打开已标记消息", en: "Open marked message"))
                    }
                    DiscordHairline()
                    DiscordRow(title: CheinCopy(zh: "邀请", en: "Invite"), symbol: "link", chevron: true) {
                        session.sheet = .invite
                    }
                    DiscordHairline()
                    DiscordRow(
                        title: CheinCopy(zh: "权限", en: "Permissions"),
                        subtitle: CheinCopy(zh: "谁可以查看、发言和管理", en: "Who can view, post, and manage"),
                        symbol: "shield",
                        chevron: true
                    ) {
                        session.open(CheinLink.to("dc-roles"))
                    }
                }
                DiscordSectionTitle(copy: CheinCopy(zh: "慢速模式冷却", en: "Slow mode cooldown"))
                DiscordGroup {
                    ForEach(slowTitles.indices, id: \.self) { index in
                        if index > 0 { DiscordHairline() }
                        DiscordRadioRow(title: slowTitles[index], selected: session.slowIndex == index) {
                            session.slowIndex = index
                        }
                    }
                }
                DiscordFoot(copy: CheinCopy(
                    zh: "开启后，成员每发一条消息需要等待设定的时间才能再发。",
                    en: "When on, members must wait the set time before sending another message."
                ))
                DiscordSectionTitle(copy: CheinCopy(zh: "不活跃后隐藏", en: "Hide after inactivity"))
                DiscordGroup {
                    ForEach(hideTitles.indices, id: \.self) { index in
                        if index > 0 { DiscordHairline() }
                        DiscordRadioRow(title: hideTitles[index], selected: session.hideIndex == index) {
                            session.hideIndex = index
                        }
                    }
                }
                DiscordGroup {
                    DiscordRow(title: CheinCopy(zh: "删除频道", en: "Delete channel"), symbol: "trash", destructive: true) {
                        askDelete()
                    }
                }
                Color.clear.frame(height: CheinSpace.sectionTop)
            }
        }
        .safeAreaInset(edge: .bottom) {
            DiscordPrimaryBar(title: CheinCopy(zh: "保存", en: "Save"), isComplete: ready, missing: missing, saving: saving, onIncomplete: { session.settingsNameError = true }) {
                saveChannel()
            }
            .padding(CheinSpace.side)
            .background(CheinColor.settingsGround)
        }
        .discordChrome(title: CheinCopy(zh: "频道设置", en: "Channel settings").text(lang), showsBack: showsBack, settings: true)
        .toolbar {
            ToolbarItem(placement: DiscordBar.trailing) {
                DiscordFormCheck(isComplete: ready && !saving, missing: missing) {
                    saveChannel()
                }
            }
        }
        .onAppear {
            switch state {
            case "delete-confirm":
                if session.settingsName.isEmpty {
                    session.settingsName = DiscordData.channelTitle.text(lang)
                }
                if !session.didAutoDelete {
                    session.didAutoDelete = true
                    askDelete()
                }
            case "saving":
                if session.settingsName.isEmpty {
                    session.settingsName = DiscordData.channelTitle.text(lang)
                }
            case "normal":
                if session.settingsName.isEmpty {
                    session.settingsName = DiscordData.channelTitle.text(lang)
                }
            default:
                if session.settingsName.isEmpty {
                    session.settingsName = DiscordData.channelTitle.text(lang)
                }
            }
        }
    }

    private var slowTitles: [CheinCopy] {
        [
            CheinCopy(zh: "关闭", en: "Close"),
            CheinCopy(zh: "5 秒", en: "5 seconds"),
            CheinCopy(zh: "30 秒", en: "30 seconds"),
            CheinCopy(zh: "1 分钟", en: "1 minute"),
            CheinCopy(zh: "5 分钟", en: "5 minutes"),
            CheinCopy(zh: "1 小时", en: "1 hour")
        ]
    }

    private var hideTitles: [CheinCopy] {
        [
            CheinCopy(zh: "1 小时", en: "1 hour"),
            CheinCopy(zh: "24 小时", en: "24 hours"),
            CheinCopy(zh: "3 天", en: "3 days"),
            CheinCopy(zh: "1 周", en: "1 week")
        ]
    }

    private func saveChannel() {
        let name = session.settingsName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else {
            session.settingsNameError = true
            return
        }
        session.show(CheinCopy(zh: "已保存", en: "Saved"))
        session.saveSettings()
    }

    private var channelNameZH: String {
        let typed = session.settingsName.trimmingCharacters(in: .whitespacesAndNewlines)
        if typed.isEmpty || typed == DiscordData.channelTitle.en { return DiscordData.channelTitle.zh }
        return typed
    }

    private var channelNameEN: String {
        let typed = session.settingsName.trimmingCharacters(in: .whitespacesAndNewlines)
        if typed.isEmpty || typed == DiscordData.channelTitle.zh { return DiscordData.channelTitle.en }
        return typed
    }

    private func askDelete() {
        session.dialog = DiscordDialog(
            title: CheinCopy(zh: "删除 #\(channelNameZH)？", en: "Delete #\(channelNameEN)?"),
            message: CheinCopy(zh: "删除后频道里的所有消息都会消失，无法恢复。", en: "All messages in the channel will disappear and can't be recovered."),
            confirm: CheinCopy(zh: "删除频道", en: "Delete channel"),
            destructive: true,
            action: .deleteChannel
        )
    }
}

struct DiscordInviteSheet: View {
    @EnvironmentObject private var session: DiscordSession
    @State private var inviting: Set<String> = []
    @State private var sheetFull = false

    private var friends: [DiscordPerson] {
        let order = ["lin", "you", "bei", "mo"]
        let ranked = order.compactMap { id in DiscordData.friends.first { $0.id == id } }
        let query = session.inviteQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return ranked }
        return ranked.filter {
            $0.name.zh.contains(query) || $0.name.en.localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        DiscordSheetFrame(title: CheinCopy(zh: "邀请好友加入 \(DiscordData.server.zh)", en: "Invite friends to join \(DiscordData.server.en)"), full: sheetFull) {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                DiscordSheetSizeControl(expanded: $sheetFull)
                DiscordSearchField(prompt: CheinCopy(zh: "搜索好友", en: "Search friends"), text: session.binding(\.inviteQuery))
                ForEach(friends) { friend in
                    HStack(spacing: CheinRadius.s) {
                        DiscordAvatar(letter: friend.letter, tint: friend.tint, size: DiscordMeasure.avatar)
                        DiscordText(copy: friend.name, style: .body, weight: .semibold)
                        Spacer(minLength: CheinRadius.s)
                        if inviting.contains(friend.id) {
                            ProgressView()
                                .tint(CheinColor.textPrimary)
                                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                        } else {
                            DiscordPill(title: CheinCopy(zh: "邀请", en: "Invite"), kind: .secondary) {
                                invite(friend.id)
                            }
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinSpace.rowHeight)
                }
                DiscordGroup {
                    DiscordRow(
                        title: CheinCopy(zh: "chein.cn/i/c1x7Kz", en: "chein.cn/i/c1x7Kz"),
                        value: CheinCopy(zh: "复制", en: "Copy").text(lang),
                        symbol: "link"
                    ) {
                        session.show(CheinCopy(zh: "链接已复制", en: "Link copied"))
                    }
                }
                Button {
                    session.show(CheinCopy(zh: "已设为永不过期", en: "Set to never expire"))
                } label: {
                    (Text(CheinCopy(zh: "邀请链接 7 天后失效 · ", en: "Invite link expires in 7 days · ").text(lang))
                        .foregroundStyle(CheinColor.textTertiary)
                    + Text(CheinCopy(zh: "设为永久", en: "Make permanent").text(lang))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fontWeight(.semibold))
                    .font(.chein(.footnote))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                }
                .buttonStyle(DiscordPress())
                .padding(.horizontal, CheinSpace.side)
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
    }

    @Environment(\.cheinLang) private var lang

    private func invite(_ id: String) {
        guard !inviting.contains(id) else { return }
        inviting.insert(id)
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            inviting.remove(id)
            session.show(CheinCopy(zh: "已发送邀请", en: "Invite sent"))
        }
    }
}

struct DiscordSheetSizeControl: View {
    @Binding var expanded: Bool
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Button {
            expanded.toggle()
        } label: {
            Capsule()
                .fill(CheinColor.textTertiary)
                .frame(width: expanded ? CheinSpace.rowHeight + CheinSpace.side : CheinSpace.rowHeight, height: CheinRadius.xs / 2)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(DiscordPress())
        .accessibilityLabel(CheinCopy(zh: "调整弹层大小", en: "Resize popup").text(lang))
    }
}
