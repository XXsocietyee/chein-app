import CheinRoute
import Testing
@testable import L01Frame

@Test func onlyADeclinedAnswerAsksToShare() {
    let gate = CheinAgeGate.adultsOnly
    let audience = L01AgeCopy.audience(gate)
    #expect(L01AgeCopy.closed(gate, notShared: false, askedAgain: true) == audience)
    let first = L01AgeCopy.closed(gate, notShared: true, askedAgain: false)
    let again = L01AgeCopy.closed(gate, notShared: true, askedAgain: true)
    #expect(first != audience)
    #expect(again != first)
    #expect(again.en.contains("Age Range for Apps"))
}

@MainActor @Test func onlyADeclinedAnswerCountsAsNotShared() {
    let session = CheinAgeSession()
    session.install(signIn: .ownQuestion, reply: .range(lower: 16, upper: 18), checkAgain: nil)
    #expect(session.notShared == false)
    session.install(signIn: .ownQuestion, reply: .declined, askedAgain: true, checkAgain: {})
    #expect(session.notShared && session.askedAgain)
}
