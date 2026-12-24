import CheinDesign
import CheinRoute
import SwiftUI

public enum L19Games {
    /// Page ids, titles, and states from the prototype registrations in proto/pages. core/zz-games.js embeds the three
    /// finished games unchanged (owner 12-12): monopoly keeps normal + its nav states, city-fog only normal, orienteering
    /// normal + the nav states (the per-page lists in gameplay/monopoly.js, city-fog.js, orienteering.js are superseded).
    public static let pages: [CheinPageSpec] = [
        CheinPageSpec(
            id: "monopoly",
            title: "城市大富翁",
            states: ["normal", "nav", "nav-arrive", "nav-reroute", "nav-weak", "nav-paused", "recover-web"]
        ),
        CheinPageSpec(
            id: "city-fog",
            title: "城市迷雾",
            states: ["normal", "recover-web"]
        ),
        CheinPageSpec(
            id: "orienteering",
            title: "城市定向",
            states: ["normal", "nav", "nav-arrive", "nav-reroute", "nav-weak", "nav-paused", "recover-web"]
        ),
        CheinPageSpec(
            // core/zz-games.js def('orient-world', 'orient'): the theme-world home of 城市定向 (hero, routes, 开始导航).
            id: "orient-world",
            title: "城市定向",
            states: ["normal", "recover-web"]
        ),
        CheinPageSpec(
            id: "play-session",
            // zz-games.js: def('play-session', 'orient', { title: '城市定向' }) — the play screen is the theme-world game
            title: "城市定向",
            states: ["normal", "loading", "intro", "flight", "gate", "leg", "hold", "journal", "story", "success", "free", "ended", "offline", "need-pass", "signup", "signed-out", "error", "empty", "missing-param", "nav", "nav-arrive", "nav-reroute", "nav-weak", "nav-paused", "lead-ended", "lead", "lead-follow", "lead-retry", "coupon", "face-down", "face-down-on", "face-down-done", "chapter-video", "board-empty", "clues-empty", "team-consent", "broadcast", "team-broadcast", "broadcast-off", "menu", "menu-free", "contact", "team-pos", "board", "holding", "station", "recover-pending", "recover-resumed", "recover-account", "recover-version", "recover-permission", "recover-model", "recover-web", "station-closed", "sharing-off",
                     // The real play on a Debug-only sample (L19LiveSamples): run, pending, read-only, station sheet, error, finish.
                     "live", "live-pending", "live-readonly", "live-stop", "live-error", "live-finish", "live-ended"]
        ),
        // ui-1 play-story (proto ui1-play/play-story.js) and play-chapter (ui1-play/play-chapter.js): CheinHost pages on
        // a Debug-only sample (L19StoryHostPage); the live run opens the same sheet and page from play-session.
        CheinPageSpec(id: "play-story", title: "故事", states: ["fork", "fork-one", "chapter", "chapter-no-audio"]),
        CheinPageSpec(id: "play-chapter", title: "章节", states: ["normal", "no-audio"]),
        CheinPageSpec(
            id: "play-nav",
            title: "导航",
            states: ["navigating", "arrive", "reroute", "weak", "paused"]
        ),
        CheinPageSpec(
            id: "theme-picker",
            title: "主题",
            states: ["normal", "loading", "empty", "error", "offline"]
        ),
        CheinPageSpec(
            id: "theme-editor",
            title: "外观",
            states: ["normal", "submitting", "success", "error"]
        ),
        CheinPageSpec(
            id: "xmas-intro",
            title: "圣诞寻树",
            states: ["normal", "loading", "empty"]
        ),
        CheinPageSpec(
            id: "xmas-hunt",
            title: "圣诞寻树",
            states: ["normal", "detail", "book", "flip", "hunting", "xmas-finale", "map-failed", "not-found"]
        ),
    ]

    /// The four pages that show the owner's city games (L19Root's game arm).
    static let cityGamePages: Set<String> = ["monopoly", "city-fog", "orienteering", "orient-world"]

    /// The hosted games that only exist as the embedded local game; a real play runs as play-session.
    static let localGames: Set<String> = ["monopoly", "city-fog", "orienteering"]

    /// The preview map is browsable, but only the host owns registrations and earned cards. Outside previews the
    /// whole Christmas hunt is the host's journey-xmas page: the local hunt has sample trees and cards.
    /// `fixture` (QA-290, Debug `--fixture-world` only): xmas-intro / xmas-hunt open the local hunt in every state.
    static func entry(for pageID: String, state: String, hosted: Bool, fixture: Bool = L19FixtureWorld.opensPages) -> String? {
        guard hosted else { return nil }
        if pageID == "journey-xmas" { return pageID }
        if L19FixtureWorld.opensNative(hosted: hosted, fixture: fixture) { return nil }
        if pageID == "xmas-intro" || pageID == "xmas-hunt", !CheinData.samplesAllowed { return "journey-xmas" }
        if pageID == "xmas-hunt", ["book", "flip", "hunting", "xmas-finale"].contains(state) {
            return "journey-xmas"
        }
        return nil
    }

    /// Wave 2: once `entry` reads live data natively (`CheinSessionPage.nativeWhenLive`), open the owning lane's
    /// page through the app resolver instead of the old screen. nil when no resolver (previews, tests).
    @MainActor
    static func nativeEntry(_ entry: String) -> AnyView? {
        guard CheinSessionPage.nativeWhenLive.contains(entry) else { return nil }
        return CheinRoute.view(entry)
    }

    public static func title(for id: String) -> String {
        pages.first { $0.id == id }?.title ?? id
    }
}
