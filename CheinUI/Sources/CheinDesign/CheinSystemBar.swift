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

/// The first row of a page that draws its own (back, title, one or two controls): one bar per page. On a pushed page the
/// system bar already shows the back, so the title and the trailing control go into that bar and no row stands under it.
/// Elsewhere (a stack root) `row` is drawn as the approved HTML has it.
/// `inBar`: the bar is there without a push (a running play's Close). `showsTrailing`: false draws no empty bar button.
public struct CheinPageRow<Trailing: View, Row: View>: View {
    @Environment(\.cheinPushedPage) private var pushed
    private let title: String
    private let subtitle: String?
    private let inBar: Bool
    private let showsTrailing: Bool
    private let trailing: () -> Trailing
    private let row: () -> Row

    public init(title: String = "", subtitle: String? = nil, inBar: Bool = false, showsTrailing: Bool = true,
                @ViewBuilder trailing: @escaping () -> Trailing, @ViewBuilder row: @escaping () -> Row) {
        self.title = title
        self.subtitle = subtitle
        self.inBar = inBar
        self.showsTrailing = showsTrailing
        self.trailing = trailing
        self.row = row
    }

    public var body: some View {
        if pushed || inBar { bar } else { row() }
    }

    private var bar: some View {
        Color.clear
            .frame(height: 0)
            .accessibilityHidden(true)
            .navigationTitle(title)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                if let subtitle {
                    ToolbarItem(placement: .principal) {
                        VStack(spacing: 0) {
                            Text(title).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                            Text(subtitle).font(.chein(.caption)).foregroundStyle(CheinColor.textSecondary)
                        }
                        // native-ok: a bar title has one line each; VoiceOver reads the whole text.
                        .lineLimit(1)
                        .accessibilityElement(children: .combine)
                        .accessibilityAddTraits(.isHeader)
                    }
                }
                if showsTrailing, Trailing.self != EmptyView.self {
                    ToolbarItem(placement: .primaryAction) { trailing() }
                }
            }
    }
}

extension CheinPageRow where Trailing == EmptyView {
    public init(title: String = "", inBar: Bool = false, @ViewBuilder row: @escaping () -> Row) {
        self.init(title: title, inBar: inBar, trailing: { EmptyView() }, row: row)
    }
}
