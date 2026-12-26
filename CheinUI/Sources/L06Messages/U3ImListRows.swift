import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute

// u3b · 消息 rows (handoff/u3b/im-list.html, phones 1 and 2): conversation row, 私信请求 row, co-operation invitation row,
// notification row, the small status banner and the 合作邀请 sheet.

/// A conversation's picture: the bundled image, or a disc with initials (grey with white letters; white for an official account).
struct U3ImListFace: View {
    let conv: U3ImListConv
    let size: CGFloat

    var body: some View {
        Group {
            if let path = conv.picture {
                CheinPicture(path)
            } else {
                ZStack {
                    Circle().fill(conv.official ? CheinColor.primaryFill : CheinColor.raised)
                    Text(conv.initials)
                        .font(.chein(conv.official ? .subhead : .title3, weight: .bold))
                        .foregroundStyle(conv.official ? CheinColor.primaryText : CheinColor.textPrimary)
                        .minimumScaleFactor(0.6)
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .accessibilityHidden(true)
    }
}

/// A symbol on a dark disc (私信请求 tray, invitation, system notices).
struct U3ImListSymbolDisc: View {
    let systemName: String
    let size: CGFloat

    var body: some View {
        Image(systemName: systemName)
            .font(.chein(.title3))
            .foregroundStyle(CheinColor.textPrimary)
            .frame(width: size, height: size)
            .background(CheinColor.surface, in: Circle())
            .accessibilityHidden(true)
    }
}

/// The unread number: white, or grey for a muted chat.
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

/// The small grey label after a name (官方, 待确认, 已接受…).
struct U3ImListTag: View {
    let copy: CheinCopy
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Text(copy.text(lang))
            .font(.chein(.caption, weight: .semibold))
            .foregroundStyle(CheinColor.textSecondary)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(CheinColor.raised, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
            .fixedSize()
    }
}

/// The shared row frame: 56 pt lead, bold name (+ label) with the time on the right, one grey line with an optional count.
struct U3ImListRowFrame<Lead: View, Tags: View, Trail: View>: View {
    let name: String
    let time: String
    let line: String
    @ViewBuilder let lead: Lead
    @ViewBuilder let tags: Tags
    @ViewBuilder let trail: Trail
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(spacing: 12) {
            lead
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(name)
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .lineLimit(typeSize.isAccessibilitySize ? 2 : 1)
                        tags
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if !time.isEmpty {
                        Text(time)
                            .font(.chein(.caption))
                            .monospacedDigit()
                            .foregroundStyle(CheinColor.textSecondary)
                    }
                }
                HStack(spacing: 8) {
                    Text(line)
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                        .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    trail
                }
            }
        }
        .padding(CheinSpace.side)
        .contentShape(Rectangle())
    }
}

/// One conversation: 56 pt picture, bold name (官方 label, bell-off when muted), time, one line of preview, unread number.
struct U3ImListRow: View {
    let conv: U3ImListConv
    let open: () -> Void
    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 56
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Button(action: open) {
            U3ImListRowFrame(name: conv.name.text(lang), time: conv.time.text(lang), line: conv.last.text(lang)) {
                U3ImListFace(conv: conv, size: size)
            } tags: {
                if conv.official { U3ImListTag(copy: CheinCopy(zh: "官方", en: "Official")) }
                if conv.muted {
                    Image(systemName: "bell.slash")
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textSecondary)
                        .accessibilityHidden(true)
                }
            } trail: {
                U3ImListCount(count: conv.unread, muted: conv.muted)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(label))
    }

    private var label: String {
        var parts = [conv.name.text(lang)]
        if conv.official { parts.append(CheinCopy(zh: "官方", en: "Official").text(lang)) }
        parts += [conv.last.text(lang), conv.time.text(lang)]
        if conv.unread > 0 { parts.append(CheinCopy(zh: "\(conv.unread) 条未读", en: "\(conv.unread) unread").text(lang)) }
        if conv.muted { parts.append(CheinCopy(zh: "免打扰", en: "Muted").text(lang)) }
        return parts.filter { !$0.isEmpty }.joined(separator: "，")
    }
}

/// First row of 收件箱, only when there are requests: tray, names, count. Opens im-requests.
struct U3ImListRequestRow: View {
    let requests: U3ImListRequests
    let open: () -> Void
    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 56
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Button(action: open) {
            U3ImListRowFrame(name: CheinCopy(zh: "私信请求", en: "Message requests").text(lang), time: "", line: requests.names.text(lang)) {
                U3ImListSymbolDisc(systemName: "tray", size: size)
            } tags: {
                EmptyView()
            } trail: {
                U3ImListCount(count: requests.count)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("\(CheinCopy(zh: "私信请求", en: "Message requests").text(lang))，\(requests.count)，\(requests.names.text(lang))"))
    }
}

/// A co-operation invitation: partner, status label, time, 邀请你合作 / 你发出的邀请 · theme. Opens the 合作邀请 sheet.
struct U3ImListInviteRow: View {
    let invite: U3ImListInvite
    let open: () -> Void
    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 56
    @Environment(\.cheinLang) private var lang

    private var line: String {
        let head = invite.sent ? CheinCopy(zh: "你发出的邀请", en: "Your invitation") : CheinCopy(zh: "邀请你合作", en: "Invited you to collaborate")
        return "\(head.text(lang)) · \(invite.topic.text(lang))"
    }

