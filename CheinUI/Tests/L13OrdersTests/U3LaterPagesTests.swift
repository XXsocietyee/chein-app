import Testing
@testable import L13Orders

// U3 (12-22): the 入场码 countdown keeps one width while it counts down (figure spaces + monospaced digits).

@Test func countdownSecondsKeepTheWidthOfTheTotal() {
    #expect(L13TicketDetailView.paddedSeconds(30, total: 30) == "30")
    #expect(L13TicketDetailView.paddedSeconds(9, total: 30) == "\u{2007}9")
    #expect(L13TicketDetailView.paddedSeconds(5, total: 120) == "\u{2007}\u{2007}5")
}

@Test func countdownSecondsNeverGoNegative() {
    #expect(L13TicketDetailView.paddedSeconds(-3, total: 30) == "\u{2007}0")
}
