import Foundation
import Testing
@testable import L17Topics

// u3 · topic-records: ordering (unfinished first), missing titles, paging, dates and found endings.

private func run(_ id: Int, _ outcome: U3TopicRecordsOutcome, scene: String? = "第三幕 · 终点站", summary: String? = nil) -> U3TopicRecordsRun {
    U3TopicRecordsRun(sessionID: id, scene: scene, outcome: outcome, summary: summary, endedOn: nil)
}

/// Newest first, `count` runs from `top` down, every `openEvery`-th one unfinished.
private func runs(from top: Int, count: Int, open: Set<Int> = []) -> [U3TopicRecordsRun] {
    (0..<count).map { i in
        let id = top - i
        return run(id, open.contains(id) ? .unfinished : .titled("结局 \(id)"))
    }
}

/// Records the cursors the store asked with.
private actor U3TopicRecordsCalls {
    var cursors: [Int?] = []
    func add(_ cursor: Int?) { cursors.append(cursor) }
}

/// A server of `all` runs (newest first) paged 20 at a time, like `GET /api/play/theme/history`.
private func server(_ all: [U3TopicRecordsRun], calls: U3TopicRecordsCalls, failAfterFirst: U3TopicRecordsFailure? = nil) -> U3TopicRecordsScript {
    U3TopicRecordsScript(
        history: { before in
            await calls.add(before)
            if before != nil, let failAfterFirst { throw failAfterFirst }
            let start = before.flatMap { cursor in all.firstIndex { $0.sessionID == cursor }.map { $0 + 1 } } ?? 0
            let slice = Array(all.dropFirst(start).prefix(U3TopicRecordsList.pageSize))
            return U3TopicRecordsPage(runs: slice, hasMore: slice.count == U3TopicRecordsList.pageSize)
        },
        card: { _ in U3TopicRecordsCard(title: nil, summary: nil) }
    )
}

// MARK: - Ordering

@Test func unfinishedRunComesFirstAndFinishedKeepServerOrder() {
    var list = U3TopicRecordsList()
    list.apply(U3TopicRecordsPage(runs: [run(9, .titled("末班车没有停")), run(8, .unfinished), run(7, .finished), run(6, .titled("站台上的伞"))], hasMore: false))
    #expect(list.runs.map(\.sessionID) == [8, 9, 7, 6])
    #expect(list.runs.first?.isUnfinished == true)
}

@Test func severalUnfinishedRunsStayNewestFirstAtTheTop() {
    var list = U3TopicRecordsList()
    list.apply(U3TopicRecordsPage(runs: [run(9, .finished), run(8, .unfinished), run(7, .finished), run(5, .unfinished)], hasMore: false))
    #expect(list.runs.map(\.sessionID) == [8, 5, 9, 7])
}

@Test func anUnfinishedRunOnALaterPageMovesToTheTop() {
    var list = U3TopicRecordsList()
    list.apply(U3TopicRecordsPage(runs: runs(from: 100, count: 20), hasMore: true))
    list.apply(U3TopicRecordsPage(runs: runs(from: 80, count: 3, open: [79]), hasMore: false))
    #expect(list.runs.first?.sessionID == 79)
    #expect(list.runs.count == 23)
}

@Test func cursorIsTheServersLastRowNotTheShownLastRow() {
    var list = U3TopicRecordsList()
    // The open run is the server's last row of the page; shown first, it must still be the cursor.
    list.apply(U3TopicRecordsPage(runs: runs(from: 50, count: 19) + [run(31, .unfinished)], hasMore: true))
    #expect(list.runs.first?.sessionID == 31)
    #expect(list.runs.last?.sessionID == 32)
    #expect(list.cursor == 31)
}

// MARK: - Missing titles

@Test func runWithoutServerTitleIsFinishedNotUnfinished() {
    let untitled = run(5, .finished)
    #expect(untitled.endingTitle == nil)
    #expect(untitled.isUnfinished == false)
    #expect(U3TopicRecordsCopy.title(untitled.endingTitle, lang: .zh) == "走完了")
    #expect(U3TopicRecordsCopy.title(untitled.endingTitle, lang: .en) == "Finished")
}

