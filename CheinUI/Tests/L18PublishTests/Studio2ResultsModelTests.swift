import CheinRoute
import Foundation
import Testing
@testable import L18Publish

private let ids = ["c1", "c2", "c3", "c4"]

private func week(_ passed: [Studio2ResultsShare], started: Studio2ResultsGroups = .from10, finished: Studio2ResultsShare = .few, monday: String = "2026-12-07") -> Studio2ResultsWeek {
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
    #expect(Studio2Results.wrong(w, chapterID: "c1") == .pending)
    #expect(Studio2Results.headline(w, chapterIDs: ids) == .unknown)
    #expect(Studio2Results.finished(w) == .pending)
    #expect(Studio2Results.subline(w, en: false) == "开局不到 5 组 · 12月7日–13日")
}

@Test func missingChapterIsPendingAndNeverDerived() {
    // The server sent three chapters; the fourth is not worked out from the others.
    var w = week([.most, .most, .few, .most])
    w.chapters.removeLast()
    #expect(Studio2Results.passed(w, chapterID: "c4") == .pending)
    #expect(Studio2Results.passed(w, chapterID: "unknown") == .pending)
}

@Test func finishedIsAShareOfTheStartedGroups() {
    #expect(Studio2Results.finished(week([.most, .most, .few, .most], finished: .half)) == .half)
    #expect(Studio2Results.finished(week([.most, .most, .few, .pending], finished: .pending)) == .pending)
    // Fewer than 5 started: the finished share is pending whatever was sent.
    #expect(Studio2Results.finished(week([.most, .most, .few, .most], started: .under5, finished: .most)) == .pending)
    #expect(Studio2Results.finished(nil) == .pending)
    #expect(Studio2ResultsShare.half.word(en: false) == "一半左右")
}

@Test func selfReportedFactsSayNobodySaid() {
    var w = week([.most, .most, .few, .most])
    w.chapters[2].left = .noData
    w.chapters[2].deepHint = .few
    #expect(Studio2Results.fact(w, chapterID: "c3", \.left) == .noData)
    #expect(Studio2ResultsShare.noData.word(en: false) == "没人说")
    #expect(Studio2ResultsShare.noData.word(en: true) == "Nobody said")
    #expect(Studio2ResultsShare.noData.word(en: false) != Studio2ResultsShare.none.word(en: false))
    #expect(Studio2ResultsShare.noData.word(en: false) != Studio2ResultsShare.pending.word(en: false))
    #expect(Studio2ResultsShare.noData.rank == nil)
    #expect(Studio2ResultsShare.noData.steps == 0)
    #expect(Studio2ResultsShare.noData.roadWidth == 0)
}

@Test func noDataIsNeverRankedOrCompared() {
    #expect(Studio2Results.verdict(before: .noData, after: .most, goal: .half) == .pending)
    #expect(Studio2Results.verdict(before: .few, after: .noData, goal: .half) == .pending)
    // A noData pass share (should one arrive) does not count as the lowest chapter.
    #expect(Studio2Results.headline(week([.most, .noData, .few, .most]), chapterIDs: ids) == .stuck(2))
}

@Test func wrongRowIsLeftOutWhenNobodyCanAnswerWrong() {
    var w = week([.most, .most, .few, .most])
    w.chapters[0].wrong = nil
    #expect(Studio2Results.wrong(w, chapterID: "c1") == nil)
    #expect(Studio2Results.wrong(w, chapterID: "c2") == .few)
    // Nothing sent for the chapter at all: pending, not left out.
    #expect(Studio2Results.wrong(w, chapterID: "missing") == .pending)
    var pending = w
    pending.started = .under5
    #expect(Studio2Results.wrong(pending, chapterID: "c1") == nil)
    #expect(Studio2Results.wrong(pending, chapterID: "c2") == .pending)
}

@Test func pendingIsADottedLineNotAThinRoad() {
    let widths = Studio2Results.roadWidths(week([.most, .most, .few, .pending], finished: .pending), chapterIDs: ids)
    #expect(widths.count == 6)
    #expect(widths[0] == Studio2ResultsShare.most.roadWidth)
    #expect(widths[4] == 0)
    #expect(widths[5] == 0)
    #expect(Studio2ResultsShare.none.roadWidth > 0)
    #expect(Studio2ResultsShare.few.roadWidth > Studio2ResultsShare.none.roadWidth)
    let allPending = Studio2Results.roadWidths(week([.most, .most, .most, .most], started: .under5), chapterIDs: ids)
    #expect(allPending.allSatisfy { $0 == 0 })
}

@Test func finishWidthIsItsShareAndNeverWiderThanTheLastChapter() {
    let narrow = Studio2Results.roadWidths(week([.most, .most, .half, .few], finished: .half), chapterIDs: ids)
    #expect(narrow[5] == Studio2ResultsShare.few.roadWidth)
    let own = Studio2Results.roadWidths(week([.most, .most, .half, .half], finished: .few), chapterIDs: ids)
    #expect(own[5] == Studio2ResultsShare.few.roadWidth)
}

// MARK: comparison verdict

