import CheinRoute
import SwiftUI
import CheinDesign

public enum L17Topics {
    /// Phone linking at the checkout (#667) and the share pictures. Release has none.
    private static var linkStates: [String] {
        #if DEBUG
        return ["link-start", "link-phone", "link-phone-filled", "link-confirm", "link-phone-daily", "link-code", "link-code-wrong",
         "link-code-locked", "link-code-daily", "link-code-offline", "link-done", "link-done-empty", "link-done-switched", "link-owned",
         "link-join", "link-join-empty", "link-expired", "link-both", "link-frozen", "link-cancelled", "share", "cover-share", "runs"]
        #else
        return []
        #endif
    }

    /// `@live` host states (L17LiveSample.swift): the live views with scripted answers. Release has none.
    private static func liveStates(_ page: String) -> [String] {
        #if DEBUG
        return L17LiveSampleScenario.states(for: page)
        #else
        return []
        #endif
    }

    public static let pages: [CheinPageSpec] = [
        CheinPageSpec(id: "my-projects", title: "我的项目", states: ["normal", "templates", "activities", "activities-plain", "loading", "empty", "error", "refreshing", "capped", "signed-out", "no-permission", "tpl-loading", "tpl-error", "tpl-denied", "live"]),
        CheinPageSpec(id: "project-detail", title: "项目主页", states: ["normal", "review", "rejected", "draft", "loading", "error", "empty", "no-permission", "live"]),
        CheinPageSpec(id: "info-guide", title: "城瘾玩法", states: ["normal", "loading", "empty", "error", "tpl-error", "docs-error", "tpl-empty", "docs-empty"] + liveStates("info-guide")),
        CheinPageSpec(id: "info-detail", title: "玩法详情", states: ["normal", "loading", "missing-param", "unavailable", "error"] + liveStates("info-detail")),
        CheinPageSpec(id: "earnings", title: "账户收益", states: ["normal", "loading", "empty", "error", "signed-out", "no-permission", "live"]),
        CheinPageSpec(id: "income-detail", title: "收益明细", states: ["normal", "brand", "empty", "error", "capsule-empty", "loading", "signed-out", "no-permission", "profit-empty", "profit-denied", "profit-error", "profit-login", "live"]),
        CheinPageSpec(id: "earnings-analysis", title: "分析", states: ["normal", "loading", "empty", "error", "signed-out", "live"]),
        CheinPageSpec(id: "template-detail", title: "玩法", states: ["normal", "loading", "error", "missing-param", "signed-out", "mine", "off-shelf", "rejected", "report"] + liveStates("template-detail")),
        CheinPageSpec(id: "topic-preview", title: "主题模板", states: ["normal", "loading", "error", "missing-param"]),
        CheinPageSpec(id: "topic-template-detail", title: "主题模板", states: ["normal", "loading", "error", "missing-param"] + liveStates("topic-template-detail")),
        CheinPageSpec(id: "template-shelf", title: "模板货架", states: ["normal", "loading", "empty", "error"] + liveStates("template-shelf")),
        CheinPageSpec(id: "topic-detail", title: "主题详情", states: ["normal", "route", "loading", "error", "missing-param", "signed-out", "sold-out", "ended", "applied", "offline", "prep-done", "prep-night", "prep-loading", "prep-error", "prep-refused", "club-session", "club-ended"] + linkStates + L17StartSample.states + liveStates("topic-detail")),
        CheinPageSpec(id: "topic-tickets", title: "主题", states: ["normal", "open", "loading", "error", "empty"] + liveStates("topic-tickets")),
        CheinPageSpec(id: "my-templates", title: "我的模板", states: ["normal", "favorites", "imported", "empty", "loading", "error", "signed-out"] + liveStates("my-templates"))
    ]
}

