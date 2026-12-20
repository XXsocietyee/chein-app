import SwiftUI
import CheinAssets
import CheinDesign

private func shownRole(_ name: String) -> CheinCopy {
    switch name {
    case "群主": CheinCopy(zh: "群主", en: "Owner")
    case "管理员": CheinCopy(zh: "管理员", en: "Admin")
    case "领队": CheinCopy(zh: "领队", en: "Group leader")
    case "成员": CheinCopy(zh: "成员", en: "Members")
    default: CheinCopy(zh: name, en: name)
    }
}

private func roleDetail(_ name: String) -> CheinCopy {
    switch name {
    case "群主": CheinCopy(zh: "全部权限", en: "All permissions")
    case "管理员": CheinCopy(zh: "管理频道、置顶消息、禁言", en: "Manage channels, pinned messages, mutes")
    case "领队": CheinCopy(zh: "创建活动、在 #公告 发言", en: "Create events, post in #announcements")
    default: CheinCopy(zh: "查看与发言", en: "View and post")
    }
}

/// Prototype `ROLE_COL`: orange, blue, green, light grey (#C7C7C7), purple, salmon, cyan — the same colours the role
/// editor offers, so a role's dot in dc-roles matches its swatch.
func roleSwatch(_ index: Int) -> Color {
    DiscordPalette.role[((index % DiscordPalette.role.count) + DiscordPalette.role.count) % DiscordPalette.role.count]
}

private func categoryTitle(_ group: DiscordCategory) -> CheinCopy {
    switch group.id {
    case "info": CheinCopy(zh: "信息", en: "Info")
    case "chat": CheinCopy(zh: "聊天", en: "Chat")
    case "voice": CheinCopy(zh: "语音", en: "Voice")
    default: group.title
    }
}

private func permissionLine(_ group: DiscordCategory) -> CheinCopy {
    switch group.id {
    case "info": CheinCopy(zh: "#公告 · #活动通知", en: "#Announcements · #Event updates")
    case "chat": CheinCopy(zh: "#闲聊 · #集合点 · #照片墙", en: "#Chat · #Meeting point · #Photo wall")
    case "voice": CheinCopy(zh: "🔊夜行语音", en: "🔊Night Walk voice")
    default:
        CheinCopy(
            zh: group.channels.map(\.zh).joined(separator: " · "),
            en: group.channels.map(\.en).joined(separator: " · ")
        )
    }
}

private func permCopy(_ index: Int) -> (title: CheinCopy, detail: CheinCopy) {
    switch index {
    case 0: (CheinCopy(zh: "查看频道", en: "View channel"), CheinCopy(zh: "看到这些频道里的消息", en: "See messages in these channels"))
    case 1: (CheinCopy(zh: "发送消息", en: "Send message"), CheinCopy(zh: "在文字频道发言", en: "Post in text channels"))
    case 2: (CheinCopy(zh: "置顶消息", en: "Pinned messages"), CheinCopy(zh: "把消息设为置顶", en: "Pin message"))
    case 3: (CheinCopy(zh: "创建活动", en: "Create event"), CheinCopy(zh: "发布俱乐部活动和组队", en: "Post club events and team-ups"))
    case 4: (CheinCopy(zh: "管理频道", en: "Manage channels"), CheinCopy(zh: "创建、编辑和删除频道", en: "Create, edit, and delete channels"))
    case 5: (CheinCopy(zh: "禁言成员", en: "Mute members"), CheinCopy(zh: "暂时阻止成员发言", en: "Temporarily mute members"))
    default: (CheinCopy(zh: "在 #公告 发言", en: "Post in #announcements"), CheinCopy(zh: "向全体成员发布公告", en: "Post an announcement to all members"))
    }
}

struct DiscordRolesPage: View {
    let showsBack: Bool

