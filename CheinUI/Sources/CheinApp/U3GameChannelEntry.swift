import CheinDesign
import CheinRoute
import L01Frame
import L06Messages
import L19Games
import SwiftUI

/// The channel button of City Orienteering opens the app's channel page (L01Frame) with the game's own groups (L19Games)
/// and the team's chat (L06Messages). No lane can import another, so they meet here. Called once in `CheinApp.install`.
@MainActor
enum U3GameChannelEntry {
    static func install() {
        CheinCityShell.shared.channelPage = { visit in
            let lobby = L19CityLobbyModel.shared
            lobby.visit = visit
            lobby.teamChat = { AnyView(U3GameTeamChat(conversationID: $0)) }
            // The page lies over the game, so the friend picker of its share sheet has to open from here, not from the root.
            return AnyView(L01GameChannel(visit: visit).modifier(U3SendToChatAppHost()))
        }
    }
}

/// 队伍频道, pushed inside the game's channel page.
struct U3GameTeamChat: View {
    let conversationID: Int
    @State private var next: Page?

    private struct Page: Hashable, Identifiable {
        let id: String
        let params: [String: String]
    }

    var body: some View {
        U3TeamChat(conversationID: String(conversationID), kind: .team, open: { next = Page(id: $0, params: $1) }) { EmptyView() }
            .navigationTitle(Text(verbatim: title))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .navigationDestination(item: $next) { CheinRoutedPage(id: $0.id, params: $0.params) }
    }

    @Environment(\.cheinLang) private var lang
    private var title: String { CheinCopy(zh: "队伍频道", en: "Team channel").text(lang) }
}
