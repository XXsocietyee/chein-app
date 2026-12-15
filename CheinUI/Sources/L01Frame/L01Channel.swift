import CheinAssets
import CheinDesign
import Combine
import SwiftUI

// `channel` root: proto/pages/channel/discord.js (rail, server panel, categories, voice), discord2.js (header buttons,
// boost, category ＋, server sheet hooks), zz-messages.js (one 消息 list with swipe rows + long-press sheet),
// zz-fix.js, core/zz-ix.js (long-press lift menu, menus that grow from their button) and core/zz-bg.js
// (the page tint follows the selected server).

// MARK: - Page

struct ChannelRoot: View {
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @ObservedObject private var store = L01ChanStore.shared
    @State private var lift: L01ChanLift?
    @State private var serverQuery = ""
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var dmQuery = ""
    @State private var openRow: String?
    @State private var switches = 0
    @State private var lifts = 0
    @State private var folds = 0

    private var selection: String { session.channelServer }

    var body: some View {
        ZStack(alignment: .topLeading) {
            ambient
            Group {
                if state == "signed-out" {
                    L01ChanStateBox(
                        symbol: "person.fill",
                        title: CheinCopy(zh: "登录后查看", en: "Sign in to view"),
                        detail: CheinCopy(zh: "登录后查看俱乐部服务器、频道和消息", en: "Sign in to see your club servers, channels and messages"),
                        actionTitle: CheinCopy(zh: "登录", en: "Sign in")
                    ) { session.open("login") }
                    .padding(.top, CheinSpace.rowHeight)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                } else if state == "loading" {
                    loading
                } else {
                    VStack(spacing: 0) {
                        if session.channelFromClub { backBar }
                        HStack(alignment: .top, spacing: 0) {
                            rail
                            panelHost
                        }
                    }
                }
            }
            if let lift {
                L01ChanLiftLayer(lift: lift) { self.lift = nil }
                    .zIndex(10)
                    .transition(.opacity)
            }
        }
        .coordinateSpace(name: L01ChanSpace.name)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .animation(reduce ? nil : CheinMotion.glass, value: lift?.id)
        .cheinHaptic(.selection, trigger: switches)
        .cheinHaptic(.medium, trigger: lifts)
        .cheinHaptic(.selection, trigger: folds)
        .onAppear {
            // The panels scroll inside the page (proto: .dc-panel overflow), so the dock and the inline title stay put.
            session.updateScroll(0)
        }
    }

    // MARK: ambient (zz-bg.js: the page tint follows the selected server's banner)

