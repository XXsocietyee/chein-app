import SwiftUI
import CheinDesign
import CheinRoute

/// Previews for every state of the u3 chat (sample data only; never shipped as live content).
#if DEBUG
@MainActor
struct U3ChannelChatPreview: View {
    let kind: L06ChatView.Kind
    let state: String
    @StateObject private var session: L06Session

    init(kind: L06ChatView.Kind, state: String) {
        self.kind = kind
        self.state = state
        _session = StateObject(wrappedValue: L06Session(pageID: kind == .room ? "channel-chat" : "im-chat", state: state))
    }

    var body: some View {
        CheinNavigationRoot {
            U3ChannelChatView(kind: kind, route: L06Route(pageID: kind == .room ? "channel-chat" : "im-chat", state: state, params: kind == .room ? ["id": "c1"] : [:]))
        }
        .environmentObject(session)
        .preferredColorScheme(.dark)
    }
}

#Preview("群聊 · normal") { U3ChannelChatPreview(kind: .room, state: "normal") }
#Preview("群聊 · team") { U3ChannelChatPreview(kind: .room, state: "team") }
#Preview("群聊 · in the game") {
    U3TeamChat(conversationID: "c1", open: { _, _ in }) {
        Text(verbatim: "The host’s own controls")
            .font(.chein(.footnote))
            .foregroundStyle(CheinColor.textSecondary)
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
    }
    .cheinMessagesPreview(true)
    .preferredColorScheme(.dark)
}
#Preview("群聊 · loading") { U3ChannelChatPreview(kind: .room, state: "loading") }
#Preview("群聊 · empty") { U3ChannelChatPreview(kind: .room, state: "empty") }
#Preview("群聊 · error") { U3ChannelChatPreview(kind: .room, state: "error") }
#Preview("群聊 · muted") { U3ChannelChatPreview(kind: .room, state: "muted") }
#Preview("群聊 · readonly") { U3ChannelChatPreview(kind: .room, state: "readonly") }
#Preview("群聊 · banned") { U3ChannelChatPreview(kind: .room, state: "banned") }
#Preview("群聊 · not-member") { U3ChannelChatPreview(kind: .room, state: "not-member") }
#Preview("群聊 · ended") { U3ChannelChatPreview(kind: .room, state: "ended") }
#Preview("群聊 · failed") { U3ChannelChatPreview(kind: .room, state: "failed") }
#Preview("群聊 · offline") { U3ChannelChatPreview(kind: .room, state: "offline") }
#Preview("群聊 · keyboard") { U3ChannelChatPreview(kind: .room, state: "keyboard") }
#Preview("群聊 · signed-out") { U3ChannelChatPreview(kind: .room, state: "signed-out") }
#Preview("群聊 · poll-voted") { U3ChannelChatPreview(kind: .room, state: "poll-voted") }
#Preview("群聊 · menu") { U3ChannelChatPreview(kind: .room, state: "menu") }
#Preview("群聊 · slow") { U3ChannelChatPreview(kind: .room, state: "slow") }
#Preview("聊天 · normal") { U3ChannelChatPreview(kind: .direct, state: "normal") }
#Preview("聊天 · loading") { U3ChannelChatPreview(kind: .direct, state: "loading") }
#Preview("聊天 · empty") { U3ChannelChatPreview(kind: .direct, state: "empty") }
#Preview("聊天 · error") { U3ChannelChatPreview(kind: .direct, state: "error") }
#Preview("聊天 · missing") { U3ChannelChatPreview(kind: .direct, state: "missing") }
#Preview("聊天 · ended") { U3ChannelChatPreview(kind: .direct, state: "ended") }
#Preview("聊天 · no-permission") { U3ChannelChatPreview(kind: .direct, state: "no-permission") }
#Preview("聊天 · blocked") { U3ChannelChatPreview(kind: .direct, state: "blocked") }
#Preview("聊天 · failed") { U3ChannelChatPreview(kind: .direct, state: "failed") }
#Preview("聊天 · offline") { U3ChannelChatPreview(kind: .direct, state: "offline") }
#Preview("聊天 · keyboard") { U3ChannelChatPreview(kind: .direct, state: "keyboard") }
#Preview("聊天 · load-more") { U3ChannelChatPreview(kind: .direct, state: "load-more") }
#Preview("聊天 · system") { U3ChannelChatPreview(kind: .direct, state: "system") }
#Preview("聊天 · signed-out") { U3ChannelChatPreview(kind: .direct, state: "signed-out") }
#Preview("聊天 · review") { U3ChannelChatPreview(kind: .direct, state: "review") }
#Preview("聊天 · review-loading") { U3ChannelChatPreview(kind: .direct, state: "review-loading") }
#Preview("聊天 · review-error") { U3ChannelChatPreview(kind: .direct, state: "review-error") }
#Preview("聊天 · routes-loading") { U3ChannelChatPreview(kind: .direct, state: "routes-loading") }
#Preview("聊天 · routes-error") { U3ChannelChatPreview(kind: .direct, state: "routes-error") }
#Preview("聊天 · invite") { U3ChannelChatPreview(kind: .direct, state: "invite") }
#Preview("聊天 · invite-open") { U3ChannelChatPreview(kind: .direct, state: "invite-open") }
#Preview("聊天 · menu") { U3ChannelChatPreview(kind: .direct, state: "menu") }
#Preview("群聊 · poll-closed") { U3ChannelChatPreview(kind: .room, state: "poll-closed") }
#Preview("群聊 · photo-states") { U3ChannelChatPreview(kind: .room, state: "photo-states") }
#Preview("群聊 · cards") { U3ChannelChatPreview(kind: .room, state: "cards") }
#Preview("群聊 · jump") { U3ChannelChatPreview(kind: .room, state: "jump") }
#Preview("聊天 · pending") { U3ChannelChatPreview(kind: .direct, state: "pending") }
#Preview("聊天 · photo-states") { U3ChannelChatPreview(kind: .direct, state: "photo-states") }
#Preview("聊天 · cards") { U3ChannelChatPreview(kind: .direct, state: "cards") }
#Preview("聊天 · jump") { U3ChannelChatPreview(kind: .direct, state: "jump") }
#Preview("聊天 · AX5") { U3ChannelChatPreview(kind: .direct, state: "normal").dynamicTypeSize(.accessibility5) }
#Preview("聊天 · English") { U3ChannelChatPreview(kind: .direct, state: "normal").environment(\.cheinLang, .en) }
#Preview("群聊 · AX5") { U3ChannelChatPreview(kind: .room, state: "normal").dynamicTypeSize(.accessibility5) }
#Preview("群聊 · English") { U3ChannelChatPreview(kind: .room, state: "normal").environment(\.cheinLang, .en) }
#endif
