import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute

// u3 · 消息 / 通知 rows (handoff/u3/im-list.html): title pair, pinned circles, request row, chat row, notification row,
// and the 合作邀请 detail sheet.

/// 消息 · 通知 side by side, each with its unread count; the inactive one is dimmed. Counts roll (numeric transition).
struct U3ImListTitles: View {
    @Binding var tab: U3ImListTab
    let messages: Int
    let notices: Int
    let showsNotices: Bool
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: CheinSpace.side) {
            title(CheinCopy(zh: "消息", en: "Messages"), count: messages, tag: .messages)
            if showsNotices {
                title(CheinCopy(zh: "通知", en: "Notifications"), count: notices, tag: .notices)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, CheinSpace.side + 2)
        .padding(.top, CheinRadius.s)
        .padding(.bottom, 4)
        .accessibilityElement(children: .contain)
    }

    private func title(_ copy: CheinCopy, count: Int, tag: U3ImListTab) -> some View {
        let on = tab == tag
        return Button {
            withAnimation(reduceMotion ? .easeOut(duration: 0.2) : CheinMotion.push) { tab = tag }
        } label: {
            HStack(alignment: .top, spacing: 3) {
                Text(copy.text(lang))
                    .font(.chein(.largeTitle, weight: .bold))
                    .foregroundStyle(on ? CheinColor.textPrimary : CheinColor.textTertiary)
                if count > 0 {
                    Text(verbatim: "\(count)")
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(CheinColor.textSecondary)
                        .monospacedDigit()
                        .contentTransition(.numericText(value: Double(count)))
                        .animation(reduceMotion ? nil : CheinMotion.pop, value: count)
                        .padding(.top, 6)
                }
            }
            .frame(minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(count > 0 ? "\(copy.text(lang)), \(count)" : copy.text(lang)))
        .accessibilityAddTraits(on ? [.isSelected, .isHeader] : .isHeader)
    }
}

/// A conversation's picture: the bundled image, or a grey disc with white initials (城瘾小助手 is a white disc).
struct U3ImListFace: View {
    let conv: U3ImListConv
    let size: CGFloat

    var body: some View {
        Group {
            if let path = conv.picture {
                CheinPicture(path)
            } else {
                ZStack {
                    Circle().fill(conv.id == "sys" ? CheinColor.primaryFill : CheinColor.raised)
                    Text(conv.initials)
                        .font(.chein(size > 60 ? .title3 : .subhead, weight: .semibold))
                        .foregroundStyle(conv.id == "sys" ? CheinColor.primaryText : CheinColor.textPrimary)
                        .minimumScaleFactor(0.6)
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .accessibilityHidden(true)
    }
}

/// Up to three pinned chats as 82 pt circles; a new message pops out of the avatar as a small bubble.
struct U3ImListPinRow: View {
    let convs: [U3ImListConv]
    let open: (U3ImListConv) -> Void
    let menu: (U3ImListConv) -> AnyView

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 3), spacing: CheinSpace.side) {
            ForEach(convs) { c in
                U3ImListPin(conv: c) { open(c) }
                    .contextMenu { menu(c) }
            }
        }
        .padding(.horizontal, 10)
        .padding(.top, 34)
        .padding(.bottom, 8)
    }
}

struct U3ImListPin: View {
    let conv: U3ImListConv
    let open: () -> Void
    @ScaledMetric(relativeTo: .title) private var size: CGFloat = 82
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var popped = false

