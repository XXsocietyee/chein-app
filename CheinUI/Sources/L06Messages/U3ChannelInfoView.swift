import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute

// channel-info (频道信息): cluster, name + 人数 · club, four actions (静音 搜索 置顶 成员), 公告, 照片, 举报 / 退出群聊.
// Admins get 管理 (a pushed page) at the top right next to share. States: normal, admin, owner, small-group, team,
// loading, error, no-permission, signed-out.

enum U3ChannelInfoSheet: String, Identifiable {
    case members, search, photos, notice
    var id: String { rawValue }
}

@MainActor
struct U3ChannelInfoView: View {
    @EnvironmentObject private var session: L06Session
    @Environment(\.cheinRootTab) private var rootTab
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    let state: String
    private let caps: U3ChannelInfoCapabilities
    @State private var phase: String
    @StateObject private var store = U3ChannelInfoStore()
    @State private var sheet: U3ChannelInfoSheet?
    @State private var askLeave = false
    @State private var showManage = false
    @State private var retrying = false
    @State private var nameVisible = true

    init(state: String, capabilities: U3ChannelInfoCapabilities = .current) {
        self.state = state
        self.caps = capabilities
        _phase = State(initialValue: state)
    }

    private var role: U3ChannelInfoRole { store.role(for: phase) }

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .cheinGround(.content)
            .navigationTitle(store.name.text(lang))
            .l06TitleMode(large: false)
            .toolbar {
                // The name sits in the content; the bar shows it only once it has scrolled away.
                ToolbarItem(placement: .principal) {
                    Text(store.name.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .opacity(nameVisible ? 0 : 1)
                        .accessibilityHidden(nameVisible)
                }
                ToolbarItemGroup(placement: .l06Trail) { trailing }
            }
            .onAppear(perform: load)
            .sheet(item: $sheet) { item in sheetBody(item) }
            .alert(leaveTitle.text(lang), isPresented: $askLeave) {
                Button(CheinCopy(zh: "退出", en: "Leave").text(lang), role: .destructive) { leave() }
                Button(CheinCopy(zh: "取消", en: "Cancel").text(lang), role: .cancel) {}
            } message: {
                Text(CheinCopy(zh: "退出后不再收到这个群的消息。", en: "You'll stop getting messages from this group.").text(lang))
            }
            .navigationDestination(isPresented: $showManage) {
                U3ChannelInfoManageView(store: store, owner: role == .owner, capabilities: caps)
            }
            .sensoryFeedback(.selection, trigger: store.notify)
            .sensoryFeedback(.selection, trigger: store.pinned)
    }

    // MARK: toolbar

    @ViewBuilder
    private var trailing: some View {
        if isLoaded {
            if role != .member && caps.manage {
                Button(CheinCopy(zh: "管理", en: "Manage").text(lang)) { showManage = true }
                    .accessibilityIdentifier("channel-info.manage")
            }
            if store.teamID != nil {
                EmptyView() // a team's chat has no public link; inviting is on team-detail
            } else if let link = CheinShareLink.link("g/\(store.roomID)"), let url = URL(string: link) {
                ShareLink(item: url, subject: Text(store.name.text(lang))) {
                    Label(CheinCopy(zh: "分享", en: "Share").text(lang), systemImage: "square.and.arrow.up")
                }
            } else if caps == .all {
                // DEBUG and previews: no public link base is configured; share the name so the control can be checked.
                ShareLink(item: store.name.text(lang)) {
                    Label(CheinCopy(zh: "分享", en: "Share").text(lang), systemImage: "square.and.arrow.up")
                }
            }
        }
    }

    private var isLoaded: Bool { !["loading", "error", "no-permission", "signed-out"].contains(phase) }

    // MARK: content

    @ViewBuilder
    private var content: some View {
        switch phase {
        case "loading":
            details
                .redacted(reason: .placeholder)
                .allowsHitTesting(false)
                .accessibilityLabel(Text(CheinCopy(zh: "正在加载", en: "Loading").text(lang)))
        case "error":
            ContentUnavailableView {
                Label(CheinCopy(zh: "群资料加载失败", en: "Couldn't load group info").text(lang), systemImage: "exclamationmark.triangle")
            } description: {
                Text(CheinCopy(zh: "网络异常，请稍后重试", en: "Network error. Please try again later.").text(lang))
            } actions: {
                Button(CheinCopy(zh: "重试", en: "Retry").text(lang)) { retry() }
                    .buttonStyle(.cheinPrimary)
                    .disabled(retrying)
            }
        case "no-permission":
            ContentUnavailableView {
                Label(CheinCopy(zh: "你已不在这个群", en: "You're no longer in this group").text(lang), systemImage: "lock")
            } description: {
                Text(CheinCopy(zh: "被移出或群已解散", en: "Removed, or the group was dissolved").text(lang))
            } actions: {
                Button(CheinCopy(zh: "返回", en: "Back").text(lang)) { goBack() }
                    .buttonStyle(.cheinPrimary)
            }
        case "signed-out":
            ContentUnavailableView {
                Label(CheinCopy(zh: "登录后查看", en: "Log in to view").text(lang), systemImage: "person")
            } description: {
                Text(CheinCopy(zh: "登录后查看群资料和成员", en: "Log in to see the group and its members").text(lang))
            } actions: {
                Button(CheinCopy(zh: "登录", en: "Log in").text(lang)) { session.go("login") }
                    .buttonStyle(.cheinPrimary)
            }
        default:
            details
        }
    }

