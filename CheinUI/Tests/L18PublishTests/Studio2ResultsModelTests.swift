import Foundation
import Testing
@testable import L18Publish

private let ids = ["c1", "c2", "c3", "c4"]

private func week(_ passed: [Studio2ResultsShare], started: Studio2ResultsGroups = .from10, finished: Studio2ResultsGroups = .from5, monday: String = "2026-12-07") -> Studio2ResultsWeek {
    Studio2ResultsWeek(version: 2, monday: monday, started: started, finished: finished,
                       chapters: zip(ids, passed).map { Studio2ResultsChapterStats(chapterID: $0.0, passed: $0.1, wrong: .few) })
}

// MARK: headline rule

@Test func headlineNamesTheOneLowestChapter() {
    let w = week([.most, .most, .few, .pending])
    #expect(Studio2Results.headline(w, chapterIDs: ids) == .stuck(2))
    #expect(Studio2Results.headlineText(.stuck(2), count: 4, en: false) == "卡在第 3 章")
}

@Test func headlineForTwoEqualLowest() {
    let w = week([.most, .most, .half, .half])
    #expect(Studio2Results.headline(w, chapterIDs: ids) == .pair(2, 3))
    #expect(Studio2Results.headlineText(.pair(2, 3), count: 4, en: false) == "后两章难一点")
    #expect(Studio2Results.headlineText(.pair(0, 1), count: 4, en: false) == "前两章难一点")
    #expect(Studio2Results.headlineText(.pair(0, 3), count: 4, en: false) == "第 1、4 章难一点")
}

@Test func headlineWhenNothingIsReadable() {
    let w = week([.pending, .pending, .pending, .pending])
    #expect(Studio2Results.headline(w, chapterIDs: ids) == .unknown)
    #expect(Studio2Results.headline(nil, chapterIDs: ids) == .unknown)
    #expect(Studio2Results.headlineText(.unknown, count: 4, en: false) == "还看不出来")
}

@Test func headlineWithThreeEqualLowestHasNoSingleFinding() {
    let w = week([.most, .few, .few, .few])
    #expect(Studio2Results.headline(w, chapterIDs: ids) == .unknown)
}

@Test func headlineWhenEveryChapterIsMostlyPassed() {
    let w = week([.most, .most, .most, .pending])
    #expect(Studio2Results.headline(w, chapterIDs: ids) == .even)
    #expect(Studio2Results.lows(.even).isEmpty)
}

@Test func noneCountsAsTheLowestShare() {
    let w = week([.most, .none, .few, .most])
    #expect(Studio2Results.headline(w, chapterIDs: ids) == .stuck(1))
}

// MARK: pending rules

