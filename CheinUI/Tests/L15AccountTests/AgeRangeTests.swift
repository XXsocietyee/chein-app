import CheinRoute
import Testing
@testable import L15Account

/// The upper bound is the next gate above the person's age: 16–17 arrives as 16...18.
@Test func sharedRangeDecidesTheGameLaunch() {
    #expect(L15DeclaredAge(.range(lower: 18, upper: nil)) == .adult)
    #expect(L15DeclaredAge(.range(lower: 16, upper: 18)) == .under18)
    #expect(L15DeclaredAge(.range(lower: nil, upper: 13)) == .under18)
    #expect(L15DeclaredAge(.range(lower: nil, upper: nil)) == .unknown)
    #expect(L15DeclaredAge(.declined) == .unknown)
    #expect(L15DeclaredAge(.unavailable) == .unknown)
}

@MainActor @Test func ownQuestionStaysWithoutASystemAnswer() {
    let session = CheinAgeSession()
    session.install(signIn: .ownQuestion, reply: .unavailable, checkAgain: nil)
    #expect(session.reply == nil)
    #expect(session.closed == false)
    #expect(session.signIn.step(confirmed: false, declined: false) == .ask)
    #expect(session.signIn.step(confirmed: true, declined: false) == .proceed)
    #expect(session.signIn.step(confirmed: true, declined: true) == .blocked)
}
