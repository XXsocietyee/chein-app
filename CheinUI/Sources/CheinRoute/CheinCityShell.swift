import CheinDesign
import SwiftUI

/// The three screens of City Orienteering (owner, 12-22): 消息 · 故事 · 宠物. Story is the owner's finished game page,
/// unchanged; L19Games holds it (`L19CityPager`). The messages and pet screens belong to other lanes, which L19Games
/// cannot import, so they are supplied here. While nobody supplies them the game opens as a single screen, as before.
@MainActor
public final class CheinCityShell: ObservableObject {
    public static let shared = CheinCityShell()

    public enum Screen: String, CaseIterable, Identifiable, Sendable {
        case messages, story, pet

        public nonisolated var id: String { rawValue }

        public nonisolated var title: CheinCopy {
            switch self {
            case .messages: return CheinCopy(zh: "消息", en: "Messages")
            case .story: return CheinCopy(zh: "故事", en: "Story")
            case .pet: return CheinCopy(zh: "宠物", en: "Pet")
            }
        }
    }

    /// What a supplied screen knows about the visit, and how it moves the player to another screen.
    public struct Visit {
        /// `orienteering` or `orient-world`.
        public let pageID: String
        public let lang: CheinLang
        public let show: @MainActor (Screen) -> Void

        public init(pageID: String, lang: CheinLang, show: @escaping @MainActor (Screen) -> Void) {
            self.pageID = pageID
            self.lang = lang
            self.show = show
        }
    }

    public struct Slots {
        public let messages: @MainActor (Visit) -> AnyView
        public let pet: @MainActor (Visit) -> AnyView
        /// The in-game channel button at the end of the bar; nil shows none.
        public let channel: (@MainActor (Visit) -> AnyView)?
    }

    @Published public private(set) var slots: Slots?

    init() {}

    /// Called once at launch by the lane that owns the two side screens.
    public func fill(
        messages: @escaping @MainActor (Visit) -> AnyView,
        pet: @escaping @MainActor (Visit) -> AnyView,
        channel: (@MainActor (Visit) -> AnyView)? = nil
    ) {
        slots = Slots(messages: messages, pet: pet, channel: channel)
    }
}

/// Pure rules of the shell. Tested in CheinRouteTests/CheinCityShellTests.
public enum CheinCityShellRules {
    /// Only City Orienteering has the three screens. Monopoly and Mist stay single; a real play (`play-session`) has its own page.
    public static func hosts(_ pageID: String) -> Bool {
        pageID == "orienteering" || pageID == "orient-world"
    }

    /// The game drags maps, dice, pictures and the pet, and only some of its pieces recover from a cancelled touch, so no
    /// swipe starts on Story: the control in the bar changes the screen.
    public static func swipes(from screen: CheinCityShell.Screen) -> Bool {
        screen != .story
    }

    /// The screen a swipe reaches, in the order of the bar.
    public static func neighbor(of screen: CheinCityShell.Screen, forward: Bool) -> CheinCityShell.Screen? {
        guard swipes(from: screen), let at = CheinCityShell.Screen.allCases.firstIndex(of: screen) else { return nil }
        let next = forward ? at + 1 : at - 1
        return CheinCityShell.Screen.allCases.indices.contains(next) ? CheinCityShell.Screen.allCases[next] : nil
    }

    /// True when going from `old` to `new` moves towards the end of the bar.
    public static func isForward(from old: CheinCityShell.Screen, to new: CheinCityShell.Screen) -> Bool {
        let all = CheinCityShell.Screen.allCases
        return (all.firstIndex(of: new) ?? 0) >= (all.firstIndex(of: old) ?? 0)
    }

    /// The game runs only while its own screen has settled; a swipe that is let go early changes nothing.
    public static func gameRuns(settled screen: CheinCityShell.Screen) -> Bool {
        screen == .story
    }
}
