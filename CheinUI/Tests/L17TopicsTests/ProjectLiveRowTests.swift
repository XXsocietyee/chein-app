import CheinDesign
import Foundation
import Testing
@testable import L17Topics

/// 我的项目 / 项目主页, what a live row shows: the date line in the approved forms, counts the server did not send,
/// a status without our own words, an ended route, a refusal.
@MainActor @Suite struct ProjectLiveRowTests {
    private let china: TimeZone = TimeZone(identifier: "Asia/Shanghai")!
    private let newYork: TimeZone = TimeZone(identifier: "America/New_York")!

    private func row(state: String?, stateText: String = "", signupsKnown: Bool = true, viewsKnown: Bool = true) -> L17LiveProject {
        L17LiveProject(id: 301, kind: "topic", title: "老城厢年份线索", state: state, stateText: stateText, when: "", address: nil,
                       signups: 0, views: 0, invite: false, signupsKnown: signupsKnown, viewsKnown: viewsKnown)
    }

    @Test func aRouteShowsItsDaysWithoutYearOrTime() {
        let label = L17LiveWhen.label(start: "2026-12-13 00:00:00", end: "2027-01-31 23:59:59", kind: "topic", zone: newYork)
        #expect(label.zh == "12月13日 – 1月31日")
        #expect(label.en == "Dec 13 – Jan 31")
        #expect(L17LiveWhen.label(start: "2026-12-20", end: "2026-12-20", kind: "topic", zone: china).zh == "12月20日")
        #expect(L17LiveWhen.label(start: "2026-12-20", end: nil, kind: "topic", zone: china).zh == "12月20日")
    }

    @Test func anEventShowsItsStartAndSameDayEnd() {
        let label = L17LiveWhen.label(start: "2026-12-12 19:30:00", end: "2026-12-12 21:30:00", kind: "activity", zone: china)
        #expect(label.zh == "12月12日 19:30—21:30")
        #expect(label.en == "Dec 12, 19:30—21:30")
        #expect(L17LiveWhen.label(start: "2026-12-27 19:30", end: nil, kind: "activity", zone: china).zh == "12月27日 19:30")
        let across = L17LiveWhen.label(start: "2026-12-31 22:00:00", end: "2027-01-01 02:00:00", kind: "activity", zone: china)
        #expect(across.zh == "12月31日 22:00 – 1月1日 02:00")
    }

    @Test func anEventTimeIsChinaTimeShownInThePhonesZone() {
        // 19:30 in Shanghai is 06:30 the same morning in New York (winter).
        let label = L17LiveWhen.label(start: "2026-12-12 19:30:00", end: nil, kind: "activity", zone: newYork)
        #expect(label.zh == "12月12日 06:30")
    }

    @Test func aDayWithoutATimeNeverGetsMidnight() {
        #expect(L17LiveWhen.label(start: "2026-12-14", end: nil, kind: "activity", zone: newYork).zh == "12月14日")
        #expect(L17LiveWhen.label(start: "2026-12-14 00:00:00", end: nil, kind: "activity", zone: newYork).zh == "12月14日")
    }

    @Test func unreadableOrMissingDatesAreLeftOut() {
        #expect(L17LiveWhen.label(start: nil, end: "2026-12-31", kind: "topic", zone: china).zh.isEmpty)
        #expect(L17LiveWhen.label(start: "soon", end: nil, kind: "activity", zone: china).zh.isEmpty)
        #expect(L17LiveWhen.label(start: "", end: "", kind: "topic", zone: china).en.isEmpty)
    }

    @Test func countsTheServerDidNotSendStayUnknown() {
        let project: L17Project = L17Live.project(row(state: "running", signupsKnown: false, viewsKnown: false))
        #expect(!project.signupsKnown)
        #expect(!project.viewsKnown)
        #expect(L17Live.project(row(state: "running")).signupsKnown)
        // The refund dialog names no number it does not have.
        #expect(!L17ProjOps.cancelDialog(project).message.zh.contains("0 位"))
    }

    @Test func aStatusWithoutOurWordsReadsUnknown() {
        #expect(L17Live.projectStatus(row(state: "x", stateText: "Server Label")) == "未知")
        #expect(L17Live.projectStatus(row(state: nil, stateText: "")) == "未知")
        #expect(L17Live.projectStatus(row(state: "x", stateText: "已取消")) == "已取消")
        #expect(L17StatusCopy("未知").en == "Status unknown")
    }

    @Test func anEndedRouteIsNeverOnSale() {
        #expect(L17ProjOps.detailStatus(base: "已结束", live: true) == "已结束")
        #expect(L17ProjOps.detailStatus(base: "未开始", live: true) == "未开始")
        #expect(L17ProjOps.detailStatus(base: "已下架", live: true) == "已下架")
        // The review host keeps the approved page's rule.
        #expect(L17ProjOps.detailStatus(base: "已结束", live: false) == "进行中")
    }

    @Test func aRefusalSaysWhyAndNeverShowsACode() {
        let done = CheinCopy(zh: "已下架，可随时重新上架", en: "Unlisted; you can relist anytime")
        let copy: CheinCopy = L17ProjWrite.verdict(.failed(message: "状态已变更，请刷新"), reread: .unchanged, done: done)
        #expect(copy.zh == "状态已变更，请刷新")
        #expect(copy.en == "Couldn't finish. Please try again")
        for raw in ["", "unavailable", "Internal Server Error", "rejected(message: \"x y\")"] {
            #expect(L17ProjWrite.verdict(.failed(message: raw), reread: .unchanged, done: done).zh == "操作失败，请重试")
            #expect(L17ProjWrite.verdict(.failed(message: raw), reread: .unchanged, done: done).en == "Couldn't finish. Please try again")
        }
    }
}