extension L17Topics {
    /// Only the host's catalog can select a real project, article, template or ticket — when no live provider is
    /// registered. With live data (signed in) every page below reads it natively and nothing is bridged.
    static func sessionEntry(for page: String) -> String? {
        switch page {
        case "project-detail": "my-projects"
        case "info-detail": "info-guide"
        case "template-detail", "template-shelf", "topic-preview", "topic-template-detail": "template-shelf"
        case "topic-detail", "topic-tickets": "topic-list"
        default: nil
        }
    }
}

public struct L17TopicsScreen: View {
    @Environment(\.cheinSessionPage) private var sessionPage
    @Environment(\.cheinLocalBack) private var localBack
    private let pageID: String
    @State private var session: L17Session
    @State private var path: [L17Route] = []

    public init(pageID: String, state: String) {
        self.init(pageID: pageID, state: state, params: [:])
    }

    /// Entry with the prototype's push `params` (id, host, mine …), for routers that carry them.
    public init(pageID: String, state: String, params: [String: String]) {
        self.pageID = pageID
        var start: (state: String, params: [String: String]) = (state, params)
        #if DEBUG
        // `@live` host states (L17LiveSample.swift): the live view with scripted answers, as `normal` with its id.
        // Every screen sets it, so a sample state opened after a live one draws the samples again.
        if let scenario = L17LiveSampleScenario(rawValue: state), L17LiveSampleScenario.states(for: pageID).contains(state) {
            L17Live.sampleScenario = scenario
            if scenario == .mine { L17LiveCache.projectRefs["live-template-12"] = ("template", 12) }
            var pushed = params
            if pushed["id"] == nil, let id = L17LiveSampleScenario.pushID(pageID, scenario) { pushed["id"] = id }
            _session = State(initialValue: L17Session(pageState: scenario.pageState, params: pushed))
            return
        }
        L17Live.sampleScenario = nil
        // 我的项目, 项目主页 and the money pages (L17ProjectsLiveSample.swift): their own scripted provider.
        if let live = L17ProjectsLiveSample.install(pageID: pageID, state: state, params: params) { start = live }
        #endif
        _session = State(initialValue: L17Session(pageState: start.state, params: start.params))
    }

    public var body: some View {
        if let sessionPage, !L17Live.isLive, let entry = L17Topics.sessionEntry(for: path.last?.id ?? pageID) {
            if let target = CheinSessionPage.path(for: entry) {
                sessionPage(target)
                    .environment(\.cheinLocalBack, { leaveSessionPage() })
            } else {
                L17EmptyState(
                    symbol: "exclamationmark.triangle",
                    title: L17Copy("此页面暂不可用", "This page is currently unavailable"),
                    actionTitle: L17Copy("返回", "Back"),
                    action: leaveSessionPage
                )
            }
        } else {
            topicStack
        }
    }

    private func leaveSessionPage() {
        if !path.isEmpty { path.removeLast() }
        else if let localBack { localBack() }
        else { CheinRoute.exitRoute() }
    }

    private var topicStack: some View {
        // Every `session.go(id)` pushes a real page: this lane's own screen, or the owning lane's
        // screen through `CheinRoutedPage` (proto `data-push`), with system swipe-back.
        CheinLaneStack(path: $path) {
            L17PageFrame(pageID: pageID, isRoot: true, session: $session, path: $path)
        } destination: { route in
            L17PushedPage(route: route, path: $path)
        }
        .background { Color.clear.preference(key: CheinInnerNavigation.self, value: !path.isEmpty) }
    }
}

/// One pushed page in the lane's stack. `serial` keeps two pushes of the same id distinct.
struct L17Route: Hashable {
    let id: String
    let serial: Int
    var params: [String: String] = [:]
    var state: String = "normal"
}

/// A pushed page owns a fresh session, like a newly rendered prototype screen.
struct L17PushedPage: View {
    let route: L17Route
    @Binding var path: [L17Route]
    @State private var session: L17Session

    init(route: L17Route, path: Binding<[L17Route]>) {
        self.route = route
        _path = path
        _session = State(initialValue: L17Session(pageState: route.state, params: route.params))
    }

