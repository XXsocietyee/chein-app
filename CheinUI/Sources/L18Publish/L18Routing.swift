import CheinDesign
import CheinRoute
import SwiftUI

/// A page pushed from an L18 screen: either one of this lane's pages or another lane's page
/// (rendered through `CheinRoutedPage`). Replaces the wave-1 "已打开…/Opened…" toasts.
struct L18Route: Identifiable, Hashable {
    var pageID: String
    var state: String = "normal"
    var params: [String: String] = [:]
    var token = UUID()

    var id: UUID { token }

    init(_ pageID: String, state: String = "normal", params: [String: String] = [:]) {
        self.pageID = pageID
        self.state = state
        self.params = params
    }
}

/// How an L18 page leaves itself. A page pushed with `l18Push` gets the push's own pop here, so its
/// back controls and in-page `data-back` buttons (map 编辑, pricing 返回 …) pop that push instead of
/// the host's navigation; a page opened by the app (root or another lane) falls back to `dismiss`.
struct L18PopAction {
    let run: () -> Void
}

private struct L18PopKey: EnvironmentKey {
    static var defaultValue: L18PopAction? { nil }
}

extension EnvironmentValues {
    var l18PopAction: L18PopAction? {
        get { self[L18PopKey.self] }
        set { self[L18PopKey.self] = newValue }
    }
}

/// `P.nav.pop()` for an L18 page: the enclosing `l18Push` when there is one, otherwise the host's dismiss.
@MainActor
func l18Leave(_ pop: L18PopAction?, _ dismiss: DismissAction) {
    if let pop {
        pop.run()
    } else if !CheinRoute.exitRoute() {
        // Root page with no outer lane to return to: the host's dismiss.
        dismiss()
    }
}

private enum L18HasSystemBackKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// The page sits on a navigation stack above another page: the system bar has its back.
    var l18HasSystemBack: Bool {
        get { self[L18HasSystemBackKey.self] || cheinPushedPage }
        set { self[L18HasSystemBackKey.self] = newValue }
    }
}

extension View {
    /// A page that can be the first page of its stack (opened from a link or a notification) has no system back
    /// there: it gets the system Close at the leading edge, which runs the page's own `leave`. Pushed, it keeps the
    /// system back and shows nothing extra.
    func l18CloseWhenFirst(_ leave: @escaping @MainActor () -> Void) -> some View {
        modifier(L18CloseWhenFirst(leave: leave))
    }
}

private struct L18CloseWhenFirst: ViewModifier {
    var leave: @MainActor () -> Void
    @Environment(\.l18HasSystemBack) private var hasSystemBack
    @Environment(\.cheinLang) private var lang

    func body(content: Content) -> some View {
        content.toolbar {
            if !hasSystemBack {
                ToolbarItem(placement: .cancellationAction) {
                    if #available(iOS 26.0, macOS 26.0, *) {
                        Button(role: .close) { leave() }
                    } else {
                        Button(L18Copy.close.text(lang)) { leave() }
                    }
                }
            }
        }
    }
}

extension L18Publish {
    /// Editing tasks: presented modally, with Cancel (which asks before dropping edits) instead of a back.
    /// Topic and template editors and the activity editor: full-screen covers with Cancel
    /// (leading) and Done / the commit (trailing).
    static func isEditor(_ id: String) -> Bool { editorIDs.contains(id) }
    static let editorIDs: Set<String> = ["template-editor", "publish-activity", "publish-topic", "project-edit"]
}

extension View {
    /// Opens `route` over this screen: a real navigation push (system back and edge swipe), or a full-screen
    /// cover for an editor.
    func l18Push(_ route: Binding<L18Route?>) -> some View {
        modifier(L18RoutePushModifier(route: route))
    }
}

private struct L18RoutePushModifier: ViewModifier {
    @Binding var route: L18Route?

    func body(content: Content) -> some View {
        content
            .navigationDestination(item: pushed) { page in
                L18RoutePage(route: page) { route = nil }
                    .environment(\.l18HasSystemBack, true)
            }
            #if os(iOS)
            .fullScreenCover(item: editor) { page in
                CheinNavigationRoot { L18RoutePage(route: page) { route = nil } }
                    .cheinOwnsNavigation()
            }
            #else
            .sheet(item: editor) { page in
                CheinNavigationRoot { L18RoutePage(route: page) { route = nil } }
                    .cheinOwnsNavigation()
            }
            #endif
            .background { Color.clear.preference(key: CheinInnerNavigation.self, value: route != nil) }
    }

    private var pushed: Binding<L18Route?> { split(editor: false) }
    private var editor: Binding<L18Route?> { split(editor: true) }

    private func split(editor: Bool) -> Binding<L18Route?> {
        Binding(
            get: { route.flatMap { L18Publish.isEditor($0.pageID) == editor ? $0 : nil } },
            set: { if $0 == nil { route = nil } }
        )
    }
}

/// The opened page itself: lane pages pop themselves through `l18PopAction` (their own back and in-page
/// `data-back` controls, with their unsaved-change guards); another lane's page gets the pop as its local back.
private struct L18RoutePage: View {
    var route: L18Route
    var back: () -> Void

    static func ownsPage(_ id: String) -> Bool {
        L18Publish.pages.contains(where: { $0.id == id })
    }

    @ViewBuilder var body: some View {
        if Self.ownsPage(route.pageID) {
            L18PublishScreen(pageID: route.pageID, state: route.state, params: route.params)
                .environment(\.l18PopAction, L18PopAction(run: back))
        } else {
            CheinRoutedPage(id: route.pageID, state: route.state, params: route.params) {
                L18RouteFallback(pageID: route.pageID)
            }
            .environment(\.cheinLocalBack, { @MainActor @Sendable in back() })
            .environment(\.cheinPushedPage, true)
        }
    }
}

/// Shown only in previews/tests, where no app resolver is installed.
private struct L18RouteFallback: View {
    @Environment(\.cheinLang) private var lang
    var pageID: String

    var body: some View {
        VStack(spacing: CheinRadius.s) {
            Image(systemName: "arrow.right.circle")
                .font(.chein(.largeTitle))
                .foregroundStyle(CheinColor.textSecondary)
            Text(pageID)
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(CheinColor.ground.ignoresSafeArea())
    }
}