@Test func fewerThanFiveStartedMakesEveryChapterPending() {
    let w = week([.most, .most, .few, .half], started: .under5)
    for id in ids { #expect(Studio2Results.passed(w, chapterID: id) == .pending) }
    #expect(Studio2Results.fact(w, chapterID: "c1", \.wrong) == .pending)
    #expect(Studio2Results.headline(w, chapterIDs: ids) == .unknown)
    #expect(Studio2Results.finished(w) == nil)
    #expect(Studio2Results.subline(w, en: false) == "开局不到 5 组 · 12月7日–13日")
}

@Test func missingChapterIsPendingAndNeverDerived() {
    // The server sent three chapters; the fourth is not worked out from the others.
    var w = week([.most, .most, .few, .most])
    w.chapters.removeLast()
    #expect(Studio2Results.passed(w, chapterID: "c4") == .pending)
    #expect(Studio2Results.passed(w, chapterID: "unknown") == .pending)
}

@Test func finishedPendingWhenFewerThanFive() {
    #expect(Studio2Results.finished(week([.most, .most, .few, .pending], finished: .under5)) == nil)
    #expect(Studio2Results.finished(week([.most, .most, .few, .most], finished: .from5)) == .from5)
}

@Test func pendingIsADottedLineNotAThinRoad() {
    let widths = Studio2Results.roadWidths(week([.most, .most, .few, .pending], finished: .under5), chapterIDs: ids)
    #expect(widths.count == 6)
    #expect(widths[0] == Studio2ResultsShare.most.roadWidth)
    #expect(widths[4] == 0)
    #expect(widths[5] == 0)
    #expect(Studio2ResultsShare.none.roadWidth > 0)
    #expect(Studio2ResultsShare.few.roadWidth > Studio2ResultsShare.none.roadWidth)
    let allPending = Studio2Results.roadWidths(week([.most, .most, .most, .most], started: .under5), chapterIDs: ids)
    #expect(allPending.allSatisfy { $0 == 0 })
}

@Test func finishNeverWiderThanTheLastChapter() {
    let widths = Studio2Results.roadWidths(week([.most, .most, .half, .few]), chapterIDs: ids)
    #expect(widths[5] == Studio2ResultsShare.few.roadWidth)
}

// MARK: comparison verdict

@Test func verdictReachedNotReachedAndWorse() {
    #expect(Studio2Results.verdict(before: .few, after: .half, goal: .half) == .reached)
    #expect(Studio2Results.verdict(before: .few, after: .half, goal: .most) == .notReached)
    #expect(Studio2Results.verdict(before: .half, after: .few, goal: .half) == .notReached)
    #expect(Studio2ResultsCompare.headline(.notReached, before: .half, after: .few, chapter: 2, en: false) == "第 3 章更难了")
    #expect(Studio2ResultsCompare.headline(.notReached, before: .few, after: .half, chapter: 2, en: false) == "第 3 章好走一点了")
    #expect(Studio2ResultsCompare.headline(.reached, before: .few, after: .half, chapter: 2, en: false) == "第 3 章好走了")
}

@Test func verdictPendingOnEitherSide() {
    #expect(Studio2Results.verdict(before: .pending, after: .most, goal: .half) == .pending)
    #expect(Studio2Results.verdict(before: .few, after: .pending, goal: .half) == .pending)
    #expect(Studio2Results.verdict(before: .pending, after: .pending, goal: .half) == .pending)
}

@Test func equalRangesAreNoComparison() {
    // Even when the goal is already met, the same range on both sides proves nothing.
    #expect(Studio2Results.verdict(before: .half, after: .half, goal: .half) == .same)
    #expect(Studio2Results.verdict(before: .few, after: .few, goal: .half) == .same)
}

@Test func defaultGoalIsTheNextBandUp() {
    #expect(Studio2ResultsShare.few.nextUp == .half)
    #expect(Studio2ResultsShare.half.nextUp == .most)
    #expect(Studio2ResultsShare.pending.nextUp == .few)
}

// MARK: week text

@Test func weekTextWithinAndAcrossMonths() {
    #expect(Studio2Results.weekText("2026-12-07", en: false) == "12月7日–13日")
    #expect(Studio2Results.weekText("2026-11-30", en: false) == "11月30日–12月6日")
    #expect(Studio2Results.weekText("2026-12-07", en: true) == "Dec 7–13")
    #expect(Studio2Results.weekText("2026-11-30", en: true) == "Nov 30 – Dec 6")
    #expect(Studio2Results.weekText("2026-12-28", en: false) == "12月28日–1月3日")
    #expect(Studio2Results.weekText("bad", en: false) == nil)
}

// MARK: change text and plans

@Test func changeTextReadsTheChapter() {
    let chapter = Studio2Chapter(id: "c3", title: "靠窗的位子", place: Studio2Place(name: "和平饭店", latitude: 31.24, longitude: 121.49),
                                 blocks: [.puzzle(Studio2Puzzle(kind: .text, question: "票根是几点的？", hints: ["再看看桌上。"]))])
    #expect(Studio2ResultsChange.question.text(in: chapter, en: false) == "票根是几点的？")
    #expect(Studio2ResultsChange.hint.text(in: chapter, en: false) == "再看看桌上。")
    #expect(Studio2ResultsChange.place.text(in: chapter, en: false) == "和平饭店")
    #expect(Studio2ResultsChange.game.text(in: chapter, en: false) == "文字作答")
    #expect(Studio2ResultsChange.hint.text(in: nil, en: false) == "")
}

@Test func planStoreKeepsPlansPerDraft() throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: root) }
    let store = try Studio2ResultsPlanStore(accountID: "a1", root: root)
    #expect(try store.plans(draftID: "d1").isEmpty)
    var plan = Studio2ResultsPlan(id: "p1", chapterID: "c3", observedVersion: 2, observed: .few, change: .hint, beforeText: "再看看桌上。", targetVersion: 3, goal: .half)
    try store.save(plan, draftID: "d1")
    plan.resolved = true
    try store.save(plan, draftID: "d1")
    let read = try store.plans(draftID: "d1")
    #expect(read.count == 1)
    #expect(read.first?.resolved == true)
    #expect(try store.plans(draftID: "d2").isEmpty)
    #expect(throws: (any Error).self) { try store.plans(draftID: "../x") }
    #expect(throws: (any Error).self) { try Studio2ResultsPlanStore(accountID: "", root: root) }
}

@Test func widthsInterpolate() {
    var a = Studio2ResultsWidths([0, 0.5])
    let b = Studio2ResultsWidths([0.5, 0.5, 0.2])
    let d = b - a
    #expect(d.values == [0.5, 0, 0.2])
    a.scale(by: 2)
    #expect(a.values == [0, 1])
    #expect(Studio2ResultsWidths([3, 4]).magnitudeSquared == 25)
}
