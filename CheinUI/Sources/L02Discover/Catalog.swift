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
            states: ["normal", "loading", "empty", "error", "signed-out", "refreshing"]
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
            states: ["normal", "denied", "quiet"]
        ),
        CheinPageSpec(
            id: "scan-entry",
            title: "扫一扫",
            states: ["normal", "found", "invalid", "no-camera", "link"]
        )
    ]
}

public struct L02DiscoverScreen: View {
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
        .task(id: session.toastID) {
            guard session.toast != nil else { return }
            try? await Task.sleep(nanoseconds: L02Timing.toast)
            session.toast = nil
        }
    }

    @ViewBuilder
    private var page: some View {
        let frame = session.stack.last ?? L02Frame(id: "home-feed", state: "normal")
        switch frame.id {
        case "home-feed": L02HomeFeed(state: frame.state)
        case "topic-list": L02TopicList(state: frame.state)
        case "activity-list": L02ActivityList(state: frame.state)
        case "merchant-intro": L02MerchantIntro(state: frame.state)
        case "search": L02Search(state: frame.state)
        case "search-results": L02SearchResults(state: frame.state)
        case "search-map": L02SearchMap(state: frame.state)
        case "city-picker": L02CityPicker(state: frame.state)
        case "square": L02Square(state: frame.state)
        case "my-likes": L02MyLikes(state: frame.state)
        case "notifications": L02Notifications(state: frame.state)
        case "notify-settings": L02NotifySettings(state: frame.state)
        case "scan-entry": L02ScanEntry(state: frame.state)
        default:
            L02StateBox(
                title: L02Copy.missingPage.text(lang),
                detail: frame.id,
                action: nil,
                actionTitle: nil
            )
        }
    }
}
