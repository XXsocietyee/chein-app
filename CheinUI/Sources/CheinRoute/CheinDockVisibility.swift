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
    @State private var token = UUID()

    func body(content: Content) -> some View {
        content
            .onAppear { hiders?.insert(token) }
            .onDisappear { hiders?.remove(token) }
    }
}

extension View {
    /// Hides the shell's tab dock only while this view is on screen; popping or leaving it brings the dock back.
    public func cheinHidesDockWhileVisible() -> some View {
        modifier(CheinHidesDockWhileVisible())
    }
}
