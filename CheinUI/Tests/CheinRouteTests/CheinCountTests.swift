import Testing
@testable import CheinRoute

@Test func oneTakesTheSingularEverythingElseThePlural() {
    #expect(cheinCount(1, "member", "members") == "1 member")
    #expect(cheinCount(0, "member", "members") == "0 members")
    #expect(cheinCount(2, "person", "people") == "2 people")
}
