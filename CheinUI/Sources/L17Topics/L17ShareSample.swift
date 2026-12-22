#if DEBUG && os(iOS)
import CheinDesign
import CheinRoute
import SwiftUI

/// CheinHost pictures of `topic-detail`; the app itself never shows them.
/// - `share`: the theme with its share sheet open; `runs`: with 游玩记录 open.
/// - `cover-share`: the theme in a full-screen cover, as a pass or an order opens it, with 分享 and then 发给朋友 already
///   tapped. The friend picker must stand over the cover.
struct L17ShareSample: View {
    static let states = ["share", "cover-share", "runs"]

    let state: String
    @State private var covered = false

    var body: some View {
        if state == "cover-share" {
            CheinPaper.ground
                .ignoresSafeArea()
                .cheinOpensForPicture { covered = true }
                .fullScreenCover(isPresented: $covered) {
                    L17SharedTheme().environment(\.cheinTapsSendToFriend, true)
                }
        } else {
            L17SharedTheme(runs: state == "runs")
        }
    }
}

private struct L17SharedTheme: View {
    var runs = false
    @State private var session = L17Session(pageState: "normal")
    @State private var path: [L17Route] = []

    var body: some View {
        CheinLaneStack(path: $path) {
            L17PageFrame(pageID: "topic-detail", isRoot: true, session: $session, path: $path)
        } destination: { route in
            L17PushedPage(route: route, path: $path)
        }
        .cheinOpensForPicture {
            if runs { return session.presentFace(.history) }
            session.present(.share("老建筑年份线索", friend: .picture(.theme, title: "老建筑年份线索", line: "上海 · 城市定向 · 3 章")))
        }
    }
}
#endif
