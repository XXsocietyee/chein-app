import CheinDesign
import SwiftUI

/// G3: the city game (城市大富翁, 城市迷雾, 城市定向) that is paused in memory, if any.
///
/// `L19GameKeeper` (L19Games) keeps at most one paused game and publishes its page id here, so the game lists can say
/// 继续 / Continue (the TestFlight list in 关于 first; the roam-tab tickets read the same value). Memory only: the
/// paused game ends when the app is closed.
@MainActor
public final class CheinPausedGame: ObservableObject {
    public static let shared = CheinPausedGame()

    /// The paused page (`monopoly`, `city-fog`, `orienteering` or `orient-world`), nil when nothing is paused.
    @Published public private(set) var pageID: String?

    /// Set by L19GameKeeper: re-checks the paused game (account still the same) when a list shows it.
    private var onRefresh: () -> Void = {}
    /// Set by L19GameKeeper: ends the paused game.
    private var onEnd: () -> Void = {}

    init() {}

    /// Called by L19GameKeeper only.
    public func publish(_ pageID: String?) {
        if self.pageID != pageID { self.pageID = pageID }
    }

    /// Lets the keeper answer `refresh()` and `end()`. Called by L19GameKeeper only.
    public func attach(refresh: @escaping () -> Void, end: @escaping () -> Void) {
        onRefresh = refresh
        onEnd = end
    }

    /// A list that shows 继续 calls this when it appears: a paused game of another account is dropped first.
    public func refresh() {
        onRefresh()
    }

    /// Ends the paused game (the player chose to open another one).
    public func end() {
        onEnd()
    }
}

/// Pure rules and copy for the paused game. Tested in CheinRouteTests/CheinPausedGameTests.
public enum CheinGamePause {
    public static let continueLabel = CheinCopy(zh: "继续", en: "Continue")
    public static let open = CheinCopy(zh: "打开", en: "Open")
    public static let cancel = CheinCopy(zh: "取消", en: "Cancel")

    /// zz-games.js titles (i18n.js English), as L19GameFile.title.
    public static func title(of pageID: String) -> CheinCopy? {
        switch pageID {
        case "monopoly": return CheinCopy(zh: "城市大富翁", en: "City Monopoly")
        case "city-fog": return CheinCopy(zh: "城市迷雾", en: "City Mist")
        case "orienteering", "orient-world": return CheinCopy(zh: "城市定向", en: "City Orienteering")
        default: return nil
        }
    }

    /// Both orienteering pages load the same game, so one continues the other.
    public static func game(of pageID: String) -> String {
        pageID == "orient-world" ? "orienteering" : pageID
    }

    /// True when the row of `pageID` should say 继续 / Continue.
    public static func continues(_ pageID: String, paused: String?) -> Bool {
        guard let paused else { return false }
        return game(of: paused) == game(of: pageID)
    }

    /// The question to ask before opening `next`, or nil when opening it ends nothing.
    public static func switchPrompt(opening next: String, paused: String?) -> CheinCopy? {
        guard let paused, !continues(next, paused: paused), let opening = title(of: next), let ending = title(of: paused) else { return nil }
        return CheinCopy(
            zh: "打开「\(opening.zh)」会结束暂停中的「\(ending.zh)」。",
            en: "Opening \(opening.en) ends your paused \(ending.en) game."
        )
    }
}

/// Asks before a game list opens a game that would end the paused one (system alert: 打开 / Open, 取消 / Cancel).
/// Set `opening` to the page the player tapped; `open` runs when nothing is paused or the player chose 打开.
public struct CheinPausedGameSwitch: ViewModifier {
    @Binding var opening: String?
    let lang: CheinLang
    let open: (String) -> Void
    @ObservedObject private var paused = CheinPausedGame.shared

    public init(opening: Binding<String?>, lang: CheinLang, open: @escaping (String) -> Void) {
        _opening = opening
        self.lang = lang
        self.open = open
    }

    private var prompt: CheinCopy? {
        guard let opening else { return nil }
        return CheinGamePause.switchPrompt(opening: opening, paused: paused.pageID)
    }

    public func body(content: Content) -> some View {
        content
            .onChange(of: opening) { _, next in
                // Nothing would end: open at once, no question.
                guard let next, CheinGamePause.switchPrompt(opening: next, paused: paused.pageID) == nil else { return }
                opening = nil
                open(next)
            }
            .alert(
                Text(prompt?.text(lang) ?? ""),
                isPresented: Binding(get: { prompt != nil }, set: { if !$0 { opening = nil } })
            ) {
                Button(CheinGamePause.open.text(lang)) {
                    guard let next = opening else { return }
                    opening = nil
                    paused.end()
                    open(next)
                }
                Button(CheinGamePause.cancel.text(lang), role: .cancel) { opening = nil }
            }
    }
}