    @EnvironmentObject private var session: DiscordSession
    @Environment(\.cheinLang) private var lang

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                DiscordSubtitle(copy: DiscordData.server)
                DiscordGroup {
                    ForEach(session.roleRows, id: \.name) { row in
                        if row.name != session.roleRows.first?.name { DiscordHairline() }
                        Button {
                            openRole(name: row.name)
                        } label: {
                            HStack(spacing: CheinRadius.s) {
                                // Prototype `.dcx-role i`: a 14 pt colour dot.
                                Circle()
                                    .fill(roleSwatch(DiscordData.colorIndex(for: row.name)))
                                    .frame(width: 14, height: 14)
                                // `.dcx-role b` 15 pt bold in the role colour, `.tiny.faint` 12 pt detail below.
                                VStack(alignment: .leading, spacing: 2) {
                                    DiscordText(
                                        copy: shownRole(row.name),
                                        style: .subhead,
                                        weight: .bold,
                                        color: roleSwatch(DiscordData.colorIndex(for: row.name))
                                    )
                                    DiscordText(copy: roleDetail(row.name), style: .caption, color: CheinColor.textSecondary)
                                }
                                Spacer(minLength: CheinRadius.s)
                                DiscordText(
                                    copy: CheinCopy(zh: "\(row.count) 人", en: "\(row.count) people"),
                                    style: .footnote,
                                    color: CheinColor.textSecondary
                                )
                                Image(systemName: "chevron.right")
                                    .font(.chein(.footnote, weight: .semibold))
                                    .foregroundStyle(CheinColor.textTertiary)
                            }
                            .padding(.horizontal, DiscordMeasure.radioSide)
                            .padding(.vertical, CheinRadius.s)
                            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(DiscordPress())
                        .accessibilityLabel(Text(CheinCopy(
                            zh: "编辑身份组 \(row.name)，\(row.count) 人",
                            en: "Edit \(shownRole(row.name).en), \(row.count) people"
                        ).text(lang)))
                    }
                }
                DiscordSectionTitle(copy: CheinCopy(zh: "频道权限", en: "Channel permissions"))
                DiscordGroup {
                    ForEach(DiscordData.channelGroups) { group in
                        if group.id != DiscordData.channelGroups.first?.id { DiscordHairline() }
                        DiscordRow(
                            title: categoryTitle(group),
                            subtitle: permissionLine(group),
                            symbol: "tray",
                            chevron: true
                        ) {
                            openRole(name: "成员", category: categoryTitle(group))
                        }
                    }
                }
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .discordChrome(title: CheinCopy(zh: "频道和身份组", en: "Channels and roles").text(lang), showsBack: showsBack, settings: true)
        .onAppear {
            guard session.rootPage == "dc-roles", session.rootState == "normal" else { return }
            session.editingCategory = nil
        }
        .toolbar {
            ToolbarItem(placement: DiscordBar.trailing) {
                DiscordIconButton(systemName: "plus", label: CheinCopy(zh: "新建身份组", en: "New role group"), plate: .glass) {
                    openRole(name: "")
                }
            }
        }
    }

    private func openRole(name: String, category: CheinCopy? = nil) {
        session.editingRole = name
        session.editingCategory = category
        session.rolePerms = DiscordData.permDefaults(name)
        session.roleColor = DiscordData.colorIndex(for: name)
        session.roleNameSeeded = false
        session.roleNameText = ""
        session.removedMembers = []
        session.open(CheinLink.to("dc-role-edit"))
    }
}

private extension DiscordMeasure {
    static let editorInset: CGFloat = 18 // .cell and .field horizontal inset
    static let editorHeadingInset: CGFloat = 20 // .group-title
}

/// Keep the save bar after short forms and at the viewport edge for long ones (.cta).
private struct DiscordEditor<Content: View, Footer: View>: View {
    let title: CheinCopy
    let showsBack: Bool
    @ViewBuilder let content: () -> Content
    @ViewBuilder let footer: () -> Footer
    @Environment(\.cheinLang) private var lang
    @State private var contentHeight: CGFloat?
    @State private var compact = false

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    DiscordText(copy: title, style: .largeTitle, weight: .bold)
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.bottom, CheinRadius.xs)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityHidden(compact)
                        .onGeometryChange(for: Bool.self) { proxy in
                            proxy.frame(in: .named("discord-editor")).minY <= -52
                        } action: { compact = $0 }
                    content()
                }
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
            }
            .coordinateSpace(name: "discord-editor")
            .frame(maxHeight: contentHeight)
            .padding(.top, -CheinRadius.xs)
            .scrollDismissesKeyboard(.interactively)
            footer()
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinRadius.s)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .discordChrome(title: compact ? title.text(lang) : "", large: false, showsBack: showsBack)
        .discordNavVisible(compact)
    }
}

