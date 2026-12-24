import CheinDesign
import CheinRoute
import Foundation
import Testing
@testable import L17Topics

private func date(_ text: String) -> Date { ISO8601DateFormatter().date(from: text)! }
private let now = date("2026-12-22T12:00:00+08:00")
private let shanghai = TimeZone(identifier: "Asia/Shanghai")!
private let newYork = TimeZone(identifier: "America/New_York")!

private func run(_ id: Int, _ result: L17LiveRun.Result = .cleared, at: Date? = date("2026-12-06T19:40:00+08:00"), hasTime: Bool = true,
                 scene: String? = nil, summary: String? = nil) -> L17LiveRun {
    L17LiveRun(id: id, result: result, endedAt: at, hasTime: hasTime, scene: scene, summary: summary)
}

@Test func aRunReadsLikeTheApprovedRow() {
    let row = L17RunText.row(run(71, scene: "外滩", summary: "找到了年份砖"), topicID: 12, now: now, phone: shanghai)
    #expect(row.when == CheinCopy(zh: "12月6日 19:40", en: "Dec 6, 19:40"))
    #expect(row.line == CheinCopy(zh: "通关 · 外滩 · 找到了年份砖", en: "Cleared · 外滩 · 找到了年份砖"))
    #expect(row.won)
    // The session id is the report's run id.
    #expect(row.report == ["topicId": "12", "runId": "71"])
}

@Test func aRunIsShownInThePhonesTime() {
    // Ended at 19:40 in New York, 08:40 the next day in Beijing.
    let ended = run(1, at: date("2026-12-06T19:40:00-05:00"))
    #expect(L17RunText.when(ended, now: now, phone: newYork) == CheinCopy(zh: "12月6日 19:40", en: "Dec 6, 19:40"))
    #expect(L17RunText.when(ended, now: now, phone: shanghai) == CheinCopy(zh: "12月7日 08:40", en: "Dec 7, 08:40"))
    // The server sent the day only: the same day everywhere.
    let day = run(2, at: date("2026-12-06T00:00:00+08:00"), hasTime: false)
    #expect(L17RunText.when(day, now: now, phone: newYork) == CheinCopy(zh: "12月6日", en: "Dec 6"))
    #expect(L17RunText.when(day, now: now, phone: shanghai) == CheinCopy(zh: "12月6日", en: "Dec 6"))
}

@Test func missingPartsLeaveNoHoles() {
    #expect(L17RunText.when(run(1, at: date("2025-11-22T00:00:00+08:00"), hasTime: false), now: now) == CheinCopy(zh: "2025年11月22日", en: "Nov 22, 2025"))
    let bare = L17RunText.row(run(2, .stopped, at: nil, summary: " "), topicID: 12, now: now)
    #expect(bare.when.zh == "中途结束")
    #expect(bare.line.zh.isEmpty)
    #expect(!bare.won)
}

@Test func theRowOnThePageCountsTheRuns() {
    #expect(L17RunText.subtitle(count: 2, more: false, last: run(1), now: now) == CheinCopy(zh: "2 次 · 最近通关", en: "2 runs · cleared last time"))
    #expect(L17RunText.subtitle(count: 1, more: false, last: run(1, .stopped), now: now) == CheinCopy(zh: "1 次 · 最近中途结束", en: "1 run · stopped midway last time"))
    #expect(L17RunText.subtitle(count: 20, more: true, last: run(1, .ending("钟声")), now: now, phone: shanghai).zh == "20+ 次 · 最近 12月6日 19:40")
    #expect(L17RunText.subtitle(count: 3, more: false, last: run(1, .ending("钟声"), at: nil), now: now).zh == "3 次")
}

@MainActor private final class Runs: L17TopicsData {
    var l17SignedIn = true
    var answers: [CheinLoad<L17LiveRunPage>] = []
    var asked: [Int?] = []
    var hold: CheckedContinuation<Void, Never>?
    var holds = false

    func l17Runs(topicID: Int, before: Int?) async -> CheinLoad<L17LiveRunPage> {
        asked.append(before)
        let answer = answers.removeFirst()
        if holds { await withCheckedContinuation { hold = $0 } }
        return answer
    }

    func l17Earnings() async -> CheinLoad<L17LiveEarnings> { .empty }
    func l17Income(filter: L17LiveIncomeFilter, page: Int) async -> CheinLoad<L17LiveIncomePage> { .empty }
    func l17Analysis() async -> CheinLoad<L17LiveAnalysis> { .empty }
    func l17GuideDocs() async -> CheinLoad<[L17LiveDoc]> { .empty }
    func l17GuideGames() async -> CheinLoad<[L17LiveGame]> { .empty }
    func l17ShelfGames() async -> CheinLoad<[L17LiveGame]> { .empty }
    func l17ShelfThemes() async -> CheinLoad<[L17LiveTheme]> { .empty }
    func l17MyProjects(kind: String) async -> CheinLoad<[L17LiveProject]> { .empty }
    func l17ProjectAction(_ action: L17LiveProjectAction) async -> L17LiveWriteResult { .unavailable }
    func l17Topics() async -> CheinLoad<[L17LiveTopic]> { .empty }
    func l17Topic(id: Int) async -> CheinLoad<L17LiveTopic> { .empty }
    func l17Game(id: Int, own: Bool) async -> CheinLoad<L17LiveGame> { .empty }
    func l17Theme(id: Int) async -> CheinLoad<L17LiveThemeDetail> { .empty }
}

@MainActor @Test func olderRunsFollowOnceAndAFailureCanBeTriedAgain() async {
    let data = Runs(), store = L17RunStore()
    data.answers = [.loaded(L17LiveRunPage(runs: [run(9), run(8)], next: 8)), .failed(message: "offline"),
                    .loaded(L17LiveRunPage(runs: [run(8), run(7)], next: nil))]
    await store.read(topicID: 12, from: data)
    await store.readMore(from: data)
    #expect(store.moreFailed)
    #expect(store.runs.map(\.id) == [9, 8])
    await store.readMore(from: data)
    #expect(store.runs.map(\.id) == [9, 8, 7])
    #expect(!store.moreFailed && store.next == nil)
    await store.readMore(from: data)
    #expect(data.asked == [nil, 8, 8])
}

@MainActor @Test func aFailedReadKeepsWhatIsShownAndAGuestSeesNothing() async {
    let data = Runs(), store = L17RunStore()
    data.answers = [.loaded(L17LiveRunPage(runs: [run(9)], next: nil)), .failed(message: "offline")]
    await store.read(topicID: 12, from: data)
    await store.read(topicID: 12, from: data)
    #expect(store.runs.map(\.id) == [9])
    data.l17SignedIn = false
    await store.read(topicID: 12, from: data)
    #expect(store.runs.isEmpty)
    #expect(data.asked.count == 2)
}

@MainActor @Test func aLateAnswerOfTheOldAccountIsDropped() async {
    let data = Runs(), store = L17RunStore()
    data.answers = [.loaded(L17LiveRunPage(runs: [run(9)], next: nil))]
    data.holds = true
    let reading = Task { await store.read(topicID: 12, from: data) }
    while data.hold == nil { await Task.yield() }
    store.clear()
    data.hold?.resume()
    await reading.value
    #expect(store.runs.isEmpty)
}
