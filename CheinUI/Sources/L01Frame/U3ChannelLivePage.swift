import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI

/// The approved channel page with the signed-in person's own data (`U3ChannelLiveStore`), drawn with the parts of
/// `ChannelRoot`: the rail (消息, games, clubs), a club's panel and the 消息 list. What 1.0 has no server for is not shown:
/// voice channels, making channels, server settings, people online and server search.
struct U3ChannelLivePage: View {
    /// Set while the app's own offline bar is up; the page adds no second one (QA-598).
    @Environment(\.cheinTopBanner) private var appOfflineBar
    /// The place the page is in: the app's channel tab, or over a game.
    struct Place {
        var backTitle: CheinCopy?
        var backLabel = CheinCopy(zh: "返回", en: "Back")
        var back: () -> Void = {}
        let open: (_ page: String, _ params: [String: String]) -> Void
        let signIn: () -> Void
        /// nil over a game: these pages would leave it.
        var discover: (() -> Void)?
        var create: (() -> Void)?
        /// Room under the lists for the app's tab bar.
        var bottom: CGFloat = CheinSpace.sectionTop
    }

    let place: Place
    @EnvironmentObject private var session: L01Session
    @ObservedObject private var store = U3ChannelLiveStore.shared
    @ObservedObject private var guests = CheinChannelGuests.shared
    /// The device block list: a block redraws the direct-chat lines at once, without a new read.
    @ObservedObject private var blocked = CheinBlocked.shared
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinMe) private var me
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.scenePhase) private var scenePhase
    @State private var lift: L01ChanLift?
    @State private var roomQuery = ""
    @State private var chatQuery = ""
    @State private var openRow: String?
    @State private var invited: U3ChannelLiveClub?
    /// The collaboration invitation whose page is open.
    @State private var openInvite: InvitePage?

    /// The app's page for one invitation, taken when the row is tapped.
    struct InvitePage: Identifiable {
        let id: String
        let page: AnyView
    }
    /// The club whose group chat is being asked for.
    @State private var entering: String?
    @State private var switches = 0
    @State private var lifts = 0
    @State private var folds = 0

    private typealias Rules = U3ChannelLiveRules

    private var clubs: [U3ChannelLiveClub] { store.clubs ?? [] }
    private var chats: [U3ChannelLiveChat] { store.chats ?? [] }
    private var selection: String {
        Rules.selection(session.channelServer, clubs: store.clubIDs, guests: guests.all.map(\.id))
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            ambient
            VStack(spacing: 0) {
                if let title = place.backTitle { L01ChanBackBar(title: title, label: place.backLabel, action: place.back) }
                if !store.signedIn, guests.all.isEmpty {
                    L01ChanStateBox(
                        symbol: "person.fill",
                        title: CheinCopy(zh: "登录后查看", en: "Sign in to view"),
                        detail: CheinCopy(zh: "俱乐部、频道和消息", en: "Clubs, channels and messages"),
                        actionTitle: CheinCopy(zh: "登录", en: "Sign in"),
                        action: place.signIn
                    )
                    .padding(.top, CheinSpace.rowHeight)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                } else if store.isFirstLoad, guests.all.isEmpty {
                    L01ChanLoading()
                } else {
                    HStack(alignment: .top, spacing: 0) {
                        rail
                        panelHost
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
        .cheinShareSheet(item: $invited) { inviteSheet($0) }
        .sheet(item: $openInvite, onDismiss: { store.inviteClosed() }) { $0.page }
        .onAppear { read(force: false) }
        .onChange(of: me != nil) { read(force: true) }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { read(force: false) }
        }
    }

    /// Not a `.task`: leaving the page must not cancel a read half way and call it a failure.
    private func read(force: Bool) {
        store.follow()
        Task { await store.load(force: force) }
    }

    private func pull() async {
        let done = await Task { await store.load() }.value
        if !done, store.signedIn, !store.isOffline { session.toast(CheinCopy(zh: "刷新失败", en: "Couldn’t refresh")) }
    }

    // MARK: ambient

    @ViewBuilder
    private var ambient: some View {
        if !store.signedIn, guests.all.isEmpty {
            CheinColor.ground.ignoresSafeArea().allowsHitTesting(false)
        } else if let guest = guests.guest(selection) {
            L01TplAmbient(tint: L01ChanLook.ambient, picture: guest.banner)
        } else if let club = club(selection), let cover = club.cover ?? club.logo {
            L01TplAmbient(tint: L01ChanLook.ambient, remote: cover)
                .id(club.id)
                .transition(.opacity)
        } else {
            CheinAmbientGround()
        }
    }

    // MARK: rail

    private var rail: some View {
        L01ChanRail(bottom: place.bottom) {
            L01ChanRailMessages(selected: selection == Rules.messages, unread: Rules.unread(Rules.messages(chats, clubs: store.clubIDs))) {
                select(Rules.messages)
            }
            ForEach(guests.all) { guest in
                railButton(.picture(guest.icon), id: guest.id, tint: CheinColor.surface, label: guest.name)
            }
            ForEach(clubs) { club in
                let rooms = Rules.rooms(chats, clubID: club.id)
                let unread = Rules.unread(rooms)
                let mark = Rules.letter(copy(club), lang)
                railButton(
                    (club.logo ?? club.cover).map { .remote($0, mark: mark) } ?? .mark(mark),
                    id: club.id, tint: tint(club.id), unread: unread, muted: isMuted(rooms),
                    label: unread > 0 ? CheinCopy(zh: "\(club.name)，\(unread) 条未读", en: "\(club.name), \(unread) unread") : copy(club)
                )
                .transition(.scale(scale: 0.6).combined(with: .opacity))
            }
            if store.clubs == nil, store.clubsTrouble != nil {
                action("arrow.clockwise", CheinCopy(zh: "重新加载俱乐部", en: "Reload clubs")) { read(force: true) }
            }
            if store.signedIn, let create = place.create { action("plus", CheinCopy(zh: "创建俱乐部", en: "Create club"), run: create) }
            if let discover = place.discover { action("safari", CheinCopy(zh: "发现俱乐部", en: "Discover clubs"), run: discover) }
        }
        .animation(reduce ? nil : CheinMotion.pop, value: store.clubIDs)
    }

    private func railButton(_ face: L01ChanRailButton.Face, id: String, tint: Color, unread: Int = 0, muted: Bool = false,
                            label: CheinCopy) -> some View {
        L01ChanRailButton(content: face, tint: tint, selected: selection == id, unread: unread > 0, badge: 0, muted: muted,
                          label: label, dm: false) { select(id) }
    }

    private func action(_ symbol: String, _ label: CheinCopy, run: @escaping () -> Void) -> some View {
        L01ChanRailButton(content: .symbol(symbol), tint: CheinColor.surface, selected: false, unread: false, badge: 0,
                          muted: false, label: label, dm: false, action: true, tap: run)
    }

    private func select(_ id: String) {
        guard id != selection else { return }
        switches += 1
        openRow = nil
        roomQuery = ""
        withAnimation(reduce ? nil : CheinMotion.push) { session.channelServer = id }
    }

    // MARK: panel

    private var panelHost: some View {
        ZStack(alignment: .top) {
            Group {
                if let guest = guests.guest(selection) {
                    guestPanel(guest)
                } else if let club = club(selection) {
                    clubPanel(club)
                } else {
                    messages
                }
            }
            .id(selection)
            .transition(reduce
                ? .opacity
                : .asymmetric(insertion: .offset(x: 14).combined(with: .opacity), removal: .opacity))
        }
        .modifier(L01ChanPanelFrame())
    }

    /// A game's own server: its name, 邀请 and its groups; the groups present their own sheets.
    private func guestPanel(_ guest: CheinChannelGuest) -> some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                L01ChanServerBanner(
                    name: guest.name, line: guest.subtitle, online: false, muted: false, tint: CheinColor.surface,
                    tap: guest.info.map { info in { info() } },
                    menu: guest.menu.isEmpty ? nil : { frame in
                        present(L01ChanLift(frame: frame, preview: nil, title: nil, items: guest.menu.map { item in
                            L01ChanLiftItem(title: item.title, destructive: item.isDestructive) { item.action() }
                        }))
                    }
                ) { CheinPicture(guest.banner) }
                if let invite = guest.invite {
                    HStack(spacing: 6) { L01ChanTile(symbol: "person.badge.plus", title: Self.invite) { invite() } }
                        .padding(.horizontal, CheinRadius.s)
                        .padding(.top, CheinRadius.s)
                }
                guest.groups()
            }
            .padding(.bottom, place.bottom)
        }
    }

    // MARK: club

    private struct Room: Identifiable {
        let id: String
        let name: CheinCopy
        let chat: U3ChannelLiveChat?
    }

    /// A club always has its group chat; the first message makes it on the server.
    private func rooms(_ club: U3ChannelLiveClub) -> [Room] {
        let list = Rules.rooms(chats, clubID: club.id)
        let main = CheinCopy(zh: "群聊", en: "Group chat")
        var rows = list.map { Room(id: String($0.id), name: $0.isClubMain ? main : Rules.title($0), chat: $0) }
        if !list.contains(where: \.isClubMain) { rows.insert(Room(id: "main-\(club.id)", name: main, chat: nil), at: 0) }
        return rows
    }

    private func clubPanel(_ club: U3ChannelLiveClub) -> some View {
        let all = rooms(club)
        let query = roomQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        let fold = "u3-\(club.id)"
        let closed = session.closedRooms.contains(fold) && query.isEmpty
        // At accessibility sizes the three tiles stack, so no title is squeezed (audit 14).
        let tiles = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 6)) : AnyLayout(HStackLayout(spacing: 6))
        let rows = all.filter { room in
            if !query.isEmpty { return [room.name.zh, room.name.en].contains { $0.localizedCaseInsensitiveContains(query) } }
            return !closed || unread(room.chat) > 0
        }
        return ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                L01ChanServerBanner(
                    name: copy(club), line: Rules.members(club.members), online: false, muted: isMuted(all.compactMap(\.chat)),
                    tint: tint(club.id), tap: { place.open("club-detail", ["id": club.id]) },
                    menu: nil, items: clubMenu(club)
                ) {
                    CheinRemotePicture(url: club.cover ?? club.logo) { _ in Color.clear }
                }
                tiles {
                    L01ChanTile(symbol: "person.badge.plus", title: Self.invite) { invited = club }
                    L01ChanTile(symbol: "calendar", title: CheinCopy(zh: "活动", en: "Events")) { place.open("club-calendar", ["clubId": club.id]) }
                    L01ChanTile(symbol: "person.2.fill", title: CheinCopy(zh: "俱乐部", en: "Club")) { place.open("club-detail", ["id": club.id]) }
                }
                .padding(.horizontal, CheinRadius.s)
                .padding(.top, CheinRadius.s)
                offlineBanner(top: CheinRadius.s)
                if all.count > 1 {
                    L01ChanSearch(placeholder: CheinCopy(zh: "搜索频道", en: "Search channels"), text: $roomQuery)
                        .padding(.horizontal, CheinRadius.s)
                        .padding(.top, CheinRadius.s)
                }
                if rows.isEmpty, !query.isEmpty {
                    L01ChanStateBox(symbol: "magnifyingglass", title: CheinCopy(zh: "没有找到频道", en: "No channels found"),
                                    detail: CheinCopy(zh: "换个关键词试试", en: "Try another keyword"))
                } else {
                    VStack(alignment: .leading, spacing: 1) {
                        L01ChanCategoryHead(title: CheinCopy(zh: "聊天", en: "Chat"), closed: closed, toggle: { toggle(fold) }, add: nil)
                        ForEach(rows) { room in
                            roomRow(room, club: club)
                                .transition(.opacity.combined(with: .move(edge: .top)))
                        }
                    }
                    .padding(.top, CheinRadius.s)
                }
            }
            .padding(.bottom, place.bottom + CheinSpace.sectionTop)
            .animation(reduce ? nil : CheinMotion.push, value: session.closedRooms)
            .animation(reduce ? nil : CheinMotion.push, value: query)
        }
        .scrollDismissesKeyboard(.immediately)
        .refreshable { await pull() }
    }

    private func toggle(_ fold: String) {
        folds += 1
        withAnimation(reduce ? nil : CheinMotion.push) {
            if session.closedRooms.contains(fold) { session.closedRooms.remove(fold) } else { session.closedRooms.insert(fold) }
        }
    }

    private func roomRow(_ room: Room, club: U3ChannelLiveClub) -> some View {
        let count = unread(room.chat)
        let label = L01ChanRoomLabel(
            name: room.name, symbol: "number", muted: room.chat?.muted == true, unread: count > 0, count: count,
            countLabel: CheinCopy(zh: "\(count) 条未读", en: "\(count) unread"),
            busy: room.chat == nil && entering == club.id
        )
        let menu = room.chat.map(roomMenu) ?? []
        // The hold is the system context menu with the room's live actions (audit 8).
        return Button { if entering == nil { open(room, club: club) } } label: { label }
            .buttonStyle(L01ChanRoomPress())
            .contentShape(.contextMenuPreview, CheinRadius.continuous(CheinRadius.xs))
            .contextMenu { L01ChanMenuItems(items: menu) }
            .padding(.horizontal, CheinRadius.xs)
            .allowsHitTesting(entering == nil)
            .accessibilityElement(children: .combine)
            .accessibilityActions {
                ForEach(menu) { item in
                    Button(item.title.text(lang)) { item.run() }
                }
            }
    }

    /// A club's room is a channel: the approved `channel-chat` with its conversation. A club whose group chat is not in
    /// the list yet asks the server for it; without an answer nothing opens and the page says so.
    private func open(_ room: Room, club: U3ChannelLiveClub) {
        if let chat = room.chat {
            openChannel(chat)
            return
        }
        guard entering == nil else { return }
        entering = club.id
        // LATE L01-2: where the player is now. A late answer opens the chat only on this same page, never over the
        // tab or page the player moved to while it was asked.
        let root: String = session.rootID
        let depth: [String] = session.stack
        Task { @MainActor in
            let id = await store.clubChat(club.id)
            entering = nil
            guard session.rootID == root, session.stack == depth else {
                if id != nil { await store.load(force: true) }
                return
            }
            guard let id else {
                session.toast(Self.chatNotOpened)
                return
            }
            place.open("channel-chat", U3ChannelLiveRules.clubChatRoute(id))
            await store.load(force: true)
        }
    }

    private func openChannel(_ chat: U3ChannelLiveChat) {
        store.opened(chat.id)
        place.open("channel-chat", chat.route)
    }

    private func roomMenu(_ chat: U3ChannelLiveChat) -> [L01ChanLiftItem] {
        var items = [L01ChanLiftItem(title: Self.markRead, symbol: "checkmark") { read(chat) }]
        if chat.canMute {
            items.append(chat.muted
                ? L01ChanLiftItem(title: CheinCopy(zh: "恢复提醒", en: "Unmute channel"), symbol: "bell") { mute(chat, false) }
                : L01ChanLiftItem(title: CheinCopy(zh: "静音频道", en: "Mute channel"), symbol: "bell.slash") { mute(chat, true) })
        }
        return items
    }

    private func clubMenu(_ club: U3ChannelLiveClub) -> [L01ChanLiftItem] {
        let list = Rules.rooms(chats, clubID: club.id)
        let silent = isMuted(list)
        var items = [
            L01ChanLiftItem(title: CheinCopy(zh: "查看俱乐部主页", en: "View club page")) { place.open("club-detail", ["id": club.id]) },
            L01ChanLiftItem(title: CheinCopy(zh: "活动与日历", en: "Events and calendar")) { place.open("club-calendar", ["clubId": club.id]) },
            L01ChanLiftItem(title: CheinCopy(zh: "邀请好友", en: "Invite friends")) { invited = club }
        ]
        if list.contains(where: \.canMute) {
            items.append(L01ChanLiftItem(title: silent ? CheinCopy(zh: "恢复通知", en: "Restore notifications") : CheinCopy(zh: "服务器免打扰", en: "Server Do Not Disturb")) {
                mute(list.filter { $0.canMute && $0.muted == silent }, !silent)
            })
        }
        if !list.isEmpty {
            items.append(L01ChanLiftItem(title: Self.markAllRead) { readAll(list) })
        }
        return items
    }

    // MARK: messages

    private var messages: some View {
        let all = Rules.messages(chats, clubs: store.clubIDs)
        let rows = all.filter { Rules.matches($0, chatQuery, blocked: blocked.ids) }
        let invites: [U3ChannelLiveInvite] = store.invites
        let entries: [U3ChannelLiveEntry] = Rules.entries(rows, invites.filter { Rules.matches($0, chatQuery) })
        return ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                L01ChanMessagesHead(write: { place.open("im-new", [:]) }, items: messagesMenu(all))
                if !store.signedIn {
                    L01ChanStateBox(symbol: "lock", title: CheinCopy(zh: "登录后查看消息", en: "Sign in to view messages"),
                                    actionTitle: CheinCopy(zh: "登录", en: "Sign in"), action: place.signIn)
                } else if store.chats == nil {
                    if let trouble = store.chatsTrouble { unread(trouble) } else { waiting }
                } else {
                    offlineBanner(top: CheinRadius.xs)
                    L01ChanSearch(placeholder: CheinCopy(zh: "搜索消息", en: "Search messages"), text: $chatQuery)
                        .padding(.horizontal, CheinRadius.s)
                        .padding(.top, CheinRadius.xs)
                        .padding(.bottom, 6)
                    if all.isEmpty, invites.isEmpty {
                        L01ChanStateBox(symbol: "bubble.left.and.bubble.right", title: CheinCopy(zh: "还没有消息", en: "No messages yet"))
                            .padding(.top, Self.stateClearance)
                    } else if entries.isEmpty {
                        L01ChanStateBox(symbol: "magnifyingglass", title: CheinCopy(zh: "没有找到相关消息", en: "No matching messages found"),
                                        detail: CheinCopy(zh: "换个关键词试试", en: "Try another keyword"))
                            .padding(.top, Self.stateClearance)
                    } else {
                        list(entries)
                    }
                }
            }
            .padding(.bottom, place.bottom + CheinSpace.sectionTop)
            .animation(reduce ? nil : CheinMotion.push, value: entries.map(\.id))
        }
        .scrollDismissesKeyboard(.immediately)
        .refreshable { await pull() }
    }

    private func list(_ rows: [U3ChannelLiveEntry]) -> some View {
        LazyVStack(spacing: 2) {
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, entry in
                L01ChanEntrance(delay: Double(min(index, 8)) * 0.028) {
                    row(entry)
                }
                .transition(.asymmetric(insertion: .opacity, removal: .opacity.combined(with: .move(edge: .leading))))
            }
        }
        .padding(.horizontal, CheinRadius.xs)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(CheinCopy(zh: "消息", en: "Messages").text(lang)))
    }

    @ViewBuilder
    private func row(_ entry: U3ChannelLiveEntry) -> some View {
        switch entry {
        case .chat(let chat):
            L01ChanSwipeRow(id: String(chat.id), acts: swipeActs(chat), openRow: $openRow, onTap: { open(chat) },
                            onHold: { session.menu = holdMenu(chat) }) {
                L01ChanMessageRow(item: item(chat), count: chat.unread, muted: chat.muted, status: nil)
            }
        case .invite(let invite):
            // Answering and withdrawing live on the invitation page; the row only opens it.
            L01ChanSwipeRow(id: entry.id, acts: [], openRow: $openRow, onTap: { open(invite) },
                            onHold: { session.menu = holdMenu(invite) }) {
                L01ChanMessageRow(item: item(invite), count: 0, muted: false, status: Self.status(invite.status))
            }
        }
    }

    /// zz-messages.js rowParts: the other side's letter with a people (received) or paper plane (sent) badge, 邀请 or
    /// 已发送, 邀请你合作 · 主题 and the status chip.
    private func item(_ invite: U3ChannelLiveInvite) -> L01ChanItem {
        let title = Rules.title(invite)
        let received = invite.box == .received
        return L01ChanItem(
            id: invite.id, kind: received ? .invite : .outvite, title: title, body: Rules.line(invite), time: Rules.time(invite.at),
            glyph: Rules.letter(title, lang), tint: tint(invite.partner.isEmpty ? invite.id : invite.partner),
            badge: received ? "person.2.fill" : "paperplane.fill",
            badgeTint: received ? CheinColor.strong : CheinColor.secondaryFill,
            tag: Rules.tag(invite)
        )
    }

    /// The server's status as the row's chip; an unknown status shows none.
    static func status(_ status: U3ChannelLiveInvite.Status?) -> L01ChanStatus? {
        guard let status else { return nil }
        switch status {
        case .pending: return .wait
        case .accepted: return .accepted
        case .declined: return .declined
        case .canceled: return .canceled
        case .replaced: return .replaced
        case .expired: return .expired
        }
    }

    private func holdMenu(_ invite: U3ChannelLiveInvite) -> L01Menu {
        L01Menu(title: Rules.title(invite), items: [
            L01MenuItem(title: CheinCopy(zh: "查看邀请", en: "View invite")) { open(invite) }
        ])
    }

    private func open(_ invite: U3ChannelLiveInvite) {
        guard let page = store.invitePage(invite) else { return }
        openRow = nil
        openInvite = InvitePage(id: invite.id, page: page)
    }

    private func item(_ chat: U3ChannelLiveChat) -> L01ChanItem {
        let title = Rules.title(chat)
        let system = chat.kind == .system
        return L01ChanItem(
            id: String(chat.id), kind: .conv, title: title, body: Rules.line(chat, blocked: blocked.ids), time: Rules.time(chat.at),
            glyph: Rules.letter(title, lang),
            tint: system ? CheinColor.secondaryFill : chat.peerID.map { L01ChanLook.person(memberID: $0) } ?? tint(String(chat.id)),
            symbol: system ? "bell.fill" : nil, avatar: system ? nil : chat.avatar
        )
    }

    private var waiting: some View {
        ProgressView()
            .frame(maxWidth: .infinity)
            .padding(.top, CheinSpace.rowHeight)
            .accessibilityLabel(Text(CheinCopy(zh: "正在加载", en: "Loading").text(lang)))
    }

    private func unread(_ trouble: U3ChannelLiveStore.Trouble) -> some View {
        L01ChanStateBox(
            symbol: trouble == .offline ? "wifi.slash" : "exclamationmark.triangle",
            title: trouble == .offline ? CheinCopy(zh: "网络未连接", en: "No connection") : CheinCopy(zh: "消息加载失败", en: "Couldn’t load messages"),
            detail: Self.networkLine,
            actionTitle: CheinCopy(zh: "重试", en: "Retry")
        ) { read(force: true) }
        .padding(.top, Self.stateClearance)
    }

    /// The 消息 empty state's room above the symbol (L06StateBox: 28 + 28 pt), so the two rings around the 64 pt tile
    /// stay clear of the search field and the 消息 title; the box itself brings `CheinSpace.sectionTop`.
    static let stateClearance: CGFloat = CheinRadius.l * 2 - CheinSpace.sectionTop
    /// The failed list's second line, the same sentence as the L06 pages (`L06StateCopy.network`; L01Frame cannot import
    /// L06Messages).
    static let networkLine = CheinCopy(zh: "网络异常，请稍后重试", en: "Network error. Please try again later.")

    @ViewBuilder
    private func offlineBanner(top: CGFloat) -> some View {
        if store.isOffline, appOfflineBar == nil {
            L01ChanBanner(text: CheinCopy(zh: "网络未连接，显示的是缓存内容", en: "No connection; showing cached content"))
                .padding(.horizontal, CheinRadius.s)
                .padding(.top, top)
        }
    }

    private func messagesMenu(_ list: [U3ChannelLiveChat]) -> [L01ChanLiftItem] {
        guard store.signedIn else { return [] }
        return [
            L01ChanLiftItem(title: Self.markAllRead) { readAll(list) },
            L01ChanLiftItem(title: CheinCopy(zh: "消息通知设置", en: "Message notification settings")) { place.open("notify-settings", [:]) },
            L01ChanLiftItem(title: CheinCopy(zh: "黑名单", en: "Blocked")) { place.open("blocked-users", [:]) }
        ] + (L01Live.helpEntryOpen("report-list")
            ? [L01ChanLiftItem(title: CheinCopy(zh: "我的举报", en: "My reports")) { place.open("report-list", [:]) }]
            : [])
    }

    private func swipeActs(_ chat: U3ChannelLiveChat) -> [L01ChanAct] {
        var acts = [L01ChanAct(title: CheinCopy(zh: "标已读", en: "Mark read"), symbol: "checkmark", fill: CheinColor.swipePin) { read(chat) }]
        if chat.canMute {
            acts.append(L01ChanAct(title: muteTitle(chat), symbol: chat.muted ? "bell.fill" : "bell.slash.fill",
                                   fill: CheinColor.swipeMute) { mute(chat, !chat.muted) })
        }
        if chat.canRemove {
            acts.append(L01ChanAct(title: CheinCopy(zh: "删除", en: "Delete"), symbol: "trash.fill", fill: CheinColor.swipeDelete) { askRemove(chat) })
        }
        return acts
    }

    private func holdMenu(_ chat: U3ChannelLiveChat) -> L01Menu {
        var items = [
            L01MenuItem(title: CheinCopy(zh: "打开会话", en: "Open conversation")) { open(chat) },
            L01MenuItem(title: Self.markRead) { read(chat) }
        ]
        if chat.canMute { items.append(L01MenuItem(title: muteTitle(chat)) { mute(chat, !chat.muted) }) }
        if chat.canRemove {
            items.append(L01MenuItem(title: CheinCopy(zh: "删除会话", en: "Delete conversation"), destructive: true) { askRemove(chat) })
        }
        return L01Menu(title: Rules.title(chat), items: items)
    }

    /// The 消息 list holds direct, team and group chats, not channels: the English word names no channel here.
    private func muteTitle(_ chat: U3ChannelLiveChat) -> CheinCopy {
        chat.muted ? Self.unmute : CheinCopy(zh: "免打扰", en: "Do Not Disturb")
    }

    static let unmute = CheinCopy(zh: "恢复提醒", en: "Unmute")

    // MARK: actions

    private func open(_ chat: U3ChannelLiveChat) {
        store.opened(chat.id)
        place.open("im-chat", chat.route)
    }

    private func read(_ chat: U3ChannelLiveChat) { readAll([chat], done: CheinCopy(zh: "已标为已读", en: "Marked as read")) }

    private func readAll(_ list: [U3ChannelLiveChat], done: CheinCopy = CheinCopy(zh: "已全部标为已读", en: "All marked as read")) {
        run(done) {
            var all: U3ChannelLiveWrite = .done
            for chat in list where chat.unread > 0 {
                let one: U3ChannelLiveWrite = await store.markReadOutcome(chat.id)
                all = .worst(all, one)
            }
            return all
        }
    }

    private func mute(_ chat: U3ChannelLiveChat, _ muted: Bool) { mute([chat], muted) }

    private func mute(_ list: [U3ChannelLiveChat], _ muted: Bool) {
        run(muted ? CheinCopy(zh: "已开启免打扰", en: "Do Not Disturb on") : CheinCopy(zh: "已关闭免打扰", en: "Do Not Disturb off")) {
            var all: U3ChannelLiveWrite = .done
            for chat in list {
                let one: U3ChannelLiveWrite = await store.setMutedOutcome(muted, chat.id)
                all = .worst(all, one)
            }
            return all
        }
    }

    private func askRemove(_ chat: U3ChannelLiveChat) {
        session.askConfirm(L01Ask(
            title: CheinCopy(zh: "删除这个会话？", en: "Delete this conversation?"),
            message: CheinCopy(zh: "有新消息时会再次出现。", en: "It'll come back when there's a new message."),
            confirm: CheinCopy(zh: "删除", en: "Delete"),
            destructive: true,
            action: { run(CheinCopy(zh: "已删除", en: "Deleted")) { await store.removeOutcome(chat.id) } }
        ))
    }

    /// The result is said after the server's answer; the row itself changes at once. No answer is said as not confirmed.
    private func run(_ done: CheinCopy, _ work: @escaping @MainActor () async -> U3ChannelLiveWrite) {
        Task { @MainActor in
            switch await work() {
            case .done: session.toast(done)
            case .refused: session.toast(CheinCopy(zh: "操作失败，请重试", en: "That didn’t work. Try again."))
            case .unconfirmed: session.toast(Self.unconfirmed)
            case .gone: break
            }
        }
    }

    static let unconfirmed = CheinCopy(zh: "尚未确认，下拉刷新查看", en: "Not confirmed yet. Pull to refresh.")

    private func present(_ next: L01ChanLift) {
        guard !next.items.isEmpty else { return }
        if next.preview != nil { lifts += 1 }
        openRow = nil
        lift = next
    }

    // MARK: invite

    private func inviteSheet(_ club: U3ChannelLiveClub) -> some View {
        let members = Rules.members(club.members).text(lang)
        let link = Rules.link(clubID: club.id)
        return CheinShareSheet(
            name: club.name,
            text: members.isEmpty ? club.name : "\(club.name) · \(members)",
            link: link,
            friend: CheinSendToChatRequest(kind: .club, id: club.id, title: club.name, line: members,
                                           picture: (club.logo ?? club.cover)?.absoluteString, link: link),
            onCopied: {
                invited = nil
                session.toast(CheinShareTargets.copied)
            },
            close: { invited = nil }
        )
    }

    // MARK: small

    private static let invite = CheinCopy(zh: "邀请", en: "Invite")
    static let chatNotOpened = CheinCopy(zh: "群聊暂时无法打开", en: "Can't open the group chat")
    private static let markRead = CheinCopy(zh: "标为已读", en: "Mark as read")
    private static let markAllRead = CheinCopy(zh: "全部标为已读", en: "Mark all as read")

    private func club(_ id: String) -> U3ChannelLiveClub? { clubs.first { $0.id == id } }
    private func copy(_ club: U3ChannelLiveClub) -> CheinCopy { CheinCopy(zh: club.name, en: club.name) }
    private func unread(_ chat: U3ChannelLiveChat?) -> Int { chat.map { Rules.unread([$0]) } ?? 0 }
    /// Every chat of the server is muted.
    private func isMuted(_ list: [U3ChannelLiveChat]) -> Bool { !list.isEmpty && list.allSatisfy(\.muted) }

    /// The approved page's tints for a server or person without a picture.
    private func tint(_ id: String) -> Color { L01ChanLook.tint("c\(Rules.tintIndex(id) + 1)") }
}

/// The channel tab of the signed-in app and of a guest.
struct U3ChannelLiveRoot: View {
    @EnvironmentObject private var session: L01Session

    var body: some View {
        U3ChannelLivePage(place: U3ChannelLivePage.Place(
            backTitle: session.channelFromClub ? CheinCopy(zh: "俱乐部", en: "Club") : nil,
            backLabel: CheinCopy(zh: "返回俱乐部", en: "Back to club"),
            back: { session.open("clubs") },
            open: { session.open($0, params: $1) },
            signIn: { session.open("login") },
            discover: { session.open("clubs") },
            // club-links-1224: no 创建俱乐部 on the rail where creating a club is closed.
            create: Self.create(open: L01Live.clubHostingOpen) { session.open("club-create") },
            bottom: CheinSpace.rowHeight * 2
        ))
        // The lists scroll inside the page, so the tab bar and the title stay.
        .onAppear { session.updateScroll(0) }
    }

    /// The rail's 创建俱乐部: `run` while hosting is open (`L01FrameData.l01ClubHostingOpen`), nil (no button) where closed.
    static func create(open: Bool, _ run: @escaping () -> Void) -> (() -> Void)? {
        open ? run : nil
    }
}