    var body: some View {
        Button(action: open) {
            U3ImListRowFrame(name: invite.partner.text(lang), time: invite.time.text(lang), line: line) {
                U3ImListSymbolDisc(systemName: "person.2", size: size)
            } tags: {
                U3ImListTag(copy: invite.status.label)
            } trail: {
                EmptyView()
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("\(invite.partner.text(lang))，\(invite.status.label.text(lang))，\(line)，\(invite.time.text(lang))"))
    }
}

/// One notification: person or icon, one sentence, the time, and one picture or 回关 on the right.
struct U3ImListNoteRow: View {
    let note: U3ImListNote
    let followed: Bool
    let open: () -> Void
    let follow: () -> Void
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
                .frame(minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(label))
            trail
        }
        .padding(.horizontal, CheinSpace.side + 2)
        .padding(.vertical, 11)
    }

    private var label: String {
        var parts = [note.text.text(lang).replacingOccurrences(of: "**", with: ""), note.sub.text(lang)]
        if note.unread { parts.append(CheinCopy(zh: "未读", en: "Unread").text(lang)) }
        return parts.joined(separator: "，")
    }

    /// Bold only between our own `**` marks; everything else is plain text, so a nickname like `[x](https://…)` stays text.
    static func rich(_ text: String) -> AttributedString {
        var out = AttributedString()
        for (i, piece) in text.components(separatedBy: "**").enumerated() {
            var part = AttributedString(piece)
            if i % 2 == 1 { part.inlinePresentationIntent = .stronglyEmphasized }
            out.append(part)
        }
        return out
    }

    @ViewBuilder
    private var lead: some View {
        switch note.lead {
        case .picture(let path):
            CheinPicture(path).clipShape(Circle())
        case .letter(let l):
            ZStack {
                Circle().fill(CheinColor.raised)
                Text(l).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
            }
        case .symbol(let name):
            ZStack {
                Circle().fill(CheinColor.surface)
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
            CheinPicture(path)
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .accessibilityHidden(true)
        case .followBack where note.personID == nil:
            EmptyView()
        case .followBack:
            Button(action: follow) {
                Text((followed ? CheinCopy(zh: "已回关", en: "Following") : CheinCopy(zh: "回关", en: "Follow back")).text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 32)
                    .background(CheinColor.raised, in: Capsule())
                    .frame(minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
                    .contentTransition(.opacity)
            }
            .buttonStyle(L06PressStyle())
            .accessibilityAddTraits(followed ? .isSelected : [])
        }
    }
}

/// The grey status line above the rows (没有网络 / 没刷新成功 + 重试 / 邀请暂时没读到 + 重试). Red stays for delete only.
struct U3ImListBanner: View {
    let text: CheinCopy
    var retry: (() -> Void)?
    @Environment(\.cheinLang) private var lang

    var body: some View {
        HStack(spacing: CheinRadius.xs) {
            Image(systemName: "wifi.slash")
                .font(.chein(.subhead))
                .accessibilityHidden(true)
            Text(text.text(lang))
                .font(.chein(.subhead))
                .frame(maxWidth: .infinity, alignment: .leading)
            if let retry {
                Button(CheinCopy(zh: "重试", en: "Retry").text(lang), action: retry)
                    .buttonStyle(.plain)
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(minHeight: CheinHit.minimum)
            }
        }
        .foregroundStyle(CheinColor.textSecondary)
        .padding(.horizontal, 14)
        .padding(.vertical, 2)
        .frame(minHeight: CheinHit.minimum)
        .background(CheinColor.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
    }
}

/// 合作邀请 (kept from the old im-list): partner and status, the theme, the partner's note, 拒绝 / 接受合作 for a pending
/// received invitation. System sheet: Close in the cancellation position.
struct U3ImListInviteSheet: View {
    let invite: U3ImListInvite
    let answer: (Bool) -> Void
    let openTopic: () -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // Accessibility sizes: partner, status and time stack instead of squeezing the name.
        let stacked = typeSize.isAccessibilitySize
        let heading = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 8))
        return CheinNavigationRoot {
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    heading {
                        Text(invite.partner.text(lang))
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        U3ImListTag(copy: invite.status.label)
                        if !stacked { Spacer(minLength: 0) }
                        Text(invite.time.text(lang))
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textSecondary)
                    }
                    Button(action: openTopic) {
                        // The theme name is part of the card's height: a long name at large sizes makes the card
                        // taller instead of running out of the 150 pt picture over the row above.
                        Text(invite.topic.text(lang))
                            .font(.chein(.title3, weight: .bold))
                            .foregroundStyle(.white)
                            .shadow(color: .black.opacity(0.5), radius: 6, y: 1)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(CheinSpace.side)
                            .frame(maxWidth: .infinity, minHeight: 150, alignment: .bottomLeading)
                            .background {
                                if let picture = invite.picture {
                                    CheinPicture(picture)
                                } else {
                                    CheinColor.surface
                                }
                            }
                        .clipShape(RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(CheinCopy(zh: "查看主题 \(invite.topic.zh)", en: "Open theme \(invite.topic.en)").text(lang)))
                    if let message = invite.message {
                        Text(message.text(lang))
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if !invite.sent && invite.status == .pending {
                        // Accessibility sizes: the two answers stack, each at full width.
                        let answers = stacked ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
                        answers {
                            CheinButton(CheinCopy(zh: "拒绝", en: "Decline").text(lang), kind: .secondary, haptic: .light) { answer(false); dismiss() }
                            CheinButton(CheinCopy(zh: "接受合作", en: "Accept").text(lang), haptic: .success) { answer(true); dismiss() }
                        }
                    }
                }
                .padding(CheinSpace.side)
            }
            .navigationTitle(CheinCopy(zh: "合作邀请", en: "Collaboration invite").text(lang))
            .l06TitleMode(large: false)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if #available(iOS 26.0, macOS 26.0, *) {
                        Button(role: .close) { dismiss() }
                    } else {
                        Button(CheinCopy(zh: "关闭", en: "Close").text(lang)) { dismiss() }
                    }
                }
            }
            .cheinGround(.content)
        }
        .cheinOwnsNavigation()
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}