@Test func blankTitleSceneAndSummaryCountAsMissing() {
    let blank = U3TopicRecordsRun(sessionID: 4, scene: "  ", outcome: .titled(" \n "), summary: "", endedOn: nil)
    #expect(blank.endingTitle == nil)
    #expect(blank.scene == nil)
    #expect(blank.summary == nil)
    #expect(U3TopicRecordsCopy.title(blank.endingTitle, lang: .zh) == "走完了")
}

@Test func titledRunKeepsItsEnding() {
    let titled = run(3, .titled("  末班车没有停 "))
    #expect(titled.endingTitle == "末班车没有停")
    #expect(U3TopicRecordsCopy.title(titled.endingTitle, lang: .zh) == "末班车没有停")
}

@Test func cardWithoutTitleShowsFinishedAndNoEndingsWhenUnlocksAbsent() {
    let card = U3TopicRecordsCard(title: nil, summary: nil, knownEndings: ["站台上的伞"], showsDiscoveredEndings: false)
    #expect(card.title == nil)
    #expect(card.foundEndings(thisRun: nil).isEmpty)
}

// MARK: - Found endings and values

@Test func foundEndingsMarkThisRunOnceAndNeverCountTheRest() {
    let card = U3TopicRecordsCard(title: "末班车没有停", summary: nil, knownEndings: ["末班车没有停", "站台上的伞", "末班车没有停", " "], showsDiscoveredEndings: true)
    let endings = card.foundEndings(thisRun: card.title)
    #expect(endings.map(\.title) == ["末班车没有停", "站台上的伞"])
    #expect(endings.map(\.isThisRun) == [true, false])
}

@Test func atMostThreeNumbers() {
    let values = (1...4).map { U3TopicRecordsCard.Value(name: .server("值\($0)"), value: String($0)) }
    #expect(U3TopicRecordsCard(title: "x", summary: nil, values: values).shownValues.count == 3)
}

// MARK: - Paging

@Test func pagingDropsDuplicatesAndEndsOnAShortPage() {
    var list = U3TopicRecordsList()
    #expect(list.canLoadMore == false)
    list.apply(U3TopicRecordsPage(runs: runs(from: 100, count: 20), hasMore: true))
    #expect(list.canLoadMore)
    #expect(list.countText(english: false) == "走过 20+ 次")
    list.apply(U3TopicRecordsPage(runs: [run(81, .finished)] + runs(from: 80, count: 4), hasMore: false))
    #expect(list.count == 24)
    #expect(list.canLoadMore == false)
    #expect(list.countText(english: false) == "走过 24 次")
    #expect(list.countText(english: true) == "24 runs")
}

@Test func aPageWithNothingNewEndsTheList() {
    var list = U3TopicRecordsList()
    let first = runs(from: 100, count: 20)
    list.apply(U3TopicRecordsPage(runs: first, hasMore: true))
    list.apply(U3TopicRecordsPage(runs: first, hasMore: true))
    #expect(list.count == 20)
    #expect(list.canLoadMore == false)
}

@Test func prefetchNearTheEndOnly() {
    var list = U3TopicRecordsList()
    list.apply(U3TopicRecordsPage(runs: runs(from: 100, count: 20), hasMore: true))
    #expect(list.shouldPrefetch(at: 100) == false)
    #expect(list.shouldPrefetch(at: 85) == true)
    #expect(list.shouldPrefetch(at: 81) == true)
}

@MainActor @Test func storeReadsPagesWithTheServerCursorUntilTheEnd() async {
    let all = runs(from: 1043, count: 27, open: [1043])
    let calls = U3TopicRecordsCalls()
    let store = U3TopicRecordsStore(topicID: 12, source: .script(server(all, calls: calls)))
    await store.start()
    #expect(store.phase == .loaded)
    #expect(store.list.count == 20)
    #expect(store.list.canLoadMore)
    await store.loadMore()
    #expect(store.list.count == 27)
    #expect(store.list.canLoadMore == false)
    await store.loadMore() // nothing more to read
    #expect(await calls.cursors == [nil, 1024])
    #expect(store.list.runs.first?.sessionID == 1043)
}