    var body: some View {
        Button(action: open) {
            VStack(spacing: 7) {
                U3ImListFace(conv: conv, size: size)
                    .overlay(alignment: .top) {
                        if conv.unread > 0 {
                            bubble.offset(y: -22).id(conv.last.zh)
                        }
                    }
                Text(conv.name.text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
                    .lineLimit(typeSize.isAccessibilitySize ? 2 : 1)
            }
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L06PressStyle())
        .accessibilityLabel(Text(label))
    }

    private var label: String {
        let count = conv.unread > 0 ? CheinCopy(zh: "，\(conv.unread) 条未读", en: ", \(conv.unread) unread").text(lang) : ""
        return "\(conv.name.text(lang))\(count)，\(conv.last.text(lang))"
    }

    /// White when unread, grey when the chat is muted. Spring pop (response .4, damping .7) once per new message;
    /// Reduce Motion fades it in instead.
    private var bubble: some View {
        Text(conv.last.text(lang))
            .font(.chein(.caption))
            .lineLimit(1)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .foregroundStyle(conv.muted ? CheinColor.textPrimary : CheinColor.primaryText)
            .background(conv.muted ? CheinColor.raised : CheinColor.primaryFill, in: Capsule())
            .frame(maxWidth: 96 + 20)
            .fixedSize(horizontal: false, vertical: true)
            .scaleEffect(popped || reduceMotion ? 1 : 0.5, anchor: .bottom)
            .offset(y: popped || reduceMotion ? 0 : 14)
            .opacity(popped ? 1 : 0)
            .onAppear {
                withAnimation(reduceMotion ? .easeOut(duration: 0.25).delay(0.3) : .spring(response: 0.4, dampingFraction: 0.7).delay(0.5)) {
                    popped = true
                }
            }
            .accessibilityHidden(true)
    }
}

/// First row, only when there are requests: tray icon, names, grey count. Opens im-requests.
struct U3ImListRequestRow: View {
    let requests: U3ImListRequests
    let open: () -> Void
    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 50
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Button(action: open) {
            HStack(spacing: 12) {
                Image(systemName: "tray")
                    .font(.chein(.title3))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: size, height: size)
                    .background(CheinColor.surface, in: Circle())
                VStack(alignment: .leading, spacing: 1) {
                    Text(CheinCopy(zh: "私信请求", en: "Message requests").text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                    HStack(spacing: 8) {
                        Text(requests.names.text(lang))
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinColor.textSecondary)
                            .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        U3ImListCount(count: requests.count, muted: true)
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side + 2)
            .padding(.vertical, 9)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("\(CheinCopy(zh: "私信请求", en: "Message requests").text(lang)), \(requests.count), \(requests.names.text(lang))"))
    }
}

/// The unread count: white, or grey for muted chats and requests.
struct U3ImListCount: View {
    let count: Int
    var muted = false
    @ScaledMetric(relativeTo: .caption) private var height: CGFloat = 20

    var body: some View {
        if count > 0 {
            Text(verbatim: count > 99 ? "99+" : "\(count)")
                .font(.chein(.caption, weight: .semibold))
                .monospacedDigit()
                .contentTransition(.numericText(value: Double(count)))
                .foregroundStyle(muted ? CheinColor.textSecondary : CheinColor.primaryText)
                .padding(.horizontal, 6)
                .frame(minWidth: height, minHeight: height)
                .background(muted ? CheinColor.strong : CheinColor.primaryFill, in: Capsule())
                .accessibilityHidden(true)
        }
    }
}

/// One chat: 50 pt picture, name, last message, time, count.
struct U3ImListRow: View {
    let conv: U3ImListConv
    let open: () -> Void
    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 50
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Button(action: open) {
            HStack(spacing: 12) {
                U3ImListFace(conv: conv, size: size)
                VStack(alignment: .leading, spacing: 1) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(conv.name.text(lang))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .lineLimit(typeSize.isAccessibilitySize ? 2 : 1)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text(conv.time.text(lang))
                            .font(.chein(.caption))
                            .monospacedDigit()
                            .foregroundStyle(CheinColor.textSecondary)
                    }
                    HStack(spacing: 8) {
                        Text(conv.last.text(lang))
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinColor.textSecondary)
                            .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        U3ImListCount(count: conv.unread, muted: conv.muted)
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side + 2)
            .padding(.vertical, 9)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(label))
    }

    private var label: String {
        var parts = [conv.name.text(lang), conv.last.text(lang), conv.time.text(lang)]
        if conv.unread > 0 { parts.append(CheinCopy(zh: "\(conv.unread) 条未读", en: "\(conv.unread) unread").text(lang)) }
        if conv.muted { parts.append(CheinCopy(zh: "已静音", en: "Muted").text(lang)) }
        return parts.filter { !$0.isEmpty }.joined(separator: "，")
    }
}

/// One notification: one line of text, one grey line, and at most one button (加入 / 路线 / 回关) or one picture.
struct U3ImListNoteRow: View {
    let note: U3ImListNote
    let joined: Bool
    let followed: Bool
    let open: () -> Void
    let act: () -> Void
    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 44
    @Environment(\.cheinLang) private var lang

    static let groups = [CheinCopy(zh: "今天", en: "Today"), CheinCopy(zh: "这周", en: "This week"), CheinCopy(zh: "更早", en: "Earlier")]

    var body: some View {
        HStack(spacing: 12) {
            Button(action: open) {
                HStack(spacing: 12) {
                    lead.frame(width: size, height: size).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(Self.rich(note.text.text(lang)))
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinColor.textPrimary)
                        Text(note.sub.text(lang))
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("\(note.text.text(lang).replacingOccurrences(of: "**", with: ""))，\(note.sub.text(lang))"))
            trail
        }
        .padding(.horizontal, CheinSpace.side + 2)
        .padding(.vertical, 11)
    }

    static func rich(_ markdown: String) -> AttributedString {
        (try? AttributedString(markdown: markdown)) ?? AttributedString(markdown.replacingOccurrences(of: "**", with: ""))
    }

