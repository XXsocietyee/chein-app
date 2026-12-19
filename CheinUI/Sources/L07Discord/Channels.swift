import SwiftUI
import CheinAssets
import CheinDesign

struct DiscordChannelCreatePage: View {
    let state: String
    let showsBack: Bool

    @EnvironmentObject private var session: DiscordSession
    @Environment(\.cheinLang) private var lang
    @FocusState private var nameFocused: Bool

    private var saving: Bool { state == "saving" || session.isBusy("channel") }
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
                    counter: "\(session.channelName.count)/20",
                    insetLabel: true
                ) {
                    HStack(spacing: CheinRadius.s) {
                        Image(systemName: DiscordData.channelKinds[session.channelType].symbol)
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textSecondary)
                            .contentTransition(.symbolEffect(.replace))
                        TextField(CheinCopy(zh: "新频道", en: "New channel").text(lang), text: session.binding(\.channelName))
                            .focused($nameFocused)
                            .submitLabel(.done)
                            .onSubmit { submitChannel() }
                            .font(.chein(.body))
                            .foregroundStyle(CheinColor.textPrimary)
                            .textFieldStyle(.plain)
                    }
                    // Prototype `.field>label` floats inside the `.dcx-prefix` box: content sits below it.
                    .padding(.top, CheinSpace.titleToContent)
                    .padding(.bottom, CheinRadius.xs)
                    .discordPrefixInput(error: session.channelNameError)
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
        .onChange(of: session.refusal) { _ in nameFocused = true }
        .animation(CheinMotion.push, value: session.channelType)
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
        session.createChannel()
    }
}

struct DiscordCategoryCreatePage: View {
    let state: String
    let showsBack: Bool

    @EnvironmentObject private var session: DiscordSession
    @Environment(\.cheinLang) private var lang
    @FocusState private var nameFocused: Bool

    private var saving: Bool { state == "saving" || session.isBusy("category") }
    private var ready: Bool { !session.categoryName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    private var missing: CheinCopy { CheinCopy(zh: "请填写分类名称", en: "Enter a category name") }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                DiscordSubtitle(copy: CheinCopy(zh: "在 \(DiscordData.server.zh) 中", en: "In \(DiscordData.server.en)"))
                DiscordField(label: CheinCopy(zh: "分类名称", en: "Category name"), error: session.categoryNameError ? missing : nil, insetLabel: true) {
                    TextField(CheinCopy(zh: "例如：路线讨论", en: "e.g. Route discussion").text(lang), text: session.binding(\.categoryName))
                        .focused($nameFocused)
                        .submitLabel(.done)
                        .onSubmit { submitCategory() }
                        .discordInsetInput(error: session.categoryNameError)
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
        .onChange(of: session.refusal) { _ in nameFocused = true }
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
    }

    private func submitCategory() {
        session.createCategory()
    }
}

struct DiscordChannelSettingsPage: View {
    let state: String
    let showsBack: Bool

    @EnvironmentObject private var session: DiscordSession
    @Environment(\.cheinLang) private var lang
    @State private var showInvite = false
    @State private var confirmDelete = false

