import SwiftUI
import CheinDesign
import CheinAssets

// 一对一聊天 (im-chat) in the mini-program layout — handoff/u3b/im-list.html phone 3 + handoff/u3b/chats.md §1.
// Their messages: 32 pt picture at the top left of every message, name · time above the bubble, corners 4 / 14 / 14 / 14.
// Mine: no picture, time above on the right, corners 14 / 4 / 14 / 14. The group chat keeps U3ChannelChatRow.

/// 4 pt on the corner next to the sender, 14 pt elsewhere.
struct U3ChannelChatDirectShape: Shape {
    let mine: Bool

    func path(in rect: CGRect) -> Path {
        UnevenRoundedRectangle(
            topLeadingRadius: mine ? 14 : 4,
            bottomLeadingRadius: 14,
            bottomTrailingRadius: 14,
            topTrailingRadius: mine ? 4 : 14,
            style: .continuous
        ).path(in: rect)
    }
}

// MARK: - Name under the bar

/// The person's name centred on its own line under the navigation bar (the bar keeps the system back and 更多).
struct U3ChannelChatNameLine: View {
    let name: String
    let official: Bool
    let subtitle: String?
    let onOpen: (() -> Void)?

    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(spacing: 1) {
            Group {
                if let onOpen {
                    Button(action: onOpen) { title }
                        .buttonStyle(.plain)
                        .accessibilityHint(lang == .en ? "Profile" : "查看主页")
                } else {
                    title
                }
            }
            .accessibilityAddTraits(.isHeader)
            if let subtitle {
                Text(subtitle)
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
                    .contentTransition(.opacity)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, 8)
        .background(CheinColor.ground)
        .overlay(alignment: .bottom) {
            Rectangle().fill(CheinColor.separator).frame(height: 0.5).accessibilityHidden(true)
        }
    }

    private var title: some View {
        HStack(spacing: 6) {
            Text(name)
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .lineLimit(1)
            if official {
                Text(lang == .en ? "Official" : "官方")
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
                    .padding(.horizontal, 4)
                    .overlay(RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder(CheinColor.separator, lineWidth: 0.5))
            }
        }
        .frame(minHeight: CheinHit.minimum - 16)
    }
}

// MARK: - Row

struct U3ChannelChatDirectRow: View {
    @Environment(\.cheinLang) private var lang
    @ScaledMetric(relativeTo: .body) private var faceSize: CGFloat = 32
    /// Card width stays a layout size (as drawn); the text inside grows with Dynamic Type and wraps.
    private let cardWidth: CGFloat = 260

    let item: U3ChannelChatItem
    let mine: Bool
    /// "阿柚 · 20:11" for them, "20:12" for me.
    let meta: String
    let edited: Bool
    let flashing: Bool
    let queued: Bool
    let quote: (String, String, String)?
    let actions: U3ChannelChatRowActions
    var photo: U3ChannelChatPhotoState? = nil

    private func t(_ copy: CheinCopy) -> String { copy.text(lang) }

