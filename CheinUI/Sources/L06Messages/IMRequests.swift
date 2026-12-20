import SwiftUI
import CheinDesign

/// Stranger-DM gate (owner decisions #33 and #46; App Review 1.2). Someone with no relationship to the player — not a
/// mutual follow, club mate, team mate or existing chat — may send ONE text-only message. It waits under 消息请求
/// (Telegram / Instagram model: an entry row on top of the inbox, a pushed list, and the chat with a decision bar).
/// The sender does not learn the message was read until the player accepts.
/// No prototype page exists for this flow, so every piece reuses the 消息 row and chat visuals (`.channel-conv`,
/// `.channel-bubble`, the white primary capsule).
enum L06IMRequests {
    static let title = CheinCopy(zh: "消息请求", en: "Message requests")

    /// The inbox entry row: same metrics as a conversation row, tray avatar, sender names as the preview,
    /// grey count badge (requests never notify).
    @MainActor
    struct Entry: View {
        let requests: [L06IMListItem]
        let open: () -> Void

        @Environment(\.cheinLang) private var lang
        @Environment(\.dynamicTypeSize) private var typeSize

        var body: some View {
            Button(action: open) {
                HStack(spacing: CheinRadius.s) {
                    Image(systemName: "tray.full")
                        .font(.chein(.title2, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: L06IMListMetric.avatar, height: L06IMListMetric.avatar)
                        .background(CheinColor.surface, in: Circle())
                        .overlay { Circle().strokeBorder(CheinColor.secondaryFill, lineWidth: 0.5) }
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: L06IMListMetric.lineGap) {
                        L06Label(L06IMRequests.title, style: .body, weight: .bold)
                        HStack(spacing: CheinRadius.xs) {
                            Text(names)
                                .font(.chein(.subhead))
                                .foregroundStyle(CheinColor.textSecondary)
                                .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Text("\(requests.count)")
                                .font(.chein(.caption, weight: .semibold))
                                .monospacedDigit()
                                .foregroundStyle(CheinColor.textPrimary)
                                .padding(.horizontal, L06IMListMetric.tagGap)
                                .frame(minWidth: L06IMListMetric.badge, minHeight: L06IMListMetric.badge)
                                .background(CheinColor.swipePin, in: CheinRadius.continuous(CheinRadius.xs))
                                .fixedSize()
                        }
                    }
                    Image(systemName: "chevron.forward")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                        .accessibilityHidden(true)
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.vertical, L06IMListMetric.rowInset)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(CheinColor.settingsGround)
                .contentShape(Rectangle())
            }
            .buttonStyle(L06PressStyle())
            .accessibilityElement(children: .combine)
            .accessibilityLabel(Text(CheinCopy(zh: "消息请求，\(requests.count) 条", en: "Message requests, \(requests.count)").text(lang)))
            .accessibilityHint(Text(names))
            .accessibilityIdentifier("im.requests")
        }

        private var names: String {
            let list = requests.prefix(3).map { $0.title.text(lang) }.joined(separator: lang == .zh ? "、" : ", ")
            return lang == .zh ? "\(list) 想给你发消息" : "\(list) want to message you"
        }
    }

    /// One secondary line under the large title (R9: a label, not a paragraph).
    @MainActor
    struct Caption: View {
        var body: some View {
            L06Label(CheinCopy(zh: "接受前，对方看不到你是否已读", en: "They won't see that you've read it until you accept"), style: .subhead, color: CheinColor.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, L06BoxSwitch.top / 2)
                .padding(.bottom, CheinRadius.s)
        }
    }

    /// The decision bar that replaces the composer while a request is open (recipient side):
    /// 「name 想给你发消息」, white 接受 capsule (the one primary action), 删除 and 拉黑 below, 举报 as a link.
    @MainActor
    struct Decision: View {
        let name: String
        let accept: () -> Void
        let delete: () -> Void
        let block: () -> Void
        let report: () -> Void

        @Environment(\.cheinLang) private var lang

        var body: some View {
            VStack(spacing: CheinRadius.s) {
                L06Label(CheinCopy(zh: "\(name) 想给你发消息", en: "\(name) wants to message you"), style: .subhead, weight: .semibold, alignment: .center)
                    .frame(maxWidth: .infinity)
                L06Label(CheinCopy(zh: "接受后可以互发消息、图片和位置", en: "Accept to chat, share photos and locations"), style: .footnote, color: CheinColor.textSecondary, alignment: .center)
                    .frame(maxWidth: .infinity)
                Button(action: accept) {
                    L06Label(CheinCopy(zh: "接受", en: "Accept"), style: .body, weight: .semibold, color: CheinColor.primaryText, alignment: .center)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                        .background(CheinColor.primaryFill, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(L06PressStyle())
                .accessibilityIdentifier("im.request.accept")
                HStack(spacing: CheinRadius.s) {
                    secondary(CheinCopy(zh: "删除", en: "Delete"), role: .destructive, action: delete)
                    secondary(CheinCopy(zh: "拉黑", en: "Block"), role: .destructive, action: block)
                }
                Button(action: report) {
                    L06Label(CheinCopy(zh: "举报", en: "Report"), style: .footnote, weight: .semibold, color: CheinColor.textSecondary, alignment: .center)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side)
            .padding(.bottom, CheinRadius.xs)
            .frame(maxWidth: .infinity)
            .background(CheinColor.ground)
        }

        private func secondary(_ title: CheinCopy, role: ButtonRole, action: @escaping () -> Void) -> some View {
            Button(role: role, action: action) {
                L06Label(title, style: .subhead, weight: .semibold, color: CheinColor.destructive, alignment: .center)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    .background(CheinColor.surface, in: Capsule())
                    .contentShape(Capsule())
            }
            .buttonStyle(L06PressStyle())
        }
    }

    /// Sender side, above the composer: the one-message allowance, then the waiting state after it is used.
    @MainActor
    struct SenderNote: View {
        let sent: Bool

        var body: some View {
            HStack(spacing: CheinRadius.xs) {
                Image(systemName: sent ? "hourglass" : "envelope.badge")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(sent ? CheinColor.exploreQueue : CheinColor.textSecondary)
                    .accessibilityHidden(true)
                L06Label(sent
                         ? CheinCopy(zh: "已发送请求，对方接受后才能继续聊", en: "Request sent. You can keep chatting once they accept")
                         : CheinCopy(zh: "你们还不是好友，可先发一条文字消息", en: "You're not connected yet. You can send one text message"),
                         style: .footnote, color: CheinColor.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinRadius.xs)
            .accessibilityElement(children: .combine)
        }
    }
}

#Preview("消息请求 · decision bar") {
    VStack {
        Spacer()
        L06IMRequests.SenderNote(sent: false)
        L06IMRequests.Decision(name: "鹿鸣", accept: {}, delete: {}, block: {}, report: {})
    }
    .background(CheinColor.ground)
    .preferredColorScheme(.dark)
}
