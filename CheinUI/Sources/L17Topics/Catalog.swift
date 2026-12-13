import CheinRoute
import SwiftUI
import CheinDesign

public enum L17Topics {
    public static let pages: [CheinPageSpec] = [
        CheinPageSpec(id: "my-projects", title: "我的项目", states: ["normal", "templates", "activities", "loading", "empty", "error", "signed-out"]),
        CheinPageSpec(id: "project-detail", title: "项目主页", states: ["normal", "review", "rejected", "draft", "loading", "error", "empty"]),
        CheinPageSpec(id: "info-guide", title: "城瘾玩法", states: ["normal", "loading", "empty", "error"]),
        CheinPageSpec(id: "info-detail", title: "玩法详情", states: ["normal", "loading", "missing-param", "unavailable", "error"]),
        CheinPageSpec(id: "earnings", title: "账户收益", states: ["normal", "loading", "empty", "error", "signed-out"]),
        CheinPageSpec(id: "income-detail", title: "收益明细", states: ["normal", "brand", "empty", "error", "capsule-empty"]),
        CheinPageSpec(id: "earnings-analysis", title: "分析", states: ["normal", "loading", "empty", "error", "signed-out"]),
        CheinPageSpec(id: "template-detail", title: "玩法", states: ["normal", "loading", "error", "missing-param", "signed-out", "mine", "off-shelf", "rejected"]),
        CheinPageSpec(id: "topic-preview", title: "主题模板", states: ["normal", "loading", "error", "missing-param"]),
        CheinPageSpec(id: "topic-template-detail", title: "主题模板", states: ["normal", "loading", "error", "missing-param"]),
        CheinPageSpec(id: "template-shelf", title: "模板货架", states: ["normal", "loading", "empty", "error"]),
        CheinPageSpec(id: "topic-detail", title: "主题详情", states: ["normal", "route", "loading", "error", "missing-param", "signed-out", "sold-out", "ended", "applied", "offline"]),
        CheinPageSpec(id: "topic-tickets", title: "主题", states: ["normal", "loading", "error", "empty"])
    ]
}

public struct L17TopicsScreen: View {
    private let pageID: String
    @State private var session: L17Session

    public init(pageID: String, state: String) {
        self.pageID = pageID
        _session = State(initialValue: L17Session(pageState: state))
    }

    public var body: some View {
        L17Host(session: $session) {
            L17TopicsPage(pageID: pageID, session: $session)
        }
    }
}

struct L17TopicsPage: View {
    let pageID: String
    @Binding var session: L17Session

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
            L17TopicDetail(session: $session)
        case "topic-tickets":
            L17TopicTickets(session: $session)
        default:
            CheinRoutedPage(id: pageID) { L17EmptyState(symbol: "info.circle", title: L17Copy("这一页不在主题这条线里", "This page is outside the topics lane")) }
        }
    }
}
