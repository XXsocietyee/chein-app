import CheinDesign
import CheinRoute
import SwiftUI

/// A team's chat for a screen that brings its own bar: the messages page beside the game (消息 · 故事 · 宠物).
///
/// The app target passes it into the game's container, so the game modules never import L06Messages:
///
///     U3TeamChat(conversationID: id, open: { page, params in … }) { FourSignals() }
///
/// - It draws no bar, no title and no back button. It has no sideways gesture: those belong to the pager.
/// - `above` sits over the input (the host's ready-made signals).
/// - It never navigates by itself. A tap on a person, a theme or a place calls `open`, and the host decides how to show
///   that page without leaving the game.
/// - Until the live chat is connected, a release build says that messages are unavailable, like the other chat pages.
@MainActor
public struct U3TeamChat: View {
    private let conversationID: String
    private let open: (_ pageID: String, _ params: [String: String]) -> Void
    private let above: AnyView
    @StateObject private var session: L06Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.l06Presentation) private var presentation

    public init<Above: View>(
        conversationID: String,
        open: @escaping (_ pageID: String, _ params: [String: String]) -> Void,
        @ViewBuilder above: () -> Above
    ) {
        self.conversationID = conversationID
        self.open = open
        self.above = AnyView(above())
        _session = StateObject(wrappedValue: L06Session(pageID: "channel-chat", state: "team", params: ["channel": conversationID, "team": "1"]))
    }

    public var body: some View {
        Group {
            if presentation.unavailableTitle(for: "channel-chat") != nil {
                L06Status(
                    title: CheinCopy(zh: "消息功能暂不可用", en: "Messaging is currently unavailable"),
                    detail: CheinCopy(zh: "当前无法连接到会话，不能查看或发送消息。", en: "You can’t view or send messages here right now.")
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .safeAreaInset(edge: .bottom, spacing: 0) { above }
            } else {
                U3ChannelChatView(
                    kind: .room,
                    route: L06Route(pageID: "channel-chat", state: "team", params: ["channel": conversationID, "team": "1"]),
                    embedded: true,
                    above: above
                )
                .overlay { L06Chrome() }
            }
        }
        .environmentObject(session)
        .cheinHaptic(session.haptic, trigger: session.hapticTick)
        .id(conversationID)
        .onAppear { session.lang = lang }
        .onChange(of: lang) { _, new in session.lang = new }
        .onChange(of: session.stack.count) { _, count in
            guard count > 1, let route = session.stack.last else { return }
            session.stack = Array(session.stack.prefix(1))
            open(route.pageID, route.routedParams)
        }
    }
}
