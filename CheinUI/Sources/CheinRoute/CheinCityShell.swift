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
        /// Where the player is in the story, as last read when the screen changed; nil until a story runs.
        public let story: CheinCityStory?
        public let show: @MainActor (Screen) -> Void

        public init(pageID: String, lang: CheinLang, story: CheinCityStory? = nil, show: @escaping @MainActor (Screen) -> Void) {
            self.pageID = pageID
            self.lang = lang
            self.story = story
            self.show = show
        }
    }

    public struct Slots {
        public let messages: @MainActor (Visit) -> AnyView
        public let pet: @MainActor (Visit) -> AnyView
        /// The in-game channel button at the end of the bar; nil shows none.
        public let channel: (@MainActor (Visit) -> AnyView)?
        /// Drawn right under the bar over all three screens, e.g. an invitation that arrives; nil draws nothing. It takes
        /// touches only where it draws.
        public let notice: (@MainActor (Visit) -> AnyView)?
    }

    @Published public private(set) var slots: Slots?
    /// Swiping off Story from the left or right edge of the screen (owner, 12-22). Tried on a simulator over the map, the
    /// dice and the pet: no piece got stuck. The control in the bar works either way.
    @Published public var storyEdgeSwipe = true
    /// Something in front of the three screens wants the game paused, e.g. the channel sheet. See `cheinHoldsCityGame`.
    @Published public private(set) var held = false
    /// The screen that has settled in the open visit; nil while no visit is open. The messages lane tells its chat from this
    /// whether it is on screen (the pager keeps all three screens in memory).
    @Published public private(set) var showing: Screen?

    init() {}

    /// The same pause as behind the messages and pet screens. The game goes on when nothing holds it and Story is showing.
    public func hold(_ on: Bool) {
        if held != on { held = on }
    }

    /// Set by the game shell when a screen settles, and to nil when the visit closes. Publishes only a change.
    public func setShowing(_ screen: Screen?) {
        if showing != screen { showing = screen }
    }

    /// Called at launch by the lane that owns the two side screens. May be called again, e.g. with the channel once the
    /// server allows it: a visit that is open keeps its game page.
    public func fill(
        messages: @escaping @MainActor (Visit) -> AnyView,
        pet: @escaping @MainActor (Visit) -> AnyView,
        channel: (@MainActor (Visit) -> AnyView)? = nil,
        notice: (@MainActor (Visit) -> AnyView)? = nil
    ) {
        slots = Slots(messages: messages, pet: pet, channel: channel, notice: notice)
    }
}

public extension View {
    /// Pauses the city game while `on`, e.g. on the channel button: `.cheinHoldsCityGame(while: sheetIsOpen)`. Lets go by
    /// itself when this view goes away, so a visit can never stay paused because a sheet was forgotten.
    func cheinHoldsCityGame(while on: Bool) -> some View {
        onChange(of: on, initial: true) { CheinCityShell.shared.hold(on) }
            .onDisappear { CheinCityShell.shared.hold(false) }
    }
}

/// Pure rules of the shell. Tested in CheinRouteTests/CheinCityShellTests.
public enum CheinCityShellRules {
    /// Only City Orienteering has the three screens. Monopoly and Mist stay single; a real play (`play-session`) has its own page.
    public static func hosts(_ pageID: String) -> Bool {
        pageID == "orienteering" || pageID == "orient-world"
    }

    /// The game drags maps, dice, pictures and the pet, and only some of its pieces recover from a cancelled touch, so no
    /// swipe starts in the middle of Story: the control in the bar or, when allowed, the edge changes the screen.
    public static func swipes(from screen: CheinCityShell.Screen, edgeSwipe: Bool = false) -> Bool {
        screen != .story || edgeSwipe
    }

    /// How wide the strip at each side of Story is where an edge swipe starts. The game's own controls begin at 16 pt.
    public static let edge: CGFloat = 16

    /// The screen a swipe reaches, in the order of the bar.
    public static func neighbor(of screen: CheinCityShell.Screen, forward: Bool, edgeSwipe: Bool = false) -> CheinCityShell.Screen? {
        guard swipes(from: screen, edgeSwipe: edgeSwipe), let at = CheinCityShell.Screen.allCases.firstIndex(of: screen) else { return nil }
        let next = forward ? at + 1 : at - 1
        return CheinCityShell.Screen.allCases.indices.contains(next) ? CheinCityShell.Screen.allCases[next] : nil
    }

    /// True when going from `old` to `new` moves towards the end of the bar.
    public static func isForward(from old: CheinCityShell.Screen, to new: CheinCityShell.Screen) -> Bool {
        let all = CheinCityShell.Screen.allCases
        return (all.firstIndex(of: new) ?? 0) >= (all.firstIndex(of: old) ?? 0)
    }

    /// The game runs only while its own screen has settled and nothing holds it; a swipe that is let go early changes nothing.
    public static func gameRuns(settled screen: CheinCityShell.Screen, held: Bool = false) -> Bool {
        screen == .story && !held
    }
}