    @ViewBuilder
    private var lead: some View {
        switch note.lead {
        case .picture(let path, let square):
            CheinPicture(path).clipShape(RoundedRectangle(cornerRadius: square ? CheinRadius.s : size / 2, style: .continuous))
        case .medal(let glyph):
            ZStack {
                Circle().fill(RadialGradient(colors: [.white, .gray, .white.opacity(0.85), .gray], center: UnitPoint(x: 0.32, y: 0.26),
                                             startRadius: 0, endRadius: size * 0.7))
                Circle().strokeBorder(.black.opacity(0.35), lineWidth: 1.5).padding(size * 0.09)
                Text(glyph).font(.chein(.title3, weight: .heavy)).fontDesign(.serif).foregroundStyle(CheinColor.primaryText)
            }
        case .letter(let l):
            ZStack {
                Circle().fill(CheinColor.raised)
                Text(l).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
            }
        case .symbol(let name):
            ZStack {
                Circle().fill(CheinColor.raised)
                Image(systemName: name).font(.chein(.body)).foregroundStyle(CheinColor.textPrimary)
            }
        }
    }

    @ViewBuilder
    private var trail: some View {
        switch note.trail {
        case .none:
            EmptyView()
        case .thumb(let path):
            Button(action: open) {
                CheinPicture(path).frame(width: size, height: size).clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityHidden(true)
        case .join:
            pill(joined ? CheinCopy(zh: "已加入", en: "Joined") : CheinCopy(zh: "加入", en: "Join"), white: !joined)
        case .route:
            pill(CheinCopy(zh: "路线", en: "Route"), white: false)
        case .followBack:
            pill(followed ? CheinCopy(zh: "已回关", en: "Following") : CheinCopy(zh: "回关", en: "Follow back"), white: false)
        }
    }

    private func pill(_ title: CheinCopy, white: Bool) -> some View {
        Button(action: act) {
            Text(title.text(lang))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(white ? CheinColor.primaryText : CheinColor.textPrimary)
                .padding(.horizontal, 14)
                .frame(minHeight: 32)
                .background(white ? CheinColor.primaryFill : CheinColor.raised, in: Capsule())
                .frame(minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
                .contentTransition(.opacity)
        }
        .buttonStyle(L06PressStyle())
    }
}

/// 合作邀请 detail (kept from the old im-list): status, the topic, the host's note, 拒绝 / 接受合作.
/// Sample content only; a live invitation needs the invitation fields from the notices provider.
struct U3ImListInviteSheet: View {
    @Binding var open: Bool
    @EnvironmentObject private var session: L06Session
    @Environment(\.cheinLang) private var lang
    @State private var answer: Bool?

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            HStack {
                CheinGlassClose { open = false }
                Spacer()
            }
            .overlay {
                Text(CheinCopy(zh: "合作邀请", en: "Collaboration invite").text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
            }
            Text(status.text(lang))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
            Button { open = false; session.go("topic-detail", context: ["topic": "t1"], zoom: true) } label: {
                CheinPicture("fe-night.jpg")
                    .frame(maxWidth: .infinity, minHeight: 150, maxHeight: 150)
                    .clipShape(RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
                    .overlay(alignment: .bottomLeading) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(CheinCopy(zh: "12月20日 起", en: "From Dec 20").text(lang)).font(.chein(.footnote))
                            Text(CheinCopy(zh: "外滩夜行", en: "Bund Night Walk").text(lang)).font(.chein(.title3, weight: .bold))
                        }
                        .foregroundStyle(.white)
                        .padding(CheinSpace.side)
                    }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(CheinCopy(zh: "查看主题 外滩夜行", en: "View topic Bund Night Walk").text(lang)))
            Text(CheinCopy(zh: "想邀请你作为第 3 站的 NPC，一起把这条线跑起来。", en: "We’d like you as the NPC for stop 3.").text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textPrimary)
            if answer == nil {
                HStack(spacing: 10) {
                    CheinButton(CheinCopy(zh: "拒绝", en: "Decline").text(lang), kind: .secondary, haptic: .warning) { decide(false) }
                    CheinButton(CheinCopy(zh: "接受合作", en: "Accept").text(lang), haptic: .success) { decide(true) }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(CheinSpace.side)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .cheinGround(.content)
    }

    private var status: CheinCopy {
        switch answer {
        case .some(true): return CheinCopy(zh: "已接受", en: "Accepted")
        case .some(false): return CheinCopy(zh: "已拒绝", en: "Declined")
        case .none: return CheinCopy(zh: "待确认 · 来自 外滩夜行俱乐部", en: "Pending · from Bund Night Club")
        }
    }

    private func decide(_ ok: Bool) {
        withAnimation(CheinMotion.sheet) { answer = ok }
        session.toast(ok ? CheinCopy(zh: "已接受合作", en: "Accepted") : CheinCopy(zh: "已拒绝邀请", en: "Declined"), haptic: ok ? .success : .warning)
    }
}
