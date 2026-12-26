import CheinRoute
import CheinDesign
import SwiftUI

public enum L12Passes {
    public static let pages: [CheinPageSpec] = [
        CheinPageSpec(id: "market", title: "通行证", states: ["normal", "loading", "error", "empty", "signed-out"]),
        CheinPageSpec(id: "market-pass", title: "通行证详情", states: ["normal", "gift", "signed-out", "unavailable", "requote", "checkout", "loading", "error", "missing-param"]),
        CheinPageSpec(id: "market-pass-order", title: "通行证订单", states: ["normal", "pending", "refund-form", "refunding", "refunded", "refund-rejected", "loading", "error", "missing-param", "signed-out"]),
        CheinPageSpec(id: "market-membership", title: "城瘾30天通行证", states: ["normal", "active", "not-open", "merchant", "loading", "error"] + L12PassShop.sampleStates),
        CheinPageSpec(id: "market-library", title: "游戏主题库", states: ["normal", "loading", "empty", "error"]),
        CheinPageSpec(id: "market-gift", title: "领取礼品", states: ["normal", "claimed", "failed", "unknown", "code", "missing-param"]),
        CheinPageSpec(id: "pass-reveal", title: "通行证", states: ["normal", "active", "merchant"]),
        CheinPageSpec(id: "participation-list", title: "我的参与", states: ["normal", "loading", "empty", "error", "privacy", "signed-out", "detail", "filter-empty", "refreshing"]),
        CheinPageSpec(id: "participation-detail", title: "参与详情", states: ["normal", "completed", "soon", "modify", "contact", "host", "links", "entry-error", "loading", "error", "missing-param", "cancel-confirm", "cancelled", "signed-out", "cancel"])
    ]
}

public struct L12PassesRoot: View {
    private let pageID: String
    private let state: String
    private let params: [String: String]
    private let lang: CheinLang
    @StateObject private var session = L12Session()

    public init(pageID: String = "market", state: String = "normal", params: [String: String] = [:], lang: CheinLang = .zh) {
        self.pageID = pageID
        self.state = state
        self.params = params
        self.lang = lang
    }

    public var body: some View {
        #if DEBUG
        let _ = L12LiveSample.use(pageID: pageID, state: state)
        #endif
        CheinLaneStack(path: $session.path) {
            L12Page(pageID: pageID, state: state, params: params, showsBack: false)
        } destination: { destination in
            L12Page(pageID: destination.pageID, state: destination.state, params: destination.params, showsBack: true)
        } chrome: { page in
            page
                .environmentObject(session)
                .environment(\.cheinLang, lang)
        }
        #if os(iOS)
        .fullScreenCover(item: $session.topic, content: topicPage)
        #else
        .sheet(item: $session.topic, content: topicPage)
        #endif
        .environmentObject(session)
        .environment(\.cheinLang, lang)
        .preference(key: CheinInnerNavigation.self, value: !session.path.isEmpty)
        .animation(CheinMotion.push, value: session.path.count)
        .preferredColorScheme(.dark)
        .tint(CheinColor.textPrimary)
        .cheinHaptic(session.toastHaptic, trigger: session.toastTick)
        .overlay(alignment: .bottom) {
            if let toast = session.toast {
                L12ToastBanner(text: toast)
                    .padding(.bottom, CheinSpace.sectionTop)
                    .allowsHitTesting(false)
            }
        }
        .task(id: session.toastTick) {
            await session.dismissToast()
        }
    }

    private func topicPage(_ destination: L12Destination) -> some View {
        CheinRoutedPage(id: destination.pageID, state: destination.state, params: destination.params)
            .cheinOwnsNavigation()
    }
}

struct L12Page: View {
    let pageID: String
    let state: String
    let params: [String: String]
    let showsBack: Bool

    @ViewBuilder
    var body: some View {
        #if DEBUG
        if L12LiveSample.handles(pageID, state) {
            // The live path with scripted answers: the screens start as in the app (`normal`) and read `L12Live.data`.
            L12Page(pageID: pageID, state: "normal", params: params["id"] == nil ? ["id": L12LiveSample.recordID(state)] : params,
                    showsBack: showsBack)
        } else {
            screen
        }
        #else
        screen
        #endif
    }

    @ViewBuilder
    private var screen: some View {
        switch pageID {
        case "market":
            MarketScreen(state: state, showsBack: showsBack)
        case "market-pass":
            MarketPassScreen(state: state, showsBack: showsBack, productID: params["id"])
        case "market-pass-order":
            MarketPassOrderScreen(state: state, showsBack: showsBack, orderNo: params["no"] ?? params["orderNo"])
        case "market-membership":
            MarketMembershipScreen(state: state, showsBack: showsBack)
        case "market-library":
            MarketLibraryScreen(state: state, showsBack: showsBack)
        case "market-gift":
            MarketGiftScreen(state: state, showsBack: showsBack, mode: params["mode"], token: params["token"])
        case "pass-reveal":
            PassRevealScreen(state: state, showsBack: showsBack)
        case "participation-list":
            ParticipationListScreen(state: state, showsBack: showsBack)
        case "participation-detail":
            ParticipationDetailScreen(state: state, showsBack: showsBack, recordID: params["id"])
        case L12OrientScore.pageID:
            // A record's 定向成绩 carries the ids of the score read; the app draws that page. Without them the routed
            // orient-score stays (L16 sends a live id-less entry to 我的参与).
            if let page = L12OrientScore.page(params) {
                page
            } else {
                L12HandoffScreen(pageID: "orient-score", state: state, params: [:], showsBack: showsBack)
            }
        default:
            L12HandoffScreen(pageID: pageID, state: state, params: params, showsBack: showsBack)
        }
    }
}

/// `orient-score` with the ids from a participation record (`L12LiveRecord.scoreParams`).
enum L12OrientScore {
    /// The lane's own stack entry: it never leaves the passes stack, so it is not the routed `orient-score` (L16).
    static let pageID = "participation-score"

    @MainActor static func page(_ params: [String: String]) -> AnyView? {
        guard let topic = params["topicId"], let activity = params["activityId"], !topic.isEmpty, !activity.isEmpty,
              let data = L12Live.data else { return nil }
        return data.orientScorePage(topicID: topic, activityID: activity)
    }

    @MainActor static func canOpen(_ params: [String: String]) -> Bool {
        page(params) != nil
    }
}

struct L12HandoffScreen: View {
    @Environment(\.cheinLang) private var lang
    let pageID: String
    var state: String = "normal"
    let params: [String: String]
    let showsBack: Bool

    private var detail: String {
        let id = CheinLink.to(pageID)
        guard !params.isEmpty else { return id }
        let extra = params.keys.sorted().map { "\($0) \(params[$0] ?? "")" }.joined(separator: "\n")
        return "\(id)\n\(extra)"
    }

    var body: some View {
        CheinRoutedPage(id: pageID, state: state, params: params) { laneFallback }
    }

    @ViewBuilder private var laneFallback: some View {
        L12Nav(title: "", showsBack: showsBack) {
            L12Status(symbol: "arrow.right", title: L12Copy.nextPage.text(lang))
        }
    }
}
