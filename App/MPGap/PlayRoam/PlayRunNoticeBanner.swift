import SwiftUI

/// mp-journey r3: MP `pages/play/index` `.play-timebar`. One non-blocking line under the nav bar: the route notice
/// (路线配置已调整 / 本次路线已结束 / 已切换到备用路线) first, else the server time line while the run is not playable
/// (活动未开始 / 已结束, the footprints stay readable). Nothing when neither applies.
struct PlayRunNoticeBanner: View {
    let snapshot: PlaySnapshot?
    @Environment(\.locale) private var locale

    /// The server's time line in Chinese; our own line in English.
    static func timeText(_ time: String, chinese: Bool) -> String {
        chinese ? time : "This run isn't open right now"
    }

    var body: some View {
        if let snapshot, let notice = PlayRunRouteNotice.of(snapshot.route) {
            line(Text(LocalizedStringKey(notice.key)))
        } else if let snapshot, let time = PlayRunRouteNotice.timeLine(snapshot.result) {
            line(Text(verbatim: Self.timeText(time, chinese: ChannelCopy.isChinese(locale))))
        }
    }

    private func line(_ text: Text) -> some View {
        Label { text } icon: { Image(systemName: "info.circle") }
            .font(.footnote)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .cyGlass(in: Rectangle())
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("playx.routeNotice")
    }
}
