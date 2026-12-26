#if DEBUG
import CheinRoute
import Foundation
import SwiftUI

/// The signed-in app's own views of 我的项目, 项目主页 and the money pages, with scripted answers: the `@live` host
/// states (`host-states.txt`) beside the approved pages' sample states. DEBUG only; the app never registers it.
enum L17ProjectsLiveSample {
    /// Pages with an `@live` state.
    static let pages: Set<String> = ["my-projects", "project-detail", "earnings", "income-detail", "earnings-analysis"]

    /// The live route project-detail opens (`live-topic-<id>`).
    static let detailID = "live-topic-301"

    /// `project-detail@live-no-cover`: a route on sale whose row has no cover (the stamp's dark tile).
    static let noCoverID = "live-topic-304"

    /// `project-detail@live-ended`: a route whose dates are over (已结束, never 售票中).
    static let endedID = "live-topic-305"

    /// Registers the scripted provider and turns `live` into the page's own live state. Nil when `state` is not live.
    @MainActor
    static func install(pageID: String, state: String, params: [String: String]) -> (state: String, params: [String: String])? {
        let noCover: Bool = pageID == "project-detail" && state == "live-no-cover"
        let ended: Bool = pageID == "project-detail" && state == "live-ended"
        guard (state == "live" && pages.contains(pageID)) || noCover || ended else { return nil }
        CheinData.register(L17TopicsData.self, L17ProjectsLiveSampleData.shared)
        var next = params
        if pageID == "project-detail", next["id"] == nil { next["id"] = noCover ? noCoverID : ended ? endedID : detailID }
        return ("normal", next)
    }
}

@MainActor
private final class L17ProjectsLiveSampleData: L17TopicsData {
    static let shared = L17ProjectsLiveSampleData()

    var l17SignedIn: Bool { true }
    var l17ProjectWrites: Bool { true }
    var l17CancelActivity: Bool { true }

    private var projects: [String: [L17LiveProject]] = [
        "topic": [
            L17LiveProject(id: 301, kind: "topic", title: "老城厢年份线索", state: "running", stateText: "进行中",
                           when: "", address: "上海市黄浦区", signups: 46, views: 1288, invite: false,
                           cover: "topic-template/covers/topic-old-movie.jpg").dated("2026-12-13 00:00:00", "2027-01-31 23:59:59"),
            L17LiveProject(id: 302, kind: "topic", title: "苏州河夜行", state: "pending", stateText: "审核中",
                           when: "", address: "上海市普陀区", signups: 0, views: 37, invite: false,
                           cover: "topic-template/covers/topic-fe-night.jpg").dated("2026-12-27", "2027-02-28"),
            L17LiveProject(id: 303, kind: "topic", title: "武康路建筑寻踪", state: "offline", stateText: "已下架",
                           when: "", address: "上海市徐汇区", signups: 112, views: 3402, invite: false,
                           cover: "topic-template/covers/topic-shanghai-slice.jpg"),
            // No cover: `project-detail@live-no-cover`.
            L17LiveProject(id: 304, kind: "topic", title: "愚园路弄堂寻宝", state: "running", stateText: "进行中",
                           when: "", address: "上海市长宁区", signups: 12, views: 214, invite: false,
                           signupsKnown: false, viewsKnown: false).dated("2026-12-03 10:00:00", "2027-02-28 22:00:00"),
            // Ended: project-detail keeps 已结束 (never 售票中).
            L17LiveProject(id: 305, kind: "topic", title: "思南路年份线索", state: "completed", stateText: "已结束",
                           when: "", address: "上海市黄浦区", signups: 88, views: 2104, invite: false,
                           cover: "topic-template/covers/topic-life-backup.jpg").dated("2026-10-01", "2026-11-30")
        ],
        "activity": [
            L17LiveProject(id: 411, kind: "activity", title: "外滩夜行 · 周五场", state: "notStarted", stateText: "报名中",
                           when: "", address: "外滩源 · 圆明园路", signups: 18, views: 260, invite: false,
                           cover: "topic-template/covers/topic-fe-friends.jpg").dated("2026-12-27 19:30:00", "2026-12-27 21:30:00"),
            L17LiveProject(id: 412, kind: "activity", title: "愚园路咖啡漫步", state: "completed", stateText: "已结束",
                           when: "", address: "愚园路 1107 弄", signups: 24, views: 410, invite: false,
                           cover: "topic-template/covers/topic-fe-coffee.jpg").dated("2026-12-14 14:00:00", nil)
        ],
        "template": [
            L17LiveProject(id: 521, kind: "template", title: "钟楼密码锁", state: "running", stateText: "已上架",
                           when: "", address: nil, signups: 9, views: 0, invite: false,
                           cover: "topic-template/covers/game-secret-code.jpg")
        ]
    ]

    func l17Earnings() async -> CheinLoad<L17LiveEarnings> {
        let label = Self.monthLabel(0)
        return .loaded(L17LiveEarnings(balance: 1286.40, withdrawable: 1086.40, pending: 200, month: Array(Self.ledger.prefix(4)),
                                       monthZH: label.zh, monthEN: label.en, currency: "CNY", balanceSent: true))
    }

    func l17Income(filter: L17LiveIncomeFilter, page: Int) async -> CheinLoad<L17LiveIncomePage> {
        let rows: [L17LiveIncomeRow]
        switch filter {
        case .create: rows = Self.ledger.filter { $0.event == 1 }
        case .brand: rows = Self.ledger.filter { $0.event == 2 }
        case .all: rows = Self.ledger
        }
        return page > 1 ? .loaded(L17LiveIncomePage(rows: [], hasMore: false)) : .loaded(L17LiveIncomePage(rows: rows, hasMore: false))
    }