    @ViewBuilder
    private var ambient: some View {
        if selection == "dm" && state != "signed-out" && state != "loading" {
            CheinAmbientGround()
        } else if state == "signed-out" || state == "loading" {
            LinearGradient(
                colors: [CheinColor.accent.opacity(0.34), CheinColor.accent.opacity(0.08), CheinColor.ground.opacity(0)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .transition(.opacity)
        } else {
            // zz-bg.js hookChannel: the page's blurred photo backdrop follows the selected server's banner.
            ZStack {
                L01TplAmbient(tint: L01ChanLook.tint(selection), picture: L01Pictures.cServerBanner(selection))
                    .id(selection)
                    .transition(.opacity)
            }
            .animation(reduce ? nil : CheinMotion.sheet, value: selection)
        }
    }

    // MARK: back bar (owner 12-12: channel opened from a club has a way back)

    private var backBar: some View {
        HStack {
            Button { session.open("clubs") } label: {
                HStack(spacing: 2) {
                    Image(systemName: "chevron.left")
                        .font(.chein(.body, weight: .semibold))
                    L01Text(CheinCopy(zh: "俱乐部", en: "Club"))
                        .font(.chein(.body, weight: .medium))
                }
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.horizontal, CheinRadius.xs)
                .frame(minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
            }
            .buttonStyle(L01PressStyle(scale: 0.94))
            .accessibilityLabel(Text(CheinCopy(zh: "返回俱乐部", en: "Back to club").text(lang)))
            Spacer()
        }
        .padding(.horizontal, CheinRadius.xs)
    }

    // MARK: loading (discord.js inner(): 5 rail squares, banner block, 6 bars)

    private var loading: some View {
        HStack(alignment: .top, spacing: 0) {
            VStack(spacing: CheinRadius.xs) {
                ForEach(0..<5, id: \.self) { _ in
                    CheinRadius.continuous(CheinRadius.card)
                        .fill(CheinColor.surface)
                        .frame(width: L01ChanMetric.icon, height: L01ChanMetric.icon)
                }
            }
            .padding(.vertical, CheinRadius.xs)
            .frame(width: L01ChanMetric.rail)
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                Rectangle()
                    .fill(CheinColor.surface)
                    .frame(height: L01ChanMetric.banner)
                GeometryReader { geo in
                    VStack(alignment: .leading, spacing: CheinRadius.s) {
                        ForEach([0.6, 0.8, 0.7, 0.5, 0.75, 0.65], id: \.self) { width in
                            CheinRadius.continuous(CheinRadius.xs)
                                .fill(CheinColor.surface)
                                .frame(width: geo.size.width * width, height: 18)
                        }
                    }
                }
                .padding(.horizontal, CheinRadius.s)
                .padding(.top, CheinRadius.xs)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(CheinColor.surface.opacity(0.4))
            .clipShape(L01ChanPanelShape())
        }
        .modifier(L01ChanShimmer())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(CheinCopy(zh: "正在加载", en: "Loading").text(lang)))
    }

    // MARK: rail

    private var rail: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: CheinRadius.xs) {
                L01ChanRailButton(
                    content: .symbol("bubble.left.and.bubble.right.fill"),
                    tint: CheinColor.secondaryFill,
                    selected: selection == "dm",
                    unread: dmUnread > 0,
                    badge: dmUnread,
                    muted: false,
                    label: dmUnread > 0
                        ? CheinCopy(zh: "消息，\(dmUnread) 条未读", en: "Messages, \(dmUnread) unread")
                        : CheinCopy(zh: "消息", en: "Messages"),
                    dm: true
                ) { select("dm") }
                Capsule()
                    .fill(CheinColor.secondaryFill)
                    .frame(width: 32, height: 2)
                    .padding(.vertical, 2)
                if state != "empty" {
                    ForEach(session.visibleServers) { server in
                        let sums = totals(server)
                        let muted = session.mutedServers.contains(server.id)
                        L01ChanRailButton(
                            content: L01Pictures.cServerIcon(server.id).map { L01ChanRailButton.Face.picture($0) } ?? .mark(server.mark),
                            tint: L01ChanLook.tint(server.id),
                            selected: selection == server.id,
                            unread: sums.unread > 0,
                            badge: sums.mention,
                            muted: muted,
                            label: railLabel(server, sums),
                            dm: false
                        ) { select(server.id) }
                        .transition(.scale(scale: 0.6).combined(with: .opacity))
                    }
                }
                L01ChanRailButton(
                    content: .symbol("plus"),
                    tint: CheinColor.surface,
                    selected: false,
                    unread: false,
                    badge: 0,
                    muted: false,
                    label: CheinCopy(zh: "创建或加入服务器", en: "Create or join a server"),
                    dm: false,
                    action: true
                ) { session.open("dc-server-create") }
                L01ChanRailButton(
                    content: .symbol("safari"),
                    tint: CheinColor.surface,
                    selected: false,
                    unread: false,
                    badge: 0,
                    muted: false,
                    label: CheinCopy(zh: "发现俱乐部", en: "Discover clubs"),
                    dm: false,
                    action: true
                ) { session.open("clubs") }
            }
            .padding(.top, CheinRadius.xs)
            .padding(.bottom, CheinSpace.rowHeight * 2)
            .animation(reduce ? nil : CheinMotion.pop, value: session.leftServers)
        }
        .frame(width: L01ChanMetric.rail)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(CheinCopy(zh: "服务器", en: "Server").text(lang)))
    }

    private func railLabel(_ server: L01Fixtures.Server, _ totals: (unread: Int, mention: Int)) -> CheinCopy {
        if totals.mention > 0 {
            return CheinCopy(zh: "\(server.name.zh)，\(totals.mention) 条提及", en: "\(server.name.en), \(totals.mention) mentions")
        }
        if totals.unread > 0 {
            return CheinCopy(zh: "\(server.name.zh)，有未读", en: "\(server.name.en), Unread")
        }
        return server.name
    }

    private func select(_ id: String) {
        if state == "empty" && id != "dm" { return }
        guard id != selection else { return }
        switches += 1
        openRow = nil
        withAnimation(reduce ? nil : CheinMotion.push) {
            session.channelServer = id
        }
    }

    // MARK: totals (discord.js CH.serverTotals; a muted server drops out of unread but keeps @ badges)

    private func roomUnread(_ room: L01Fixtures.Room) -> Bool {
        room.kind != "voice" && room.unread > 0 && !session.readRooms.contains(room.id) && !session.mutedRooms.contains(room.id)
    }

    private func roomMention(_ room: L01Fixtures.Room) -> Int {
        session.readRooms.contains(room.id) ? 0 : room.mention
    }

    private func totals(_ server: L01Fixtures.Server) -> (unread: Int, mention: Int) {
        let rooms = server.groups.flatMap(\.rooms)
        let unread = session.mutedServers.contains(server.id) ? 0 : rooms.filter { roomUnread($0) }.reduce(0) { $0 + $1.unread }
        let mention = rooms.reduce(0) { $0 + roomMention($1) }
        return (unread, mention)
    }

    /// zz-messages.js: the rail badge counts every unread thing in 消息 (DMs that aren't muted, notices, pending invites).
    private var dmUnread: Int {
        L01ChanFeed.items.reduce(0) { total, item in
            guard !session.hiddenInbox.contains(item.id) else { return total }
            switch item.kind {
            case .conv:
                return total + (isMuted(item) ? 0 : unreadCount(item))
            case .note:
                return total + unreadCount(item)
            case .invite:
                return total + (status(item) == .wait ? 1 : 0)
            default:
                return total
            }
        }
    }

    // MARK: panel

    private var panelHost: some View {
        ZStack(alignment: .top) {
            panel
                .id(state == "empty" && selection != "dm" ? "empty" : selection)
                .transition(reduce
                    ? .opacity
                    : .asymmetric(insertion: .offset(x: 14).combined(with: .opacity), removal: .opacity))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(alignment: .top) {
            ZStack {
                Rectangle().fill(.ultraThinMaterial)
                CheinColor.surface.opacity(0.56)
            }
            .clipShape(L01ChanPanelShape())
            .overlay(L01ChanPanelShape().stroke(CheinColor.secondaryFill, lineWidth: 0.5))
            .ignoresSafeArea(edges: .bottom)
        }
        .clipShape(L01ChanPanelShape())
    }

    @ViewBuilder
    private var panel: some View {
        if state == "empty" && selection != "dm" {
            emptyServers
        } else if selection == "dm" || session.server(id: selection) == nil {
            messages
        } else if let server = session.server(id: selection) {
            serverPanel(server)
        }
    }

    private var emptyServers: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                L01ChanStateBox(
                    symbol: "person.2.fill",
                    title: CheinCopy(zh: "还没有加入任何服务器", en: "You haven't joined any server yet"),
                    detail: CheinCopy(zh: "每个俱乐部都是一个服务器，加入后频道会出现在左侧", en: "Every club is a server. After joining, its channels appear on the left"),
                    actionTitle: CheinCopy(zh: "去发现俱乐部", en: "Discover clubs")
                ) { session.open("clubs") }
                L01ChanPill(title: CheinCopy(zh: "创建频道", en: "Create channel"), symbol: "plus", primary: false) {
                    session.open("channel-create")
                }
                .padding(.horizontal, CheinSpace.side)
            }
            .padding(.bottom, CheinSpace.rowHeight * 2)
        }
    }

    // MARK: server panel

    private func serverPanel(_ server: L01Fixtures.Server) -> some View {
        let query = serverQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        let groups = server.groups.filter { group in
            query.isEmpty || group.rooms.contains { $0.kind != "voice" && matches($0, query) }
        }
        return ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                banner(server)
                headerButtons(server)
                if let boost = server.boost { boostBar(server, boost) }
                if state == "offline" {
                    L01ChanBanner(text: CheinCopy(zh: "网络未连接，显示的是缓存内容", en: "No connection; showing cached content"))
                        .padding(.horizontal, CheinRadius.s)
                        .padding(.top, CheinRadius.s)
                }
                HStack(spacing: CheinRadius.xs) {
                    L01ChanSearch(placeholder: CheinCopy(zh: "搜索频道", en: "Search channels"), text: $serverQuery)
                    L01ChanGlassButton(symbol: "plus", label: CheinCopy(zh: "创建频道", en: "Create channel")) {
                        session.open("dc-channel-create")
                    }
                }
                .padding(.horizontal, CheinRadius.s)
                .padding(.top, CheinRadius.s)
                ForEach(groups) { group in
                    category(group, server: server, query: query)
                }
                if groups.isEmpty && !query.isEmpty {
                    L01ChanStateBox(
                        symbol: "magnifyingglass",
                        title: CheinCopy(zh: "没有找到频道", en: "No channels found"),
                        detail: CheinCopy(zh: "换个关键词试试", en: "Try another keyword")
                    )
                }
            }
            .padding(.bottom, CheinSpace.rowHeight * 2 + CheinSpace.sectionTop)
            .animation(reduce ? nil : CheinMotion.push, value: session.closedRooms)
            .animation(reduce ? nil : CheinMotion.push, value: query)
        }
        .scrollDismissesKeyboard(.immediately)
    }

    private func banner(_ server: L01Fixtures.Server) -> some View {
        let muted = session.mutedServers.contains(server.id)
        let tint = L01ChanLook.tint(server.id)
        return ZStack(alignment: .bottomLeading) {
            // `.dc-banner{background:center 30%/cover}` over the raised fill, then its ::before 5% → 72% scrim.
            tint.opacity(0.35)
            CheinPicture(L01Pictures.cServerBanner(server.id))
                .accessibilityHidden(true)
            LinearGradient(colors: [CheinColor.ground.opacity(0.05), CheinColor.ground.opacity(0.72)], startPoint: .top, endPoint: .bottom)
            HStack(alignment: .bottom, spacing: CheinRadius.xs) {
                Button { session.presentSheet(.server) } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            L01Text(server.name)
                                .font(.chein(.title3, weight: .bold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .multilineTextAlignment(.leading)
                            if muted {
                                Image(systemName: "bell.slash.fill")
                                    .font(.chein(.footnote, weight: .semibold))
                                    .foregroundStyle(CheinColor.textSecondary)
                                    .transition(.scale.combined(with: .opacity))
                            }
                            Image(systemName: "chevron.right")
                                .font(.chein(.caption, weight: .bold))
                                .foregroundStyle(CheinColor.textSecondary)
                        }
                        HStack(spacing: 6) {
                            Circle().fill(CheinColor.success).frame(width: CheinRadius.xs, height: CheinRadius.xs)
                            L01Text(CheinCopy(zh: "\(server.online) 在线 · \(server.members) 位成员", en: "\(server.online) online · \(server.members) members"))
                                .font(.chein(.caption))
                                .foregroundStyle(CheinColor.textSecondary)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L01PressStyle(scale: 0.97))
                .accessibilityLabel(Text(CheinCopy(zh: "服务器信息", en: "Server info").text(lang)))
                .accessibilityValue(Text(server.name.text(lang)))
                L01ChanAnchor { frame in
                    L01ChanGlassButton(symbol: "ellipsis", label: CheinCopy(zh: "服务器菜单", en: "Server menu")) {
                        present(L01ChanLift(frame: frame(), preview: nil, title: nil, items: serverMenu(server)))
                    }
                }
            }
            .padding(.leading, CheinSpace.side)
            .padding(.trailing, CheinRadius.s)
            .padding(.vertical, CheinRadius.s)
        }
        .frame(height: L01ChanMetric.banner)
        .clipped()
        .animation(reduce ? nil : CheinMotion.pop, value: muted)
    }

    private func headerButtons(_ server: L01Fixtures.Server) -> some View {
        HStack(spacing: 6) {
            L01ChanTile(symbol: "magnifyingglass", title: CheinCopy(zh: "搜索", en: "Search")) { session.open("dc-search") }
            L01ChanTile(symbol: "person.badge.plus", title: CheinCopy(zh: "邀请", en: "Invite")) { session.presentSheet(.invite) }
            L01ChanTile(symbol: "calendar", title: CheinCopy(zh: "活动", en: "Events")) { session.open("dc-events") }
            if server.hasClub {
                L01ChanTile(symbol: "person.2.fill", title: CheinCopy(zh: "俱乐部", en: "Club")) { session.open("club-detail") }
            } else {
                L01ChanTile(symbol: "bell", title: CheinCopy(zh: "通知", en: "Notifications")) { session.open("dc-notify") }
            }
        }
        .padding(.horizontal, CheinRadius.s)
        .padding(.top, CheinRadius.s)
    }

    private func boostBar(_ server: L01Fixtures.Server, _ boost: CheinCopy) -> some View {
        Button { session.open("dc-events") } label: {
            HStack(spacing: CheinRadius.xs) {
                Image(systemName: "bolt.fill")
                    .font(.chein(.caption, weight: .bold))
                    .foregroundStyle(L01ChanLook.boostPink)
                L01Text(boost)
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
                    .layoutPriority(1)
                L01ChanProgress(fraction: 0.68)
            }
            .padding(.horizontal, CheinRadius.s)
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
            .background(
                LinearGradient(colors: [L01ChanLook.boostPink.opacity(0.16), CheinColor.accent.opacity(0.14)], startPoint: .leading, endPoint: .trailing),
                in: CheinRadius.continuous(CheinRadius.s)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(L01PressStyle(scale: 0.97))
        .padding(.horizontal, CheinRadius.s)
        .padding(.top, 10)
    }

    private func matches(_ room: L01Fixtures.Room, _ query: String) -> Bool {
        room.name.zh.localizedCaseInsensitiveContains(query) || room.name.en.localizedCaseInsensitiveContains(query)
    }

    private func category(_ group: L01Fixtures.RoomGroup, server: L01Fixtures.Server, query: String) -> some View {
        let closed = session.closedRooms.contains(group.id) && query.isEmpty
        let rooms = group.rooms.filter { room in
            if !query.isEmpty { return room.kind == "voice" || matches(room, query) }
            if closed { return roomUnread(room) || roomMention(room) > 0 || (room.kind == "voice" && !room.speaking.isEmpty) }
            return true
        }
        return VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 0) {
                Button {
                    folds += 1
                    withAnimation(reduce ? nil : CheinMotion.push) {
                        if session.closedRooms.contains(group.id) {
                            session.closedRooms.remove(group.id)
                        } else {
                            session.closedRooms.insert(group.id)
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.down")
                            .font(.chein(.caption, weight: .bold))
                            .rotationEffect(.degrees(closed ? -90 : 0))
                        L01Text(group.title)
                            .font(.chein(.caption, weight: .bold))
                            .tracking(0.6)
                        Spacer(minLength: 0)
                    }
                    .foregroundStyle(CheinColor.textSecondary)
                    .padding(.leading, CheinRadius.s)
                    // `.dc-cath`: 4 pt padding around a 12 px label (the tap area stays full width).
                    .frame(maxWidth: .infinity, minHeight: CheinRadius.l, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L01PressStyle(scale: 0.98))
                .accessibilityValue(Text(closed
                    ? CheinCopy(zh: "已收起", en: "Collapsed").text(lang)
                    : CheinCopy(zh: "已展开", en: "Expanded").text(lang)))
                L01IconButton(
                    system: "plus",
                    label: CheinCopy(zh: "在\(group.title.zh)中创建频道", en: "Create channel in \(group.title.en)")
                ) { session.open("dc-channel-create") }
                .foregroundStyle(CheinColor.textSecondary)
                .scaleEffect(0.8)
                .padding(.vertical, -CheinRadius.xs)
                .padding(.trailing, CheinRadius.xs / 2)
            }
            ForEach(rooms) { room in
                roomRow(room, closed: closed)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(.top, CheinRadius.s)
    }

    @ViewBuilder
    private func roomRow(_ room: L01Fixtures.Room, closed: Bool) -> some View {
        if room.kind == "voice" {
            voiceRow(room, closed: closed)
        } else {
            L01ChanAnchor { frame in
                L01ChanRoomButton(
                    onTap: { openRoom(room) },
                    onHold: {
                        present(L01ChanLift(
                            frame: frame(),
                            preview: AnyView(roomLabel(room).padding(.horizontal, CheinRadius.xs)),
                            title: nil,
                            items: roomMenu(room)
                        ))
                    }
                ) {
                    roomLabel(room)
                }
            }
            .padding(.horizontal, CheinRadius.xs)
            .accessibilityAction(named: Text(CheinCopy(zh: "更多操作", en: "More actions").text(lang))) {
                present(L01ChanLift(frame: .zero, preview: nil, title: room.name, items: roomMenu(room)))
            }
        }
    }

    private func roomLabel(_ room: L01Fixtures.Room) -> some View {
        let unread = roomUnread(room)
        let mention = roomMention(room)
        let symbol = room.kind == "announce" ? "megaphone.fill" : "number"
        return HStack(spacing: CheinRadius.xs) {
            Image(systemName: symbol)
                .font(.chein(.body, weight: .medium))
                .frame(width: 22)
                .opacity(unread ? 1 : 0.75)
            L01Text(room.name)
                .font(.chein(.subhead, weight: unread ? .semibold : .medium))
                .frame(maxWidth: .infinity, alignment: .leading)
            if room.kind == "announce" {
                Image(systemName: "lock.fill")
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
            }
            if session.mutedRooms.contains(room.id) {
                Image(systemName: "bell.slash")
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            if mention > 0 {
                L01ChanCount(value: mention, muted: false)
                    .accessibilityLabel(Text(CheinCopy(zh: "\(mention) 条提及", en: "\(mention) mentions").text(lang)))
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .foregroundStyle(unread || mention > 0 ? CheinColor.textPrimary : CheinColor.textSecondary)
        .padding(.horizontal, 10)
        .padding(.vertical, CheinRadius.xs)
        .frame(minHeight: CheinSpace.side * 2 + 3)
        .overlay(alignment: .leading) {
            Capsule()
                .fill(CheinColor.textPrimary)
                .frame(width: 4, height: unread ? 8 : 0)
                .offset(x: -CheinRadius.xs)
                .animation(reduce ? nil : CheinMotion.pop, value: unread)
        }
    }

    private func voiceRow(_ room: L01Fixtures.Room, closed: Bool) -> some View {
        let live = !room.speaking.isEmpty
        return VStack(alignment: .leading, spacing: 6) {
            Button { askVoice(room) } label: {
                HStack(spacing: CheinRadius.xs) {
                    Image(systemName: "speaker.wave.2.fill")
                        .font(.chein(.body, weight: .medium))
                        .frame(width: 22)
                        .opacity(live ? 1 : 0.75)
                    L01Text(room.name)
                        .font(.chein(.subhead, weight: live ? .semibold : .medium))
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if live {
                        L01Text(CheinCopy(zh: "\(room.speaking.count) 人", en: "\(room.speaking.count) in voice"))
                            .font(.chein(.caption, weight: .medium))
                            .foregroundStyle(CheinColor.textSecondary)
                    }
                }
                .foregroundStyle(live ? CheinColor.textPrimary : CheinColor.textSecondary)
                .padding(.horizontal, 10)
                .padding(.vertical, CheinRadius.xs)
                .frame(minHeight: CheinSpace.side * 2 + 3)
                .contentShape(Rectangle())
            }
            .buttonStyle(L01ChanRowStyle())
            .accessibilityHint(Text(CheinCopy(zh: "加入语音", en: "Join voice").text(lang)))
            if live && !closed {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(Array(room.speaking.enumerated()), id: \.offset) { index, who in
                        HStack(spacing: CheinRadius.xs) {
                            L01ChanAvatar(glyph: L01ChanLook.glyph(who), tint: L01ChanLook.personTint(who), size: 24)
                            L01Text(who)
                                .font(.chein(.footnote))
                                .foregroundStyle(CheinColor.textSecondary)
                            if index == 0 {
                                L01ChanSpeaking()
                            }
                        }
                    }
                }
                .padding(.leading, 46)
                .padding(.trailing, CheinSpace.side)
                .padding(.bottom, 6)
                .transition(.opacity)
            }
        }
        .padding(.horizontal, CheinRadius.xs)
    }

    private func openRoom(_ room: L01Fixtures.Room) {
        session.readRooms.insert(room.id)
        session.open("channel-chat")
    }

    private func askVoice(_ room: L01Fixtures.Room) {
        let names = room.speaking
        let message = names.isEmpty
            ? CheinCopy(zh: "现在没有人，开个头吧", en: "No one’s here yet. Start it off")
            : CheinCopy(
                zh: names.map(\.zh).joined(separator: "、") + " 正在语音中",
                en: names.map(\.en).joined(separator: ", ") + " in voice chat"
            )
        session.askConfirm(L01Ask(
            title: CheinCopy(zh: "加入「\(room.name.zh)」？", en: "Join “\(room.name.en)”?"),
            message: message,
            confirm: CheinCopy(zh: "加入语音", en: "Join voice"),
            action: { session.toast(CheinCopy(zh: "已加入语音频道 · 麦克风已静音", en: "Joined voice channel · Mic muted")) }
        ))
    }

    /// zz-ix.js menuFor(.dc-ch).
    private func roomMenu(_ room: L01Fixtures.Room) -> [L01ChanLiftItem] {
        [
            L01ChanLiftItem(title: CheinCopy(zh: "标为已读", en: "Mark as read"), symbol: "checkmark") {
                withAnimation(reduce ? nil : CheinMotion.pop) { _ = session.readRooms.insert(room.id) }
                session.toast(CheinCopy(zh: "已标为已读", en: "Marked as read"))
            },
            L01ChanLiftItem(title: CheinCopy(zh: "静音频道", en: "Mute channel"), symbol: "bell.slash") {
                withAnimation(reduce ? nil : CheinMotion.pop) { _ = session.mutedRooms.insert(room.id) }
                session.toast(CheinCopy(zh: "已静音，@提及仍会提醒", en: "Muted. @mentions still notify you"))
            },
            L01ChanLiftItem(title: CheinCopy(zh: "复制链接", en: "Copy link"), symbol: "doc.on.doc") {
                session.toast(CheinCopy(zh: "已复制链接", en: "Link copied"))
            },
            L01ChanLiftItem(title: CheinCopy(zh: "频道设置", en: "Channel settings"), symbol: "gearshape") {
                session.open("channel-info")
            }
        ]
    }

    /// discord.js serverPanel() menu.
    private func serverMenu(_ server: L01Fixtures.Server) -> [L01ChanLiftItem] {
        let muted = session.mutedServers.contains(server.id)
        var items: [L01ChanLiftItem] = []
        if server.hasClub {
            items.append(L01ChanLiftItem(title: CheinCopy(zh: "查看俱乐部主页", en: "View club page")) { session.open("club-detail") })
        }
        items += [
            L01ChanLiftItem(title: CheinCopy(zh: "创建频道", en: "Create channel")) { session.open("dc-channel-create") },
            L01ChanLiftItem(title: CheinCopy(zh: "创建分类", en: "Create category")) { session.open("dc-category-create") },
            L01ChanLiftItem(title: CheinCopy(zh: "活动与日历", en: "Events and calendar")) { session.open("dc-events") },
            L01ChanLiftItem(title: CheinCopy(zh: "邀请好友", en: "Invite friends")) { session.presentSheet(.invite) },
            L01ChanLiftItem(title: muted ? CheinCopy(zh: "恢复通知", en: "Restore notifications") : CheinCopy(zh: "服务器免打扰", en: "Server Do Not Disturb")) {
                withAnimation(reduce ? nil : CheinMotion.pop) { session.toggleServerMute(server.id) }
            },
            L01ChanLiftItem(title: CheinCopy(zh: "全部标为已读", en: "Mark all as read")) {
                withAnimation(reduce ? nil : CheinMotion.pop) { session.markServerRead(server.id) }
            },
            L01ChanLiftItem(title: CheinCopy(zh: "服务器设置", en: "Server settings")) { session.open("channel-info") },
            L01ChanLiftItem(title: CheinCopy(zh: "通知中心", en: "Notification center")) { session.open("dc-notify") },
            L01ChanLiftItem(title: CheinCopy(zh: "退出服务器", en: "Leave server"), destructive: true) {
                session.askConfirm(L01Ask(
                    title: CheinCopy(zh: "退出「\(server.name.zh)」？", en: "Leave “\(server.name.en)”?"),
                    message: CheinCopy(zh: "退出后不会再收到这个服务器的消息，可以随时重新加入。", en: "After leaving, you won't get messages from this server. You can rejoin anytime."),
                    confirm: CheinCopy(zh: "退出", en: "Leave"),
                    destructive: true,
                    action: {
                        withAnimation(reduce ? nil : CheinMotion.pop) { session.leaveServer(server.id) }
                    }
                ))
            }
        ]
        return items
    }

    private func present(_ next: L01ChanLift) {
        if next.preview != nil { lifts += 1 }
        openRow = nil
        lift = next
    }

    // MARK: messages (zz-messages.js DC.msgPanel)

    private var messages: some View {
        let query = dmQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        let all = L01ChanFeed.items.filter { !session.hiddenInbox.contains($0.id) }
        let rows = all.filter { item in
            guard !query.isEmpty else { return true }
            let haystack = [item.title.zh, item.title.en, item.body.zh, item.body.en].joined(separator: " ")
            return haystack.localizedCaseInsensitiveContains(query)
        }
        let header = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.xs))
            : AnyLayout(HStackLayout(spacing: CheinRadius.xs))
        return ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                header {
                    L01Text(CheinCopy(zh: "消息", en: "Messages"))
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    if !typeSize.isAccessibilitySize { Spacer(minLength: CheinRadius.xs) }
                    HStack(spacing: CheinRadius.xs) {
                        L01ChanGlassButton(symbol: "pencil", label: CheinCopy(zh: "新消息", en: "New messages")) {
                            session.open("im-new")
                        }
                        L01ChanAnchor { frame in
                            L01ChanGlassButton(symbol: "ellipsis", label: CheinCopy(zh: "更多", en: "More")) {
                                present(L01ChanLift(frame: frame(), preview: nil, title: nil, items: messagesMore))
                            }
                        }
                    }
                    .dynamicTypeSize(typeSize.isAccessibilitySize ? .xLarge : typeSize)
                }
                .padding(.leading, CheinSpace.side)
                .padding(.trailing, CheinRadius.s)
                .padding(.top, CheinRadius.s)
                .padding(.bottom, 2)
                if state == "offline" {
                    L01ChanBanner(text: CheinCopy(zh: "网络未连接，显示的是缓存内容", en: "No connection; showing cached content"))
                        .padding(.horizontal, CheinRadius.s)
                        .padding(.top, CheinRadius.xs)
                }
                L01ChanSearch(placeholder: CheinCopy(zh: "搜索消息、通知和联系人", en: "Search messages, notifications and people"), text: $dmQuery)
                    .padding(.horizontal, CheinRadius.s)
                    .padding(.top, CheinRadius.xs)
                    .padding(.bottom, 6)
                if all.isEmpty {
                    L01ChanStateBox(
                        symbol: "bubble.left.and.bubble.right",
                        title: CheinCopy(zh: "还没有消息", en: "No messages yet"),
                        detail: CheinCopy(zh: "私信、通知、互动和你发出的邀请都会出现在这里", en: "Direct messages, notifications, activity and invites you send all show up here")
                    )
                } else if rows.isEmpty {
                    L01ChanStateBox(
                        symbol: "magnifyingglass",
                        title: CheinCopy(zh: "没有找到相关消息", en: "No matching messages found"),
                        detail: CheinCopy(zh: "换个关键词试试", en: "Try another keyword")
                    )
                } else {
                    VStack(spacing: 2) {
                        ForEach(Array(rows.enumerated()), id: \.element.id) { index, item in
                            L01ChanEntrance(delay: Double(min(index, 8)) * 0.028) {
                                L01ChanSwipeRow(
                                    id: item.id,
                                    acts: swipeActs(item),
                                    openRow: $openRow,
                                    onTap: { openItem(item) },
                                    onHold: { session.menu = holdMenu(item) }
                                ) {
                                    messageRow(item)
                                }
                            }
                            .transition(.asymmetric(insertion: .opacity, removal: .opacity.combined(with: .move(edge: .leading))))
                        }
                    }
                    .padding(.horizontal, CheinRadius.xs)
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel(Text(CheinCopy(zh: "消息", en: "Messages").text(lang)))
                    L01Text(CheinCopy(zh: "左滑一行可标已读、免打扰或删除，长按查看更多操作", en: "Swipe a row left to mark read, mute or delete. Long-press for more."))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textSecondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.vertical, 18)
                }
            }
            .padding(.bottom, CheinSpace.rowHeight * 2 + CheinSpace.sectionTop)
            .animation(reduce ? nil : CheinMotion.push, value: session.hiddenInbox)
        }
        .scrollDismissesKeyboard(.immediately)
    }

    private var messagesMore: [L01ChanLiftItem] {
        [
            L01ChanLiftItem(title: CheinCopy(zh: "全部标为已读", en: "Mark all as read")) {
                withAnimation(reduce ? nil : CheinMotion.pop) {
                    session.readInbox.formUnion(L01ChanFeed.items.filter { $0.kind == .conv || $0.kind == .note }.map(\.id))
                }
                session.toast(CheinCopy(zh: "已全部标为已读", en: "All marked as read"))
            },
            L01ChanLiftItem(title: CheinCopy(zh: "消息通知设置", en: "Message notification settings")) { session.open("notify-settings") },
            L01ChanLiftItem(title: CheinCopy(zh: "私信与帖文隐私", en: "DM and post privacy")) { session.open("social-privacy") },
            L01ChanLiftItem(title: CheinCopy(zh: "黑名单", en: "Blocked")) { session.open("blocked-users") },
            L01ChanLiftItem(title: CheinCopy(zh: "我的举报", en: "My reports")) { session.open("report-list") }
        ]
    }

    // MARK: message state

    private func unreadCount(_ item: L01ChanItem) -> Int {
        session.readInbox.contains(item.id) ? 0 : item.unread
    }

    private func isMuted(_ item: L01ChanItem) -> Bool {
        guard item.kind == .conv else { return false }
        if session.unmutedDirects.contains(item.id) { return false }
        return item.startsMuted || session.mutedDirects.contains(item.id)
    }

    private func status(_ item: L01ChanItem) -> L01ChanStatus? {
        store.statuses[item.id] ?? item.status
    }

    private func messageRow(_ item: L01ChanItem) -> some View {
        let count = unreadCount(item)
        let muted = isMuted(item)
        let current = status(item)
        let stacked = AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
        let heading = typeSize.isAccessibilitySize ? stacked : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 6))
        let detail = typeSize.isAccessibilitySize ? stacked : AnyLayout(HStackLayout(alignment: .center, spacing: CheinRadius.xs))
        return HStack(alignment: typeSize.isAccessibilitySize ? .top : .center, spacing: 11) {
            ZStack(alignment: .bottomTrailing) {
                if let symbol = item.symbol {
                    Image(systemName: symbol)
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .background(item.tint, in: Circle())
                } else if let picture = item.picture {
                    CheinPicture(picture)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .clipShape(Circle())
                } else {
                    L01ChanAvatar(glyph: item.glyph, tint: item.tint, size: CheinHit.minimum)
                }
                if let badge = item.badge {
                    Image(systemName: badge)
                        .font(.chein(.caption, weight: .bold))
                        .imageScale(.small)
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: 20, height: 20)
                        .background(item.badgeTint, in: Circle())
                        .overlay(Circle().stroke(CheinColor.surface, lineWidth: 2.5))
                        .offset(x: 3, y: 3)
                }
            }
            .dynamicTypeSize(typeSize.isAccessibilitySize ? .xLarge : typeSize)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                heading {
                    Text(item.title.text(lang))
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                        .fixedSize(horizontal: false, vertical: true)
                    if let tag = item.tag {
                        L01ChanTag(title: tag, symbol: item.kind == .sent || item.kind == .outvite ? "paperplane.fill" : nil, tone: .neutral)
                    }
                    if muted {
                        Image(systemName: "bell.slash.fill")
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textTertiary)
                            .accessibilityLabel(Text(CheinCopy(zh: "已开启免打扰", en: "Do Not Disturb on").text(lang)))
                    }
                    if !typeSize.isAccessibilitySize { Spacer(minLength: 4) }
                    Text(item.time.text(lang))
                        .font(.chein(.caption).monospacedDigit())
                        .foregroundStyle(CheinColor.textTertiary)
                        .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: true)
                }
                detail {
                    Text(item.body.text(lang))
                        .font(.chein(.footnote))
                        .lineSpacing(1.5)
                        .foregroundStyle(count > 0 ? CheinColor.textSecondary : CheinColor.textTertiary)
                        .lineLimit(2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    trailing(item, count: count, muted: muted, status: current)
                }
            }
        }
        .padding(.horizontal, CheinRadius.xs)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func trailing(_ item: L01ChanItem, count: Int, muted: Bool, status: L01ChanStatus?) -> some View {
        switch item.kind {
        case .conv:
            if count > 0 {
                L01ChanCount(value: count, muted: muted)
                    .transition(.scale.combined(with: .opacity))
            }
        case .note:
            if count > 0 {
                Circle()
                    .fill(CheinColor.accent)
                    .frame(width: 10, height: 10)
                    .accessibilityLabel(Text(CheinCopy(zh: "未读", en: "Unread").text(lang)))
                    .transition(.scale.combined(with: .opacity))
            }
        default:
            if let status {
                L01ChanStatusChip(status: status)
                    .transition(.scale.combined(with: .opacity))
            }
        }
    }

    // MARK: message actions

    private func swipeActs(_ item: L01ChanItem) -> [L01ChanAct] {
        let readAct = L01ChanAct(title: CheinCopy(zh: "标已读", en: "Mark read"), symbol: "checkmark", fill: CheinColor.accent) { markRead(item) }
        let deleteAct = L01ChanAct(title: CheinCopy(zh: "删除", en: "Delete"), symbol: "trash.fill", fill: CheinColor.destructive, deletes: true) { delete(item) }
        switch item.kind {
        case .conv:
            let muted = isMuted(item)
            let muteAct = L01ChanAct(
                title: muted ? CheinCopy(zh: "恢复提醒", en: "Restore reminders") : CheinCopy(zh: "免打扰", en: "Do not disturb"),
                symbol: muted ? "bell.fill" : "bell.slash.fill",
                fill: CheinColor.accent.opacity(0.55)
            ) { toggleMute(item) }
            return [readAct, muteAct, deleteAct]
        case .note:
            return [readAct, deleteAct]
        case .invite:
            if status(item) == .wait {
                return [
                    L01ChanAct(title: CheinCopy(zh: "拒绝", en: "Decline"), symbol: "xmark", fill: CheinColor.secondaryFill) { answer(item, ok: false) },
                    L01ChanAct(title: CheinCopy(zh: "接受", en: "Accept"), symbol: "checkmark", fill: CheinColor.accent) { answer(item, ok: true) }
                ]
            }
            return [deleteAct]
        case .outvite:
            return [deleteAct]
        case .sent:
            var acts: [L01ChanAct] = []
            if status(item) == .pending {
                acts.append(L01ChanAct(title: CheinCopy(zh: "撤回", en: "Withdraw"), symbol: "arrow.uturn.backward", fill: CheinColor.accent.opacity(0.55)) { recall(item) })
            }
            if status(item) == .failed {
                acts.append(L01ChanAct(title: CheinCopy(zh: "重发", en: "Resend"), symbol: "arrow.clockwise", fill: CheinColor.accent) { resend(item) })
            }
            acts.append(deleteAct)
            return acts
        }
    }

    private func openItem(_ item: L01ChanItem) {
        switch item.kind {
        case .conv:
            markReadQuietly(item)
            session.open("im-chat")
        case .note:
            markReadQuietly(item)
            let page = item.page
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { session.open(page) }
        case .invite, .outvite:
            session.presentSheet(.collab)
        case .sent:
            let current = status(item)
            if current == .failed {
                session.menu = L01Menu(
                    title: CheinCopy(zh: "这条消息没有发送成功", en: "This message wasn't sent"),
                    items: [
                        L01MenuItem(title: CheinCopy(zh: "重新发送", en: "Resend")) { resend(item) },
                        L01MenuItem(title: CheinCopy(zh: "打开会话", en: "Open conversation")) { session.open("im-chat") },
                        L01MenuItem(title: CheinCopy(zh: "删除", en: "Delete"), destructive: true) { delete(item) }
                    ]
                )
            } else if item.id == "s2" {
                if current == .pending {
                    session.menu = L01Menu(
                        title: CheinCopy(zh: "服务器邀请 · 外滩夜行俱乐部", en: "Server invite · Bund Night Walk Club"),
                        message: CheinCopy(zh: "林野还没有接受，邀请 48 小时内有效。", en: "Lin Ye hasn't accepted yet. The invite is valid for 48 hours."),
                        items: [
                            L01MenuItem(title: CheinCopy(zh: "再提醒一次", en: "Remind again")) { session.toast(CheinCopy(zh: "已再次提醒", en: "Reminder sent again")) },
                            L01MenuItem(title: CheinCopy(zh: "撤回邀请", en: "Withdraw invite"), destructive: true) { recall(item) }
                        ]
                    )
                } else {
                    session.menu = L01Menu(
                        title: CheinCopy(zh: "服务器邀请 · 外滩夜行俱乐部", en: "Server invite · Bund Night Walk Club"),
                        items: [L01MenuItem(title: CheinCopy(zh: "删除记录", en: "Delete record"), destructive: true) { delete(item) }]
                    )
                }
            } else {
                session.open(item.page)
            }
        }
    }

    /// zz-messages.js msgxMore: the long-press action sheet.
    private func holdMenu(_ item: L01ChanItem) -> L01Menu {
        var items: [L01MenuItem] = []
        func add(_ title: CheinCopy, destructive: Bool = false, _ run: @escaping () -> Void) {
            items.append(L01MenuItem(title: title, destructive: destructive, action: run))
        }
        switch item.kind {
        case .conv:
            add(CheinCopy(zh: "打开会话", en: "Open conversation")) { openItem(item) }
            add(CheinCopy(zh: "标为已读", en: "Mark as read")) { markRead(item) }
            add(isMuted(item) ? CheinCopy(zh: "恢复提醒", en: "Restore reminders") : CheinCopy(zh: "免打扰", en: "Do not disturb")) { toggleMute(item) }
            add(CheinCopy(zh: "删除会话", en: "Delete conversation"), destructive: true) { delete(item) }
        case .note:
            add(CheinCopy(zh: "查看", en: "View")) { openItem(item) }
            add(CheinCopy(zh: "标为已读", en: "Mark as read")) { markRead(item) }
            if item.badge != nil {
                add(CheinCopy(zh: "查看主页", en: "View profile")) { session.open("friend-profile") }
            }
            add(CheinCopy(zh: "删除", en: "Delete"), destructive: true) { delete(item) }
        case .invite:
            add(CheinCopy(zh: "查看邀请", en: "View invite")) { openItem(item) }
            if status(item) == .wait {
                add(CheinCopy(zh: "接受合作", en: "Accept collaboration")) { answer(item, ok: true) }
                add(CheinCopy(zh: "拒绝", en: "Decline"), destructive: true) { answer(item, ok: false) }
            } else {
                add(CheinCopy(zh: "删除", en: "Delete"), destructive: true) { delete(item) }
            }
        case .outvite:
            add(CheinCopy(zh: "查看邀请", en: "View invite")) { openItem(item) }
            add(CheinCopy(zh: "删除记录", en: "Delete record"), destructive: true) { delete(item) }
        case .sent:
            add(CheinCopy(zh: "查看", en: "View")) { openItem(item) }
            if status(item) == .pending {
                add(CheinCopy(zh: "撤回邀请", en: "Withdraw invite")) { recall(item) }
            }
            if status(item) == .failed {
                add(CheinCopy(zh: "重新发送", en: "Resend")) { resend(item) }
            }
            add(CheinCopy(zh: "删除记录", en: "Delete record"), destructive: true) { delete(item) }
        }
        return L01Menu(title: item.title, items: items)
    }

    private func markReadQuietly(_ item: L01ChanItem) {
        withAnimation(reduce ? nil : CheinMotion.pop) { _ = session.readInbox.insert(item.id) }
    }

    private func markRead(_ item: L01ChanItem) {
        markReadQuietly(item)
        session.toast(CheinCopy(zh: "已标为已读", en: "Marked as read"))
    }

    private func toggleMute(_ item: L01ChanItem) {
        let muted = isMuted(item)
        withAnimation(reduce ? nil : CheinMotion.pop) {
            if muted {
                session.mutedDirects.remove(item.id)
                session.unmutedDirects.insert(item.id)
            } else {
                session.unmutedDirects.remove(item.id)
                session.mutedDirects.insert(item.id)
            }
        }
        session.toast(muted
            ? CheinCopy(zh: "已关闭免打扰", en: "Do Not Disturb turned off")
            : CheinCopy(zh: "已开启免打扰", en: "Do Not Disturb on"))
    }

    /// A conversation asks first (its history is cleared); everything else leaves with 4 s of undo.
    private func delete(_ item: L01ChanItem) {
        if item.kind == .conv {
            session.askConfirm(L01Ask(
                title: CheinCopy(zh: "删除这个会话？", en: "Delete this conversation?"),
                message: CheinCopy(zh: "删除后聊天记录将从你的设备上清除，无法恢复。", en: "Chat history will be removed from your device and can't be recovered."),
                confirm: CheinCopy(zh: "删除", en: "Delete"),
                destructive: true,
                action: {
                    withAnimation(reduce ? nil : CheinMotion.push) { _ = session.hiddenInbox.insert(item.id) }
                    session.toast(CheinCopy(zh: "已删除", en: "Deleted"))
                }
            ))
            return
        }
        withAnimation(reduce ? nil : CheinMotion.push) { _ = session.hiddenInbox.insert(item.id) }
        let id = item.id
        session.offerUndo(CheinCopy(zh: "已删除", en: "Deleted")) {
            withAnimation(CheinMotion.push) { _ = session.hiddenInbox.remove(id) }
        }
    }

    private func answer(_ item: L01ChanItem, ok: Bool) {
        withAnimation(reduce ? nil : CheinMotion.pop) { store.statuses[item.id] = ok ? .accepted : .declined }
        session.toast(ok
            ? CheinCopy(zh: "已接受合作，主办方会收到通知", en: "Collaboration accepted. The host will be notified")
            : CheinCopy(zh: "已拒绝邀请", en: "Invite declined"))
    }

    private func recall(_ item: L01ChanItem) {
        withAnimation(reduce ? nil : CheinMotion.pop) { store.statuses[item.id] = .recalled }
        session.toast(CheinCopy(zh: "已撤回邀请", en: "Invite withdrawn"))
    }

    private func resend(_ item: L01ChanItem) {
        let id = item.id
        withAnimation(reduce ? nil : CheinMotion.pop) { store.statuses[id] = .sending }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
            withAnimation(CheinMotion.pop) { L01ChanStore.shared.statuses[id] = .delivered }
            session.toast(CheinCopy(zh: "已发送", en: "Sent"))
        }
    }
}

