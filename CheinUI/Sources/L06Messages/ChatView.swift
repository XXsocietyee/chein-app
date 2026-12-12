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
    @State private var jump: String?
    @State private var loaded = false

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
                        session.go("friend-profile", context: ["person": model.peer])
                    }
                }
                if kind == .room {
                    L06IconButton(systemName: "info.circle", label: CheinCopy(zh: "频道信息", en: "Channel info")) {
                        session.go("channel-info", context: ["channel": model.roomID])
                    }
                }
                L06IconButton(systemName: "ellipsis", label: CheinCopy(zh: "更多", en: "More")) { more() }
            }
        }) {
            VStack(spacing: 0) {
                if let status = statusPage {
                    status
                } else {
                    banners
                    ScrollViewReader { proxy in
                        ScrollView {
                            LazyVStack(alignment: .leading, spacing: CheinRadius.s) {
                                if showsHistory {
                                    Button {
                                        loadEarlier()
                                    } label: {
                                        L06Label(model.loadFailed ? CheinCopy(zh: "更早消息没有加载", en: "Earlier messages weren't loaded") : CheinCopy(zh: "加载更早消息", en: "Load earlier messages"), style: .footnote, weight: .semibold, color: CheinColor.textSecondary)
                                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                                    }
                                    .buttonStyle(.plain)
                                    if model.loadFailed {
                                        Button { model.loadFailed = false; loadEarlier() } label: {
                                            L06Label(CheinCopy(zh: "重试", en: "Retry"), style: .footnote, weight: .semibold, color: CheinColor.primaryText)
                                                .padding(.horizontal, CheinSpace.side)
                                                .frame(minHeight: CheinHit.minimum)
                                                .background(CheinColor.primaryFill, in: Capsule())
                                        }
                                        .buttonStyle(.plain)
                                        .frame(maxWidth: .infinity)
                                    }
                                }
                                if kind == .room, model.messages.isEmpty, model.phase == "empty" {
                                    L06Label(CheinCopy(zh: "你创建了频道「\(model.roomName.zh)」", en: "You created the channel “\(model.roomName.en)”"), style: .footnote, color: CheinColor.textSecondary)
                                        .frame(maxWidth: .infinity)
                                    L06Status(title: CheinCopy(zh: "频道刚刚建好", en: "Channel just created"), detail: CheinCopy(zh: "发第一条消息，和大家打个招呼吧", en: "Send the first message and say hi to everyone"), actionTitle: CheinCopy(zh: "打个招呼", en: "Say hi")) {
                                        model.send(text: CheinCopy(zh: "大家好 👋", en: "Hi everyone 👋"), session: session)
                                    }
                                } else if model.messages.isEmpty {
                                    L06Status(title: CheinCopy(zh: "还没有消息", en: "No messages yet"), detail: CheinCopy(zh: "打个招呼吧", en: "Say hi!"))
                                }
                                if kind == .direct, model.peer == "sys" || state == "system" {
                                    Button { session.go("report-list") } label: {
                                        HStack {
                                            L06Label(CheinCopy(zh: "我的举报", en: "My reports"), weight: .semibold)
                                            Spacer()
                                            Circle().fill(CheinColor.accent).frame(width: CheinRadius.s, height: CheinRadius.s)
                                            Image(systemName: "chevron.right").font(.chein(.footnote, weight: .semibold)).foregroundStyle(CheinColor.textTertiary)
                                        }
                                        .padding(.horizontal, CheinSpace.side)
                                        .frame(minHeight: CheinSpace.rowHeight)
                                        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                                    }
                                    .buttonStyle(.plain)
                                }
                                ForEach(model.messages) { bubble in
                                    bubbleView(bubble).id(bubble.id)
                                }
                                if model.phase == "ended", kind == .room {
                                    L06Label(CheinCopy(zh: "活动已结束，频道已归档", en: "Event ended. Channel archived"), style: .footnote, color: CheinColor.textSecondary)
                                        .frame(maxWidth: .infinity)
                                }
                                if model.typing {
                                    L06Label(CheinCopy(zh: "对方正在输入…", en: "Typing…"), style: .footnote, color: CheinColor.textSecondary)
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
                if showsComposer { composer }
            }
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
        return L06People.name(model.peer)
    }

    private var showsHistory: Bool {
        !model.noMore && !model.messages.isEmpty && model.peer != "sys" && state != "system"
    }

    private var showsComposer: Bool {
        !["signed-out", "missing", "no-permission", "not-member"].contains(model.phase) && !(model.phase == "ended" && kind == .direct)
    }

    private var statusPage: L06Status? {
        switch model.phase {
        case "signed-out":
            return L06Status(title: CheinCopy(zh: "登录后查看", en: "Log in to view"), detail: kind == .room ? CheinCopy(zh: "登录后查看俱乐部频道和消息", en: "Log in to view club channels and messages") : CheinCopy(zh: "登录后查看消息", en: "Log in to view messages"), actionTitle: CheinCopy(zh: "登录", en: "Log in")) { session.go("login") }
        case "error":
            return L06Status(title: CheinCopy(zh: kind == .room ? "频道消息加载失败" : "消息加载失败", en: kind == .room ? "Couldn't load channel messages" : "Couldn’t load messages"), detail: CheinCopy(zh: "网络开小差了，请稍后重试", en: "Connection hiccup. Try again in a moment."), actionTitle: CheinCopy(zh: "重试", en: "Retry")) { model.phase = "normal"; model.bootstrap(session: session, catalogState: "normal") }
        case "missing":
            return L06Status(title: CheinCopy(zh: "链接参数不完整", en: "Link parameters are incomplete"), detail: CheinCopy(zh: "没有找到要打开的会话", en: "Couldn't find the conversation to open"), actionTitle: CheinCopy(zh: "返回", en: "Back")) { session.back() }
        case "ended" where kind == .direct:
            return L06Status(title: CheinCopy(zh: "这个组局已结束", en: "This meetup has ended"), actionTitle: CheinCopy(zh: "返回消息列表", en: "Back to messages")) { session.back() }
        case "no-permission":
            return L06Status(title: CheinCopy(zh: "这个会话无法打开", en: "This chat can't be opened"), detail: CheinCopy(zh: "对方已注销或会话已失效", en: "The other party has deleted their account or the chat has expired"), actionTitle: CheinCopy(zh: "返回消息列表", en: "Back to messages")) { session.back() }
        case "not-member":
            return L06Status(title: CheinCopy(zh: "加入俱乐部后可查看频道", en: "Join the club to view channels"), detail: CheinCopy(zh: "这个频道只对俱乐部成员开放", en: "This channel is for club members only"), actionTitle: CheinCopy(zh: "去加入俱乐部", en: "Join a club")) { session.go("club-detail") }
        default:
            return nil
        }
    }

    @ViewBuilder
    private var banners: some View {
        if model.phase == "loading" {
            L06Skeleton(rows: 4)
        }
        if model.phase == "offline" {
            L06Banner(text: CheinCopy(zh: "网络未连接，显示的是上次缓存的内容", en: "No connection; showing content cached last time"))
        }
        if kind == .direct, model.peer != "sys", state != "system" {
            L06Label(statusLine, style: .footnote, color: CheinColor.textSecondary)
                .frame(maxWidth: .infinity)
                .padding(.bottom, CheinRadius.xs)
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

    private var statusLine: CheinCopy {
        if model.typing { return CheinCopy(zh: "对方正在输入…", en: "Typing…") }
        if model.phase == "blocked" { return CheinCopy(zh: "已拉黑", en: "Blocked") }
        if model.phase == "offline" { return CheinCopy(zh: "未连接", en: "Not connected") }
        return CheinCopy(zh: "在线", en: "online")
    }

    @ViewBuilder
    private var composer: some View {
        if let tip = readonlyTip {
            L06Label(tip, style: .footnote, color: CheinColor.textSecondary)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .padding(CheinSpace.side)
        } else if model.phase == "blocked" {
            VStack(spacing: CheinRadius.xs) {
                L06Label(CheinCopy(zh: "你已拉黑对方，无法发送消息", en: "You've blocked them and can't send messages"), style: .footnote, color: CheinColor.textSecondary)
                Button {
                    session.ask(CheinCopy(zh: "解除拉黑？", en: "Unblock?"), message: CheinCopy(zh: "解除后可以继续和对方聊天。", en: "You can chat again after unblocking."), confirm: CheinCopy(zh: "解除拉黑", en: "Unblock")) {
                        model.phase = "normal"
                        session.toast("已解除拉黑", "Unblocked")
                    }
                } label: {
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
                CheinButton(CheinCopy(zh: "申诉", en: "Appeal").text(lang), kind: .secondary) { session.go("appeal") }
            }
            .padding(CheinSpace.side)
        } else if composerEnabled {
            VStack(spacing: CheinRadius.xs) {
                if let reply = model.messages.first(where: { $0.id == model.replyID }) {
                    HStack {
                        L06Label(CheinCopy(zh: "回复 \(name(reply.author).zh)：\(reply.text.zh)", en: "Reply \(name(reply.author).en): \(reply.text.en)"), style: .footnote, color: CheinColor.textSecondary)
                        Spacer()
                        L06IconButton(systemName: "xmark", label: CheinCopy(zh: "取消回复", en: "Cancel reply")) { model.replyID = nil }
                    }
                }
                HStack(spacing: CheinRadius.xs) {
                    L06IconButton(systemName: "plus", label: CheinCopy(zh: "添加图片、位置或路线", en: "Add a photo, place, or route")) { plus() }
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
                            .onSubmit { model.sendDraft(session) }
                            .onChange(of: model.draft) { _, value in
                                if kind == .room, value.last == "@" { sheet = .mention }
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
                .foregroundStyle(CheinColor.primaryText)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(CheinColor.primaryFill, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(CheinCopy(zh: "发送", en: "Send").text(lang)))
    }

    private var voiceHold: some View {
        Text(model.holding ? (model.cancelVoice ? CheinCopy(zh: "松开手指，取消发送", en: "Lift your finger to cancel sending").text(lang) : CheinCopy(zh: "松开 发送", en: "Release to send").text(lang)) : CheinCopy(zh: "按住 说话", en: "Hold to talk").text(lang))
            .font(.chein(.body, weight: .semibold))
            .foregroundStyle(CheinColor.textPrimary)
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            .background(CheinColor.secondaryFill, in: Capsule())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        model.holding = true
                        model.cancelVoice = value.translation.height < -CheinHit.minimum
                    }
                    .onEnded { _ in
                        let cancel = model.cancelVoice
                        model.holding = false
                        model.cancelVoice = false
                        if cancel {
                            session.toast("已取消发送", "Sending canceled", haptic: .warning)
                        } else {
                            model.sendVoice(session)
                        }
                    }
            )
    }

    private var keyboard: some View {
        HStack(spacing: CheinRadius.xs) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: CheinRadius.xs) {
                    ForEach(Array("qwertyuiopasdfghjklzxcvbnm"), id: \.self) { key in
                        Button {
                            model.draft.append(key)
                            session.bump(.selection)
                        } label: {
                            Text(String(key))
                                .font(.chein(.body))
                                .foregroundStyle(CheinColor.textPrimary)
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.xs))
                        }
                        .buttonStyle(.plain)
                    }
                    Button {
                        if !model.draft.isEmpty { model.draft.removeLast() }
                    } label: {
                        Image(systemName: "delete.left")
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            .foregroundStyle(CheinColor.textPrimary)
                    }
                    .buttonStyle(.plain)
                }
            }
            Button {
                model.sendDraft(session)
            } label: {
                Text(CheinCopy(zh: "发送", en: "Send").text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.primaryText)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.primaryFill, in: Capsule())
            }
            .buttonStyle(.plain)
        }
    }

    private var composerEnabled: Bool {
        !["loading", "error", "missing", "ended", "no-permission", "not-member", "signed-out"].contains(model.phase) || (model.phase == "ended" && kind == .room)
    }

    private var readonlyTip: CheinCopy? {
        if model.peer == "sys" || state == "system" { return CheinCopy(zh: "城瘾小助手不接收回复", en: "Chein Assistant doesn't accept replies") }
        if model.phase == "readonly" || model.roomReadonly { return CheinCopy(zh: "仅群主和管理员可以发言", en: "Only the group owner and admins can speak") }
        if model.phase == "ended", kind == .room { return CheinCopy(zh: "频道已归档，不能再发送消息", en: "Channel archived. You can't send messages") }
        if ["loading", "error", "missing", "no-permission", "not-member"].contains(model.phase) || (model.phase == "ended" && kind == .direct) {
            return CheinCopy(zh: "会话不可用", en: "Session unavailable")
        }
        return nil
    }

    @ViewBuilder
    private func bubbleView(_ bubble: L06Bubble) -> some View {
        if bubble.kind == .system || bubble.kind == .recalled {
            HStack {
                Spacer(minLength: 0)
                L06Label(bubble.kind == .recalled ? CheinCopy(zh: bubble.author == "me" ? "你撤回了一条消息" : "\(name(bubble.author).zh)撤回了一条消息", en: bubble.author == "me" ? "You withdrew a message" : "\(name(bubble.author).en) withdrew a message") : bubble.text, style: .footnote, color: CheinColor.textSecondary)
                if bubble.kind == .recalled, bubble.author == "me" {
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
        } else if bubble.kind == .notice || bubble.kind == .card {
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                if let time = bubble.time { L06Label(time, style: .caption, color: CheinColor.textTertiary) }
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    L06Label(bubble.text, weight: .semibold)
                    if let detail = bubble.detail { L06Label(detail, style: .footnote, color: CheinColor.textSecondary) }
                    Button {
                        session.go(bubble.topicID ?? "ticket-wallet")
                    } label: {
                        L06Label(CheinCopy(zh: "查看详情", en: "View details"), style: .footnote, weight: .semibold, color: CheinColor.primaryText)
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                            .background(CheinColor.primaryFill, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
                .padding(CheinSpace.side)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            }
        } else {
            HStack(alignment: .bottom, spacing: CheinRadius.xs) {
                if bubble.author != "me" { L06Avatar(id: bubble.author) }
                if bubble.author == "me" { Spacer(minLength: CheinSpace.side) }
                VStack(alignment: bubble.author == "me" ? .trailing : .leading, spacing: CheinRadius.xs) {
                    if let time = bubble.time { L06Label(time, style: .caption, color: CheinColor.textTertiary) }
                    if kind == .room, bubble.author != "me" {
                        HStack(spacing: CheinRadius.xs) {
                            L06Label(name(bubble.author), style: .caption, weight: .semibold, color: CheinColor.textSecondary)
                            if bubble.author == "host" {
                                L06Label(CheinCopy(zh: "群主", en: "Owner"), style: .caption, weight: .semibold, color: CheinColor.warning)
                            }
                        }
                    }
                    Button {
                        tap(bubble)
                    } label: {
                        bubbleBody(bubble)
                    }
                    .buttonStyle(.plain)
                    .onLongPressGesture { bubbleMenu(bubble) }
                    if bubble.failed {
                        Button { resend(bubble) } label: {
                            Image(systemName: "exclamationmark.circle.fill")
                                .font(.chein(.body))
                                .foregroundStyle(CheinColor.destructive)
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text(CheinCopy(zh: "发送失败，点此重试", en: "Couldn't send. Tap to retry.").text(lang)))
                    }
                    if bubble.author == "me", bubble.id == model.messages.last(where: { $0.author == "me" })?.id, kind == .direct, model.peer != "sys" {
                        L06Label(bubble.read ? CheinCopy(zh: "已读", en: "Read") : CheinCopy(zh: "已送达", en: "Delivered"), style: .caption, color: CheinColor.textTertiary)
                    }
                }
                if bubble.author != "me" { Spacer(minLength: CheinSpace.side) }
            }
        }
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
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                Image(systemName: "photo")
                    .font(.chein(.title2))
                    .foregroundStyle(ink)
                L06Label(CheinCopy(zh: "图片", en: "Image"), style: .footnote, color: ink)
            }
            .frame(minWidth: CheinSpace.rowHeight * 2, minHeight: CheinSpace.rowHeight * 2, alignment: .center)
            .padding(CheinSpace.side)
            .background(fill, in: CheinRadius.continuous(CheinRadius.m))
        case .voice:
            HStack(spacing: CheinRadius.xs) {
                Image(systemName: "mic").foregroundStyle(ink)
                L06Label(CheinCopy(zh: "\(bubble.duration)″", en: "\(bubble.duration)s"), color: ink)
                if bubble.unplayed { Circle().fill(CheinColor.destructive).frame(width: CheinRadius.xs, height: CheinRadius.xs) }
            }
            .padding(CheinSpace.side)
            .frame(minHeight: CheinHit.minimum)
            .background(fill, in: Capsule())
        case .location, .route:
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                L06Label(bubble.text, weight: .semibold)
                if let detail = bubble.detail { L06Label(detail, style: .footnote, color: CheinColor.textSecondary) }
                L06Label(bubble.kind == .location ? CheinCopy(zh: "导航过去", en: "Get directions") : CheinCopy(zh: "查看路线", en: "View route"), style: .footnote, weight: .semibold)
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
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
            session.showMenu(CheinCopy(zh: "\(bubble.text.zh)", en: "\(bubble.text.en)"), items: [
                L06MenuItem("在地图中查看", "View on map") { session.go("roam-map") },
                L06MenuItem("Apple 地图", "Apple Maps") { session.toast("正在打开 Apple 地图", "Opening Apple Maps") },
                L06MenuItem("高德地图", "Amap") { session.toast("正在打开高德地图", "Opening Amap") },
                L06MenuItem("腾讯地图", "Tencent Maps") { session.toast("正在打开腾讯地图", "Opening Tencent Maps") },
                L06MenuItem("复制地址", "Copy address") {
                    L06Paste.copy(bubble.detail?.text(lang) ?? "")
                    session.toast("地址已复制", "Address copied")
                }
            ])
        case .route:
            session.go("topic-detail", context: ["topic": bubble.topicID ?? "t2"])
        default:
            break
        }
    }

    private func bubbleMenu(_ bubble: L06Bubble) {
        var items: [L06MenuItem] = []
        if bubble.kind == .text { items.append(L06MenuItem("复制", "Copy") { L06Paste.copy(bubble.text.text(lang)); session.toast("已复制", "Copied") }) }
        items.append(L06MenuItem("回复", "Reply") { model.replyID = bubble.id })
        items.append(L06MenuItem("转发", "Repost") { sheet = .forward })
        if bubble.kind == .image { items.append(L06MenuItem("保存图片", "Save image") { session.toast("已保存到相册", "Saved to Photos") }) }
        if bubble.author == "me" {
            items.append(L06MenuItem("撤回", "Withdraw") {
                if let index = model.messages.firstIndex(where: { $0.id == bubble.id }) { model.messages[index].kind = .recalled }
                session.toast("已撤回", "Withdrawn")
            })
            items.append(L06MenuItem("删除", "Delete", destructive: true) {
                session.ask(CheinCopy(zh: "删除这条消息？", en: "Delete this message?"), message: CheinCopy(zh: "只会从你的设备上删除，对方仍能看到。", en: "This only deletes it from your device. The other person can still see it."), confirm: CheinCopy(zh: "删除", en: "Delete")) {
                    model.messages.removeAll { $0.id == bubble.id }
                    session.toast("已删除", "Deleted", haptic: .medium)
                }
            })
        } else {
            items.append(L06MenuItem("举报", "Report", destructive: true) { session.go("report") })
        }
        items.append(L06MenuItem("❤️", "❤️") { session.toast("已回应 ❤️", "Responded ❤️", haptic: .light) })
        session.showMenu(nil, items: items)
    }

    private func resend(_ bubble: L06Bubble) {
        session.showMenu(CheinCopy(zh: "这条消息没有发送成功", en: "This message wasn't sent"), items: [
            L06MenuItem("重新发送", "Resend") {
                if let index = model.messages.firstIndex(where: { $0.id == bubble.id }) {
                    model.messages[index].failed = false
                    model.messages[index].read = false
                }
                session.toast("已重新发送", "Resent")
            },
            L06MenuItem("删除", "Delete", destructive: true) {
                model.messages.removeAll { $0.id == bubble.id }
                session.toast("已删除", "Deleted", haptic: .medium)
            }
        ])
    }

    private func more() {
        if model.peer == "sys" || state == "system" {
            session.showMenu(CheinCopy(zh: "更多", en: "More"), items: [
                L06MenuItem("隐藏会话", "Hide chat", destructive: true) { hideChat() }
            ])
            return
        }
        if kind == .room {
            session.showMenu(CheinCopy(zh: "更多", en: "More"), items: [
                L06MenuItem("频道设置", "Channel settings") { session.go("channel-info", context: ["channel": model.roomID]) },
                L06MenuItem("举报", "Report", destructive: true) { session.go("report") },
                L06MenuItem(model.muted ? "恢复提醒" : "消息免打扰", model.muted ? "Restore reminders" : "Do not disturb") {
                    model.muted.toggle()
                    session.toast(model.muted ? "已开启免打扰" : "已关闭免打扰", model.muted ? "Do Not Disturb on" : "Do Not Disturb turned off", haptic: .selection)
                },
                L06MenuItem("查找聊天记录", "Search chat history") { sheet = .search }
            ])
            return
        }
        let person = L06People.name(model.peer)
        session.showMenu(CheinCopy(zh: "更多", en: "More"), items: [
            L06MenuItem("查看对方主页", "View their profile") { session.go("friend-profile", context: ["person": model.peer]) },
            L06MenuItem("查找聊天记录", "Search chat history") { sheet = .search },
            L06MenuItem(model.muted ? "恢复提醒" : "消息免打扰", model.muted ? "Restore reminders" : "Do not disturb") {
                model.muted.toggle()
                session.toast(model.muted ? "已开启免打扰" : "已关闭免打扰", model.muted ? "Do Not Disturb on" : "Do Not Disturb turned off", haptic: .selection)
            },
            L06MenuItem("举报这条消息", "Report this message", destructive: true) { session.go("report") },
            L06MenuItem("举报对方", "Report them", destructive: true) { session.go("report") },
            L06MenuItem(model.phase == "blocked" ? "解除拉黑" : "拉黑", model.phase == "blocked" ? "Unblock" : "Block", destructive: model.phase != "blocked") {
                if model.phase == "blocked" {
                    model.phase = "normal"
                    session.toast("已解除拉黑", "Unblocked")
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

    private func hideChat() {
        session.ask(CheinCopy(zh: "隐藏这个会话？", en: "Hide this chat?"), message: CheinCopy(zh: "有新消息时会重新出现在消息列表。", en: "It will reappear in your message list when there's a new message."), confirm: CheinCopy(zh: "隐藏", en: "Hide")) {
            session.toast("已隐藏会话", "Chat hidden")
            session.back()
        }
    }

    private func plus() {
        session.showMenu(CheinCopy(zh: "发送", en: "Send"), items: [
            L06MenuItem("图片", "Image") { sheet = .photos },
            L06MenuItem("拍摄", "Shoot") {
                session.toast("拍摄完成", "Shooting complete")
                model.append(kind: .image, text: CheinCopy(zh: "图片", en: "Image"), session: session)
            },
            L06MenuItem("位置", "Location") { sheet = .location },
            L06MenuItem("路线", "Route") { sheet = .routes },
            L06MenuItem("语音", "Voice") { model.voice = true }
        ])
    }

    private func loadEarlier() {
        if model.phase == "load-more" {
            model.loadFailed = true
            session.bump(.warning)
            return
        }
        model.messages.insert(contentsOf: L06ChatBox.earlier(), at: 0)
        model.noMore = true
        session.bump(.selection)
    }

    private func name(_ id: String) -> CheinCopy { id == "me" ? CheinCopy(zh: "我", en: "Me") : L06People.name(id) }

    @ViewBuilder
    private func sheetBody(_ item: L06ChatSheet) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            HStack {
                CheinGlassClose { sheet = nil }
                Spacer()
                L06Label(item.title, style: .title3, weight: .bold)
                Spacer()
                if item == .emoji {
                    CheinFormConfirm(isComplete: true, missing: "") { sheet = nil }
                } else {
                    Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
                }
            }
            switch item {
            case .search:
                searchList
            case .photos:
                photoGrid
            case .location:
                choiceList(L06Lists.places) { place in
                    sheet = nil
                    model.append(kind: .location, text: place.title, detail: place.detail, session: session)
                }
            case .routes:
                choiceList(L06Lists.topics) { topic in
                    sheet = nil
                    model.append(kind: .route, text: topic.title, detail: topic.detail, topicID: topic.id, session: session)
                }
            case .emoji:
                emojiGrid
            case .forward:
                forwardList
            case .mention:
                mentionList
            case .notice:
                L06Label(CheinCopy(zh: "群主·老陈 · 今天 17:40 发布", en: "Group owner · Lao Chen · posted today 17:40"), style: .footnote, color: CheinColor.textTertiary)
                L06Label(model.notice ?? CheinCopy(zh: "暂无公告", en: "No announcements yet"))
                CheinButton(CheinCopy(zh: "知道了", en: "Got it").text(lang), kind: .secondary) { sheet = nil }
            case .viewer:
                L06Label(CheinCopy(zh: "查看大图", en: "View photo"), style: .title3, weight: .bold)
                HStack {
                    CheinButton(CheinCopy(zh: "保存图片", en: "Save image").text(lang), kind: .secondary) { session.toast("已保存到相册", "Saved to Photos") }
                    CheinButton(CheinCopy(zh: "转发", en: "Repost").text(lang), kind: .secondary) { sheet = nil; session.openShare() }
                }
                CheinButton(CheinCopy(zh: "举报", en: "Report").text(lang), kind: .secondary) { sheet = nil; session.go("report") }
            }
            Spacer(minLength: 0)
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinColor.ground)
        .presentationDetents([.large])
    }

    private var searchList: some View {
        let found = model.messages.filter { $0.kind == .text }
        return Group {
            if found.isEmpty {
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
                model.append(kind: .image, text: CheinCopy(zh: "图片", en: "Image"), session: session)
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
        let emojis = Array("😀😂🥹😍😎🤔😮😢👍👏🙏🔥🎉❤️🌙📷🏃🗺️📍🍜")
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: CheinRadius.xs) {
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
        ScrollView {
            VStack(spacing: 0) {
                ForEach(L06People.friends, id: \.self) { id in
                    Button {
                        sheet = nil
                        session.toast("已转发给 \(L06People.name(id).zh)", "Reposted to \(L06People.name(id).en)")
                    } label: {
                        HStack {
                            L06Avatar(id: id)
                            L06Label(L06People.name(id))
                            Spacer()
                            L06Label(CheinCopy(zh: "私信", en: "Direct messages"), style: .footnote, color: CheinColor.textSecondary)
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
                            L06Avatar(id: id == "all" ? "hub" : id)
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
    case search, photos, location, routes, emoji, forward, mention, notice, viewer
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
        case .viewer: CheinCopy(zh: "查看大图", en: "View photo")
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
    @Published var typing = false
    @Published var noMore = false
    let kind: L06ChatView.Kind
    private var serial = 0
    private var replies: [CheinCopy] = []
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

    func sendDraft(_ session: L06Session) {
        let value = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else {
            session.bump(.warning)
            return
        }
        let copy = CheinCopy(zh: value, en: value)
        draft = ""
        send(text: copy, session: session)
    }

    func send(text: CheinCopy, session: L06Session) {
        append(kind: .text, text: text, session: session)
    }

    func sendVoice(_ session: L06Session) {
        append(kind: .voice, text: CheinCopy(zh: "语音", en: "Voice"), session: session, duration: 3)
        session.bump(.success)
    }

    func append(kind: L06Bubble.Kind, text: CheinCopy, detail: CheinCopy? = nil, topicID: String? = nil, session: L06Session, duration: Int = 0) {
        serial += 1
        let fail = phase == "failed" || phase == "offline"
        var bubble = L06Bubble(id: "local-\(serial)", author: "me", kind: kind, text: text, detail: detail, time: CheinCopy(zh: "刚刚", en: "Just now"), topicID: topicID, read: false, failed: fail, duration: duration)
        if let replyID {
            bubble.detail = messages.first { $0.id == replyID }?.text
            self.replyID = nil
        }
        messages.append(bubble)
        session.bump(fail ? .error : .success)
        if fail {
            session.toast(phase == "offline" ? "网络未连接，消息发送失败" : "发送失败，点红色图标重试", phase == "offline" ? "No connection; message failed to send" : "Couldn't send. Tap the red icon to retry.", haptic: .error)
            return
        }
        guard kind == .text, !replies.isEmpty, peer != "sys", phase != "blocked" else { return }
        let reply = replies[replyCursor % replies.count]
        replyCursor += 1
        serial += 1
        let who = kindAuthor()
        messages.append(L06Bubble(id: "reply-\(serial)", author: who, kind: .text, text: reply, time: CheinCopy(zh: "刚刚", en: "Just now"), read: false))
        for index in messages.indices where messages[index].author == "me" { messages[index].read = true }
    }

    private func kindAuthor() -> String {
        if kind == .room { return members.first { $0 != "me" } ?? "host" }
        return peer
    }

    static func earlier() -> [L06Bubble] {
        [
            L06Bubble(id: "old-1", author: "you", kind: .text, text: CheinCopy(zh: "（更早的消息）上次说的那家小笼包在哪儿？", en: "(Earlier) Where was that soup-dumpling place?"), time: CheinCopy(zh: "12月1日 10:20", en: "Dec 1 10:20")),
            L06Bubble(id: "old-2", author: "me", kind: .text, text: CheinCopy(zh: "豫园南翔，排队半小时起", en: "Nanxiang at Yu Garden. The line starts at half an hour."), read: true)
        ]
    }

    static func direct(_ id: String) -> [L06Bubble] {
        switch id {
        case "sys":
            return [
                L06Bubble(id: "sys-1", author: "sys", kind: .notice, text: CheinCopy(zh: "你报名的「外滩夜行」将于 12月12日 19:30 开始，请提前 15 分钟到老码头集合。", en: "Bund Night Walk, which you joined, starts Dec 12 at 19:30. Arrive at the Old Dock 15 minutes early."), time: CheinCopy(zh: "12月10日 18:20", en: "Dec 10 18:20")),
                L06Bubble(id: "sys-2", author: "sys", kind: .notice, text: CheinCopy(zh: "你举报的帖文「城市夜跑路线」已处理：内容已被隐藏。", en: "The post you reported, “city night-run route”, was handled. The content is now hidden."), time: CheinCopy(zh: "12月11日 09:12", en: "Dec 11 09:12")),
                L06Bubble(id: "sys-3", author: "sys", kind: .card, text: CheinCopy(zh: "报名成功", en: "You're in"), detail: CheinCopy(zh: "外滩夜行 · 12月12日 19:30 · 票已放进票夹", en: "Bund Night Walk · Dec 12 19:30 · Ticket added to your wallet"), time: CheinCopy(zh: "12月11日 10:02", en: "Dec 11 10:02"), topicID: "ticket-wallet")
            ]
        case "lin":
            return [
                L06Bubble(id: "lin-1", author: "lin", kind: .text, text: CheinCopy(zh: "今天沿着街区找到了一处新的城市细节。", en: "Found a new city detail along the neighborhood today."), time: CheinCopy(zh: "昨天 18:30", en: "Yesterday 18:30")),
                L06Bubble(id: "lin-2", author: "me", kind: .image, text: CheinCopy(zh: "图片", en: "Image"), read: true),
                L06Bubble(id: "lin-3", author: "lin", kind: .text, text: CheinCopy(zh: "这个角度绝了", en: "This angle is perfect"))
            ]
        case "hub":
            return [
                L06Bubble(id: "hub-1", author: "hub", kind: .text, text: CheinCopy(zh: "新的城市主题「高温末日逃生」上线了，来试试吧！", en: "The new city theme “Heatwave Escape” is live. Come try it."), time: CheinCopy(zh: "周一 12:00", en: "Monday 12:00")),
                L06Bubble(id: "hub-2", author: "hub", kind: .route, text: CheinCopy(zh: "高温末日逃生", en: "Heatwave Escape"), detail: CheinCopy(zh: "6.0 km · 7 个点", en: "6.0 km · 7 stops"), topicID: "t3")
            ]
        case "bei":
            return [
                L06Bubble(id: "bei-1", author: "bei", kind: .text, text: CheinCopy(zh: "杭州有类似的路线吗？", en: "Is there a similar route in Hangzhou?"), time: CheinCopy(zh: "12月8日 09:00", en: "Dec 8 09:00")),
                L06Bubble(id: "bei-2", author: "bei", kind: .voice, text: CheinCopy(zh: "语音", en: "Voice"), duration: 6, unplayed: true)
            ]
        default:
            return [
                L06Bubble(id: "you-1", author: "you", kind: .text, text: CheinCopy(zh: "周六的苏州河胶片计划你去吗？", en: "Are you coming to Saturday's Suzhou Creek Film Project?"), time: CheinCopy(zh: "昨天 20:11", en: "Yesterday 20:11")),
                L06Bubble(id: "you-2", author: "me", kind: .text, text: CheinCopy(zh: "去！第二站我想换个机位。", en: "Yes! I want a different angle for the second stop."), read: true),
                L06Bubble(id: "you-3", author: "you", kind: .route, text: CheinCopy(zh: "苏州河胶片计划", en: "Suzhou Creek Film Project"), detail: CheinCopy(zh: "5.5 km · 5 个点", en: "5.5 km · 5 stops"), topicID: "t2"),
                L06Bubble(id: "you-4", author: "you", kind: .text, text: CheinCopy(zh: "这是路线，四个镜头点都标好了", en: "Here's the route. All four shot spots are marked."), time: CheinCopy(zh: "21:04", en: "21:04")),
                L06Bubble(id: "you-5", author: "you", kind: .location, text: CheinCopy(zh: "四行仓库", en: "Four Banks Warehouse"), detail: CheinCopy(zh: "上海市静安区光复路 1 号", en: "1 Guangfu Road, Jing'an, Shanghai"))
            ]
        }
    }

    static func roomMessages(_ id: String) -> [L06Bubble] {
        switch id {
        case "c2":
            return [
                L06Bubble(id: "c2-1", author: "you", kind: .text, text: CheinCopy(zh: "第二站的照片已上传", en: "Photos from the second stop are up."), time: CheinCopy(zh: "昨天 16:40", en: "Yesterday 16:40")),
                L06Bubble(id: "c2-2", author: "you", kind: .image, text: CheinCopy(zh: "图片", en: "Image"))
            ]
        case "c3":
            return [
                L06Bubble(id: "c3-1", author: "host", kind: .card, text: CheinCopy(zh: "活动通知：线索更新", en: "Event notice: clue updated"), detail: CheinCopy(zh: "第 3 条线索已解锁 · 前往豫园寻找第 3 棵圣诞树", en: "Clue 3 is unlocked. Find the third Christmas tree at Yu Garden."), time: CheinCopy(zh: "周一 20:00", en: "Monday 20:00"), topicID: "topic-detail")
            ]
        case "c4":
            return [
                L06Bubble(id: "c4-1", author: "hub", kind: .text, text: CheinCopy(zh: "新的城市主题上线了", en: "A new city theme is live."), time: CheinCopy(zh: "12月8日 12:00", en: "Dec 8 12:00")),
                L06Bubble(id: "c4-2", author: "hub", kind: .route, text: CheinCopy(zh: "高温末日逃生", en: "Heatwave Escape"), topicID: "t3")
            ]
        default:
            return [
                L06Bubble(id: "c1-1", author: "host", kind: .text, text: CheinCopy(zh: "各位今晚的外滩夜行照常，天气不错", en: "Tonight's Bund Night Walk is on. The weather looks good."), time: CheinCopy(zh: "今天 18:02", en: "Today 18:02")),
                L06Bubble(id: "c1-2", author: "lin", kind: .text, text: CheinCopy(zh: "收到，我带两位朋友", en: "Got it. I'm bringing two friends.")),
                L06Bubble(id: "c1-3", author: "host", kind: .location, text: CheinCopy(zh: "老码头", en: "Old Dock"), detail: CheinCopy(zh: "上海市黄浦区中山南路 505 号", en: "505 Zhongshan South Road, Huangpu, Shanghai")),
                L06Bubble(id: "c1-4", author: "you", kind: .image, text: CheinCopy(zh: "图片", en: "Image")),
                L06Bubble(id: "c1-5", author: "host", kind: .text, text: CheinCopy(zh: "今晚 19:30 老码头集合 @探索者 记得带上次的通关卡", en: "Meet at the Old Dock tonight at 19:30. @Explorer bring last time's pass."), time: CheinCopy(zh: "21:04", en: "21:04"))
            ]
        }
    }

    static func replies(for id: String) -> [CheinCopy] {
        switch id {
        case "you":
            return [CheinCopy(zh: "好呀，那我们 14:00 在四行仓库门口见", en: "Great — let's meet at the Four Banks Warehouse entrance at 14:00"), CheinCopy(zh: "记得带一卷 400 度的胶卷", en: "Bring a roll of 400 film")]
        case "lin":
            return [CheinCopy(zh: "下次一起去走走？", en: "Want to walk it together next time?")]
        case "c1":
            return [CheinCopy(zh: "好的，到了在群里报个到", en: "Okay, check in here when you arrive"), CheinCopy(zh: "我已经在路上了", en: "I'm already on the way")]
        default:
            return [CheinCopy(zh: "收到", en: "Got it")]
        }
    }

    struct Room {
        let name: CheinCopy
        let notice: CheinCopy?
        let members: [String]
        let readonly: Bool
    }

    static func room(_ id: String) -> Room {
        switch id {
        case "c2":
            return Room(name: CheinCopy(zh: "苏州河摄影社", en: "Suzhou Creek Photo Club"), notice: nil, members: ["me", "you", "lin", "mo"], readonly: false)
        case "c3":
            return Room(name: CheinCopy(zh: "圣诞颂歌 · 城市夜游", en: "Christmas Carol · City Night"), notice: CheinCopy(zh: "活动线索每晚 20:00 更新。", en: "Clues update every night at 20:00."), members: ["host", "you", "mo", "me"], readonly: false)
        case "c4":
            return Room(name: CheinCopy(zh: "城瘾官方", en: "Chein Official"), notice: nil, members: ["hub", "me"], readonly: true)
        default:
            return Room(name: CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club"), notice: CheinCopy(zh: "今晚 19:30 老码头集合，迟到 10 分钟以上视为自动放弃。请带好身份证与充电宝。", en: "Meet at the Old Dock tonight at 19:30. More than 10 minutes late counts as a no-show. Bring your ID and a power bank."), members: ["host", "you", "lin", "bei", "mo", "me"], readonly: false)
        }
    }
}