    func l17Analysis() async -> CheinLoad<L17LiveAnalysis> {
        let months: [String] = (0..<6).reversed().map { Self.monthKey($0) }
        return .loaded(L17LiveAnalysis(months: months, income: [96.4, 152.0, 74.8, 318.6, 241.2, 262.8],
                                       withdraw: [0, 200, 0, 300, 0, 200],
                                       sources: [L17LiveSource(key: "activity", amount: 206), L17LiveSource(key: "topic", amount: 46.8),
                                                 L17LiveSource(key: "invitation", amount: 10)],
                                       currency: "CNY"))
    }

    func l17GuideDocs() async -> CheinLoad<[L17LiveDoc]> { .empty }
    func l17GuideGames() async -> CheinLoad<[L17LiveGame]> { .empty }
    func l17ShelfGames() async -> CheinLoad<[L17LiveGame]> { .empty }
    func l17ShelfThemes() async -> CheinLoad<[L17LiveTheme]> { .empty }

    func l17MyProjects(kind: String) async -> CheinLoad<[L17LiveProject]> {
        let rows: [L17LiveProject] = projects[kind] ?? []
        return rows.isEmpty ? .empty : .loaded(rows)
    }

    /// 上架 / 下架 change the scripted row, so the re-read after the answer shows the new state.
    func l17ProjectAction(_ action: L17LiveProjectAction) async -> L17LiveWriteResult {
        try? await Task.sleep(nanoseconds: 600_000_000)
        switch action {
        case .setOnline(let kind, let id, let online):
            guard var rows = projects[kind], let index = rows.firstIndex(where: { $0.id == id }) else { return .failed(message: "") }
            let row: L17LiveProject = rows[index]
            rows[index] = L17LiveProject(id: row.id, kind: row.kind, title: row.title, state: online ? "running" : "offline",
                                         stateText: online ? "进行中" : "已下架", when: row.when, address: row.address,
                                         signups: row.signups, views: row.views, invite: row.invite, cover: row.cover,
                                         whenEN: row.whenEN, signupsKnown: row.signupsKnown, viewsKnown: row.viewsKnown)
            projects[kind] = rows
            return .done
        case .delete(let kind, let id):
            projects[kind]?.removeAll { $0.id == id }
            return .done
        case .deleteTemplate(let id):
            projects["template"]?.removeAll { $0.id == id }
            return .done
        default:
            return .done
        }
    }

    func l17Topics() async -> CheinLoad<[L17LiveTopic]> { .empty }
    func l17Topic(id: Int) async -> CheinLoad<L17LiveTopic> { .empty }
    func l17Game(id: Int, own: Bool) async -> CheinLoad<L17LiveGame> { .empty }
    func l17Theme(id: Int) async -> CheinLoad<L17LiveThemeDetail> { .empty }

    // MARK: ledger

    private static let ledger: [L17LiveIncomeRow] = [
        row("l1", 1, "老城厢年份线索 · 门票分润", day: 0, amount: "23.40"),
        row("l2", 2, "品牌合作 · 外滩夜行", day: 1, amount: "120.00"),
        row("l3", 1, "武康路建筑寻踪 · 门票分润", day: 3, amount: "31.20"),
        row("l4", 2, "品牌合作 · 愚园路咖啡漫步", day: 6, amount: "86.00"),
        row("l5", 3, "提现", day: 8, amount: "200.00", income: false),
        row("l6", 5, "邀请奖励", day: 11, amount: "10.00")
    ]

    private static func row(_ id: String, _ event: Int, _ title: String, day: Int, amount: String, income: Bool = true) -> L17LiveIncomeRow {
        // As the app writes a server time: China time, labelled in the scripted zone.
        let date: Date = Calendar(identifier: .gregorian).date(byAdding: .day, value: -day, to: Date()) ?? Date()
        let label: (zh: String, en: String) = L17LiveDay.label(date, timed: true, zone: L17LiveWhen.china)
        return L17LiveIncomeRow(id: id, event: event, title: title, dateZH: label.zh, dateEN: label.en, income: income, amount: amount, currency: "CNY")
    }

    private static func monthDate(_ back: Int) -> Date {
        Calendar(identifier: .gregorian).date(byAdding: .month, value: -back, to: Date()) ?? Date()
    }

    private static func monthKey(_ back: Int) -> String {
        let parts = Calendar(identifier: .gregorian).dateComponents([.year, .month], from: monthDate(back))
        return String(format: "%04d-%02d", parts.year ?? 2026, parts.month ?? 12)
    }

    private static func monthLabel(_ back: Int) -> (zh: String, en: String) {
        let month = Calendar(identifier: .gregorian).component(.month, from: monthDate(back))
        return ("\(month)月", englishMonth(month))
    }

    private static func englishMonth(_ month: Int) -> String {
        let names = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        return names[max(0, min(11, month - 1))]
    }
}
private extension L17LiveProject {
    /// The row's date line as the app writes it from the server's China times (`L17LiveWhen`), shown in China time.
    func dated(_ start: String?, _ end: String?) -> L17LiveProject {
        let when: (zh: String, en: String) = L17LiveWhen.label(start: start, end: end, kind: kind, zone: L17LiveWhen.china)
        return L17LiveProject(id: id, kind: kind, title: title, state: state, stateText: stateText, when: when.zh, address: address,
                              signups: signups, views: views, invite: invite, cover: cover, whenEN: when.en,
                              signupsKnown: signupsKnown, viewsKnown: viewsKnown)
    }
}
#endif
