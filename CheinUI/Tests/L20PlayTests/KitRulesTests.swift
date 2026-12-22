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
