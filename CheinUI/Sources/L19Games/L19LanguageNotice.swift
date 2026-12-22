import CheinDesign
import CheinRoute
import Foundation
import SwiftUI

// G9 (docs/games/GAME-HOST-1222.md): the city games are in Chinese only. With the app in English, the first time a
// game is opened a system alert says so before the game loads. Play remembers the answer for that game on this phone;
// Not now goes back and asks again next time. Never in Chinese, in a review nav state, or for play-session.

extension L19Copy {
    static let languageNoticeTitle = CheinCopy(zh: "这个游戏是中文的", en: "This game is in Chinese")
    static let languageNoticeMessage = CheinCopy(zh: "游戏本身还没有英文版。", en: "The game itself has no English version yet.")
    static let languageNoticePlay = CheinCopy(zh: "开始玩", en: "Play")
    static let languageNoticeNotNow = CheinCopy(zh: "以后再说", en: "Not now")
}

enum L19LanguageNotice {
    /// The game a page plays, as the answer is remembered: both orienteering pages are the same game.
    /// nil for every other page, play-session included (a real play is never asked).
    static func game(pageID: String) -> String? {
        switch pageID {
        case "monopoly", "city-fog": return pageID
        case "orienteering", "orient-world": return "orienteering"
        default: return nil
        }
    }

    /// True when the page should ask before the game loads.
    static func asks(pageID: String, state: String, lang: CheinLang, seen: (String) -> Bool) -> Bool {
        guard lang == .en, let game = game(pageID: pageID) else { return false }
        guard L19NavPhase.of(pageID: pageID, state: state) == nil else { return false }
        return !seen(game)
    }
}

/// Which games the player already chose Play for, kept in `UserDefaults` on this phone. Holds only a game name.
struct L19LanguageNoticeStore {
    let defaults: UserDefaults

    static func key(_ game: String) -> String { "local.game.languageNotice.\(game)" }

    func seen(_ game: String) -> Bool { defaults.bool(forKey: Self.key(game)) }

    func remember(_ game: String) { defaults.set(true, forKey: Self.key(game)) }
}

private enum L19LanguageNoticeStoreKey: EnvironmentKey {
    static var defaultValue: L19LanguageNoticeStore { L19LanguageNoticeStore(defaults: .standard) }
}

extension EnvironmentValues {
    var l19LanguageNoticeStore: L19LanguageNoticeStore {
        get { self[L19LanguageNoticeStoreKey.self] }
        set { self[L19LanguageNoticeStoreKey.self] = newValue }
    }
}

/// Wraps a city game page. While the notice is due, the game is not built (its web view does not load); the page
/// shows its plain ground under the system alert.
struct L19LanguageNoticeGate<Game: View>: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.l19LanguageNoticeStore) private var store
    /// nil in previews and the review host: their screenshots show the game, not the notice.
    @Environment(\.cheinSessionPage) private var sessionPage
    /// Play was chosen, or the game was already showing, on this visit (the store answers for later visits).
    @State private var cleared = false
    @State private var asking = true
    private let game: Game

    init(@ViewBuilder game: () -> Game) {
        self.game = game()
    }

    private var due: Bool {
        sessionPage != nil && !cleared && L19LanguageNotice.asks(pageID: model.pageID, state: model.state, lang: lang, seen: store.seen)
    }

    var body: some View {
        if due {
            CheinColor.settingsGround
                .ignoresSafeArea()
                .alert(L19Copy.languageNoticeTitle.text(lang), isPresented: $asking) {
                    Button(L19Copy.languageNoticePlay.text(lang)) {
                        if let name = L19LanguageNotice.game(pageID: model.pageID) { store.remember(name) }
                        cleared = true
                    }
                    Button(L19Copy.languageNoticeNotNow.text(lang), role: .cancel) {
                        model.back()
                    }
                } message: {
                    Text(L19Copy.languageNoticeMessage.text(lang))
                }
        } else {
            // Once the game is on screen it stays: a later language switch never swaps it for the notice.
            game.onAppear { cleared = true }
        }
    }
}
