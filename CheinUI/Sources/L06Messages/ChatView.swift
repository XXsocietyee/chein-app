import SwiftUI
import CheinDesign
import CheinRoute
import CheinAssets

struct L06Bubble: Identifiable, Equatable {
    enum Kind: Equatable { case text, image, voice, location, route, card, notice, system, recalled, invite }
    var id: String
    var author: String
    var kind: Kind
    var text: CheinCopy
    var detail: CheinCopy?
    var time: CheinCopy?
    var topicID: String?
    var read = false
    var failed = false
    var duration = 0
    var unplayed = false
    var replyTo: String?
    var reacts: [String: [String]] = [:]
    var sending = false
    var progress: Int?
    var expanded = false
    /// Prototype `m.src` (path under `assets/`) for image bubbles.
    var src: String? = nil
    /// A live `.route` card: the theme's cover from the server.
    var cover: URL? = nil
    /// `.invite` bubbles: the team invitation the message carries (zz-invite-1219d.js `type: 'invite'`).
    var invite: L06TeamInvite? = nil
    /// A live system card: the page its server id names (`U3ChatLiveCard.target`).
    var opens: U3ChatLiveTarget? = nil
    /// A live official notice card: its `bcId`, counted when the card is opened.
    var noticeID: Int? = nil
    /// A live review result card: the task whose current record 查看生成时记录 reads (`U3ChatLiveCard.reviewTask`).
    var reviewTask: Int? = nil
    /// A live system card's own answer buttons (`U3ChatLiveCard.buttons`).
    var buttons: [U3ChatLiveButton] = []
}

/// im-chat (`kind: .direct`) and channel-chat (`kind: .room`) — proto/pages/channel/chat.js on the chat engine in
/// _shared.js (send + spring-in, scripted reply with typing dots, long-press lift menu with reactions, reply/quote,
/// failed resend, load-more, voice hold-to-talk, image viewer, attachments). channel-chat is restyled as a Discord
/// channel by discord.js (header, author bursts, day dividers, embeds, roster, jump pill) — see ChatDiscord.swift.
@MainActor
struct L06ChatView: View {
    enum Kind { case direct, room }

    static let bottomID = "l06-chat-bottom"
    static let reactions = ["❤️", "👍", "😂", "😮", "😢", "🔥"]
    static let reactBarHeight: CGFloat = CheinHit.minimum + 12
    static let menuRowHeight: CGFloat = 46
    static let menuWidth: CGFloat = 236
    static let cardWidth: CGFloat = 240
    static let columnWidth: CGFloat = 257

    @EnvironmentObject var session: L06Session
    @Environment(\.cheinLang) var lang
    @Environment(\.dynamicTypeSize) var typeSize
    @Environment(\.scenePhase) var scenePhase
    @Environment(\.openURL) var openURL
    /// Pushed from the list: the system bar with its back button carries the title and the buttons, in one row as drawn.
    @Environment(\.cheinPushedPage) var pushed
    let kind: Kind
    let route: L06Route

    @StateObject var model: L06ChatBox
    /// The real conversation behind the page (`params["conversation"]`); off for the prototype's samples. ChatLive.swift.
    @StateObject var live: U3ChatLiveStore
    /// The poll form (a real group only), with the poll it opened for, taken once at the tap.
    @State var pollForm: L06ChatPollSheet?
    /// Bumped each time the page shows, so the system chat reads its 我的举报 count again.
    @State var reportReads = 0
    @State var sheet: L06ChatSheet?
    @State var sheetQuery = ""
    @State var jump: String?
    @State var loaded = false
    @State var lift: L06ChatLift?
    @State var lifted = false
    @State var holdStarted: Date?
    @State var viewerStart: Int?
    @State var plusTurn = false
    @State var atBottom = true
    /// Message rows on screen (live only); a plain box, so scrolling redraws nothing.
    @State var rowsOnScreen = L06ChatRowsOnScreen()
    @State var foot = L06ChatFoot()
    /// The message scroll's visible height: a short conversation fills it from the top.
    @State var viewportHeight: CGFloat = 0
    /// The page's width, for the room's name in the system bar.
    @State var pageWidth: CGFloat = 0
    @State var retrying = false
    @FocusState var fieldFocused: Bool

    /// `liveKind`: what the conversation list already knows about a real conversation. `data`: the picture states' own
    /// source; the app uses the registered one.
    init(kind: Kind, route: L06Route, liveKind: U3ChatLiveKind? = nil, data: (any U3ChatLiveData)? = nil) {
        self.kind = kind
        self.route = route
        let isLive = U3ChatLiveStore.source(route, data) != nil
        _model = StateObject(wrappedValue: L06ChatBox(kind: kind, state: route.state, live: isLive))
        _live = StateObject(wrappedValue: U3ChatLiveStore(route: route, kind: liveKind, data: data))
    }

    var body: some View {
        liveLayer(page)
    }

