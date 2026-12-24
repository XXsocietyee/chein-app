import CheinDesign
import SwiftUI

/// Screens that want the shell's tab dock out of the way (a chat's composer docks to the bottom / keyboard).
///
/// QA-181: the QA-168 fix used a preference written from inside pushed destinations. A navigation stack keeps the
/// last preference a popped destination reported, so after leaving a DM the dock stayed hidden and the user was
/// trapped on 消息. Each screen now holds a token only while it is on screen (added on appear, removed on
/// disappear), and the shell shows the dock again as soon as no token is left.
@MainActor
public final class CheinDockHiders: ObservableObject {
    @Published public private(set) var tokens: Set<UUID> = []

    public init() {}

    public var hidesDock: Bool { !tokens.isEmpty }

    public func insert(_ token: UUID) {
        guard !tokens.contains(token) else { return }
        tokens.insert(token)
    }

    public func remove(_ token: UUID) {
        guard tokens.contains(token) else { return }
        tokens.remove(token)
    }

    /// A root switch replaces the whole page tree; nothing from the old tree may keep the dock hidden.
    public func reset() {
        if !tokens.isEmpty { tokens = [] }
    }
}

private enum CheinDockHidersKey: EnvironmentKey {
    static let defaultValue: CheinDockHiders? = nil
}

extension EnvironmentValues {
    public var cheinDockHiders: CheinDockHiders? {
        get { self[CheinDockHidersKey.self] }
        set { self[CheinDockHidersKey.self] = newValue }
    }
}

private struct CheinHidesDockWhileVisible: ViewModifier {
    @Environment(\.cheinDockHiders) private var hiders
    @Environment(\.cheinPushedPage) private var pushed
    @State private var token = UUID()

    func body(content: Content) -> some View {
        content
            .onAppear { if CheinDockHiders.hides(pushed: pushed) { hiders?.insert(token) } }
            .onDisappear { hiders?.remove(token) }
    }
}

extension CheinDockHiders {
    /// FRAME-STACK-29: the tab bar lives in the tab page's layer, the root of the frame's system stack. A pushed page
    /// covers that layer by itself, so it must not hide the bar: its hider would let go only in `onDisappear`, after the
    /// pop has ended, and the tab page would slide in without its bar. Only a screen shown in place in a tab page
    /// (漫游's walking map and settle screen) hides it.
    nonisolated public static func hides(pushed: Bool) -> Bool { !pushed }
}

extension View {
    /// Hides the shell's tab dock only while this view is on screen; popping or leaving it brings the dock back.
    public func cheinHidesDockWhileVisible() -> some View {
        modifier(CheinHidesDockWhileVisible())
    }
}
