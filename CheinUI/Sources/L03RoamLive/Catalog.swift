import SwiftUI
import CheinDesign

public enum L03RoamLive {
    /// Prototype registration order. Session and map states include the
    /// roam-opt wrap (crash recovery, nearby runners, reward, event, list, zoom).
    public static let pages: [CheinPageSpec] = [
        CheinPageSpec(id: "roam-start", title: "开始漫游", states: ["normal", "loading", "no-permission", "in-progress", "signed-out", "offline"]),
        CheinPageSpec(
            id: "roam-session",
            title: "漫游中",
            states: [
                "normal", "paused", "arrived", "recap", "offline", "no-permission", "signed-out",
                "recover", "bg-denied", "approx", "nearby", "reward", "challenge", "event", "hidden",
                "nav", "nav-arrive", "nav-reroute", "nav-weak", "nav-paused"
            ]
        ),
        CheinPageSpec(id: "roam-map", title: "城市地图", states: ["normal", "loading", "no-permission", "offline", "empty", "zoomed-out", "team-invite", "team-invite-open", "map-display"]),
        CheinPageSpec(id: "roam-nearby", title: "附近的局", states: ["normal", "list", "teams", "wide", "loading", "empty", "list-empty", "error", "denied", "no-permission", "team", "team-ticket", "team-joined", "team-pending", "team-rejected", "leader", "leader-empty", "filter", "filter-shop", "poi", "poi-back", "poi-expand", "poi-game", "poi-hint", "poi-src", "fail", "cam", "cam-full"]),
        CheinPageSpec(
            id: "poi-detail",
            title: "据点详情",
            states: ["normal", "loading", "error", "unavailable", "missing-param", "catalog", "completed", "pending", "merchant-error", "review-fail"]
        ),
        CheinPageSpec(id: "official-routes", title: "官方线路", states: ["normal", "loading", "error", "empty"]),
        CheinPageSpec(id: "official-route", title: "线路详情", states: ["normal", "loading", "error", "notfound", "no-nodes"]),
        // ui-1 place-card (proto ui1-place-card/place-card.js + zz-visitors.js): the 地点卡 sheet. Without a place in the
        // params only a Debug build in CheinHost / previews shows the sample (PlaceCardSamples).
        CheinPageSpec(id: "place-card", title: "地点卡", states: ["normal", "loading", "no-location", "offline", "error", "no-amap", "minimal", "favourited", "signed-out", "no-visitors"])
    ]

    public static func screen(id: String, state: String) -> some View {
        L03Root(pageID: id, state: state)
    }

    /// Same as `screen(id:state:)` with the prototype's `data-params` (e.g. roam-start `id` = topic, poi-detail `id`).
    public static func screen(id: String, state: String, params: [String: String]) -> some View {
        L03Root(pageID: id, state: state, params: params)
    }
}

#Preview("开始漫游") { L03RoamLive.screen(id: "roam-start", state: "normal") }
#Preview("漫游中") { L03RoamLive.screen(id: "roam-session", state: "normal") }
#Preview("城市地图") { L03RoamLive.screen(id: "roam-map", state: "normal") }
#Preview("附近的局") { L03RoamLive.screen(id: "roam-nearby", state: "normal") }
#Preview("据点详情") { L03RoamLive.screen(id: "poi-detail", state: "normal") }
#Preview("官方线路") { L03RoamLive.screen(id: "official-routes", state: "normal") }
#Preview("线路详情") { L03RoamLive.screen(id: "official-route", state: "normal") }
