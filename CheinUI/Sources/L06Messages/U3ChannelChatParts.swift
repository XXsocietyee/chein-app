import SwiftUI
import CheinDesign
import CheinRoute
import CheinAssets

// MARK: - Faces

/// A person's picture; a person without a photo is a grey circle with a white letter (no coloured letter discs).
struct U3ChannelChatFace: View {
    let id: String
    var size: CGFloat = 30

    var body: some View {
        Group {
            if let url = U3ChatLiveNames.picture(id) {
                // A live person's picture through the kit's pipeline (cached, downsampled); the letter until it loads
                // and when it fails.
                CheinAsyncImage(url: url) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    letter
                }
            } else if let path = U3ChannelChatFace.picture(id) {
                CheinPicture(path)
            } else {
                letter
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .accessibilityHidden(true)
    }

    private var letter: some View {
        ZStack {
            Circle().fill(CheinColor.raised)
            Text(U3ChatLiveNames.letter(id) ?? L06People.letter(id))
                .font(.chein(size >= 40 ? .subhead : .footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
        }
    }

    /// The drawing's sample faces (m1 林野, m2 阿柚, m3 老陈/老周); everyone else keeps the lane's own picture or a letter.
    static func picture(_ id: String) -> String? {
        #if DEBUG
        switch id {
        case "lin": return "member/memoji-1.webp"
        case "you": return "member/memoji-2.webp"
        case "host": return "member/memoji-3.webp"
        default: break
        }
        #endif
        return L06People.picture(id)
    }
}

// MARK: - Pinned message

struct U3ChannelChatPinnedBar: View {
    let title: String
    let by: String
    let action: String?
    let onOpen: () -> Void
    let onAction: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "pin")
                .foregroundStyle(CheinColor.textPrimary)
                .accessibilityHidden(true)
            Button(action: onOpen) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(title)
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .lineLimit(2)
                    Text(by)
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textSecondary)
                }
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(title + "，" + by)
            if let action {
                Button(action, action: onAction)
                    .buttonStyle(CheinButtonStyle(.secondary))
            }
        }
        .padding(.leading, CheinSpace.side)
        .padding(.trailing, 8)
        .padding(.vertical, 4)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

// MARK: - Loading

struct U3ChannelChatSkeleton: View {
    private let rows: [(Bool, CGFloat)] = [(false, 0.62), (false, 0.48), (true, 0.54), (false, 0.7), (true, 0.4), (false, 0.58)]

    var body: some View {
        VStack(spacing: 8) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack {
                    if row.0 { Spacer(minLength: 0) }
                    Text(String(repeating: "消", count: Int(row.1 * 20)))
                        .font(.chein(.body))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(CheinColor.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    if !row.0 { Spacer(minLength: 0) }
                }
            }
            Spacer(minLength: 0)
        }
        .redacted(reason: .placeholder)
        .padding(.horizontal, 12)
        .padding(.top, CheinSpace.side)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("正在加载")
    }
}

// MARK: - Row

struct U3ChannelChatRowActions {
    var canPin: Bool
    var pinned: Bool
    var canEdit: Bool
    var canRecall: Bool
    var reply: () -> Void
    var copy: () -> Void
    var pin: () -> Void
    var edit: () -> Void
    var recall: () -> Void
    var report: () -> Void
    var openFailed: () -> Void
    var vote: (Int) -> Void
    var openProfile: () -> Void
    var open: () -> Void
    var jump: (String) -> Void
    var reEdit: () -> Void
    /// 结束投票 (creator only; asks first).
    var closePoll: () -> Void = {}
    /// A tap on a picture: `chat-photos` once it exists, the lane's viewer until then.
    var openPhoto: () -> Void = {}
    /// 导航过去 on a place card.
    var navigate: () -> Void = {}
    /// 回复 in the menu (a live chat's send call has no reply field).
    var canReply = true
    /// 举报 in the menu.
    var canReport = true
    /// A live message the server has not answered for: it may still arrive.
    var unconfirmed = false
}

/// The long-press menu of both chats (system context menu; destructive in its own last section).
struct U3ChannelChatMenu: View {
    @Environment(\.cheinLang) private var lang
    let item: U3ChannelChatItem
    let mine: Bool
    let queued: Bool
    let actions: U3ChannelChatRowActions

    private func t(_ copy: CheinCopy) -> String { copy.text(lang) }