    private var details: some View {
        ScrollView {
            VStack(spacing: 0) {
                if caps.roster {
                    U3ChannelInfoCluster(store: store) { openProfile($0) }
                }
                header
                actions
                if store.teamID != nil { teamCard }
                if caps.notice, let notice = store.notice { noticeCard(notice) }
                if caps.photos && store.photoCount > 0 { photosCard }
                dangerCard
            }
            .padding(.bottom, CheinSpace.sectionTop + CheinRadius.xs)
        }
        .scrollIndicators(.hidden)
        .animation(CheinMotion.pop, value: store.people)
    }

    private var header: some View {
        VStack(spacing: CheinRadius.xs / 4) {
            Text(store.name.text(lang))
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
                .onGeometryChange(for: Bool.self) { proxy in
                    proxy.frame(in: .scrollView).maxY > 0
                } action: { visible in
                    nameVisible = visible
                }
            subtitle
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, caps.roster ? 0 : CheinSpace.side)
    }

    @ViewBuilder
    private var subtitle: some View {
        let people = CheinCopy(zh: "\(store.count) 人", en: "\(store.count) \(store.count == 1 ? "person" : "people")")
        if store.teamID != nil {
            Text(verbatim: "\(people.text(lang)) · \(CheinCopy(zh: "队伍", en: "Team").text(lang))")
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
        } else if let club = store.clubName, let clubID = store.clubID {
            Button {
                session.go("club-detail", context: ["club": clubID])
            } label: {
                Text(verbatim: "\(people.text(lang)) · \(club.text(lang))")
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .frame(minHeight: CheinHit.minimum)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("\(people.text(lang))，\(club.text(lang))"))
            .accessibilityHint(Text(CheinCopy(zh: "打开俱乐部", en: "Opens the club").text(lang)))
        } else {
            Text(people.text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
        }
    }

    // MARK: four actions

    private var actions: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: CheinRadius.xs), count: typeSize.isAccessibilitySize ? 2 : 4)
        return LazyVGrid(columns: columns, spacing: CheinRadius.xs) {
            muteTile
            if caps.search {
                Button { sheet = .search } label: {
                    U3ChannelInfoTile(symbol: "magnifyingglass", title: CheinCopy(zh: "搜索", en: "Search"), on: false)
                }
                .buttonStyle(U3ChannelInfoTilePress())
            }
            if caps.pin {
                Button(action: togglePin) {
                    U3ChannelInfoTile(symbol: store.pinned ? "pin.fill" : "pin",
                                      title: store.pinned ? CheinCopy(zh: "已置顶", en: "Pinned") : CheinCopy(zh: "置顶", en: "Pin"),
                                      on: store.pinned)
                }
                .buttonStyle(U3ChannelInfoTilePress())
                .accessibilityAddTraits(store.pinned ? .isSelected : [])
            }
            if caps.roster {
                Button { sheet = .members } label: {
                    U3ChannelInfoTile(symbol: "person.2", title: CheinCopy(zh: "成员", en: "Members"), on: false)
                }
                .buttonStyle(U3ChannelInfoTilePress())
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side + CheinRadius.xs / 4)
    }

    /// 静音 replaces the old notification card: a system menu with 全部 / 只在 @ 我时 / 关闭 (checkmark on the current one).
    private var muteTile: some View {
        Menu {
            Picker(CheinCopy(zh: "通知", en: "Notifications").text(lang), selection: notifyBinding) {
                ForEach(U3ChannelInfoNotify.allCases.filter { $0 != .mention || caps.mentionOnly }) { level in
                    Text(level.title.text(lang)).tag(level)
                }
            }
        } label: {
            U3ChannelInfoTile(symbol: store.notify.symbol, title: store.notify.tile, on: store.notify != .all)
        }
        .menuStyle(.button)
        .buttonStyle(U3ChannelInfoTilePress())
        .accessibilityLabel(Text(CheinCopy(zh: "静音", en: "Mute").text(lang)))
        .accessibilityValue(Text(store.notify.title.text(lang)))
    }

    private var notifyBinding: Binding<U3ChannelInfoNotify> {
        Binding(get: { store.notify }, set: { level in
            guard level != store.notify else { return }
            store.notify = level
            session.toast(level.outcome, haptic: .selection)
        })
    }

    // MARK: cards

    private func noticeCard(_ notice: CheinCopy) -> some View {
        Button { sheet = .notice } label: {
            VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                Text(CheinCopy(zh: "公告", en: "Notice").text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                Text(notice.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinRadius.s)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .u3ChannelInfoCard()
    }

    private var photosCard: some View {
        VStack(spacing: 0) {
            Button { sheet = .photos } label: {
                U3ChannelInfoRow(title: CheinCopy(zh: "照片", en: "Photos"), value: "\(store.photoCount)", chevron: true)
            }
            .buttonStyle(.plain)
            ScrollView(.horizontal) {
                LazyHStack(spacing: U3ChannelInfoMetric.photoGap) {
                    ForEach(Array(store.photos.prefix(min(store.photoCount, 6)).enumerated()), id: \.offset) { index, path in
                        Button { sheet = .photos } label: {
                            CheinPicture(path)
                                .frame(width: U3ChannelInfoMetric.photo, height: U3ChannelInfoMetric.photo)
                                .clipShape(RoundedRectangle(cornerRadius: U3ChannelInfoMetric.photoRadius, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text(CheinCopy(zh: "照片 \(index + 1)", en: "Photo \(index + 1)").text(lang)))
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.viewAligned)
            .contentMargins(.horizontal, CheinSpace.side, for: .scrollContent)
            .scrollIndicators(.hidden)
            .padding(.bottom, CheinRadius.s + 2)
        }
        .u3ChannelInfoCard()
    }

    /// Members, the current game and leaving the team are on team-detail.
    private var teamCard: some View {
        Button {
            session.go("team-detail", state: "member", context: ["teamId": store.teamID ?? "0"])
        } label: {
            U3ChannelInfoRow(title: CheinCopy(zh: "队伍详情", en: "Team details"), chevron: true)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("channel-info.team")
        .u3ChannelInfoCard()
    }

    private var dangerCard: some View {
        VStack(spacing: 0) {
            Button {
                session.report(CheinCopy(zh: "群聊", en: "group chat"))
            } label: {
                U3ChannelInfoRow(title: CheinCopy(zh: "举报", en: "Report"), destructive: true)
            }
            .buttonStyle(.plain)
            if role != .owner && caps.leave && store.teamID == nil {
                U3ChannelInfoDivider()
                Button { askLeave = true } label: {
                    U3ChannelInfoRow(title: CheinCopy(zh: "退出群聊", en: "Leave group"), destructive: true)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("channel-info.leave")
            }
        }
        .u3ChannelInfoCard()
    }

    // MARK: sheets

    @ViewBuilder
    private func sheetBody(_ item: U3ChannelInfoSheet) -> some View {
        switch item {
        case .members:
            U3ChannelInfoMembersSheet(store: store, role: role, onProfile: { id in
                sheet = nil
                openProfileLater(id)
            }, onClose: { sheet = nil })
        case .search:
            U3ChannelInfoSearchSheet(store: store, onPick: { _ in
                sheet = nil
                backToChat(CheinCopy(zh: "已定位到这条消息", en: "Jumped to the message"))
            }, onClose: { sheet = nil })
        case .photos:
            U3ChannelInfoPhotosSheet(store: store, onPick: { _ in
                sheet = nil
                backToChat(CheinCopy(zh: "已定位到这张照片", en: "Jumped to the photo"))
            }, onClose: { sheet = nil })
        case .notice:
            U3ChannelInfoNoticeSheet(notice: store.notice ?? CheinCopy(zh: "", en: ""), onClose: { sheet = nil })
        }
    }

    // MARK: actions

    private func load() {
        let room = session.context["channel"] ?? session.context["id"] ?? "c1"
        store.load(roomID: room, small: phase == "small-group", team: phase == "team")
    }

    private func retry() {
        guard !retrying else { return }
        retrying = true
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(900))
            retrying = false
            withAnimation(CheinMotion.push) { phase = "normal" }
            session.bump(.success)
        }
    }

    private func goBack() {
        if session.stack.count > 1 { session.back() } else { session.go("channel") }
    }

    private func togglePin() {
        store.pinned.toggle()
        session.toast(store.pinned ? CheinCopy(zh: "已置顶", en: "Pinned") : CheinCopy(zh: "已取消置顶", en: "Unpinned"), haptic: .selection)
    }

    private func openProfile(_ id: String) {
        if id == L06People.me {
            if let rootTab { rootTab("me", nil, nil) } else { session.go("me") }
        } else {
            session.go("friend-profile", context: ["person": id])
        }
    }

    /// One sheet at a time: the sheet closes first, then the push.
    private func openProfileLater(_ id: String) {
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(350))
            openProfile(id)
        }
    }

    private func backToChat(_ outcome: CheinCopy) {
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(350))
            if session.stack.count > 1 {
                session.context["channel"] = store.roomID
                session.back()
            } else {
                session.go("channel-chat", context: ["channel": store.roomID])
            }
            session.toast(outcome, haptic: .light)
        }
    }

    private var leaveTitle: CheinCopy {
        CheinCopy(zh: "退出「\(store.name.zh)」？", en: "Leave “\(store.name.en)”?")
    }

    private func leave() {
        let message = CheinCopy(zh: "已退出「\(store.name.zh)」", en: "Left “\(store.name.en)”")
        if let rootTab { rootTab("channel", nil, message) } else { session.go("channel", outcome: message) }
    }
}

// MARK: - Building blocks

/// One of the four actions: symbol over a short word on a 62 pt tile. Selected = inverted (white tile, dark ink).
struct U3ChannelInfoTile: View {
    let symbol: String
    let title: CheinCopy
    let on: Bool
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(spacing: CheinRadius.xs / 2) {
            Image(systemName: symbol)
                .font(.chein(.body))
                .contentTransition(.symbolEffect(.replace))
                .accessibilityHidden(true)
            Text(title.text(lang))
                .font(.chein(.caption))
                .multilineTextAlignment(.center)
        }
        .foregroundStyle(on ? CheinColor.primaryText : CheinColor.textPrimary)
        .padding(.horizontal, CheinRadius.xs / 4)
        .padding(.vertical, CheinRadius.xs)
        .frame(maxWidth: .infinity, minHeight: U3ChannelInfoMetric.tile)
        .background(on ? CheinColor.primaryFill : CheinColor.surface,
                    in: RoundedRectangle(cornerRadius: U3ChannelInfoMetric.tileRadius, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: U3ChannelInfoMetric.tileRadius, style: .continuous))
    }
}

