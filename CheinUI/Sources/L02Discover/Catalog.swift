import CheinRoute
import SwiftUI
import CheinDesign

public enum L02Discover {
    /// Prototype registration order. `merchant-intro` states are the ones `merchant.js`
    /// writes over the earlier explainer in `feed.js` — that is the page the prototype renders.
    public static let pages: [CheinPageSpec] = [
        CheinPageSpec(
            id: "home-feed",
            title: "首页",
            states: ["normal", "loading", "error", "empty", "refreshing", "load-more-error", "locate", "offline", "splash", "promo"]
        ),
        CheinPageSpec(
            id: "topic-list",
            title: "推荐主题",
            states: ["normal", "loading", "empty", "error", "refreshing", "offline", "live", "live-empty"]
        ),
        CheinPageSpec(
            id: "activity-list",
            title: "官方活动",
            states: ["normal", "loading", "empty", "error", "signed-out", "refreshing", "denied", "live"]
        ),
        CheinPageSpec(
            id: "merchant-intro",
            title: "成为商家",
            states: ["normal", "step1", "step2", "step3", "step4", "submitting", "failed", "success", "applied", "rejected", "approved", "has-clubs", "loading", "error", "signed-out"]
        ),
        CheinPageSpec(
            id: "search",
            title: "搜索",
            states: ["normal", "no-history", "no-category", "loading", "error", "live"]
        ),
        CheinPageSpec(
            id: "search-results",
            title: "搜索结果",
            states: ["normal", "loading", "empty", "error", "load-more-error", "club-denied", "live"]
        ),
        CheinPageSpec(
            id: "search-map",
            title: "地图找活动",
            states: ["normal", "loading", "empty", "error", "no-permission", "offline"]
        ),
        CheinPageSpec(
            id: "city-picker",
            title: "选择城市",
            states: ["normal", "locating", "no-permission", "error"]
        ),
        CheinPageSpec(
            id: "square",
            title: "帖文",
            states: ["normal", "no-media", "long-value", "owner", "loading", "comments-empty", "comments-error", "submitting", "error", "gone", "missing-param", "closed", "unavailable", "report"]
        ),
        CheinPageSpec(
            id: "my-likes",
            title: "我的收藏",
            states: ["normal", "loading", "refreshing", "partial", "empty", "error", "signed-out", "live", "live-empty", "live-more"]
        ),
        CheinPageSpec(
            id: "notifications",
            title: "通知",
            states: ["normal", "loading", "empty", "error", "signed-out", "offline", "invite", "live", "live-empty"]
        ),
        CheinPageSpec(
            id: "notify-settings",
            title: "通知设置",
            states: ["normal", "denied", "quiet", "loading", "error", "signed-out", "live"]
        ),
        CheinPageSpec(
            id: "scan-entry",
            title: "扫一扫",
            states: ["normal", "found", "invalid", "no-camera", "link"]
        )
    ]
}

public struct L02DiscoverScreen: View {
    @Environment(\.cheinSessionPage) private var sessionPage
    @StateObject private var session: L02Session
    private let lang: CheinLang

    public init(pageID: String, state: String = "normal", lang: CheinLang = .zh) {
        #if DEBUG
        // The declared `live*` states (`states` in U3DiscoverLiveSample.swift): the live page with scripted answers
        // (CheinHost launches fresh for every shot). Other pages' `live*` states (search-map's own script) pass through
        // unchanged. The providers are in before the session is built, so it starts as a live session does.
        let opened = U3DiscoverLive.open(pageID, state)
        #else
        let opened = state
        #endif
        _session = StateObject(wrappedValue: L02Session(pageID: pageID, state: opened))
        self.lang = lang
    }

    public var body: some View {
        // Each frame above the first is a real navigation push: the system back and edge swipe pop exactly one.
        CheinLaneStack(path: pushes) {
            if let root = session.stack.first { screen(root) }
        } destination: { push in
            L02PushedFrame(push: push, session: session) { frame in screen(frame) }
        } chrome: { content in
            L02Chrome(session: session, lang: lang) { content }
        }
        .background { Color.clear.preference(key: CheinInnerNavigation.self, value: session.stack.count > 1) }
    }