    private var saving: Bool { state == "saving" || session.isBusy("settings") }
    private var ready: Bool { !session.settingsName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    private var missing: CheinCopy { CheinCopy(zh: "频道名称不能为空", en: "Channel name can't be empty") }

    var body: some View {
        DiscordSetupForm(
            title: CheinCopy(zh: "频道设置", en: "Channel settings").text(lang),
            showsBack: showsBack
        ) {
            VStack(alignment: .leading, spacing: 0) {
                DiscordSubtitle(copy: CheinCopy(
                    zh: "#\(channelNameZH) · \(DiscordData.server.zh)",
                    en: "#\(channelNameEN) · \(DiscordData.server.en)"
                ))
                DiscordField(
                    label: CheinCopy(zh: "频道名称", en: "Channel name"),
                    error: session.settingsNameError ? missing : nil,
                    insetLabel: true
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
                    .padding(.top, CheinSpace.titleToContent)
                    .padding(.bottom, CheinRadius.xs)
                    .discordPrefixInput(error: session.settingsNameError)
                }
                .padding(.bottom, session.settingsNameError ? 0 : -CheinRadius.s)
                DiscordField(label: CheinCopy(zh: "频道主题", en: "Channel theme"), insetLabel: true) {
                    TextField(
                        CheinCopy(zh: "让大家知道这个频道聊什么", en: "Let everyone know what this channel is about").text(lang),
                        text: session.binding(\.settingsTopic),
                        axis: .vertical
                    )
                    .lineLimit(2...8)
                    .frame(minHeight: 48, alignment: .topLeading)
                    .discordInsetInput()
                }
                .padding(.bottom, -CheinRadius.s)
                DiscordGroup {
                    DiscordRow(title: CheinCopy(zh: "已标记消息", en: "Message marked"), value: "2", symbol: "pin.fill", chevron: true) {
                        session.show(CheinCopy(zh: "打开已标记消息", en: "Open marked message"))
                    }
                    .padding(.top, 6)
                    DiscordRow(title: CheinCopy(zh: "邀请", en: "Invite"), symbol: "link", chevron: true) {
                        showInvite = true
                    }
                    DiscordRow(
                        title: CheinCopy(zh: "权限", en: "Permissions"),
                        subtitle: CheinCopy(zh: "谁可以查看、发言和管理", en: "Who can view, post, and manage"),
                        symbol: "shield",
                        chevron: true
                    ) {
                        session.open(CheinLink.to("dc-roles"))
                    }
                    .padding(.vertical, 8)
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
                Color.clear.frame(height: 120)
            }
        } footer: {
            DiscordPrimaryBar(title: CheinCopy(zh: "保存", en: "Save"), isComplete: ready, missing: missing, saving: saving, onIncomplete: { session.settingsNameError = true }) {
                saveChannel()
            }
        }
        .overlay { DiscordInviteSheet(presented: $showInvite) }
        .accessibilityHidden(confirmDelete)
        .overlay {
            if confirmDelete {
                ZStack {
                    CheinColor.settingsGround.opacity(0.72)
                        .ignoresSafeArea()
                        .onTapGesture { confirmDelete = false }
                        .accessibilityHidden(true)
                    ViewThatFits(in: .vertical) {
                        // Center the fitted dialog on the screen. Keep the scroll fallback inside the safe area.
                        deleteCard
                            .frame(maxHeight: .infinity)
                            .ignoresSafeArea(.container, edges: .vertical)
                        ScrollView { deleteCard }
                    }
                    .padding(.horizontal, 18)
                    .accessibilityElement(children: .contain)
                    .accessibilityAddTraits(.isModal)
                    .accessibilityAction(.escape) { confirmDelete = false }
                    .transition(.scale(scale: 1.08).combined(with: .opacity))
                }
            }
        }
        .animation(CheinMotion.pop, value: confirmDelete)
        .onAppear {
            switch state {
            case "delete-confirm":
                if session.settingsName.isEmpty {
                    session.settingsName = DiscordData.channelTitle.text(lang)
                }
                if !session.didAutoDelete {
                    session.didAutoDelete = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { askDelete() }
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

    private var deleteCard: some View {
        VStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle")
                .font(.chein(.largeTitle, weight: .semibold))
                .foregroundStyle(CheinColor.warning)
                .frame(minHeight: 40)
                .padding(.bottom, 4)
                .accessibilityHidden(true)
            DiscordText(copy: CheinCopy(zh: "删除 #\(channelNameZH)？", en: "Delete #\(channelNameEN)?"), style: .title3, weight: .bold, alignment: .center)
                .accessibilityAddTraits(.isHeader)
            DiscordText(
                copy: CheinCopy(zh: "删除后频道里的所有消息都会消失，无法恢复。", en: "All messages in the channel will disappear and can't be recovered."),
                style: .subhead, color: CheinColor.textSecondary, alignment: .center
            )
            .lineSpacing(3)
            .padding(.bottom, CheinRadius.s)
            DiscordWideButton(title: CheinCopy(zh: "删除频道", en: "Delete channel"), ink: CheinColor.destructive, haptic: .warning) {
                confirmDelete = false
                session.show(CheinCopy(zh: "已删除 #\(channelNameZH)", en: "Deleted #\(channelNameEN)"))
                session.pop()
            }
            DiscordWideButton(title: CheinCopy(zh: "取消", en: "Cancel"), kind: .secondary) {
                confirmDelete = false
            }
        }
        .padding(CheinRadius.card)
        .padding(.top, CheinRadius.s)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.sheet))
        .overlay(CheinRadius.continuous(CheinRadius.sheet).strokeBorder(CheinColor.textPrimary.opacity(0.1), lineWidth: 0.5))
    }

    private func askDelete() {
        confirmDelete = true
    }
}

struct DiscordInviteSheet: View {
    @EnvironmentObject private var session: DiscordSession
    @State private var inviting: Set<String> = []
    private var presented: Binding<Bool>

    init(presented: Binding<Bool> = .constant(true)) {
        self.presented = presented
    }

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
        ChannelsDiscordFingerSheet(
            presented: presented,
            title: CheinCopy(zh: "邀请好友加入 \(DiscordData.server.zh)", en: "Invite friends to join \(DiscordData.server.en)"),
            startsFull: true,
            onClose: close
        ) {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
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

    private func close() {
        presented.wrappedValue = false
        if session.sheet == .invite { session.sheet = nil }
    }
}

/// What `DiscordSheetFinish` calls to close the sheet it sits in.
final class DiscordDragModel: ObservableObject {
    var onDismiss: () -> Void = {}
}

struct ChannelsDiscordFingerSheet<Content: View>: View {
    @Binding var presented: Bool
    var title: CheinCopy?
    var startsFull: Bool
    var onClose: () -> Void
    @ViewBuilder var content: () -> Content

    init(presented: Binding<Bool>, title: CheinCopy? = nil, startsFull: Bool, onClose: @escaping () -> Void, @ViewBuilder content: @escaping () -> Content) {
        self._presented = presented
        self.title = title
        self.startsFull = startsFull
        self.onClose = onClose
        self.content = content
    }

    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: DiscordSession
    @StateObject private var dragModel = DiscordDragModel()

    var body: some View {
        Color.clear
            .frame(width: 0, height: 0)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .sheet(isPresented: Binding(get: { presented }, set: { if !$0 { onClose() } })) {
                Group {
                    if let title {
                        CheinTallSheet(title: title.text(lang)) { content() }
                    } else {
                        ScrollView { content() }
                    }
                }
                .onAppear { dragModel.onDismiss = onClose }
                .environmentObject(dragModel)
                .environmentObject(session)
                .cheinPresentation(startsFull ? .tall : .medium)
            }
    }
}

struct DiscordPopConfirm: View {
    @Binding var isPresented: Bool
    let title: CheinCopy
    let message: CheinCopy?
    let confirm: CheinCopy
    var destructive: Bool = true
    let onConfirm: () -> Void

    @Environment(\.cheinLang) private var lang

    var body: some View {
        if isPresented {
            CheinAlertHost(
                title.text(lang),
                message: message?.text(lang),
                actions: [
                    CheinPopupAction(confirm.text(lang), role: destructive ? .destructive : .standard) {
                        isPresented = false
                        onConfirm()
                    }
                ],
                cancel: CheinCopy(zh: "取消", en: "Cancel").text(lang),
                onClose: { isPresented = false }
            )
        }
    }
}

extension View {
    func discordEdgeBack(enabled: Bool, pop: @escaping () -> Void) -> some View {
        modifier(DiscordEdgeBack(enabled: enabled, pop: pop))
    }
}

struct DiscordSheetFinish: View {
    let title: CheinCopy
    var symbol: String? = nil
    var kind: CheinButton.Kind = .primary
    @EnvironmentObject private var drag: DiscordDragModel

    var body: some View {
        DiscordWideButton(title: title, symbol: symbol, kind: kind) {
            drag.onDismiss()
        }
    }
}


private struct DiscordEdgeBack: ViewModifier {
    let enabled: Bool
    let pop: () -> Void
    @State private var drag: CGFloat = 0
    @State private var dragging = false
    @State private var tracking = false
    @State private var width: CGFloat = 1
    @State private var finishPulse = 0
    @State private var cancelPulse = 0

    func body(content: Content) -> some View {
        content
            .offset(x: max(0, drag))
            .animation(dragging ? nil : (finishPulse > 0 && drag > 0 ? CheinMotion.swipeBackFinish : CheinMotion.swipeBackCancel), value: drag)
            .background {
                GeometryReader { geo in
                    Color.clear.preference(key: DiscordChWidthKey.self, value: geo.size.width)
                }
            }
            .onPreferenceChange(DiscordChWidthKey.self) { width = max($0, 1) }
            .simultaneousGesture(gesture)
            .cheinHaptic(.light, trigger: finishPulse)
            .cheinHaptic(.selection, trigger: cancelPulse)
    }

    private var gesture: some Gesture {
        DragGesture(minimumDistance: CheinRadius.s, coordinateSpace: .local)
            .onChanged { value in
                guard enabled else { return }
                if !tracking {
                    guard value.startLocation.x < CheinSpace.titleToContent else { return }
                    tracking = true
                }
                dragging = true
                let dx = value.translation.width
                drag = dx < 0 ? dx / 3 : max(0, dx)
            }
            .onEnded { value in
                let was = tracking
                tracking = false
                dragging = false
                guard was else { return }
                if value.predictedEndTranslation.width > width * 0.5 {
                    finishPulse += 1
                    withAnimation(CheinMotion.swipeBackFinish) { drag = width }
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 320_000_000)
                        pop()
                        drag = 0
                    }
                } else {
                    cancelPulse += 1
                    withAnimation(CheinMotion.swipeBackCancel) { drag = 0 }
                }
            }
    }
}

private struct DiscordChWidthKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}
