import SwiftUI
import CheinDesign
import CheinRoute
import CheinAssets

// 管理 (admins only), pushed from channel-info: 慢速模式 (five stops), 发言和加入, 群资料, 管理员; the owner also gets
// 解散群聊. The old 频道设置 page (dc-channel-settings) folds in here.

private enum U3ChannelInfoManageSheet: String, Identifiable {
    case rename, notice, addAdmin
    var id: String { rawValue }
}

@MainActor
struct U3ChannelInfoManageView: View {
    @EnvironmentObject private var session: L06Session
    @Environment(\.cheinRootTab) private var rootTab
    @Environment(\.cheinLang) private var lang
    @ObservedObject var store: U3ChannelInfoStore
    let owner: Bool
    let capabilities: U3ChannelInfoCapabilities
    @State private var phase: String
    @State private var sheet: U3ChannelInfoManageSheet?
    @State private var askDissolve = false
    @State private var adminAction: U3ChannelInfoPerson?
    @State private var adminActionAsk = false

    init(store: U3ChannelInfoStore, owner: Bool, capabilities: U3ChannelInfoCapabilities = .current, state: String = "normal") {
        self.store = store
        self.owner = owner
        self.capabilities = capabilities
        _phase = State(initialValue: state)
    }

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .cheinGround(.settings)
            .navigationTitle(CheinCopy(zh: "管理", en: "Manage").text(lang))
            .l06TitleMode(large: false)
            .sheet(item: $sheet) { item in sheetBody(item) }
            .alert(dissolveTitle.text(lang), isPresented: $askDissolve) {
                Button(CheinCopy(zh: "解散", en: "Dissolve").text(lang), role: .destructive) { dissolve() }
                Button(CheinCopy(zh: "取消", en: "Cancel").text(lang), role: .cancel) {}
            } message: {
                Text(CheinCopy(zh: "所有成员都会被移出，聊天记录不能恢复。", en: "Everyone is removed and the chat history can't be recovered.").text(lang))
            }
            // QA-564: the kit's list, a full-width sheet at the accessibility text sizes. The person is kept when the
            // list closes, so its title and buttons still name them while it slides away.
            .cheinActions(adminAction?.name.text(lang) ?? "", isPresented: $adminActionAsk, actions: adminActions)
            .cheinHaptic(.selection, trigger: store.slow)
            .cheinHaptic(.selection, trigger: store.adminOnly)
            .cheinHaptic(.selection, trigger: store.approve)
    }

    @ViewBuilder
    private var content: some View {
        switch phase {
        case "loading":
            form
                .redacted(reason: .placeholder)
                .allowsHitTesting(false)
        case "error":
            ContentUnavailableView {
                Label(CheinCopy(zh: "群管理加载失败", en: "Couldn't load group settings").text(lang), systemImage: "exclamationmark.triangle")
            } description: {
                Text(L06StateCopy.network.text(lang))
            } actions: {
                Button(CheinCopy(zh: "重试", en: "Retry").text(lang)) { withAnimation(CheinMotion.push) { phase = "normal" } }
                    .buttonStyle(.cheinPrimary)
            }
        case "no-permission":
            ContentUnavailableView {
                Label(CheinCopy(zh: "只有管理员能打开", en: "Admins only").text(lang), systemImage: "lock")
            } description: {
                Text(CheinCopy(zh: "你现在不是这个群的管理员", en: "You're not an admin of this group").text(lang))
            } actions: {
                Button(CheinCopy(zh: "返回", en: "Back").text(lang)) { session.back() }
                    .buttonStyle(.cheinPrimary)
            }
        default:
            form
        }
    }

    private var form: some View {
        Form {
            if capabilities.slowMode {
                Section {
                    slowMode
                } header: {
                    Text(CheinCopy(zh: "慢速模式", en: "Slow mode").text(lang))
                }
                .listRowBackground(CheinColor.surface)
            }
            if capabilities.manage {
                Section {
                    Toggle(CheinCopy(zh: "只有管理员能发言", en: "Only admins can post").text(lang), isOn: $store.adminOnly)
                        .toggleStyle(.chein)
                    Toggle(CheinCopy(zh: "加入需要同意", en: "Approve new members").text(lang), isOn: $store.approve)
                        .toggleStyle(.chein)
                    Button { session.go("club-join-requests") } label: {
                        HStack {
                            Text(CheinCopy(zh: "加入申请", en: "Join requests").text(lang))
                                .foregroundStyle(CheinColor.textPrimary)
                            Spacer()
                            if store.requests > 0 {
                                Text("\(store.requests)")
                                    .font(.chein(.caption, weight: .semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(CheinColor.primaryText)
                                    .padding(.horizontal, CheinRadius.xs - 2)
                                    .padding(.vertical, 2)
                                    .background(CheinColor.primaryFill, in: Capsule())
                            }
                            chevron
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityValue(Text(CheinCopy(zh: "\(store.requests) 个", en: "\(store.requests)").text(lang)))
                } header: {
                    Text(CheinCopy(zh: "发言和加入", en: "Posting and joining").text(lang))
                }
                .listRowBackground(CheinColor.surface)

                Section {
                    valueRow(CheinCopy(zh: "名称", en: "Name"), value: store.name.text(lang)) { sheet = .rename }
                    valueRow(CheinCopy(zh: "公告", en: "Notice"),
                             value: (store.notice == nil ? CheinCopy(zh: "未发布", en: "None") : CheinCopy(zh: "已发布", en: "Posted")).text(lang)) {
                        sheet = .notice
                    }
                } header: {
                    Text(CheinCopy(zh: "群资料", en: "Group info").text(lang))
                }
                .listRowBackground(CheinColor.surface)

                Section {
                    ForEach(store.admins, id: \.self) { id in
                        if let person = store.person(id) { adminRow(person) }
                    }
                    Button { sheet = .addAdmin } label: {
                        HStack(spacing: CheinRadius.s) {
                            Image(systemName: "plus")
                                .font(.chein(.subhead, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .frame(width: U3ChannelInfoMetric.adminFace, height: U3ChannelInfoMetric.adminFace)
                                .background(CheinColor.strong, in: Circle())
                                .accessibilityHidden(true)
                            Text(CheinCopy(zh: "添加管理员", en: "Add admin").text(lang))
                                .foregroundStyle(CheinColor.textSecondary)
                            Spacer()
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                } header: {
                    Text(CheinCopy(zh: "管理员", en: "Admins").text(lang))
                }
                .listRowBackground(CheinColor.surface)
            }
            if owner && capabilities.leave {
                Section {
                    Button(role: .destructive) { askDissolve = true } label: {
                        Text(CheinCopy(zh: "解散群聊", en: "Dissolve group").text(lang))
                            .foregroundStyle(CheinColor.destructive)
                    }
                    .accessibilityIdentifier("channel-manage.dissolve")
                }
                .listRowBackground(CheinColor.surface)
            }
        }
        .cheinListSkin()
        .animation(CheinMotion.pop, value: store.admins)
    }

    // MARK: 慢速模式

    /// Five stops; the sentence above changes with the value. A selection haptic at each stop (sensoryFeedback above).
    private var slowMode: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            Text(U3ChannelInfoSlow.line(store.slow).text(lang))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .contentTransition(.opacity)
                .animation(CheinMotion.glass, value: store.slow)
            Slider(value: slowValue, in: 0...Double(U3ChannelInfoSlow.stops.count - 1), step: 1) {
                Text(CheinCopy(zh: "慢速模式", en: "Slow mode").text(lang))
            }
            .tint(CheinColor.primaryFill)
            .accessibilityValue(Text(U3ChannelInfoSlow.stops[store.slow].text(lang)))
            HStack(spacing: 0) {
                ForEach(U3ChannelInfoSlow.stops.indices, id: \.self) { index in
                    if index > 0 { Spacer(minLength: 0) }
                    Button { store.slow = index } label: {
                        Text(U3ChannelInfoSlow.stops[index].text(lang))
                            .font(.chein(.caption, weight: index == store.slow ? Font.Weight.semibold : nil))
                            .foregroundStyle(index == store.slow ? CheinColor.textPrimary : CheinColor.textSecondary)
                            .frame(minWidth: CheinHit.minimum - 8, minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHidden(true)
                }
            }
        }
        .padding(.vertical, CheinRadius.xs / 2)
    }

    private var slowValue: Binding<Double> {
        Binding(get: { Double(store.slow) }, set: { store.slow = Int($0.rounded()) })
    }

    // MARK: rows

    private var chevron: some View {
        Image(systemName: "chevron.right")
            .font(.chein(.footnote, weight: .semibold))
            .foregroundStyle(CheinColor.textTertiary)
            .accessibilityHidden(true)
    }

    private func valueRow(_ title: CheinCopy, value: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title.text(lang)).foregroundStyle(CheinColor.textPrimary)
                Spacer()
                Text(value).foregroundStyle(CheinColor.textSecondary)
                chevron
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func adminRow(_ person: U3ChannelInfoPerson) -> some View {
        Button {
            if owner && person.id != store.ownerID && person.id != L06People.me {
                adminAction = person
                adminActionAsk = true
            } else {
                profile(person.id)
            }
        } label: {
            HStack(spacing: CheinRadius.s) {
                U3ChannelInfoFace(person: person, size: U3ChannelInfoMetric.adminFace)
                Text(person.name.text(lang)).foregroundStyle(CheinColor.textPrimary)
                Spacer()
                Text((store.tag(person.id) ?? CheinCopy(zh: "管理员", en: "Admin")).text(lang))
                    .foregroundStyle(CheinColor.textSecondary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var adminActions: [CheinPopupAction] {
        guard let person = adminAction else { return [] }
        return [
            CheinPopupAction(CheinCopy(zh: "查看资料", en: "View profile").text(lang)) { profile(person.id) },
            CheinPopupAction(CheinCopy(zh: "取消管理员", en: "Remove as admin").text(lang), role: .destructive) {
                withAnimation(CheinMotion.pop) { store.setAdmin(person.id, false) }
                session.toast(CheinCopy(zh: "已取消 \(person.name.zh) 的管理员", en: "\(person.name.en) is no longer an admin"), haptic: .medium)
            }
        ]
    }

    // MARK: sheets

    @ViewBuilder
    private func sheetBody(_ item: U3ChannelInfoManageSheet) -> some View {
        switch item {
        case .rename:
            U3ChannelInfoTextSheet(title: CheinCopy(zh: "名称", en: "Name"), initial: store.name.text(lang), multiline: false,
                                   confirm: CheinCopy(zh: "保存", en: "Save"), clear: nil) { text in
                let name = text.trimmingCharacters(in: .whitespacesAndNewlines)
                guard name.count >= 2 else {
                    session.toast(CheinCopy(zh: "名称至少 2 个字", en: "At least 2 characters"), haptic: .warning)
                    return false
                }
                store.name = CheinCopy(zh: name, en: name)
                session.toast(CheinCopy(zh: "已改名", en: "Renamed"))
                return true
            } onClose: { sheet = nil }
        case .notice:
            U3ChannelInfoTextSheet(title: CheinCopy(zh: "公告", en: "Notice"), initial: store.notice?.text(lang) ?? "", multiline: true,
                                   confirm: CheinCopy(zh: "发布", en: "Post"),
                                   clear: store.notice == nil ? nil : CheinCopy(zh: "撤下", en: "Take down")) { text in
                let body = text.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !body.isEmpty else {
                    session.toast(CheinCopy(zh: "先写点什么", en: "Write something first"), haptic: .warning)
                    return false
                }
                store.notice = CheinCopy(zh: body, en: body)
                session.toast(CheinCopy(zh: "公告已发布", en: "Notice posted"))
                return true
            } onClear: {
                store.notice = nil
                session.toast(CheinCopy(zh: "公告已撤下", en: "Notice taken down"))
            } onClose: { sheet = nil }
        case .addAdmin:
            U3ChannelInfoAddAdminSheet(store: store) { sheet = nil }
        }
    }

    // MARK: actions

    private func profile(_ id: String) {
        if id == L06People.me {
            if let rootTab { rootTab("me", nil, nil) } else { session.go("me") }
        } else {
            session.go("friend-profile", context: ["person": id])
        }
    }

    private var dissolveTitle: CheinCopy {
        CheinCopy(zh: "解散「\(store.name.zh)」？", en: "Dissolve “\(store.name.en)”?")
    }

    private func dissolve() {
        let message = CheinCopy(zh: "已解散「\(store.name.zh)」", en: "Dissolved “\(store.name.en)”")
        if let rootTab { rootTab("channel", nil, message) } else { session.go("channel", outcome: message) }
    }
}

// MARK: - Text sheet (名称 / 公告)

private struct U3ChannelInfoTextSheet: View {
    let title: CheinCopy
    let initial: String
    let multiline: Bool
    let confirm: CheinCopy
    let clear: CheinCopy?
    let onSave: (String) -> Bool
    var onClear: () -> Void = {}
    let onClose: () -> Void
    @Environment(\.cheinLang) private var lang
    @State private var text = ""
    @FocusState private var focused: Bool

    init(title: CheinCopy, initial: String, multiline: Bool, confirm: CheinCopy, clear: CheinCopy?,
         onSave: @escaping (String) -> Bool, onClear: @escaping () -> Void = {}, onClose: @escaping () -> Void) {
        self.title = title
        self.initial = initial
        self.multiline = multiline
        self.confirm = confirm
        self.clear = clear
        self.onSave = onSave
        self.onClear = onClear
        self.onClose = onClose
        _text = State(initialValue: initial)
    }

    private var changed: Bool { text != initial }

    var body: some View {
        CheinNavigationRoot {
            Form {
                Section {
                    if multiline {
                        TextField(CheinCopy(zh: "写给所有成员", en: "For every member").text(lang), text: $text, axis: .vertical)
                            .lineLimit(4...10)
                            .focused($focused)
                    } else {
                        TextField(title.text(lang), text: $text)
                            .focused($focused)
                            .submitLabel(.done)
                            .onSubmit(save)
                    }
                }
                .listRowBackground(CheinColor.surface)
                if let clear {
                    Section {
                        Button(role: .destructive) {
                            onClear()
                            onClose()
                        } label: {
                            Text(clear.text(lang)).foregroundStyle(CheinColor.destructive)
                        }
                    }
                    .listRowBackground(CheinColor.surface)
                }
            }
            .cheinListSkin()
            .navigationTitle(title.text(lang))
            .l06TitleMode(large: false)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(CheinCopy(zh: "取消", en: "Cancel").text(lang), role: .cancel, action: onClose)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(confirm.text(lang), action: save)
                        .fontWeight(.semibold)
                        .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onAppear { focused = true }
        }
        .presentationDetents(multiline ? [.large] : [.medium, .large])
        .presentationDragIndicator(.visible)
        .cheinOwnsNavigation()
        .interactiveDismissDisabled(changed)
    }

    private func save() {
        if onSave(text) { onClose() }
    }
}

// MARK: - 添加管理员

private struct U3ChannelInfoAddAdminSheet: View {
    @ObservedObject var store: U3ChannelInfoStore
    let onClose: () -> Void
    @Environment(\.cheinLang) private var lang
    @State private var query = ""
    @State private var added = 0

    private var rows: [U3ChannelInfoPerson] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return store.people.filter { person in
            person.id != L06People.me && (q.isEmpty || person.name.zh.localizedCaseInsensitiveContains(q) || person.name.en.localizedCaseInsensitiveContains(q))
        }
    }

    var body: some View {
        CheinNavigationRoot {
            List(rows) { person in
                HStack(spacing: CheinRadius.s) {
                    U3ChannelInfoFace(person: person, size: U3ChannelInfoMetric.rowFace)
                    Text(person.name.text(lang))
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                    Spacer()
                    if store.admins.contains(person.id) {
                        Text((store.tag(person.id) ?? CheinCopy(zh: "管理员", en: "Admin")).text(lang))
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinColor.textSecondary)
                    } else {
                        Button(CheinCopy(zh: "添加", en: "Add").text(lang)) {
                            withAnimation(CheinMotion.pop) { store.setAdmin(person.id, true) }
                            added += 1
                        }
                        .buttonStyle(.cheinPrimary)
                        .accessibilityLabel(Text(CheinCopy(zh: "添加 \(person.name.zh) 为管理员", en: "Make \(person.name.en) an admin").text(lang)))
                    }
                }
                .listRowBackground(CheinColor.sheet)
                .listRowSeparatorTint(CheinColor.separator)
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(CheinColor.sheet)
            .overlay {
                if rows.isEmpty {
                    ContentUnavailableView {
                        Label(CheinCopy(zh: "没有找到这个人", en: "No one by that name").text(lang), systemImage: "magnifyingglass")
                    }
                }
            }
            .searchable(text: $query, prompt: Text(CheinCopy(zh: "搜索成员", en: "Search members").text(lang)))
            .navigationTitle(CheinCopy(zh: "添加管理员", en: "Add admin").text(lang))
            .l06TitleMode(large: false)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(CheinCopy(zh: "完成", en: "Done").text(lang), action: onClose)
                        .fontWeight(.semibold)
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .cheinOwnsNavigation()
        .cheinHaptic(.success, trigger: added)
    }
}

// MARK: - Previews

#if DEBUG
private struct U3ChannelInfoManagePreview: View {
    let state: String
    let owner: Bool
    @StateObject private var session = L06Session(pageID: "channel-info", state: "normal", params: ["channel": "c1"])
    @StateObject private var store = U3ChannelInfoStore()

    var body: some View {
        CheinNavigationRoot {
            U3ChannelInfoManageView(store: store, owner: owner, state: state)
        }
        .environmentObject(session)
        .preferredColorScheme(.dark)
        .onAppear { store.load(roomID: "c1", small: false) }
    }
}

#Preview("管理 · admin") { U3ChannelInfoManagePreview(state: "normal", owner: false) }
#Preview("管理 · owner") { U3ChannelInfoManagePreview(state: "normal", owner: true) }
#Preview("管理 · loading") { U3ChannelInfoManagePreview(state: "loading", owner: false) }
#Preview("管理 · error") { U3ChannelInfoManagePreview(state: "error", owner: false) }
#Preview("管理 · no-permission") { U3ChannelInfoManagePreview(state: "no-permission", owner: false) }
#Preview("管理 · AX5") { U3ChannelInfoManagePreview(state: "normal", owner: true).dynamicTypeSize(.accessibility5) }
#endif