// MARK: - Store and data

/// Message row state that outlives the page (tab switches rebuild the page).
fileprivate final class L01ChanStore: ObservableObject {
    static let shared = L01ChanStore()
    @Published var statuses: [String: L01ChanStatus] = [:]
}

enum L01ChanSpace {
    static let name = "l01chan"
}

fileprivate enum L01ChanMetric {
    /// `.dc-rail` 72 pt, `.dc-sv .ic` 48 pt, `.dc-banner` 128 pt.
    static let rail: CGFloat = 72
    static let icon: CGFloat = 48
    static let banner: CGFloat = 128
    static let swipeWidth: CGFloat = 72
}

fileprivate enum L01ChanKind {
    case conv, note, invite, outvite, sent
}

fileprivate enum L01ChanStatus {
    case read, delivered, sending, recalled, pending, failed, wait, accepted, declined

    var title: CheinCopy {
        switch self {
        case .read: CheinCopy(zh: "已读", en: "Read")
        case .delivered: CheinCopy(zh: "已送达", en: "Delivered")
        case .sending: CheinCopy(zh: "发送中", en: "Sending")
        case .recalled: CheinCopy(zh: "已撤回", en: "Withdrawn")
        case .pending: CheinCopy(zh: "待接受", en: "Awaiting reply")
        case .failed: CheinCopy(zh: "发送失败", en: "Not sent")
        case .wait: CheinCopy(zh: "待确认", en: "Pending")
        case .accepted: CheinCopy(zh: "已接受", en: "Accepted")
        case .declined: CheinCopy(zh: "已拒绝", en: "Declined")
        }
    }

    var tone: L01ChanTone {
        switch self {
        case .pending, .wait: .wait
        case .failed, .declined: .no
        case .accepted: .ok
        default: .neutral
        }
    }
}

