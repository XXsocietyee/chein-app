import Testing
@testable import L20Play

// QA-334: one retry control at a time, none after a win, never a dead end when the tries run out.
@Test func retryShowsTheKitButtonOnlyWhileNoResultIsUp() {
    #expect(KitRetry.control(result: nil, triesLeft: 3) == .main)
    #expect(KitRetry.control(result: nil, triesLeft: nil) == .main)
}

@Test func retryAfterAWinOffersNothingButContinue() {
    #expect(KitRetry.control(result: true, triesLeft: 2) == .finished)
    #expect(KitRetry.control(result: true, triesLeft: 0) == .finished)
    #expect(KitRetry.control(result: true, triesLeft: nil) == .finished)
}

@Test func retryAfterAMissIsTheResultsOwnButton() {
    #expect(KitRetry.control(result: false, triesLeft: 2) == .verdict)
    #expect(KitRetry.control(result: false, triesLeft: 1) == .verdict)
    #expect(KitRetry.control(result: false, triesLeft: nil) == .verdict)
}

@Test func retryWithNoTriesLeftMovesOn() {
    #expect(KitRetry.control(result: false, triesLeft: 0) == .onward)
    #expect(KitRetry.control(result: false, triesLeft: -1) == .onward)
}

// QA-335: 找到一个 counts only while the countdown runs.
@Test func countdownCountsOnlyWhileRunning() {
    #expect(!KitCountdown.counts(started: false, finished: false))
    #expect(KitCountdown.counts(started: true, finished: false))
    #expect(!KitCountdown.counts(started: true, finished: true))
    #expect(!KitCountdown.counts(started: false, finished: true))
}

@Test func countdownTicksThreeSecondsPerStep() {
    #expect(KitCountdown.left(elapsed: 0, step: 0.3) == 60)
    #expect(KitCountdown.left(elapsed: 0.29, step: 0.3) == 60)
    #expect(KitCountdown.left(elapsed: 0.31, step: 0.3) == 57)
    #expect(KitCountdown.left(elapsed: 3.01, step: 0.3) == 30)
    #expect(KitCountdown.left(elapsed: 6.01, step: 0.3) == 0)
    #expect(KitCountdown.left(elapsed: 60, step: 0.3) == 0)
}

// QA-318: the classify result counts the wrong rows and names only those.
private let kitClues = ["扇骨磨得发亮的折扇", "钴蓝色水彩痕", "毛笔字启事"]
private let kitAnswers = [0, 1, 0]

@Test func classifyFindsTheWrongRows() {
    #expect(KitClassify.wrongRows([0, 1, 0], answers: kitAnswers).isEmpty)
    #expect(KitClassify.wrongRows([0, 0, 0], answers: kitAnswers) == [1])
    #expect(KitClassify.wrongRows([1, 1, 2], answers: kitAnswers) == [0, 2])
    #expect(KitClassify.wrongRows([2, 2, 1], answers: kitAnswers) == [0, 1, 2])
}

@Test func classifyNamesOnlyTheWrongRow() {
    let copy = KitClassify.verdict(wrong: [1], clues: kitClues.map(L20Copy.s))
    #expect(copy.title.zh == "有一条分错了")
    #expect(copy.body.zh.contains("钴蓝色水彩痕"))
    #expect(!copy.body.zh.contains("毛笔字"))
    #expect(!copy.body.zh.contains("折扇"))
    #expect(copy.body.en.contains("Cobalt watercolor wash"))
}

@Test func classifyCountsTwoWrongRows() {
    let copy = KitClassify.verdict(wrong: [0, 2], clues: kitClues.map(L20Copy.s))
    #expect(copy.title.zh == "有 2 条分错了")
    #expect(copy.title.en == "2 are in the wrong group")
    #expect(copy.body.zh.contains("扇骨磨得发亮的折扇"))
    #expect(copy.body.zh.contains("毛笔字启事"))
    #expect(!copy.body.zh.contains("钴蓝色"))
}

@Test func classifyAllWrongAndAllRight() {
    let all = KitClassify.verdict(wrong: [0, 1, 2], clues: kitClues.map(L20Copy.s))
    #expect(all.title.zh == "3 条都分错了")
    let right = KitClassify.verdict(wrong: [], clues: kitClues.map(L20Copy.s))
    #expect(right.title.zh == "分对了")
}