    var body: some View {
        L17PageFrame(pageID: route.id, params: route.params, session: $session, path: $path)
    }
}

/// Host chrome + page body, and the bridge from session intents (go / back) to the stack.
struct L17PageFrame: View {
    let pageID: String
    var params: [String: String] = [:]
    var isRoot = false
    @Binding var session: L17Session
    @Binding var path: [L17Route]
    @Environment(\.dismiss) private var dismiss
    @Environment(\.isPresented) private var isPresented
    @Environment(\.cheinLocalBack) private var localBack

    var body: some View {
        L17Host(session: $session) {
            L17TopicsPage(pageID: pageID, params: params, session: $session)
        }
        .environment(\.l17Back, back)
        .onChange(of: session.destination) { _, next in
            guard let next else { return }
            let params = session.destinationParams
            let state = session.destinationState
            session.destination = nil
            session.destinationParams = [:]
            session.destinationState = "normal"
            session.presented = nil
            path.append(L17Route(id: next, serial: (path.last?.serial ?? 0) + 1, params: params, state: state))
        }
        .onChange(of: session.backTick) { _, _ in
            back()
        }
    }

    /// The lane root goes back the way its host says (a pushed page's `dismiss`, or the frame of a container's own
    /// in-screen stack); a pushed page pops itself.
    private func back() {
        if isRoot, let localBack { localBack() } else if isPresented { dismiss() } else { CheinRoute.exitRoute() }
    }
}

private enum L17BackKey: EnvironmentKey {
    static let defaultValue: (@MainActor () -> Void)? = nil
}

extension EnvironmentValues {
    var l17Back: (@MainActor () -> Void)? {
        get { self[L17BackKey.self] }
        set { self[L17BackKey.self] = newValue }
    }
}

/// Back chevron that pops the page it sits on (wave 1 left these as no-ops).
struct L17BackButton: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.isPresented) private var isPresented
    @Environment(\.l17Back) private var back
    @Environment(\.cheinPushedPage) private var pushed

    var body: some View {
        // A pushed page has the system back; at the lane's root (opened from another lane) go back there.
        if !pushed {
            CheinBackButton {
                if let back { back() } else if isPresented { dismiss() } else { CheinRoute.exitRoute() }
            }
        }
    }
}

struct L17TopicsPage: View {
    let pageID: String
    var params: [String: String] = [:]
    @Binding var session: L17Session

    @ViewBuilder private var topicDetail: some View {
        #if DEBUG && os(iOS)
        if L17ShareSample.states.contains(session.pageState), !L17Live.isLive {
            L17ShareSample(state: session.pageState)
        } else {
            L17TopicDetail(session: $session)
        }
        #else
        L17TopicDetail(session: $session)
        #endif
    }

    var body: some View {
        switch pageID {
        case "my-projects":
            L17MyProjects(session: $session)
        case "project-detail":
            L17ProjectDetail(session: $session)
        case "info-guide":
            L17InfoGuide(session: $session)
        case "info-detail":
            L17InfoDetail(session: $session)
        case "earnings":
            L17Earnings(session: $session)
        case "income-detail":
            L17IncomeDetail(session: $session)
        case "earnings-analysis":
            L17Analysis(session: $session)
        case "template-detail":
            L17TemplateDetail(session: $session)
        case "topic-preview":
            L17TopicPreview(session: $session)
        case "topic-template-detail":
            L17TopicTemplateDetail(session: $session)
        case "template-shelf":
            L17TemplateShelf(session: $session)
        case "topic-detail":
            topicDetail
        case "topic-tickets":
            L17TopicTickets(session: $session)
        case "my-templates":
            if U3MyProjectsTemplatesGate.enabled { U3MyProjectsTemplatesRedirect(session: $session) } else {
            L17MyTemplates(session: $session)
            }
        default:
            CheinRoutedPage(id: pageID, state: session.pageState, params: params) { L17EmptyState(symbol: "info.circle", title: L17Copy("此页面暂不可用", "This page isn't available")) }
        }
    }
}
