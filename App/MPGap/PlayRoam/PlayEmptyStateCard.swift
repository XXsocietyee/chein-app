import SwiftUI

/// MP `pages/play/index` `.play-empty` card (空态遮罩): one sentence and the exits the MP gives for it.
/// signup → 你还没有报名这个场次 + 去报名 (MP `goSignup` = back to the detail page);
/// empty → 路线配置中 + 返回; needPass (402) → server sentence or 请先购买自玩通行证后再开始 + 获取通行证 (topic page).
/// Login expiry is handled app-wide (`onUnauthorized`), so the MP `auth` card has no native twin.
enum PlayEmptyKind: Equatable {
    case signup, empty, needPass(String?)

    /// The blocking card for a loaded run, or nil when the run can be shown. Free exploration keeps its own pack page.
    static func blocking(_ availability: PlaySessionAvailability?) -> PlayEmptyKind? {
        if availability == .registrationRequired { return .signup }
        if availability == .empty { return .empty }
        return nil
    }

    /// 402 from `/api/play/nodes` (no or expired self-play pass), MP C-26.
    static func failure(_ issue: PlayExperienceError?) -> PlayEmptyKind? {
        if case .rejected(402, let message) = issue { return .needPass(message) }
        return nil
    }
}

struct PlayEmptyStateCard: View {
    let kind: PlayEmptyKind
    var topicID: Int? = nil
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @State private var route: MPParityRoute?

    var body: some View {
        ContentUnavailableView {
            Label { title } icon: { Image(systemName: symbol) }
        } actions: {
            actions
        }
        .accessibilityIdentifier("playx.empty")
        .mpParityRouteDestination($route)
    }

    private var symbol: String {
        switch kind {
        case .signup: return "ticket"
        case .empty: return "map"
        case .needPass: return "wallet.pass"
        }
    }

    @ViewBuilder private var title: some View {
        switch kind {
        case .signup: Text("playx.empty.signup")
        case .empty: Text("playx.empty.route")
        case .needPass(let message):
            if ChannelCopy.isChinese(locale), let message = PlayerSafeMessage.display(message) { Text(verbatim: message) } else { Text("playx.empty.needPass") }
        }
    }

    @ViewBuilder private var actions: some View {
        switch kind {
        case .signup:
            // Each kind carries the state's one action (CYStateActionButton); the cases never show together.
            CYStateActionButton(style: .primary, action: { dismiss() }) { Text("playx.empty.signup.action") }
                .accessibilityIdentifier("playx.empty.signup")
        case .empty:
            Button("action.back") { dismiss() }
                .buttonStyle(.cy(.secondary))
                .accessibilityIdentifier("playx.empty.back")
        case .needPass where passRoute == nil:
            // No topic to open: the button says what it does.
            CYStateActionButton(style: .secondary, action: { dismiss() }) { Text("action.back") }
                .accessibilityIdentifier("playx.empty.back")
        case .needPass:
            CYStateActionButton(style: .primary, action: { route = passRoute }) { Text("playx.empty.getPass") }
                .accessibilityIdentifier("playx.empty.getPass")
        }
    }

    private var passRoute: MPParityRoute? {
        topicID.flatMap { MPParityRoute(miniProgramPath: "pages/topic/index/index", query: ["id": String($0)]) }
    }
}

/// MP error card secondary exit (DS Error §): 返回活动详情 under 重新加载.
struct PlayBackToDetailButton: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Button("playx.empty.backDetail") { dismiss() }
            .buttonStyle(.cy(.secondary))
            .accessibilityIdentifier("playx.empty.backDetail")
    }
}
