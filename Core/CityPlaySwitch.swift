import Foundation

/// City play (owner 12-22): the radio episode, its nearby two-phone mode (附近双机), the local story studio and
/// the team-chat 队伍协作 entry sit behind this one switch. It is compiled: on in Debug, off in Release, the same
/// way `PlayKitPilotGate` and the other `#if DEBUG` entries are. No launch argument, defaults value or server flag
/// turns it on in Release. With it off the app never builds an entry, so there is no row, button, gap or route.
/// Call sites check `admits` and hand nil to the optional environment value or closure (the home row and the
/// chat button hide on nil).
public enum CityPlaySwitch {
    /// The places the switch covers. Each one is only an entry; everything behind it hangs off that entry.
    public enum Surface: String, CaseIterable, Sendable {
        /// Home row 零点以前的回声 (`\.localEpisode` in `QuestifyApp`).
        case radioRow
        /// 附近双机 inside the radio and the studio's duet scene (`RadioDuet`).
        case nearbyDuet
        /// 创作与试玩, the local story studio (`LocalStoryStudioView`).
        case localStudio
        /// 队伍协作 in a team chat (`teamChannelDestination` in `SessionIMExpandedContext`).
        case teamCollaboration
    }

    #if DEBUG
    public static let compiledOn = true
    #else
    public static let compiledOn = false
    #endif

    /// Whether `surface` may show. `switchOn` exists for tests only; the app always passes the compiled value.
    public static func admits(_ surface: Surface, switchOn: Bool = compiledOn) -> Bool { switchOn }

}
