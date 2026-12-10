import SwiftUI

/// MP `cy-empty kind="missing-param"` with 返回 (fix-r3 member-a: R7-MEM-2-1, R7-MEM-5-1, R7-MEM-12-1).
/// A member page opened without the id it needs lands here instead of the generic 暂不可用 placeholder or a
/// network read with an empty id. 返回 pops the pushed page, or closes the deep-link sheet.
struct MemberMissingLinkState: View {
    /// MP copy for this page: 商品不存在或已下架 (market/pass), 链接已失效 (pass-order, invoice-detail).
    var title: LocalizedStringKey = "mp.common.linkExpired"
    let identifier: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        CYStateLayout(kind: .generic, title: Text(title),
                      primary: (title: "action.back", action: { dismiss() }),
                      primaryIdentifier: "\(identifier).back")
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityIdentifier(identifier)
    }
}

/// k60-states F7: the one "this page isn't available" state for routes the app can't open (deep link with a bad id,
/// a page without a native screen, a context that isn't set up). Was four copies of a bare `CYEmptyState` with no
/// action, a dead end after a link. Now the shared `CYStateLayout` with 返回 / Back when the page was pushed or
/// presented (`isPresented`); a tab root shows the sentence alone because there is nowhere to go back to.
struct RouteUnavailableState: View {
    var identifier = "mp.route.unavailable"
    /// k60-states F11: the page's own "not available" words (e.g. `d7.checkin.unavailable`, a tabled
    /// `Text("unavailable.title", tableName:)`), so a pushed page whose flow/context isn't set up can use this state and
    /// get 返回 / Back instead of a bare `ContentUnavailableView` with no way forward.
    var title: Text = Text("mp.route.unavailable")
    @Environment(\.dismiss) private var dismiss
    @Environment(\.isPresented) private var isPresented

    var body: some View {
        CYStateLayout(kind: .generic, title: title,
                      primary: isPresented ? (title: "action.back", action: { dismiss() }) : nil,
                      primaryIdentifier: "\(identifier).back")
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .modifier(RouteUnavailableCanvas())
            .accessibilityIdentifier(identifier)
    }
}

/// Liquid Dark: player routes land on the black ambient canvas; merchant / editor routes keep the system background.
private struct RouteUnavailableCanvas: ViewModifier {
    @Environment(\.themeDomain) private var domain

    @ViewBuilder func body(content: Content) -> some View {
        switch domain {
        case .merchant, .topicEditor:
            content.background(.background)
        case .player, .dark, .game:
            content.cyLiquidCanvas()
        }
    }
}
