import SwiftUI
import CheinDesign

// u3 · im-requests state `waiting` (and `declined-silent`, identical on purpose): the sender's chat after the one
// request message. Picture, name, city, the one sent message, 对方接受后可以继续聊, and a locked field 等待X接受 in
// place of the composer. ⋯ = 撤回请求 / 拉黑 (each confirmed with an alert). Same rule as ChatView's `gateSent == true`
// (L06IMRequests.SenderNote): nothing more can be sent until they accept. The chat page itself belongs to im-chat.

@MainActor
struct U3ImRequestsWaiting: View {
    let params: [String: String]

    @EnvironmentObject private var session: L06Session
    @Environment(\.cheinLang) private var lang
    @ScaledMetric(relativeTo: .body) private var picture: CGFloat = 92
    @State private var confirmWithdraw = false
    @State private var confirmBlock = false

    private var name: String { params["name"] ?? "林夕" }
    private var letter: String { params["letter"] ?? (params["name"] == nil ? "夕" : String(name.prefix(1))) }
    private var city: String? { params["city"] ?? (params["name"] == nil ? "上海" : nil) }
    private var text: String { params["text"] ?? U3ImNewSamples.draft }
    private var time: String { params["time"] ?? "21:10" }

    var body: some View {
        L06Page(title: CheinCopy(zh: name, en: name), large: false, trailing: { menu }) {
            ScrollView {
                VStack(spacing: 0) {
                    U3ImNewAvatar(letter: letter, size: picture)
                        .padding(.top, CheinSpace.sectionTop * 2)
                    Text(name)
                        .font(.chein(.title2, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .padding(.top, CheinRadius.s + 2)
                    if let city {
                        Text(city)
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinColor.textSecondary)
                    }
                    Text(CheinCopy(zh: "今天 \(time)", en: "Today \(time)").text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textSecondary)
                        .padding(.top, CheinSpace.sectionTop * 2)
                        .padding(.bottom, CheinRadius.xs)
                    bubble
                    L06Label(CheinCopy(zh: "对方接受后可以继续聊", en: "You can keep chatting once they accept"), style: .caption, color: CheinColor.textSecondary, alignment: .center)
                        .padding(.top, CheinSpace.side + 2)
                }
                .frame(maxWidth: .infinity)
                .padding(.horizontal, CheinRadius.s)
            }
            .defaultScrollAnchor(.bottom)
            .safeAreaInset(edge: .bottom) { lockedField }
        }
        .alert(CheinCopy(zh: "撤回请求？", en: "Withdraw request?").text(lang), isPresented: $confirmWithdraw) {
            Button(CheinCopy(zh: "撤回", en: "Withdraw").text(lang), role: .destructive) {
                session.back()
                session.toast("已撤回请求", "Request withdrawn")
            }
            Button(CheinCopy(zh: "取消", en: "Cancel").text(lang), role: .cancel) {}
        } message: {
            Text(CheinCopy(zh: "对方将看不到这条消息。", en: "They won't see this message.").text(lang))
        }
        .alert(CheinCopy(zh: "拉黑\(name)？", en: "Block \(name)?").text(lang), isPresented: $confirmBlock) {
            Button(CheinCopy(zh: "拉黑", en: "Block").text(lang), role: .destructive) {
                session.back()
                session.toast("已拉黑", "Blocked", haptic: .warning)
            }
            Button(CheinCopy(zh: "取消", en: "Cancel").text(lang), role: .cancel) {}
        } message: {
            Text(CheinCopy(zh: "拉黑后，对方将无法给你发消息，也看不到你的动态。", en: "Once blocked, they can't message you or see your updates.").text(lang))
        }
    }

    private var menu: some View {
        Menu {
            Button { confirmWithdraw = true } label: {
                Label(CheinCopy(zh: "撤回请求", en: "Withdraw request").text(lang), systemImage: "arrow.uturn.backward")
            }
            Button(role: .destructive) { confirmBlock = true } label: {
                Label(CheinCopy(zh: "拉黑", en: "Block").text(lang), systemImage: "hand.raised")
            }
        } label: {
            Image(systemName: "ellipsis")
        }
        .accessibilityLabel(Text(CheinCopy(zh: "更多", en: "More").text(lang)))
    }

    /// The one sent message: my side, white bubble, time and a single check (sent, not read).
    private var bubble: some View {
        HStack {
            Spacer(minLength: CheinSpace.sectionTop * 2)
            VStack(alignment: .trailing, spacing: 2) {
                Text(text)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.primaryText)
                    .frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: 3) {
                    Text(time)
                    Image(systemName: "checkmark").accessibilityHidden(true)
                }
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.primaryText.opacity(0.6))
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, CheinRadius.s)
            .padding(.vertical, CheinRadius.xs - 1)
            .background(CheinColor.primaryFill, in: UnevenRoundedRectangle(topLeadingRadius: 18, bottomLeadingRadius: 18, bottomTrailingRadius: 6, topTrailingRadius: 18, style: .continuous))
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(CheinCopy(zh: "你发送的请求：\(text)，\(time)，已发送", en: "Your request: \(text), \(time), sent").text(lang)))
    }

    /// The composer is locked and says what it is waiting for.
    private var lockedField: some View {
        Text(CheinCopy(zh: "等待\(name)接受", en: "Waiting for \(name) to accept").text(lang))
            .font(.chein(.body))
            .foregroundStyle(CheinColor.textTertiary)
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            .background(CheinColor.surface, in: Capsule())
            .overlay { Capsule().strokeBorder(CheinColor.separator, lineWidth: 0.5) }
            .padding(.horizontal, CheinRadius.s)
            .padding(.bottom, CheinRadius.xs)
            .accessibilityAddTraits(.isStaticText)
            .accessibilityHint(Text(CheinCopy(zh: "对方接受前不能再发消息", en: "You can't send more until they accept").text(lang)))
    }
}
