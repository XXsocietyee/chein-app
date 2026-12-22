import SwiftUI

/// QA-227: an app-wide banner at the top of the screen (the App's offline banner, 当前离线 + 重试连接).
///
/// The App used to inset the whole shell with it. A navigation stack's bar does not move for an inset applied
/// outside the stack, so on every page with a system bar (topic, 推荐主题, any pushed page) the banner sat on top of the
/// back button. Now each `CheinOwnedStack` shows the banner inside the stack, as a top inset of its root page and of
/// every page it pushes, so it sits under the bar; the stack reports `CheinStackShowsTopBanner` and the App keeps
/// its own shell inset only for pages that draw their header themselves (no stack on screen).
public struct CheinTopBanner {
    let content: AnyView

    public init<Content: View>(@ViewBuilder _ content: () -> Content) {
        self.content = AnyView(content())
    }
}

private enum CheinTopBannerKey: EnvironmentKey {
    static let defaultValue: CheinTopBanner? = nil
}

extension EnvironmentValues {
    /// Set by the App root while the banner is up; nil hides it.
    public var cheinTopBanner: CheinTopBanner? {
        get { self[CheinTopBannerKey.self] }
        set { self[CheinTopBannerKey.self] = newValue }
    }
}

/// True while a navigation stack on screen shows `cheinTopBanner` under its own bar.
public struct CheinStackShowsTopBanner: PreferenceKey {
    public static let defaultValue = false
    public static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

extension View {
    /// A page inside a stack: the banner as its top inset, under the stack's navigation bar.
    func cheinStackTopBanner() -> some View {
        modifier(CheinStackTopBannerInset())
    }

    /// A page drawn under another (the frame's parallax page): its stack is not the one on screen.
    public func cheinCoveredForTopBanner() -> some View {
        transformPreference(CheinStackShowsTopBanner.self) { $0 = false }
    }
}

private struct CheinStackTopBannerInset: ViewModifier {
    @Environment(\.cheinTopBanner) private var banner

    func body(content: Content) -> some View {
        content.safeAreaInset(edge: .top, spacing: 0) {
            if let banner { banner.content }
        }
    }
}
