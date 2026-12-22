import CheinDesign
import CheinRoute
import SwiftUI

public enum L19Games {
    /// Page ids, titles, and states from the prototype registrations in proto/pages.
    public static let pages: [CheinPageSpec] = [
        CheinPageSpec(
            id: "monopoly",
            title: "城市大富翁",
            states: ["normal", "place", "place-mine", "place-rival", "claim", "deed", "pay", "challenge", "dice", "dice-win", "dice-lose", "chance", "buyout", "buyout-sent", "offer-in", "wall", "settings", "privacy-off", "my-shops", "rent", "weekly", "season", "season-end", "list", "loading", "empty", "unavailable", "nav", "nav-arrive", "nav-reroute", "nav-weak", "nav-paused", "recover-web"]
        ),
        CheinPageSpec(
            id: "city-fog",
            title: "城市迷雾",
            states: ["normal", "ledger", "walking", "street-done", "loop", "riddles", "pocket", "place", "paused", "settle", "fog-off", "no-location", "loading", "recover-web"]
        ),
        CheinPageSpec(
            id: "orienteering",
            title: "城市定向",
            states: ["normal", "running", "checkpoint", "paused", "done", "loading", "no-location", "not-started", "nav", "nav-arrive", "nav-reroute", "nav-weak", "nav-paused", "recover-web"]
        ),
        CheinPageSpec(
            // core/zz-games.js def('orient-world', 'orient'): the theme-world home of 城市定向 (hero, routes, 开始导航).
            id: "orient-world",
            title: "城市定向",
            states: ["normal"]
        ),
        CheinPageSpec(
            id: "play-session",
            // zz-games.js: def('play-session', 'orient', { title: '城市定向' }) — the play screen is the theme-world game
            title: "城市定向",
            states: ["normal", "loading", "intro", "flight", "gate", "leg", "hold", "journal", "story", "success", "free", "ended", "offline", "need-pass", "signup", "signed-out", "error", "empty", "missing-param", "nav", "nav-arrive", "nav-reroute", "nav-weak", "nav-paused", "lead-ended", "lead", "lead-follow", "lead-retry", "coupon", "face-down", "face-down-on", "face-down-done", "chapter-video", "board-empty", "clues-empty", "team-consent", "broadcast", "team-broadcast", "broadcast-off", "menu", "menu-free", "contact", "team-pos", "board", "holding", "station", "recover-pending", "recover-resumed", "recover-account", "recover-version", "recover-permission", "recover-model", "recover-web", "station-closed", "sharing-off"]
        ),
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