fileprivate enum L01ChanTone {
    case neutral, wait, ok, no

    var fill: Color {
        switch self {
        case .neutral: CheinColor.secondaryFill
        case .wait: CheinColor.warning.opacity(0.16)
        case .ok: CheinColor.success.opacity(0.16)
        case .no: CheinColor.destructive.opacity(0.16)
        }
    }

    var ink: Color {
        switch self {
        case .neutral: CheinColor.textSecondary
        case .wait: CheinColor.warning
        case .ok: CheinColor.success
        case .no: CheinColor.destructive
        }
    }
}

fileprivate struct L01ChanItem: Identifiable {
    let id: String
    let kind: L01ChanKind
    let title: CheinCopy
    let body: CheinCopy
    let time: CheinCopy
    var glyph: String = ""
    var tint: Color = CheinColor.secondaryFill
    var symbol: String? = nil
    var badge: String? = nil
    var badgeTint: Color = CheinColor.secondaryFill
    var tag: CheinCopy? = nil
    var unread: Int = 0
    var page: String = "im-chat"
    var startsMuted = false
    var status: L01ChanStatus? = nil
    /// The avatar photo when the person has one (`CH.people[k].avatar`, e.g. 城瘾Hub).
    var picture: String? = nil
}

/// Server and person looks. The prototype uses photos and hex tints; here every tint is a CheinColor token.
fileprivate enum L01ChanLook {
    /// `.dc-boost` pink (#FF73FA). Not in CheinDesign (frozen); kept lane-local and only used by the boost bar.
    static let boostPink = Color(red: 1, green: 115 / 255, blue: 250 / 255)

    static func tint(_ server: String) -> Color {
        switch server {
        case "c1": CheinColor.success
        case "c2": CheinColor.accent
        case "c3": CheinColor.sealInk.opacity(0.45) // prototype `color: '#7A3A3A'` (muted seal red on the dark rail)
        case "c4": CheinColor.warning
        default: CheinColor.accent
        }
    }

    static func glyph(_ who: CheinCopy) -> String {
        switch who.zh {
        case "群主·老陈": "陈"
        case "林野": "野"
        case "阿柚": "柚"
        case "小北": "北"
        case "墨墨": "墨"
        default: String(who.zh.suffix(1))
        }
    }

    static func personTint(_ who: CheinCopy) -> Color {
        switch who.zh {
        case "群主·老陈": CheinColor.warning
        case "林野": CheinColor.success
        case "阿柚": CheinColor.sealInk
        default: CheinColor.accent
        }
    }
}

