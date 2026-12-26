import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute

/// 消息 — ONE continuous list (owner decision 12-12, proto/pages/channel/zz-messages.js):
/// DMs (incl. 城瘾小助手 / 城瘾官方), system notices, interactions, invitations received and everything you sent
/// with its delivery state, newest first. No tabs, no segmented control, no filter chips.
/// Swipe a row left for actions; long-press for the full action list.
/// The `outbox` catalog state is the same list, scrolled to and outlining the rows you sent.
@MainActor
struct IMListView: View {
    @EnvironmentObject private var session: L06Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinRootTab) private var rootTab
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    /// The device block list: a block redraws the live rows' lines at once, without a new read.
    @ObservedObject private var blocked = CheinBlocked.shared
    let state: String
    @State private var phase: String
    @State private var items: [L06IMListItem]
    @State private var gone: Set<String> = []
    @State private var query = ""
    @State private var openKey: String?
    @State private var inviteKey: String?
    @State private var sentKey: String?
    @State private var appeared = false
    @State private var refreshing = false
    @State private var spotlight = false
    @State private var inviteOpen = false
    @State private var alertsOn = false
    /// Live rows whose server write is running: one tap sends one request.
    @State private var writing: Set<String> = []
    @State private var readingAll = false
    /// Why the last live read failed; nil = no answer (the network line).
    @State private var loadRefusal: L06IMListRefusal?
    /// True when the app registered live data and the page opened in its normal state:
    /// the list shows the player's real conversations instead of the prototype seed.
    @State private var live: Bool
    /// Opened from the 消息请求 entry: lists only the stranger-DM requests (same page, `box=requests`).
    let requestsOnly: Bool

    init(state: String, params: [String: String] = [:]) {
        self.state = state
        self.requestsOnly = params["box"] == "requests"
        let liveData = state == "normal" && L06Live.data != nil
        _live = State(initialValue: liveData)
        _phase = State(initialValue: liveData ? "loading" : state)
        _items = State(initialValue: liveData ? [] : L06IMListSeed.items())
        _spotlight = State(initialValue: state == "outbox")
        _alertsOn = State(initialValue: state == "alert-on")
    }

    var body: some View {
        L06Page(title: requestsOnly ? L06IMRequests.title : CheinCopy(zh: "消息", en: "Messages"), settings: false, root: !requestsOnly, ownGlass: true, trailing: {
            if !requestsOnly {
            HStack(spacing: CheinRadius.xs) {
                L06IconButton(systemName: "pencil", label: CheinCopy(zh: "新消息", en: "New message"), glass: true) {
                    session.go(CheinLink.to("im-new"))
                }
                // QA-565: the bar is capped at .xLarge below, so at the accessibility sizes a long press names the icon.
                .accessibilityShowsLargeContentViewer { Label(CheinCopy(zh: "新消息", en: "New message").text(lang), systemImage: "pencil") }
                // QA-167: a system pull-down menu in the bar. The state-driven action sheet never presented from here.
                Menu {
                    // O6: keyed by title; the items are rebuilt with fresh UUIDs on every body of this list.
                    ForEach(moreItems, id: \.title) { item in
                        Button(item.title.text(lang), role: item.destructive ? .destructive : nil, action: item.action)
                    }
                } label: {
                    // Same face as L06IconButton(glass: true).
                    Image(systemName: "ellipsis")
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .background {
                            Circle()
                                .fill(.ultraThinMaterial)
                                .overlay(Circle().strokeBorder(CheinColor.textTertiary.opacity(0.5), lineWidth: 0.5))
                        }
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(Text(CheinCopy(zh: "更多", en: "More").text(lang)))
                .accessibilityShowsLargeContentViewer { Label(CheinCopy(zh: "更多", en: "More").text(lang), systemImage: "ellipsis") }
                .accessibilityIdentifier("im-list.more")
            }
            .dynamicTypeSize(typeSize.isAccessibilitySize ? .xLarge : typeSize)
            }
        }) {
            content
        }
        .overlay { sheets }
        .accessibilityHint(Text(CheinCopy(zh: "频道与消息", en: "Channels and messages").text(lang)))
        .task {
            guard live else { return }
            _ = await loadLive()
        }
    }

    // MARK: live data

    /// Reads the player's conversations. Returns true when the list is now current.
    @discardableResult
    private func loadLive() async -> Bool {
        guard let data = L06Live.data else { return false }
        L06IMListClock.live = true
        guard data.isSignedIn else {
            withAnimation(CheinMotion.push) {
                items = []
                phase = "signed-out"
            }
            return false
        }
        let result: CheinLoad<[L06LiveConversation]> = await data.conversations()
        switch result {
        case .loading:
            return false
        case .empty:
            loadRefusal = nil
            withAnimation(CheinMotion.push) {
                items = []
                gone = []
                phase = "normal"
            }
            return true
        case .loaded(let list):
            let next: [L06IMListItem] = list.map { Self.liveItem($0) }
            loadRefusal = nil
            withAnimation(CheinMotion.push) {
                items = next
                gone = []
                phase = "normal"
            }
            return true
        case .failed(let message):
            // A read refused for a lost sign-in is the signed-out page, never a network failure.
            guard data.isSignedIn else {
                withAnimation(CheinMotion.push) {
                    items = []
                    phase = "signed-out"
                }
                return false
            }
            loadRefusal = L06IMListLoadFailure.refusal(in: message)
            withAnimation(CheinMotion.push) {
                phase = items.isEmpty ? "error" : "refresh-error"
            }
            return false
        }
    }

    /// The English title of a chat the server names with its own fixed word (ImServiceImpl `counterpartyOf`: 系统通知,
    /// 官方客服, 玩家队伍, 附近的局, 群聊). Only for chats a person does not name; a player's nickname stays as sent.
    nonisolated static func serverTitleEnglish(_ name: String, kind: L06LiveConversationKind) -> String {
        switch (kind, name) {
        case (.system, "系统通知"): return "Chein Assistant"
        case (.merchant, "官方客服"): return "Customer service"
        case (.group, "群聊"): return "Group chat"
        case (.group, "玩家队伍"): return "Team chat"
        case (.group, "附近的局"): return "Nearby session"
        default: return name
        }
    }

    private static func liveItem(_ conversation: L06LiveConversation) -> L06IMListItem {
        // The second line is the last message (`conversation.line`), never the kind of chat.
        let fallback: CheinCopy
        switch conversation.kind {
        case .system: fallback = CheinCopy(zh: "城瘾小助手", en: "Chein Assistant")
        case .merchant: fallback = CheinCopy(zh: "商家", en: "Merchant")
        case .group: fallback = CheinCopy(zh: "群聊", en: "Group chat")
        case .direct: fallback = CheinCopy(zh: "城瘾玩家", en: "Chein player")
        case .other: fallback = CheinCopy(zh: "会话", en: "Conversation")
        }
        let name: String = conversation.title.trimmingCharacters(in: .whitespacesAndNewlines)
        let title: CheinCopy = name.isEmpty ? fallback : CheinCopy(zh: name, en: Self.serverTitleEnglish(name, kind: conversation.kind))
        let face: L06IMListFace
        if conversation.kind == .system {
            face = .symbol("bell", CheinColor.secondaryFill)
        } else {
            // A direct chat takes the other person's colour (as in the chat); other chats their conversation's.
            let color = conversation.kind == .direct && (conversation.peerID ?? 0) > 0
                ? L06Lists.personColor(memberID: conversation.peerID ?? 0)
                : L06Lists.groupColors[Int(conversation.id.magnitude % UInt(L06Lists.groupColors.count))]
            face = .letter(String(title.zh.prefix(1)), color)
        }
        let peer: String = conversation.peerID.map { "u\($0)" } ?? ""
        var context: [String: String] = ["peer": peer, "conversation": String(conversation.id)]
        // The chat opens in its own look at once: rows for a group, bubbles for one person.
        if let kind = U3ChatLiveKind(conversation.kind) { context["kind"] = kind.rawValue }
        if conversation.isRequest {
            context["request"] = "1"
            context["name"] = title.zh
        }
        return L06IMListItem(id: "live:\(conversation.id)", kind: .conv, at: conversation.lastAt ?? Date.distantPast,
                             title: title, preview: nil, line: conversation.line, face: face,
                             unread: conversation.unread, muted: conversation.muted,
                             system: conversation.kind == .system, person: peer,
                             route: L06IMListRoute(page: "im-chat", context: context), request: conversation.isRequest)
    }

    // MARK: states

    @ViewBuilder
    private var content: some View {
        switch phase {
        case "signed-out":
            // im-list.js signed-out: `ui.empty({ icon: 'lock', title: '登录后查看消息', action: 登录 })`, nothing else.
            ScrollView {
                L06StateBox(icon: "lock", title: CheinCopy(zh: "登录后查看消息", en: "Sign in to view messages"), actionTitle: CheinCopy(zh: "登录", en: "Sign in")) {
                    session.go(CheinLink.to("login"))
                }
            }
            .transition(.opacity)
        case "loading":
            // `ui.skeleton('list')` with 60 pt circles.
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    L06ListSkeleton()
                }
            }
            .scrollDisabled(true)
            .transition(.opacity)
        case "error":
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    L06StateBox(icon: "exclamationmark.triangle", title: CheinCopy(zh: "消息加载失败", en: "Couldn’t load messages"), detail: Self.errorLine(loadRefusal), actionTitle: CheinCopy(zh: "重试", en: "Retry")) {
                        reload()
                    }
                }
            }
            .transition(.opacity)
        default:
            list
        }
    }

    private var visible: [L06IMListItem] {
        if phase == "empty" { return [] }
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let ids = blocked.ids
        return items
            .map { $0.resolved(blocked: ids) }
            .filter { !gone.contains($0.id) && inBox($0) && $0.matches(needle) }
            .sorted { $0.at > $1.at }
    }

    /// Everything is in the one list, except message requests: they have their own list.
    private func inBox(_ item: L06IMListItem) -> Bool { item.request == requestsOnly }

    private var hasAny: Bool {
        if phase == "empty" { return false }
        return items.contains { !gone.contains($0.id) && inBox($0) }
    }

    private var pendingRequests: [L06IMListItem] {
        guard phase != "empty", L06IMRequests.shown(live: live) else { return [] }
        return items.filter { !gone.contains($0.id) && $0.request }.sorted { $0.at > $1.at }
    }

    private var list: some View {
        let rows = visible
        return ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    if requestsOnly {
                        merchantStrip
                        banners
                    } else {
                        // The banners (`ui.offline()`) first, then the merchant strip.
                        banners
                        merchantStrip
                        if !pendingRequests.isEmpty {
                            L06IMRequests.Entry(requests: pendingRequests) {
                                session.go(CheinLink.to("im-list"), context: ["box": "requests"])
                            }
                        }
                    }
                    if !hasAny {
                        empty
                    } else if rows.isEmpty {
                        noMatch
                    } else {
                        ForEach(Array(rows.enumerated()), id: \.element.id) { index, item in
                            row(item, index: index)
                                .id(item.id)
                        }
                    }
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
            .scrollDismissesKeyboard(.immediately)
            .refreshable { await pullRefresh() }
            .onAppear {
                Task { @MainActor in
                    appeared = true
                    guard state == "outbox" else { return }
                    try? await Task.sleep(for: .milliseconds(420))
                    if let first = visible.first(where: { $0.isSent }) {
                        withAnimation(CheinMotion.push) { proxy.scrollTo(first.id, anchor: .top) }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var merchantStrip: some View {
        let merchant = ["merchant", "invite-error", "alert-on", "alert-off", "alert-unsupported"].contains(phase)
        if merchant {
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                L06Label(CheinCopy(zh: "协作邀请", en: "Collaboration invites"), style: .subhead, weight: .bold)
                if phase == "invite-error" {
                    L06Banner(text: CheinCopy(zh: "邀请加载失败", en: "Couldn't load invitations"))
                }
                if phase == "alert-unsupported" {
                    L06Banner(text: CheinCopy(zh: "当前微信版本不支持邀约提醒", en: "This WeChat version doesn't support invitation alerts"))
                }
                Toggle(isOn: Binding(get: { alertsOn || phase == "alert-on" }, set: { on in
                    guard phase != "alert-unsupported" else { return }
                    alertsOn = on
                    session.toast(on ? "已开启邀约提醒" : "未开启邀约提醒", on ? "Invitation alerts are on" : "Invitation alerts are off")
                })) {
                    L06Label(CheinCopy(zh: "邀约提醒", en: "Invitation alerts"))
                }
                .toggleStyle(CheinToggleStyle())
                .disabled(phase == "alert-unsupported")
                Button {
                    inviteOpen = true
                } label: {
                    L06Label(CheinCopy(zh: "外滩夜行 · 待确认", en: "Bund Night Walk · Pending"), style: .body, weight: .semibold)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                }
                .buttonStyle(.plain)
                Button {
                    session.toast("预测待答在主办工具里", "Prediction replies live in the host tools")
                } label: {
                    L06Label(CheinCopy(zh: "预测待答", en: "Predictions waiting"), style: .footnote, color: CheinColor.textSecondary)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                }
                .buttonStyle(.plain)
            }
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            .padding(.horizontal, CheinSpace.side)
            .sheet(isPresented: $inviteOpen) {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    L06Label(CheinCopy(zh: "合作邀请", en: "Collaboration invite"), style: .title3, weight: .bold)
                    L06Label(CheinCopy(zh: "分成 7:3 · 承接第 3 站 · 有效期 48 小时", en: "Split 7:3 · Continues from stop 3 · Valid for 48 hours"))
                    CheinButton(CheinCopy(zh: "接受合作", en: "Accept collaboration").text(lang)) {
                        inviteOpen = false
                        session.toast("已接受", "Accepted")
                    }
                    CheinButton(CheinCopy(zh: "拒绝", en: "Decline").text(lang), kind: .secondary) { inviteOpen = false }
                    CheinButton(CheinCopy(zh: "关闭", en: "Close").text(lang), kind: .secondary) { inviteOpen = false }
                }
                .padding(CheinSpace.side)
                .cheinPresentation(.medium)
            }
        }
    }

    @ViewBuilder
    private var banners: some View {
        if phase == "offline" {
            L06OfflineBanner()
                .transition(.opacity)
        }
        if phase == "refresh-error" && !refreshing {
            L06Banner(text: CheinCopy(zh: "没刷新成功，显示的是之前的消息", en: "Refresh failed. Showing earlier messages"), actionTitle: CheinCopy(zh: "重试", en: "Retry")) {
                retryRefresh()
            }
            .padding(.bottom, CheinRadius.xs)
            .transition(.opacity)
        }
        if refreshing {
            HStack(spacing: CheinRadius.s) {
                ProgressView()
                    .tint(CheinColor.textSecondary)
                L06Label(CheinCopy(zh: "正在刷新消息", en: "Refreshing messages"), style: .footnote, color: CheinColor.textSecondary)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinHit.minimum)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinRadius.xs)
            .transition(.opacity)
        }
    }

    @ViewBuilder
    private var empty: some View {
        Group {
            if requestsOnly {
                L06StateBox(icon: "tray", title: CheinCopy(zh: "暂无请求", en: "No requests"))
            } else {
                // im-list.js empty: `ui.empty({ icon: 'bubble', title: '还没有消息', action: 去发现找人 → clubs tab })`.
                L06StateBox(icon: "bubble.left", title: CheinCopy(zh: "还没有消息", en: "No messages yet"), actionTitle: CheinCopy(zh: "去发现找人", en: "Find people")) {
                    if let rootTab { rootTab("clubs", nil, nil) } else { session.go("clubs") }
                }
            }
        }
        .transition(.opacity)
    }

    private var noMatch: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            L06Label(CheinCopy(zh: "没有找到相关消息", en: "No matching messages found"), style: .subhead, weight: .bold)
            L06Label(CheinCopy(zh: "换个关键词试试", en: "Try another keyword"), style: .footnote, color: CheinColor.textSecondary)
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.s)
    }

    // MARK: rows

    private func row(_ item: L06IMListItem, index: Int) -> some View {
        let key = item.id
        let shown = appeared || reduceMotion
        let delay = Double(min(index, 8)) * 0.028
        return L06IMListRow(
            item: item,
            actions: swipes(item),
            isOpen: openKey == key,
            highlighted: spotlight && item.isSent,
            onOpenChange: { open in
                if open {
                    openKey = key
                } else if openKey == key {
                    openKey = nil
                }
            },
            onTap: {
                openKey = nil
                open(key)
            },
            onHold: {
                openKey = nil
                hold(key)
            }
        )
        // Reference: a hairline between conversations, inset to start under the title column.
        .overlay(alignment: .top) {
            if index > 0 {
                CheinColor.separator
                    .frame(height: 0.5)
                    .padding(.leading, CheinSpace.side + L06IMListMetric.avatar + CheinRadius.s)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .opacity(shown ? 1 : 0)
        .offset(y: shown ? 0 : CheinRadius.xs)
        .animation(reduceMotion ? nil : CheinMotion.push.delay(delay), value: appeared)
        .transition(.asymmetric(insertion: .opacity, removal: .opacity.combined(with: .scale(scale: 0.98, anchor: .top))))
    }

    private func swipes(_ item: L06IMListItem) -> [L06IMListSwipe] {
        let key = item.id
        let read = L06IMListSwipe(id: "read", title: CheinCopy(zh: "标已读", en: "Mark read"), symbol: "checkmark", tint: CheinColor.swipePin) {
            markRead(key)
        }
        let delete = L06IMListSwipe(id: "delete", title: CheinCopy(zh: "删除", en: "Delete"), symbol: "trash", tint: CheinColor.destructive) {
            remove(key, confirm: item.kind == .conv)
        }
        switch item.kind {
        case .conv:
            let mute = L06IMListSwipe(id: "mute", title: item.muted ? CheinCopy(zh: "恢复提醒", en: "Unmute") : CheinCopy(zh: "免打扰", en: "Mute"), symbol: item.muted ? "bell" : "bell.slash", tint: CheinColor.secondaryFill) {
                toggleMute(key)
            }
            // A live row offers the server's writes (zz-messages.js: 标已读, 免打扰 / 恢复提醒, 删除), each only while its
            // route is open; the sample list keeps its local edits.
            if live { return Self.liveSwipes(offers(item), read: read, mute: mute, delete: delete) }
            return Self.offersLocalEdits(live: live) ? [read, mute, delete] : []
        case .note:
            return Self.offersLocalEdits(live: live) ? [read, delete] : []
        case .invite:
            if item.invite?.tone == .wait {
                let decline = L06IMListSwipe(id: "decline", title: CheinCopy(zh: "拒绝", en: "Decline"), symbol: "xmark", tint: CheinColor.secondaryFill) {
                    answer(key, ok: false)
                }
                let accept = L06IMListSwipe(id: "accept", title: CheinCopy(zh: "接受", en: "Accept"), symbol: "checkmark", tint: CheinColor.swipePin) {
                    answer(key, ok: true)
                }
                return [decline, accept]
            }
            return [delete]
        case .outvite:
            return [delete]
        case .sent:
            var list: [L06IMListSwipe] = []
            if item.delivery == .pending {
                list.append(L06IMListSwipe(id: "recall", title: CheinCopy(zh: "撤回", en: "Withdraw"), symbol: "arrow.uturn.backward", tint: CheinColor.secondaryFill) {
                    recall(key)
                })
            }
            if item.delivery == .failed {
                list.append(L06IMListSwipe(id: "resend", title: CheinCopy(zh: "重发", en: "Resend"), symbol: "arrow.clockwise", tint: CheinColor.swipePin) {
                    resend(key)
                })
            }
            list.append(delete)
            return list
        }
    }

    // MARK: tap

    private func open(_ key: String) {
        spotlight = false
        guard let item = items.first(where: { $0.id == key }) else { return }
        switch item.kind {
        case .conv:
            setUnread(key, 0)
            session.go(CheinLink.to("im-chat"), context: item.route?.context ?? ["peer": item.person])
        case .note:
            setUnread(key, 0)
            if let route = item.route {
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(80))
                    go(route)
                }
            }
        case .invite, .outvite:
            session.bump(.light)
            withAnimation(CheinMotion.sheet) { inviteKey = key }
        case .sent:
            if item.delivery == .failed {
                failedMenu(item)
            } else if item.sheet != nil {
                session.bump(.light)
                withAnimation(CheinMotion.sheet) { sentKey = key }
            } else if let route = item.route {
                go(route)
            }
        }
    }

    private func go(_ route: L06IMListRoute) {
        session.go(CheinLink.to(route.page), state: route.state, context: route.context)
    }

    private func failedMenu(_ item: L06IMListItem) {
        let key = item.id
        let person = item.person
        session.showMenu(CheinCopy(zh: "这条消息没有发送成功", en: "This message wasn't sent"), items: [
            L06MenuItem("重新发送", "Resend") { resend(key) },
            L06MenuItem("打开会话", "Open conversation") {
                session.go(CheinLink.to("im-chat"), context: ["peer": person])
            },
            L06MenuItem("删除", "Delete", destructive: true) { collapse(key) }
        ])
    }

    // MARK: long-press

    private func hold(_ key: String) {
        spotlight = false
        guard let item = items.first(where: { $0.id == key }) else { return }
        var list: [L06MenuItem] = []
        switch item.kind {
        case .conv:
            list = [L06MenuItem("打开会话", "Open conversation") { open(key) }]
            if live {
                // The long-press list of zz-messages.js: 打开会话, 标为已读, 免打扰 / 恢复提醒, 删除会话; only what the server offers.
                let can: L06IMListOffers = offers(item)
                if can.read { list.append(L06MenuItem("标为已读", "Mark as read") { markRead(key) }) }
                if can.mute { list.append(L06MenuItem(item.muted ? "恢复提醒" : "免打扰", item.muted ? "Unmute" : "Mute") { toggleMute(key) }) }
                if can.delete { list.append(L06MenuItem("删除会话", "Delete conversation", destructive: true) { remove(key, confirm: true) }) }
            }
            if !live {
                list.append(L06MenuItem("标为已读", "Mark as read") { markRead(key) })
                list.append(L06MenuItem(item.muted ? "恢复提醒" : "免打扰", item.muted ? "Unmute" : "Mute") { toggleMute(key) })
            }
            if Self.offersLocalEdits(live: live) {
                list.append(L06MenuItem("删除会话", "Delete conversation", destructive: true) { remove(key, confirm: true) })
            }
        case .note:
            list = [L06MenuItem("查看", "View") { open(key) }]
            if !live { list.append(L06MenuItem("标为已读", "Mark as read") { markRead(key) }) }
            if item.interaction {
                let person = item.person
                list.append(L06MenuItem("查看主页", "View profile") {
                    session.go(CheinLink.to("friend-profile"), context: ["person": person])
                })
            }
            if Self.offersLocalEdits(live: live) {
                list.append(L06MenuItem("删除", "Delete", destructive: true) { remove(key, confirm: true) })
            }
        case .invite:
            if item.invite?.tone == .wait {
                list = [
                    L06MenuItem("查看邀请", "View invite") { open(key) },
                    L06MenuItem("接受合作", "Accept collaboration") { answer(key, ok: true) },
                    L06MenuItem("拒绝", "Decline", destructive: true) { answer(key, ok: false) }
                ]
            } else {
                list = [
                    L06MenuItem("查看邀请", "View invite") { open(key) },
                    L06MenuItem("删除", "Delete", destructive: true) { remove(key, confirm: true) }
                ]
            }
        case .outvite:
            list = [
                L06MenuItem("查看邀请", "View invite") { open(key) },
                L06MenuItem("删除记录", "Delete record", destructive: true) { remove(key, confirm: true) }
            ]
        case .sent:
            list = [L06MenuItem("查看", "View") { open(key) }]
            if item.delivery == .pending {
                list.append(L06MenuItem("撤回邀请", "Withdraw invite") { recall(key) })
            }
            if item.delivery == .failed {
                list.append(L06MenuItem("重新发送", "Resend") { resend(key) })
            }
            list.append(L06MenuItem("删除记录", "Delete record", destructive: true) { remove(key, confirm: true) })
        }
        session.showMenu(item.title, items: list)
    }

    // MARK: actions

    private func setUnread(_ key: String, _ value: Int) {
        guard let index = items.firstIndex(where: { $0.id == key }) else { return }
        withAnimation(CheinMotion.glass) { items[index].unread = value }
    }

    private func markRead(_ key: String) {
        if live {
            write(key) { writer, id in await writer.imListMarkRead(conversationID: id) } done: {
                setUnread(key, 0)
                session.toast("已标为已读", "Marked as read", haptic: .selection)
            }
            return
        }
        setUnread(key, 0)
        session.toast("已标为已读", "Marked as read", haptic: .selection)
    }

    private func toggleMute(_ key: String) {
        if live {
            guard let item = items.first(where: { $0.id == key }), item.kind == .conv else { return }
            let target: Bool = !item.muted
            write(key) { writer, id in await writer.imListSetMuted(conversationID: id, muted: target) } done: {
                if let index = items.firstIndex(where: { $0.id == key }) {
                    withAnimation(CheinMotion.glass) { items[index].muted = target }
                }
                session.toast(target ? "已开启免打扰" : "已关闭免打扰", target ? "Muted" : "Unmuted", haptic: .selection)
            }
            return
        }
        guard let index = items.firstIndex(where: { $0.id == key }), items[index].kind == .conv else { return }
        withAnimation(CheinMotion.glass) { items[index].muted.toggle() }
        let muted = items[index].muted
        session.toast(muted ? "已开启免打扰" : "已关闭免打扰", muted ? "Muted" : "Unmuted", haptic: .selection)
    }

    private func readAll() {
        if live {
            liveReadAll()
            return
        }
        withAnimation(CheinMotion.glass) {
            for index in items.indices where items[index].kind == .conv || items[index].kind == .note {
                items[index].unread = 0
            }
        }
        session.toast("已全部标为已读", "All marked as read")
    }

    /// A conversation asks first (prototype msgxDel); long-press 删除 always asks (handoff/OPEN.md).
    private func remove(_ key: String, confirm: Bool) {
        guard let item = items.first(where: { $0.id == key }) else { return }
        guard confirm else {
            collapse(key)
            return
        }
        if item.kind == .conv {
            session.ask(CheinCopy(zh: "删除这个会话？", en: "Delete this conversation?"), message: CheinCopy(zh: "对方再发消息时，会话和历史消息会重新显示。", en: "It comes back with its history when they message you again."), confirm: CheinCopy(zh: "删除", en: "Delete")) {
                if live {
                    // Gone only after the server's answer, and without undo: the server has no way back.
                    write(key) { writer, id in await writer.imListDelete(conversationID: id) } done: {
                        if openKey == key { openKey = nil }
                        withAnimation(CheinMotion.swipeBackFinish) { _ = gone.insert(key) }
                        session.toast("已删除", "Deleted")
                    }
                    return
                }
                collapse(key)
            }
        } else {
            session.ask(CheinCopy(zh: "删除这条记录？", en: "Delete this item?"), confirm: CheinCopy(zh: "删除", en: "Delete")) {
                collapse(key)
            }
        }
    }

    /// The row collapses (`.msgx-item.out`), then 已删除 with 4 s of undo.
    private func collapse(_ key: String) {
        if openKey == key { openKey = nil }
        withAnimation(CheinMotion.swipeBackFinish) { _ = gone.insert(key) }
        session.offerUndo(CheinCopy(zh: "已删除", en: "Deleted")) {
            withAnimation(CheinMotion.push) { _ = gone.remove(key) }
        }
    }

    private func answer(_ key: String, ok: Bool) {
        guard let index = items.firstIndex(where: { $0.id == key }), items[index].kind == .invite, items[index].invite != nil else { return }
        withAnimation(CheinMotion.glass) {
            items[index].invite?.status = ok ? CheinCopy(zh: "已接受", en: "Accepted") : CheinCopy(zh: "已拒绝", en: "Declined")
            items[index].invite?.tone = ok ? .ok : .no
            items[index].unread = 0
        }
        session.toast(ok ? "已接受合作，主办方会收到通知" : "已拒绝邀请", ok ? "Partnership accepted; the host will be notified" : "Invite declined", haptic: ok ? .success : .warning)
        withAnimation(CheinMotion.sheet) { inviteKey = nil }
    }

    private func recall(_ key: String) {
        guard let index = items.firstIndex(where: { $0.id == key }), items[index].kind == .sent else { return }
        withAnimation(CheinMotion.glass) { items[index].delivery = .recalled }
        session.toast("已撤回邀请", "Invite withdrawn")
        withAnimation(CheinMotion.sheet) { sentKey = nil }
    }

    /// 发送中 → (0.9 s) 已送达; the row jumps to the top because it is now the newest.
    private func resend(_ key: String) {
        guard let index = items.firstIndex(where: { $0.id == key }), items[index].kind == .sent else { return }
        withAnimation(CheinMotion.push) {
            items[index].delivery = .sending
            items[index].at = L06IMListClock.now()
        }
        session.bump(.light)
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(900))
            guard let again = items.firstIndex(where: { $0.id == key }) else { return }
            withAnimation(CheinMotion.glass) { items[again].delivery = .delivered }
            session.toast("已发送", "Sent")
        }
    }

    /// The ⋯ menu. 黑名单 opens the blocked list (unblock from there). A live inbox shows 全部标为已读 only while the
    /// server can mark its loaded unread rows read (`L06IMListRowWriting.imListOffersReadAll`).
    private var moreItems: [L06MenuItem] {
        Self.morePages(live: live, readAll: live && !readingAll && rowWriter?.imListOffersReadAll == true).map { entry in
            switch entry {
            case "read-all": L06MenuItem("全部标为已读", "Mark all as read") { readAll() }
            case "notify-settings": L06MenuItem("消息通知设置", "Message notification settings") { session.go(CheinLink.to("notify-settings")) }
            case "social-privacy": L06MenuItem("私信与帖文隐私", "DM and post privacy") { session.go(CheinLink.to("social-privacy")) }
            case "blocked-users": L06MenuItem("黑名单", "Blocked") { session.go(CheinLink.to("blocked-users")) }
            default: L06MenuItem("我的举报", "My reports") { session.go(CheinLink.to("report-list")) }
            }
        }
    }

    /// The ⋯ entries in order. A live inbox leaves out 全部标为已读 (no server write) and 私信与帖文隐私: that page has no
    /// live data in 1.0 and would only say 暂时无法查看或修改隐私设置.
    static func morePages(live: Bool) -> [String] {
        live ? ["notify-settings", "blocked-users", "report-list"]
             : ["read-all", "notify-settings", "social-privacy", "blocked-users", "report-list"]
    }

    /// A live inbox shows 全部标为已读 first when the server can mark its loaded unread rows read.
    static func morePages(live: Bool, readAll: Bool) -> [String] {
        let pages: [String] = morePages(live: live)
        guard live, readAll else { return pages }
        return ["read-all"] + pages
    }

    /// Mark read, mute and delete change only the local rows: the sample list has them, a live inbox does not.
    static func offersLocalEdits(live: Bool) -> Bool { !live }

    // MARK: live row writes (old screen: MessagingHomeView.rowSwipeActions)

    private var rowWriter: (any L06IMListRowWriting)? { L06Live.data as? any L06IMListRowWriting }

    private static func conversationID(_ key: String) -> Int? {
        guard key.hasPrefix("live:"), let id = Int(key.dropFirst(5)), id > 0 else { return nil }
        return id
    }

    /// What the server offers on this live row now; a message request and a closed route offer nothing.
    private func offers(_ item: L06IMListItem) -> L06IMListOffers {
        guard live, !item.request, let id = Self.conversationID(item.id), let writer = rowWriter else { return .none }
        return writer.imListOffers(conversationID: id)
    }

    /// The swipe panel in the order the approved page draws it, without the actions the server does not offer.
    static func liveSwipes(_ offers: L06IMListOffers, read: L06IMListSwipe, mute: L06IMListSwipe, delete: L06IMListSwipe) -> [L06IMListSwipe] {
        var list: [L06IMListSwipe] = []
        if offers.read { list.append(read) }
        if offers.mute { list.append(mute) }
        if offers.delete { list.append(delete) }
        return list
    }

    /// One server write for a live row. `done` runs only on the server's yes; a refusal keeps its sentence on the
    /// Chinese page; no answer is "not confirmed" and the list is read again, as is every other end.
    private func write(_ key: String, _ send: @escaping (any L06IMListRowWriting, Int) async -> CheinSafetyResult, done: @escaping () -> Void) {
        guard let id = Self.conversationID(key), let writer = rowWriter, !readingAll, !writing.contains(key) else { return }
        writing.insert(key)
        Task { @MainActor in
            let result: CheinSafetyResult = await send(writer, id)
            writing.remove(key)
            if result == .done {
                done()
            } else {
                let line = CheinSafety.failureText(result)
                session.toast(CheinCopy(zh: line.zh, en: line.en), haptic: .warning)
            }
            _ = await loadLive()
        }
    }

    private func liveReadAll() {
        guard let writer = rowWriter, !readingAll, writing.isEmpty else { return }
        readingAll = true
        Task { @MainActor in
            let result: L06IMListReadAllResult = await writer.imListReadAll()
            readingAll = false
            let confirmed: Set<String> = Set(result.readIDs.map { "live:\($0)" })
            if !confirmed.isEmpty {
                withAnimation(CheinMotion.glass) {
                    for index in items.indices where confirmed.contains(items[index].id) { items[index].unread = 0 }
                }
            }
            let line: CheinCopy = Self.readAllLine(result)
            session.toast(line, haptic: result.isComplete ? .success : .warning)
            _ = await loadLive()
        }
    }

    /// What 全部标为已读 says: done only for what the server confirmed.
    static func readAllLine(_ result: L06IMListReadAllResult) -> CheinCopy {
        if result.signedOut { return CheinCopy(zh: "请先登录", en: "Sign in first") }
        if result.unconfirmed > 0 { return CheinCopy(zh: "暂时无法确认结果", en: "Result not confirmed") }
        if result.isComplete { return CheinCopy(zh: "已全部标为已读", en: "All marked as read") }
        if result.readIDs.isEmpty { return CheinCopy(zh: "没有提交成功，请稍后再试", en: "That didn't go through. Try again later.") }
        return CheinCopy(zh: "部分会话没有标为已读", en: "Some conversations weren't marked as read")
    }

    /// The line under 消息加载失败: the server's own sentence on the Chinese page when it refused, our line otherwise.
    static func errorLine(_ refusal: L06IMListRefusal?) -> CheinCopy {
        guard let refusal else { return L06StateCopy.network }
        let own = CheinCopy(zh: "暂时无法查看消息", en: "Messages can't be shown right now.")
        guard let sentence = CheinSafety.serverSentence(refusal.message) else { return own }
        return CheinCopy(zh: sentence, en: own.en)
    }

    private func pullRefresh() async {
        if live {
            if await loadLive() { session.toast("已是最新", "Up to date") }
            return
        }
        try? await Task.sleep(for: .milliseconds(900))
        if phase == "offline" {
            session.toast("网络未连接，显示的是缓存内容", "You're offline. Showing saved content", haptic: .warning)
            return
        }
        if phase == "refresh-error" {
            withAnimation(CheinMotion.push) { phase = "normal" }
        }
        session.toast("已是最新", "Up to date")
    }

    private func retryRefresh() {
        withAnimation(CheinMotion.push) { refreshing = true }
        if live {
            Task { @MainActor in
                let fresh = await loadLive()
                withAnimation(CheinMotion.push) { refreshing = false }
                if fresh { session.toast("已是最新", "Up to date") }
            }
            return
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(900))
            withAnimation(CheinMotion.push) {
                refreshing = false
                phase = "normal"
            }
            session.toast("已是最新", "Up to date")
        }
    }

    private func reload() {
        withAnimation(CheinMotion.push) { phase = "loading" }
        appeared = false
        if live {
            Task { @MainActor in
                _ = await loadLive()
                appeared = true
            }
            return
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(700))
            withAnimation(CheinMotion.push) { phase = "normal" }
        }
    }

    // MARK: sheets

    @ViewBuilder
    private var sheets: some View {
        if let key = inviteKey, let item = items.first(where: { $0.id == key }), let invite = item.invite {
            L06SheetSurface(title: CheinCopy(zh: "合作邀请", en: "Collaboration invite"), onClose: { inviteKey = nil }) {
                inviteSheet(item, invite: invite)
            }
            .transition(.opacity)
        } else if let key = sentKey, let item = items.first(where: { $0.id == key }), let sheet = item.sheet {
            L06SheetSurface(title: sheet.title, onClose: { sentKey = nil }) {
                sentSheet(item, sheet: sheet)
            }
            .transition(.opacity)
        }
    }

    /// The invite sheet from im-list.js, reused by the consolidated list.
    /// im-list.js invite sheet: the topic whose title starts like the invite's topic, else `P.data.activities[0].img`.
    static func inviteCover(_ topic: String) -> String {
        let covers: [(String, String)] = [("街头", "flavor-tour.jpg"), ("苏州", "shanghai-slice.jpg"), ("高温", "heat-escape.jpg"), ("反预", "treasure-hunter.jpg"), ("中年", "midlife-day.jpg"), ("城市", "city-camera.jpg")]
        return covers.first { topic.contains($0.0) }?.1 ?? "fe-night.jpg"
    }

    private func inviteSheet(_ item: L06IMListItem, invite: L06IMListInvite) -> some View {
        let key = item.id
        let incoming = item.kind == .invite
        let pending = incoming && invite.tone == .wait
        return VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            HStack(spacing: CheinRadius.xs) {
                Text(invite.status.text(lang))
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(invite.tone.ink)
                    .padding(.horizontal, CheinRadius.xs * 0.75)
                    .padding(.vertical, 2)
                    .background(invite.tone.fill, in: CheinRadius.continuous(CheinRadius.xs * 0.625))
                    .fixedSize()
                L06Label(CheinCopy(zh: incoming ? "来自 \(item.title.zh)" : "发给 \(item.title.zh)", en: incoming ? "From \(item.title.en)" : "Sent to \(item.title.en)"), style: .footnote, color: CheinColor.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            Button {
                inviteKey = nil
                session.go(CheinLink.to("topic-detail"), context: ["topic": invite.topicID], zoom: true)
            } label: {
                VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                    Spacer(minLength: 0)
                    L06Label(CheinCopy(zh: "\(invite.date.zh) 起", en: "From \(invite.date.en)"), style: .footnote, color: CheinColor.textSecondary)
                    L06Label(invite.topic, style: .title3, weight: .bold)
                }
                .padding(.horizontal, CheinSpace.side - 2)
                .padding(.bottom, CheinRadius.s)
                .frame(maxWidth: .infinity, alignment: .bottomLeading)
                .frame(height: 150)
                .background {
                    // `.pcard` 150 pt: the matched topic's cover (else 外滩夜行's), 35% → 78% black scrim.
                    ZStack {
                        item.faceTint
                        CheinPicture(Self.inviteCover(invite.topic.zh))
                        LinearGradient(stops: [
                            .init(color: CheinColor.ground.opacity(0), location: 0.35),
                            .init(color: CheinColor.ground.opacity(0.78), location: 1)
                        ], startPoint: .top, endPoint: .bottom)
                    }
                    .clipShape(CheinRadius.continuous(CheinRadius.card))
                }
            }
            .buttonStyle(L06PressStyle())
            .accessibilityLabel(Text(CheinCopy(zh: "查看主题 \(invite.topic.zh)", en: "View theme \(invite.topic.en)").text(lang)))
            if let message = invite.message {
                L06Label(message, style: .subhead, color: CheinColor.textSecondary)
                    .padding(CheinSpace.side)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            } else {
                L06Label(CheinCopy(zh: "分成 7:3 · 承接第 3 站 · 有效期 48 小时", en: "Split 7:3 · Continues from stop 3 · Valid for 48 hours"), style: .footnote, color: CheinColor.textTertiary)
            }
            if pending {
                HStack(spacing: CheinRadius.s) {
                    CheinButton(CheinCopy(zh: "拒绝", en: "Decline").text(lang), kind: .secondary, haptic: .warning) {
                        answer(key, ok: false)
                    }
                    CheinButton(CheinCopy(zh: "接受合作", en: "Accept collaboration").text(lang), haptic: .success) {
                        answer(key, ok: true)
                    }
                }
            } else {
                CheinButton(CheinCopy(zh: "关闭", en: "Close").text(lang), kind: .secondary, haptic: .selection) {
                    withAnimation(CheinMotion.sheet) { inviteKey = nil }
                }
            }
        }
    }

    /// The action sheet a pending / withdrawn sent invite opens (title + message + 再提醒一次 / 撤回邀请 or 删除记录).
    private func sentSheet(_ item: L06IMListItem, sheet: L06IMListSentSheet) -> some View {
        let key = item.id
        let pending = item.delivery == .pending
        return VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            if pending {
                L06Label(sheet.message, style: .subhead, color: CheinColor.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                CheinButton(CheinCopy(zh: "再提醒一次", en: "Remind again").text(lang), haptic: .success) {
                    withAnimation(CheinMotion.sheet) { sentKey = nil }
                    session.toast("已再次提醒", "Reminder sent again")
                }
                destructivePill(CheinCopy(zh: "撤回邀请", en: "Withdraw invite")) {
                    recall(key)
                }
            } else {
                destructivePill(CheinCopy(zh: "删除记录", en: "Delete record")) {
                    withAnimation(CheinMotion.sheet) { sentKey = nil }
                    collapse(key)
                }
            }
            CheinButton(CheinCopy(zh: "取消", en: "Cancel").text(lang), kind: .secondary, haptic: .selection) {
                withAnimation(CheinMotion.sheet) { sentKey = nil }
            }
        }
    }

    private func destructivePill(_ title: CheinCopy, action: @escaping () -> Void) -> some View {
        return Button(action: action) {
            L06Label(title, style: .body, weight: .semibold, color: CheinColor.destructive, alignment: .center)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .background(CheinColor.surface, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(L06PressStyle())
        .accessibilityLabel(Text(title.text(lang)))
    }
}

private extension L06IMListItem {
    /// Tint for the invite sheet's topic card: the club avatar colour.
    var faceTint: Color {
        switch face {
        case .letter(_, let tint): return tint.opacity(0.45)
        case .symbol(_, let tint): return tint.opacity(0.45)
        case .person: return CheinColor.surface
        }
    }
}

// MARK: - live list read

/// A list read the server refused, with its own words when it sent any.
public struct L06IMListRefusal: Sendable, Equatable {
    public let message: String?

    public init(message: String?) {
        self.message = message
    }
}

/// `conversations()` answers `.failed(message:)`: "" when no answer came back (the network line), otherwise
/// `refusalTag` and the server's sentence, so the page can tell a refusal from a lost connection.
public enum L06IMListLoadFailure {
    public static let refusalTag = "refused:"

    public static func message(refusal sentence: String?) -> String {
        refusalTag + (sentence ?? "")
    }

    public static func refusal(in message: String) -> L06IMListRefusal? {
        guard message.hasPrefix(refusalTag) else { return nil }
        let rest = String(message.dropFirst(refusalTag.count))
        return L06IMListRefusal(message: rest.isEmpty ? nil : rest)
    }
}

// MARK: - live row writes

/// Which server writes a live conversation row offers now. A route the Release gates keep closed, an unknown mute
/// value or a row without unread messages offers no button (MessagingHomeView.rowSwipeActions did the same).
public struct L06IMListOffers: Sendable, Equatable {
    public var read: Bool
    public var mute: Bool
    public var delete: Bool

    public init(read: Bool, mute: Bool, delete: Bool) {
        self.read = read
        self.mute = mute
        self.delete = delete
    }

    public static let none = L06IMListOffers(read: false, mute: false, delete: false)
}

/// The end of 全部标为已读: the conversations the server confirmed as read, and how many were refused or got no answer.
public struct L06IMListReadAllResult: Sendable, Equatable {
    public var readIDs: [Int]
    public var refused: Int
    public var unconfirmed: Int
    /// Conversations not sent: another write of that row was still open, or its writer was gone.
    public var notSent: Int
    public var signedOut: Bool

    public init(readIDs: [Int], refused: Int, unconfirmed: Int, notSent: Int, signedOut: Bool = false) {
        self.readIDs = readIDs
        self.refused = refused
        self.unconfirmed = unconfirmed
        self.notSent = notSent
        self.signedOut = signedOut
    }

    public static let signedOutResult = L06IMListReadAllResult(readIDs: [], refused: 0, unconfirmed: 0, notSent: 0, signedOut: true)

    /// Every selected conversation was confirmed by the server.
    public var isComplete: Bool { !signedOut && !readIDs.isEmpty && refused == 0 && unconfirmed == 0 && notSent == 0 }
}

/// im-list's server writes on a live conversation: mark read (`api/im/read`), mute (`api/im/mute`) and delete
/// (`api/im/delete`), each through the session's existing writer. `.done` only after the server's yes; `.unconfirmed`
/// when no answer came back.
@MainActor
public protocol L06IMListRowWriting: AnyObject {
    func imListOffers(conversationID: Int) -> L06IMListOffers
    /// 全部标为已读 in the ⋯ menu: true when at least one loaded row has unread messages and the read route is open.
    var imListOffersReadAll: Bool { get }
    func imListMarkRead(conversationID: Int) async -> CheinSafetyResult
    func imListSetMuted(conversationID: Int, muted: Bool) async -> CheinSafetyResult
    func imListDelete(conversationID: Int) async -> CheinSafetyResult
    func imListReadAll() async -> L06IMListReadAllResult
}
