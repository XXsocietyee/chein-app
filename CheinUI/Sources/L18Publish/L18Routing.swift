import CheinDesign
import CheinRoute
import SwiftUI

/// A page pushed from an L18 screen: either one of this lane's pages or another lane's page
/// (rendered through `CheinRoutedPage`). Replaces the wave-1 "已打开…/Opened…" toasts.
struct L18Route: Identifiable, Equatable {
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

extension View {
    /// Pushes `route` over this screen the prototype way: slides in from the trailing edge with
    /// `CheinMotion.push`, the screen behind shifts left and dims, edge swipe (velocity-aware) or the
    /// back button pops it.
    func l18Push(_ route: Binding<L18Route?>) -> some View {
        modifier(L18RoutePushModifier(route: route))
    }
}

private struct L18RoutePushModifier: ViewModifier {
    @Binding var route: L18Route?
    @State private var shown: L18Route?
    @State private var onScreen = false

    func body(content: Content) -> some View {
        GeometryReader { geo in
            let width = max(geo.size.width, 1)
            ZStack {
                content
                    .offset(x: onScreen ? -width * 0.3 : 0)
                    .overlay {
                        CheinColor.primaryText.opacity(onScreen ? 0.35 : 0)
                            .ignoresSafeArea()
                            .allowsHitTesting(false)
                    }
                    .allowsHitTesting(shown == nil)
                if let page = shown {
                    L18RoutePage(route: page) { pop() }
                        .frame(width: geo.size.width, height: geo.size.height)
                        .background(CheinColor.ground.ignoresSafeArea())
                        .offset(x: onScreen ? 0 : width)
                        .shadow(color: CheinColor.primaryText.opacity(0.35), radius: CheinRadius.m, x: -CheinRadius.xs, y: 0)
                        // A lane page swipes itself back through `l18PopAction`, so its own guards
                        // (unsaved-draft dialogs, open sheets) apply; only other lanes' pages need this one.
                        .l18SwipeBack(enabled: !L18RoutePage.ownsPage(page.pageID)) { pop() }
                        .id(page.token)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .background { Color.clear.preference(key: CheinInnerNavigation.self, value: shown != nil) }
        .onChange(of: route) { _, next in
            if let next {
                shown = next
                Task { @MainActor in
                    withAnimation(CheinMotion.push) { onScreen = true }
                }
            } else if shown != nil {
                withAnimation(CheinMotion.swipeBackFinish) { onScreen = false }
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 340_000_000)
                    if route == nil { shown = nil }
                }
            }
        }
    }

    private func pop() {
        route = nil
    }
}

/// The pushed page itself: lane pages render directly and pop themselves through `l18PopAction`
/// (their own back button, swipe and in-page `data-back` controls, with their unsaved-change guards);
/// other lanes' pages render through `CheinRoutedPage` under an opaque round back button that covers
/// their own back control (which cannot pop this lane's push).
private struct L18RoutePage: View {
    @Environment(\.cheinLang) private var lang
    var route: L18Route
    var back: () -> Void
    @State private var backs = 0

    static func ownsPage(_ id: String) -> Bool {
        L18Publish.pages.contains(where: { $0.id == id })
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            page
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .environment(\.l18PopAction, L18PopAction(run: back))
            if !Self.ownsPage(route.pageID) {
                coverBack
            }
        }
    }

    /// Another lane's page keeps its own back control, which cannot pop this push; this one covers it.
    private var coverBack: some View {
        Button {
            backs += 1
            back()
        } label: {
            Image(systemName: "chevron.left")
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinSpace.hit, height: CheinSpace.hit)
                .background(CheinColor.surface, in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(L18PressStyle(scale: 0.88))
        .padding(.leading, CheinSpace.side)
        .padding(.top, CheinRadius.xs)
        .accessibilityLabel(Text(CheinCopy(zh: "返回", en: "Back").text(lang)))
        .cheinHaptic(.light, trigger: backs)
    }

    @ViewBuilder private var page: some View {
        if Self.ownsPage(route.pageID) {
            L18PublishScreen(pageID: route.pageID, state: route.state, params: route.params)
        } else {
            CheinRoutedPage(id: route.pageID, state: route.state, params: route.params) {
                L18RouteFallback(pageID: route.pageID)
            }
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
