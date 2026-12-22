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
