import SwiftUI
import CheinDesign

struct L06Bubble: Identifiable, Equatable {
    enum Kind: Equatable { case text, image, voice, location, route, card, notice, system, recalled }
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
}

@MainActor
struct L06ChatView: View {
    enum Kind { case direct, room }

    @EnvironmentObject private var session: L06Session
    @Environment(\.cheinLang) private var lang
    let kind: Kind
    let state: String

    @StateObject private var model: L06ChatBox
    @State private var sheet: L06ChatSheet?
    @State private var sheetQuery = ""
    @State private var jump: String?
    @State private var loaded = false
    @State private var contextID: String?
    @State private var holdStarted: Date?
    @State private var reportTitle = CheinCopy(zh: "举报内容", en: "Report content")
    @State private var reportNote = ""
    @State private var reportPick: String?

    init(kind: Kind, state: String) {
        self.kind = kind
        self.state = state
        _model = StateObject(wrappedValue: L06ChatBox(kind: kind, state: state))
    }

    var body: some View {
        L06Page(title: title, large: false, trailing: {
            HStack(spacing: 0) {
                if kind == .direct, model.peer != "sys", state != "system" {
                    L06IconButton(systemName: "person", label: CheinCopy(zh: "查看主页", en: "View profile")) {
                        session.go(CheinLink.to("friend-profile"), context: ["person": model.peer])
                    }
                }
                if kind == .room {
                    L06IconButton(systemName: "info.circle", label: CheinCopy(zh: "频道信息", en: "Channel info")) {
                        session.go(CheinLink.to("channel-info"), context: ["channel": model.roomID])
                    }
                }
                if kind == .direct {
                    L06IconButton(systemName: "ellipsis", label: CheinCopy(zh: "更多", en: "More")) { more() }
                }
            }
        }) {
            VStack(spacing: 0) {
                if showsHero { hero }
                if let status = statusPage {
                    status
                } else {
                    banners
                    if model.phase == "loading" {
                        L06Skeleton(rows: 4)
                    } else {
                    ScrollViewReader { proxy in
                        ScrollView {
                            LazyVStack(alignment: .leading, spacing: CheinRadius.s) {
                                if showsWelcome {
                                    L06Label(welcomeLine, style: .footnote, color: CheinColor.textSecondary, alignment: .center)
                                        .frame(maxWidth: .infinity)
                                }
                                if showsHistory {
                                    Button {
                                        loadEarlier()
                                    } label: {
                                        L06Label(model.loadingEarlier ? CheinCopy(zh: "正在加载更早消息", en: "Loading earlier messages") : CheinCopy(zh: "加载更早消息", en: "Load earlier messages"), style: .footnote, weight: .semibold, color: CheinColor.textSecondary)
                                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                                    }
                                    .buttonStyle(.plain)
                                    .disabled(model.loadingEarlier)
                                    if model.loadFailed {
                                        L06Banner(text: CheinCopy(zh: "更早消息没有加载", en: "Earlier messages weren't loaded"), actionTitle: CheinCopy(zh: "重试", en: "Retry")) {
                                            model.loadFailed = false
                                            loadEarlier()
                                        }
                                    }
                                }
                                if kind == .room, model.messages.isEmpty, model.phase == "empty" {
                                    L06Label(CheinCopy(zh: "你创建了频道「\(model.roomName.zh)」", en: "You created the channel “\(model.roomName.en)”"), style: .footnote, color: CheinColor.textSecondary)
                                        .frame(maxWidth: .infinity)
                                    L06Status(title: CheinCopy(zh: "频道刚刚建好", en: "Channel just created"), detail: CheinCopy(zh: "发第一条消息，和大家打个招呼吧", en: "Send the first message and say hi to everyone"), actionTitle: CheinCopy(zh: "👋 打个招呼", en: "👋 Say hi")) {
                                        model.send(text: CheinCopy(zh: "大家好 👋", en: "Hi everyone 👋"), session: session)
                                    }
                                } else if model.messages.isEmpty {
                                    L06Status(title: CheinCopy(zh: "还没有消息", en: "No messages yet"), detail: CheinCopy(zh: "打个招呼吧", en: "Say hi!"))
                                }
                                if kind == .direct, model.peer == "sys" || state == "system" {
                                    Button { session.go(CheinLink.to("report-list")) } label: {
                                        HStack {
                                            L06Label(CheinCopy(zh: "我的举报", en: "My reports"), weight: .semibold)
                                            Spacer()
                                            Text("1")
                                                .font(.chein(.caption, weight: .bold))
                                                .foregroundStyle(CheinColor.textPrimary)
                                                .frame(minWidth: CheinRadius.m, minHeight: CheinRadius.m)
                                                .background(CheinColor.accent, in: Capsule())
                                                .accessibilityLabel(Text(CheinCopy(zh: "1 条新进度", en: "1 new update").text(lang)))
                                            Image(systemName: "chevron.right").font(.chein(.footnote, weight: .semibold)).foregroundStyle(CheinColor.textTertiary)
                                        }
                                        .padding(.horizontal, CheinSpace.side)
                                        .frame(minHeight: CheinSpace.rowHeight)
                                        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityElement(children: .combine)
                                    .accessibilityLabel(Text(CheinCopy(zh: "我的举报，1 条新进度", en: "My reports, 1 new update").text(lang)))
                                }
                                ForEach(model.messages) { bubble in
                                    bubbleView(bubble).id(bubble.id)
                                }
                                if model.phase == "ended", kind == .room {
                                    L06Label(CheinCopy(zh: "活动已结束，频道已归档", en: "Event ended. Channel archived"), style: .footnote, color: CheinColor.textSecondary)
                                        .frame(maxWidth: .infinity)
                                }
                                if model.typing {
                                    L06Label(typingLine, style: .footnote, color: CheinColor.textSecondary)
                                        .padding(.horizontal, CheinSpace.side)
                                }
                            }
                            .padding(CheinSpace.side)
                        }
                        .onChange(of: jump) { _, id in
                            if let id { proxy.scrollTo(id, anchor: .center) }
                        }
                    }
                    }
                }
                if showsComposer { composer }
            }
        }
        .overlay { contextOverlay }
        .onChange(of: sheet) { _, _ in
            sheetQuery = ""
            reportNote = ""
            reportPick = nil
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            model.bootstrap(session: session, catalogState: state)
        }
        .sheet(item: $sheet) { item in
            sheetBody(item)
        }
    }

    private var title: CheinCopy {
        if kind == .direct, model.peer == "sys" || state == "system" { return CheinCopy(zh: "城瘾小助手", en: "Chein Assistant") }
        if kind == .room { return model.roomName }
        return CheinCopy(zh: " ", en: " ")
    }

    private var peerName: CheinCopy {
        model.peer == "hub" ? CheinCopy(zh: "城瘾官方", en: "Chein Official") : L06People.name(model.peer)
    }

    private var showsHero: Bool {
        kind == .direct && model.peer != "sys" && state != "system"
    }

    private var hero: some View {
        Button {
            session.go(CheinLink.to("friend-profile"), context: ["person": model.peer])
        } label: {
            VStack(spacing: CheinRadius.xs) {
                HStack(spacing: CheinRadius.xs) {
                    L06Label(peerName, style: .title3, weight: .bold)
                    if model.official {
                        L06Label(CheinCopy(zh: "官方", en: "Official"), style: .caption, weight: .semibold, color: CheinColor.accent)
                    }
                }
                L06Label(statusLine, style: .footnote, color: CheinColor.textSecondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.bottom, CheinSpace.side)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(peerName.text(lang)))
    }

    private var showsWelcome: Bool {
        kind == .room && !["loading", "error", "not-member", "empty", "signed-out"].contains(model.phase)
    }

    private var welcomeLine: CheinCopy {
        let count = model.members.count
        return CheinCopy(zh: "\(count) 位成员 · 欢迎来到「\(model.roomName.zh)」", en: "\(count) members · Welcome to “\(model.roomName.en)”")
    }

    private var showsHistory: Bool {
        kind == .direct && !model.noMore && !model.messages.isEmpty && model.peer != "sys" && state != "system"
    }

    private var showsComposer: Bool {
        model.phase != "signed-out"
    }

    private var composerLocked: Bool {
        if model.phase == "ended", kind == .room { return false }
        return ["loading", "error", "missing", "ended", "no-permission", "not-member"].contains(model.phase)
    }

    private var statusPage: L06Status? {
        switch model.phase {
        case "signed-out":
            return L06Status(title: CheinCopy(zh: "登录后查看", en: "Log in to view"), detail: kind == .room ? CheinCopy(zh: "登录后查看俱乐部频道和消息", en: "Log in to view club channels and messages") : CheinCopy(zh: "登录后查看消息", en: "Log in to view messages"), actionTitle: CheinCopy(zh: "登录", en: "Log in")) { session.go(CheinLink.to("login")) }
        case "error":
            return L06Status(title: CheinCopy(zh: kind == .room ? "频道消息加载失败" : "消息加载失败", en: kind == .room ? "Couldn't load channel messages" : "Couldn’t load messages"), detail: CheinCopy(zh: "网络开小差了，请稍后重试", en: "Connection hiccup. Try again in a moment."), actionTitle: CheinCopy(zh: "重试", en: "Retry")) { model.phase = "normal"; model.bootstrap(session: session, catalogState: "normal") }
        case "missing":
            return L06Status(title: CheinCopy(zh: "链接参数不完整", en: "Link parameters are incomplete"), detail: CheinCopy(zh: "没有找到要打开的会话", en: "Couldn't find the conversation to open"), actionTitle: CheinCopy(zh: "返回", en: "Back")) { session.back() }
        case "ended" where kind == .direct:
            return L06Status(title: CheinCopy(zh: "这个组局已结束", en: "This meetup has ended"), actionTitle: CheinCopy(zh: "返回消息列表", en: "Back to messages")) { session.back() }
        case "no-permission":
            return L06Status(title: CheinCopy(zh: "这个会话无法打开", en: "This chat can't be opened"), detail: CheinCopy(zh: "对方已注销或会话已失效", en: "The other party has deleted their account or the chat has expired"), actionTitle: CheinCopy(zh: "返回消息列表", en: "Back to messages")) { session.back() }
        case "not-member":
            return L06Status(title: CheinCopy(zh: "加入俱乐部后可查看频道", en: "Join the club to view channels"), detail: CheinCopy(zh: "这个频道只对俱乐部成员开放", en: "This channel is for club members only"), actionTitle: CheinCopy(zh: "去加入俱乐部", en: "Join a club")) { session.go(CheinLink.to("club-detail"), context: ["id": model.roomID == "c2" ? "c2" : "c1"]) }
        default:
            return nil
        }
    }

    @ViewBuilder
    private var banners: some View {
        if model.phase == "offline" {
            L06Banner(text: CheinCopy(zh: "网络未连接，显示的是上次缓存的内容", en: "No connection; showing content cached last time"))
        }
        if kind == .room, let notice = model.notice, !["loading", "error", "not-member", "empty"].contains(model.phase) {
            Button { sheet = .notice } label: {
                HStack(spacing: CheinRadius.s) {
                    Image(systemName: "megaphone").font(.chein(.body)).foregroundStyle(CheinColor.textPrimary)
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        L06Label(CheinCopy(zh: "置顶公告", en: "Pinned announcement"), style: .caption, weight: .semibold)
                        L06Label(notice, style: .footnote, color: CheinColor.textSecondary)
                    }
                    Spacer(minLength: 0)
                }
                .padding(CheinSpace.side)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            }
            .buttonStyle(.plain)
            .padding(.horizontal, CheinSpace.side)
        }
        if model.muted || model.phase == "muted" {
            L06Banner(text: CheinCopy(zh: "已开启消息免打扰", en: "Message Do Not Disturb on"), actionTitle: CheinCopy(zh: "恢复提醒", en: "Restore reminders")) {
                model.muted = false
                session.toast("已关闭免打扰", "Do Not Disturb turned off", haptic: .selection)
            }
        }
    }

    private var typingLine: CheinCopy {
        if kind == .room {
            let person = name(model.typingAuthor)
            return CheinCopy(zh: "\(person.zh) 正在输入…", en: "\(person.en) is typing…")
        }
        return CheinCopy(zh: "对方正在输入…", en: "Typing…")
    }

    private var statusLine: CheinCopy {
        if model.typing { return CheinCopy(zh: "对方正在输入…", en: "Typing…") }
        if model.phase == "blocked" { return CheinCopy(zh: "已拉黑", en: "Blocked") }
        if model.phase == "offline" { return CheinCopy(zh: "未连接", en: "Not connected") }
        return CheinCopy(zh: "在线", en: "online")
    }

    private var canSend: Bool {
        !model.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    @ViewBuilder
    private var composer: some View {
        if composerLocked {
            HStack(spacing: CheinRadius.xs) {
                Image(systemName: "plus")
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .foregroundStyle(CheinColor.textTertiary)
                Text(CheinCopy(zh: "会话不可用", en: "Session unavailable").text(lang))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textTertiary)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                Image(systemName: "arrow.up")
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .foregroundStyle(CheinColor.textTertiary)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinRadius.xs)
            .opacity(0.45)
            .accessibilityElement(children: .combine)
            .accessibilityLabel(Text(CheinCopy(zh: "会话不可用", en: "Session unavailable").text(lang)))
        } else if let tip = readonlyTip {
            L06Label(tip, style: .footnote, color: CheinColor.textSecondary)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .padding(CheinSpace.side)
        } else if model.phase == "blocked" {
            VStack(spacing: CheinRadius.xs) {
                L06Label(CheinCopy(zh: "你已拉黑对方，无法发送消息", en: "You've blocked them and can't send messages"), style: .footnote, color: CheinColor.textSecondary)
                Button(action: confirmUnblock) {
                    L06Label(CheinCopy(zh: "解除拉黑", en: "Unblock"), style: .body, weight: .semibold, color: CheinColor.primaryText)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .background(CheinColor.primaryFill, in: Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(CheinSpace.side)
        } else if model.phase == "banned" {
            VStack(spacing: CheinRadius.xs) {
                L06Label(CheinCopy(zh: "你已被管理员禁言至 今天 23:59", en: "You've been muted by an admin until 23:59 today"), style: .footnote, color: CheinColor.textSecondary)
                CheinButton(CheinCopy(zh: "申诉", en: "Appeal").text(lang), kind: .secondary) { session.go(CheinLink.to("appeal")) }
            }
            .padding(CheinSpace.side)
        } else if composerEnabled {
            VStack(spacing: CheinRadius.xs) {
                if let reply = model.messages.first(where: { $0.id == model.replyID }) {
                    HStack {
                        L06Label(CheinCopy(zh: "回复 \(previewLine(reply).zh)", en: "Reply \(previewLine(reply).en)"), style: .footnote, color: CheinColor.textSecondary)
                        Spacer()
                        L06IconButton(systemName: "xmark", label: CheinCopy(zh: "取消回复", en: "Cancel reply")) { model.replyID = nil }
                    }
                }
                HStack(spacing: CheinRadius.xs) {
                    L06IconButton(systemName: "plus", label: CheinCopy(zh: "添加图片、位置或路线", en: "Add images, locations, or routes")) { plus() }
                    L06IconButton(systemName: model.voice ? "keyboard" : "mic", label: CheinCopy(zh: model.voice ? "切换到键盘" : "切换到语音", en: model.voice ? "Switch to keyboard" : "Switch to voice")) {
                        model.voice.toggle()
                        session.bump(.selection)
                    }
                    if model.voice {
                        voiceHold
                    } else {
                        TextField(CheinCopy(zh: kind == .room ? "发消息，@ 提醒成员" : "发消息…", en: kind == .room ? "Send a message, @ to mention members" : "Send a message…").text(lang), text: $model.draft, axis: .vertical)
                            .font(.chein(.body))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(minHeight: CheinHit.minimum)
                            .accessibilityLabel(Text(CheinCopy(zh: "消息内容", en: "Message content").text(lang)))
                            .onChange(of: model.draft) { _, value in
                                guard value.contains("\n") else {
                                    if kind == .room, value.last == "@" { sheet = .mention }
                                    return
                                }
                                let cleaned = value.replacingOccurrences(of: "\n", with: "").trimmingCharacters(in: .whitespacesAndNewlines)
                                model.draft = ""
                                if !cleaned.isEmpty {
                                    model.send(text: CheinCopy(zh: cleaned, en: cleaned), session: session)
                                }
                            }
                        L06IconButton(systemName: "face.smiling", label: CheinCopy(zh: "表情", en: "Emoji")) { sheet = .emoji }
                        sendKey
                    }
                }
                if model.phase == "keyboard" { keyboard }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinRadius.xs)
            .background(CheinColor.surface)
        }
    }

    private var sendKey: some View {
        Button {
            model.sendDraft(session)
        } label: {
            Image(systemName: "arrow.up")
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(canSend ? CheinColor.primaryText : CheinColor.textTertiary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(canSend ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(CheinCopy(zh: "发送", en: "Send").text(lang)))
    }

    private var voiceHold: some View {
        Text(model.holding ? (model.cancelVoice ? CheinCopy(zh: "松开手指，取消发送", en: "Lift your finger to cancel sending").text(lang) : CheinCopy(zh: "松开 发送", en: "Release to send").text(lang)) : CheinCopy(zh: "按住 说话", en: "Hold to talk").text(lang))
            .font(.chein(.body, weight: .semibold))
            .foregroundStyle(CheinColor.textPrimary)
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            .background(model.holding ? CheinColor.secondaryFill : CheinColor.surface, in: Capsule())
            .accessibilityLabel(Text(CheinCopy(zh: "按住说话，松开发送", en: "Hold to talk, release to send").text(lang)))
            .overlay {
                if model.holding {
                    VStack(spacing: CheinRadius.xs) {
                        L06Label(CheinCopy(zh: model.cancelVoice ? "松开手指，取消发送" : "上滑取消发送", en: model.cancelVoice ? "Lift your finger to cancel sending" : "Swipe up to cancel sending"), style: .footnote, color: model.cancelVoice ? CheinColor.destructive : CheinColor.textSecondary, alignment: .center)
                    }
                    .padding(CheinSpace.side)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                    .offset(y: -CheinSpace.rowHeight * 2)
                }
            }
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        if holdStarted == nil { holdStarted = Date() }
                        model.holding = true
                        model.cancelVoice = value.translation.height < -CheinSpace.fieldHeight
                    }
                    .onEnded { _ in
                        let cancel = model.cancelVoice
                        let elapsed = Date().timeIntervalSince(holdStarted ?? Date())
                        holdStarted = nil
                        model.holding = false
                        model.cancelVoice = false
                        if cancel {
                            session.toast("已取消发送", "Sending canceled", haptic: .warning)
                        } else if elapsed < 0.6 {
                            session.toast("说话时间太短", "Recording too short", haptic: .warning)
                        } else {
                            model.sendVoice(session, duration: max(1, Int(elapsed.rounded())))
                        }
                    }
            )
    }

    private var keyboard: some View {
        let rows = ["qwertyuiop", "asdfghjkl", "zxcvbnm"]
        return VStack(spacing: CheinRadius.xs) {
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                HStack(spacing: CheinRadius.xs) {
                    if index == 2 {
                        keyCap("⇧", wide: true) {}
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
                        }
                    }
                }
            }
            HStack(spacing: CheinRadius.xs) {
                keyCap("123", wide: true) {}
                keyCap("😀") {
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
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(canSend ? CheinColor.primaryText : CheinColor.textTertiary)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinHit.minimum)
                        .background(canSend ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(CheinCopy(zh: "发送", en: "Send").text(lang)))
            }
        }
        .padding(.vertical, CheinRadius.xs)
    }

    private func keyCap(_ title: String, wide: Bool = false, flexible: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.chein(wide || flexible ? .footnote : .body))
                .foregroundStyle(CheinColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: flexible ? .infinity : nil)
                .frame(minWidth: wide ? CheinSpace.fieldHeight : CheinHit.minimum, minHeight: CheinHit.minimum)
                .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.xs))
        }
        .buttonStyle(.plain)
    }

    private var composerEnabled: Bool {
        !["loading", "error", "missing", "ended", "no-permission", "not-member", "signed-out"].contains(model.phase) || (model.phase == "ended" && kind == .room)
    }

    private var readonlyTip: CheinCopy? {
        if model.peer == "sys" || state == "system" { return CheinCopy(zh: "城瘾小助手不接收回复", en: "Chein Assistant doesn't accept replies") }
        if model.phase == "readonly" || model.roomReadonly { return CheinCopy(zh: "仅群主和管理员可以发言", en: "Only the group owner and admins can speak") }
        if model.phase == "ended", kind == .room { return CheinCopy(zh: "频道已归档，不能再发送消息", en: "Channel archived. You can't send messages") }
        return nil
    }

    @ViewBuilder
    private func bubbleView(_ bubble: L06Bubble) -> some View {
        if bubble.kind == .system || bubble.kind == .recalled {
            HStack {
                Spacer(minLength: 0)
                L06Label(bubble.kind == .recalled ? CheinCopy(zh: bubble.author == "me" ? "你撤回了一条消息" : "\(name(bubble.author).zh)撤回了一条消息", en: bubble.author == "me" ? "You withdrew a message" : "\(name(bubble.author).en) withdrew a message") : bubble.text, style: .footnote, color: CheinColor.textSecondary)
                if bubble.kind == .recalled, bubble.author == "me", !bubble.text.zh.isEmpty {
                    Button {
                        model.draft = bubble.text.text(lang)
                    } label: {
                        L06Label(CheinCopy(zh: "重新编辑", en: "Edit again"), style: .footnote, weight: .semibold)
                    }
                    .buttonStyle(.plain)
                    .frame(minHeight: CheinHit.minimum)
                }
                Spacer(minLength: 0)
            }
        } else if bubble.kind == .notice {
            Button {
                if let index = model.messages.firstIndex(where: { $0.id == bubble.id }) {
                    model.messages[index].expanded.toggle()
                }
                session.bump(.selection)
            } label: {
                HStack(alignment: .top, spacing: CheinSpace.side) {
                    ZStack {
                        Circle().fill(CheinColor.surface)
                        Image(systemName: "bell.fill")
                            .font(.chein(.body))
                            .foregroundStyle(CheinColor.textPrimary)
                    }
                    .frame(width: CheinSpace.fieldHeight, height: CheinSpace.fieldHeight)
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        HStack {
                            L06Label(CheinCopy(zh: "城瘾小助手", en: "Chein Assistant"), weight: .semibold)
                            Spacer(minLength: CheinRadius.xs)
                            if let time = bubble.time {
                                L06Label(time, style: .caption, color: CheinColor.textTertiary)
                            }
                        }
                        L06Label(bubble.text, style: .footnote, color: CheinColor.textSecondary, lines: bubble.expanded ? nil : 3)
                    }
                }
                .padding(CheinSpace.side)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
        } else if bubble.kind == .card {
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                if let time = bubble.time {
                    L06Label(time, style: .caption, color: CheinColor.textTertiary, alignment: .center)
                        .frame(maxWidth: .infinity)
                }
                let parts = (bubble.detail?.zh ?? "").split(separator: "\n", maxSplits: 1).map(String.init)
                let englishParts = (bubble.detail?.en ?? "").split(separator: "\n", maxSplits: 1).map(String.init)
                let sub = parts.first.map { CheinCopy(zh: $0, en: englishParts.first ?? $0) }
                let meta = parts.count > 1 ? CheinCopy(zh: parts[1], en: englishParts.count > 1 ? englishParts[1] : parts[1]) : nil
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    HStack(alignment: .center, spacing: CheinRadius.s) {
                        Image(systemName: "info.circle")
                            .font(.chein(.body, weight: .semibold))
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            .foregroundStyle(CheinColor.textPrimary)
                        VStack(alignment: .leading, spacing: CheinRadius.xs) {
                            L06Label(bubble.text, weight: .semibold)
                            if let sub { L06Label(sub, style: .footnote, color: CheinColor.textSecondary) }
                        }
                    }
                    if let meta {
                        L06Label(meta, style: .footnote, color: CheinColor.textTertiary)
                    }
                    CheinButton(CheinCopy(zh: "查看详情", en: "View details").text(lang), kind: .secondary) {
                        session.go(CheinLink.to(bubble.topicID == "xmas-intro" ? "xmas-intro" : "ticket-wallet"))
                    }
                }
                .padding(CheinSpace.side)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            }
        } else {
            VStack(spacing: CheinRadius.xs) {
            if let time = bubble.time {
                L06Label(time, style: .caption, color: CheinColor.textTertiary, alignment: .center)
                    .frame(maxWidth: .infinity)
            }
            HStack(alignment: .bottom, spacing: CheinRadius.xs) {
                if bubble.author != "me" {
                    Button {
                        session.go(CheinLink.to("friend-profile"), context: ["person": bubble.author])
                    } label: {
                        L06Avatar(id: bubble.author)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(name(bubble.author).text(lang)))
                }
                if bubble.author == "me" { Spacer(minLength: CheinSpace.side) }
                if bubble.sending {
                    ProgressView()
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .accessibilityLabel(Text(CheinCopy(zh: "发送中", en: "Sending").text(lang)))
                }
                if bubble.failed, bubble.author == "me" {
                    Button { resend(bubble) } label: {
                        Image(systemName: "exclamationmark.circle.fill")
                            .font(.chein(.body))
                            .foregroundStyle(CheinColor.destructive)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(CheinCopy(zh: "发送失败，点此重试", en: "Couldn't send. Tap to retry.").text(lang)))
                }
                VStack(alignment: bubble.author == "me" ? .trailing : .leading, spacing: CheinRadius.xs) {
                    if bubble.author != "me" {
                        HStack(spacing: CheinRadius.xs) {
                            L06Label(name(bubble.author), style: .caption, weight: .semibold, color: CheinColor.textSecondary)
                            if kind == .room, bubble.author == "host" {
                                L06Label(CheinCopy(zh: "群主", en: "Owner"), style: .caption, weight: .semibold, color: CheinColor.warning)
                            }
                        }
                    }
                    if let replyTo = bubble.replyTo {
                        Button {
                            if model.messages.contains(where: { $0.id == replyTo }) {
                                jump = replyTo
                            } else {
                                session.toast("原消息已不在当前列表", "The original message is no longer in the current list", haptic: .warning)
                            }
                        } label: {
                            L06Label(quoteLabel(replyTo), style: .caption, color: CheinColor.textSecondary)
                                .padding(CheinRadius.xs)
                                .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.xs))
                        }
                        .buttonStyle(.plain)
                    }
                    Button {
                        tap(bubble)
                    } label: {
                        bubbleBody(bubble)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(accessLabel(bubble).text(lang)))
                    .onLongPressGesture {
                        contextID = bubble.id
                        session.bump(.medium)
                    }
                    if !bubble.reacts.isEmpty {
                        HStack(spacing: CheinRadius.xs) {
                            ForEach(bubble.reacts.keys.sorted(), id: \.self) { emoji in
                                let people = bubble.reacts[emoji] ?? []
                                Button {
                                    model.toggleReact(emoji, on: bubble.id)
                                    session.bump(.selection)
                                } label: {
                                    Text("\(emoji) \(people.count)")
                                        .font(.chein(.caption))
                                        .foregroundStyle(CheinColor.textPrimary)
                                        .padding(.horizontal, CheinRadius.xs)
                                        .frame(minHeight: CheinHit.minimum)
                                        .background(people.contains("me") ? CheinColor.accent.opacity(0.28) : CheinColor.surface, in: Capsule())
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(Text("\(emoji) \(people.count)"))
                            }
                        }
                    }
                    if bubble.author == "me", bubble.id == model.messages.last(where: { $0.author == "me" && !$0.sending && !$0.failed })?.id, kind == .direct, model.peer != "sys" {
                        L06Label(bubble.read ? CheinCopy(zh: "已读", en: "Read") : CheinCopy(zh: "已送达", en: "Delivered"), style: .caption, color: CheinColor.textTertiary)
                    }
                }
                if bubble.author != "me", bubble.kind == .voice, bubble.unplayed {
                    Circle().fill(CheinColor.destructive)
                        .frame(width: CheinRadius.xs, height: CheinRadius.xs)
                        .accessibilityLabel(Text(CheinCopy(zh: "未播放", en: "Not played").text(lang)))
                }
                if bubble.author != "me" { Spacer(minLength: CheinSpace.side) }
            }
            }
        }
    }

    private func previewLine(_ bubble: L06Bubble) -> CheinCopy {
        let who = bubble.author == "me" ? CheinCopy(zh: "我", en: "Me") : name(bubble.author)
        let body: CheinCopy
        switch bubble.kind {
        case .image: body = CheinCopy(zh: "[图片]", en: "[Image]")
        case .voice: body = CheinCopy(zh: "[语音]", en: "[Voice]")
        case .location: body = CheinCopy(zh: "[位置]", en: "[Location]")
        case .route: body = CheinCopy(zh: "[路线]", en: "[Route]")
        default:
            body = bubble.kind == .card && bubble.text.zh.isEmpty
                ? CheinCopy(zh: "[报名卡]", en: "[Sign-up card]")
                : bubble.text
        }
        return CheinCopy(zh: "\(who.zh)：\(body.zh)", en: "\(who.en): \(body.en)")
    }

    private func accessLabel(_ bubble: L06Bubble) -> CheinCopy {
        switch bubble.kind {
        case .location:
            return CheinCopy(zh: "导航到\(bubble.text.zh)", en: "Navigate to \(bubble.text.en)")
        case .route:
            return CheinCopy(zh: "查看路线或报名详情", en: "View route or sign-up details")
        default:
            if !bubble.text.zh.isEmpty { return bubble.text }
            switch bubble.kind {
            case .image: return CheinCopy(zh: "图片", en: "Image")
            case .voice: return CheinCopy(zh: "语音", en: "Voice")
            default: return CheinCopy(zh: "消息", en: "Message")
            }
        }
    }

    private func quoteLabel(_ id: String) -> CheinCopy {
        guard let quoted = model.messages.first(where: { $0.id == id }) else {
            return CheinCopy(zh: "原消息", en: "Original message")
        }
        let who = quoted.author == "me" ? CheinCopy(zh: "我", en: "Me") : name(quoted.author)
        let body: CheinCopy
        switch quoted.kind {
        case .image: body = CheinCopy(zh: "[图片]", en: "[Image]")
        case .voice: body = CheinCopy(zh: "[语音]", en: "[Voice]")
        case .location: body = CheinCopy(zh: "[位置]", en: "[Location]")
        case .route: body = CheinCopy(zh: "[路线]", en: "[Route]")
        default:
            body = quoted.kind == .card && quoted.text.zh.isEmpty
                ? CheinCopy(zh: "[报名卡]", en: "[Sign-up card]")
                : quoted.text
        }
        return CheinCopy(zh: "\(who.zh)：\(body.zh)", en: "\(who.en): \(body.en)")
    }

    @ViewBuilder
    private func bubbleBody(_ bubble: L06Bubble) -> some View {
        let mine = bubble.author == "me"
        let fill = mine ? CheinColor.primaryFill : CheinColor.surface
        let ink = mine ? CheinColor.primaryText : CheinColor.textPrimary
        switch bubble.kind {
        case .text:
            L06Label(bubble.text, color: ink)
                .padding(CheinSpace.side)
                .background(fill, in: CheinRadius.continuous(CheinRadius.m))
        case .image:
            ZStack {
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    Image(systemName: "photo")
                        .font(.chein(.title2))
                        .foregroundStyle(ink)
                    L06Label(CheinCopy(zh: "图片", en: "Image"), style: .footnote, color: ink)
                }
                if let progress = bubble.progress, progress < 100 {
                    L06Label(CheinCopy(zh: "\(progress)%", en: "\(progress)%"), style: .footnote, weight: .semibold, color: CheinColor.textPrimary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(CheinColor.ground.opacity(0.45))
                }
            }
            .frame(minWidth: CheinSpace.rowHeight * 2, minHeight: CheinSpace.rowHeight * 2, alignment: .center)
            .padding(CheinSpace.side)
            .background(fill, in: CheinRadius.continuous(CheinRadius.m))
        case .voice:
            HStack(spacing: CheinRadius.xs) {
                Image(systemName: "mic").foregroundStyle(ink)
                HStack(alignment: .center, spacing: 2) {
                    ForEach([6, 12, 9, 15, 7, 11, 5], id: \.self) { height in
                        Capsule().fill(ink.opacity(0.8)).frame(width: 3, height: CGFloat(height))
                    }
                }
                .frame(height: 16)
                L06Label(CheinCopy(zh: "\(bubble.duration)″", en: "\(bubble.duration)″"), color: ink)
            }
            .padding(CheinSpace.side)
            .frame(minWidth: min(60 + CGFloat(bubble.duration) * 6, 200), minHeight: CheinHit.minimum)
            .background(fill, in: Capsule())
        case .location:
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                HStack(spacing: CheinRadius.s) {
                    Image(systemName: "mappin.circle.fill")
                        .font(.chein(.title3))
                        .foregroundStyle(CheinColor.accent)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        L06Label(bubble.text, weight: .semibold)
                        if let detail = bubble.detail { L06Label(detail, style: .footnote, color: CheinColor.textSecondary) }
                    }
                }
                L06Label(CheinCopy(zh: "导航过去", en: "Get directions"), style: .footnote, weight: .semibold)
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        case .route:
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                L06Label(bubble.text, weight: .semibold)
                if let detail = bubble.detail { L06Label(detail, style: .footnote, color: CheinColor.textSecondary) }
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        default:
            L06Label(bubble.text)
        }
    }

    private func tap(_ bubble: L06Bubble) {
        switch bubble.kind {
        case .image:
            sheet = .viewer
        case .voice:
            if let index = model.messages.firstIndex(where: { $0.id == bubble.id }) {
                model.messages[index].unplayed = false
            }
            session.bump(.selection)
        case .location:
            let place = bubble.detail.map { CheinCopy(zh: "\(bubble.text.zh) · \($0.zh)", en: "\(bubble.text.en) · \($0.en)") } ?? bubble.text
            session.showMenu(place, items: [
                L06MenuItem("在地图中查看", "View on map") { session.go(CheinLink.to("roam-map")) },
                L06MenuItem("Apple 地图", "Apple Maps") { session.toast("正在打开 Apple 地图", "Opening Apple Maps") },
                L06MenuItem("高德地图", "Amap") { session.toast("正在打开高德地图", "Opening Amap") },
                L06MenuItem("腾讯地图", "Tencent Maps") { session.toast("正在打开腾讯地图", "Opening Tencent Maps") },
                L06MenuItem("复制地址", "Copy address") {
                    L06Paste.copy(bubble.detail?.text(lang) ?? "")
                    session.toast("地址已复制", "Address copied")
                }
            ])
        case .route:
            session.go(CheinLink.to("topic-detail"), context: ["topic": bubble.topicID ?? "t2"])
        default:
            break
        }
    }

    private var reactionChoices: [String] { ["❤️", "👍", "😂", "😮", "😢", "🔥"] }

    @ViewBuilder
    private var contextOverlay: some View {
        if let id = contextID, let bubble = model.messages.first(where: { $0.id == id }) {
            ZStack {
                CheinColor.ground.opacity(0.45)
                    .ignoresSafeArea()
                    .onTapGesture { contextID = nil }
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    HStack(spacing: CheinRadius.xs) {
                        ForEach(reactionChoices, id: \.self) { emoji in
                            Button {
                                model.toggleReact(emoji, on: id)
                                contextID = nil
                                session.bump(.selection)
                            } label: {
                                Text(emoji)
                                    .font(.chein(.title3))
                                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Text(CheinCopy(zh: "回应 \(emoji)", en: "Respond \(emoji)").text(lang)))
                        }
                    }
                    if bubble.kind == .text {
                        contextAction(CheinCopy(zh: "复制", en: "Copy")) {
                            L06Paste.copy(bubble.text.text(lang))
                            session.toast("已复制", "Copied")
                        }
                    }
                    contextAction(CheinCopy(zh: "回复", en: "Reply")) { model.replyID = bubble.id }
                    contextAction(CheinCopy(zh: "转发", en: "Repost")) { sheet = .forward }
                    if bubble.kind == .image {
                        contextAction(CheinCopy(zh: "保存图片", en: "Save image")) { session.toast("已保存到相册", "Saved to Photos") }
                    }
                    if bubble.author == "me" {
                        contextAction(CheinCopy(zh: "撤回", en: "Withdraw")) {
                            if let index = model.messages.firstIndex(where: { $0.id == bubble.id }) {
                                if model.messages[index].kind != .text {
                                    model.messages[index].text = CheinCopy(zh: "", en: "")
                                }
                                model.messages[index].kind = .recalled
                            }
                            session.toast("已撤回", "Withdrawn")
                        }
                        contextAction(CheinCopy(zh: "删除", en: "Delete"), destructive: true) {
                            session.ask(CheinCopy(zh: "删除这条消息？", en: "Delete this message?"), message: CheinCopy(zh: "只会从你的设备上删除，对方仍能看到。", en: "This only deletes it from your device. The other person can still see it."), confirm: CheinCopy(zh: "删除", en: "Delete")) {
                                model.messages.removeAll { $0.id == bubble.id }
                                session.toast("已删除", "Deleted", haptic: .medium)
                            }
                        }
                    } else {
                        contextAction(CheinCopy(zh: "举报", en: "Report"), destructive: true) { sheet = .report }
                    }
                    CheinButton(CheinCopy(zh: "取消", en: "Cancel").text(lang), kind: .secondary, haptic: .selection) {
                        contextID = nil
                    }
                }
                .padding(CheinSpace.side)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.sheet))
                .padding(CheinSpace.side)
            }
        }
    }

    private func contextAction(_ title: CheinCopy, destructive: Bool = false, action: @escaping () -> Void) -> some View {
        Button {
            contextID = nil
            action()
        } label: {
            L06Label(title, style: .body, weight: .semibold, color: destructive ? CheinColor.destructive : CheinColor.textPrimary)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .background(CheinColor.secondaryFill, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private func resend(_ bubble: L06Bubble) {
        session.showMenu(CheinCopy(zh: "这条消息没有发送成功", en: "This message wasn't sent"), items: [
            L06MenuItem("重新发送", "Resend") {
                model.resend(bubble.id, session: session)
            },
            L06MenuItem("删除", "Delete", destructive: true) {
                session.ask(CheinCopy(zh: "删除这条消息？", en: "Delete this message?"), message: CheinCopy(zh: "只会从你的设备上删除，对方仍能看到。", en: "This only deletes it from your device. The other person can still see it."), confirm: CheinCopy(zh: "删除", en: "Delete")) {
                    model.messages.removeAll { $0.id == bubble.id }
                    session.toast("已删除", "Deleted", haptic: .medium)
                }
            }
        ])
    }

    private func more() {
        guard kind == .direct else { return }
        if model.peer == "sys" || state == "system" {
            session.showMenu(CheinCopy(zh: "更多", en: "More"), items: [
                L06MenuItem("隐藏会话", "Hide chat", destructive: true) { hideChat() }
            ])
            return
        }
        let person = peerName
        session.showMenu(CheinCopy(zh: "更多", en: "More"), items: [
            L06MenuItem("查看对方主页", "View their profile") { session.go(CheinLink.to("friend-profile"), context: ["person": model.peer]) },
            L06MenuItem("查找聊天记录", "Search chat history") { sheet = .search },
            L06MenuItem(model.muted ? "恢复提醒" : "消息免打扰", model.muted ? "Restore reminders" : "Do not disturb") {
                model.muted.toggle()
                session.toast(model.muted ? "已开启免打扰" : "已关闭免打扰", model.muted ? "Do Not Disturb on" : "Do Not Disturb turned off", haptic: .selection)
            },
            L06MenuItem("举报这条消息", "Report this message") { openReport(CheinCopy(zh: "举报这条消息", en: "Report this message")) },
            L06MenuItem("举报对方", "Report them") { openReport(CheinCopy(zh: "举报对方", en: "Report them")) },
            L06MenuItem(model.phase == "blocked" ? "解除拉黑" : "拉黑", model.phase == "blocked" ? "Unblock" : "Block", destructive: model.phase != "blocked") {
                if model.phase == "blocked" {
                    confirmUnblock()
                } else {
                    session.ask(CheinCopy(zh: "拉黑\(person.zh)？", en: "Block \(person.en)?"), message: CheinCopy(zh: "拉黑后，对方将无法给你发消息，也看不到你的动态。", en: "Once blocked, they can't message you or see your updates."), confirm: CheinCopy(zh: "拉黑", en: "Block")) {
                        model.phase = "blocked"
                        session.toast("已拉黑", "Blocked", haptic: .warning)
                    }
                }
            },
            L06MenuItem("隐藏会话", "Hide chat", destructive: true) { hideChat() }
        ])
    }

    private func confirmUnblock() {
        session.ask(CheinCopy(zh: "解除拉黑？", en: "Unblock?"), message: CheinCopy(zh: "解除后可以继续和对方聊天。", en: "You can keep chatting with them after this."), confirm: CheinCopy(zh: "解除拉黑", en: "Unblock")) {
            model.phase = "normal"
            session.toast("已解除拉黑", "Unblocked")
        }
    }

    private func openReport(_ title: CheinCopy) {
        reportTitle = title
        reportPick = nil
        reportNote = ""
        sheet = .reportForm
    }

    private func hideChat() {
        session.ask(CheinCopy(zh: "隐藏这个会话？", en: "Hide this chat?"), message: CheinCopy(zh: "有新消息时会重新出现在消息列表。", en: "It will reappear in your message list when there's a new message."), confirm: CheinCopy(zh: "隐藏", en: "Hide")) {
            session.toast("已隐藏会话", "Chat hidden")
            session.back()
        }
    }

    private func plus() {
        session.showMenu(CheinCopy(zh: "发送", en: "Send"), items: [
            L06MenuItem("图片", "Image") { sheet = .photos },
            L06MenuItem("拍摄", "Shoot") { sheet = .photos },
            L06MenuItem("位置", "Location") { sheet = .location },
            L06MenuItem("路线", "Route") { sheet = .routes },
            L06MenuItem("语音", "Voice") { model.voice = true }
        ])
    }

    private func loadEarlier() {
        guard !model.loadingEarlier else { return }
        model.loadingEarlier = true
        let fail = model.phase == "load-more"
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(800))
            model.loadingEarlier = false
            if fail {
                model.loadFailed = true
                session.bump(.warning)
                return
            }
            model.messages.insert(contentsOf: L06ChatBox.earlier(), at: 0)
            model.noMore = true
            session.bump(.selection)
        }
    }

    private func name(_ id: String) -> CheinCopy { id == "me" ? CheinCopy(zh: "我", en: "Me") : L06People.name(id) }

    @ViewBuilder
    private func sheetBody(_ item: L06ChatSheet) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            HStack {
                CheinGlassClose { sheet = nil }
                Spacer()
                L06Label(item == .reportForm ? reportTitle : item.title, style: .title3, weight: .bold)
                Spacer()
                Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
            switch item {
            case .search:
                L06Search(prompt: CheinCopy(zh: "搜索", en: "Search"), text: $sheetQuery)
                    .accessibilityLabel(Text(CheinCopy(zh: "搜索聊天记录", en: "Search chat history").text(lang)))
                searchList
            case .photos:
                photoGrid
            case .location:
                L06Search(prompt: CheinCopy(zh: "搜索地点", en: "Search places"), text: $sheetQuery)
                choiceList(filtered(L06Lists.places)) { place in
                    sheet = nil
                    model.append(kind: .location, text: place.title, detail: place.detail, session: session)
                }
            case .routes:
                L06Search(prompt: CheinCopy(zh: "搜索路线", en: "Search routes"), text: $sheetQuery)
                let routes = filtered(L06Lists.topics)
                if routes.isEmpty {
                    L06Status(title: CheinCopy(zh: "没有找到路线", en: "No routes found"), detail: CheinCopy(zh: "换个关键词试试", en: "Try another keyword"))
                } else {
                    choiceList(routes) { topic in
                        sheet = nil
                        model.append(kind: .route, text: topic.title, detail: topic.detail, topicID: topic.id, session: session)
                    }
                }
            case .emoji:
                emojiGrid
                CheinButton(CheinCopy(zh: "完成", en: "Done").text(lang)) { sheet = nil }
            case .forward:
                forwardList
            case .mention:
                mentionList
            case .notice:
                L06Label(CheinCopy(zh: "群主·老陈 · 今天 17:40 发布", en: "Group owner · Lao Chen · posted today 17:40"), style: .footnote, color: CheinColor.textTertiary)
                L06Label(model.notice ?? CheinCopy(zh: "暂无公告", en: "No announcements yet"))
                HStack(spacing: CheinRadius.s) {
                    CheinButton(CheinCopy(zh: "知道了", en: "Got it").text(lang), kind: .secondary) { sheet = nil }
                    if model.roomOwner {
                        CheinButton(CheinCopy(zh: "编辑", en: "Edit").text(lang)) {
                            sheet = nil
                            session.go(CheinLink.to("channel-info"), context: ["channel": model.roomID])
                        }
                    }
                }
            case .viewer:
                L06Label(CheinCopy(zh: "查看大图", en: "View full-size image"), style: .title3, weight: .bold)
                HStack {
                    CheinButton(CheinCopy(zh: "保存图片", en: "Save image").text(lang), kind: .secondary) { session.toast("已保存到相册", "Saved to Photos") }
                    CheinButton(CheinCopy(zh: "转发", en: "Repost").text(lang), kind: .secondary) { sheet = nil; session.openShare() }
                }
                CheinButton(CheinCopy(zh: "更多", en: "More").text(lang), kind: .secondary) {
                    session.showMenu(CheinCopy(zh: "查看大图", en: "View full-size image"), items: [
                        L06MenuItem("保存图片", "Save image") { session.toast("已保存到相册", "Saved to Photos") },
                        L06MenuItem("识别图中二维码", "Scan QR code in image") { session.toast("未识别到二维码", "No QR code detected", haptic: .warning) },
                        L06MenuItem("举报", "Report", destructive: true) { openReport(CheinCopy(zh: "举报内容", en: "Report content")) }
                    ])
                }
            case .reportForm:
                reportForm
            case .report:
                L06Label(CheinCopy(zh: "选择举报原因", en: "Choose a report reason"), style: .footnote, color: CheinColor.textSecondary)
                ForEach(reportReasons, id: \.zh) { reason in
                    Button {
                        sheet = nil
                        session.toast("举报已提交，我们会尽快处理", "Report submitted. We'll handle it soon")
                    } label: {
                        L06Label(reason, weight: .semibold)
                            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                            .padding(.horizontal, CheinSpace.side)
                            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                    }
                    .buttonStyle(.plain)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinColor.ground)
        .presentationDetents([.large])
    }

    private var formReasons: [(CheinCopy, CheinCopy)] {
        [
            (CheinCopy(zh: "垃圾广告或引流", en: "Spam ads or lead generation"), CheinCopy(zh: "推广、刷屏、诱导加群", en: "Promotion, spam, luring people into groups")),
            (CheinCopy(zh: "辱骂或人身攻击", en: "Abuse or personal attacks"), CheinCopy(zh: "侮辱、威胁、骚扰", en: "Insults, threats, harassment")),
            (CheinCopy(zh: "色情或低俗", en: "Sexual or vulgar content"), CheinCopy(zh: "不适合公开展示的内容", en: "Content not suitable for public display")),
            (CheinCopy(zh: "诈骗或虚假信息", en: "Scam or misinformation"), CheinCopy(zh: "假活动、假票、索要钱款", en: "Fake events, fake tickets, asking for money")),
            (CheinCopy(zh: "危险行为", en: "Dangerous behavior"), CheinCopy(zh: "鼓励危险路线或违规进入场所", en: "Encouraging dangerous routes or trespassing")),
            (CheinCopy(zh: "侵犯版权或隐私", en: "Copyright or privacy violation"), CheinCopy(zh: "盗用照片、泄露他人信息", en: "Stolen photos, leaking others' info")),
            (CheinCopy(zh: "其他", en: "Other"), CheinCopy(zh: "写下具体原因", en: "Describe the reason"))
        ]
    }

    private var reportForm: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L06Label(CheinCopy(zh: "选择最贴近的原因，我们会在 24 小时内处理。", en: "Pick the closest reason and we'll handle it within 24 hours."), style: .footnote, color: CheinColor.textSecondary, alignment: .center)
                .frame(maxWidth: .infinity)
            ForEach(formReasons, id: \.0.zh) { reason in
                Button {
                    reportPick = reason.0.zh
                    session.bump(.selection)
                } label: {
                    HStack(spacing: CheinRadius.s) {
                        VStack(alignment: .leading, spacing: CheinRadius.xs) {
                            L06Label(reason.0, weight: .semibold)
                            L06Label(reason.1, style: .footnote, color: CheinColor.textSecondary)
                        }
                        Spacer(minLength: CheinRadius.xs)
                        Image(systemName: reportPick == reason.0.zh ? "largecircle.fill.circle" : "circle")
                            .font(.chein(.body))
                            .foregroundStyle(reportPick == reason.0.zh ? CheinColor.accent : CheinColor.textTertiary)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                }
                .buttonStyle(.plain)
            }
            L06Label(CheinCopy(zh: "补充说明（选填），例如：他在 #闲聊 连续发了 6 条广告", en: "Additional details (optional), e.g. He posted 6 ads in a row in #chat"), style: .footnote, color: CheinColor.textTertiary)
            L06Editor(prompt: CheinCopy(zh: "补充说明", en: "Additional notes"), text: $reportNote, axis: .vertical)
            CheinButton(
                CheinCopy(zh: "提交举报", en: "Submit report").text(lang),
                enabled: reportPick != nil,
                disabledReason: CheinCopy(zh: "先选择一个原因", en: "Pick a reason first").text(lang),
                haptic: .success
            ) {
                sheet = nil
                session.toast("已提交举报，处理结果会通知你", "Report submitted. We'll notify you of the result.")
            }
        }
    }

    private var reportReasons: [CheinCopy] {
        [
            CheinCopy(zh: "广告或营销骚扰", en: "Ads or marketing spam"),
            CheinCopy(zh: "色情低俗或违法内容", en: "Pornographic, vulgar, or illegal content"),
            CheinCopy(zh: "诈骗或虚假信息", en: "Scam or misinformation"),
            CheinCopy(zh: "辱骂或人身攻击", en: "Abuse or personal attacks"),
            CheinCopy(zh: "其他问题", en: "Other issue")
        ]
    }

    private func filtered(_ items: [L06Named]) -> [L06Named] {
        let q = sheetQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return items }
        return items.filter {
            $0.title.text(lang).localizedCaseInsensitiveContains(q) || $0.detail.text(lang).localizedCaseInsensitiveContains(q)
        }
    }

    private var searchList: some View {
        let q = sheetQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        let found = model.messages.filter { bubble in
            guard bubble.kind == .text else { return false }
            guard !q.isEmpty else { return true }
            return bubble.text.text(lang).localizedCaseInsensitiveContains(q) || name(bubble.author).text(lang).localizedCaseInsensitiveContains(q)
        }
        return Group {
            if !q.isEmpty, found.isEmpty {
                L06Status(title: CheinCopy(zh: "没有找到相关记录", en: "No matching records found"))
            } else {
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(found) { bubble in
                            Button {
                                jump = bubble.id
                                sheet = nil
                            } label: {
                                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                                    L06Label(name(bubble.author), weight: .semibold)
                                    L06Label(bubble.text, style: .footnote, color: CheinColor.textSecondary)
                                }
                                .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                                .padding(.horizontal, CheinSpace.side)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    private var photoGrid: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: CheinRadius.xs) {
                ForEach(0..<6, id: \.self) { index in
                    Button {
                        sheet = nil
                        model.append(kind: .image, text: CheinCopy(zh: "图片 \(index + 1)", en: "Photo \(index + 1)"), session: session)
                    } label: {
                        Image(systemName: "photo")
                            .font(.chein(.title3))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
                            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.xs))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(CheinCopy(zh: "发送第 \(index + 1) 张", en: "Send photo \(index + 1)").text(lang)))
                }
            }
            CheinButton(CheinCopy(zh: "拍摄", en: "Shoot").text(lang), kind: .secondary) {
                session.toast("拍摄完成", "Shooting complete")
                sheet = nil
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(400))
                    model.append(kind: .image, text: CheinCopy(zh: "图片", en: "Image"), session: session)
                }
            }
        }
    }

    private func choiceList(_ items: [L06Named], pick: @escaping (L06Named) -> Void) -> some View {
        ScrollView {
            VStack(spacing: 0) {
                ForEach(items) { item in
                    Button { pick(item) } label: {
                        VStack(alignment: .leading, spacing: CheinRadius.xs) {
                            L06Label(item.title, weight: .semibold)
                            L06Label(item.detail, style: .footnote, color: CheinColor.textSecondary)
                        }
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                        .padding(.horizontal, CheinSpace.side)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var emojiGrid: some View {
        let emojis = Array("😀😂🥹😍😎🤔😮😢👍👏🙏🔥🎉❤️🌙📷🏃🗺️📍🍜☕️🎄✨💪")
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 8), spacing: CheinRadius.xs) {
            ForEach(emojis, id: \.self) { emoji in
                Button {
                    model.draft.append(emoji)
                    session.bump(.selection)
                } label: {
                    Text(String(emoji))
                        .font(.chein(.title3))
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var forwardList: some View {
        let rooms = ["c1", "c2", "c3"]
        return ScrollView {
            VStack(spacing: 0) {
                ForEach(["you", "lin", "hub", "bei"], id: \.self) { id in
                    Button {
                        sheet = nil
                        let who = id == "hub" ? CheinCopy(zh: "城瘾官方", en: "Chein Official") : L06People.name(id)
                        session.toast("已转发给 \(who.zh)", "Reposted to \(who.en)")
                    } label: {
                        HStack {
                            L06Avatar(id: id)
                            L06Label(id == "hub" ? CheinCopy(zh: "城瘾官方", en: "Chein Official") : L06People.name(id))
                                .frame(maxWidth: .infinity, alignment: .leading)
                            L06Label(CheinCopy(zh: "私信", en: "Direct messages"), style: .footnote, color: CheinColor.textSecondary)
                            Image(systemName: "chevron.right")
                                .font(.chein(.footnote, weight: .semibold))
                                .foregroundStyle(CheinColor.textTertiary)
                        }
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinSpace.rowHeight)
                    }
                    .buttonStyle(.plain)
                }
                ForEach(rooms, id: \.self) { id in
                    let room = L06ChatBox.room(id)
                    Button {
                        sheet = nil
                        session.toast("已转发给 \(room.name.zh)", "Reposted to \(room.name.en)")
                    } label: {
                        HStack {
                            L06Avatar(id: id)
                            L06Label(room.name)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            L06Label(CheinCopy(zh: "频道 · \(room.members.count) 人", en: "Channel · \(room.members.count) people"), style: .footnote, color: CheinColor.textSecondary)
                            Image(systemName: "chevron.right")
                                .font(.chein(.footnote, weight: .semibold))
                                .foregroundStyle(CheinColor.textTertiary)
                        }
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinSpace.rowHeight)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var mentionList: some View {
        let people = ["all"] + model.members.filter { $0 != "me" }
        return ScrollView {
            VStack(spacing: 0) {
                ForEach(people, id: \.self) { id in
                    Button {
                        let label = id == "all" ? CheinCopy(zh: "所有人", en: "Everyone") : L06People.name(id)
                        if model.draft.hasSuffix("@") { model.draft.removeLast() }
                        model.draft.append("@\(label.text(lang)) ")
                        sheet = nil
                        session.bump(.selection)
                    } label: {
                        HStack {
                            if id == "all" {
                                Text("@")
                                    .font(.chein(.body, weight: .bold))
                                    .foregroundStyle(CheinColor.textPrimary)
                                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                    .background(CheinColor.accent, in: Circle())
                            } else {
                                L06Avatar(id: id)
                            }
                            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                                L06Label(id == "all" ? CheinCopy(zh: "所有人", en: "Everyone") : L06People.name(id), weight: .semibold)
                                if id == "all" {
                                    L06Label(CheinCopy(zh: "仅群主和管理员可用", en: "Only the group owner and admins can use this"), style: .footnote, color: CheinColor.textSecondary)
                                }
                            }
                            Spacer()
                        }
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinSpace.rowHeight)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

private enum L06ChatSheet: String, Identifiable {
    case search, photos, location, routes, emoji, forward, mention, notice, viewer, report, reportForm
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
        case .viewer: CheinCopy(zh: "查看大图", en: "View full-size image")
        case .report: CheinCopy(zh: "选择举报原因", en: "Choose a report reason")
        case .reportForm: CheinCopy(zh: "举报内容", en: "Report content")
        }
    }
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
    @Published var roomID = "c1"
    @Published var muted = false
    @Published var loadFailed = false
    @Published var loadingEarlier = false
    @Published var typing = false
    @Published var typingAuthor = ""
    @Published var noMore = false
    @Published var official = false
    let kind: L06ChatView.Kind
    private var serial = 0
    private var replies: [(String, CheinCopy)] = []
    private var replyCursor = 0

    init(kind: L06ChatView.Kind, state: String) {
        self.kind = kind
        phase = state
        if state == "voice" { voice = true }
        if state == "muted" { muted = true }
    }

    var roomName: CheinCopy { Self.room(roomID).name }
    var notice: CheinCopy? { Self.room(roomID).notice }
    var members: [String] { Self.room(roomID).members }
    var roomReadonly: Bool { phase == "readonly" || Self.room(roomID).readonly }

    func bootstrap(session: L06Session, catalogState: String) {
        phase = catalogState
        if kind == .direct {
            peer = catalogState == "system" ? "sys" : (session.context["peer"] ?? "you")
            official = peer == "hub"
            if peer == "sys" { phase = catalogState == "normal" ? "system" : catalogState }
        } else {
            roomID = session.context["channel"] ?? "c1"
            if let draft = session.context["draft"] { self.draft = draft }
        }
        if catalogState == "keyboard", draft.isEmpty {
            draft = CheinCopy(zh: "好的，19:30 老码头见", en: "Sure, see you at Old Dock at 19:30").text(session.lang)
        }
        guard !["loading", "error", "missing", "signed-out", "not-member"].contains(phase) else { return }
        if kind == .direct, ["ended", "no-permission"].contains(phase) { return }
        if session.clearedRooms.contains(roomID), kind == .room {
            messages = []
            noMore = true
            return
        }
        if phase == "empty" {
            messages = []
            replies = Self.replies(for: kind == .direct ? peer : roomID)
            return
        }
        messages = kind == .direct ? Self.direct(peer) : Self.roomMessages(roomID)
        replies = Self.replies(for: kind == .direct ? peer : roomID)
        if phase == "blocked" { peer = session.context["peer"] ?? peer }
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
    }

    func send(text: CheinCopy, session: L06Session) {
        append(kind: .text, text: text, session: session)
    }

    func resend(_ id: String, session: L06Session) {
        if phase == "failed" || phase == "offline" { phase = "normal" }
        guard let index = messages.firstIndex(where: { $0.id == id }) else { return }
        messages[index].failed = false
        messages[index].sending = true
        messages[index].read = false
        let shouldReply = !replies.isEmpty && peer != "sys" && phase != "blocked" && !roomReadonly
        let replyCopy = shouldReply ? replies[replyCursor % replies.count] : nil
        if shouldReply { replyCursor += 1 }
        let who = replyCopy?.0 ?? kindAuthor()
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(700))
            if let index = messages.firstIndex(where: { $0.id == id }) {
                messages[index].sending = false
            }
            session.toast("已重新发送", "Resent")
            guard let replyCopy else { return }
            try? await Task.sleep(for: .milliseconds(650))
            for index in messages.indices where messages[index].author == "me" { messages[index].read = true }
            typingAuthor = who
            typing = true
            try? await Task.sleep(for: .milliseconds(1100))
            typing = false
            serial += 1
            messages.append(L06Bubble(id: "reply-\(serial)", author: who, kind: .text, text: replyCopy.1))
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

    func append(kind: L06Bubble.Kind, text: CheinCopy, detail: CheinCopy? = nil, topicID: String? = nil, session: L06Session, duration: Int = 0) {
        serial += 1
        let fail = phase == "failed" || phase == "offline"
        let reply = replyID
        let stamp = !messages.contains { $0.time?.zh == "刚刚" }
        let bubble = L06Bubble(id: "local-\(serial)", author: "me", kind: kind, text: text, detail: detail, time: stamp ? CheinCopy(zh: "刚刚", en: "Just now") : nil, topicID: topicID, read: false, failed: false, duration: duration, replyTo: reply, sending: true, progress: nil)
        replyID = nil
        messages.append(bubble)
        let sentID = bubble.id
        session.bump(fail ? .error : .success)
        let shouldReply = !replies.isEmpty && peer != "sys" && phase != "blocked" && !fail && !roomReadonly
        let replyCopy = shouldReply ? replies[replyCursor % replies.count] : nil
        if shouldReply { replyCursor += 1 }
        let who = replyCopy?.0 ?? kindAuthor()
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(420))
            guard let index = messages.firstIndex(where: { $0.id == sentID }) else { return }
            messages[index].sending = false
            if fail {
                messages[index].failed = true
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
            for index in messages.indices where messages[index].author == "me" { messages[index].read = true }
            typingAuthor = who
            typing = true
            try? await Task.sleep(for: .milliseconds(1100))
            typing = false
            serial += 1
            messages.append(L06Bubble(id: "reply-\(serial)", author: who, kind: .text, text: replyCopy.1))
        }
    }

    private func kindAuthor() -> String {
        if kind == .room { return members.first { $0 != "me" } ?? "host" }
        return peer
    }

    static func earlier() -> [L06Bubble] {
        [
            L06Bubble(id: "old-1", author: "you", kind: .text, text: CheinCopy(zh: "（更早的消息）上次说的那家小笼包在哪儿？", en: "(Earlier message) Where's that soup dumpling place we talked about?"), time: CheinCopy(zh: "12月1日 10:20", en: "Dec 1 10:20")),
            L06Bubble(id: "old-2", author: "me", kind: .text, text: CheinCopy(zh: "豫园南翔，排队半小时起 😂", en: "Yu Garden soup dumplings, 30-minute wait at least 😂"), read: true)
        ]
    }

    static func direct(_ id: String) -> [L06Bubble] {
        switch id {
        case "sys":
            return [
                L06Bubble(id: "sys-1", author: "sys", kind: .notice, text: CheinCopy(zh: "你报名的「外滩夜行」将于 12月12日 19:30 开始，请提前 15 分钟到老码头集合。活动开始前 2 小时会推送最新集合点，届时请留意消息。", en: "Your \"Bund Night Walk\" starts Dec 12 at 19:30. Please meet at Old Dock 15 minutes early. The latest meeting point will be pushed 2 hours before start, so watch for notifications."), time: CheinCopy(zh: "12月10日 18:20", en: "Dec 10 18:20")),
                L06Bubble(id: "sys-2", author: "sys", kind: .notice, text: CheinCopy(zh: "你举报的帖文「城市夜跑路线」已处理：内容已被隐藏。感谢你帮助维护社区秩序。", en: "The post you reported, \"City Night Run Routes,\" has been handled: the content is now hidden. Thank you for helping keep the community in order."), time: CheinCopy(zh: "12月11日 09:12", en: "Dec 11 09:12")),
                L06Bubble(id: "sys-3", author: "sys", kind: .card, text: CheinCopy(zh: "报名成功", en: "You're in"), detail: CheinCopy(zh: "外滩夜行 · 12月12日 19:30\n票已放进票夹", en: "Bund Night Walk · Dec 12 19:30\nTicket added to your wallet"), time: CheinCopy(zh: "12月11日 10:02", en: "Dec 11 10:02"), topicID: "ticket-wallet")
            ]
        case "lin":
            return [
                L06Bubble(id: "lin-1", author: "lin", kind: .text, text: CheinCopy(zh: "今天沿着街区找到了一处新的城市细节。", en: "Found a new city detail along the neighborhood today."), time: CheinCopy(zh: "昨天 18:30", en: "Yesterday 18:30")),
                L06Bubble(id: "lin-2", author: "me", kind: .image, text: CheinCopy(zh: "图片", en: "Image"), read: true),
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
        switch id {
        case "c2":
            return [
                L06Bubble(id: "c2-1", author: "you", kind: .text, text: CheinCopy(zh: "第二站的照片已上传", en: "Stop 2 photo uploaded"), time: CheinCopy(zh: "昨天 16:40", en: "Yesterday 16:40")),
                L06Bubble(id: "c2-2", author: "you", kind: .image, text: CheinCopy(zh: "图片", en: "Image"))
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
            return [
                L06Bubble(id: "c1-1", author: "host", kind: .text, text: CheinCopy(zh: "各位今晚的外滩夜行照常，天气不错 🌙", en: "Tonight's Bund Night Walk is on as usual. Nice weather 🌙"), time: CheinCopy(zh: "今天 18:02", en: "Today 18:02")),
                L06Bubble(id: "c1-2", author: "lin", kind: .text, text: CheinCopy(zh: "收到，我带两位朋友", en: "Got it, I'm bringing two friends"), reacts: ["👍": ["host", "you"]]),
                L06Bubble(id: "c1-3", author: "host", kind: .location, text: CheinCopy(zh: "老码头", en: "Old Dock"), detail: CheinCopy(zh: "上海市黄浦区中山南路 505 号", en: "505 Zhongshan South Road, Huangpu District, Shanghai")),
                L06Bubble(id: "c1-4", author: "you", kind: .image, text: CheinCopy(zh: "图片", en: "Image")),
                L06Bubble(id: "c1-5", author: "host", kind: .text, text: CheinCopy(zh: "群主：今晚 19:30 老码头集合 @探索者 记得带上次的通关卡", en: "Group owner: meet at the Old Dock at 19:30 tonight @Explorer remember to bring last time’s clear card"), time: CheinCopy(zh: "21:04", en: "21:04"))
            ]
        }
    }

    static func replies(for id: String) -> [(String, CheinCopy)] {
        func line(_ author: String, _ zh: String, _ en: String) -> (String, CheinCopy) {
            (author, CheinCopy(zh: zh, en: en))
        }
        switch id {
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

    var roomOwner: Bool { Self.room(roomID).owner }

    struct Room {
        let name: CheinCopy
        let notice: CheinCopy?
        let members: [String]
        let readonly: Bool
        let owner: Bool
    }

    static func room(_ id: String) -> Room {
        switch id {
        case "c2":
            return Room(name: CheinCopy(zh: "苏州河摄影社", en: "Suzhou Creek Photo Club"), notice: nil, members: ["me", "you", "lin", "mo"], readonly: false, owner: true)
        case "c3":
            return Room(name: CheinCopy(zh: "圣诞颂歌 · 城市夜游", en: "Christmas Carol · City night walk"), notice: CheinCopy(zh: "活动线索每晚 20:00 更新。", en: "Clues update every night at 20:00."), members: ["host", "you", "mo", "me"], readonly: false, owner: false)
        case "c4":
            return Room(name: CheinCopy(zh: "城瘾官方", en: "Chein Official"), notice: nil, members: ["hub", "me"], readonly: true, owner: false)
        default:
            return Room(name: CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club"), notice: CheinCopy(zh: "今晚 19:30 老码头集合，迟到 10 分钟以上视为自动放弃。请带好身份证与充电宝。", en: "Meet at Old Dock at 19:30 tonight. Arriving more than 10 minutes late counts as forfeiting. Bring your ID and a power bank."), members: ["host", "you", "lin", "bei", "mo", "me"], readonly: false, owner: false)
        }
    }
}