    var body: some View {
        if !queued {
            Section {
                if actions.canReply {
                    Button { actions.reply() } label: { Label(t(CheinCopy(zh: "回复", en: "Reply")), systemImage: "arrowshape.turn.up.left") }
                }
                if case .bubble(let bubble) = item, [.text, .location, .notice].contains(bubble.kind) {
                    Button { actions.copy() } label: { Label(t(CheinCopy(zh: "复制", en: "Copy")), systemImage: "doc.on.doc") }
                }
                if actions.canPin {
                    Button { actions.pin() } label: { Label(t(actions.pinned ? CheinCopy(zh: "取消置顶", en: "Unpin") : CheinCopy(zh: "置顶", en: "Pin")), systemImage: actions.pinned ? "pin.slash" : "pin") }
                }
                if mine, actions.canEdit, case .bubble(let bubble) = item, bubble.kind == .text, !bubble.sending, !bubble.failed {
                    Button { actions.edit() } label: { Label(t(CheinCopy(zh: "编辑", en: "Edit")), systemImage: "pencil") }
                }
                if mine, case .poll(let poll) = item, !poll.isClosed() {
                    Button { actions.closePoll() } label: { Label(t(CheinCopy(zh: "结束投票", en: "End poll")), systemImage: "stop.circle") }
                }
            }
            Section {
                if mine {
                    if actions.canRecall, case .bubble(let bubble) = item, !bubble.failed {
                        Button(role: .destructive) { actions.recall() } label: { Label(t(CheinCopy(zh: "撤回", en: "Unsend")), systemImage: "arrow.uturn.backward") }
                    }
                } else if item.author != "sys", actions.canReport {
                    Button(role: .destructive) { actions.report() } label: { Label(t(CheinCopy(zh: "举报", en: "Report")), systemImage: "flag") }
                }
            }
        }
    }
}

/// After a jump: the bubble brightens for 0.6 s; with Reduce Motion it gets a 1 s outline instead.
struct U3ChannelChatFlash: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let on: Bool
    let radius: CGFloat

    func body(content: Content) -> some View {
        content
            .brightness(on && !reduceMotion ? 0.25 : 0)
            .overlay {
                if on, reduceMotion {
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .strokeBorder(CheinColor.textPrimary, lineWidth: 2)
                        .padding(-3)
                        .accessibilityHidden(true)
                }
            }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.3), value: on)
    }
}

struct U3ChannelChatRow: View {
    enum Face { case picture, space, none }

    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var faceSize: CGFloat = 30
    @ScaledMetric(relativeTo: .body) private var cardWidth: CGFloat = 277

    let item: U3ChannelChatItem
    let mine: Bool
    let group: Bool
    let name: String?
    let face: Face
    let tail: Bool
    let edited: Bool
    let flashing: Bool
    let queued: Bool
    let quote: (String, String, String)?
    let actions: U3ChannelChatRowActions
    var photo: U3ChannelChatPhotoState? = nil

    private func t(_ copy: CheinCopy) -> String { copy.text(lang) }