    var body: some View {
        if case .bubble(let bubble) = item, bubble.kind == .system || bubble.kind == .recalled {
            line(bubble)
        } else {
            HStack(alignment: .top, spacing: 8) {
                if mine {
                    Spacer(minLength: 48)
                    if case .bubble(let bubble) = item, bubble.failed {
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
                } else if item.author == "sys" {
                    U3ChannelChatFace(id: "sys", size: faceSize)
                } else {
                    Button(action: actions.openProfile) { U3ChannelChatFace(id: item.author, size: faceSize) }
                        .buttonStyle(.plain)
                        .accessibilityLabel(t(U3ChannelChatNames.display(item.author)))
                        .accessibilityHint(t(CheinCopy(zh: "查看主页", en: "Profile")))
                }
                VStack(alignment: mine ? .trailing : .leading, spacing: 4) {
                    HStack(spacing: 5) {
                        if sending { ProgressView().controlSize(.mini).accessibilityLabel(t(CheinCopy(zh: "正在发送", en: "Sending"))) }
                        Text(meta)
                    }
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
                    .monospacedDigit()
                    .padding(.horizontal, 4)
                    message
                        .modifier(U3ChannelChatFlash(on: flashing, radius: 14))
                        .contextMenu { U3ChannelChatMenu(item: item, mine: mine, queued: queued, actions: actions) } preview: { message.padding(8).background(CheinColor.ground) }
                }
                .frame(maxWidth: cardWidth + 22, alignment: mine ? .trailing : .leading)
                if !mine { Spacer(minLength: 24) }
            }
        }
    }

    private var sending: Bool {
        if queued { return true }
        if case .bubble(let bubble) = item, mine, bubble.sending, bubble.kind != .image { return true }
        return false
    }

    @ViewBuilder
    private var message: some View {
        switch item {
        case .poll(let poll):
            U3ChannelChatPollView(poll: poll, name: nil, mine: mine, vote: actions.vote)
                .frame(maxWidth: cardWidth + 22)
        case .card(let card):
            U3ChannelChatShareCardView(card: card, width: cardWidth, open: actions.open)
        case .queued(_, let text):
            bubbleText(t(text), quote: nil)
        case .bubble(let bubble):
            switch bubble.kind {
            case .route:
                U3ChannelChatThemeCard(bubble: bubble, signedUp: false, width: cardWidth, open: actions.open)
            case .card:
                U3ChannelChatThemeCard(bubble: bubble, signedUp: bubble.topicID == "ticket-wallet", width: cardWidth, open: actions.open)
            case .location:
                U3ChannelChatPlaceCard(bubble: bubble, width: cardWidth, open: actions.open, navigate: actions.navigate)
            case .image:
                if let photo, photo != .sending || mine {
                    U3ChannelChatPhotoStateView(state: photo, path: bubble.src ?? "fe-night.jpg", mine: mine)
                } else {
                    Button(action: actions.openPhoto) {
                        U3ChatLivePhoto(path: bubble.src ?? "fe-night.jpg")
                            .frame(width: cardWidth * 0.85, height: cardWidth * 0.85 * 0.75)
                            .clipShape(U3ChannelChatDirectShape(mine: mine))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(t(CheinCopy(zh: "图片", en: "Photo")))
                    .accessibilityHint(t(CheinCopy(zh: "看大图", en: "Opens the photo")))
                }
            case .invite:
                if let invite = bubble.invite {
                    L06TeamInviteMessage(invite: invite, onJoin: { .joined }, onDecline: {}, onProfile: actions.openProfile, onReport: actions.report)
                        .frame(maxWidth: cardWidth)
                }
            case .voice:
                bubbleText(t(CheinCopy(zh: "[语音] \(bubble.duration)″", en: "[Voice] \(bubble.duration)″")), quote: nil)
            default:
                bubbleText(t(bubble.text), quote: quote)
            }
        }
    }

    private func bubbleText(_ text: String, quote: (String, String, String)?) -> some View {
        let ink = mine ? CheinColor.primaryText : CheinColor.textPrimary
        let meta = mine ? CheinColor.primaryText.opacity(0.55) : CheinColor.textSecondary
        return VStack(alignment: .leading, spacing: 4) {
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
            (Text(text).foregroundColor(ink) + (edited ? Text(t(CheinCopy(zh: "  已编辑", en: "  edited"))).font(.chein(.caption)).foregroundColor(meta) : Text("")))
                .font(.chein(.body))
                .lineSpacing(3)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(mine ? CheinColor.primaryFill : CheinColor.surface, in: U3ChannelChatDirectShape(mine: mine))
        .accessibilityElement(children: .combine)
    }

    private func line(_ bubble: L06Bubble) -> some View {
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

// MARK: - Cards (shared by both chats where noted)

/// Theme card: 16:9 picture, name, km · points. A sign-up card adds the 报名成功 strip.
struct U3ChannelChatThemeCard: View {
    @Environment(\.cheinLang) private var lang
    let bubble: L06Bubble
    let signedUp: Bool
    let width: CGFloat
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            VStack(alignment: .leading, spacing: 0) {
                if signedUp {
                    Label(lang == .en ? "You're in" : "报名成功", systemImage: "checkmark")
                        .font(.chein(.footnote, weight: .bold))
                        .foregroundStyle(CheinColor.primaryText)
                        .padding(.horizontal, 12)
                        .frame(maxWidth: .infinity, minHeight: 30, alignment: .leading)
                        .background(CheinColor.primaryFill)
                } else {
                    U3ChatLivePhoto(path: U3ChatLive.cover(bubble))
                        .frame(width: width, height: width * 9 / 16)
                        .clipped()
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(bubble.text.text(lang))
                        .font(.chein(.body, weight: .bold))
                    if let detail = bubble.detail {
                        Text(detail.text(lang))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                    }
                }
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.horizontal, 12)
                .padding(.top, 10)
                .padding(.bottom, 12)
                .frame(width: width, alignment: .leading)
            }
            .background(CheinColor.surface)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel((signedUp ? (lang == .en ? "You're in, " : "报名成功，") : "") + bubble.text.text(lang) + (bubble.detail.map { "，" + $0.text(lang) } ?? ""))
        .accessibilityAddTraits(.isButton)
    }
}

/// Place card: pin, name, address; 导航过去 under a hairline.
struct U3ChannelChatPlaceCard: View {
    @Environment(\.cheinLang) private var lang
    let bubble: L06Bubble
    let width: CGFloat
    let open: () -> Void
    let navigate: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: open) {
                HStack(spacing: 10) {
                    Image(systemName: "mappin.and.ellipse")
                        .font(.chein(.title3))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(bubble.text.text(lang)).font(.chein(.body, weight: .bold))
                        if let detail = bubble.detail {
                            Text(detail.text(lang)).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .foregroundStyle(CheinColor.textPrimary)
                .padding(12)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityLabel((lang == .en ? "Place: " : "位置：") + bubble.text.text(lang))
            Divider().overlay(CheinColor.separator)
            Button(action: navigate) {
                Text(lang == .en ? "Directions" : "导航过去")
                    .font(.chein(.footnote, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, 12)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .frame(width: width)
        .background(CheinColor.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

/// event (picture, name, date · place) and club (picture, name, city · members); unknown types: 请更新后查看.
/// Used by both chats.
struct U3ChannelChatShareCardView: View {
    @Environment(\.cheinLang) private var lang
    let card: U3ChannelChatShareCard
    let width: CGFloat
    let open: () -> Void

    var body: some View {
        switch card.kind {
        case .unknown:
            Text(lang == .en ? "Update the app to see this" : "请更新后查看")
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .padding(.horizontal, 13)
                .frame(minHeight: 40)
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(CheinColor.separator, lineWidth: 1))
        case .event, .club:
            Button(action: open) {
                Group {
                    if card.kind == .event {
                        VStack(alignment: .leading, spacing: 0) {
                            CheinPicture(card.picture ?? "fe-night.jpg")
                                .frame(width: width, height: width * 9 / 16)
                                .clipped()
                            text.padding(.horizontal, 12).padding(.top, 10).padding(.bottom, 12)
                        }
                    } else {
                        HStack(spacing: 10) {
                            CheinPicture(card.picture ?? "fe-night.jpg")
                                .frame(width: 48, height: 48)
                                .clipShape(Circle())
                                .accessibilityHidden(true)
                            text
                            Spacer(minLength: 0)
                        }
                        .padding(12)
                    }
                }
                .frame(width: width, alignment: .leading)
                .background(CheinColor.surface)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityLabel((card.kind == .event ? (lang == .en ? "Event: " : "活动：") : (lang == .en ? "Club: " : "俱乐部：")) + card.title.text(lang) + "，" + card.line.text(lang))
            .accessibilityAddTraits(.isButton)
        }
    }

    private var text: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(card.title.text(lang)).font(.chein(.body, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
            Text(card.line.text(lang)).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
        }
    }
}

/// Picture states (handoff/u3b/chat-photos.html phone 3). Plain words, no alarming colours. Used by both chats.
struct U3ChannelChatPhotoStateView: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    private let width: CGFloat = 230
    let state: U3ChannelChatPhotoState
    let path: String
    let mine: Bool

    var body: some View {
        switch state {
        case .sending, .review:
            ZStack {
                L06ChatPhoto(path: path)
                    .blur(radius: state == .review && !reduceTransparency ? 12 : 0)
                    .grayscale(state == .review ? 0.5 : 0)
                CheinColor.ground.opacity(state == .review && reduceTransparency ? 0.75 : 0.35)
                VStack(spacing: 7) {
                    if state == .sending {
                        ProgressView().controlSize(.large).tint(CheinColor.textPrimary)
                    } else {
                        Image(systemName: "clock").font(.chein(.title2)).accessibilityHidden(true)
                        Text(lang == .en ? "Under review. Only you can see it" : "审核中，只有你能看到")
                            .font(.chein(.footnote, weight: .semibold))
                            .multilineTextAlignment(.center)
                    }
                }
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.horizontal, 10)
            }
            .frame(width: width, height: width * 0.71)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .accessibilityElement(children: .combine)
            .accessibilityLabel(state == .sending ? (lang == .en ? "Photo, sending" : "图片，正在发送") : (lang == .en ? "Photo under review. Only you can see it" : "图片审核中，只有你能看到"))
        case .rejected, .removed:
            Label(
                state == .rejected ? (lang == .en ? "This photo didn't pass review" : "这张没有通过审核") : (lang == .en ? "Photo removed" : "图片已移除"),
                systemImage: state == .rejected ? "exclamationmark.circle" : "photo"
            )
            .font(.chein(.subhead))
            .foregroundStyle(CheinColor.textSecondary)
            .padding(.horizontal, 13)
            .frame(minHeight: 40)
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(CheinColor.separator, lineWidth: 1))
        }
    }
}

// MARK: - Bottom bar

/// Round ＋ outside the field on the left; the field holds the send arrow (grey until there is text).
struct U3ChannelChatDirectComposer: View {
    @Environment(\.cheinLang) private var lang
    @Binding var draft: String
    var focused: FocusState<Bool>.Binding
    let barTitle: (String, String)?
    /// nil: no ＋ (nothing it could send here).
    let onPlus: (() -> Void)?
    let onSend: () -> Void
    let onCancelBar: () -> Void
    /// What ＋ offers, for VoiceOver, when it is not the full set.
    var plusLabel: String? = nil

    private var ready: Bool { !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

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
                .background(CheinColor.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
            HStack(alignment: .bottom, spacing: 8) {
                if let onPlus {
                    CheinRoundButton(systemName: "plus", label: plusLabel ?? (lang == .en ? "Send a photo, place or route" : "发送图片、位置或路线"), action: onPlus)
                }
                HStack(alignment: .bottom, spacing: 6) {
                    TextField(lang == .en ? "Message…" : "发消息…", text: $draft, axis: .vertical)
                        .font(.chein(.body))
                        .lineLimit(1...6)
                        .focused(focused)
                        .submitLabel(.send)
                        .onSubmit(onSend)
                        .padding(.vertical, 8)
                    Button(action: onSend) {
                        Image(systemName: "arrow.up")
                            .font(.chein(.subhead, weight: .semibold))
                            .foregroundStyle(ready ? CheinColor.primaryText : CheinColor.textSecondary)
                            .frame(width: 36, height: 36)
                            .background(ready ? CheinColor.primaryFill : CheinColor.raised, in: Circle())
                            .frame(minWidth: CheinHit.minimum - 4, minHeight: CheinHit.minimum - 4)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .animation(.easeOut(duration: 0.2), value: ready)
                    .accessibilityLabel(lang == .en ? "Send" : "发送")
                }
                .padding(.leading, 14)
                .padding(.trailing, 4)
                .padding(.vertical, 2)
                .frame(minHeight: CheinHit.minimum)
                .background(CheinColor.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, 8)
        .padding(.bottom, 8)
        .background(CheinColor.ground)
        .overlay(alignment: .top) {
            Rectangle().fill(CheinColor.separator).frame(height: 0.5).accessibilityHidden(true)
        }
    }
}

// MARK: - Loading

struct U3ChannelChatDirectSkeleton: View {
    private let rows: [(Bool, Int)] = [(false, 12), (true, 9), (false, 14), (false, 8), (true, 10)]

    var body: some View {
        VStack(spacing: 14) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(alignment: .top, spacing: 8) {
                    if row.0 { Spacer(minLength: 0) } else { Circle().fill(CheinColor.surface).frame(width: 32, height: 32) }
                    Text(String(repeating: "消", count: row.1))
                        .font(.chein(.body))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(CheinColor.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    if !row.0 { Spacer(minLength: 0) }
                }
            }
            Spacer(minLength: 0)
        }
        .redacted(reason: .placeholder)
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("正在加载")
    }
}