    /// The frames above the first, as the lane path; a system pop drops those frames from the session.
    private var pushes: Binding<[L02Push]> {
        let session = session
        return Binding(
            get: { session.stack.dropFirst().map { L02Push(token: $0.token) } },
            set: { next in
                let kept: Set<UUID> = Set(next.map(\.token))
                let left: [L02Frame] = session.stack.enumerated().filter { $0.offset == 0 || kept.contains($0.element.token) }.map(\.element)
                if left.count != session.stack.count { session.stack = left }
            }
        )
    }

    @ViewBuilder
    private func screen(_ frame: L02Frame) -> some View {
        if L02Live.data != nil, L02Live.nativePages.contains(frame.id) {
            // Live data registered: this page is fully native (no old session screen).
            localScreen(frame)
        } else if let sessionPage, let path = CheinSessionPage.pathUnlessNative(for: frame.id) {
            // Wave 2: part-b pages (square, my-likes, notifications, notify-settings, scan-entry) skip the old screen
            // once live data is registered. QA-160: merchant-intro has no old screen; hosted, it is the mini-program intro.
            sessionPage(path)
                .environment(\.cheinLocalBack, { [weak session] in session?.pop() })
        } else {
            localScreen(frame)
        }
    }

    @ViewBuilder
    private func localScreen(_ frame: L02Frame) -> some View {
        switch frame.id {
        case "home-feed": L02HomeFeed(state: frame.state)
        case "topic-list": L02TopicList(state: frame.state)
        case "activity-list": L02ActivityList(state: frame.state)
        case "merchant-intro":
            // QA-182 / QA-193 (OD #12, merchant side light): wherever it is pushed (设置 → 成为商家, 首页, 消息), the page's
            // `cheinMerchantSide()` is a role boundary: light presentation, dark status bar and bar items (U10d).
            L02MerchantIntro(state: frame.state)
        case "search": L02Search(state: frame.state)
        case "search-results": L02SearchResults(state: frame.state)
        case "search-map": L02SearchMap(state: frame.state)
        case "city-picker": L02CityPicker(state: frame.state)
        case "square": L02Square(state: frame.state, params: frame.params)
        case "my-likes": L02MyLikes(state: frame.state)
        case "notifications": L02Notifications(state: frame.state)
        case "notify-settings": L02NotifySettings(state: frame.state)
        case "scan-entry": L02ScanEntry(state: frame.state)
        case L02Live.shopFrame:
            // A live shop row of 搜索结果: the app's shop page for the server id. Without one (never pushed) the
            // lane's missing-page box, never a sample.
            if let id = L02Live.shopID(type: "merchant", item: frame.params["id"]), let page = L02Live.data?.l02ShopPage(id: id) {
                page
            } else {
                L02StateBox(title: L02Copy.missingPage.text(lang), detail: nil, action: nil, actionTitle: nil)
            }
        default:
            CheinRoutedPage(id: frame.id, state: frame.state, params: frame.params) {
                L02StateBox(
                    title: L02Copy.missingPage.text(lang),
                    detail: frame.id,
                    action: nil,
                    actionTitle: nil
                )
            }
        }
    }
}

struct L02Push: Hashable {
    let token: UUID
}

/// A pushed frame, read live from the session so a state change (`replaceState`) re-renders it in place.
private struct L02PushedFrame<Content: View>: View {
    let push: L02Push
    @ObservedObject var session: L02Session
    let content: (L02Frame) -> Content

    var body: some View {
        if let frame = session.stack.first(where: { $0.token == push.token }) {
            content(frame).environment(\.l02Pushed, true)
        }
    }
}

/// The lane's environment, toast and undo bar, on every page it shows.
private struct L02Chrome<Content: View>: View {
    @ObservedObject var session: L02Session
    let lang: CheinLang
    @ViewBuilder let content: Content

    var body: some View {
        ZStack(alignment: .top) {
            content
            if let toast = session.toast {
                L02ToastBar(text: toast)
                    .padding(.top, CheinSpace.sectionTop)
            }
            if let undo = session.undo {
                VStack {
                    Spacer()
                    L02UndoBar(message: undo.message.text(lang)) {
                        undo.restore()
                        session.undo = nil
                        session.say(L02Copy.undone, lang)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, CheinSpace.sectionTop)
                }
            }
        }
        .environmentObject(session)
        .environment(\.cheinLang, lang)
        .task(id: session.toastID) {
            guard session.toast != nil else { return }
            try? await Task.sleep(nanoseconds: L02Timing.toast)
            session.toast = nil
        }
    }
}