    var body: some View {
        if case .bubble(let bubble) = item, bubble.kind == .system || bubble.kind == .recalled {
            centredLine(bubble)
        } else {
            HStack(alignment: .bottom, spacing: 8) {
                if mine { Spacer(minLength: 40) }
                switch face {
                case .picture:
                    Button(action: actions.openProfile) { U3ChannelChatFace(id: item.author, size: faceSize) }
                        .buttonStyle(.plain)
                        .accessibilityLabel(name ?? t(U3ChannelChatNames.display(item.author)))
                case .space:
                    Color.clear.frame(width: faceSize, height: 1).accessibilityHidden(true)
                case .none:
                    EmptyView()
                }
                if mine, case .bubble(let bubble) = item, bubble.failed {
                    Button(action: actions.openFailed) {
                        // Not confirmed is not a failure: a grey question mark until the receipt is read.
                        Image(systemName: actions.unconfirmed ? "questionmark.circle.fill" : "exclamationmark.circle.fill")
                            .font(.chein(.title3))
                            .foregroundStyle(actions.unconfirmed ? CheinColor.textSecondary : CheinColor.destructive)
                            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(t(actions.unconfirmed ? CheinCopy(zh: "还没确认是否发出，轻点再查一次", en: "Not confirmed yet. Tap to check again") : CheinCopy(zh: "没有发出，轻点重新发送", en: "Not sent. Tap to send again")))
                }
                message
                    .modifier(U3ChannelChatFlash(on: flashing, radius: 18))
                    .contextMenu { U3ChannelChatMenu(item: item, mine: mine, queued: queued, actions: actions) } preview: { message.padding(8).background(CheinColor.ground) }
                if !mine { Spacer(minLength: 40) }
            }
        }
    }

    // MARK: Message body

    @ViewBuilder
    private var message: some View {
        switch item {
        case .poll(let poll):
            U3ChannelChatPollView(poll: poll, name: name, mine: mine, vote: actions.vote)
                .frame(maxWidth: cardWidth + 33)
        case .card(let card):
            VStack(alignment: .leading, spacing: 3) {
                nameTag
                U3ChannelChatShareCardView(card: card, width: cardWidth, open: actions.open)
            }
        case .queued(_, let text):
            textBubble(text: t(text), quote: nil, status: .queued, time: nil)
        case .bubble(let bubble):
            switch bubble.kind {
            case .location, .route:
                VStack(alignment: .leading, spacing: 3) {
                    nameTag
                    U3ChannelChatCard(bubble: bubble, tail: tail, mine: mine, width: cardWidth, open: actions.open)
                }
            case .image:
                VStack(alignment: .leading, spacing: 3) {
                    nameTag
                    if let photo, photo != .sending || mine {
                        U3ChannelChatPhotoStateView(state: photo, path: bubble.src ?? "fe-night.jpg", mine: mine)
                    } else {
                        Button(action: actions.openPhoto) {
                            U3ChatLivePhoto(path: bubble.src ?? "fe-night.jpg")
                                .frame(width: cardWidth, height: cardWidth * 0.75)
                                .clipShape(U3ChannelChatShape(mine: mine, tail: tail))
                                .overlay(alignment: .bottomTrailing) { statusMark(bubble).padding(8) }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(t(CheinCopy(zh: "图片", en: "Photo")))
                        .accessibilityHint(t(CheinCopy(zh: "看大图", en: "Opens the photo")))
                    }
                }
            case .card:
                Button(action: actions.open) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(t(bubble.text)).font(.chein(.body, weight: .semibold))
                        if let detail = bubble.detail { Text(t(detail)).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary) }
                        Text(t(CheinCopy(zh: "查看详情", en: "View details")))
                            .font(.chein(.footnote, weight: .semibold))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(CheinColor.raised, in: Capsule())
                    }
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(14)
                    .frame(maxWidth: cardWidth + 23, alignment: .leading)
                    .background(CheinColor.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                .buttonStyle(.plain)
            case .invite:
                if let invite = bubble.invite {
                    L06TeamInviteMessage(invite: invite, onJoin: { .joined }, onDecline: {}, onProfile: actions.openProfile, onReport: actions.report)
                        .frame(maxWidth: cardWidth)
                }
            case .voice:
                textBubble(text: t(CheinCopy(zh: "[语音] \(bubble.duration)″", en: "[Voice] \(bubble.duration)″")), quote: nil, status: status(bubble), time: bubble.time)
            default:
                textBubble(text: t(bubble.text), quote: quote, status: status(bubble), time: nil)
            }
        }
    }

    @ViewBuilder
    private var nameTag: some View {
        if let name {
            Text(name)
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                .padding(.leading, 12)
        }
    }

    /// No 已读: the server does not say who has read a message.
    enum Status { case none, sending, queued, sent }

    private func status(_ bubble: L06Bubble) -> Status {
        guard mine else { return .none }
        if bubble.sending { return .sending }
        if bubble.failed { return .none }
        return .sent
    }

    @ViewBuilder
    private func statusMark(_ bubble: L06Bubble) -> some View {
        let s = status(bubble)
        if s != .none {
            Image(systemName: s == .sending ? "circle.dashed" : "checkmark")
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textPrimary)
                .padding(4)
                .background(.ultraThinMaterial, in: Capsule())
        }
    }