struct U3ChannelInfoTilePress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

/// A 50 pt card row: title, optional value and chevron; red for 举报 / 退出 / 移出 / 解散.
struct U3ChannelInfoRow: View {
    let title: CheinCopy
    var value: String?
    var chevron = false
    var destructive = false
    @Environment(\.cheinLang) private var lang

    var body: some View {
        HStack(spacing: CheinRadius.s) {
            Text(title.text(lang))
                .font(.chein(.body))
                .foregroundStyle(destructive ? CheinColor.destructive : CheinColor.textPrimary)
            Spacer(minLength: CheinRadius.xs)
            if let value {
                Text(value)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .monospacedDigit()
            }
            if chevron {
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.xs)
        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum + 6, alignment: .leading)
        .contentShape(Rectangle())
    }
}

struct U3ChannelInfoDivider: View {
    var body: some View {
        Rectangle()
            .fill(CheinColor.separator)
            .frame(height: 0.5)
            .padding(.leading, CheinSpace.side)
            .accessibilityHidden(true)
    }
}

extension View {
    /// The drawing's card: #1c1c1e-role surface, 20 pt continuous corners, 16 pt side margin, 14 pt above.
    func u3ChannelInfoCard() -> some View {
        self
            .background(CheinColor.surface, in: RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
            .clipShape(RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, U3ChannelInfoMetric.cardGap)
    }
}

// MARK: - Previews

#if DEBUG
struct U3ChannelInfoPreviewHost: View {
    let state: String
    @StateObject private var session: L06Session

