import CheinDesign
import CheinRoute
import SwiftUI

/// G3: asks before a game page ends another paused game (`打开「…」会结束暂停中的「…」。`), whatever opened the page: a
/// chein:// link, a ticket or a list. A list may ask first with `CheinPausedGameSwitch`; the paused game is then
/// already ended and this gate shows the game at once. While it asks, the new game is not built, so nothing ends
/// before the player chose 打开.
struct L19PausedGameGate<Game: View>: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    /// nil in previews and the review host: their screenshots show the game, not the question.
    @Environment(\.cheinSessionPage) private var sessionPage
    /// 打开 was chosen, or the game was already showing, on this visit.
    @State private var cleared = false
    @State private var asking = true
    private let game: Game

    init(@ViewBuilder game: () -> Game) {
        self.game = game()
    }

    private var prompt: CheinCopy? {
        #if canImport(WebKit)
        // Monopoly's nav review states are never kept (L19GameShell.monopolyNav), so opening one ends nothing.
        let nav = model.pageID == "monopoly" ? L19NavPhase.of(pageID: model.pageID, state: model.state)?.rawValue : nil
        guard sessionPage != nil, !cleared, L19GameKeep.keeps(pageID: model.pageID, navPhase: nav) else { return nil }
        return CheinGamePause.switchPrompt(opening: model.pageID, paused: L19GameKeeper.shared.keptPage)
        #else
        return nil
        #endif
    }

    var body: some View {
        if let prompt {
            CheinColor.settingsGround
                .ignoresSafeArea()
                .alert(prompt.text(lang), isPresented: $asking) {
                    Button(CheinGamePause.open.text(lang)) {
                        #if canImport(WebKit)
                        L19GameKeeper.shared.drop()
                        #endif
                        cleared = true
                    }
                    Button(CheinGamePause.cancel.text(lang), role: .cancel) {
                        model.back()
                    }
                }
        } else {
            game.onAppear { cleared = true }
        }
    }
}