/// zz-messages.js items(), newest first at the fixture clock (Fri 2026-12-11 21:30).
fileprivate enum L01ChanFeed {
    static let items: [L01ChanItem] = {
        let system = CheinCopy(zh: "系统", en: "System")
        let sent = CheinCopy(zh: "已发送", en: "Sent")
        let you = (glyph: "柚", tint: Color(red: 194 / 255, green: 24 / 255, blue: 91 / 255))
        let lin = (glyph: "野", tint: Color(red: 47 / 255, green: 94 / 255, blue: 58 / 255))
        let bei = (glyph: "北", tint: Color(red: 58 / 255, green: 76 / 255, blue: 122 / 255))
        let host = (glyph: "陈", tint: Color(red: 141 / 255, green: 90 / 255, blue: 43 / 255))
        return [
            L01ChanItem(id: "n1", kind: .note, title: CheinCopy(zh: "阿柚 赞了你的帖文", en: "A-You liked your post"), body: CheinCopy(zh: "外滩夜行：第三个线索在老码头", en: "Bund Night Walk: the third clue is at Old Dock"), time: CheinCopy(zh: "2 分钟前", en: "2 min ago"), glyph: you.glyph, tint: you.tint, badge: "heart.fill", badgeTint: CheinColor.destructive, unread: 1, page: "square"),
            L01ChanItem(id: "n2", kind: .note, title: CheinCopy(zh: "林野 评论了你的帖文", en: "Lin Ye commented on your post"), body: CheinCopy(zh: "「第三个线索我也找到了！老码头那家咖啡店门口。」", en: "“I found the third clue too! In front of the coffee shop at Old Dock.”"), time: CheinCopy(zh: "18 分钟前", en: "18 min ago"), glyph: lin.glyph, tint: lin.tint, badge: "bubble.left.fill", badgeTint: CheinColor.accent, unread: 1, page: "square"),
            L01ChanItem(id: "you", kind: .conv, title: CheinCopy(zh: "阿柚", en: "A-You"), body: CheinCopy(zh: "[位置] 四行仓库", en: "[Location] Sihang Warehouse"), time: CheinCopy(zh: "26 分钟前", en: "26 min ago"), glyph: you.glyph, tint: you.tint, unread: 2),
            L01ChanItem(id: "n9", kind: .note, title: CheinCopy(zh: "群主 在 #闲聊 提到了你", en: "The owner mentioned you in #chat"), body: CheinCopy(zh: "今晚 19:30 老码头集合 @探索者 记得带上次的通关卡", en: "Meet at Old Dock at 19:30 tonight @Explorer — bring last time's clear card"), time: CheinCopy(zh: "27 分钟前", en: "27 min ago"), glyph: host.glyph, tint: host.tint, badge: "at", badgeTint: CheinColor.accent, unread: 1, page: "channel-chat"),
            L01ChanItem(id: "s1", kind: .sent, title: CheinCopy(zh: "阿柚", en: "A-You"), body: CheinCopy(zh: "组队邀请 · 苏州河胶片计划 · 周六 14:00", en: "Team invite · Suzhou Creek Film Project · Sat 14:00"), time: CheinCopy(zh: "42 分钟前", en: "42 min ago"), glyph: you.glyph, tint: you.tint, badge: "paperplane.fill", badgeTint: CheinColor.secondaryFill, tag: sent, page: "im-chat", status: .read),
            L01ChanItem(id: "n3", kind: .note, title: CheinCopy(zh: "外滩夜行 明晚 19:30 开始", en: "Bund Night Walk starts tomorrow at 19:30"), body: CheinCopy(zh: "请提前 15 分钟到老码头集合，电子票已在票夹里。", en: "Meet at Old Dock 15 minutes early. Your e-ticket is in your wallet."), time: CheinCopy(zh: "20:28", en: "20:28"), tint: CheinColor.success, symbol: "ticket.fill", tag: system, unread: 1, page: "ticket-detail"),
            L01ChanItem(id: "s2", kind: .sent, title: CheinCopy(zh: "林野", en: "Lin Ye"), body: CheinCopy(zh: "服务器邀请 · 外滩夜行俱乐部 · 48 小时内有效", en: "Server invite · Bund Night Walk Club · valid for 48 hours"), time: CheinCopy(zh: "15:10", en: "15:10"), glyph: lin.glyph, tint: lin.tint, badge: "paperplane.fill", badgeTint: CheinColor.secondaryFill, tag: sent, page: "im-chat", status: .pending),
            L01ChanItem(id: "iv1", kind: .invite, title: CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club"), body: CheinCopy(zh: "邀请你合作 · 外滩夜行", en: "invited you to collaborate · Bund Night Walk"), time: CheinCopy(zh: "14:30", en: "14:30"), glyph: "外", tint: CheinColor.success, badge: "person.2.fill", badgeTint: CheinColor.warning, tag: CheinCopy(zh: "邀请", en: "Invite"), page: "invite", status: .wait),
            L01ChanItem(id: "sys", kind: .conv, title: CheinCopy(zh: "城瘾小助手", en: "Chein Assistant"), body: CheinCopy(zh: "[系统卡片] 报名成功", en: "[System card] You're in"), time: CheinCopy(zh: "10:02", en: "10:02"), tint: CheinColor.secondaryFill, symbol: "bell.fill", unread: 2),
            L01ChanItem(id: "lin", kind: .conv, title: CheinCopy(zh: "林野", en: "Lin Ye"), body: CheinCopy(zh: "这个角度绝了", en: "This angle is perfect"), time: CheinCopy(zh: "昨天", en: "Yesterday"), glyph: lin.glyph, tint: lin.tint),
            L01ChanItem(id: "n10", kind: .note, title: CheinCopy(zh: "退款已到账 ¥68", en: "Refund of ¥68 received"), body: CheinCopy(zh: "苏州河胶片计划 · 已原路退回微信支付", en: "Suzhou Creek Film Project · Refunded to WeChat Pay"), time: CheinCopy(zh: "昨天", en: "Yesterday"), tint: CheinColor.warning, symbol: "bag.fill", tag: system, page: "order-list"),
            L01ChanItem(id: "n4", kind: .note, title: CheinCopy(zh: "小北 关注了你", en: "Xiao Bei followed you"), body: CheinCopy(zh: "来自 苏州河摄影社", en: "From Suzhou Creek Photo Club"), time: CheinCopy(zh: "昨天", en: "Yesterday"), glyph: bei.glyph, tint: bei.tint, badge: "person.badge.plus", badgeTint: CheinColor.accent, page: "friend-profile"),
            L01ChanItem(id: "n5", kind: .note, title: CheinCopy(zh: "外滩夜行俱乐部 通过了你的加入申请", en: "Bund Night Walk Club approved your join request"), body: CheinCopy(zh: "现在可以在频道里和成员聊天、报名近期团了。", en: "You can now chat with members and sign up for upcoming groups in the channel."), time: CheinCopy(zh: "昨天", en: "Yesterday"), tint: CheinColor.success, symbol: "person.2.fill", tag: system, page: "club-detail"),
            L01ChanItem(id: "s3", kind: .sent, title: CheinCopy(zh: "小北", en: "Xiao Bei"), body: CheinCopy(zh: "杭州的路线我整理好了，发你看看", en: "I've put together the Hangzhou route, sending it over"), time: CheinCopy(zh: "周三", en: "Wed"), glyph: bei.glyph, tint: bei.tint, badge: "paperplane.fill", badgeTint: CheinColor.secondaryFill, tag: sent, page: "im-chat", status: .failed),
            L01ChanItem(id: "n7", kind: .note, title: CheinCopy(zh: "商家入驻申请 审核中", en: "Merchant application under review"), body: CheinCopy(zh: "河畔咖啡 · 资料初审预计 1–3 个工作日。", en: "Riverside Cafe · Initial review takes 1–3 business days."), time: CheinCopy(zh: "周二", en: "Tue"), tint: CheinColor.secondaryFill, symbol: "storefront.fill", tag: system, page: "merchant-intro"),
            L01ChanItem(id: "bei", kind: .conv, title: CheinCopy(zh: "小北", en: "Xiao Bei"), body: CheinCopy(zh: "[语音]", en: "[Voice]"), time: CheinCopy(zh: "周二", en: "Tue"), glyph: bei.glyph, tint: bei.tint, unread: 4, startsMuted: true),
            L01ChanItem(id: "n6", kind: .note, title: CheinCopy(zh: "圣诞颂歌 · 城市夜游 即将开放报名", en: "Christmas Carol · City night walk opens for sign-up soon"), body: CheinCopy(zh: "12月15日 10:00 开放报名，先收藏不错过。", en: "Sign-up opens Dec 15 at 10:00. Save it so you don't miss it."), time: CheinCopy(zh: "周一", en: "Mon"), tint: CheinColor.destructive, symbol: "calendar", tag: system, page: "activity-list"),
            L01ChanItem(id: "hubdm", kind: .conv, title: CheinCopy(zh: "城瘾官方", en: "Chein Official"), body: CheinCopy(zh: "[路线] 高温末日逃生", en: "[Route] Heatwave Escape"), time: CheinCopy(zh: "周一", en: "Mon"), glyph: "印", tint: CheinColor.warning, tag: CheinCopy(zh: "官方", en: "Official"), unread: 1, picture: L01Pictures.cHub),
            L01ChanItem(id: "iv2", kind: .outvite, title: CheinCopy(zh: "苏州河摄影社", en: "Suzhou Creek Photo Club"), body: CheinCopy(zh: "合作邀请 · 苏州河胶片计划", en: "Collaboration invite · Suzhou Creek Film Project"), time: CheinCopy(zh: "周日", en: "Sun"), glyph: "苏", tint: CheinColor.accent, badge: "paperplane.fill", badgeTint: CheinColor.secondaryFill, tag: sent, page: "invite", status: .accepted),
            L01ChanItem(id: "iv3", kind: .outvite, title: CheinCopy(zh: "寻味城市小队", en: "Taste the City squad"), body: CheinCopy(zh: "合作邀请 · 街头寻味猎人", en: "Collaboration invite · Street Food Hunter"), time: CheinCopy(zh: "11月30日", en: "Nov 30"), glyph: "寻", tint: CheinColor.accent, badge: "paperplane.fill", badgeTint: CheinColor.secondaryFill, tag: sent, page: "invite", status: .declined)
        ]
    }()
}

// MARK: - Rail button (.dc-sv)

fileprivate struct L01ChanRailButton: View {
    enum Face {
        case symbol(String)
        case mark(String)
        /// `.dc-sv .ic img` — the server photo, cover-cropped into the squircle.
        case picture(String)
    }

    @Environment(\.dynamicTypeSize) private var typeSize
    let content: Face
    let tint: Color
    let selected: Bool
    let unread: Bool
    let badge: Int
    let muted: Bool
    let label: CheinCopy
    let dm: Bool
    var action: Bool = false
    let tap: () -> Void
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce

    init(content: Face, tint: Color, selected: Bool, unread: Bool, badge: Int, muted: Bool, label: CheinCopy, dm: Bool, action: Bool = false, tap: @escaping () -> Void) {
        self.content = content
        self.tint = tint
        self.selected = selected
        self.unread = unread
        self.badge = badge
        self.muted = muted
        self.label = label
        self.dm = dm
        self.action = action
        self.tap = tap
    }

    private var pill: CGFloat { selected ? 40 : (unread ? 8 : 0) }

    var body: some View {
        Button(action: tap) {
            ZStack {
                face
                    .dynamicTypeSize(typeSize.isAccessibilitySize ? .xLarge : typeSize)
                    .frame(width: L01ChanMetric.icon, height: L01ChanMetric.icon)
                    .background(fill, in: CheinRadius.continuous(selected ? CheinRadius.m : CheinRadius.card))
                    .clipShape(CheinRadius.continuous(selected ? CheinRadius.m : CheinRadius.card))
                    .opacity(muted ? 0.55 : 1)
                    .overlay(alignment: .bottomTrailing) {
                        if badge > 0 {
                            L01ChanCount(value: badge, muted: false)
                                .dynamicTypeSize(typeSize.isAccessibilitySize ? .xxxLarge : typeSize)
                                .overlay(Capsule().stroke(CheinColor.ground, lineWidth: 3))
                                .offset(x: 4, y: 3)
                                .transition(.scale.combined(with: .opacity))
                        }
                    }
            }
            .frame(width: L01ChanMetric.rail, height: L01ChanMetric.icon)
            .overlay(alignment: .leading) {
                UnevenRoundedRectangle(bottomTrailingRadius: 4, topTrailingRadius: 4, style: .continuous)
                    .fill(CheinColor.textPrimary)
                    .frame(width: 4, height: pill)
            }
            .contentShape(Rectangle())
            .animation(reduce ? nil : CheinMotion.pop, value: selected)
            .animation(reduce ? nil : CheinMotion.pop, value: unread)
            .animation(reduce ? nil : CheinMotion.pop, value: badge)
        }
        .buttonStyle(L01ChanRailPress())
        .accessibilityLabel(Text(label.text(lang)))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var fill: Color {
        if dm && selected { return CheinColor.primaryFill }
        return tint
    }

    @ViewBuilder
    private var face: some View {
        switch content {
        case .symbol(let name):
            Image(systemName: name)
                .font(.chein(.title3, weight: .semibold))
                .foregroundStyle(dm && selected ? CheinColor.primaryText : (action ? CheinColor.success : CheinColor.textPrimary))
        case .mark(let mark):
            Text(mark)
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
        case .picture(let path):
            CheinPicture(path)
                .frame(width: L01ChanMetric.icon, height: L01ChanMetric.icon)
        }
    }
}

/// `.dc-sv:active .ic{transform:translateY(1px) scale(.94)}`.
fileprivate struct L01ChanRailPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .offset(y: configuration.isPressed ? 1 : 0)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

/// `.dc-ch:active{background:rgba(255,255,255,.08)}`.
fileprivate struct L01ChanRowStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed ? CheinColor.secondaryFill : Color.clear, in: CheinRadius.continuous(CheinRadius.xs))
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

// MARK: - Small parts

fileprivate struct L01ChanPanelShape: Shape {
    func path(in rect: CGRect) -> Path {
        UnevenRoundedRectangle(topLeadingRadius: CheinRadius.card, style: .continuous).path(in: rect)
    }
}

fileprivate struct L01ChanCount: View {
    let value: Int
    let muted: Bool

    var body: some View {
        Text(value > 99 ? "99+" : "\(value)")
            .font(.chein(.caption, weight: .bold).monospacedDigit())
            .foregroundStyle(CheinColor.textPrimary)
            .padding(.horizontal, 5)
            .frame(minWidth: 18, minHeight: 18)
            .background(muted ? CheinColor.secondaryFill : CheinColor.destructive, in: Capsule())
            .contentTransition(.numericText())
    }
}

fileprivate struct L01ChanAvatar: View {
    let glyph: String
    let tint: Color
    let size: CGFloat

    var body: some View {
        Text(glyph)
            .font(size > 30 ? .chein(.body, weight: .bold) : .chein(.caption, weight: .bold))
            .foregroundStyle(CheinColor.textPrimary)
            .frame(width: size, height: size)
            .background(tint, in: Circle())
            .accessibilityHidden(true)
    }
}

fileprivate struct L01ChanTag: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let title: CheinCopy
    var symbol: String? = nil
    let tone: L01ChanTone
    @Environment(\.cheinLang) private var lang

    var body: some View {
        HStack(spacing: 3) {
            if let symbol {
                Image(systemName: symbol).font(.chein(.caption, weight: .semibold)).imageScale(.small)
            }
            Text(title.text(lang))
                .font(.chein(.caption, weight: .semibold))
                .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: true)
        }
        .foregroundStyle(tone.ink)
        .padding(.horizontal, 6)
        .padding(.vertical, 1)
        .background(tone.fill, in: CheinRadius.continuous(5))
    }
}