    init(state: String) {
        self.state = state
        _session = StateObject(wrappedValue: L06Session(pageID: "channel-info", state: state, params: ["channel": "c1"]))
    }

    var body: some View {
        CheinNavigationRoot {
            U3ChannelInfoView(state: state)
        }
        .environmentObject(session)
        .preferredColorScheme(.dark)
    }
}

#Preview("频道信息 · normal") { U3ChannelInfoPreviewHost(state: "normal") }
#Preview("频道信息 · admin") { U3ChannelInfoPreviewHost(state: "admin") }
#Preview("频道信息 · owner") { U3ChannelInfoPreviewHost(state: "owner") }
#Preview("频道信息 · small-group") { U3ChannelInfoPreviewHost(state: "small-group") }
#Preview("频道信息 · team") { U3ChannelInfoPreviewHost(state: "team") }
#Preview("频道信息 · loading") { U3ChannelInfoPreviewHost(state: "loading") }
#Preview("频道信息 · error") { U3ChannelInfoPreviewHost(state: "error") }
#Preview("频道信息 · no-permission") { U3ChannelInfoPreviewHost(state: "no-permission") }
#Preview("频道信息 · signed-out") { U3ChannelInfoPreviewHost(state: "signed-out") }
#Preview("频道信息 · AX5") { U3ChannelInfoPreviewHost(state: "normal").dynamicTypeSize(.accessibility5) }
#endif
