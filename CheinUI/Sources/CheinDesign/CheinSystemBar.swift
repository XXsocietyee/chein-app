import SwiftUI

/// True when the page's content (an App page pushed inside a lane stack) shows its own system navigation bar:
/// title and system back. Lane wrappers then stop hiding the bar, so the content keeps it.
public struct CheinContentOwnsSystemBarKey: PreferenceKey {
    public static let defaultValue = false
    public static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

private enum CheinPushedPageKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// True on a page pushed onto the presentation's stack (it has a system back); false at a stack root.
    public var cheinPushedPage: Bool {
        get { self[CheinPushedPageKey.self] }
        set { self[CheinPushedPageKey.self] = newValue }
    }
}

extension View {
    public func cheinContentOwnsSystemBar(_ owns: Bool = true) -> some View {
        preference(key: CheinContentOwnsSystemBarKey.self, value: owns)
    }

    /// `.toolbar(.hidden, for: .navigationBar)` unless the content owns the bar; `hides: false` keeps the bar.
    public func cheinHidesSystemBar(_ hides: Bool = true) -> some View {
        modifier(CheinSystemBarHiding(part: .bar, hides: hides))
    }

    /// `.navigationBarBackButtonHidden(true)` unless the content owns the bar.
    public func cheinHidesSystemBack() -> some View {
        modifier(CheinSystemBarHiding(part: .back, hides: true))
    }
}

private struct CheinSystemBarHiding: ViewModifier {
    enum Part { case bar, back }
    let part: Part
    let hides: Bool
    @State private var contentOwnsBar = false

    func body(content: Content) -> some View {
        let page = content.onPreferenceChange(CheinContentOwnsSystemBarKey.self) { contentOwnsBar = $0 }
        let shown = contentOwnsBar || !hides
        #if os(iOS)
        switch part {
        case .bar: page.toolbar(shown ? .automatic : .hidden, for: .navigationBar)
        case .back: page.navigationBarBackButtonHidden(!shown)
        }
        #else
        page
        #endif
    }
}