fileprivate struct L01ChanStatusChip: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let status: L01ChanStatus
    @Environment(\.cheinLang) private var lang

    var body: some View {
        HStack(spacing: 3) {
            if status == .sending {
                ProgressView()
                    .controlSize(.mini)
                    .tint(CheinColor.textSecondary)
            } else if status == .failed {
                Image(systemName: "exclamationmark.triangle.fill").font(.chein(.caption, weight: .semibold)).imageScale(.small)
            }
            Text(status.title.text(lang))
                .font(.chein(.caption, weight: .semibold))
                .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: true)
                .contentTransition(.opacity)
        }
        .foregroundStyle(status.tone.ink)
        .padding(.horizontal, 6)
        .padding(.vertical, 1)
        .background(status.tone.fill, in: CheinRadius.continuous(5))
    }
}

fileprivate struct L01ChanSpeaking: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(CheinColor.success)
                .frame(width: 6, height: 6)
                .phaseAnimator(reduce ? [1.0] : [1.0, 0.35]) { dot, phase in
                    dot.opacity(phase)
                } animation: { _ in CheinMotion.sheet }
            Text(CheinCopy(zh: "说话中", en: "Speaking").text(lang))
                .font(.chein(.caption, weight: .semibold))
                .fixedSize()
        }
        .foregroundStyle(CheinColor.success)
        .padding(.leading, 2)
    }
}

