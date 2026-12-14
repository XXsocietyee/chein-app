import CheinDesign
import SwiftUI

public enum L20Play {
    /// Titles and states are the prototype page registrations. Do not invent ids.
    public static let pages: [CheinPageSpec] = [
        CheinPageSpec(id: "play-kit", title: "玩法", states: PlayKits.order),
        CheinPageSpec(id: "play-arrive", title: "到达核验", states: ["approaching", "in-range", "too-far", "weak-gps", "guard", "appeal", "appeal-sent", "pending", "passed", "offline"]),
        CheinPageSpec(id: "play-scan", title: "扫码到达", states: ["normal", "torch", "manual", "success", "invalid", "denied"]),
        CheinPageSpec(id: "play-proof", title: "拍照证明", states: ["consent", "capture", "scoring", "pass", "fail", "pending"]),
        CheinPageSpec(id: "play-lead", title: "领队台", states: ["leader", "not-started", "member", "broadcast", "verify", "settle", "settled"]),
        CheinPageSpec(id: "play-sensor", title: "体感小游戏", states: ["list", "compass", "shake", "quiet", "steps", "facedown", "tilt", "done"]),
        CheinPageSpec(id: "play-merchant", title: "商家", states: ["normal", "loading", "arrived", "photo", "done", "receipt-unknown", "supply-exited", "empty", "signed-out"]),
        CheinPageSpec(id: "play-circle", title: "自由探索", states: ["missing-param", "loading", "normal"]),
        CheinPageSpec(id: "play-hub", title: "开始漫游", states: ["normal", "active", "no-active", "loading", "signed-out"]),
        CheinPageSpec(id: "play-recap", title: "本局回顾", states: ["normal", "explore", "orient", "score", "monopoly"]),
        CheinPageSpec(id: "fe-play", title: "自由探索", states: ["pack", "dealt", "station", "station-done", "all-done", "empty", "expired", "loading", "offline", "signed-out"]),
        CheinPageSpec(id: "free-explore", title: "自由探索权益", states: ["normal", "loading", "catalog", "reserve", "pending", "empty", "error", "signed-out", "missing-param"]),
        CheinPageSpec(id: "poi-challenge", title: "地点挑战", states: ["photo", "quiz", "done", "repeat", "too-far", "loading", "error", "missing-param", "offline"])
    ]
}

public struct L20PlayHost: View {
    @StateObject private var session: L20Session

    public init(pageID: String = "play-hub", state: String = "normal", params: [String: String] = [:]) {
        _session = StateObject(wrappedValue: L20Session(pageID: pageID, state: state, params: params))
    }

    @ViewBuilder public var body: some View {
        L20Router()
            .environmentObject(session)
            .preference(key: CheinInnerNavigation.self, value: session.canGoBack)
    }
}
