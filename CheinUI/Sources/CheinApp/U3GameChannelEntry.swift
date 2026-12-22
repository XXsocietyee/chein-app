import CheinRoute
import L01Frame
import L19Games
import SwiftUI

/// The channel button of City Orienteering opens the app's channel page (L01Frame) with the game's own groups (L19Games)
/// and the team's chat (channel-chat). No lane can import another, so they meet here. Called once in `CheinApp.install`.
@MainActor
enum U3GameChannelEntry {
    static func install() {
        CheinCityShell.shared.channelPage = { visit in
            let lobby = L19CityLobbyModel.shared
            lobby.visit = visit
            // The app's own chat page, pushed in the channel page's stack: system back and edge swipe, links stay in the game.
            lobby.teamChat = { AnyView(CheinRoutedPage(id: "channel-chat", params: ["conversation": String($0), "kind": "team"])) }
            // The game may show the page outside the app root's environment, so the friend picker is handed over here too.
            return AnyView(L01GameChannel(visit: visit).modifier(U3SendToChatAppHost()))
        }
    }
}
