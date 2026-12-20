import Testing
@testable import CheinRoute

@MainActor @Test func unservedPageIsNotOfferedUntilReset() {
    CheinData.reset()
    #expect(CheinData.offers("leaderboard"))
    CheinData.markUnserved("leaderboard")
    #expect(!CheinData.offers("leaderboard"))
    #expect(CheinData.offers("badges"))
    CheinData.reset()
    #expect(CheinData.offers("leaderboard"))
}
