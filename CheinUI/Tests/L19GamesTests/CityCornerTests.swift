import Testing
@testable import L19Games

// The channel button over City Orienteering: when the server hears that the player left the game.

private final class Visit {}

@Test func leavingTheGameIsSaidOnce() {
    var visits = L19CityVisits()
    let visit = Visit()
    visits.opened(ObjectIdentifier(visit))
    #expect(visits.closed(ObjectIdentifier(visit)) == true)
    #expect(visits.closed(ObjectIdentifier(visit)) == false)
}

@Test func aVisitThatEndsLateDoesNotEndTheNextOne() {
    var visits = L19CityVisits()
    let first = Visit(), second = Visit()
    visits.opened(ObjectIdentifier(first))
    visits.opened(ObjectIdentifier(second))
    #expect(visits.closed(ObjectIdentifier(first)) == false)
    #expect(visits.closed(ObjectIdentifier(second)) == true)
}