struct DiscordRoleEditPage: View {
    let state: String
    let showsBack: Bool

    @EnvironmentObject private var session: DiscordSession
    @Environment(\.cheinLang) private var lang
    @State private var removing: DiscordPerson?
    @State private var confirmDelete = false

    // ROLE_COL in zz-social.js. These are user-selected values, independent of status colours.
    private static let palette: [Color] = DiscordPalette.role

    private var roleKey: String { state == "new" ? "" : session.editingRole }
    private var locked: Bool { state == "owner-locked" || roleKey == "群主" }
    private var saving: Bool { state == "saving" || session.isBusy("role") }
    private var category: CheinCopy? { state == "new" ? nil : session.editingCategory }
    /// Prototype: 保存 is a live white pill (no nav-bar check); an empty name is flagged on tap by `saveRole`.
    private var ready: Bool { true }
    private var missing: CheinCopy { CheinCopy(zh: "请填写身份组名称", en: "Enter a role name") }
    private var members: [DiscordPerson] {
        let available = session.people.filter { !session.removedMembers.contains($0.id) }
        if roleKey.isEmpty { return Array(available.prefix(2)) }
        return available.filter { $0.role.zh == roleKey }
    }

    var body: some View {
        DiscordEditor(title: navTitle, showsBack: showsBack) {
            VStack(alignment: .leading, spacing: 0) {
                DiscordSubtitle(copy: subtitle)
                if category == nil {
                    sectionTitle(CheinCopy(zh: "名称与颜色", en: "Name and color"))
                    // Reference: the name field and the colour row share one card, split by a hairline.
                    VStack(alignment: .leading, spacing: 0) {
                    TextField(
                        CheinCopy(zh: "例如：摄影组", en: "e.g. Photography group").text(lang),
                        text: session.binding(\.roleNameText)
                    )
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .textFieldStyle(.plain)
                    .frame(minHeight: CheinSpace.cta)
                    .accessibilityLabel(Text(CheinCopy(zh: "身份组名称", en: "Role name").text(lang)))
                    .disabled(locked)
                    .opacity(locked ? 0.45 : 1)
                    .padding(.horizontal, CheinSpace.side)
                    .background(session.roleNameError ? CheinColor.destructive.opacity(0.2) : Color.clear)
                    .onChange(of: session.roleNameText) { _, value in
                        if !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            session.roleNameError = false
                        }
                    }
                    Rectangle().fill(CheinColor.separator).frame(height: 0.5)
                        .padding(.leading, CheinSpace.side)
                        .accessibilityHidden(true)
                    // Prototype `.dre-col`: one row of seven 34 pt swatches, 10 pt apart (44 pt hit frames touch).
                    HStack(spacing: 0) {
                        ForEach(Self.palette.indices, id: \.self) { index in
                            Button {
                                guard !locked else { return }
                                session.roleColor = index
                            } label: {
                                // Prototype `.dre-col button`: 34 pt swatch, 3 pt white ring when chosen, 44 pt hit area.
                                Circle()
                                    .fill(Self.palette[index])
                                    .frame(width: 34, height: 34)
                                    .overlay {
                                        Circle()
                                            .strokeBorder(CheinColor.textPrimary, lineWidth: 3)
                                            .opacity(session.roleColor == index ? 1 : 0)
                                    }
                                    .animation(CheinMotion.pop, value: session.roleColor)
                                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                    .contentShape(Circle())
                            }
                            .buttonStyle(DiscordPress())
                            .disabled(locked)
                            .accessibilityLabel(Text(lang == .en ? "Color \(index + 1)" : "颜色 \(index + 1)"))
                            .accessibilityAddTraits(session.roleColor == index ? .isSelected : [])
                        }
                    }
                    .padding(.horizontal, CheinRadius.xs)
                    .padding(.vertical, CheinRadius.xs)
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel(CheinCopy(zh: "身份组颜色", en: "Role color").text(lang))
                    .cheinHaptic(.selection, trigger: session.roleColor)
                    }
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                    .clipShape(CheinRadius.continuous(CheinRadius.card))
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinRadius.s)
                    if session.roleNameError {
                        DiscordText(copy: missing, style: .footnote, color: CheinColor.destructive)
                            .padding(.horizontal, CheinSpace.side)
                            .padding(.top, CheinRadius.xs)
                    }
                }
                sectionTitle(CheinCopy(zh: "权限", en: "Permissions"))
                DiscordGroup {
                    VStack(spacing: 0) {
                        ForEach(DiscordData.perms.indices, id: \.self) { index in
                            permissionRow(index)
                        }
                    }
                    .padding(.vertical, 6)
                }
                // Prototype `.toggle[disabled]`: only the switches dim; the rows stay readable.
                DiscordFoot(copy: locked
                    ? CheinCopy(zh: "群主拥有全部权限，不能修改。", en: "The owner has all permissions, which can't be changed.")
                    : CheinCopy(zh: "改动只影响这个俱乐部服务器。", en: "Changes only affect this club's server."))
                if category == nil {
                    sectionTitle(CheinCopy(zh: "成员 · \(members.count)", en: "Members · \(members.count)"))
                    DiscordGroup {
                        ForEach(members) { person in
                            if person.id != members.first?.id { DiscordHairline() }
                            DiscordRow(
                                title: person.name,
                                subtitle: CheinCopy(zh: "点按移除", en: "Tap to remove"),
                                chevron: true
                            ) {
                                removing = person
                            }
                        }
                        if !members.isEmpty { DiscordHairline() }
                        DiscordRow(title: CheinCopy(zh: "添加成员", en: "Add members"), symbol: "plus", chevron: true) {
                            session.show(CheinCopy(zh: "选择成员", en: "Choose members"))
                        }
                    }
                }
                if !roleKey.isEmpty, roleKey != "成员", !locked, category == nil {
                    DiscordDangerButton(title: CheinCopy(zh: "删除身份组", en: "Delete role")) {
                        confirmDelete = true
                    }
                    .padding(CheinSpace.side)
                }
                Color.clear.frame(height: CheinSpace.sectionTop)
            }
        } footer: {
            if !locked {
                DiscordPrimaryBar(title: CheinCopy(zh: "保存", en: "Save"), isComplete: ready, missing: missing, saving: saving, onIncomplete: { session.roleNameError = true }) {
                    submitRole()
                }
            }
        }
        .overlay {
            DiscordPopConfirm(
                isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
                title: CheinCopy(zh: "从这个身份组移除？", en: "Remove from this role?"),
                message: nil,
                confirm: CheinCopy(zh: "移除", en: "Remove")
            ) {
                if let person = removing {
                    session.removedMembers.insert(person.id)
                    session.show(CheinCopy(zh: "已移除", en: "Removed"))
                }
                removing = nil
            }
        }
        .overlay {
            DiscordPopConfirm(
                isPresented: $confirmDelete,
                title: deleteTitle,
                message: CheinCopy(zh: "成员会回到「成员」身份组。", en: "Members will go back to the \"Members\" role."),
                confirm: CheinCopy(zh: "删除", en: "Delete")
            ) {
                session.deleteRole()
            }
        }
        .onAppear(perform: seed)
    }

    private func sectionTitle(_ copy: CheinCopy) -> some View {
        DiscordText(copy: copy, style: .subhead, weight: .semibold, color: CheinColor.textSecondary)
            .padding(.horizontal, DiscordMeasure.editorHeadingInset)
            .padding(.top, CheinSpace.sectionTop)
            .accessibilityAddTraits(.isHeader)
    }

    private func permissionRow(_ index: Int) -> some View {
        let permission = permCopy(index)
        let value = permBinding(index)
        return HStack(spacing: CheinSpace.side) {
            VStack(alignment: .leading, spacing: 3) {
                DiscordText(copy: permission.title, weight: .medium)
                DiscordText(copy: permission.detail, style: .subhead, color: CheinColor.textSecondary)
            }
            .accessibilityHidden(true)
            Spacer(minLength: 0)
            Toggle(isOn: value) { Text(permission.title.text(lang)) }
                .labelsHidden()
                .toggleStyle(.switch)
                .tint(CheinColor.success)
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                .disabled(locked)
                .accessibilityLabel(Text(permission.title.text(lang)))
                .accessibilityHint(Text(permission.detail.text(lang)))
                .cheinHaptic(.selection, trigger: value.wrappedValue)
        }
        .padding(.horizontal, DiscordMeasure.editorInset)
        .padding(.vertical, CheinRadius.s)
        .frame(minHeight: CheinSpace.rowHeight + CheinRadius.xs)
    }

    private var navTitle: CheinCopy {
        if let category {
            return CheinCopy(zh: "\(category.zh) · 权限", en: "\(category.en) · Permissions")
        }
        if roleKey.isEmpty {
            return CheinCopy(zh: "新建身份组", en: "New role group")
        }
        return shownRole(roleKey)
    }

    private func submitRole() {
        session.saveRole(needsName: category == nil)
    }

    private var subtitle: CheinCopy {
        if let category {
            return CheinCopy(
                zh: "\(DiscordData.server.zh) · 分类「\(category.zh)」",
                en: "\(DiscordData.server.en) · Category “\(category.en)”"
            )
        }
        return DiscordData.server
    }

    private func seed() {
        guard !session.roleNameSeeded else { return }
        session.roleNameSeeded = true
        switch state {
        case "new":
            session.editingRole = ""
            session.editingCategory = nil
            session.roleNameText = ""
            session.rolePerms = DiscordData.permDefaults("")
            session.roleColor = DiscordData.colorIndex(for: "")
        case "owner-locked":
            session.rolePerms = DiscordData.permDefaults(session.editingRole)
            session.roleNameText = shownRole(session.editingRole).text(lang)
        case "saving":
            if session.roleNameText.isEmpty { session.roleNameText = shownRole(session.editingRole).text(lang) }
            if session.rolePerms.count != DiscordData.perms.count {
                session.rolePerms = DiscordData.permDefaults(session.editingRole)
            }
        case "normal":
            session.roleNameText = shownRole(session.editingRole).text(lang)
            if session.rolePerms.count != DiscordData.perms.count {
                session.rolePerms = DiscordData.permDefaults(session.editingRole)
            }
        default:
            session.roleNameText = shownRole(session.editingRole).text(lang)
            if session.rolePerms.count != DiscordData.perms.count {
                session.rolePerms = DiscordData.permDefaults(session.editingRole)
            }
        }
    }

    private var deleteTitle: CheinCopy {
        let typed = session.roleNameText.trimmingCharacters(in: .whitespacesAndNewlines)
        let seeded = shownRole(roleKey)
        if typed.isEmpty || typed == seeded.zh || typed == seeded.en {
            return CheinCopy(zh: "删除身份组「\(seeded.zh)」？", en: "Delete role \"\(seeded.en)\"?")
        }
        return CheinCopy(zh: "删除身份组「\(typed)」？", en: "Delete role \"\(typed)\"?")
    }

    private func permBinding(_ index: Int) -> Binding<Bool> {
        Binding(
            get: {
                guard session.rolePerms.indices.contains(index) else { return false }
                return session.rolePerms[index]
            },
            set: { newValue in
                guard !locked, session.rolePerms.indices.contains(index) else { return }
                session.rolePerms[index] = newValue
            }
        )
    }
}

