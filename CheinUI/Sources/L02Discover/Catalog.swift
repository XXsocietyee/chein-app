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
            states: ["normal", "loading", "empty", "error", "refreshing", "offline"]
        ),
        CheinPageSpec(
            id: "activity-list",
            title: "官方活动",
            states: ["normal", "loading", "empty", "error", "signed-out", "refreshing", "denied"]
        ),
        CheinPageSpec(
            id: "official-inbox",
            title: "官方活动邀约",
            states: ["normal", "loading", "error", "empty", "signed-out", "refreshing", "submitting", "action-error"]
        ),
        CheinPageSpec(
            id: "official-mine",
            title: "我发布的",
            states: ["normal", "loading", "error", "no-permission", "empty", "refreshing", "recover-error", "stats"]
        ),
        CheinPageSpec(
            id: "official-organizer",
            title: "主办控制台",
            states: ["ready", "loading", "missing", "denied", "error", "account", "blocked", "unknown", "paused", "form-error", "submitting", "success", "recovery"]
        ),
        CheinPageSpec(
            id: "merchant-intro",
            title: "成为商家",
            states: ["normal", "step1", "step2", "step3", "step4", "submitting", "failed", "success", "applied", "rejected", "approved", "has-clubs", "loading", "error", "signed-out"]
        ),
        CheinPageSpec(
            id: "search",
            title: "搜索",
            states: ["normal", "no-history", "no-category", "loading", "error"]
        ),
        CheinPageSpec(
            id: "search-results",
            title: "搜索结果",
            states: ["normal", "loading", "empty", "error", "load-more-error", "club-denied"]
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
            states: ["normal", "no-media", "long-value", "owner", "loading", "comments-empty", "comments-error", "submitting", "error", "gone", "missing-param", "closed", "unavailable"]
        ),
        CheinPageSpec(
            id: "my-likes",
            title: "我的收藏",
            states: ["normal", "loading", "refreshing", "partial", "empty", "error", "signed-out"]
        ),
        CheinPageSpec(
            id: "notifications",
            title: "通知",
            states: ["normal", "loading", "empty", "error", "signed-out", "offline"]
        ),
        CheinPageSpec(
            id: "notify-settings",
            title: "通知设置",
            states: ["normal", "denied", "quiet", "loading", "error", "signed-out"]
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
        _session = StateObject(wrappedValue: L02Session(pageID: pageID, state: state))
        self.lang = lang
    }

    public var body: some View {
        ZStack(alignment: .top) {
            page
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
        .background { Color.clear.preference(key: CheinInnerNavigation.self, value: session.stack.count > 1) }
        // The edge drag below pops this screen's own frames; the system swipe would pop the whole screen.
        .cheinSystemSwipeBack(session.stack.count > 1 ? false : nil)
        .task(id: session.toastID) {
            guard session.toast != nil else { return }
            try? await Task.sleep(nanoseconds: L02Timing.toast)
            session.toast = nil
        }
    }

    @State private var edge: CGFloat = 0
    @State private var edgeArmed = false

    @ViewBuilder
    private var page: some View {
        GeometryReader { geo in
            ZStack {
                ForEach(Array(session.stack.enumerated()), id: \.element.token) { index, frame in
                    let top = index == session.stack.count - 1
                    let width = max(geo.size.width, 1)
                    let progress = min(1, max(0, edge) / width)
                    framed(frame, above: index > 0)
                        .frame(width: geo.size.width, height: geo.size.height)
                        .offset(x: top ? edge : -width * 0.3 * (1 - progress))
                        .zIndex(Double(index))
                        .transition(.move(edge: .trailing))
                        .allowsHitTesting(top && edge == 0)
                        .accessibilityHidden(!top)
                }
            }
            .simultaneousGesture(edgeSwipe(geo.size.width))
        }
    }

    private func edgeSwipe(_ width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: CheinSpace.side)
            .onChanged { value in
                guard session.stack.count > 1, value.startLocation.x < CheinSpace.side + CheinRadius.s else { return }
                guard abs(value.translation.width) > abs(value.translation.height) else { return }
                edgeArmed = true
                var tx = Transaction()
                tx.disablesAnimations = true
                withTransaction(tx) { edge = max(0, value.translation.width) }
            }
            .onEnded { value in
                guard edgeArmed else { return }
                edgeArmed = false
                let go = value.translation.width > abs(value.translation.height) && value.predictedEndTranslation.width > width * 0.5
                if go {
                    withAnimation(CheinMotion.swipeBackFinish) { edge = width }
                    let origin = session.stack.last?.token
                    Task {
                        defer { edge = 0 }
                        try? await Task.sleep(nanoseconds: L02Timing.beat)
                        guard !Task.isCancelled, session.stack.count > 1, session.stack.last?.token == origin else { return }
                        session.pop(animated: false)
                    }
                } else {
                    withAnimation(CheinMotion.swipeBackCancel) { edge = 0 }
                }
            }
    }

    /// A frame above the first pops back to the one below it, also from a lane root the frame shows.
    @ViewBuilder
    private func framed(_ frame: L02Frame, above: Bool) -> some View {
        if above {
            screen(frame).cheinInScreenBack({ [weak session] in session?.pop() })
        } else {
            screen(frame)
        }
    }

    @ViewBuilder
    private func screen(_ frame: L02Frame) -> some View {
        if L02Live.data != nil, L02Live.nativePages.contains(frame.id) {
            // Live data registered: this page is fully native (no old session screen).
            localScreen(frame)
        } else if let sessionPage, let path = CheinSessionPage.pathUnlessNative(for: frame.id == "merchant-intro" ? "home-feed" : frame.id) {
            // Wave 2: part-b pages (square, my-likes, notifications, notify-settings, scan-entry) and the
            // borrowed home-feed id of merchant-intro skip the old screen once live data is registered.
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
        case "official-inbox": L02OfficialInbox(state: frame.state)
        case "official-mine": L02OfficialMine(state: frame.state)
        case "official-organizer": L02OfficialOrganizer(state: frame.state)
        case "merchant-intro": L02MerchantIntro(state: frame.state)
        case "search": L02Search(state: frame.state)
        case "search-results": L02SearchResults(state: frame.state)
        case "search-map": L02SearchMap(state: frame.state)
        case "city-picker": L02CityPicker(state: frame.state)
        case "square": L02Square(state: frame.state, params: frame.params)
        case "my-likes": L02MyLikes(state: frame.state)
        case "notifications": L02Notifications(state: frame.state)
        case "notify-settings": L02NotifySettings(state: frame.state)
        case "scan-entry": L02ScanEntry(state: frame.state)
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