    var page: some View {
        VStack(spacing: 0) {
            if !pushed { header }
            if kind == .room && typeSize.isAccessibilitySize {
                roomTitle
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, CheinSpace.side)
            }
            if showsHero { hero }
            content
            if showsComposer { composer }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { pageWidth = $0 }
        .background(CheinAmbientGround().ignoresSafeArea())
        .modifier(L06ChatBar(on: pushed, title: { barTitle }, trailing: { trailingButtons }))
        // QA-168: the shell's tab dock steps aside while a chat is open; the composer docks to the bottom / keyboard.
        // QA-181: only while on screen, so popping the chat brings the dock back.
        .cheinHidesDockWhileVisible()
        .overlay { recorderOverlay }
        .overlay { liftOverlay }
        .overlay { if !live.isOn { viewerOverlay } }
        // A real chat's pictures: a full-screen cover over the bar and the back swipe, with the kit's close.
        .fullScreenCover(isPresented: liveViewerShown) { liveViewer }
        // 查找聊天记录, 路线, 表情 and the other chat panels: one system sheet at a time, above the keyboard.
        .sheet(item: $sheet) { item in chatSheet(item) }
        .coordinateSpace(name: L06ChatSpace.name)
        .animation(CheinMotion.sheet, value: model.phase)
        .onChange(of: sheet) { _, _ in sheetQuery = "" }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            if live.isOn {
                openLive()
                consumeReturnContext()
                return
            }
            model.bootstrap(session: session, catalogState: route.state, params: route.params)
            consumeReturnContext()
            presentAuditSheets()
        }
        .onChange(of: session.stack.count) { _, _ in
            later(80) { consumeReturnContext() }
        }
    }

    /// channel-info / friend-profile hand values back through the session context and then pop:
    /// `draft` prefills the composer (e.g. "@名字 " from @ TA), `jump` scrolls to and flashes a message.
    func presentAuditSheets() {
        switch model.phase {
        case "review", "review-loading", "review-error": sheet = .review
        case "routes-loading", "routes-error": sheet = .routes
        default: break
        }
    }

    func consumeReturnContext() {
        guard session.stack.last?.id == route.id else { return }
        if let draft = session.context["draft"], !draft.isEmpty {
            session.context.removeValue(forKey: "draft")
            withAnimation(CheinMotion.glass) { model.voice = false }
            if !model.draft.hasSuffix(draft) { model.draft += draft }
            later(60) { fieldFocused = true }
        }
        if let target = session.context["jump"], !target.isEmpty {
            session.context.removeValue(forKey: "jump")
            later(200) { jumpTo(target) }
        }
    }

    // MARK: - Header

    var isSystem: Bool { kind == .direct && (model.peer == "sys" || route.state == "system") }

    /// chat.js signed-out returns `ui.signedOut()` alone: no peer hero, no composer.
    var showsHero: Bool { kind == .direct && !isSystem && model.phase != "signed-out" }

    var showsComposer: Bool { model.phase != "signed-out" }

    var peerName: CheinCopy {
        if live.isOn { return live.title }
        if let shown = model.requestName, !shown.isEmpty { return CheinCopy(zh: shown, en: shown) }
        return model.peer == "hub" ? CheinCopy(zh: "城瘾官方", en: "Chein Official") : name(model.peer)
    }

    func name(_ id: String) -> CheinCopy {
        if live.isOn { return U3ChatLiveNames.display(id) }
        return switch id {
        case "me": CheinCopy(zh: "我", en: "Me")
        case "you": CheinCopy(zh: "阿柚", en: "A-You")
        default: L06People.name(id)
        }
    }

    var header: some View {
        HStack(spacing: CheinRadius.xs) {
            L06Back { session.back() }
            if kind == .room && !typeSize.isAccessibilitySize { roomTitle }
            Spacer(minLength: CheinRadius.xs)
            trailingButtons
        }
        .padding(.trailing, CheinSpace.side)
        .frame(minHeight: CheinHit.minimum)
        .overlay {
            if isSystem {
                L06Label(CheinCopy(zh: "城瘾小助手", en: "Chein Assistant"), style: .body, weight: .bold)
                    .allowsHitTesting(false)
            }
        }
    }

    @ViewBuilder
    var barTitle: some View {
        if isSystem {
            // QA-473: a bar item gets a narrow width first; the label must ask for its whole line.
            L06Label(CheinCopy(zh: "城瘾小助手", en: "Chein Assistant"), style: .body, weight: .bold)
                .fixedSize(horizontal: true, vertical: false)
                .dynamicTypeSize(typeSize.isAccessibilitySize ? .xxxLarge : typeSize)
        } else if kind == .room, !typeSize.isAccessibilitySize {
            // The same narrow first width cut the room's name to one character. It asks for its whole line, up to the
            // buttons: search and ··· in a real room, members too on the sample.
            L06ChatBarLine(limit: L06ChatBarLine.limit(page: pageWidth, buttons: live.isOn ? 2 : 3)) { roomTitle }
        }
    }

    @ViewBuilder
    var trailingButtons: some View {
        if kind == .room {
            roomTrailing
                .dynamicTypeSize(typeSize.isAccessibilitySize ? .xLarge : typeSize)
        } else {
            HStack(spacing: CheinRadius.xs) {
                if !isSystem, !live.isOn || liveMember(model.peer) != nil {
                    L06IconButton(systemName: "person.fill", label: CheinCopy(zh: "查看主页", en: "View profile"), glass: true) { openProfile(model.peer) }
                }
                if !live.isOn || !liveMoreItems.isEmpty {
                    L06IconButton(systemName: "ellipsis", label: CheinCopy(zh: "更多", en: "More"), glass: true) { more() }
                        .cheinMenuSource()
                }
            }
        }
    }

    /// The name opens the profile; a live chat without a member id draws it as plain text.
    @ViewBuilder
    var hero: some View {
        let label = Text([peerName.text(lang), statusLine?.text(lang)].compactMap { $0 }.joined(separator: ", "))
        if live.isOn && liveMember(model.peer) == nil {
            heroName
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(label)
        } else {
            Button { openProfile(model.peer) } label: { heroName }
                .buttonStyle(.plain)
                .accessibilityLabel(label)
        }
    }

    private var heroName: some View {
        VStack(spacing: 2) {
            HStack(spacing: CheinRadius.xs / 2) {
                L06Label(peerName, style: .body, weight: .bold)
                if model.official {
                    L06Label(CheinCopy(zh: "官方", en: "Official"), style: .caption, weight: .bold, color: CheinColor.primaryText)
                        .padding(.horizontal, CheinRadius.xs / 2 + 2)
                        .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.xs / 2))
                }
            }
            if let statusLine {
                L06Label(statusLine, style: .caption, color: model.typing ? CheinColor.success : L06ChatInk.muted)
                    .id(statusLine.zh)
                    .transition(.opacity)
            }
        }
        .animation(CheinMotion.glass, value: statusLine?.zh)
        .frame(maxWidth: .infinity)
        .padding(.bottom, CheinRadius.s)
        .contentShape(Rectangle())
    }

    /// The server sends no presence: a real chat says only what it knows.
    var statusLine: CheinCopy? {
        if live.isOn { return model.phase == "blocked" ? CheinCopy(zh: "已拉黑", en: "Blocked") : nil }
        if model.phase == "offline" { return CheinCopy(zh: "未连接", en: "Not connected") }
        if model.typing { return CheinCopy(zh: "对方正在输入…", en: "Typing…") }
        if model.phase == "blocked" { return CheinCopy(zh: "已拉黑", en: "Blocked") }
        return CheinCopy(zh: "在线", en: "Online")
    }

    // MARK: - Content

    @ViewBuilder
    var content: some View {
        if let box = blockingBox {
            ScrollView {
                box
            }
            .frame(maxHeight: .infinity)
        } else if model.phase == "loading" {
            L06ChatSkeleton(discord: kind == .room)
                .frame(maxHeight: .infinity)
                .transition(.opacity)
        } else {
            messageScroll
        }
    }

    var blockingBox: L06ChatStateBox? {
        switch model.phase {
        case "signed-out":
            return L06ChatStateBox(
                icon: "person",
                title: CheinCopy(zh: "登录后查看", en: "Sign in to view"),
                detail: kind == .room ? CheinCopy(zh: "登录后查看俱乐部频道和消息", en: "Sign in to view club channels and messages") : CheinCopy(zh: "登录城瘾，同步你的票夹、俱乐部和城市印记", en: "Sign in to Chein to sync your ticket wallet, clubs, and city stamps"),
                actionTitle: CheinCopy(zh: "登录", en: "Sign in")
            ) { session.go("login") }
        case "error":
            return Self.loadError(room: kind == .room, busy: retrying) { retry() }
        case "missing" where kind == .direct:
            return L06ChatStateBox(icon: "exclamationmark.triangle", title: CheinCopy(zh: "找不到这个会话", en: "Can't find this chat"))
        case "ended" where kind == .direct && (!live.isOn || model.messages.isEmpty):
            return L06ChatStateBox(icon: "flag", title: CheinCopy(zh: "这个组局已结束", en: "This meetup has ended"))
        case "no-permission" where kind == .direct:
            // chat.js no-permission: `ui.empty({ icon: 'lock', title, detail })`, no action (system back leaves).
            return L06ChatStateBox(icon: "lock", title: CheinCopy(zh: "这个会话无法打开", en: "This chat can't be opened"), detail: CheinCopy(zh: "对方已注销或会话已失效", en: "The other party has deleted their account or the chat has expired"))
        case "not-member" where kind == .room:
            return L06ChatStateBox(icon: "lock", title: CheinCopy(zh: "加入俱乐部后可查看频道", en: "Join the club to view channels"), detail: CheinCopy(zh: "这个频道只对俱乐部成员开放", en: "This channel is for club members only"), actionTitle: CheinCopy(zh: "去加入俱乐部", en: "Join the club")) {
                session.go("club-detail", context: ["id": model.club ?? "c1"])
            }
        default:
            return nil
        }
    }

    var opensAtEnd: Bool {
        Self.opensAtEnd(system: isSystem, live: live.isOn, phase: model.phase, empty: model.messages.isEmpty)
    }

    /// Where the list opens. QA-566: a chat without messages (a live room or chat reads as "normal") opens at the top,
    /// so its welcome and 还没有消息 start whole under the title even when the largest text makes them taller than the page.
    nonisolated static func opensAtEnd(system: Bool, live: Bool, phase: String, empty: Bool) -> Bool {
        if empty { return false }
        return !(system && !live || phase == "empty")
    }

    var messageScroll: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: kind == .room ? 0 : CheinRadius.s) {
                    // chat.js / discord.js offline: `ui.offline()` heads the cached messages inside the scroll.
                    if model.phase == "offline" {
                        L06OfflineBanner()
                            .padding(.top, CheinRadius.xs)
                            .transition(.opacity)
                    }
                    streamHead
                    ForEach(model.messages) { bubble in
                        messageRow(bubble)
                            .id(bubble.id)
                            .transition(insertion(bubble))
                            .onAppear { if live.isOn { rowsOnScreen.ids.insert(bubble.id) } }
                            .onDisappear { rowsOnScreen.ids.remove(bubble.id) }
                    }
                    streamFoot
                    // Keep trailing space inside scrollTo: channel row margin + message list inset.
                    if kind == .room {
                        Color.clear.frame(height: CheinSpace.titleToContent - 1)
                    }
                    Color.clear
                        .frame(height: kind == .room ? 1 : 14)
                        .id(L06ChatView.bottomID)
                        .onAppear { atBottom = true }
                        .onDisappear { atBottom = false }
                }
                .padding(.top, kind == .room ? 0 : CheinRadius.xs)
                // A short conversation starts under the title, as in chat.js; the bottom anchor below only decides
                // where a long one opens. Without this it sat at the bottom with empty space above (im-chat@live).
                .frame(minHeight: viewportHeight, alignment: .top)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(L06ChatFoot.space)) } action: { frame in
                    let list = L06ChatFoot.Rows(first: model.messages.first?.id, count: model.messages.count, typing: model.typing)
                    guard foot.laidOut(height: frame.height, bottom: frame.maxY, list: list), opensAtEnd else { return }
                    Task { @MainActor in proxy.scrollTo(L06ChatView.bottomID, anchor: .bottom) }
                }
            }
            .coordinateSpace(name: L06ChatFoot.space)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: {
                viewportHeight = $0
                foot.viewport = $0
            }
            // QA-471: a real 城瘾小助手 opens at its newest message, as every real chat does; opened at the top, the page
            // took itself for being at the bottom (`atBottom`) and jumped there with the first older page.
            .defaultScrollAnchor(opensAtEnd ? .bottom : .top)
            .scrollDismissesKeyboard(.interactively)
            .overlay(alignment: .bottom) {
                if kind == .room, !atBottom {
                    jumpPill {
                        withAnimation(CheinMotion.push) { proxy.scrollTo(L06ChatView.bottomID, anchor: .bottom) }
                    }
                }
            }
            .animation(CheinMotion.pop, value: atBottom)
            .onChange(of: model.messages.count) { old, new in
                // Only rows put in front use up the held row; a newer row that arrives while the older page loads
                // is an ordinary new row, and the hold waits for the older page.
                if let anchor = model.keepTop, L06ChatView.olderRowsArrived(first: model.messages.first?.id, held: anchor) {
                    model.keepTop = nil
                    // Scrolled on while the older page loaded: hold the row being read, not the old first one.
                    let reading = live.isOn && !rowsOnScreen.ids.contains(anchor)
                        ? model.messages.first { rowsOnScreen.ids.contains($0.id) }?.id : nil
                    proxy.scrollTo(reading ?? anchor, anchor: .top)
                    return
                }
                if model.holdScroll {
                    model.holdScroll = false
                    return
                }
                guard new > old else { return }
                // A real chat reads by itself: someone reading older messages stays where they are.
                if live.isOn, !atBottom, model.messages.last?.author != "me" { return }
                withAnimation(CheinMotion.push) { proxy.scrollTo(L06ChatView.bottomID, anchor: .bottom) }
            }
            .onChange(of: model.typing) { _, on in
                guard on else { return }
                withAnimation(CheinMotion.push) { proxy.scrollTo(L06ChatView.bottomID, anchor: .bottom) }
            }
            .onChange(of: jump) { _, id in
                guard let id else { return }
                withAnimation(CheinMotion.push) { proxy.scrollTo(id, anchor: .center) }
                flash(id)
                jump = nil
            }
        }
    }

    func insertion(_ bubble: L06Bubble) -> AnyTransition {
        let mine = bubble.author == "me"
        let anchor: UnitPoint = kind == .room ? .topLeading : (mine ? .bottomTrailing : .topLeading)
        return .asymmetric(
            insertion: .scale(scale: 0.6, anchor: anchor).combined(with: .opacity).combined(with: .offset(y: CheinRadius.s)),
            removal: .opacity.combined(with: .scale(scale: 0.9, anchor: anchor))
        )
    }

    @ViewBuilder
    func messageRow(_ bubble: L06Bubble) -> some View {
        if kind == .room {
            dcRow(bubble)
        } else {
            imRow(bubble)
        }
    }

    @ViewBuilder
    var streamHead: some View {
        if kind == .room {
            roomHead
        } else if isSystem {
            reportEntry
            if showsHistory { historyControl }
        } else {
            if showsHistory { historyControl }
            if model.messages.isEmpty {
                L06ChatStateBox(icon: "bubble.left", title: CheinCopy(zh: "还没有消息", en: "No messages yet"), detail: CheinCopy(zh: "打个招呼吧", en: "Say hi!"))
            }
        }
    }

    @ViewBuilder
    var streamFoot: some View {
        if live.stale {
            inlineBanner(icon: "exclamationmark.triangle.fill", text: CheinCopy(zh: "消息刷新失败", en: "Couldn't refresh messages"), actionTitle: CheinCopy(zh: "重试", en: "Retry")) {
                Task { @MainActor in await live.catchUp() }
            }
        }
        if model.typing {
            if kind == .room { dcTyping } else { imTyping }
        }
        if kind == .room, model.phase == "ended", !live.isOn {
            dcSys(icon: "flag", text: CheinCopy(zh: "活动已结束，频道已归档", en: "Event ended. Channel archived"), editable: nil)
        }
        if ["review", "review-loading", "review-error"].contains(model.phase) {
            Button { sheet = .review } label: {
                L06Label(CheinCopy(zh: "生成时记录", en: "Record from when it was generated"), style: .footnote, weight: .semibold)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                    .padding(.horizontal, CheinSpace.side)
            }
            .buttonStyle(.plain)
        }
    }

    var showsHistory: Bool {
        (live.isOn || kind == .direct && !isSystem) && !model.noMore && !model.messages.isEmpty
    }

    @ViewBuilder
    var historyControl: some View {
        if model.loadFailed {
            inlineBanner(icon: "exclamationmark.triangle.fill", text: CheinCopy(zh: "更早消息加载失败", en: "Couldn't load earlier messages"), actionTitle: CheinCopy(zh: "重试", en: "Retry")) {
                withAnimation(CheinMotion.pop) { model.loadFailed = false }
                if model.phase == "load-more" { model.phase = "normal" }
                loadEarlier()
            }
            .transition(.opacity.combined(with: .scale(scale: 0.96)))
        } else {
            Button { loadEarlier() } label: {
                HStack(spacing: CheinRadius.xs) {
                    if model.loadingEarlier { ProgressView().controlSize(.small) }
                    L06Label(model.loadingEarlier ? CheinCopy(zh: "正在加载更早消息", en: "Loading earlier messages") : CheinCopy(zh: "加载更早消息", en: "Load earlier messages"), style: .footnote, weight: .semibold, color: model.loadingEarlier ? CheinColor.textTertiary : CheinColor.textSecondary)
                }
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(model.loadingEarlier)
            // Reading back reaches the top: the older page loads by itself. Opening a chat never does (it opens at the
            // bottom); a short chat and a failed load keep the button.
            .onAppear { if live.isOn, !atBottom { loadEarlier() } }
        }
    }

    func inlineBanner(icon: String, text: CheinCopy, actionTitle: CheinCopy, action: @escaping () -> Void) -> some View {
        HStack(spacing: CheinRadius.xs) {
            Image(systemName: icon)
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinColor.destructive)
            L06Label(text, style: .footnote, color: CheinColor.textSecondary)
            Spacer(minLength: CheinRadius.xs)
            Button(action: action) {
                L06Label(actionTitle, style: .footnote, weight: .semibold, color: CheinColor.primaryText)
                    .padding(.horizontal, CheinRadius.s)
                    .padding(.vertical, CheinRadius.xs / 2 + 2)
                    .background(CheinColor.primaryFill, in: Capsule())
                    .frame(minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
            }
            .buttonStyle(L06PressStyle())
        }
        .padding(.leading, CheinRadius.s)
        .padding(.trailing, CheinRadius.xs)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.xs / 2)
    }

    var reportEntry: some View {
        Button { session.go("report-list") } label: {
            HStack(spacing: CheinRadius.xs) {
                L06Label(CheinCopy(zh: "我的举报", en: "My reports"))
                Spacer()
                // Live: the server's count of new report updates; the sample shows its one.
                if let count = reportBadge {
                    Text(count > 99 ? "99+" : "\(count)")
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(CheinColor.primaryText)
                        .frame(minWidth: CheinRadius.m + 4, minHeight: CheinRadius.m + 4)
                        .background(CheinColor.primaryFill, in: Capsule())
                }
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinSpace.fieldHeight)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
        }
        .buttonStyle(L06PressStyle())
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.xs / 2)
        .padding(.bottom, CheinRadius.xs)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(Self.reportLabel(reportBadge).text(lang)))
        .accessibilityAddTraits(.isButton)
    }

    /// The figure on 我的举报: nil = none (no new update, or the server did not say).
    var reportBadge: Int? {
        guard live.isOn else { return 1 }
        guard let count = live.reportUnread, count > 0 else { return nil }
        return count
    }

    static func reportLabel(_ count: Int?) -> CheinCopy {
        guard let count else { return CheinCopy(zh: "我的举报", en: "My reports") }
        return CheinCopy(zh: "我的举报，\(count) 条新进度", en: count == 1 ? "My reports, 1 new update" : "My reports, \(count) new updates")
    }

    // MARK: - IM rows

    var lastMineID: String? { model.messages.last(where: { $0.author == "me" })?.id }

    @ViewBuilder
    func imRow(_ bubble: L06Bubble) -> some View {
        switch bubble.kind {
        case .system, .recalled:
            VStack(spacing: CheinRadius.xs / 2) {
                timeStamp(bubble)
                sysLine(bubble)
            }
        case .notice:
            noticeRow(bubble)
        case .card:
            cardRow(bubble)
        case .invite:
            inviteRow(bubble)
        default:
            VStack(spacing: CheinRadius.xs) {
                timeStamp(bubble)
                chatRow(bubble)
            }
            .padding(.horizontal, 14)
        }
    }

    @ViewBuilder
    func timeStamp(_ bubble: L06Bubble) -> some View {
        if let time = bubble.time {
            L06Label(time, style: .caption, color: L06ChatInk.muted, alignment: .center)
                .frame(maxWidth: .infinity)
                .padding(.top, CheinSpace.side)
        }
    }

    func recallText(_ bubble: L06Bubble) -> CheinCopy {
        guard bubble.kind == .recalled, !live.isOn else { return bubble.text }
        if bubble.author == "me" { return CheinCopy(zh: "你撤回了一条消息", en: "You withdrew a message") }
        let who = name(bubble.author)
        return CheinCopy(zh: "\(who.zh)撤回了一条消息", en: "\(who.en) withdrew a message")
    }

    func sysLine(_ bubble: L06Bubble) -> some View {
        HStack(spacing: CheinRadius.xs / 2) {
            L06Label(recallText(bubble), style: .caption, color: L06ChatInk.muted, alignment: .center)
            if bubble.kind == .recalled, bubble.author == "me", !bubble.text.zh.isEmpty {
                Button { reeditBubble(bubble) } label: {
                    L06Label(CheinCopy(zh: "重新编辑", en: "Edit again"), style: .caption, weight: .semibold)
                        .frame(minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, CheinSpace.side)
    }

    func noticeRow(_ bubble: L06Bubble) -> some View {
        Button {
            if let index = model.messages.firstIndex(where: { $0.id == bubble.id }) {
                withAnimation(CheinMotion.sheet) { model.messages[index].expanded.toggle() }
            }
            session.bump(.selection)
        } label: {
            HStack(alignment: .top, spacing: CheinRadius.s) {
                Image(systemName: "bell.fill")
                    .font(.chein(.title3))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinSpace.fieldHeight - 4, height: CheinSpace.fieldHeight - 4)
                    .background(CheinColor.surface, in: Circle())
                VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                    HStack(alignment: .firstTextBaseline) {
                        L06Label(CheinCopy(zh: "城瘾小助手", en: "Chein Assistant"), style: .subhead, weight: .semibold)
                        Spacer(minLength: CheinRadius.xs)
                        if let time = bubble.time {
                            L06Label(time, style: .caption, color: L06ChatInk.muted)
                        }
                    }
                    L06Label(bubble.text, style: .footnote, color: L06ChatInk.secondary, lines: bubble.expanded ? nil : 3)
                }
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .overlay(alignment: .bottom) {
                Rectangle().fill(CheinColor.secondaryFill).frame(height: 0.5)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("\(CheinCopy(zh: "城瘾小助手", en: "Chein Assistant").text(lang)), \(bubble.text.text(lang))"))
    }

    func cardRow(_ bubble: L06Bubble) -> some View {
        let parts = splitDetail(bubble.detail)
        return VStack(alignment: .leading, spacing: CheinRadius.xs) {
            timeStamp(bubble)
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                HStack(alignment: .center, spacing: CheinRadius.s) {
                    Image(systemName: "info.circle")
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: 36, height: 36)
                        .background(.ultraThinMaterial, in: Circle())
                    VStack(alignment: .leading, spacing: 2) {
                        L06Label(bubble.text, weight: .semibold)
                        if let sub = parts.first {
                            L06Label(sub, style: .footnote, color: L06ChatInk.muted)
                        }
                    }
                }
                if parts.count > 1 {
                    L06Label(parts[1], style: .footnote, color: L06ChatInk.secondary)
                }
                // MP chat `genericButtons`: a card's own buttons take the place of 查看详情, each only with a page that opens.
                let answers: [U3ChatLiveButton] = live.isOn ? Self.openableButtons(bubble.buttons) : []
                if !answers.isEmpty {
                    ForEach(Array(answers.enumerated()), id: \.offset) { _, answer in
                        CheinButton(Self.buttonTitle(answer).text(lang), kind: .secondary, haptic: .selection) {
                            openButton(answer, bubble: bubble)
                        }
                    }
                } else if !live.isOn || bubble.topicID != nil || bubble.opens != nil {
                    CheinButton(CheinCopy(zh: "查看详情", en: "View details").text(lang), kind: .secondary, haptic: .selection) {
                        openCard(bubble)
                    }
                }
                // chat.js / _shared.js `openReview`: the review card's own button opens 生成时记录.
                if live.isOn, let task = bubble.reviewTask, live.offersReviewLog {
                    CheinButton(CheinCopy(zh: "查看生成时记录", en: "View the record").text(lang), kind: .secondary, haptic: .selection) {
                        live.openReview(taskID: task, title: bubble.text, lines: parts, chinese: lang == .zh)
                        sheet = .review
                    }
                }
            }
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .overlay(CheinRadius.continuous(CheinRadius.card).stroke(CheinColor.secondaryFill, lineWidth: 0.5))
            .contentShape(Rectangle())
            .onTapGesture { openCard(bubble) }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.xs)
    }

    func splitDetail(_ detail: CheinCopy?) -> [CheinCopy] {
        guard let detail else { return [] }
        let zh = detail.zh.components(separatedBy: "\n")
        let en = detail.en.components(separatedBy: "\n")
        return zh.enumerated().map { offset, line in
            CheinCopy(zh: line, en: offset < en.count ? en[offset] : line)
        }
    }

    func profileFace(_ bubble: L06Bubble, size: CGFloat, label: CheinCopy) -> some View {
        Button { openProfile(bubble.author) } label: {
            L06ChatFace(id: bubble.author, size: size, live: live.isOn)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum, alignment: .top)
                .contentShape(Rectangle())
        }
        .buttonStyle(L06PressStyle())
        .disabled(bubble.author == "me" || live.isOn && liveMember(bubble.author) == nil)
        .accessibilityLabel(Text(label.text(lang)))
    }

    func chatRow(_ bubble: L06Bubble) -> some View {
        let mine = bubble.author == "me"
        return HStack(alignment: mine ? .center : .top, spacing: mine ? 9 : 4) {
            if mine {
                Spacer(minLength: CheinSpace.sectionTop)
            } else {
                profileFace(bubble, size: 34, label: name(bubble.author))
            }
            VStack(alignment: mine ? .trailing : .leading, spacing: CheinRadius.xs / 2) {
                if !mine {
                    whoLine(bubble)
                }
                if let replyTo = bubble.replyTo {
                    quoteChip(replyTo)
                }
                pressable(bubble) { bubbleBody(bubble) }
                    // QA-523: beside the bubble itself; the column around a short bubble is wider.
                    .overlay(alignment: .leading) {
                        if mine {
                            sendState(bubble).alignmentGuide(.leading) { $0.width }
                        }
                    }
                reactRow(bubble, room: false)
                if mine, bubble.id == lastMineID, !bubble.sending, !bubble.failed {
                    L06Label(L06UnservedGate.showsReadMark(read: bubble.read) ? CheinCopy(zh: "已读", en: "Read") : CheinCopy(zh: "已送达", en: "Delivered"), style: .caption, color: L06ChatInk.muted)
                        .transition(.opacity)
                }
            }
            .frame(maxWidth: L06ChatView.columnWidth, alignment: mine ? .trailing : .leading)
            if !mine {
                if bubble.kind == .voice, bubble.unplayed {
                    Circle()
                        .fill(CheinColor.primaryFill)
                        .frame(width: 7, height: 7)
                        .padding(.top, CheinSpace.titleToContent + CheinRadius.xs)
                        .accessibilityLabel(Text(CheinCopy(zh: "未播放", en: "Not played").text(lang)))
                        .transition(.scale.combined(with: .opacity))
                }
                Spacer(minLength: CheinSpace.sectionTop)
            }
        }
        // Keep the 34 pt face at x=14 and incoming text at x=57.
        .padding(.leading, mine ? 0 : -5)
    }

    func whoLine(_ bubble: L06Bubble) -> some View {
        HStack(spacing: CheinRadius.xs / 2) {
            L06Label(name(bubble.author), style: .caption, weight: .semibold, color: L06ChatInk.secondary)
            if kind == .room, bubble.author == "host" {
                L06Label(CheinCopy(zh: "群主", en: "Owner"), style: .caption, weight: .semibold, color: CheinColor.warning)
            }
        }
        .padding(.horizontal, 2)
    }

    @ViewBuilder
    func sendState(_ bubble: L06Bubble) -> some View {
        if bubble.sending {
            ProgressView()
                .controlSize(.small)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .accessibilityLabel(Text(CheinCopy(zh: "发送中", en: "Sending").text(lang)))
                .transition(.opacity)
        } else if bubble.failed {
            let unconfirmed = live.unconfirmed.contains(bubble.id)
            Button { resend(bubble) } label: {
                Image(systemName: unconfirmed ? "questionmark.circle.fill" : "exclamationmark.circle.fill")
                    .font(.chein(.title3))
                    .foregroundStyle(unconfirmed ? CheinColor.textSecondary : CheinColor.destructive)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .contentShape(Rectangle())
            }
            .buttonStyle(L06PressStyle())
            .accessibilityLabel(Text((unconfirmed ? L06ChatView.unconfirmedLine : CheinCopy(zh: "发送失败，点此重试", en: "Couldn't send. Tap to retry.")).text(lang)))
            .cheinMenuSource()
            .transition(.scale.combined(with: .opacity))
        }
    }

    func quoteChip(_ id: String) -> some View {
        Button { jumpTo(id) } label: {
            L06Label(quoteLabel(id), style: .caption, color: L06ChatInk.muted, lines: 2)
                .padding(.leading, CheinRadius.xs + 2)
                .padding(.trailing, CheinRadius.xs)
                .padding(.vertical, 5)
                .background(CheinColor.secondaryFill.opacity(0.5), in: CheinRadius.continuous(CheinRadius.xs))
                .overlay(alignment: .leading) {
                    Capsule().fill(L06ChatInk.muted).frame(width: 2).padding(.vertical, 3)
                }
                .frame(minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    func bubbleShape(mine: Bool) -> UnevenRoundedRectangle {
        UnevenRoundedRectangle(
            topLeadingRadius: mine ? CheinRadius.m : CheinRadius.xs / 2,
            bottomLeadingRadius: CheinRadius.m,
            bottomTrailingRadius: CheinRadius.m,
            topTrailingRadius: mine ? CheinRadius.xs / 2 : CheinRadius.m,
            style: .continuous
        )
    }

    func pressable<Content: View>(_ bubble: L06Bubble, @ViewBuilder content: @escaping () -> Content) -> some View {
        L06ChatPress(
            flash: model.flashID == bubble.id,
            label: accessLabel(bubble),
            textOnly: bubble.kind == .text,
            roomText: kind == .room && bubble.kind == .text,
            alignment: kind == .direct && bubble.author == "me" ? .trailing : .leading,
            onTap: { tap(bubble) },
            onHold: { rect in openLift(bubble.id, rect: rect) },
            // A real message: its actions in the system context menu, the message itself as the preview.
            menu: live.isOn ? liveLiftItems(bubble) : nil,
            act: { runAction($0, bubble: bubble) },
            content: content
        )
    }

    @ViewBuilder
    func bubbleBody(_ bubble: L06Bubble) -> some View {
        let mine = bubble.author == "me"
        let fill = mine ? CheinColor.primaryFill : L06ChatInk.raised
        let ink = mine ? CheinColor.primaryText : CheinColor.textPrimary
        switch bubble.kind {
        case .text:
            let text = Text(L06ChatText.mentions(bubble.text.text(lang), ink: ink, mention: CheinColor.accent, fill: CheinColor.accent.opacity(mine ? 0.12 : 0.24)))
                .font(.chein(.subhead))
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
            ViewThatFits(in: .horizontal) {
                text.fixedSize()
                text.frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 10)
            .background(fill, in: bubbleShape(mine: mine))
        case .image:
            photo(bubble, width: 180, maxHeight: 240)
                .overlay {
                    if let progress = bubble.progress, progress < 100 {
                        ZStack {
                            CheinColor.ground.opacity(0.45)
                            Text(verbatim: "\(progress)%")
                                .font(.chein(.footnote, weight: .semibold))
                                .monospacedDigit()
                                .foregroundStyle(CheinColor.textPrimary)
                        }
                    }
                }
                .clipShape(bubbleShape(mine: mine))
        case .voice:
            HStack(spacing: CheinRadius.xs) {
                Image(systemName: "mic.fill")
                    .font(.chein(.footnote))
                L06ChatBars(tint: ink.opacity(0.8), playing: model.playingID == bubble.id)
                Text(verbatim: "\(bubble.duration)″")
                    .font(.chein(.footnote))
                    .monospacedDigit()
            }
            .foregroundStyle(ink)
            .padding(.horizontal, CheinRadius.s)
            .padding(.vertical, CheinRadius.xs + 2)
            .frame(minWidth: min(60 + CGFloat(bubble.duration) * 6, 200), alignment: .leading)
            .background(fill, in: bubbleShape(mine: mine))
        case .location:
            locationCard(bubble)
        case .route:
            routeCard(bubble)
        default:
            L06Label(bubble.text)
        }
    }

    func locationCard(_ bubble: L06Bubble) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: CheinRadius.s) {
                // Reference: a grey pin on a navy tile (CH.people navy, the prototype's map-tile colour).
                CheinPin(style: .body)
                    .foregroundStyle(L06ChatInk.muted)
                    .frame(width: 36, height: 36)
                    .background(L06Lists.groupColors[1].opacity(0.55), in: CheinRadius.continuous(CheinRadius.xs))
                VStack(alignment: .leading, spacing: 2) {
                    L06Label(bubble.text, style: .subhead, weight: .semibold)
                    if let detail = bubble.detail {
                        L06Label(detail, style: .caption, color: L06ChatInk.muted)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, CheinRadius.s)
            .padding(.vertical, CheinRadius.s)
            Rectangle().fill(CheinColor.secondaryFill).frame(height: 0.5)
            L06Label(CheinCopy(zh: "导航过去", en: "Get directions"), style: .footnote, color: L06ChatInk.secondary)
                .padding(.horizontal, CheinRadius.s)
                .padding(.vertical, CheinRadius.xs + 1)
        }
        .frame(width: L06ChatView.cardWidth, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .overlay(CheinRadius.continuous(CheinRadius.m).stroke(CheinColor.secondaryFill, lineWidth: 0.5))
    }

    func routeCard(_ bubble: L06Bubble) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if !live.isOn {
                L06ChatPhoto(bubble: bubble)
                    .frame(height: 120)
            } else if let cover = bubble.cover {
                L06ChatRouteCover(url: cover)
                    .frame(height: 120)
            }
            VStack(alignment: .leading, spacing: 2) {
                L06Label(bubble.text, style: .subhead, weight: .semibold)
                if let detail = bubble.detail {
                    L06Label(detail, style: .caption, color: L06ChatInk.muted)
                }
            }
            .padding(.horizontal, CheinRadius.s)
            .padding(.vertical, CheinRadius.s)
        }
        .frame(width: L06ChatView.cardWidth, alignment: .leading)
        .background(CheinColor.surface)
        .clipShape(CheinRadius.continuous(CheinRadius.m))
        .overlay(CheinRadius.continuous(CheinRadius.m).stroke(CheinColor.secondaryFill, lineWidth: 0.5))
    }

    var imTyping: some View {
        HStack(alignment: .top, spacing: CheinRadius.xs) {
            L06ChatFace(id: model.typingAuthor.isEmpty ? model.peer : model.typingAuthor, size: 34)
            L06ChatDots()
                .padding(.horizontal, CheinRadius.s + 2)
                .padding(.vertical, CheinRadius.s + 1)
                .background(CheinColor.surface, in: bubbleShape(mine: false))
            Spacer(minLength: 0)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.xs)
        .transition(.scale(scale: 0.6, anchor: .topLeading).combined(with: .opacity))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(CheinCopy(zh: "对方正在输入", en: "Typing").text(lang)))
    }

    @ViewBuilder
    func reactRow(_ bubble: L06Bubble, room: Bool) -> some View {
        if !bubble.reacts.isEmpty {
            HStack(spacing: room ? 6 : 4) {
                ForEach(bubble.reacts.keys.sorted(), id: \.self) { emoji in
                    reactChip(emoji, people: bubble.reacts[emoji] ?? [], bubbleID: bubble.id, room: room)
                }
            }
        }
    }

    func reactChip(_ emoji: String, people: [String], bubbleID: String, room: Bool) -> some View {
        let mine = people.contains("me")
        let shape = room ? AnyShape(CheinRadius.continuous(CheinRadius.xs)) : AnyShape(Capsule())
        return Button {
            withAnimation(CheinMotion.pop) { model.toggleReact(emoji, on: bubbleID) }
            session.bump(.light)
        } label: {
            Text(verbatim: "\(emoji) \(people.count)")
                .font(.chein(room ? .footnote : .caption))
                .monospacedDigit()
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.horizontal, CheinRadius.xs)
                .padding(.vertical, 2)
                .background(mine ? CheinColor.accent.opacity(0.18) : CheinColor.secondaryFill, in: shape)
                .overlay(shape.stroke(mine ? CheinColor.accent : CheinColor.secondaryFill, lineWidth: room ? 1 : 0.5))
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(L06PressStyle())
        .transition(.scale(scale: 0.4).combined(with: .opacity))
        .accessibilityLabel(Text(verbatim: "\(emoji) \(people.count)"))
    }

    // MARK: - Previews of a message

    func previewBody(_ bubble: L06Bubble) -> CheinCopy {
        switch bubble.kind {
        case .image: return CheinCopy(zh: "[图片]", en: "[Image]")
        case .voice: return CheinCopy(zh: "[语音]", en: "[Voice]")
        case .location: return CheinCopy(zh: "[位置]", en: "[Location]")
        case .route: return CheinCopy(zh: "[路线]", en: "[Route]")
        case .card: return bubble.text.zh.isEmpty ? CheinCopy(zh: "[报名卡]", en: "[Sign-up card]") : bubble.text
        case .invite:
            let team = bubble.invite?.teamName ?? ""
            return CheinCopy(zh: "[组队邀请] \(team)", en: "[Team invite] \(team)")
        default: return bubble.text
        }
    }

    func previewLine(_ bubble: L06Bubble) -> CheinCopy {
        let who = kind == .room ? dcName(bubble.author) : name(bubble.author)
        let body = previewBody(bubble)
        return CheinCopy(zh: "\(who.zh)：\(body.zh)", en: "\(who.en): \(body.en)")
    }

    func quoteLabel(_ id: String) -> CheinCopy {
        guard let quoted = model.messages.first(where: { $0.id == id }) else {
            return CheinCopy(zh: "原消息", en: "Original message")
        }
        return previewLine(quoted)
    }

    func accessLabel(_ bubble: L06Bubble) -> CheinCopy {
        switch bubble.kind {
        case .location:
            return CheinCopy(zh: "导航到\(bubble.text.zh)", en: "Navigate to \(bubble.text.en)")
        case .route:
            return CheinCopy(zh: "查看路线或报名详情", en: "View route or sign-up details")
        case .image:
            return CheinCopy(zh: "图片", en: "Image")
        case .voice:
            return CheinCopy(zh: "语音 \(bubble.duration) 秒", en: "Voice, \(bubble.duration) seconds")
        default:
            return bubble.text.zh.isEmpty ? CheinCopy(zh: "消息", en: "Message") : bubble.text
        }
    }

    // MARK: - Taps

    func tap(_ bubble: L06Bubble) {
        if live.isOn, bubble.kind != .image {
            tapLive(bubble)
            return
        }
        switch bubble.kind {
        case .image:
            let images = model.messages.filter { $0.kind == .image }
            viewerStart = images.firstIndex(where: { $0.id == bubble.id }) ?? 0
            session.bump(.light)
        case .voice:
            playVoice(bubble)
        case .location:
            let place = bubble.detail.map { CheinCopy(zh: "\(bubble.text.zh) · \($0.zh)", en: "\(bubble.text.en) · \($0.en)") } ?? bubble.text
            var items = [
                L06MenuItem("在地图中查看", "View on map") { session.go("roam-map") },
                L06MenuItem("Apple 地图", "Apple Maps") { session.toast("正在打开 Apple 地图", "Opening Apple Maps", haptic: .selection) },
                L06MenuItem("高德地图", "Amap") { session.toast("正在打开高德地图", "Opening Amap", haptic: .selection) },
                L06MenuItem("腾讯地图", "Tencent Maps") { session.toast("正在打开腾讯地图", "Opening Tencent Maps", haptic: .selection) }
            ]
            // 复制地址 only with a real address, written before the message says it was copied.
            if let copied = CheinMapApp.usable(bubble.detail?.text(lang) ?? "") {
                items.append(L06MenuItem("复制地址", "Copy address") {
                    CheinShareTargets.copy(copied)
                    session.toast("地址已复制", "Address copied")
                })
            }
            session.showMenu(place, items: items)
        case .route:
            session.go("topic-detail", context: ["topic": bubble.topicID ?? "t2"], zoom: true)
        case .card:
            openCard(bubble)
        default:
            break
        }
    }

    func openCard(_ bubble: L06Bubble) {
        if live.isOn {
            tapLive(bubble)
            return
        }
        // _shared.js CH.acts.cardOpen: `P.nav.push(page || 'notifications')`.
        session.go(bubble.topicID ?? "notifications", zoom: true)
    }

    func playVoice(_ bubble: L06Bubble) {
        if let index = model.messages.firstIndex(where: { $0.id == bubble.id }), model.messages[index].unplayed {
            withAnimation(CheinMotion.pop) { model.messages[index].unplayed = false }
        }
        session.bump(.selection)
        if model.playingID == bubble.id {
            model.playingID = nil
            return
        }
        model.playingID = bubble.id
        let id = bubble.id
        let seconds = min(max(bubble.duration, 1), 8)
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(seconds))
            if model.playingID == id { model.playingID = nil }
        }
    }

    func openProfile(_ id: String) {
        if live.isOn {
            if let member = liveMember(id) { session.go("member-profile", context: ["id": String(member)]) }
            return
        }
        guard id != "me", id != "sys" else { return }
        session.go("friend-profile", context: ["person": id])
    }

    func jumpTo(_ id: String) {
        if model.messages.contains(where: { $0.id == id }) {
            jump = id
            session.bump(.selection)
        } else {
            session.toast("原消息已不在当前列表", "The original message is no longer in the current list", haptic: .warning)
        }
    }

    func flash(_ id: String) {
        model.flashID = id
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(500))
            if model.flashID == id { model.flashID = nil }
        }
    }

    func later(_ milliseconds: Int, _ action: @escaping () -> Void) {
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(milliseconds))
            action()
        }
    }

    func startReply(_ bubble: L06Bubble) {
        withAnimation(CheinMotion.pop) {
            model.replyID = bubble.id
            model.voice = false
        }
        session.bump(.selection)
        later(60) { fieldFocused = true }
    }

    func reeditBubble(_ bubble: L06Bubble) {
        withAnimation(CheinMotion.glass) { model.voice = false }
        model.draft = bubble.text.text(lang)
        session.bump(.selection)
        later(60) { fieldFocused = true }
    }

    // MARK: - Long-press lift menu

    func openLift(_ id: String, rect: CGRect) {
        guard lift == nil, sheet == nil, viewerStart == nil else { return }
        if live.isOn {
            // Nothing the server can do with this message: no empty menu.
            guard let bubble = model.messages.first(where: { $0.id == id }), !liftItems(bubble).isEmpty else { return }
        }
        fieldFocused = false
        session.bump(.medium)
        lifted = false
        lift = L06ChatLift(id: id, rect: rect)
        later(16) {
            withAnimation(CheinMotion.pop) { lifted = true }
        }
    }

    func closeLift(then follow: (() -> Void)?) {
        withAnimation(CheinMotion.pop) { lifted = false }
        later(230) {
            lift = nil
            follow?()
        }
    }

    func liftItems(_ bubble: L06Bubble) -> [L06ChatMenuItem] {
        if live.isOn { return liveLiftItems(bubble) }
        var items: [L06ChatMenuItem] = []
        if bubble.kind == .text {
            items.append(L06ChatMenuItem(id: "copy", title: CheinCopy(zh: "复制", en: "Copy"), icon: "doc.on.doc"))
        }
        items.append(L06ChatMenuItem(id: "reply", title: CheinCopy(zh: "回复", en: "Reply"), icon: "arrowshape.turn.up.left"))
        items.append(L06ChatMenuItem(id: "forward", title: CheinCopy(zh: "转发", en: "Repost"), icon: "arrowshape.turn.up.right"))
        if kind == .room {
            items.append(L06ChatMenuItem(id: "mark", title: CheinCopy(zh: "标记", en: "Mark"), icon: "star"))
        }
        if bubble.kind == .image {
            items.append(L06ChatMenuItem(id: "save", title: CheinCopy(zh: "保存图片", en: "Save image"), icon: "square.and.arrow.down"))
        }
        if bubble.author == "me" {
            items.append(L06ChatMenuItem(id: "recall", title: CheinCopy(zh: "撤回", en: "Withdraw"), icon: "arrow.uturn.backward"))
            items.append(L06ChatMenuItem(id: "delete", title: CheinCopy(zh: "删除", en: "Delete"), icon: "trash", destructive: true))
        } else {
            items.append(L06ChatMenuItem(id: "report", title: CheinCopy(zh: "举报", en: "Report"), icon: "exclamationmark.triangle", destructive: true))
        }
        return items
    }

    @ViewBuilder
    var liftOverlay: some View {
        if let lift, let bubble = model.messages.first(where: { $0.id == lift.id }) {
            GeometryReader { geo in
                liftStage(lift, bubble: bubble, size: geo.size)
            }
        }
    }

    func liftStage(_ lift: L06ChatLift, bubble: L06Bubble, size: CGSize) -> some View {
        let trailingSide = bubble.author == "me" && kind == .direct
        let items = liftItems(bubble)
        let zero = lift.rect == .zero
        let pad: CGFloat = kind == .room ? CheinRadius.s : 0
        let height = zero ? CheinSpace.rowHeight : min(lift.rect.height + pad * 2, size.height * 0.45)
        let width = zero ? size.width - CheinSpace.side * 2 : min(lift.rect.width + pad * 2, size.width - CheinSpace.side)
        let lead = zero ? CheinSpace.side : max(CheinRadius.xs, lift.rect.minX - pad)
        let trail = zero ? CheinSpace.side : max(CheinRadius.xs, size.width - lift.rect.maxX - pad)
        // The server keeps no reactions.
        let bar = live.isOn ? 0 : L06ChatView.reactBarHeight + CheinRadius.xs
        let menu = CGFloat(items.count) * L06ChatView.menuRowHeight
        let total = bar + height + CheinRadius.s + menu
        let start = zero ? size.height * 0.3 : lift.rect.minY - pad
        let floor = CheinSpace.rowHeight * 1.5
        let ceiling = max(floor, size.height - CheinSpace.sectionTop - total + bar)
        let target = min(max(start, floor), ceiling)
        let top = (lifted ? target : start) - bar
        return ZStack(alignment: .topLeading) {
            Rectangle()
                .fill(.ultraThinMaterial)
                .overlay(CheinColor.ground.opacity(0.35))
                .opacity(lifted ? 1 : 0)
                .ignoresSafeArea()
                .onTapGesture { closeLift(then: nil) }
                .accessibilityLabel(Text(CheinCopy(zh: "关闭菜单", en: "Close menu").text(lang)))
                .accessibilityAddTraits(.isButton)
            VStack(alignment: trailingSide ? .trailing : .leading, spacing: 0) {
                if !live.isOn {
                    reactionBar(bubble)
                        .scaleEffect(lifted ? 1 : 0.6, anchor: trailingSide ? .bottomTrailing : .bottomLeading)
                        .opacity(lifted ? 1 : 0)
                        .padding(.bottom, CheinRadius.xs)
                }
                liftClone(bubble)
                    .frame(width: width, alignment: trailingSide ? .trailing : .leading)
                    .frame(maxHeight: height, alignment: .top)
                    .clipped()
                    .scaleEffect(lifted ? 1.04 : 1, anchor: trailingSide ? .trailing : .leading)
                    .allowsHitTesting(false)
                    .padding(.bottom, CheinRadius.s)
                liftMenu(bubble, items: items)
                    .scaleEffect(lifted ? 1 : 0.6, anchor: trailingSide ? .topTrailing : .topLeading)
                    .opacity(lifted ? 1 : 0)
            }
            .padding(.leading, trailingSide ? 0 : lead)
            .padding(.trailing, trailingSide ? trail : 0)
            .frame(width: size.width, alignment: trailingSide ? .trailing : .leading)
            .offset(y: top)
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
    }

    @ViewBuilder
    func liftClone(_ bubble: L06Bubble) -> some View {
        if kind == .room, let poll = livePoll(bubble) {
            L06ChatPollEmbed(poll: poll, interactive: false, vote: { _ in })
        } else if kind == .room {
            dcBody(bubble)
                .padding(CheinRadius.s)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        } else {
            bubbleBody(bubble)
        }
    }

    func reactionBar(_ bubble: L06Bubble) -> some View {
        HStack(spacing: 0) {
            ForEach(L06ChatView.reactions, id: \.self) { emoji in
                Button {
                    closeLift(then: nil)
                    withAnimation(CheinMotion.pop) { model.toggleReact(emoji, on: bubble.id) }
                    session.bump(.light)
                } label: {
                    Text(emoji)
                        .font(.chein(.title3))
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L06ChatReactStyle())
                .accessibilityLabel(Text(CheinCopy(zh: "回应 \(emoji)", en: "React \(emoji)").text(lang)))
            }
        }
        .padding(.horizontal, CheinRadius.xs / 2)
        .frame(height: L06ChatView.reactBarHeight)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(Capsule().stroke(CheinColor.secondaryFill, lineWidth: 0.5))
    }

    func liftMenu(_ bubble: L06Bubble, items: [L06ChatMenuItem]) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { offset, item in
                if offset > 0 {
                    Rectangle().fill(CheinColor.secondaryFill).frame(height: 0.5)
                }
                Button { runLift(item.id, bubble: bubble) } label: {
                    HStack(spacing: CheinRadius.s) {
                        L06Label(item.title, color: item.destructive ? CheinColor.destructive : CheinColor.textPrimary)
                        Spacer(minLength: CheinRadius.xs)
                        Image(systemName: item.icon)
                            .font(.chein(.body))
                            .foregroundStyle(item.destructive ? CheinColor.destructive : CheinColor.textPrimary)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: L06ChatView.menuRowHeight)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L06PressStyle())
                .accessibilityLabel(Text(item.title.text(lang)))
            }
        }
        .frame(width: L06ChatView.menuWidth)
        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.m))
        .overlay(CheinRadius.continuous(CheinRadius.m).stroke(CheinColor.secondaryFill, lineWidth: 0.5))
    }

    func runLift(_ key: String, bubble: L06Bubble) {
        closeLift { runAction(key, bubble: bubble) }
    }

    /// One action of a message's menu: from the drawn lift menu (samples) or from the system context menu (live).
    func runAction(_ key: String, bubble: L06Bubble) {
        switch key {
        case "copy":
            // A poll copies its question, not the line that announces it.
            L06Paste.copy(livePoll(bubble)?.question.text(lang) ?? bubble.text.text(lang))
            session.toast("已复制", "Copied")
        case "reply":
            startReply(bubble)
        case "forward":
            sheet = .forward
        case "mark":
            session.toast("已标记，可在频道顶部查看", "Marked. Find it at the top of the channel")
        case "save":
            session.toast("已保存到相册", "Saved to Photos")
        case "recall":
            recall(bubble.id)
        case "delete":
            confirmDelete(bubble.id)
        case "report":
            if live.isOn { reportLive(messageID: U3ChatLive.serverID(bubble.id)) } else { reportReasons() }
        default:
            break
        }
    }

    func recall(_ id: String) {
        guard let index = model.messages.firstIndex(where: { $0.id == id }) else { return }
        withAnimation(CheinMotion.sheet) {
            if model.messages[index].kind != .text {
                model.messages[index].text = CheinCopy(zh: "", en: "")
            }
            model.messages[index].kind = .recalled
            model.messages[index].reacts = [:]
        }
        session.toast("已撤回", "Withdrawn")
    }

    func confirmDelete(_ id: String) {
        session.ask(
            CheinCopy(zh: "删除这条消息？", en: "Delete this message?"),
            message: CheinCopy(zh: "只会从你的设备上删除，对方仍能看到。", en: "This only deletes it from your device. The other person can still see it."),
            confirm: CheinCopy(zh: "删除", en: "Delete")
        ) {
            withAnimation(CheinMotion.sheet) { model.messages.removeAll { $0.id == id } }
            session.toast("已删除", "Deleted", haptic: .medium)
        }
    }

    func deleteWithUndo(_ id: String) {
        guard let index = model.messages.firstIndex(where: { $0.id == id }) else { return }
        let removed = model.messages[index]
        withAnimation(CheinMotion.sheet) { _ = model.messages.remove(at: index) }
        session.offerUndo(CheinCopy(zh: "已删除", en: "Deleted")) {
            model.holdScroll = true
            withAnimation(CheinMotion.pop) {
                model.messages.insert(removed, at: min(index, model.messages.count))
            }
        }
    }

    var reportReasonList: [CheinCopy] {
        [
            CheinCopy(zh: "广告或营销骚扰", en: "Ads or marketing spam"),
            CheinCopy(zh: "色情低俗或违法内容", en: "Pornographic, vulgar, or illegal content"),
            CheinCopy(zh: "诈骗或虚假信息", en: "Scam or misinformation"),
            CheinCopy(zh: "辱骂或人身攻击", en: "Abuse or personal attacks"),
            CheinCopy(zh: "其他问题", en: "Other issue")
        ]
    }

    static func loadError(room: Bool = false, busy: Bool = false, retry: @escaping () -> Void) -> L06ChatStateBox {
        L06ChatStateBox(
            icon: "exclamationmark.triangle",
            title: room ? CheinCopy(zh: "频道消息加载失败", en: "Couldn't load channel messages") : CheinCopy(zh: "消息加载失败", en: "Couldn’t load messages"),
            detail: L06StateCopy.network,
            actionTitle: CheinCopy(zh: "重试", en: "Retry"),
            busy: busy,
            action: retry
        )
    }

    static let reportDone = CheinCopy(zh: "举报已提交，我们会尽快处理", en: "Report submitted. We'll handle it soon")

    /// `send` nil: the sample chat only says that it is done.
    func reportReasons(send: ((CheinCopy) -> Void)? = nil) {
        session.showMenu(CheinCopy(zh: "选择举报原因", en: "Choose a report reason"), items: reportReasonList.map { reason in
            L06MenuItem(reason.zh, reason.en) {
                if let send { send(reason) } else { session.toast(Self.reportDone) }
            }
        })
    }

    func resend(_ bubble: L06Bubble) {
        if live.isOn {
            resendLive(bubble.id)
            return
        }
        session.showMenu(CheinCopy(zh: "这条消息没有发送成功", en: "This message wasn't sent"), items: [
            L06MenuItem("重新发送", "Resend") {
                model.resend(bubble.id, session: session)
            },
            L06MenuItem("删除", "Delete", destructive: true) {
                deleteWithUndo(bubble.id)
            }
        ])
    }

    // MARK: - Overlays

    @ViewBuilder
    var recorderOverlay: some View {
        if model.holding, let start = holdStarted {
            GeometryReader { geo in
                L06ChatRecorder(start: start, cancel: model.cancelVoice)
                    .position(x: geo.size.width / 2, y: geo.size.height * 0.42)
            }
            .allowsHitTesting(false)
            .transition(.scale(scale: 0.8).combined(with: .opacity))
        }
    }

    @ViewBuilder
    var viewerOverlay: some View {
        if let start = viewerStart {
            let images = model.messages.filter { $0.kind == .image }
            L06ChatViewer(
                paths: images.map { L06ChatPhoto.path(for: $0) },
                start: min(start, max(0, images.count - 1)),
                onClose: { viewerStart = nil },
                // A real picture is only looked at: saving and forwarding are not connected.
                onSave: live.isOn ? nil : { session.toast("已保存到相册", "Saved to Photos") },
                onForward: live.isOn ? nil : { session.openShare() },
                onMore: live.isOn ? nil : { viewerMore() }
            )
        }
    }

    var liveViewerShown: Binding<Bool> {
        Binding(get: { live.isOn && viewerStart != nil }, set: { if !$0 { viewerStart = nil } })
    }

    /// The same viewer, presented by the system: pictures page sideways, the close button and a tap close it.
    @ViewBuilder
    var liveViewer: some View {
        let images = model.messages.filter { $0.kind == .image }
        L06ChatViewer(
            paths: images.map { L06ChatPhoto.path(for: $0) },
            start: min(viewerStart ?? 0, max(0, images.count - 1)),
            cover: true,
            onClose: { viewerStart = nil },
            // A real picture is only looked at: saving and forwarding are not connected.
            onSave: nil,
            onForward: nil,
            onMore: nil
        )
    }

    func viewerMore() {
        session.showMenu(nil, items: [
            L06MenuItem("保存图片", "Save image") { session.toast("已保存到相册", "Saved to Photos") },
            L06MenuItem("识别图中二维码", "Scan QR code in image") { session.toast("未识别到二维码", "No QR code detected", haptic: .warning) },
            L06MenuItem("举报", "Report", destructive: true) { reportReasons() }
        ])
    }

    /// The same content as before in a system sheet: detents, grabber, swipe down and the system Close. Its safe area
    /// follows the keyboard, so the search field stays above it. 表情 stays open after a tap, as it did.
    func chatSheet(_ item: L06ChatSheet) -> some View {
        CheinSheetRoot {
            sheetContent(item)
                .padding(CheinSpace.side)
                .cheinSheetBody()
                .cheinSheetBar(sheetTitle(item).text(lang), close: { sheet = nil })
        }
        .cheinPresentation(.medium)
        .environmentObject(session)
    }

    // MARK: - Composer

    var canSend: Bool {
        !model.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var composerLocked: Bool {
        if ["loading", "error", "missing", "no-permission", "not-member"].contains(model.phase) { return true }
        return model.phase == "ended" && kind == .direct
    }

    var hasReadonly: Bool {
        if isSystem { return true }
        if live.isOn { return live.readOnlyLine != nil }
        guard kind == .room else { return false }
        return model.roomReadonly || model.phase == "ended"
    }

    var composer: some View {
        VStack(spacing: 0) {
            Rectangle().fill(CheinColor.secondaryFill).frame(height: 0.5)
            composerBody
        }
        .background(CheinColor.ground)
    }

    @ViewBuilder
    var composerBody: some View {
        if kind == .direct, model.request, !(live.isOn && live.blockedByMe == true) {
            L06IMRequests.Decision(name: peerName.text(lang), accept: acceptRequest, delete: deleteRequest, block: blockRequest) {
                if live.isOn { reportLive(messageID: nil) } else { session.report(CheinCopy(zh: "对方", en: "them")) }
            }
            // One tap, one request: the bar waits for the server's answer.
            .disabled(live.isOn && live.busy)
            .transition(.move(edge: .bottom).combined(with: .opacity))
        } else if kind == .direct, model.gateSent == true {
            L06IMRequests.SenderNote(sent: true)
                .padding(.bottom, CheinRadius.xs)
        } else if hasReadonly {
            readonlyBar
        } else if model.phase == "blocked" {
            tipBar(CheinCopy(zh: "你已拉黑对方，无法发送消息", en: "You've blocked them and can't send messages"), actionTitle: CheinCopy(zh: "解除拉黑", en: "Unblock")) { confirmUnblock() }
        } else if model.phase == "banned" {
            tipBar(CheinCopy(zh: "你已被管理员禁言至 今天 23:59", en: "You've been muted by an admin until 23:59 today"), actionTitle: CheinCopy(zh: "申诉", en: "Appeal")) { session.go("appeal") }
        } else if composerLocked {
            lockedComposer
        } else {
            activeComposer
        }
    }

    @ViewBuilder
    var readonlyBar: some View {
        if isSystem {
            tipBar(CheinCopy(zh: "城瘾小助手不接收回复", en: "Chein Assistant doesn't accept replies"))
        } else if live.isOn {
            if let line = live.readOnlyLine { tipBar(line) }
        } else if model.roomReadonly, model.channelType == "announce" {
            followBar
        } else if model.roomReadonly {
            tipBar(CheinCopy(zh: "你没有在此频道发言的权限", en: "You don't have permission to speak in this channel"), icon: "lock.fill")
        } else {
            tipBar(CheinCopy(zh: "频道已归档，不能再发送消息", en: "Channel archived. You can't send messages"))
        }
    }

    func tipBar(_ text: CheinCopy, icon: String? = nil, actionTitle: CheinCopy? = nil, action: (() -> Void)? = nil) -> some View {
        let arrangement = kind == .direct
            ? AnyLayout(VStackLayout(spacing: 0))
            : AnyLayout(HStackLayout(spacing: CheinRadius.xs))
        return arrangement {
            if let icon {
                Image(systemName: icon)
                    .font(.chein(.footnote))
                    .foregroundStyle(L06ChatInk.muted)
            }
            L06Label(text, style: .footnote, color: L06ChatInk.muted, alignment: .center)
            if let actionTitle, let action {
                Button(action: action) {
                    L06Label(actionTitle, style: .footnote, color: CheinColor.accent)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L06PressStyle())
            }
        }
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
        .padding(.horizontal, CheinSpace.side)
    }

    /// The words in the switched-off bar. QA-476: while a real chat is read, or its read failed on the network, nothing
    /// says it is closed, so the bar keeps its own 发消息…; 会话不可用 only for a chat that is.
    var lockedLine: CheinCopy {
        live.isOn && ["loading", "error"].contains(model.phase)
            ? CheinCopy(zh: "发消息…", en: "Send a message…")
            : CheinCopy(zh: "会话不可用", en: "Session unavailable")
    }

    var lockedComposer: some View {
        HStack(spacing: CheinRadius.xs) {
            Image(systemName: "plus")
                .font(.chein(.body, weight: .semibold))
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(CheinColor.surface, in: Circle())
            HStack(spacing: 0) {
                L06Label(lockedLine, style: .subhead, color: CheinColor.textTertiary)
                Spacer(minLength: 0)
                Image(systemName: "arrow.up")
                    .font(.chein(.subhead, weight: .bold))
                    .frame(width: 36, height: 36)
                    .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.m))
            }
            .padding(.leading, CheinSpace.side)
            .padding(.trailing, CheinRadius.xs / 2)
            .frame(minHeight: CheinHit.minimum)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .overlay(CheinRadius.continuous(CheinRadius.card).strokeBorder(CheinColor.textPrimary.opacity(0.1), lineWidth: 0.5))
        }
        .foregroundStyle(CheinColor.textTertiary)
        .padding(.horizontal, CheinRadius.s)
        .padding(.vertical, CheinRadius.xs)
        .opacity(0.45)
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(lockedLine.text(lang)))
    }

    var placeholder: CheinCopy {
        if kind == .room {
            return CheinCopy(zh: "发消息到 #\(model.channelName.zh)", en: "Message #\(model.channelName.en)")
        }
        return CheinCopy(zh: "发消息…", en: "Send a message…")
    }

    /// ＋ / ☺ / send sit in fixed 44 pt circles: at the largest text sizes their glyphs stop at xLarge, in a direct
    /// chat as in a room, so they never overflow the circle. The text field keeps the reader's size.
    private var composerIconSize: DynamicTypeSize {
        typeSize.isAccessibilitySize ? .xLarge : typeSize
    }

    var activeComposer: some View {
        VStack(spacing: CheinRadius.xs) {
            if let reply = model.messages.first(where: { $0.id == model.replyID }) {
                replyBar(reply)
            }
            // channel/_shared.js:114 `.channel-composer .bar{gap:8px}` between ＋ and the field.
            HStack(alignment: .bottom, spacing: 8) {
                if !live.isOn || !livePlusItems.isEmpty {
                    plusButton
                        .dynamicTypeSize(composerIconSize)
                }
                if L06UnservedGate.showsVoice() {
                    voiceToggle
                        .dynamicTypeSize(composerIconSize)
                }
                if model.voice && L06UnservedGate.showsVoice() {
                    voiceHold
                        .transition(.opacity.combined(with: .scale(scale: 0.96)))
                } else {
                    field
                        .transition(.opacity.combined(with: .scale(scale: 0.96)))
                }
            }
            .animation(CheinMotion.glass, value: model.voice)
            // The HTML draws line icons here (☺ is an outline). A filled variant set above the composer, as a tab or
            // bar container does, turned face.smiling into a white filled face. `.symbolVariant(.none)` has no effect
            // (Apple: set the environment value to ignore a variant set further up), so the value is reset here.
            .environment(\.symbolVariants, .none)
            if model.phase == "keyboard" { keyboard }
        }
        .padding(.horizontal, CheinRadius.s)
        .padding(.top, CheinRadius.xs)
        .animation(CheinMotion.pop, value: model.replyID)
    }

    func replyBar(_ reply: L06Bubble) -> some View {
        HStack(spacing: CheinRadius.xs) {
            Image(systemName: "arrowshape.turn.up.left")
                .font(.chein(.footnote, weight: .semibold))
            L06Label(CheinCopy(zh: "回复 \(previewLine(reply).zh)", en: "Replying to \(previewLine(reply).en)"), style: .footnote, color: CheinColor.textSecondary, lines: 2)
            Spacer(minLength: 0)
            Button {
                withAnimation(CheinMotion.pop) { model.replyID = nil }
                session.bump(.selection)
            } label: {
                Image(systemName: "xmark")
                    .font(.chein(.caption, weight: .bold))
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(CheinCopy(zh: "取消回复", en: "Cancel reply").text(lang)))
        }
        .foregroundStyle(CheinColor.textSecondary)
        .padding(.leading, CheinRadius.s)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    var plusButton: some View {
        Button { plus() } label: {
            Image(systemName: "plus")
                .font(.chein(.body, weight: .semibold))
                .rotationEffect(.degrees(plusTurn ? 45 : 0))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(L06ChatInk.raised, in: Circle())
        }
        .buttonStyle(L06PressStyle())
        .accessibilityLabel(Text((live.isOn ? livePlusLabel : CheinCopy(zh: "添加图片、位置或路线", en: "Add images, locations, or routes")).text(lang)))
        .cheinMenuSource()
    }

    var voiceToggle: some View {
        Button {
            withAnimation(CheinMotion.glass) { model.voice.toggle() }
            session.bump(.selection)
            if !model.voice { later(60) { fieldFocused = true } } else { fieldFocused = false }
        } label: {
            Image(systemName: model.voice ? "keyboard" : "mic.fill")
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(L06ChatInk.raised, in: Circle())
                .contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(L06PressStyle())
        .accessibilityLabel(Text(model.voice ? CheinCopy(zh: "切换到键盘", en: "Switch to keyboard").text(lang) : CheinCopy(zh: "切换到语音", en: "Switch to voice").text(lang)))
    }

    var field: some View {
        HStack(alignment: .bottom, spacing: 0) {
            TextField(placeholder.text(lang), text: $model.draft, prompt: Text(placeholder.text(lang)).foregroundColor(L06ChatInk.muted), axis: .vertical)
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textPrimary)
                .lineLimit(1...5)
                .focused($fieldFocused)
                .padding(.leading, CheinRadius.s + 2)
                .padding(.vertical, CheinRadius.xs + 3)
                .frame(minHeight: CheinHit.minimum)
                .l06FieldTap($fieldFocused)
                .accessibilityLabel(Text(CheinCopy(zh: "消息内容", en: "Message content").text(lang)))
                .onChange(of: model.draft) { old, new in draftChanged(old: old, new: new) }
            Button { sheet = .emoji } label: {
                // Reference composer: a light line smiley in the ink colour.
                Image(systemName: "face.smiling")
                    .font(.chein(.title3, weight: .light))
                    .dynamicTypeSize(composerIconSize)
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .contentShape(Rectangle())
            }
            .buttonStyle(L06PressStyle())
            .accessibilityLabel(Text(CheinCopy(zh: "表情", en: "Emoji").text(lang)))
            sendKey
                .dynamicTypeSize(composerIconSize)
        }
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .overlay(CheinRadius.continuous(CheinRadius.card).strokeBorder(CheinColor.textPrimary.opacity(0.1), lineWidth: 0.5))
    }

    var sendKey: some View {
        Button { send() } label: {
            Image(systemName: "arrow.up")
                .font(.chein(.subhead, weight: .bold))
                .foregroundStyle(canSend ? CheinColor.primaryText : CheinColor.textTertiary)
                .frame(width: 36, height: 36)
                .background(canSend ? CheinColor.primaryFill : CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.m))
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(L06ChatSendStyle())
        .animation(CheinMotion.glass, value: canSend)
        .accessibilityLabel(Text(CheinCopy(zh: "发送", en: "Send").text(lang)))
    }

    func send() {
        if canSend {
            if live.isOn { sendLiveDraft() } else { model.sendDraft(session) }
        } else {
            fieldFocused = true
        }
    }

    func draftChanged(old: String, new: String) {
        if new.contains("\n") {
            model.draft = new.replacingOccurrences(of: "\n", with: "")
            if live.isOn { sendLiveDraft() } else { model.sendDraft(session) }
            return
        }
        // No member list from the server yet: "@" is plain text in a real group.
        if kind == .room, !live.isOn, new.count > old.count, new.hasSuffix("@") {
            sheet = .mention
        }
    }

    var holdTitle: CheinCopy {
        guard model.holding else { return CheinCopy(zh: "按住 说话", en: "Hold to talk") }
        return model.cancelVoice ? CheinCopy(zh: "松开手指，取消发送", en: "Release to cancel") : CheinCopy(zh: "松开 发送", en: "Release to send")
    }

    var voiceHold: some View {
        L06Label(holdTitle, style: .subhead, weight: .semibold, alignment: .center)
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            .background(model.holding ? CheinColor.secondaryFill : CheinColor.surface, in: Capsule())
            .scaleEffect(model.holding ? 0.97 : 1)
            .animation(CheinMotion.press, value: model.holding)
            .contentShape(Capsule())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        if holdStarted == nil {
                            holdStarted = Date()
                            withAnimation(CheinMotion.pop) { model.holding = true }
                            session.bump(.light)
                        }
                        let cancel = value.translation.height < -CheinSpace.fieldHeight
                        if cancel != model.cancelVoice {
                            model.cancelVoice = cancel
                            session.bump(.selection)
                        }
                    }
                    .onEnded { _ in finishHold() }
            )
            .accessibilityLabel(Text(CheinCopy(zh: "按住说话，松开发送", en: "Hold to talk, release to send").text(lang)))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { model.sendVoice(session, duration: 3) }
    }

    func finishHold() {
        let cancel = model.cancelVoice
        let elapsed = Date().timeIntervalSince(holdStarted ?? Date())
        withAnimation(CheinMotion.glass) {
            model.holding = false
            model.cancelVoice = false
        }
        holdStarted = nil
        if cancel {
            session.toast("已取消发送", "Sending canceled", haptic: .warning)
        } else if elapsed < 0.6 {
            session.toast("说话时间太短", "Recording too short", haptic: .warning)
        } else {
            model.sendVoice(session, duration: max(1, Int(elapsed.rounded())))
        }
    }

    var keyboard: some View {
        let rows = ["qwertyuiop", "asdfghjkl", "zxcvbnm"]
        return VStack(spacing: CheinRadius.xs + 1) {
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                HStack(spacing: 5) {
                    if index == 2 {
                        keyCap("⇧", wide: true) { session.bump(.selection) }
                    }
                    ForEach(Array(row), id: \.self) { key in
                        keyCap(String(key)) {
                            model.draft.append(key)
                            session.bump(.selection)
                        }
                    }
                    if index == 2 {
                        keyCap("⌫", wide: true) {
                            if !model.draft.isEmpty { model.draft.removeLast() }
                            session.bump(.selection)
                        }
                        .accessibilityLabel(Text(CheinCopy(zh: "删除", en: "Delete").text(lang)))
                    }
                }
            }
            HStack(spacing: 5) {
                keyCap("123", wide: true) { session.bump(.selection) }
                keyCap("😀", wide: true) {
                    model.draft.append("😀")
                    session.bump(.selection)
                }
                keyCap(CheinCopy(zh: "空格", en: "Space").text(lang), flexible: true) {
                    model.draft.append(" ")
                    session.bump(.selection)
                }
                Button {
                    model.sendDraft(session, warnIfEmpty: true)
                } label: {
                    Text(CheinCopy(zh: "发送", en: "Send").text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(canSend ? CheinColor.primaryText : CheinColor.textTertiary)
                        .frame(minWidth: CheinSpace.fieldHeight, minHeight: CheinHit.minimum - 2)
                        .background(canSend ? CheinColor.primaryFill : CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.xs))
                }
                .buttonStyle(.plain)
                .animation(CheinMotion.glass, value: canSend)
                .accessibilityLabel(Text(CheinCopy(zh: "发送", en: "Send").text(lang)))
            }
        }
        .padding(.top, CheinRadius.xs)
        .padding(.horizontal, CheinRadius.xs / 2)
        .background(L06ChatInk.raised.ignoresSafeArea(edges: .bottom))
        .padding(.horizontal, -CheinRadius.s)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    func keyCap(_ title: String, wide: Bool = false, flexible: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.chein(wide || flexible ? .footnote : .title3))
                .foregroundStyle(CheinColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(minWidth: wide ? CheinSpace.cta : 0, maxWidth: flexible ? 190 : (wide ? nil : 34), minHeight: CheinHit.minimum - 2)
                .background(wide ? CheinColor.secondaryFill : CheinColor.textTertiary, in: CheinRadius.continuous(CheinRadius.xs))
        }
        .buttonStyle(L06PressStyle())
    }

    // MARK: - Menus

    func plus() {
        withAnimation(CheinMotion.pop) { plusTurn = true }
        later(400) { withAnimation(CheinMotion.pop) { plusTurn = false } }
        session.showMenu(CheinCopy(zh: "发送", en: "Send"), items: live.isOn ? livePlusItems : plusMenuItems)
    }

    private var plusMenuItems: [L06MenuItem] {
        var items = [
            L06MenuItem("图片", "Photo") { sheet = .photos },
            L06MenuItem("拍摄", "Camera") { sheet = .photos },
            L06MenuItem("位置", "Location") { sheet = .location },
            L06MenuItem("路线", "Route") { sheet = .routes }
        ]
        // 1.0: voice messages are not served (`CheinUnservedFeature.voiceVideoFileMessages`).
        if L06UnservedGate.plusItems().contains("voice") {
            items.append(L06MenuItem("语音", "Voice") {
                withAnimation(CheinMotion.glass) { model.voice = true }
                fieldFocused = false
            })
        }
        return items
    }

    func more() {
        guard kind == .direct else { return }
        if live.isOn {
            session.showMenu(CheinCopy(zh: "更多", en: "More"), items: liveMoreItems)
            return
        }
        if isSystem {
            session.showMenu(CheinCopy(zh: "更多", en: "More"), items: [
                L06MenuItem("隐藏会话", "Hide chat", destructive: true) { hideChat() }
            ])
            return
        }
        let person = peerName
        let blocked = model.phase == "blocked"
        session.showMenu(CheinCopy(zh: "更多", en: "More"), items: [
            L06MenuItem("查看对方主页", "View their profile") { openProfile(model.peer) },
            L06MenuItem("查找聊天记录", "Search chat history") { sheet = .search },
            L06MenuItem(model.muted ? "恢复提醒" : "消息免打扰", model.muted ? "Unmute" : "Mute") {
                model.muted.toggle()
                session.toast(model.muted ? "已开启免打扰" : "已关闭免打扰", model.muted ? "Muted" : "Unmuted", haptic: .selection)
            },
            L06MenuItem("举报这条消息", "Report this message") { session.report(CheinCopy(zh: "这条消息", en: "this message")) },
            L06MenuItem("举报对方", "Report them") { session.report(CheinCopy(zh: "对方", en: "them")) },
            L06MenuItem(blocked ? "解除拉黑" : "拉黑", blocked ? "Unblock" : "Block", destructive: !blocked) {
                if blocked {
                    confirmUnblock()
                } else {
                    session.ask(CheinCopy(zh: "拉黑\(person.zh)？", en: "Block \(person.en)?"), message: CheinCopy(zh: "拉黑后，对方将无法给你发消息，也看不到你的动态。", en: "Once blocked, they can't message you or see your updates."), confirm: CheinCopy(zh: "拉黑", en: "Block")) {
                        withAnimation(CheinMotion.sheet) {
                            model.phase = "blocked"
                            model.replyID = nil
                        }
                        session.toast("已拉黑", "Blocked", haptic: .warning)
                    }
                }
            },
            L06MenuItem("隐藏会话", "Hide chat", destructive: true) { hideChat() }
        ])
    }

    // MARK: stranger-DM request (recipient side)

    func acceptRequest() {
        if live.isOn { decideLiveRequest(accept: true); return }
        withAnimation(CheinMotion.sheet) { model.request = false }
        session.toast("已接受，现在可以聊天了", "Accepted. You can chat now", haptic: .success)
    }

    func deleteRequest() {
        session.ask(CheinCopy(zh: "删除这条消息请求？", en: "Delete this message request?"), message: CheinCopy(zh: "对方不会收到通知。", en: "They won't be notified."), confirm: CheinCopy(zh: "删除", en: "Delete")) {
            if live.isOn { decideLiveRequest(accept: false); return }
            session.back()
            session.toast("已删除请求", "Request deleted")
        }
    }

    func blockRequest() {
        if live.isOn { confirmLiveBlock(); return }
        let person = peerName
        session.ask(CheinCopy(zh: "拉黑\(person.zh)？", en: "Block \(person.en)?"), message: CheinCopy(zh: "拉黑后，对方将无法给你发消息，也看不到你的动态。", en: "Once blocked, they can't message you or see your updates."), confirm: CheinCopy(zh: "拉黑", en: "Block")) {
            withAnimation(CheinMotion.sheet) {
                model.request = false
                model.phase = "blocked"
            }
            session.toast("已拉黑", "Blocked", haptic: .warning)
        }
    }

    func confirmUnblock() {
        session.ask(CheinCopy(zh: "解除拉黑？", en: "Unblock?"), message: CheinCopy(zh: "解除后可以继续和对方聊天。", en: "You can keep chatting with them after this."), confirm: CheinCopy(zh: "解除拉黑", en: "Unblock")) {
            if live.isOn {
                setLiveBlocked(false)
                return
            }
            withAnimation(CheinMotion.sheet) { model.phase = "normal" }
            session.toast("已解除拉黑", "Unblocked")
        }
    }

    func hideChat() {
        session.ask(CheinCopy(zh: "隐藏这个会话？", en: "Hide this chat?"), message: CheinCopy(zh: "有新消息时会重新出现在消息列表。", en: "It will reappear in your message list when there's a new message."), confirm: CheinCopy(zh: "隐藏", en: "Hide")) {
            session.back()
            session.toast("已隐藏会话", "Chat hidden")
        }
    }

    func loadEarlier() {
        guard !model.loadingEarlier else { return }
        if live.isOn {
            loadLiveEarlier()
            return
        }
        withAnimation(CheinMotion.glass) { model.loadingEarlier = true }
        let fail = model.phase == "load-more"
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(800))
            withAnimation(CheinMotion.glass) { model.loadingEarlier = false }
            if fail {
                withAnimation(CheinMotion.pop) { model.loadFailed = true }
                session.bump(.warning)
                return
            }
            model.keepTop = model.messages.first?.id
            model.messages.insert(contentsOf: L06ChatBox.earlier(author: model.peer), at: 0)
            model.noMore = true
            session.bump(.selection)
        }
    }

    func retry() {
        guard !retrying else { return }
        if live.isOn {
            Task { @MainActor in await live.open() }
            return
        }
        retrying = true
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(700))
            retrying = false
            withAnimation(CheinMotion.sheet) { model.bootstrap(session: session, catalogState: "normal", params: route.params) }
        }
    }

    // MARK: - Sheets

    @ViewBuilder
    var reviewSheet: some View {
        if live.isOn {
            liveReviewSheet
        } else if model.phase == "review-loading" {
            ProgressView().tint(CheinColor.textSecondary)
            L06Label(CheinCopy(zh: "正在读取当前审核记录…", en: "Reading this review record…"), style: .footnote, color: CheinColor.textSecondary)
        } else {
            L06Label(CheinCopy(zh: "你提交的内容未通过审核", en: "What you submitted didn't pass review"), style: .body, weight: .semibold)
            L06Label(CheinCopy(zh: "原因：含广告", en: "Reason: contains advertising"), style: .footnote, color: CheinColor.textSecondary)
            L06Label(CheinCopy(zh: "联系客服并提供任务编号", en: "Contact support and give the task number"), style: .footnote, color: CheinColor.textSecondary)
            if model.phase == "review-error" {
                L06Banner(text: CheinCopy(zh: "审核记录加载失败", en: "Couldn't load the review record"))
                L06Label(L06StateCopy.network, style: .footnote, color: CheinColor.destructive)
                CheinButton(CheinCopy(zh: "重试", en: "Retry").text(lang)) { model.phase = "review" }
            }
        }
    }

    func sheetTitle(_ item: L06ChatSheet) -> CheinCopy {
        switch item {
        case .search where kind == .room:
            return CheinCopy(zh: "搜索 #\(model.channelName.zh)", en: "Search #\(model.channelName.en)")
        case .roster:
            let count = L06ChatBox.room(model.serverID).members.count
            return CheinCopy(zh: "成员 · \(count)", en: "Members · \(count)")
        default:
            return item.title
        }
    }

    @ViewBuilder
    func sheetContent(_ item: L06ChatSheet) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            switch item {
            case .search:
                L06Search(prompt: kind == .room ? CheinCopy(zh: "搜索消息", en: "Search messages") : CheinCopy(zh: "搜索", en: "Search"), text: $sheetQuery)
                    .accessibilityLabel(Text(CheinCopy(zh: "搜索聊天记录", en: "Search chat history").text(lang)))
                searchList
            case .photos:
                photoGrid
            case .location:
                L06Search(prompt: CheinCopy(zh: "搜索地点", en: "Search places"), text: $sheetQuery)
                choiceList(filtered(L06Lists.places), icon: "mappin.and.ellipse") { place in
                    sheet = nil
                    model.append(kind: .location, text: place.title, detail: place.detail, session: session)
                }
            case .review:
                reviewSheet
            case .routes where live.isOn:
                L06ChatLiveRoutes(load: loadLiveRoutes) { route in
                    sheet = nil
                    sendLiveRoute(route)
                }
            case .routes:
                if model.phase == "routes-loading" {
                    ProgressView().tint(CheinColor.textSecondary)
                    L06Label(CheinCopy(zh: "正在加载路线", en: "Loading routes"), style: .footnote, color: CheinColor.textSecondary)
                } else if model.phase == "routes-error" {
                    L06ChatStateBox(icon: "exclamationmark.triangle", title: CheinCopy(zh: "路线加载失败", en: "Couldn't load routes"), detail: L06StateCopy.network)
                    CheinButton(CheinCopy(zh: "重试", en: "Retry").text(lang)) { model.phase = "normal"; sheet = nil }
                } else {
                L06Search(prompt: CheinCopy(zh: "搜索路线", en: "Search routes"), text: $sheetQuery)
                let routes = filtered(L06Lists.topics)
                if routes.isEmpty {
                    L06ChatStateBox(icon: "magnifyingglass", title: CheinCopy(zh: "没有找到路线", en: "No routes found"), detail: CheinCopy(zh: "换个关键词试试", en: "Try another keyword"))
                } else {
                    choiceList(routes, icon: nil) { topic in
                        sheet = nil
                        model.append(kind: .route, text: topic.title, detail: topic.detail, topicID: topic.id, session: session)
                    }
                }
                }
            case .emoji:
                emojiGrid
                CheinButton(CheinCopy(zh: "完成", en: "Done").text(lang), haptic: .selection) { sheet = nil }
            case .forward:
                forwardList
            case .mention:
                mentionList
            case .roster:
                rosterSheet
            case .notice:
                L06Label(CheinCopy(zh: "群主·老陈 · 今天 17:40 发布", en: "Group owner · Lao Chen · posted today 17:40"), style: .footnote, color: CheinColor.textTertiary)
                L06Label(model.notice ?? CheinCopy(zh: "暂无公告", en: "No announcements yet"))
                HStack(spacing: CheinRadius.s) {
                    CheinButton(CheinCopy(zh: "知道了", en: "Got it").text(lang), kind: .secondary, haptic: .selection) { sheet = nil }
                    if L06UnservedGate.showsChannelSettings(owner: model.roomOwner) {
                        CheinButton(CheinCopy(zh: "编辑", en: "Edit").text(lang)) {
                            sheet = nil
                            session.go("channel-info", context: ["channel": model.serverID])
                        }
                    }
                }
            }
        }
    }

    func filtered(_ items: [L06Named]) -> [L06Named] {
        let query = sheetQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return items }
        return items.filter {
            $0.title.text(lang).localizedCaseInsensitiveContains(query) || $0.detail.text(lang).localizedCaseInsensitiveContains(query)
        }
    }

    var searchList: some View {
        let query = sheetQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        let found = model.messages.filter { bubble in
            guard bubble.kind == .text else { return false }
            guard !query.isEmpty else { return true }
            return bubble.text.text(lang).localizedCaseInsensitiveContains(query) || searchName(bubble.author).text(lang).localizedCaseInsensitiveContains(query)
        }
        return Group {
            if found.isEmpty {
                L06ChatStateBox(icon: "magnifyingglass", title: kind == .room ? CheinCopy(zh: "没有找到相关消息", en: "No matching messages found") : CheinCopy(zh: "没有找到相关记录", en: "No matching records found"))
            } else {
                VStack(spacing: 0) {
                    ForEach(found) { bubble in
                        Button {
                            sheet = nil
                            later(120) { jumpTo(bubble.id) }
                        } label: {
                            VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                                L06Label(searchName(bubble.author), style: .subhead, weight: .semibold)
                                L06Label(bubble.text, style: .footnote, color: CheinColor.textSecondary)
                            }
                            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                            .padding(.horizontal, CheinSpace.side)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(L06PressStyle())
                    }
                }
            }
            // The search covers the messages on this device: older ones are read page by page.
            if live.isOn, showsHistory { historyControl }
        }
    }

    func searchName(_ id: String) -> CheinCopy {
        kind == .room ? dcName(id) : name(id)
    }

    var photoGrid: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 4), GridItem(.flexible(), spacing: 4), GridItem(.flexible(), spacing: 4)], spacing: 4) {
                ForEach(0..<6, id: \.self) { index in
                    Button {
                        sheet = nil
                        model.append(kind: .image, text: CheinCopy(zh: "图片", en: "Image"), session: session, src: L06ChatPhoto.picks[index])
                    } label: {
                        L06ChatPhoto(path: L06ChatPhoto.picks[index])
                            .aspectRatio(1, contentMode: .fit)
                            .clipShape(CheinRadius.continuous(CheinRadius.xs))
                    }
                    .buttonStyle(L06PressStyle())
                    .accessibilityLabel(Text(CheinCopy(zh: "发送第 \(index + 1) 张", en: "Send photo \(index + 1)").text(lang)))
                }
            }
            Button {
                sheet = nil
                session.toast("拍摄完成", "Shooting complete")
                later(400) { model.append(kind: .image, text: CheinCopy(zh: "图片", en: "Image"), session: session, src: L06ChatPhoto.picks[2]) }
            } label: {
                HStack(spacing: CheinRadius.xs) {
                    Image(systemName: "camera")
                    L06Label(CheinCopy(zh: "拍摄", en: "Camera"), weight: .semibold)
                }
                .foregroundStyle(CheinColor.textPrimary)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .background(CheinColor.secondaryFill, in: Capsule())
            }
            .buttonStyle(L06PressStyle())
        }
    }

    func choiceList(_ items: [L06Named], icon: String?, pick: @escaping (L06Named) -> Void) -> some View {
        VStack(spacing: 0) {
            ForEach(items) { item in
                Button { pick(item) } label: {
                    HStack(spacing: CheinRadius.s) {
                        if let icon {
                            Image(systemName: icon)
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinColor.accent)
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                .background(CheinColor.accent.opacity(0.18), in: CheinRadius.continuous(CheinRadius.s))
                        } else {
                            L06ChatPhoto(path: L06ChatPhoto.cover(topic: item.id))
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                .clipShape(CheinRadius.continuous(CheinRadius.xs))
                        }
                        VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                            L06Label(item.title, style: .subhead, weight: .semibold)
                            L06Label(item.detail, style: .footnote, color: CheinColor.textSecondary)
                        }
                        Spacer(minLength: 0)
                    }
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                    .padding(.horizontal, CheinSpace.side)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L06PressStyle())
            }
        }
    }

    var emojiGrid: some View {
        let emojis = Array("😀😂🥹😍😎🤔😮😢👍👏🙏🔥🎉❤️🌙📷🏃🗺️📍🍜☕️🎄✨💪")
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 8), spacing: CheinRadius.xs) {
            ForEach(Array(emojis.enumerated()), id: \.offset) { _, emoji in
                Button {
                    model.draft.append(emoji)
                    session.bump(.selection)
                } label: {
                    Text(String(emoji))
                        .font(.chein(.title2))
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                }
                .buttonStyle(L06ChatReactStyle())
                .accessibilityLabel(Text(String(emoji)))
            }
        }
    }

    var forwardList: some View {
        let people = ["you", "lin", "hub", "bei"]
        let rooms = ["c1", "c2", "c3"]
        return VStack(spacing: 0) {
            ForEach(people, id: \.self) { id in
                let who = id == "hub" ? CheinCopy(zh: "城瘾官方", en: "Chein Official") : L06People.name(id)
                forwardRow(id: id, title: who, detail: CheinCopy(zh: "私信", en: "Direct message"))
            }
            ForEach(rooms, id: \.self) { id in
                let room = L06ChatBox.room(id)
                forwardRow(id: id, title: room.name, detail: CheinCopy(zh: "频道 · \(room.members.count) 人", en: "Channel · \(room.members.count) people"))
            }
        }
    }

    func forwardRow(id: String, title: CheinCopy, detail: CheinCopy) -> some View {
        Button {
            sheet = nil
            session.toast("已转发给 \(title.zh)", "Reposted to \(title.en)")
        } label: {
            HStack(spacing: CheinRadius.s) {
                L06ChatFace(id: id, size: CheinHit.minimum)
                VStack(alignment: .leading, spacing: 2) {
                    L06Label(title, style: .subhead, weight: .semibold)
                    L06Label(detail, style: .footnote, color: CheinColor.textSecondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinSpace.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(L06PressStyle())
    }

    var mentionList: some View {
        let people = ["all"] + L06ChatBox.room(model.serverID).members.filter { $0 != "me" }
        return VStack(spacing: 0) {
            ForEach(people, id: \.self) { id in
                Button {
                    let label = id == "all" ? CheinCopy(zh: "所有人", en: "Everyone") : L06People.name(id)
                    if model.draft.hasSuffix("@") { model.draft.removeLast() }
                    model.draft.append("@\(label.text(lang)) ")
                    sheet = nil
                    session.bump(.selection)
                    later(60) { fieldFocused = true }
                } label: {
                    HStack(spacing: CheinRadius.s) {
                        if id == "all" {
                            Text("@")
                                .font(.chein(.body, weight: .bold))
                                .foregroundStyle(CheinColor.primaryText)
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                .background(CheinColor.accent, in: Circle())
                        } else {
                            L06ChatFace(id: id, size: CheinHit.minimum)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            L06Label(id == "all" ? CheinCopy(zh: "所有人", en: "Everyone") : L06People.name(id), style: .subhead, weight: .semibold)
                            if id == "all" {
                                L06Label(CheinCopy(zh: "仅群主和管理员可用", en: "Only the group owner and admins can use this"), style: .footnote, color: CheinColor.textSecondary)
                            }
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinSpace.rowHeight)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L06PressStyle())
            }
        }
    }
}

enum L06ChatSheet: String, Identifiable {
    case search, photos, location, routes, emoji, forward, mention, notice, roster, review
    var id: String { rawValue }
    var title: CheinCopy {
        switch self {
        case .search: CheinCopy(zh: "查找聊天记录", en: "Search chat history")
        case .photos: CheinCopy(zh: "选择图片", en: "Choose a photo")
        case .location: CheinCopy(zh: "发送位置", en: "Send location")
        case .routes: CheinCopy(zh: "选择路线", en: "Choose a route")
        case .emoji: CheinCopy(zh: "表情", en: "Emoji")
        case .forward: CheinCopy(zh: "转发给", en: "Repost to")
        case .mention: CheinCopy(zh: "选择提醒的人", en: "Choose who to remind")
        case .notice: CheinCopy(zh: "频道公告", en: "Channel announcement")
        case .roster: CheinCopy(zh: "成员", en: "Members")
        case .review: CheinCopy(zh: "生成时记录", en: "Record from when it was generated")
        }
    }
}

/// Keeps a chat at its newest message while rows find their real height. The lazy list opens on estimated heights and
/// a picture grows once it is read; the default anchor missed both, and the last bubble stood behind the composer.
final class L06ChatFoot {
    static let space = "l06.chat.scroll"

    /// New rows and the typing row have their own scrolling; only growth of the same list counts here.
    struct Rows: Equatable {
        var first: String?
        var count = 0
        var typing = false
    }

    var viewport: CGFloat = 0
    private var height: CGFloat = 0
    private var list = Rows()
    private var bottom: CGFloat = 0
    /// The reader is at the newest message, or on the way there; only scrolling away from it changes this.
    private(set) var atEnd = true

    /// True when the same list grew and left a reader at the end short of it.
    func laidOut(height: CGFloat, bottom: CGFloat, list: Rows) -> Bool {
        let grew = height > self.height + 0.5
        let reached = bottom <= viewport + 1
        let opening = self.list.count == 0
        // A growing row moves the end by its growth at most; scrolling up moves it further, also in the same frame.
        // The first layout has nothing to compare with.
        let away = !opening && bottom - self.bottom > height - self.height + 0.5
        let older = !opening && list.first != self.list.first
        let same = opening || list == self.list
        self.height = height
        self.bottom = bottom
        self.list = list
        if reached {
            atEnd = true
        } else if older || away {
            atEnd = false
        }
        return same && grew && atEnd && !reached
    }
}

/// The ids of the message rows the list has on screen.
final class L06ChatRowsOnScreen {
    var ids: Set<String> = []
}

@MainActor
final class L06ChatBox: ObservableObject {
    @Published var messages: [L06Bubble] = []
    @Published var draft = ""
    @Published var replyID: String?
    @Published var voice = false
    @Published var holding = false
    @Published var cancelVoice = false
    @Published var phase: String
    @Published var peer = "you"
    /// Stranger-DM gate, recipient side: the chat opened from 消息请求 and is waiting for 接受 / 删除 / 拉黑.
    @Published var request = false
    /// Display name handed over with a request (the person is not in the local people list).
    @Published var requestName: String?
    /// Stranger-DM gate, sender side: nil = no gate; false = one text message allowed; true = request sent, waiting.
    @Published var gateSent: Bool?
    @Published var roomID = "c1"
    @Published var muted = false
    @Published var loadFailed = false
    @Published var loadingEarlier = false
    @Published var typing = false
    @Published var typingAuthor = ""
    @Published var noMore = false
    @Published var official = false
    @Published var playingID: String?
    @Published var flashID: String?
    @Published var followed = false
    /// Name of a group just made in channel-create (`channel: "new"`); overrides the seeded room name.
    @Published var createdName: CheinCopy?
    /// The people channel-create invited (members = me + picks).
    var createdPicks: [String] = []
    /// Message to keep at the top after older history is prepended.
    var keepTop: String?
    /// Skip the next auto-scroll (an undo re-inserting a deleted message).
    var holdScroll = false
    let kind: L06ChatView.Kind
    /// A real conversation: nothing below may come from the sample rooms. `liveName` is the server's name for it.
    let live: Bool
    @Published var liveName: CheinCopy?
    private var serial = 0
    private var replies: [(String, CheinCopy)] = []
    private var replyCursor = 0

    /// zz-invite-1219d.js im-chat `invite` / `invite-open`: 林夏's chat in its normal state (the sheet opens on top).
    static func isInviteState(_ state: String) -> Bool { state == "invite" || state == "invite-open" }

    init(kind: L06ChatView.Kind, state: String, live: Bool = false) {
        self.kind = kind
        self.live = live
        phase = live ? "loading" : (Self.isInviteState(state) ? "normal" : state)
        if L06UnservedGate.startsInVoice(state: state) { voice = true }
        if state == "muted" { muted = true }
    }

    var roomName: CheinCopy {
        if live { return liveName ?? CheinCopy(zh: "群聊", en: "Group chat") }
        return createdName ?? Self.room(roomID).name
    }
    var notice: CheinCopy? { createdName == nil && !live ? Self.room(roomID).notice : nil }
    var members: [String] {
        if live { return [] }
        return createdName == nil ? Self.room(roomID).members : ["me"] + createdPicks
    }
    var roomReadonly: Bool { !live && (phase == "readonly" || Self.room(roomID).readonly) }
    var serverID: String { Self.server(roomID) }
    var isSub: Bool { roomID.contains("~") }
    var channelName: CheinCopy {
        if live { return roomName }
        let channel = Self.room(roomID).channel
        return channel.zh == "闲聊" ? CheinCopy(zh: channel.zh, en: "Chat") : channel
    }
    var channelType: String { live ? "text" : Self.room(roomID).type }
    var club: String? { createdName == nil && !live ? Self.room(roomID).club : nil }

    /// The server sends no roles for a chat's people.
    func role(_ id: String) -> String { live ? "member" : Self.role(id, in: serverID) }

    static func server(_ id: String) -> String { id.components(separatedBy: "~").first ?? id }

    /// Discord roles (discord.js `CH.roleOf` + LOOK admins/bot): owner, admin, bot or member.
    static func role(_ id: String, in server: String) -> String {
        if server == "c4", id == "hub" { return "bot" }
        let owner = room(server).owner
        if (id == "me" && owner) || (id == "host" && !owner) { return "owner" }
        let admins: [String]
        switch server {
        case "c1": admins = ["lin"]
        case "c2": admins = ["you"]
        default: admins = []
        }
        return admins.contains(id) ? "admin" : "member"
    }

    func bootstrap(session: L06Session, catalogState rawState: String, params: [String: String]) {
        let invite = Self.isInviteState(rawState)
        let catalogState = invite ? "normal" : rawState
        phase = catalogState
        if kind == .direct {
            let id = params["id"] ?? (invite ? "xia" : "you")
            let target = id == "hubdm" ? "hub" : (id.hasPrefix("dm-") ? String(id.dropFirst(3)) : id)
            peer = catalogState == "system" ? "sys" : (params["peer"] ?? target)
            official = peer == "hub"
            if peer == "sys" { phase = catalogState == "normal" ? "system" : catalogState }
            request = params["request"] == "1"
            requestName = params["name"]
            if params["gate"] == "first" { gateSent = false }
        } else {
            roomID = params["channel"] ?? params["id"] ?? "c1"
            if roomID == "new" || params["created"] == "1" {
                let title = params["name"] ?? session.text(CheinCopy(zh: "新的群聊", en: "New group"))
                roomID = "new"
                createdName = CheinCopy(zh: title, en: title)
            }
        }
        if catalogState == "keyboard", draft.isEmpty {
            draft = CheinCopy(zh: "好的，19:30 老码头见", en: "Sure, see you at Old Dock at 19:30").text(session.lang)
        }
        guard !["loading", "error", "missing", "signed-out", "not-member"].contains(phase) else { return }
        if kind == .direct, ["ended", "no-permission"].contains(phase) { return }
        if createdName != nil, kind == .room {
            // channel-admin.js createFinish: "你创建了群聊，并邀请了 阿柚、林野", then the scripted replies.
            let invited: [String] = session.createdPicks.isEmpty ? ["you"] : session.createdPicks
            createdPicks = invited
            let zhNames: String = invited.map { L06People.name($0).zh }.joined(separator: "、")
            let enNames: String = invited.map { L06People.name($0).en }.joined(separator: ", ")
            let opening = L06Bubble(id: "new-sys", author: "me", kind: .system, text: CheinCopy(zh: "你创建了群聊，并邀请了 \(zhNames)", en: "You created the group and invited \(enNames)"), time: CheinCopy(zh: "刚刚", en: "Just now"))
            messages = [opening] + logLines(session, room: "new")
            noMore = true
            replies = [
                ("you", CheinCopy(zh: "来了来了 🙌", en: "Here we come 🙌")),
                ("lin", CheinCopy(zh: "这个群名不错", en: "Nice group name")),
                ("mo", CheinCopy(zh: "大家好！", en: "Hi everyone!"))
            ]
            return
        }
        if session.clearedRooms.contains(roomID), kind == .room {
            messages = logLines(session, room: roomID)
            noMore = true
            return
        }
        if phase == "empty" {
            messages = []
            replies = Self.replies(for: kind == .direct ? peer : serverID)
            return
        }
        if kind == .direct, request || gateSent != nil {
            // A request holds exactly the one text-only first message; nothing scripted replies until accepted.
            if request, let text = params["text"], !text.isEmpty {
                messages = [L06Bubble(id: "request", author: peer, kind: .text, text: CheinCopy(zh: text, en: text), time: CheinCopy(zh: params["time"] ?? "", en: params["time"] ?? ""))]
            } else {
                messages = []
            }
            noMore = true
            replies = []
            return
        }
        messages = kind == .direct ? Self.direct(peer) : Self.roomMessages(roomID) + logLines(session, room: roomID)
        // zz-invite-1219d.js: 林夏's chat is the whole history (no 加载更早消息).
        if kind == .direct, peer == "xia" { noMore = true }
        replies = Self.replies(for: kind == .direct ? peer : serverID)
    }

    /// System lines channel-info wrote into this room (notice posted, member invited / removed).
    private func logLines(_ session: L06Session, room: String) -> [L06Bubble] {
        let lines: [CheinCopy] = session.roomLog[room] ?? []
        return lines.enumerated().map { index, line in
            L06Bubble(id: "log-\(room)-\(index)", author: "me", kind: .system, text: line)
        }
    }

    func sendDraft(_ session: L06Session, warnIfEmpty: Bool = false) {
        let value = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else {
            if warnIfEmpty { session.bump(.warning) }
            return
        }
        let copy = CheinCopy(zh: value, en: value)
        draft = ""
        send(text: copy, session: session)
        if gateSent == false {
            // The one allowed message is out: lock the composer until they accept.
            gateSent = true
            voice = false
        }
    }

    func send(text: CheinCopy, session: L06Session) {
        append(kind: .text, text: text, session: session)
    }

    func resend(_ id: String, session: L06Session) {
        if phase == "failed" || phase == "offline" { phase = "normal" }
        guard let index = messages.firstIndex(where: { $0.id == id }) else { return }
        withAnimation(CheinMotion.glass) {
            messages[index].failed = false
            messages[index].sending = true
            messages[index].read = false
        }
        let shouldReply = !replies.isEmpty && peer != "sys" && phase != "blocked" && !roomReadonly
        let replyCopy = shouldReply ? replies[replyCursor % replies.count] : nil
        if shouldReply { replyCursor += 1 }
        let who = replyCopy?.0 ?? kindAuthor()
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(700))
            if let index = messages.firstIndex(where: { $0.id == id }) {
                withAnimation(CheinMotion.glass) { messages[index].sending = false }
            }
            session.toast("已重新发送", "Resent")
            guard let replyCopy else { return }
            try? await Task.sleep(for: .milliseconds(650))
            withAnimation(CheinMotion.glass) {
                for index in messages.indices where messages[index].author == "me" { messages[index].read = true }
            }
            typingAuthor = who
            withAnimation(CheinMotion.pop) { typing = true }
            try? await Task.sleep(for: .milliseconds(1100))
            serial += 1
            let incoming = L06Bubble(id: "reply-\(serial)", author: who, kind: .text, text: replyCopy.1)
            withAnimation(CheinMotion.pop) {
                typing = false
                messages.append(incoming)
            }
        }
    }

    func sendVoice(_ session: L06Session, duration: Int = 3) {
        append(kind: .voice, text: CheinCopy(zh: "语音", en: "Voice"), session: session, duration: duration)
        session.bump(.success)
    }

    func toggleReact(_ emoji: String, on id: String) {
        guard let index = messages.firstIndex(where: { $0.id == id }) else { return }
        var people = messages[index].reacts[emoji] ?? []
        if let mine = people.firstIndex(of: "me") {
            people.remove(at: mine)
        } else {
            people.append("me")
        }
        if people.isEmpty {
            messages[index].reacts.removeValue(forKey: emoji)
        } else {
            messages[index].reacts[emoji] = people
        }
    }

    func append(kind: L06Bubble.Kind, text: CheinCopy, detail: CheinCopy? = nil, topicID: String? = nil, session: L06Session, duration: Int = 0, src: String? = nil) {
        serial += 1
        let fail = phase == "failed" || phase == "offline"
        let reply = replyID
        let stamp = !messages.contains { $0.time?.zh == "刚刚" }
        let bubble = L06Bubble(id: "local-\(serial)", author: "me", kind: kind, text: text, detail: detail, time: stamp ? CheinCopy(zh: "刚刚", en: "Just now") : nil, topicID: topicID, read: false, failed: false, duration: duration, replyTo: reply, sending: true, progress: nil, src: src)
        withAnimation(CheinMotion.pop) {
            replyID = nil
            messages.append(bubble)
        }
        let sentID = bubble.id
        session.bump(fail ? .error : .light)
        let shouldReply = !replies.isEmpty && peer != "sys" && phase != "blocked" && !fail && !roomReadonly
        let replyCopy = shouldReply ? replies[replyCursor % replies.count] : nil
        if shouldReply { replyCursor += 1 }
        let who = replyCopy?.0 ?? kindAuthor()
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(420))
            guard let index = messages.firstIndex(where: { $0.id == sentID }) else { return }
            withAnimation(CheinMotion.glass) { messages[index].sending = false }
            if fail {
                withAnimation(CheinMotion.pop) { messages[index].failed = true }
                session.toast(phase == "offline" ? "网络未连接，消息发送失败" : "发送失败，点红色图标重试", phase == "offline" ? "No connection; message failed to send" : "Couldn't send. Tap the red icon to retry.", haptic: .error)
                return
            }
            if kind == .image {
                var step = 0
                while step < 100 {
                    step = min(100, step + 25)
                    if let index = messages.firstIndex(where: { $0.id == sentID }) {
                        messages[index].progress = step
                    }
                    if step < 100 { try? await Task.sleep(for: .milliseconds(180)) }
                }
            }
            guard let replyCopy else { return }
            try? await Task.sleep(for: .milliseconds(650))
            withAnimation(CheinMotion.glass) {
                for index in messages.indices where messages[index].author == "me" { messages[index].read = true }
            }
            typingAuthor = who
            withAnimation(CheinMotion.pop) { typing = true }
            try? await Task.sleep(for: .milliseconds(1100))
            serial += 1
            let incoming = L06Bubble(id: "reply-\(serial)", author: who, kind: .text, text: replyCopy.1)
            withAnimation(CheinMotion.pop) {
                typing = false
                messages.append(incoming)
            }
        }
    }

    private func kindAuthor() -> String {
        if kind == .room { return members.first { $0 != "me" } ?? "host" }
        return peer
    }

    /// Older history for 加载更早消息 (prototype `CH.olderMsgs`: the peer's message, then mine).
    static func earlier(author: String) -> [L06Bubble] {
        let base = earlier()
        guard let first = base.first else { return base }
        var head = first
        head.author = author == "sys" ? "you" : author
        return [head] + base.dropFirst()
    }

    static func earlier() -> [L06Bubble] {
        [
            L06Bubble(id: "old-1", author: "you", kind: .text, text: CheinCopy(zh: "（更早的消息）上次说的那家小笼包在哪儿？", en: "(Earlier message) Where's that soup dumpling place we talked about?"), time: CheinCopy(zh: "12月1日 10:20", en: "Dec 1 10:20")),
            L06Bubble(id: "old-2", author: "me", kind: .text, text: CheinCopy(zh: "豫园南翔，排队半小时起 😂", en: "Yu Garden soup dumplings, 30-minute wait at least 😂"), read: true)
        ]
    }

    static func direct(_ id: String) -> [L06Bubble] {
        switch id {
        case "xia":
            // zz-invite-1219d.js CH.convs.xia: two texts, then her team invitation card.
            return [
                L06Bubble(id: "xia1", author: "xia", kind: .text, text: CheinCopy(zh: "周六那场你有票吗？", en: "Got a ticket for Saturday?"), time: CheinCopy(zh: "昨天 22:10", en: "Yesterday 22:10")),
                L06Bubble(id: "xia2", author: "me", kind: .text, text: CheinCopy(zh: "有！第二章那场", en: "Yes! The chapter 2 one"), read: true),
                L06Bubble(id: "xia3", author: "xia", kind: .invite, text: CheinCopy(zh: "组队邀请", en: "Team invite"), time: CheinCopy(zh: "19:02", en: "19:02"), invite: L06TeamInvite.sample)
            ]
        case "sys":
            return [
                L06Bubble(id: "sys-1", author: "sys", kind: .notice, text: CheinCopy(zh: "你报名的「外滩夜行」将于 12月12日 19:30 开始，请提前 15 分钟到老码头集合。活动开始前 2 小时会推送最新集合点，届时请留意消息。", en: "Your \"Bund Night Walk\" starts Dec 12 at 19:30. Please meet at Old Dock 15 minutes early. The latest meeting point will be pushed 2 hours before start, so watch for notifications."), time: CheinCopy(zh: "12月10日 18:20", en: "Dec 10 18:20")),
                L06Bubble(id: "sys-2", author: "sys", kind: .notice, text: CheinCopy(zh: "你举报的帖文「城市夜跑路线」已处理：内容已被隐藏。感谢你帮助维护社区秩序。", en: "The post you reported, \"City Night Run Routes,\" has been handled: the content is now hidden. Thank you for helping keep the community in order."), time: CheinCopy(zh: "12月11日 09:12", en: "Dec 11 09:12")),
                L06Bubble(id: "sys-3", author: "sys", kind: .card, text: CheinCopy(zh: "报名成功", en: "You're in"), detail: CheinCopy(zh: "外滩夜行 · 12月12日 19:30\n票已放进票夹", en: "Bund Night Walk · Dec 12 19:30\nAdded to your ticket wallet"), time: CheinCopy(zh: "12月11日 10:02", en: "Dec 11 10:02"), topicID: "ticket-wallet")
            ]
        case "lin":
            return [
                L06Bubble(id: "lin-1", author: "lin", kind: .text, text: CheinCopy(zh: "今天沿着街区找到了一处新的城市细节。", en: "Found a new city detail along the neighborhood today."), time: CheinCopy(zh: "昨天 18:30", en: "Yesterday 18:30")),
                L06Bubble(id: "lin-2", author: "me", kind: .image, text: CheinCopy(zh: "图片", en: "Image"), read: true, src: "shanghai-slice.jpg"),
                L06Bubble(id: "lin-3", author: "lin", kind: .text, text: CheinCopy(zh: "这个角度绝了", en: "This angle is perfect"))
            ]
        case "hub":
            return [
                L06Bubble(id: "hub-1", author: "hub", kind: .text, text: CheinCopy(zh: "新的城市主题「高温末日逃生」上线了，来试试吧！", en: "A new city theme, \"Heat Apocalypse Escape,\" is live. Come try it!"), time: CheinCopy(zh: "周一 12:00", en: "Mon 12:00")),
                L06Bubble(id: "hub-2", author: "hub", kind: .route, text: CheinCopy(zh: "高温末日逃生", en: "Heatwave Escape"), detail: CheinCopy(zh: "6.0 km · 7 个点", en: "6.0 km · 7 points"), topicID: "t3")
            ]
        case "bei":
            return [
                L06Bubble(id: "bei-1", author: "bei", kind: .text, text: CheinCopy(zh: "杭州有类似的路线吗？", en: "Any similar routes in Hangzhou?"), time: CheinCopy(zh: "12月8日 09:00", en: "Dec 8 09:00")),
                L06Bubble(id: "bei-2", author: "bei", kind: .voice, text: CheinCopy(zh: "语音", en: "Voice"), duration: 6, unplayed: true)
            ]
        default:
            guard id == "you" else { return [] }
            return [
                L06Bubble(id: "you-1", author: "you", kind: .text, text: CheinCopy(zh: "周六的苏州河胶片计划你去吗？", en: "Are you going to Saturday's Suzhou Creek film project?"), time: CheinCopy(zh: "昨天 20:11", en: "Yesterday 20:11")),
                L06Bubble(id: "you-2", author: "me", kind: .text, text: CheinCopy(zh: "去！第二站我想换个机位。", en: "Go! At stop two I want a different angle."), read: true),
                L06Bubble(id: "you-3", author: "you", kind: .route, text: CheinCopy(zh: "苏州河胶片计划", en: "Suzhou Creek Film Project"), detail: CheinCopy(zh: "5.5 km · 5 个点", en: "5.5 km · 5 points"), topicID: "t2"),
                L06Bubble(id: "you-4", author: "you", kind: .text, text: CheinCopy(zh: "这是路线，四个镜头点都标好了", en: "This is a route, with all four camera points marked"), time: CheinCopy(zh: "21:04", en: "21:04")),
                L06Bubble(id: "you-5", author: "you", kind: .location, text: CheinCopy(zh: "四行仓库", en: "Four Banks Warehouse"), detail: CheinCopy(zh: "上海市静安区光复路 1 号", en: "1 Guangfu Road, Jing'an District, Shanghai"))
            ]
        }
    }

    static func roomMessages(_ id: String) -> [L06Bubble] {
        func say(_ key: String, _ author: String, _ zh: String, _ en: String, time: CheinCopy? = nil) -> L06Bubble {
            L06Bubble(id: key, author: author, kind: .text, text: CheinCopy(zh: zh, en: en), time: time)
        }
        switch id {
        case "c1~notice":
            return [
                say("c1n-1", "host", "📌 俱乐部守则：集合不迟到、拍照先征得同意、离队前在频道里说一声。", "📌 Club rules: arrive on time, ask before taking photos, and say so in the channel before you leave the group.", time: CheinCopy(zh: "12月9日 10:00", en: "Dec 9 10:00")),
                say("c1n-2", "host", "本周活动：周五外滩夜行，周日苏州河骑行。报名请看 #活动通知", "This week: Bund Night Walk on Friday, Suzhou Creek ride on Sunday. Sign up in #event-notices")
            ]
        case "c1~events":
            return [
                L06Bubble(id: "c1e-1", author: "host", kind: .card, text: CheinCopy(zh: "外滩夜行 · 今晚 19:30", en: "Bund Night Walk · Tonight 19:30"), detail: CheinCopy(zh: "老码头集合 · 已报名 18 人\n活动开始前 2 小时推送最新集合点", en: "Meet at the Old Dock · 18 signed up\nLatest meetup point pushed 2 hours before the start"), time: CheinCopy(zh: "今天 17:40", en: "Today 17:40"), topicID: "activity-detail"),
                L06Bubble(id: "c1e-2", author: "host", kind: .route, text: CheinCopy(zh: "街头寻味猎人", en: "Street Food Hunter"), detail: CheinCopy(zh: "5.0 km · 7 个点", en: "5.0 km · 7 points"), topicID: "t1")
            ]
        case "c1~meet":
            return [
                L06Bubble(id: "c1m-1", author: "host", kind: .location, text: CheinCopy(zh: "老码头", en: "Old Dock"), detail: CheinCopy(zh: "上海市黄浦区中山南路 505 号", en: "505 Zhongshan South Road, Huangpu District, Shanghai"), time: CheinCopy(zh: "今天 18:30", en: "Today 18:30")),
                say("c1m-2", "lin", "@探索者 你从哪个口进来？我在 2 号门等", "@Explorer which gate are you coming in from? I'm waiting at Gate 2")
            ]
        case "c1~photo":
            return [
                L06Bubble(id: "c1p-1", author: "you", kind: .image, text: CheinCopy(zh: "图片", en: "Image"), time: CheinCopy(zh: "昨天 22:10", en: "Yesterday 22:10"), src: "shanghai-slice.jpg"),
                L06Bubble(id: "c1p-2", author: "you", kind: .image, text: CheinCopy(zh: "图片", en: "Image"), src: "fe-night.jpg"),
                L06Bubble(id: "c1p-3", author: "mo", kind: .text, text: CheinCopy(zh: "这组好出片！", en: "This set is great for photos!"), reacts: ["🔥": ["host", "lin"]])
            ]
        case "c2~notice":
            return [say("c2n-1", "me", "欢迎加入苏州河摄影社。作品请发 #闲聊，器材问题去 #器材交流。", "Welcome to Suzhou Creek Photo Club. Post your work in #chat and gear questions in #gear-talk.", time: CheinCopy(zh: "12月1日 09:00", en: "Dec 1 09:00"))]
        case "c2~gear":
            return [
                say("c2g-1", "mo", "新手买什么胶卷比较好？", "What film should a beginner buy?", time: CheinCopy(zh: "昨天 11:20", en: "Yesterday 11:20")),
                say("c2g-2", "you", "先试试 400 度的，夜里也够用", "Start with ISO 400. It's fine at night too"),
                say("c2g-3", "you", "别买过期卷就行 😂", "Just don't buy expired rolls 😂")
            ]
        case "c3~team":
            return [
                say("c3t-1", "you", "还差一个人组队，有人吗？", "We need one more for the team. Anyone?", time: CheinCopy(zh: "周一 19:40", en: "Mon 19:40")),
                say("c3t-2", "mo", "我我我", "Me, me, me"),
                say("c3t-3", "host", "组好的队伍记得在活动页确认", "Once your team is set, confirm it on the event page")
            ]
        case "c4~news":
            return [
                L06Bubble(id: "c4n-1", author: "hub", kind: .route, text: CheinCopy(zh: "高温末日逃生", en: "Heatwave Escape"), detail: CheinCopy(zh: "6.0 km · 7 个点", en: "6.0 km · 7 points"), time: CheinCopy(zh: "12月8日 12:00", en: "Dec 8 12:00"), topicID: "t3"),
                say("c4n-2", "hub", "「高温末日逃生」上线，首周报名送限定印章。", "“Heatwave Escape” is live. Sign up in the first week for a limited-edition stamp.")
            ]
        case "c2":
            return [
                L06Bubble(id: "c2-1", author: "you", kind: .text, text: CheinCopy(zh: "第二站的照片已上传", en: "Stop 2 photo uploaded"), time: CheinCopy(zh: "昨天 16:40", en: "Yesterday 16:40")),
                L06Bubble(id: "c2-2", author: "you", kind: .image, text: CheinCopy(zh: "图片", en: "Image"), src: "shanghai-slice.jpg")
            ]
        case "c3":
            return [
                L06Bubble(id: "c3-1", author: "host", kind: .card, text: CheinCopy(zh: "活动通知：线索更新", en: "Event notification: clue update"), detail: CheinCopy(zh: "第 3 条线索已解锁\n前往豫园寻找第 3 棵圣诞树", en: "Clue 3 unlocked\nGo to Yu Garden to find the 3rd Christmas tree"), time: CheinCopy(zh: "周一 20:00", en: "Mon 20:00"), topicID: "xmas-intro")
            ]
        case "c4":
            return [
                L06Bubble(id: "c4-1", author: "hub", kind: .text, text: CheinCopy(zh: "新的城市主题上线了", en: "A new city theme is live"), time: CheinCopy(zh: "12月8日 12:00", en: "Dec 8 12:00")),
                L06Bubble(id: "c4-2", author: "hub", kind: .route, text: CheinCopy(zh: "高温末日逃生", en: "Heatwave Escape"), detail: CheinCopy(zh: "6.0 km · 7 个点", en: "6.0 km · 7 points"), topicID: "t3")
            ]
        default:
            guard id == "c1" else { return [] }
            return [
                L06Bubble(id: "c1-1", author: "host", kind: .text, text: CheinCopy(zh: "各位今晚的外滩夜行照常，天气不错 🌙", en: "Tonight's Bund Night Walk is on as usual. Nice weather 🌙"), time: CheinCopy(zh: "今天 18:02", en: "Today 18:02")),
                L06Bubble(id: "c1-2", author: "lin", kind: .text, text: CheinCopy(zh: "收到，我带两位朋友", en: "Got it, I'm bringing two friends"), reacts: ["👍": ["host", "you"]]),
                L06Bubble(id: "c1-3", author: "host", kind: .location, text: CheinCopy(zh: "老码头", en: "Old Dock"), detail: CheinCopy(zh: "上海市黄浦区中山南路 505 号", en: "505 Zhongshan South Road, Huangpu District, Shanghai")),
                L06Bubble(id: "c1-4", author: "you", kind: .image, text: CheinCopy(zh: "图片", en: "Image"), src: "fe-night.jpg"),
                L06Bubble(id: "c1-5", author: "host", kind: .text, text: CheinCopy(zh: "群主：今晚 19:30 老码头集合 @探索者 记得带上次的通关卡", en: "Group owner: meet at the Old Dock at 19:30 tonight @Explorer bring your completion card from last time."), time: CheinCopy(zh: "21:04", en: "21:04"))
            ]
        }
    }

    static func replies(for id: String) -> [(String, CheinCopy)] {
        func line(_ author: String, _ zh: String, _ en: String) -> (String, CheinCopy) {
            (author, CheinCopy(zh: zh, en: en))
        }
        switch id {
        case "xia":
            return [
                line("xia", "那就这么定了！", "Deal!"),
                line("xia", "周六 19:15 外白渡桥北见", "See you 19:15 Saturday, Garden Bridge north")
            ]
        case "you":
            return [
                line("you", "好呀，那我们 14:00 在四行仓库门口见", "Sure, see you at the Sihang Warehouse gate at 14:00"),
                line("you", "记得带一卷 400 度的胶卷 📷", "Bring a roll of 400 ISO film 📷"),
                line("you", "我把第三站的参考照片也发你", "I'll send you the reference photo for stop 3 too"),
                line("you", "收到～", "Got it~")
            ]
        case "lin":
            return [
                line("lin", "下次一起去走走？", "Walk together next time?"),
                line("lin", "哈哈好的", "Haha, okay"),
                line("lin", "👍", "👍")
            ]
        case "hub", "hubdm":
            return [line("hub", "感谢反馈，我们会尽快处理。", "Thanks for the feedback; we'll look into it soon.")]
        case "bei":
            return [
                line("bei", "那我先自己探探路", "I'll scout the way myself first"),
                line("bei", "好的谢谢！", "OK, thanks!")
            ]
        case "c1":
            return [
                line("host", "好的，到了在群里报个到", "OK, check in at the group when you arrive"),
                line("you", "我已经在路上了 🏃", "I'm on my way 🏃"),
                line("lin", "+1", "+1"),
                line("mo", "第一次参加，请多关照！", "First time joining, please take care of me!")
            ]
        case "c2":
            return [
                line("you", "社长周末见！", "See you this weekend, club president!"),
                line("mo", "学到了", "Got it")
            ]
        case "c3":
            return [
                line("you", "找到了！在九曲桥边上", "Found it! By Nine-Turn Bridge"),
                line("host", "大家注意安全", "Stay safe, everyone")
            ]
        default:
            return [line(id, "你好呀", "Hello"), line(id, "好的", "OK")]
        }
    }

    var roomOwner: Bool { !live && Self.room(roomID).owner }

    struct Room {
        let name: CheinCopy
        let notice: CheinCopy?
        let members: [String]
        let readonly: Bool
        let owner: Bool
        /// Club the server belongs to (查看俱乐部主页), the Discord channel name/type and whether it is a sub-channel.
        var club: String? = nil
        var channel = CheinCopy(zh: "闲聊", en: "chat")
        var type = "text"
        var sub = false
    }

    /// `c1` is a server's main channel; `c1~meet` a sub-channel from discord.js LAYOUT.
    static func room(_ id: String) -> Room {
        let parts = id.components(separatedBy: "~")
        let base = serverRoom(parts.first ?? id)
        guard parts.count > 1, let key = parts.last else { return base }
        let channel = subChannel(key)
        return Room(name: base.name, notice: nil, members: base.members, readonly: channel.type == "announce", owner: base.owner, club: base.club, channel: channel.name, type: channel.type, sub: true)
    }

    static func subChannel(_ key: String) -> (name: CheinCopy, type: String) {
        switch key {
        case "notice": return (CheinCopy(zh: "公告", en: "announcements"), "announce")
        case "events": return (CheinCopy(zh: "活动通知", en: "event-notices"), "text")
        case "meet": return (CheinCopy(zh: "集合点", en: "meetup"), "text")
        case "photo": return (CheinCopy(zh: "照片墙", en: "photo-wall"), "text")
        case "gear": return (CheinCopy(zh: "器材交流", en: "gear-talk"), "text")
        case "team": return (CheinCopy(zh: "组队大厅", en: "team-lobby"), "text")
        case "news": return (CheinCopy(zh: "新主题上线", en: "new-themes"), "announce")
        default: return (CheinCopy(zh: "闲聊", en: "chat"), "text")
        }
    }

    private static func serverRoom(_ id: String) -> Room {
        switch id {
        case "c2":
            return Room(name: CheinCopy(zh: "苏州河摄影社", en: "Suzhou Creek Photo Club"), notice: nil, members: ["me", "you", "lin", "mo"], readonly: false, owner: true, club: "c2")
        case "c3":
            return Room(name: CheinCopy(zh: "圣诞颂歌 · 城市夜游", en: "Christmas Carol · City night walk"), notice: CheinCopy(zh: "活动线索每晚 20:00 更新。", en: "Clues update every night at 20:00."), members: ["host", "you", "mo", "me"], readonly: false, owner: false, channel: CheinCopy(zh: "线索广播", en: "clue-broadcast"))
        case "c4":
            return Room(name: CheinCopy(zh: "城瘾官方", en: "Chein Official"), notice: nil, members: ["hub", "me"], readonly: true, owner: false, channel: CheinCopy(zh: "公告", en: "announcements"), type: "announce")
        default:
            return Room(name: CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club"), notice: CheinCopy(zh: "今晚 19:30 老码头集合，迟到 10 分钟以上视为自动放弃。请带好身份证与充电宝。", en: "Meet at Old Dock at 19:30 tonight. Arriving more than 10 minutes late counts as forfeiting. Bring your ID and a power bank."), members: ["host", "you", "lin", "bei", "mo", "me"], readonly: false, owner: false, club: "c1")
        }
    }
}