struct DiscordServerProfilePage: View {
    let state: String
    let showsBack: Bool

    @EnvironmentObject private var session: DiscordSession
    @Environment(\.cheinLang) private var lang

    private var saving: Bool { state == "saving" || session.isBusy("profile") }
    private var ready: Bool { !session.profileName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    private var missing: CheinCopy { CheinCopy(zh: "请填写服务器昵称", en: "Enter a server nickname") }

    var body: some View {
        DiscordEditor(title: CheinCopy(zh: "服务器个人资料", en: "Server profile"), showsBack: showsBack) {
            VStack(alignment: .leading, spacing: 0) {
                Button {
                    session.show(CheinCopy(zh: "更换头像", en: "Change avatar"))
                } label: {
                    ZStack(alignment: .topTrailing) {
                        DiscordAvatar(letter: "探", tint: 4, size: CheinProfile.avatarSize, picture: "avatar.jpg")
                            .overlay(Circle().strokeBorder(CheinColor.textPrimary.opacity(0.35), lineWidth: 2))
                        Image(systemName: "pencil")
                            .font(.chein(.caption, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(width: CheinRadius.l, height: CheinRadius.l)
                            .background(CheinColor.accent, in: Circle())
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(DiscordPress())
                .accessibilityLabel(CheinCopy(zh: "更换头像", en: "Change avatar").text(lang))
                .padding(.top, 18)

                profileField(
                    CheinCopy(zh: "昵称", en: "Nickname"),
                    hint: CheinCopy(zh: "仅在 \(DiscordData.server.zh) 显示", en: "Only shown in \(DiscordData.server.en)"),
                    error: session.profileError ? missing : nil
                ) {
                    TextField("", text: session.binding(\.profileName))
                        .submitLabel(.done)
                        .onChange(of: session.profileName) { _, value in
                            if value.count > 32 { session.profileName = String(value.prefix(32)) }
                            if !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                session.profileError = false
                            }
                        }
                }
                profileField(CheinCopy(zh: "简介", en: "Bio"), minimumHeight: 90) {
                    TextField(
                        CheinCopy(zh: "介绍一下自己", en: "Introduce yourself").text(lang),
                        text: session.binding(\.profileBio),
                        axis: .vertical
                    )
                    .lineLimit(2...8)
                }
                DiscordGroup {
                    DiscordRow(
                        title: CheinCopy(zh: "身份组", en: "Role group"),
                        value: CheinCopy(zh: "成员", en: "Members").text(lang),
                        symbol: "shield"
                    )
                    .padding(.vertical, 7)
                }
                .padding(.top, 4)
                // The group margin and 120 pt spacer precede the sticky CTA in discord2.js.
                Color.clear.frame(height: CheinSpace.cardGap + 120)
            }
        } footer: {
            DiscordPrimaryBar(title: CheinCopy(zh: "保存", en: "Save"), isComplete: ready, missing: missing, saving: saving, onIncomplete: { session.profileError = true }) {
                saveProfile()
            }
        }
        .onAppear {
            switch state {
            case "saving", "normal":
                guard !session.profileSeeded else { return }
                session.profileSeeded = true
                session.profileName = CheinCopy(zh: "探索者", en: "Explorer").text(lang)
            default:
                guard !session.profileSeeded else { return }
                session.profileSeeded = true
                session.profileName = CheinCopy(zh: "探索者", en: "Explorer").text(lang)
            }
        }
    }

    private func profileField<Content: View>(
        _ label: CheinCopy,
        minimumHeight: CGFloat = 66,
        hint: CheinCopy? = nil,
        error: CheinCopy? = nil,
        @ViewBuilder input: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            VStack(alignment: .leading, spacing: 4) {
                DiscordText(copy: label, style: .caption, weight: .medium, color: CheinColor.textSecondary)
                    .accessibilityHidden(true)
                input()
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .accessibilityLabel(Text(label.text(lang)))
            }
            .padding(.horizontal, DiscordMeasure.editorInset)
            .padding(.vertical, CheinRadius.s)
            .frame(maxWidth: .infinity, minHeight: minimumHeight, alignment: .topLeading)
            .background(error == nil ? CheinColor.surface : CheinColor.destructive.opacity(0.2), in: CheinRadius.continuous(CheinRadius.card))
            if let error {
                DiscordText(copy: error, style: .footnote, color: CheinColor.destructive)
            } else if let hint {
                DiscordText(copy: hint, style: .footnote, color: CheinColor.textTertiary)
                    .padding(.horizontal, DiscordMeasure.editorInset)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.cardGap)
    }

    private func saveProfile() {
        session.saveProfile()
    }
}
