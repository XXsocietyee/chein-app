import CheinDesign
import CheinRoute
import SwiftUI

/// A chat for a screen that brings its own bar: the messages page beside the game (消息 · 故事 · 宠物).
/// A team's chat unless `kind` says otherwise. When the conversation changes, give the view a new `.id`.
///
/// The app target passes it into the game's container, so the game modules never import L06Messages:
///
///     U3TeamChat(conversationID: id, open: { page, params in … }) { HostControls() }
///
/// - It draws no bar, no title and no back button. It has no sideways gesture: those belong to the pager.
/// - `above` sits over the input (the host's own controls).
/// - It never navigates by itself. A tap on a person, a theme or a place calls `open`, and the host decides how to show
///   that page without leaving the game.
/// - With the live chat registered (`U3ChatLiveData`) and a server conversation id, it shows that conversation's real
///   messages. Otherwise a release build says that messages are unavailable, like the other chat pages.
/// - A team's chat never shows places or routes (the game's clues and places stay in the game).
@MainActor
public struct U3TeamChat: View {
    /// `team`: no leave and no manage actions, its info page opens in the team state. `group`: a club's or a friends' group.
    /// `person`: one to one; mute, report and block sit beside the name.
    public enum Kind: Sendable { case team, group, person }

    private let route: L06Route
    private let kind: Kind
    private let open: (_ pageID: String, _ params: [String: String]) -> Void
    private let above: AnyView
    /// A server conversation id with the live chat registered.
    private let isLive: Bool
    /// False while the pager keeps this page mounted off screen: no re-read and no read mark then.
    private let isVisible: Bool
    @StateObject private var session: L06Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.l06Presentation) private var presentation

    public init<Above: View>(
        conversationID: String,
        kind: Kind = .team,
        isVisible: Bool = true,
        open: @escaping (_ pageID: String, _ params: [String: String]) -> Void,
        @ViewBuilder above: () -> Above
    ) {
        self.kind = kind
        self.isVisible = isVisible
        let page = kind == .person ? "im-chat" : "channel-chat"
        let state = kind == .team ? "team" : "normal"
        var params: [String: String] = switch kind {
        case .team: ["channel": conversationID, "team": "1"]
        case .group: ["channel": conversationID]
        case .person: ["id": conversationID]
        }
        let live = (Int(conversationID) ?? 0) > 0 && U3ChatLive.data?.isSignedIn == true
        if live { params["conversation"] = conversationID }
        isLive = live
        route = L06Route(pageID: page, state: state, params: params)
        self.open = open
        self.above = AnyView(above())
        _session = StateObject(wrappedValue: L06Session(pageID: page, state: state, params: params))
    }

    public var body: some View {
        Group {
            if !isLive, presentation.unavailableTitle(for: route.pageID) != nil {
                L06Status(
                    title: CheinCopy(zh: "消息功能暂不可用", en: "Messaging is currently unavailable"),
                    detail: CheinCopy(zh: "当前无法连接到会话，不能查看或发送消息。", en: "You can’t view or send messages here right now.")
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .safeAreaInset(edge: .bottom, spacing: 0) { above }
            } else {
                U3ChannelChatView(
                    kind: kind == .person ? .direct : .room,
                    route: route,
                    embedded: true,
                    above: above,
                    visible: isVisible
                )
                .overlay { L06Chrome() }
            }
        }
        .environmentObject(session)
        .cheinHaptic(session.haptic, trigger: session.hapticTick)
        .onAppear { session.lang = lang }
        .onChange(of: lang) { _, new in session.lang = new }
        .onChange(of: session.stack.count) { _, count in
            guard count > 1, let route = session.stack.last else { return }
            session.stack = Array(session.stack.prefix(1))
            open(route.pageID, route.routedParams)
        }
    }
}