fileprivate struct L01ChanProgress: View {
    let fraction: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var shown = false

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(CheinColor.secondaryFill)
                Capsule()
                    .fill(LinearGradient(colors: [L01ChanLook.boostPink, CheinColor.accent], startPoint: .leading, endPoint: .trailing))
                    .frame(width: geo.size.width * (shown ? fraction : 0))
            }
        }
        .frame(minWidth: CheinSpace.sectionTop)
        .frame(height: 5)
        .onAppear {
            if reduce { shown = true } else { withAnimation(CheinMotion.sheet.delay(0.2)) { shown = true } }
        }
        .accessibilityHidden(true)
    }
}

fileprivate struct L01ChanBanner: View {
    let text: CheinCopy

    var body: some View {
        HStack(spacing: CheinRadius.xs) {
            Image(systemName: "wifi.slash")
                .font(.chein(.footnote, weight: .semibold))
            L01Text(text)
                .font(.chein(.footnote))
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .foregroundStyle(CheinColor.destructive)
        .padding(.horizontal, 14)
        .padding(.vertical, CheinRadius.s)
        .background(CheinColor.destructive.opacity(0.14), in: CheinRadius.continuous(CheinRadius.s))
        .transition(.move(edge: .top).combined(with: .opacity))
    }
}

fileprivate struct L01ChanSearch: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let placeholder: CheinCopy
    @Binding var text: String
    @Environment(\.cheinLang) private var lang

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.chein(.footnote, weight: .semibold))
                .dynamicTypeSize(typeSize.isAccessibilitySize ? .xLarge : typeSize)
                .foregroundStyle(CheinColor.textTertiary)
            TextField(placeholder.text(lang), text: $text)
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textPrimary)
                .tint(CheinColor.textPrimary)
                .submitLabel(.search)
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.chein(.footnote))
                        .dynamicTypeSize(typeSize.isAccessibilitySize ? .xLarge : typeSize)
                        .foregroundStyle(CheinColor.textTertiary)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(CheinCopy(zh: "清除", en: "Clear").text(lang)))
                .transition(.opacity)
            }
        }
        .padding(.leading, CheinRadius.s)
        .frame(minHeight: CheinHit.minimum + 4)
        .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.card))
        .accessibilityLabel(Text(placeholder.text(lang)))
        .animation(CheinMotion.glass, value: text.isEmpty)
    }
}

fileprivate struct L01ChanGlassButton: View {
    let symbol: String
    let label: CheinCopy
    let action: () -> Void
    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Image(systemName: symbol)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().stroke(CheinColor.secondaryFill, lineWidth: 0.5))
                .contentShape(Circle())
        }
        .buttonStyle(L01PressStyle(scale: 0.9))
        .accessibilityLabel(Text(label.text(lang)))
        .cheinHaptic(.selection, trigger: taps)
    }
}

/// `.dc-hbtns button`: 58 pt tiles, `:active` scale .94.
fileprivate struct L01ChanTile: View {
    let symbol: String
    let title: CheinCopy
    let action: () -> Void
    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            VStack(spacing: 4) {
                Image(systemName: symbol)
                    .font(.chein(.body, weight: .semibold))
                Text(title.text(lang))
                    .font(.chein(.caption, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.85)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(CheinColor.textPrimary)
            .padding(.horizontal, 2)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.fieldHeight)
            .background(CheinColor.secondaryFill.opacity(0.5), in: CheinRadius.continuous(CheinRadius.s))
            .overlay(CheinRadius.continuous(CheinRadius.s).stroke(CheinColor.secondaryFill, lineWidth: 0.5))
            .contentShape(Rectangle())
        }
        .buttonStyle(L01PressStyle(scale: 0.94))
        .cheinHaptic(.selection, trigger: taps)
    }
}

fileprivate struct L01ChanPill: View {
    let title: CheinCopy
    var symbol: String? = nil
    let primary: Bool
    let action: () -> Void
    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            HStack(spacing: 6) {
                if let symbol { Image(systemName: symbol).font(.chein(.body, weight: .semibold)) }
                Text(title.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(primary ? CheinColor.primaryText : CheinColor.textPrimary)
            .padding(.horizontal, 22)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
            .background(primary ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
        }
        .buttonStyle(L01PressStyle(scale: 0.96))
        .cheinHaptic(.medium, trigger: taps)
    }
}

/// `.state-box`: centred icon disc, bold title, grey detail, optional white pill.
fileprivate struct L01ChanStateBox: View {
    let symbol: String
    let title: CheinCopy
    let detail: CheinCopy
    var actionTitle: CheinCopy? = nil
    var action: (() -> Void)? = nil
    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.chein(.title2, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: 56, height: 56)
                .background(CheinColor.secondaryFill, in: Circle())
            L01Text(title)
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
            L01Text(detail)
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .multilineTextAlignment(.center)
            if let actionTitle, let action {
                Button {
                    taps += 1
                    action()
                } label: {
                    Text(actionTitle.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.primaryText)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 22)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.primaryFill, in: Capsule())
                }
                .buttonStyle(L01PressStyle(scale: 0.96))
                .padding(.top, 4)
                .cheinHaptic(.medium, trigger: taps)
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, CheinSpace.sectionTop)
        .frame(maxWidth: .infinity)
        .overlay(CheinRadius.continuous(CheinRadius.card).stroke(CheinColor.secondaryFill, lineWidth: 0.5))
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, 28)
    }
}

/// `.dc-sk` shimmer, as a pulse that respects Reduce Motion.
fileprivate struct L01ChanShimmer: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduce

    func body(content: Content) -> some View {
        content.phaseAnimator(reduce ? [1.0] : [1.0, 0.55]) { view, phase in
            view.opacity(phase)
        } animation: { _ in CheinMotion.sheet }
    }
}

/// `.msgx-item` entrance: rows rise 8 pt and fade in, 28 ms apart (first 8 rows).
fileprivate struct L01ChanEntrance<Content: View>: View {
    let delay: Double
    @ViewBuilder var content: () -> Content
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var shown = false

    var body: some View {
        content()
            .opacity(shown ? 1 : 0)
            .offset(y: shown ? 0 : CheinRadius.xs)
            .onAppear {
                guard !shown else { return }
                if reduce {
                    shown = true
                } else {
                    withAnimation(CheinMotion.push.delay(delay)) { shown = true }
                }
            }
    }
}

// MARK: - Frames for the lift / pop menus

/// Reports its own frame in the page's coordinate space, read only when a menu opens.
struct L01ChanAnchor<Content: View>: View {
    @ViewBuilder var content: (_ frame: @escaping () -> CGRect) -> Content
    @StateObject private var box = L01ChanFrameBox()

    var body: some View {
        content({ box.frame })
            .background(
                GeometryReader { geo in
                    Color.clear
                        .onAppear { box.frame = geo.frame(in: .named(L01ChanSpace.name)) }
                        .onChange(of: geo.frame(in: .named(L01ChanSpace.name))) { _, next in box.frame = next }
                }
            )
    }
}

/// Not published: updating it while scrolling must not redraw anything.
fileprivate final class L01ChanFrameBox: ObservableObject {
    var frame: CGRect = .zero
}

/// A channel row: tap opens, a 0.48 s hold lifts it (`.lp-press` scale .97 while holding).
fileprivate struct L01ChanRoomButton<Content: View>: View {
    let onTap: () -> Void
    let onHold: () -> Void
    @ViewBuilder var content: () -> Content
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var pressing = false

    var body: some View {
        content()
            .background(pressing ? CheinColor.secondaryFill : Color.clear, in: CheinRadius.continuous(CheinRadius.xs))
            .scaleEffect(pressing && !reduce ? 0.97 : 1)
            .animation(reduce ? nil : CheinMotion.sheet, value: pressing)
            .contentShape(Rectangle())
            .onTapGesture { onTap() }
            .onLongPressGesture(minimumDuration: L01Time.pressHold, maximumDistance: 8) {
                pressing = false
                onHold()
            } onPressingChanged: { down in
                pressing = down
            }
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { onTap() }
    }
}

// MARK: - Lift / pop menu layer (zz-ix.js .ctx)

struct L01ChanLiftItem: Identifiable {
    let id = UUID()
    let title: CheinCopy
    var symbol: String? = nil
    var destructive = false
    let run: () -> Void

    init(title: CheinCopy, symbol: String? = nil, destructive: Bool = false, run: @escaping () -> Void) {
        self.title = title
        self.symbol = symbol
        self.destructive = destructive
        self.run = run
    }
}

struct L01ChanLift: Identifiable {
    let id = UUID()
    /// Source frame in the page's coordinate space.
    let frame: CGRect
    /// The lifted copy of a row; nil means a menu that grows out of the button at `frame`.
    let preview: AnyView?
    let title: CheinCopy?
    let items: [L01ChanLiftItem]
}

/// zz-ix.js reaches the destination at the 60% keyframe, then settles in place.
private struct L01ChanLiftMotion: ViewModifier, Animatable {
    var animatableData: CGFloat
    let source: CGPoint
    let top: CGFloat
    let reduce: Bool

    func body(content: Content) -> some View {
        let rise = min(1, animatableData / 0.6)
        let settle = max(0, (animatableData - 0.6) / 0.4)
        let scale = 1 + 0.035 * rise - 0.015 * settle
        content
            .scaleEffect(reduce ? 1 : scale)
            .offset(x: source.x, y: reduce ? top : source.y + (top - source.y) * rise)
    }
}

struct L01ChanLiftLayer: View {
    let lift: L01ChanLift
    let close: () -> Void
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var shown = false
    // The prototype keeps the lifted copy in place while the menu fades out.
    @State private var raised = false
    @Environment(\.accessibilityReduceTransparency) private var opaque
    @Environment(\.dynamicTypeSize) private var typeSize

