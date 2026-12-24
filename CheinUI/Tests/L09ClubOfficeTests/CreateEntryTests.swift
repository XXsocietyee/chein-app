import Testing
@testable import L09ClubOffice

// 创建俱乐部 on the club office: never where creating is closed; a failed check keeps the entry.
@Test func createEntryWhereCreatingIsClosed() {
    #expect(L09CreateEntry.shows(.closed, live: true) == false)
}

@Test func createEntryWhereCreatingIsAllowed() {
    #expect(L09CreateEntry.shows(.allowed, live: true) == true)
}

@Test func createEntryAfterAFailedCheck() {
    #expect(L09CreateEntry.shows(.unknown, live: true) == true)
}

@Test func createEntryWaitsForTheAnswerAndTheSampleKeepsIt() {
    #expect(L09CreateEntry.shows(nil, live: true) == false)
    #expect(L09CreateEntry.shows(nil, live: false) == true)
}
