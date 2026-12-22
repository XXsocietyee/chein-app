import Foundation

/// Features the 1.0 server does not serve (compared with server master on 22 December 2026). Every entry point of one of
/// them asks `isShown` and is not drawn when it is false: no greyed button, no "coming soon", no empty gap.
/// They stay hidden in every build. A Debug build started with `--show-unserved-features` shows them all, for work on the
/// pages themselves. When the server gets a feature, delete its case; the compiler then lists every place to clean up.
public enum CheinUnservedFeature: String, CaseIterable, Sendable {
    /// Channel roles, rights, welcome page, join requests, activity log.
    case channelManagement
    /// Channel moderation and appeals. Reporting itself is served.
    case channelModeration
    case webhooks
    /// Sign-up lists inside a chat.
    case chatSignUpLists
    /// Voice, video and file messages.
    case voiceVideoFileMessages
    /// Read marks and the fine notification settings. Unread numbers and mute are served.
    case readMarks
    case friends
    /// Club notices page.
    case clubNotices
    /// Territory and dice game, titles, season.
    case territoryGame
    /// Sharing one's own location outside a team.
    case personalLocation
    case teamPool
    /// Home for returning players.
    case returningHome
    case playExtras
    /// Merchant authoring, city value, offers.
    case merchantAuthoring
    /// Pledges, deposits, bounties, bundles, tips.
    case moneyExtras
    /// Creator goods: professional work and maintenance. Buying and installing are served.
    case creatorWork

    public var isShown: Bool {
        #if DEBUG
        return Self.shownForWork
        #else
        return false
        #endif
    }

    #if DEBUG
    private static let shownForWork = ProcessInfo.processInfo.arguments.contains("--show-unserved-features")
    #endif
}