@MainActor @Test func storeEmptyAndSignedOut() async {
    let empty = U3TopicRecordsStore(topicID: 12, source: .script(server([], calls: U3TopicRecordsCalls())))
    await empty.start()
    #expect(empty.phase == .empty)

    let out = U3TopicRecordsStore(topicID: 12, source: .script(U3TopicRecordsScript(
        history: { _ in throw U3TopicRecordsFailure.signedOut },
        card: { _ in throw U3TopicRecordsFailure.signedOut })))
    await out.start()
    #expect(out.phase == .signedOut)
}

@MainActor @Test func storeKeepsLoadedRunsWhenTheNextPageIsOffline() async {
    let store = U3TopicRecordsStore(topicID: 12, source: .script(server(runs(from: 500, count: 30), calls: U3TopicRecordsCalls(),
                                                                       failAfterFirst: .offline)))
    await store.start()
    await store.loadMore()
    #expect(store.phase == .loaded)
    #expect(store.list.count == 20)
    #expect(store.offline)
    #expect(store.moreFailed)
}

@MainActor @Test func storeWithoutATopicIsUnavailable() async {
    let store = U3TopicRecordsStore(topicID: 0, source: .script(server(runs(from: 9, count: 3), calls: U3TopicRecordsCalls())))
    await store.start()
    #expect(store.phase == .unavailable)
}

// MARK: - Dates

@Test func dayParsesCivilTextAndEpochMilliseconds() {
    var utc = Calendar(identifier: .gregorian)
    utc.timeZone = TimeZone(secondsFromGMT: 0)!
    #expect(U3TopicRecordsDay.parse("2026-12-12 18:20:00", calendar: utc) == U3TopicRecordsDay(year: 2026, month: 12, day: 12))
    #expect(U3TopicRecordsDay.parse("2026/11/28", calendar: utc) == U3TopicRecordsDay(year: 2026, month: 11, day: 28))
    #expect(U3TopicRecordsDay.parse("1765534800000", calendar: utc) == U3TopicRecordsDay(year: 2025, month: 12, day: 12))
    #expect(U3TopicRecordsDay.parse("昨天", calendar: utc) == nil)
    #expect(U3TopicRecordsDay.parse("", calendar: utc) == nil)
    #expect(U3TopicRecordsDay.parse("2026-13-01", calendar: utc) == nil)
}

@Test func dayTextAddsTheYearOnlyWhenItDiffers() {
    let day = U3TopicRecordsDay(year: 2026, month: 12, day: 12)
    #expect(day.text(english: false, currentYear: 2026) == "12月12日")
    #expect(day.text(english: false, currentYear: 2027) == "2026年12月12日")
    #expect(day.text(english: true, currentYear: 2026) == "Dec 12")
    #expect(day.text(english: true, currentYear: 2027) == "Dec 12, 2026")
}

// MARK: - Review 12-22: ended runs, row text, account change, cancelled reads

@Test func runEndedWithoutSuccessReadsEndedNotFinished() {
    let ended = run(6, .ended)
    #expect(ended.endingTitle == nil)
    #expect(ended.isUnfinished == false)
    #expect(U3TopicRecordsCopy.title(ended.endingTitle, ended: true, lang: .zh) == "本局结束")
    #expect(U3TopicRecordsCopy.title(ended.endingTitle, ended: true, lang: .en) == "Ended")
    #expect(U3TopicRecordsCopy.title("站台上的伞", ended: true, lang: .zh) == "站台上的伞")
}

@Test func playedRowUsesTheSingularForOneRun() {
    #expect(U3TopicRecordsCopy.playedRow(1, more: false, lang: .en) == "I've played it 1 time")
    #expect(U3TopicRecordsCopy.playedRow(3, more: false, lang: .en) == "I've played it 3 times")
    #expect(U3TopicRecordsCopy.playedRow(20, more: true, lang: .en) == "I've played it 20+ times")
    #expect(U3TopicRecordsCopy.playedRow(3, more: false, lang: .zh) == "我走过 3 次")
}

@Test func cancelledReadsAreNotFailures() {
    #expect(U3TopicRecordsSource.isCancellation(CancellationError()))
    #expect(U3TopicRecordsSource.isCancellation(URLError(.cancelled)))
    #expect(U3TopicRecordsSource.isCancellation(URLError(.notConnectedToInternet)) == false)
}

@MainActor @Test func storeIgnoresACancelledRead() async {
    let store = U3TopicRecordsStore(topicID: 12, source: .script(U3TopicRecordsScript(
        history: { _ in throw URLError(.cancelled) },
        card: { _ in throw URLError(.cancelled) })))
    await store.start()
    #expect(store.phase == .loading)
}