@Test func verdictReachedNotReachedAndWorse() {
    #expect(Studio2Results.verdict(before: .few, after: .half, goal: .half) == .reached)
    #expect(Studio2Results.verdict(before: .few, after: .half, goal: .most) == .notReached)
    #expect(Studio2Results.verdict(before: .half, after: .few, goal: .half) == .notReached)
    #expect(Studio2ResultsCompare.headline(.notReached, before: .half, after: .few, chapter: 2, en: false) == "第 3 章通过减少")
    #expect(Studio2ResultsCompare.headline(.notReached, before: .few, after: .half, chapter: 2, en: false) == "第 3 章有改善")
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

@Test func versionLabelsShortenFromFourVersions() {
    #expect(Studio2Results.versionLabel(2, count: 3, en: false) == "第 2 版")
    #expect(Studio2Results.versionLabel(2, count: 4, en: false) == "v2")
    #expect(Studio2Results.versionLabel(5, count: 5, en: false) == "v5")
    #expect(Studio2Results.versionLabel(1, count: 2, en: true) == "v1")
}

@Test func comparisonCopy() {
    #expect(Studio2ResultsCompare.headline(.same, before: .half, after: .half, chapter: 2, en: false) == "第 3 章无明显差异")
    #expect(Studio2ResultsCompare.headline(.same, before: .half, after: .half, chapter: 2, en: true) == "Chapter 3: no clear difference")
    #expect(Studio2ResultsCompare.headline(.pending, before: .few, after: .pending, chapter: 2, en: false) == "第 3 章待积累")
    #expect(Studio2Results.headlineText(.even, count: 4, en: false) == "各章多数通过")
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

@Test func changeTextReadsTheChapterWithoutTemplateInsides() {
    let chapter = Studio2Chapter(id: "c3", title: "靠窗的位子", place: Studio2Place(name: "和平饭店", latitude: 31.24, longitude: 121.49),
                                 blocks: [.text(Studio2Paragraph(runs: [Studio2Run("二楼靠窗的位子上，"), Studio2Run("有人留了一杯茶。")])),
                                          .puzzle(Studio2Puzzle(kind: .text, question: "票根是几点的？", hints: ["再看看桌上。"]))])
    #expect(Studio2ResultsChange.allCases == [.story, .game, .place])
    #expect(Studio2ResultsChange.story.text(in: chapter, en: false) == "二楼靠窗的位子上，有人留了一杯茶。")
    #expect(Studio2ResultsChange.place.text(in: chapter, en: false) == "和平饭店")
    // 玩法 is the template's name only: never its question or hints.
    #expect(Studio2ResultsChange.game.text(in: chapter, en: false) == "文字作答")
    for change in Studio2ResultsChange.allCases {
        #expect(!change.text(in: chapter, en: false).contains("票根是几点的"))
        #expect(!change.text(in: chapter, en: false).contains("再看看桌上"))
    }
    #expect(Studio2ResultsChange.story.text(in: nil, en: false) == "")
    #expect(Studio2ResultsChange.story.word(en: false) == "故事")
    #expect(Studio2ResultsChange.game.word(en: true) == "Gameplay")
}

@Test func gameplayUsesTheTemplateReference() {
    let ref = Studio2GameRef(templateID: 7, title: "九宫格拼图", cover: "https://example.invalid/t7.jpg")
    let chapter = Studio2Chapter(id: "c3", title: "靠窗的位子", blocks: [.game(ref), .puzzle(Studio2Puzzle(kind: .text, question: "票根是几点的？"))])
    #expect(Studio2ResultsChange.gameRef(in: chapter) == ref)
    #expect(Studio2ResultsChange.game.text(in: chapter, en: false) == "九宫格拼图")
    #expect(Studio2ResultsChange.gameRef(in: Studio2Chapter(id: "x")) == nil)
    let plan = Studio2ResultsPlan(chapterID: "c3", observedVersion: 2, observed: .few, change: .game, beforeText: "寻找票根",
                                  beforeCover: "https://example.invalid/t5.jpg", targetVersion: 3, goal: .half)
    #expect(plan.beforeCover == "https://example.invalid/t5.jpg")
    #expect(plan.afterCover == nil)
}

@Test func oldPlansReadAsGameplay() throws {
    let json = #"[{"id":"p1","chapterID":"c3","observedVersion":2,"observed":"few","change":"hint","beforeText":"再看看桌上。","afterText":"票根压在杯子下面","targetVersion":3,"goal":"half","resolved":false},{"id":"p2","chapterID":"c1","observedVersion":2,"observed":"few","change":"place","beforeText":"外滩源","targetVersion":3,"goal":"half","resolved":true}]"#
    let plans = try JSONDecoder().decode([Studio2ResultsPlan].self, from: Data(json.utf8))
    #expect(plans[0].change == .game)
    #expect(plans[0].beforeText.isEmpty)
    #expect(plans[0].afterText == nil)
    #expect(plans[1].change == .place)
    #expect(plans[1].beforeText == "外滩源")
    #expect(plans[0].beforeCover == nil)
    let again = try JSONDecoder().decode([Studio2ResultsPlan].self, from: JSONEncoder().encode(plans))
    #expect(again == plans)
}

@Test func planStoreKeepsPlansPerDraft() throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: root) }
    let store = try Studio2ResultsPlanStore(accountID: "a1", root: root)
    #expect(try store.plans(draftID: "d1").isEmpty)
    var plan = Studio2ResultsPlan(id: "p1", chapterID: "c3", observedVersion: 2, observed: .few, change: .game, beforeText: "文字作答", targetVersion: 3, goal: .half)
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