    private let rowHeight: CGFloat = 48

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            let menuWidth = min(250, max(0, size.width - 2 * CheinSpace.side))
            let lifted = lift.preview != nil
            let source = lift.frame == .zero
                ? CGRect(x: size.width - CheinSpace.side - CheinHit.minimum, y: size.height * 0.3, width: CheinHit.minimum, height: CheinHit.minimum)
                : lift.frame
            let menuHeight = CGFloat(lift.items.count) * rowHeight + (lift.title == nil ? 0 : rowHeight)
            let previewHeight = min(source.height, size.height * (typeSize.isAccessibilitySize ? 0.25 : 0.45))
            let liftTop: CGFloat = {
                var top = max(0, source.minY)
                if top + previewHeight + menuHeight + 20 > size.height - 30 {
                    top = max(0, size.height - 30 - menuHeight - previewHeight - CheinRadius.s)
                }
                return top
            }()
            let menuLeft = lifted
                ? min(max(CheinSpace.side, source.minX), size.width - CheinSpace.side - menuWidth)
                : max(CheinRadius.s, min(size.width - menuWidth - CheinRadius.s, source.maxX - menuWidth))
            let menuTop = lifted
                ? liftTop + previewHeight + 10
                : min(source.maxY + CheinRadius.xs, size.height - menuHeight - CheinSpace.side)
            ZStack(alignment: .topLeading) {
                ZStack(alignment: .topLeading) {
                    backdrop(lifted: lifted)
                    if let preview = lift.preview {
                        preview
                            .frame(width: source.width, height: previewHeight, alignment: .top)
                            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                            .clipShape(CheinRadius.continuous(CheinRadius.m))
                            .shadow(color: CheinColor.ground.opacity(0.55), radius: 25, y: 20)
                            .modifier(L01ChanLiftMotion(animatableData: raised ? 1 : 0, source: source.origin, top: liftTop, reduce: reduce))
                            .animation(reduce ? nil : .timingCurve(0.3, 1.3, 0.5, 1, duration: 0.38), value: raised)
                            .allowsHitTesting(false)
                    }
                }
                .accessibilityRepresentation {
                    Button { dismiss(then: nil) } label: {
                        Text(CheinCopy(zh: "关闭", en: "Close").text(lang))
                    }
                }
                ViewThatFits(in: .vertical) {
                    menu.fixedSize(horizontal: false, vertical: true)
                    ScrollView { menu }
                }
                    .frame(width: menuWidth)
                    .frame(maxHeight: max(CheinHit.minimum, size.height - menuTop - CheinRadius.s), alignment: .top)
                    .scaleEffect(shown || reduce ? 1 : (lifted ? 0.6 : 0.3), anchor: lifted ? UnitPoint(x: 0.2, y: 0) : .topTrailing)
                    .opacity(shown ? 1 : 0)
                    .offset(x: menuLeft, y: menuTop)
            }
            .frame(width: size.width, height: size.height, alignment: .topLeading)
        }
        .onAppear {
            raised = true
            withAnimation(reduce ? nil : CheinMotion.pop) { shown = true }
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { dismiss(then: nil) }
    }

    private func backdrop(lifted: Bool) -> some View {
        ZStack {
            if lifted {
                Rectangle().fill(opaque ? AnyShapeStyle(CheinColor.surface) : AnyShapeStyle(.ultraThinMaterial))
                CheinColor.ground.opacity(0.35)
            } else {
                CheinColor.ground.opacity(0.08)
            }
        }
        .opacity(shown ? 1 : 0)
        .ignoresSafeArea()
        .contentShape(Rectangle())
        .onTapGesture { dismiss(then: nil) }
    }

    private var menu: some View {
        VStack(spacing: 0) {
            if let title = lift.title {
                L01Text(title)
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: rowHeight, alignment: .leading)
                    .padding(.horizontal, CheinSpace.side)
            }
            ForEach(Array(lift.items.enumerated()), id: \.element.id) { index, item in
                if index > 0 || lift.title != nil {
                    Rectangle().fill(CheinColor.secondaryFill).frame(height: 0.5)
                }
                Button {
                    dismiss(then: item.run)
                } label: {
                    HStack(spacing: CheinRadius.s) {
                        Text(item.title.text(lang))
                            .font(.chein(.body))
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        if let symbol = item.symbol {
                            Image(systemName: symbol)
                                .font(.chein(.body))
                        }
                    }
                    .foregroundStyle(item.destructive ? CheinColor.destructive : CheinColor.textPrimary)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(maxWidth: .infinity, minHeight: rowHeight)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L01ChanMenuPress())
                .opacity(shown ? 1 : 0)
                .offset(y: shown || reduce ? 0 : -6)
                .animation(reduce ? nil : CheinMotion.push.delay(0.14 + Double(index) * 0.028), value: shown)
            }
        }
        .background(opaque ? AnyShapeStyle(CheinColor.surface) : AnyShapeStyle(.ultraThinMaterial), in: CheinRadius.continuous(CheinRadius.card))
        .clipShape(CheinRadius.continuous(CheinRadius.card))
        .shadow(color: CheinColor.ground.opacity(0.4), radius: 20, y: 18)
    }

    private func dismiss(then run: (() -> Void)?) {
        guard shown else { return }
        withAnimation(reduce ? nil : CheinMotion.glass) { shown = false }
        DispatchQueue.main.asyncAfter(deadline: .now() + (reduce ? 0 : 0.18)) {
            close()
            run?()
        }
    }
}

/// `.ctx-menu button:active{background:rgba(255,255,255,.1)}`.
fileprivate struct L01ChanMenuPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed ? CheinColor.secondaryFill : Color.clear)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

// MARK: - Swipe row (zz-messages.js .msgx-item + zz-ix.js full swipe)

fileprivate struct L01ChanAct: Identifiable {
    let id = UUID()
    let title: CheinCopy
    let symbol: String
    let fill: Color
    var deletes = false
    let run: () -> Void

    init(title: CheinCopy, symbol: String, fill: Color, deletes: Bool = false, run: @escaping () -> Void) {
        self.title = title
        self.symbol = symbol
        self.fill = fill
        self.deletes = deletes
        self.run = run
    }
}

/// Drag left reveals 72 pt actions (rubber-band past the end, settle open past 40 %); a long drag past the actions
/// stretches 删除 across the row and deletes on release. Hold 0.48 s for the action sheet. Tapping an open row closes it.
fileprivate struct L01ChanSwipeRow<Content: View>: View {
    let id: String
    let acts: [L01ChanAct]
    @Binding var openRow: String?
    let onTap: () -> Void
    let onHold: () -> Void
    @ViewBuilder var content: () -> Content
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var offset: CGFloat = 0
    @State private var base: CGFloat = 0
    @GestureState private var tracking = false
    @State private var axis: Axis?
    @State private var pressed = false
    @State private var full = false
    @State private var rowWidth: CGFloat = 320
    @State private var holds = 0
    @State private var fullTicks = 0
    @State private var settles = 0

    private var revealWidth: CGFloat { CGFloat(acts.count) * L01ChanMetric.swipeWidth }
    private var deleteAct: L01ChanAct? { acts.last(where: \.deletes) }
    private var fullAt: CGFloat { max(revealWidth + CheinSpace.cta, rowWidth * 0.62) }

    var body: some View {
        content()
            .background(pressed ? CheinColor.secondaryFill.opacity(0.6) : Color.clear)
            .background(Color(red: 24 / 255, green: 24 / 255, blue: 27 / 255))
            .clipShape(UnevenRoundedRectangle(
                topLeadingRadius: CheinRadius.s,
                bottomLeadingRadius: CheinRadius.s,
                bottomTrailingRadius: offset < 0 ? 0 : CheinRadius.s,
                topTrailingRadius: offset < 0 ? 0 : CheinRadius.s,
                style: .continuous
            ))
            .contentShape(Rectangle())
            .onTapGesture {
                if offset != 0 {
                    settle(0)
                    return
                }
                if openRow != nil {
                    openRow = nil
                    return
                }
                onTap()
            }
            .onLongPressGesture(minimumDuration: L01Time.pressHold, maximumDistance: 8) {
                pressed = false
                guard offset == 0 else { return }
                holds += 1
                onHold()
            } onPressingChanged: { down in
                withAnimation(reduce ? nil : CheinMotion.press) { pressed = down && offset == 0 }
            }
            .simultaneousGesture(drag)
            .offset(x: offset)
            .background(alignment: .trailing) {
                if offset < 0 {
                    actionStrip
                        .frame(width: max(-offset, 0))
                        .frame(maxHeight: .infinity)
                        .allowsHitTesting(openRow == id && !tracking && offset == -revealWidth)
                }
            }
            .clipShape(CheinRadius.continuous(CheinRadius.s))
        .background(
            GeometryReader { geo in
                Color.clear
                    .onAppear { rowWidth = geo.size.width }
                    .onChange(of: geo.size.width) { _, next in rowWidth = next }
            }
        )
        .onChange(of: tracking) { _, active in
            // On cancellation, restore the prior reveal without committing a full swipe.
            guard !active, let locked = axis else { return }
            axis = nil
            guard locked == .horizontal else { return }
            full = false
            settle(openRow == id ? base : 0)
        }
        .onChange(of: openRow) { _, next in
            guard next != id else { return }
            if axis == .horizontal {
                axis = .vertical
                full = false
            }
            if offset != 0 { settle(0) }
        }
        .cheinHaptic(.light, trigger: holds)
        .cheinHaptic(.medium, trigger: fullTicks)
        .cheinHaptic(.selection, trigger: settles)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { onTap() }
        .accessibilityActions {
            ForEach(acts) { act in
                Button(act.title.text(lang)) { act.run() }
            }
        }
    }

    private var actionStrip: some View {
        HStack(spacing: 0) {
            if full, let deleteAct {
                actionButton(deleteAct, stretch: true)
            } else {
                ForEach(acts) { act in
                    actionButton(act, stretch: false)
                }
            }
        }
        .animation(reduce ? nil : CheinMotion.pop, value: full)
    }

    private func actionButton(_ act: L01ChanAct, stretch: Bool) -> some View {
        Button {
            settle(0)
            act.run()
        } label: {
            VStack(spacing: 4) {
                Image(systemName: act.symbol)
                    .font(.chein(.body, weight: .semibold))
                Text(act.title.text(lang))
                    .font(.chein(.caption, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.8)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(CheinColor.textPrimary)
            .padding(.horizontal, 2)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: stretch ? .trailing : .center)
            .padding(.trailing, stretch ? CheinSpace.side + 6 : 0)
            .background(act.fill)
            .contentShape(Rectangle())
        }
        .buttonStyle(L01PressStyle(scale: 0.96))
        .frame(maxWidth: stretch ? .infinity : nil)
        .frame(minWidth: 0)
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 10, coordinateSpace: .global)
            .updating($tracking) { _, active, _ in active = true }
            .onChanged { value in
                let dx = value.translation.width
                let dy = value.translation.height
                if axis == nil {
                    guard abs(dx) > 10, abs(dx) > abs(dy) * 1.3 else {
                        if abs(dy) > 10 { axis = .vertical }
                        return
                    }
                    axis = .horizontal
                    pressed = false
                    base = offset
                    openRow = id
                }
                guard axis == .horizontal else { return }
                var x = base + dx
                if x > 0 { x *= 0.25 }
                if deleteAct == nil, x < -revealWidth {
                    x = -revealWidth + (x + revealWidth) * 0.3
                }
                x = max(x, -rowWidth)
                let isFull = deleteAct != nil && x < -fullAt
                if isFull != full {
                    full = isFull
                    fullTicks += 1
                }
                offset = x
            }
            .onEnded { _ in
                defer { axis = nil }
                guard axis == .horizontal else { return }
                if full, let deleteAct {
                    full = false
                    withAnimation(reduce ? nil : CheinMotion.swipeBackFinish) { offset = -rowWidth }
                    DispatchQueue.main.asyncAfter(deadline: .now() + (reduce ? 0 : 0.18)) {
                        deleteAct.run()
                        offset = 0
                        if openRow == id { openRow = nil }
                    }
                    return
                }
                settle(offset < -revealWidth * 0.4 ? -revealWidth : 0)
            }
    }

    private func settle(_ to: CGFloat) {
        if to != 0 && offset != to { settles += 1 }
        withAnimation(reduce ? nil : (to == 0 ? CheinMotion.swipeBackCancel : CheinMotion.swipeBackFinish)) {
            offset = to
        }
        if to == 0 && openRow == id { openRow = nil }
    }
}

#Preview("channel") {
    L01FrameShell(page: "channel", state: "normal")
}

#Preview("channel · dm") {
    L01FrameShell(page: "channel", state: "dm")
}

#Preview("channel · muted") {
    L01FrameShell(page: "channel", state: "muted")
}

#Preview("channel · offline") {
    L01FrameShell(page: "channel", state: "offline")
}

#Preview("channel · loading") {
    L01FrameShell(page: "channel", state: "loading")
}

#Preview("channel · empty") {
    L01FrameShell(page: "channel", state: "empty")
}

#Preview("channel · signed out") {
    L01FrameShell(page: "channel", state: "signed-out")
}