    /// Time and sending state live inside the bubble, after the last line.
    private func textBubble(text: String, quote: (String, String, String)?, status: Status, time: CheinCopy?) -> some View {
        let ink = mine ? CheinColor.primaryText : CheinColor.textPrimary
        let meta = mine ? CheinColor.primaryText.opacity(0.55) : CheinColor.textSecondary
        var suffix = Text("")
        if edited { suffix = suffix + Text(t(CheinCopy(zh: "  已编辑", en: "  edited"))) }
        switch status {
        case .sending, .queued: suffix = suffix + Text("  ") + Text(Image(systemName: "circle.dashed"))
        case .sent: suffix = suffix + Text("  ") + Text(Image(systemName: "checkmark"))
        case .none: break
        }
        return VStack(alignment: .leading, spacing: 2) {
            nameTagInside
            if let quote {
                Button { actions.jump(quote.0) } label: {
                    HStack(spacing: 6) {
                        Rectangle().fill(meta).frame(width: 2)
                        (Text(quote.1).fontWeight(.semibold) + Text(" " + quote.2))
                            .font(.chein(.footnote))
                            .lineLimit(2)
                    }
                    .padding(.vertical, 3)
                    .padding(.trailing, 8)
                    .background(meta.opacity(0.12), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(t(CheinCopy(zh: "回复 ", en: "Reply to ")) + quote.1 + "：" + quote.2)
            }
            (Text(text).foregroundColor(ink) + suffix.font(.chein(.caption)).foregroundColor(meta))
                .font(.chein(.body))
        }
        .padding(.horizontal, 12)
        .padding(.top, 7)
        .padding(.bottom, 8)
        .background(mine ? CheinColor.primaryFill : CheinColor.surface, in: U3ChannelChatShape(mine: mine, tail: tail))
        .accessibilityElement(children: .combine)
        .accessibilityHint(status == .sending || status == .queued ? t(CheinCopy(zh: "正在发送", en: "Sending")) : "")
    }

    @ViewBuilder
    private var nameTagInside: some View {
        if let name {
            Text(name)
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
        }
    }

    private func centredLine(_ bubble: L06Bubble) -> some View {
        HStack(spacing: 6) {
            if bubble.kind == .recalled {
                Text(t(bubble.author == "me" ? CheinCopy(zh: "你撤回了一条消息", en: "You unsent a message") : CheinCopy(zh: U3ChannelChatNames.display(bubble.author).zh + "撤回了一条消息", en: U3ChannelChatNames.display(bubble.author).en + " unsent a message")))
                if bubble.author == "me" {
                    Button(t(CheinCopy(zh: "重新编辑", en: "Edit again")), action: actions.reEdit)
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                }
            } else {
                Text(t(bubble.text))
            }
        }
        .font(.chein(.footnote))
        .foregroundStyle(CheinColor.textSecondary)
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
    }
}

/// 18 pt corners; the last bubble of a run has a 6 pt corner on the sender's side.
struct U3ChannelChatShape: Shape {
    let mine: Bool
    let tail: Bool

    func path(in rect: CGRect) -> Path {
        let small: CGFloat = tail ? 6 : 18
        return UnevenRoundedRectangle(
            topLeadingRadius: 18,
            bottomLeadingRadius: mine ? 18 : small,
            bottomTrailingRadius: mine ? small : 18,
            topTrailingRadius: 18,
            style: .continuous
        ).path(in: rect)
    }
}

// MARK: - Place / route card

struct U3ChannelChatCard: View {
    @Environment(\.cheinLang) private var lang
    let bubble: L06Bubble
    let tail: Bool
    let mine: Bool
    let width: CGFloat
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            VStack(alignment: .leading, spacing: 0) {
                ZStack {
                    if bubble.kind == .location {
                        CheinPicture("gameplay/map-9914601-dark.jpg")
                            .grayscale(1)
                            .brightness(0.15)
                        Circle()
                            .strokeBorder(CheinColor.textPrimary, lineWidth: 2)
                            .background(Circle().fill(CheinColor.ground).padding(2))
                            .overlay(Circle().fill(CheinColor.textPrimary).padding(6))
                            .frame(width: 22, height: 22)
                            .accessibilityHidden(true)
                    } else {
                        U3ChatLivePhoto(path: U3ChatLive.cover(bubble))
                    }
                }
                .frame(width: width, height: width * 0.47)
                .clipped()
                HStack(spacing: 8) {
                    if bubble.kind == .route { Image(systemName: "point.topleft.down.to.point.bottomright.curvepath").accessibilityHidden(true) }
                    VStack(alignment: .leading, spacing: 0) {
                        Text(bubble.text.text(lang)).font(.chein(.subhead, weight: .semibold))
                        if let detail = bubble.detail {
                            Text(detail.text(lang)).font(.chein(.caption)).foregroundStyle(CheinColor.textSecondary)
                        }
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textTertiary)
                        .accessibilityHidden(true)
                }
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .frame(width: width, alignment: .leading)
            }
            .background(CheinColor.surface)
            .clipShape(U3ChannelChatShape(mine: mine, tail: tail))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel((bubble.kind == .location ? "位置：" : "路线：") + bubble.text.text(lang) + (bubble.detail.map { "，" + $0.text(lang) } ?? ""))
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - Poll

struct U3ChannelChatPollView: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let poll: U3ChannelChatPoll
    let name: String?
    let mine: Bool
    let vote: (Int) -> Void

    private var closed: Bool { poll.isClosed() }
    private var voted: Bool { poll.mine != nil || closed }
    /// While open: my choice is white. Closed: the top option is white and the rest grey.
    private func lit(_ index: Int) -> Bool { closed ? poll.leaders.contains(index) : poll.mine == index }

    private var footer: String? {
        let count = lang == .en ? "\(poll.total) votes" : "\(poll.total) 人投票"
        if closed { return (lang == .en ? "Closed · " : "已截止 · ") + count }
        let until = poll.deadline.map { (deadline: Date) -> String in
            let style: Date.FormatStyle = Calendar.current.isDateInToday(deadline) ? .dateTime.hour().minute() : .dateTime.month().day().hour().minute()
            let time = deadline.formatted(style)
            return lang == .en ? "Closes \(time)" : "\(time) 截止"
        }
        let parts = [voted ? count : nil, until].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let name {
                Text(name + (lang == .en ? " · Poll" : " · 投票"))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
            }
            Text(poll.question.text(lang))
                .font(.chein(.body, weight: .semibold))
                .padding(.bottom, 2)
            ForEach(Array(poll.options.enumerated()), id: \.element.id) { index, option in
                Button { vote(index) } label: {
                    HStack {
                        Text(option.title.text(lang)).font(.chein(.subhead))
                        Spacer(minLength: 8)
                        Text(verbatim: "\(option.votes)")
                            .font(.chein(.subhead))
                            .monospacedDigit()
                            .contentTransition(.numericText())
                            .opacity(voted ? 1 : 0)
                            .animation(.easeOut(duration: 0.3).delay(0.2), value: voted)
                    }
                    .foregroundStyle(lit(index) ? CheinColor.primaryText : CheinColor.textPrimary)
                    .padding(.horizontal, 12)
                    .frame(minHeight: CheinHit.minimum - 8)
                    .background(alignment: .leading) {
                        ZStack(alignment: .leading) {
                            RoundedRectangle(cornerRadius: 12, style: .continuous).fill(CheinColor.raised)
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(lit(index) ? CheinColor.primaryFill : CheinColor.strong)
                                .scaleEffect(x: voted ? max(poll.share(index), 0.001) : 0.001, y: 1, anchor: .leading)
                                .animation(reduceMotion ? nil : .smooth(duration: 0.7), value: poll.options)
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                // Voting is off once closed; not `.disabled`, so the white top option keeps its colour.
                .allowsHitTesting(!closed)
                .accessibilityRemoveTraits(closed ? .isButton : [])
                .accessibilityLabel(option.title.text(lang))
                .accessibilityValue(voted ? (lang == .en ? "\(option.votes) votes" : "\(option.votes) 票") : "")
                .accessibilityAddTraits(poll.mine == index ? .isSelected : [])
            }
            if let footer {
                Text(footer)
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
                    .padding(.top, 2)
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 7)
        .padding(.bottom, 10)
        .background(CheinColor.surface, in: U3ChannelChatShape(mine: mine, tail: true))
    }
}

// MARK: - Bottom bar

/// The field replaced by one line (read-only, banned, blocked).
struct U3ChannelChatLine: View {
    let text: String
    var action: String?
    var onAction: (() -> Void)?

    init(text: String, action: String? = nil, onAction: (() -> Void)? = nil) {
        self.text = text
        self.action = action
        self.onAction = onAction
    }

    var body: some View {
        HStack(spacing: 10) {
            Text(text)
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .multilineTextAlignment(.center)
            if let action, let onAction {
                Button(action, action: onAction)
                    .buttonStyle(CheinButtonStyle(.text))
                    .frame(minHeight: CheinHit.minimum)
            }
        }
        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(CheinColor.ground)
        .accessibilityElement(children: .combine)
    }
}

struct U3ChannelChatComposer: View {
    @Environment(\.cheinLang) private var lang
    @Binding var draft: String
    var focused: FocusState<Bool>.Binding
    let barTitle: (String, String)?
    let isGroup: Bool
    let slowLeft: Int
    /// nil: no ＋ (nothing it could send here).
    let onPlus: (() -> Void)?
    let onSend: () -> Void
    let onCancelBar: () -> Void
    let onMention: () -> Void
    /// What ＋ offers, for VoiceOver, when it is not the full set.
    var plusLabel: String? = nil

    var body: some View {
        VStack(spacing: 8) {
            if let barTitle {
                HStack(spacing: 10) {
                    Image(systemName: "arrowshape.turn.up.left").accessibilityHidden(true)
                    (Text(barTitle.0).fontWeight(.semibold).foregroundColor(CheinColor.textPrimary) + Text("  " + barTitle.1).foregroundColor(CheinColor.textSecondary))
                        .font(.chein(.footnote))
                        .lineLimit(2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    // native-ok: cancels the reply / edit draft inside the composer; it does not close a sheet
                    Button(action: onCancelBar) { Image(systemName: "xmark").frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum) }
                        .buttonStyle(.plain)
                        .accessibilityLabel(lang == .en ? "Cancel" : "取消")
                }
                .padding(.leading, 14)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
            HStack(alignment: .bottom, spacing: 8) {
                if let onPlus {
                    CheinRoundButton(systemName: "plus", label: plusLabel ?? (lang == .en ? (isGroup ? "Send a photo, place, route or poll" : "Send a photo, place or route") : (isGroup ? "发送图片、位置、路线或投票" : "发送图片、位置或路线")), action: onPlus)
                }
                HStack(alignment: .bottom, spacing: 8) {
                    TextField(lang == .en ? "Message…" : "发消息…", text: $draft, axis: .vertical)
                        .font(.chein(.body))
                        .lineLimit(1...6)
                        .focused(focused)
                        .submitLabel(.send)
                        .onSubmit(onSend)
                        .padding(.vertical, 6)
                        .onChange(of: draft) { old, new in
                            if new.count == old.count + 1, new.hasSuffix("@") { onMention() }
                        }
                    Button(action: onSend) {
                        Group {
                            if slowLeft > 0 {
                                Text(verbatim: String(format: "%d:%02d", slowLeft / 60, slowLeft % 60))
                                    .font(.chein(.footnote, weight: .semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(CheinColor.textPrimary)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(CheinColor.strong, in: Capsule())
                            } else {
                                Image(systemName: "arrow.up")
                                    .font(.chein(.subhead, weight: .semibold))
                                    .foregroundStyle(CheinColor.primaryText)
                                    .frame(width: 32, height: 32)
                                    .background(CheinColor.primaryFill, in: Circle())
                            }
                        }
                        .frame(minWidth: CheinHit.minimum - 8, minHeight: CheinHit.minimum - 8)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(slowLeft > 0 ? (lang == .en ? "Slow mode, \(slowLeft) s left" : "慢速模式，\(slowLeft) 秒后可以发送") : (lang == .en ? "Send" : "发送"))
                }
                .padding(.leading, CheinSpace.side)
                .padding(.trailing, 6)
                .padding(.vertical, 4)
                .frame(minHeight: CheinHit.minimum)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            }
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
        .padding(.top, 6)
    }
}

// MARK: - Sheets (发送 and what it opens)

struct U3ChannelChatSheetBody: View {
    enum Choice {
        case open(U3ChannelChatSheet)
        case photo(String)
        case place(L06Named)
        case route(L06Named)
        case poll(CheinCopy, [CheinCopy], Date?)
        case jump(String)
        case mention(String)
    }

    @EnvironmentObject private var session: L06Session
    @Environment(\.cheinLang) private var lang
    let which: U3ChannelChatSheet
    let isGroup: Bool
    let members: [String]
    let admin: Bool
    /// 查找聊天记录: the text messages of this chat.
    var searchable: [U3ChannelChatSearchRow] = []
    let close: () -> Void
    let choose: (Choice) -> Void
    /// The ＋ tiles to show; nil = all (samples). A live chat passes what the engine can send here.
    var offers: Set<U3ChannelChatSheet>? = nil
    /// A live chat's route rows (the same topic read as the old screen); nil = the sample list.
    var routes: (@MainActor (_ keyword: String, _ page: Int) async -> U3ChatLiveRoutePage?)? = nil

    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var query = ""
    @State private var question = ""
    @State private var options: [String] = ["", ""]
    @State private var deadline: U3ChannelChatPollDeadline = .none
    @State private var customDate = Date.now.addingTimeInterval(2 * 3600)
    @FocusState private var focusedOption: Int?

    private func t(_ zh: String, _ en: String) -> String { lang == .en ? en : zh }

    var body: some View {
        CheinNavigationRoot {
            sheetContent
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(t("取消", "Cancel"), action: close)
                    }
                    if which == .poll {
                        ToolbarItem(placement: .confirmationAction) {
                            Button(t("发送", "Send"), action: sendPoll)
                                .disabled(!pollReady)
                        }
                    }
                }
        }
        .cheinPresentation(which == .send ? .medium : .tall)
    }

    private var title: String {
        switch which {
        case .send: t("发送", "Send")
        case .photos: t("图片", "Photo")
        case .places: t("位置", "Location")
        case .routes: t("路线", "Route")
        case .poll: t("投票", "Poll")
        case .mention: t("提醒谁", "Mention")
        case .search: t("查找聊天记录", "Search chat")
        }
    }

    @ViewBuilder
    private var sheetContent: some View {
        switch which {
        case .send:
            let tiles: [(U3ChannelChatSheet, String, String)] = [(.photos, "photo", t("图片", "Photo")), (.places, "mappin.and.ellipse", t("位置", "Location")), (.routes, "point.topleft.down.to.point.bottomright.curvepath", t("路线", "Route"))] + (isGroup ? [(.poll, "chart.bar", t("投票", "Poll"))] : [])
            let shown = tiles.filter { offers?.contains($0.0) ?? true }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: max(1, shown.count)), spacing: 10) {
                ForEach(shown, id: \.0) { tile in
                    Button { choose(.open(tile.0)) } label: {
                        VStack(spacing: 8) {
                            Image(systemName: tile.1).font(.chein(.title2))
                            Text(tile.2).font(.chein(.subhead))
                        }
                        .frame(maxWidth: .infinity, minHeight: 86)
                        .foregroundStyle(CheinColor.textPrimary)
                        .background(CheinColor.raised, in: RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(CheinSpace.side)
            Spacer(minLength: 0)
        case .photos:
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 3), spacing: 4) {
                    ForEach(L06ChatPhoto.picks, id: \.self) { path in
                        Button { choose(.photo(path)) } label: {
                            L06ChatPhoto(path: path)
                                .aspectRatio(1, contentMode: .fill)
                                .clipShape(RoundedRectangle(cornerRadius: CheinRadius.xs, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(t("发送这张图片", "Send this photo"))
                    }
                }
                .padding(.horizontal, 12)
            }
        case .routes where routes != nil:
            if let routes {
                U3ChatLiveRouteList(load: routes) { route in
                    choose(.route(L06Named(id: String(route.topicID), title: CheinCopy(zh: route.title, en: route.title),
                                           detail: CheinCopy(zh: route.detail, en: route.detail))))
                }
            }
        case .places, .routes:
            let rows = (which == .places ? L06Lists.places : L06Lists.topics).filter { query.isEmpty || $0.title.text(lang).localizedCaseInsensitiveContains(query) }
            List(rows) { row in
                Button { choose(which == .places ? .place(row) : .route(row)) } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(row.title.text(lang)).font(.chein(.body))
                        Text(row.detail.text(lang)).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                    }
                    .frame(minHeight: CheinHit.minimum, alignment: .leading)
                }
                .buttonStyle(.plain)
            }
            .cheinListSkin()
            .searchable(text: $query, prompt: which == .places ? t("搜索地点", "Search places") : t("搜索路线", "Search routes"))
            .overlay {
                if rows.isEmpty { ContentUnavailableView.search(text: query) }
            }
        case .poll:
            List {
                Section {
                    TextField(t("问题", "Question"), text: $question, axis: .vertical)
                        .font(.chein(.title2, weight: .bold))
                        .lineLimit(1...4)
                        .onChange(of: question) { _, new in
                            if new.count > U3ChannelChatPoll.questionLimit { question = String(new.prefix(U3ChannelChatPoll.questionLimit)) }
                        }
                }
                Section {
                    ForEach(options.indices, id: \.self) { index in
                        TextField(t("选项 \(index + 1)", "Option \(index + 1)"), text: optionBinding(index))
                            .font(.chein(.body))
                            .focused($focusedOption, equals: index)
                            .deleteDisabled(options.count <= U3ChannelChatPoll.minOptions)
                    }
                    .onDelete { offsets in
                        guard options.count - offsets.count >= U3ChannelChatPoll.minOptions else { return }
                        options.remove(atOffsets: offsets)
                    }
                    if options.count < U3ChannelChatPoll.maxOptions {
                        Button {
                            options.append("")
                            focusedOption = options.count - 1
                        } label: {
                            Label(t("加一个选项", "Add an option"), systemImage: "plus")
                        }
                        .buttonStyle(CheinButtonStyle(.text))
                    }
                }
                Section {
                    // The kit's segmented choice as drawn; a menu picker at accessibility sizes so the four labels never truncate.
                    if typeSize.isAccessibilitySize {
                        deadlinePicker.pickerStyle(.menu)
                    } else {
                        CheinSegmentedChoice(t("什么时候截止", "Closes"), selection: $deadline, options: U3ChannelChatPollDeadline.all.map { ($0, session.text($0.title())) })
                    }
                    if deadline == .custom {
                        DatePicker(t("截止时间", "Closing time"), selection: $customDate, in: Date.now.addingTimeInterval(60)..., displayedComponents: [.date, .hourAndMinute])
                    }
                } header: {
                    Text(t("什么时候截止", "When it closes"))
                }
            }
            .cheinListSkin()
        case .search:
            let rows = searchable.filter { query.isEmpty || $0.text.localizedCaseInsensitiveContains(query) || $0.who.localizedCaseInsensitiveContains(query) }
            List(rows) { row in
                Button { choose(.jump(row.id)) } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(row.who).font(.chein(.subhead, weight: .semibold))
                        Text(row.text).font(.chein(.body)).foregroundStyle(CheinColor.textSecondary).lineLimit(2)
                    }
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .cheinListSkin()
            .searchable(text: $query, prompt: t("搜索", "Search"))
            .overlay {
                if rows.isEmpty { ContentUnavailableView.search(text: query) }
            }
        case .mention:
            List {
                if admin {
                    Button { choose(.mention(t("所有人", "everyone"))) } label: {
                        Label(t("所有人", "Everyone"), systemImage: "at")
                    }
                    .buttonStyle(.plain)
                }
                ForEach(members.filter { $0 != "me" }, id: \.self) { id in
                    Button { choose(.mention(U3ChannelChatNames.display(id).text(lang))) } label: {
                        HStack(spacing: 12) {
                            U3ChannelChatFace(id: id, size: 36)
                            Text(U3ChannelChatNames.display(id).text(lang)).font(.chein(.body))
                        }
                        .frame(minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(.plain)
                }
            }
            .cheinListSkin()
        }
    }

    private var deadlinePicker: some View {
        Picker(t("什么时候截止", "Closes"), selection: $deadline) {
            ForEach(U3ChannelChatPollDeadline.all, id: \.self) { choice in
                Text(session.text(choice.title())).tag(choice)
            }
        }
    }

    private var filledOptions: [String] { options.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty } }

    /// 2 to 10 different options, a question, and a deadline in the future.
    private var pollReady: Bool {
        !question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && filledOptions.count >= U3ChannelChatPoll.minOptions
            && Set(filledOptions).count == filledOptions.count
            && (deadline != .custom || customDate > .now)
    }

    private func optionBinding(_ index: Int) -> Binding<String> {
        Binding(
            get: { options.indices.contains(index) ? options[index] : "" },
            set: { if options.indices.contains(index) { options[index] = String($0.prefix(U3ChannelChatPoll.optionLimit)) } }
        )
    }

    private func sendPoll() {
        let q = question.trimmingCharacters(in: .whitespacesAndNewlines)
        guard pollReady else {
            if deadline == .custom, customDate <= .now { session.toast("截止时间要晚于现在", "Pick a time in the future", haptic: .warning) }
            return
        }
        choose(.poll(CheinCopy(zh: q, en: q), filledOptions.map { CheinCopy(zh: $0, en: $0) }, deadline.date(custom: customDate)))
    }
}
