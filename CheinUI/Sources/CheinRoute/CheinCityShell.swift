import CheinDesign
import Foundation
import SwiftUI

/// City Orienteering inside the app (owner, 12-22): the owner's finished game page, unchanged, and one button over it that
/// opens the channel as a full page. The pet has its own button inside the game. The game stays loaded under the page and
/// pauses while something holds it.
@MainActor
public final class CheinCityShell: ObservableObject {
    public static let shared = CheinCityShell()

    /// What the channel page gets from the game it opens over.
    public struct Visit {
        /// `orienteering` or `orient-world`.
        public let pageID: String
        public let lang: CheinLang
        /// Closes the channel page; the game goes on from the same point.
        public let close: @MainActor () -> Void
        /// Closes the channel page and opens the app's sign-in; the page opens again once the player has signed in.
        public let signIn: @MainActor () -> Void

        public init(
            pageID: String, lang: CheinLang, close: @escaping @MainActor () -> Void = {}, signIn: @escaping @MainActor () -> Void = {}
        ) {
            self.pageID = pageID
            self.lang = lang
            self.close = close
            self.signIn = signIn
        }
    }

    /// The page behind the channel button, when it belongs to a module that L19Games cannot import. Set once in
    /// `CheinApp.install`, like `CheinGameReportEntry.sheet`; nil shows `L19CityChannel`. The page brings its own close button
    /// (`visit.close`) and its own navigation stack, and no tab bar: it lies over the game as a full page.
    public var channelPage: (@MainActor (Visit) -> AnyView)?

    /// Something in front of the game wants it paused, e.g. the channel page. See `cheinHoldsCityGame`.
    @Published public private(set) var held = false
    private var holders: Set<UUID> = []

    init() {}

    /// Each holder lets go for itself only: a question that goes away under the channel page must not start the game again.
    func hold(_ on: Bool, by holder: UUID) {
        if on { holders.insert(holder) } else { holders.remove(holder) }
        let now = !holders.isEmpty
        if held != now { held = now }
    }
}

public extension View {
    /// Pauses the city game while `on` and while this view is on screen, e.g. on a full page: `.cheinHoldsCityGame(while: true)`.
    /// Lets go by itself when the view goes away, so a visit can never stay paused because something was forgotten.
    func cheinHoldsCityGame(while on: Bool) -> some View {
        modifier(CheinCityHold(on: on))
    }
}

private struct CheinCityHold: ViewModifier {
    let on: Bool
    @State private var holder = UUID()

    func body(content: Content) -> some View {
        content
            .onAppear { CheinCityShell.shared.hold(on, by: holder) }
            .onChange(of: on) { CheinCityShell.shared.hold(on, by: holder) }
            .onDisappear { CheinCityShell.shared.hold(false, by: holder) }
    }
}

/// Pure rules of the shell. Tested in CheinRouteTests/CheinCityShellTests.
public enum CheinCityShellRules {
    /// Only City Orienteering has the channel button. Monopoly and Mist have none; a real play (`play-session`) keeps its 队伍 button.
    public static func hosts(_ pageID: String) -> Bool {
        pageID == "orienteering" || pageID == "orient-world"
    }
}
