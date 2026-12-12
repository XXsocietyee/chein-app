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
    private var categories: [CheinCopy] { DiscordData.categories + session.extraCategories }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                DiscordSubtitle(copy: CheinCopy(zh: "在 \(DiscordData.server.zh) 中", en: "In \(DiscordData.server.en)"))
                DiscordSectionTitle(copy: CheinCopy(zh: "频道类型", en: "Channel type"))
                VStack(spacing: CheinRadius.s) {
                    ForEach(DiscordData.channelKinds.indices, id: \.self) { index in
                        let kind = DiscordData.channelKinds[index]
                        DiscordChoice(title: kind.title, detail: kind.detail, symbol: kind.symbol, selected: session.channelType == index) {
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
                DiscordSegments(titles: categories + [CheinCopy(zh: "新分类", en: "New category")], selection: categorySelection)
                    .padding(.top, CheinRadius.s)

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
                session.createChannel()
            }
            .padding(CheinSpace.side)
            .background(CheinColor.ground)
        }
        .discordChrome(title: CheinCopy(zh: "创建频道", en: "Create channel").text(lang), showsBack: showsBack)
        .toolbar {
            ToolbarItem(placement: DiscordBar.trailing) {
                DiscordFormCheck(isComplete: ready && !saving, missing: missing) {
                    session.createChannel()
                }
            }
        }
        .onAppear {
            if state == "private" { session.channelPrivate = true }
            if state == "error" { session.channelNameError = true }
        }
    }

    private var categorySelection: Binding<Int> {
        Binding(
            get: { min(session.channelCategory, categories.count) },
            set: { newValue in
                if newValue >= categories.count {
                    session.open("dc-category-create")
                } else {
                    session.channelCategory = newValue
                }
            }
        )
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
                session.createCategory()
            }
            .padding(CheinSpace.side)
            .background(CheinColor.ground)
        }
        .discordChrome(title: CheinCopy(zh: "创建分类", en: "Create category").text(lang), showsBack: showsBack)
        .toolbar {
            ToolbarItem(placement: DiscordBar.trailing) {
                DiscordFormCheck(isComplete: ready && !saving, missing: missing) {
                    session.createCategory()
                }
            }
        }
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
                    zh: "#\(session.settingsName.isEmpty ? DiscordData.channelTitle.zh : session.settingsName) · \(DiscordData.server.zh)",
                    en: "#\(session.settingsName.isEmpty ? DiscordData.channelTitle.en : session.settingsName) · \(DiscordData.server.en)"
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
                    DiscordRow(title: CheinCopy(zh: "已标记消息", en: "Marked messages"), value: "2", symbol: "pin", chevron: true) {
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
                        session.open("dc-roles")
                    }
                }
                DiscordSectionTitle(copy: CheinCopy(zh: "慢速模式冷却", en: "Slow mode cooldown"))
                DiscordGroup {
                    ForEach(DiscordData.slowOptions.indices, id: \.self) { index in
                        if index > 0 { DiscordHairline() }
                        DiscordRadioRow(title: DiscordData.slowOptions[index], selected: session.slowIndex == index) {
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
                    ForEach(DiscordData.hideOptions.indices, id: \.self) { index in
                        if index > 0 { DiscordHairline() }
                        DiscordRadioRow(title: DiscordData.hideOptions[index], selected: session.hideIndex == index) {
                            session.hideIndex = index
                        }
                    }
                }
                DiscordGroup {
                    DiscordRow(title: CheinCopy(zh: "删除频道", en: "Delete channel"), symbol: "trash", destructive: true) {
                        session.presentDeleteChannel()
                    }
                }
                Color.clear.frame(height: CheinSpace.sectionTop)
            }
        }
        .safeAreaInset(edge: .bottom) {
            DiscordPrimaryBar(title: CheinCopy(zh: "保存", en: "Save"), isComplete: ready, missing: missing, saving: saving, onIncomplete: { session.settingsNameError = true }) {
                session.saveSettings()
            }
            .padding(CheinSpace.side)
            .background(CheinColor.settingsGround)
        }
        .discordChrome(title: CheinCopy(zh: "频道设置", en: "Channel settings").text(lang), showsBack: showsBack, settings: true)
        .toolbar {
            ToolbarItem(placement: DiscordBar.trailing) {
                DiscordFormCheck(isComplete: ready && !saving, missing: missing) {
                    session.saveSettings()
                }
            }
        }
        .onAppear {
            if session.settingsName.isEmpty {
                session.settingsName = DiscordData.channelTitle.text(lang)
            }
            if state == "delete-confirm", !session.didAutoDelete {
                session.didAutoDelete = true
                session.presentDeleteChannel()
            }
        }
    }
}

struct DiscordInviteSheet: View {
    @EnvironmentObject private var session: DiscordSession

    private var friends: [DiscordPerson] {
        let query = session.inviteQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return DiscordData.friends }
        return DiscordData.friends.filter {
            $0.name.zh.contains(query) || $0.name.en.localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        DiscordSheetFrame(title: CheinCopy(zh: "邀请好友加入 \(DiscordData.server.zh)", en: "Invite friends to \(DiscordData.server.en)"), full: true) {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                DiscordSearchField(prompt: CheinCopy(zh: "搜索好友", en: "Search friends"), text: session.binding(\.inviteQuery))
                ForEach(friends) { friend in
                    HStack(spacing: CheinRadius.s) {
                        DiscordAvatar(letter: friend.letter, tint: friend.tint, size: DiscordMeasure.avatar)
                        DiscordText(copy: friend.name, style: .body, weight: .semibold)
                        Spacer(minLength: CheinRadius.s)
                        if session.inviteSent.contains(friend.id) {
                            DiscordText(copy: CheinCopy(zh: "已发送邀请", en: "Invite sent"), style: .footnote, weight: .semibold, color: CheinColor.textSecondary)
                                .frame(minHeight: CheinHit.minimum)
                        } else {
                            DiscordPill(title: CheinCopy(zh: "邀请", en: "Invite"), kind: .secondary) {
                                session.sendInvite(friend.id)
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
                        session.show(CheinCopy(zh: "已复制链接", en: "Link copied"))
                    }
                }
                HStack(spacing: CheinRadius.xs) {
                    DiscordText(copy: CheinCopy(zh: "邀请链接 7 天后失效", en: "Invite link expires in 7 days"), style: .footnote, color: CheinColor.textTertiary)
                    Button {
                        session.show(CheinCopy(zh: "已设为永不过期", en: "Set to never expire"))
                    } label: {
                        DiscordText(copy: CheinCopy(zh: "设为永久", en: "Make permanent"), style: .footnote, weight: .semibold, color: CheinColor.textPrimary)
                            .frame(minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(DiscordPress())
                }
                .padding(.horizontal, CheinSpace.side)
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
    }

    @Environment(\.cheinLang) private var lang
}