@Test func classifyResultNeverNamesAPerson() {
    for wrong in [[0], [1], [2], [0, 1], [0, 2], [1, 2], [0, 1, 2]] {
        let copy = KitClassify.verdict(wrong: wrong, clues: kitClues.map(L20Copy.s))
        for name in ["周伯", "林眠", "小苏"] {
            #expect(!copy.title.zh.contains(name))
            #expect(!copy.body.zh.contains(name))
        }
    }
}

// QA-332: a note goes away by itself; a newer one keeps its own time on screen.
@Test func outcomeExpiresOnlyForItsOwnReport() {
    let session = L20Session(pageID: "play-kit", state: "type")
    session.report("先写下答案")
    let first = session.outcomeID
    session.report("先写下答案")
    #expect(session.outcomeID == first + 1)
    session.expireOutcome(first)
    #expect(session.outcome != nil)
    session.expireOutcome(session.outcomeID)
    #expect(session.outcome == nil)
    #expect(L20Session.outcomeSeconds >= 2 && L20Session.outcomeSeconds <= 3)
}

// QA-325: 排序 counts every pair in the wrong order, not only neighbours.
@Test func sortStartOrderHasThreePairsOutOfOrder() {
    #expect(KitSort.outOfOrder([1994, 1843, 1917, 1934]) == 3)
}

@Test func sortCountsZeroToSixForFourRows() {
    #expect(KitSort.outOfOrder([1843, 1917, 1934, 1994]) == 0)
    #expect(KitSort.outOfOrder([1917, 1843, 1934, 1994]) == 1)
    #expect(KitSort.outOfOrder([1917, 1843, 1994, 1934]) == 2)
    #expect(KitSort.outOfOrder([1934, 1917, 1843, 1994]) == 3)
    #expect(KitSort.outOfOrder([1934, 1917, 1994, 1843]) == 4)
    #expect(KitSort.outOfOrder([1994, 1934, 1843, 1917]) == 5)
    #expect(KitSort.outOfOrder([1994, 1934, 1917, 1843]) == 6)
}

@Test func sortOneStepTheRightWayLowersTheCountByOne() {
    var years = [1994, 1843, 1917, 1934]
    var count = KitSort.outOfOrder(years)
    // Move 1994 down one row at a time: 3, 2, 1, 0.
    for index in 0..<3 {
        years.swapAt(index, index + 1)
        let next = KitSort.outOfOrder(years)
        #expect(next == count - 1)
        count = next
    }
    #expect(count == 0)
}

@Test func sortTextHasSingularAndPlural() {
    #expect(KitSort.left(1).zh == "还有 1 处颠倒")
    #expect(KitSort.left(1).en == "1 pair is out of order")
    for count in 2...6 {
        #expect(KitSort.left(count).zh == "还有 \(count) 处颠倒")
        #expect(KitSort.left(count).en == "\(count) pairs are out of order")
    }
}

// QA-339: every dice sum lands on exactly one row; the coin face picks its card.
@Test func diceEverySumMatchesExactlyOneRow() {
    let expected = [2: 0, 3: 0, 4: 1, 5: 1, 6: 2, 7: 2, 8: 3, 9: 3, 10: 4, 11: 4, 12: 5]
    for sum in 2...12 {
        let rows = KitDice.rows.indices.filter { KitDice.rows[$0].contains(sum) }
        #expect(rows.count == 1)
        #expect(KitDice.row(sum: sum) == expected[sum])
    }
    #expect(KitDice.row(sum: 1) == nil)
    #expect(KitDice.row(sum: 13) == nil)
}

@Test func coinFacePicksItsCard() {
    #expect(KitCoin.card(face: "正") == 0)
    #expect(KitCoin.card(face: "反") == 1)
    #expect(KitCoin.card(face: "?") == nil)
}

@Test @MainActor func aPageNobodyOwnsSaysItCannotOpen() {
    let session = L20Session(pageID: "play-kit", state: "type")
    for outcome in [nil, "已继续下一站", "已打开故事"] as [String?] {
        session.open("l20-no-such-page", outcome: outcome)
        #expect(session.pageID == "play-kit")
        #expect(session.outcome == L20Open.cannotOpen)
    }
}
