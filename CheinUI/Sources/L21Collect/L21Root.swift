import CheinDesign
import CheinRoute
import SwiftUI

/// One page of the lane on the system navigation path (or in the full-screen cover).
struct L21Route: Hashable, Identifiable {
    let id = UUID()
    var page: String
    var state: String
    var params: [String: String] = [:]
}

/// The lane's navigation: pushes go on the system stack (system back, edge swipe); the AR find and the merchant's
/// make flow are full-screen covers (type E, Close leading).
@MainActor
final class L21Nav: ObservableObject {
    @Published var path: [L21Route] = []
    @Published var cover: L21Route?
    /// Merchant home row after the make flow submits (`sc-make` submitted → 回到商家首页 review).
    @Published var merchantRow: String?
    var exit: () -> Void = {}

    static let coverPages: Set<String> = ["sc-find", "sc-make"]

    func open(_ page: String, state: String = "normal", params: [String: String] = [:]) {
        let route = L21Route(page: page, state: state, params: params)
        if Self.coverPages.contains(page) {
            cover = route
        } else {
            cover = nil
            path.append(route)
        }
    }

    /// Close on a cover: the cover goes; a cover that is the lane's own root leaves the lane.
    func close(rootCover: Bool) {
        cover = nil
        if rootCover && path.isEmpty { exit() }
    }

    /// The page the lane was opened on.
    var rootPage = ""

    /// Goes to `page`: back to it when it is already on the path (or the root), pushed otherwise; closes a cover.
    func show(_ page: String) {
        cover = nil
        if rootPage == page {
            path.removeAll()
        } else if let index = path.lastIndex(where: { $0.page == page }) {
            path.removeSubrange((index + 1)...)
        } else {
            path.append(L21Route(page: page, state: "normal"))
        }
    }

    func back() {
        if path.isEmpty { exit() } else { path.removeLast() }
    }
}

struct L21Page: View {
    let route: L21Route
    var isRoot = false

    var body: some View {
        switch route.page {
        case "sc-collection": L21CollectionPage(initial: route.state)
        case "sc-item": L21ItemPage(state: route.state, itemID: route.params["id"])
        case "sc-merchant-home": L21MerchantHomePage(initial: route.state)
        case "sc-find": L21FindPage(initial: route.state, itemID: route.params["id"], isRoot: isRoot)
        case "sc-make": L21MakePage(initial: route.state, isRoot: isRoot)
        default: CheinRoutedPage(id: route.page, params: route.params) { CheinUnavailable() }
        }
    }
}

public struct L21CollectScreen: View {
    private let root: L21Route
    @StateObject private var nav = L21Nav()
    @Environment(\.cheinLocalBack) private var localBack

    public init(pageID: String, state: String, params: [String: String] = [:]) {
        root = L21Route(page: pageID, state: state, params: params.filter { $0.key == "id" })
    }

    private var rootIsCover: Bool { L21Nav.coverPages.contains(root.page) }

    public var body: some View {
        CheinLaneStack(path: $nav.path) {
            if rootIsCover {
                // A cover page reached as a route: the page under it is the plain ground; the cover is the page.
                L21CoverLauncher(route: root)
            } else {
                L21Page(route: root, isRoot: true)
            }
        } destination: { route in
            L21Page(route: route)
        } chrome: { content in
            // Inside another lane's stack each pushed page is built by that stack: hand it the lane's navigation.
            content.environmentObject(nav)
        }
        .environmentObject(nav)
        .l21Cover(item: $nav.cover) { route in
            L21Page(route: route, isRoot: rootIsCover && route.page == root.page && nav.path.isEmpty)
                .environmentObject(nav)
                .cheinOwnsNavigation()
        }
        .onAppear {
            let back = localBack
            nav.rootPage = root.page
            nav.exit = { if let back { back() } else { _ = CheinRoute.exitRoute() } }
        }
    }
}

/// Presents the root cover once; when it closes the lane closes with it.
private struct L21CoverLauncher: View {
    let route: L21Route
    @EnvironmentObject private var nav: L21Nav
    @State var launched = false

    var body: some View {
        CheinPalette.player.ground
            .ignoresSafeArea()
            .onAppear {
                guard !launched else { return }
                launched = true
                nav.cover = route
            }
    }
}

extension View {
    /// The system full-screen cover on iOS (a sheet where covers do not exist).
    func l21Cover<Item: Identifiable, Content: View>(item: Binding<Item?>, @ViewBuilder content: @escaping (Item) -> Content) -> some View {
        #if os(iOS)
        fullScreenCover(item: item, content: content)
        #else
        sheet(item: item, content: content)
        #endif
    }
}