/// A server whose answer depends on who is signed in.
private actor U3TopicRecordsAccount {
    var signedIn = false
    func signIn() { signedIn = true }
}

@MainActor @Test func reloadAfterSignInReplacesTheSignedOutState() async {
    let account = U3TopicRecordsAccount()
    let all = runs(from: 30, count: 3)
    let store = U3TopicRecordsStore(topicID: 12, source: .script(U3TopicRecordsScript(
        history: { _ in
            guard await account.signedIn else { throw U3TopicRecordsFailure.signedOut }
            return U3TopicRecordsPage(runs: all, hasMore: false)
        },
        card: { _ in U3TopicRecordsCard(title: nil, summary: nil) })))
    await store.start()
    #expect(store.phase == .signedOut)
    await account.signIn()
    await store.reload()
    #expect(store.phase == .loaded)
    #expect(store.list.count == 3)
}

@MainActor @Test func reloadDropsTheRunsOfTheOldAccount() async {
    let calls = U3TopicRecordsCalls()
    let store = U3TopicRecordsStore(topicID: 12, source: .script(server(runs(from: 500, count: 30), calls: calls)))
    await store.start()
    await store.loadMore()
    #expect(store.list.count == 30)
    await store.reload()
    #expect(store.list.count == 20)
    #expect(await calls.cursors == [nil, 481, nil])
}

@MainActor @Test func refreshAfterTheGameShowsTheFinishedRun() async {
    let account = U3TopicRecordsAccount() // reused as "the run was finished in the game"
    let store = U3TopicRecordsStore(topicID: 12, source: .script(U3TopicRecordsScript(
        history: { _ in
            let done = await account.signedIn
            return U3TopicRecordsPage(runs: [run(9, done ? .titled("末班车没有停") : .unfinished), run(8, .finished)], hasMore: false)
        },
        card: { _ in U3TopicRecordsCard(title: nil, summary: nil) })))
    await store.start()
    #expect(store.list.runs.first?.isUnfinished == true)
    await account.signIn()
    await store.refresh()
    #expect(store.list.runs.allSatisfy { !$0.isUnfinished })
    #expect(store.list.runs.first?.endingTitle == "末班车没有停")
}

// MARK: - Review 12-22 (2): a late answer from the previous account is dropped

private actor U3TopicRecordsCounter {
    var value = 0
    func next() -> Int { value += 1; return value }
}

@MainActor @Test func reloadDropsALateAnswerFromThePreviousAccount() async {
    let counter = U3TopicRecordsCounter()
    let old = runs(from: 90, count: 3)
    let new = runs(from: 40, count: 2)
    let store = U3TopicRecordsStore(topicID: 12, source: .script(U3TopicRecordsScript(
        history: { _ in
            if await counter.next() == 1 {
                try await Task.sleep(for: .milliseconds(300))
                return U3TopicRecordsPage(runs: old, hasMore: false)
            }
            return U3TopicRecordsPage(runs: new, hasMore: false)
        },
        card: { _ in U3TopicRecordsCard(title: nil, summary: nil) })))
    let first = Task { await store.start() }
    try? await Task.sleep(for: .milliseconds(50))
    await store.reload()
    await first.value
    #expect(store.list.runs.map(\.sessionID) == [40, 39])
    #expect(store.phase == .loaded)
}

@MainActor @Test func cardReloadDropsALateAnswer() async {
    let counter = U3TopicRecordsCounter()
    let store = U3TopicRecordsCardStore(topicID: 12, sessionID: 7, source: .script(U3TopicRecordsScript(
        history: { _ in U3TopicRecordsPage(runs: [], hasMore: false) },
        card: { _ in
            if await counter.next() == 1 {
                try await Task.sleep(for: .milliseconds(300))
                return U3TopicRecordsCard(title: "旧账号的结局", summary: nil)
            }
            return U3TopicRecordsCard(title: "末班车没有停", summary: nil)
        })))
    let first = Task { await store.start() }
    try? await Task.sleep(for: .milliseconds(50))
    await store.load()
    await first.value
    #expect(store.card?.title == "末班车没有停")
    #expect(store.phase == .loaded)
}
