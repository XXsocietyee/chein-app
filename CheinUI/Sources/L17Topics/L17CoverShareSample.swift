#if DEBUG && os(iOS)
import CheinDesign
import CheinRoute
import SwiftUI

/// `topic-detail@cover-share` in CheinHost: the theme in a full-screen cover, as a pass or an order opens it, with 分享
/// and then 发给朋友 already tapped. The friend picker must stand over the cover. The app itself never shows it.
struct L17CoverShareSample: View {
    static let state = "cover-share"

    @State private var covered = false

    var body: some View {
        CheinPaper.ground
            .ignoresSafeArea()
            .onAppear { covered = true }
            .fullScreenCover(isPresented: $covered) {
                L17CoverShareTheme().environment(\.cheinTapsSendToFriend, true)
            }
    }
}

private struct L17CoverShareTheme: View {
    @State private var session = L17Session(pageState: "normal")
    @State private var path: [L17Route] = []

    private let request = L17SendToChat.request(serverID: 990101, title: "老建筑年份线索", line: "上海 · 城市定向 · 3 章", picture: nil)

    var body: some View {
        CheinLaneStack(path: $path) {
            L17PageFrame(pageID: "topic-detail", isRoot: true, session: $session, path: $path)
        } destination: { route in
            L17PushedPage(route: route, path: $path)
        }
        .task {
            try? await Task.sleep(for: .seconds(1))
            session.present(.share("老建筑年份线索", friend: request))
        }
    }
}
#endif
