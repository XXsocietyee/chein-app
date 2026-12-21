import Foundation

/// The roam root's prototype state groups (`proto/pages/roam-journey/xcx-roam-root.js` `MAP` / `SETTLE`).
enum L01RoamStates {
    /// The walking map screen and everything drawn over it.
    static let map: Set<String> = [
        "map", "paused", "pace", "pace-far", "pace-done", "pace-err", "pace-sources", "nearby", "event", "event-paused",
        "footprint", "prompt", "visit", "visit-ok", "multi", "shops", "shops-error", "live", "map-slow", "idle",
        "map-recover", "offline", "more", "settings", "clear", "topic", "checkin", "rules", "runner", "place-card",
        "pin-count", "reward", "hold", "cam", "search"
    ]
    /// The settle page after a roam ends.
    static let settle: Set<String> = ["arrive", "arrive-err", "arrive-incomplete", "share"]
    /// Map states that are system sheets / modal cards owned by `L01RoamMapOverlays` (L01RoamMapSheets.swift).
    static let mapSheets: Set<String> = ["more", "settings", "clear", "rules", "topic", "checkin", "runner", "place-card", "reward"]
}
