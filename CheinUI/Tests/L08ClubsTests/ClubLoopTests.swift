import Foundation
import Testing
@testable import L08Clubs

// O10 (12-24): the club loop — card → registration → arrival check-in → stamp, each step's states.

private let t0 = Date(timeIntervalSince1970: 1_800_000_000)
private func at(_ minutes: Double) -> Date { t0.addingTimeInterval(minutes * 60) }

private func signUp(now: Double, capacity: Int? = 20, taken: Int = 3, registered: Bool = false,
                    cancelled: Bool = false, deadline: Double? = 60) -> L08SignUp {
    L08SignUp.evaluate(now: at(now), deadline: deadline.map(at), startsAt: at(120), endsAt: at(240),
                       capacity: capacity, taken: taken, registered: registered, cancelled: cancelled)
}

@Test func signUpStatesFollowTheCard() {
    #expect(signUp(now: 0) == .open(left: 17))
    #expect(signUp(now: 0, capacity: nil) == .open(left: nil))
    #expect(signUp(now: 0, taken: 20) == .full)
    #expect(signUp(now: 0, taken: 25) == .full)
    #expect(signUp(now: 61) == .closed)
    #expect(signUp(now: 130, deadline: nil) == .closed)
    #expect(signUp(now: 240) == .ended)
    #expect(signUp(now: 0, cancelled: true) == .cancelled)
}

@Test func aRegistrationOutranksFullAndClosed() {
    #expect(signUp(now: 0, taken: 20, registered: true) == .registered)
    #expect(signUp(now: 61, registered: true) == .registered)
    #expect(signUp(now: 300, registered: true) == .ended)
    #expect(signUp(now: 0, registered: true, cancelled: true) == .cancelled)
}

@Test func signUpPageStatesAreTheCardStates() {
    let card = L08Clubs.pages.first { $0.id == "club-event" }?.states ?? []
    for status in [L08SignUp.open(left: 1), .full, .registered, .ended, .cancelled] {
        #expect(card.contains(status.pageState))
    }
    // `closed` is the O10 review state (proto/pages/review/o10-club-loop), not yet on the approved card.
    #expect(L08SignUp.closed.pageState == "closed")
}

@Test func aDoubleTapRegistersOnce() {
    var registration = L08Registration()
    do { let r0 = registration.register(.open(left: 2)); #expect(r0 == .registered) }
    do { let r0 = registration.register(.open(left: 1)); #expect(r0 == .alreadyRegistered) }
    var late = L08Registration()
    do { let r0 = late.register(.full); #expect(r0 == .refused(.full)) }
    do { let r0 = late.register(.closed); #expect(r0 == .refused(.closed)) }
    #expect(late.registered == false)
    var known = L08Registration()
    do { let r0 = known.register(.registered); #expect(r0 == .alreadyRegistered) }
    #expect(known.registered)
}

private func attempt(now: Double = 125, registered: Bool = true, distance: Double? = 50,
                     code: String? = nil, expected: String? = nil, accuracy: Double = 10) -> L08ArrivalAttempt {
    L08ArrivalAttempt(now: at(now), opensAt: at(90), endsAt: at(240), registered: registered,
                      distance: distance, scannedCode: code, sessionCode: expected, accuracy: accuracy)
}

@Test func arrivalOutcomes() {
    #expect(L08ArrivalLedger.evaluate(attempt(), already: false) == .checkedIn)
    #expect(L08ArrivalLedger.evaluate(attempt(), already: true) == .duplicate)
    #expect(L08ArrivalLedger.evaluate(attempt(registered: false), already: false) == .notRegistered)
    #expect(L08ArrivalLedger.evaluate(attempt(now: 60), already: false) == .tooEarly)
    #expect(L08ArrivalLedger.evaluate(attempt(now: 240), already: false) == .ended)
    #expect(L08ArrivalLedger.evaluate(attempt(distance: nil), already: false) == .noLocation)
    #expect(L08ArrivalLedger.evaluate(attempt(distance: 1200), already: false) == .wrongPlace(metres: 1000))
    #expect(L08ArrivalLedger.evaluate(attempt(distance: 200), already: false) == .checkedIn)
    #expect(L08ArrivalLedger.evaluate(attempt(code: "S2", expected: "S1"), already: false) == .wrongCode)
    #expect(L08ArrivalLedger.evaluate(attempt(code: " S1\n", expected: "S1"), already: false) == .checkedIn)
}

@Test func aVagueFixCannotProveArrival() {
    // 150 m away but ±400 m: 350 m beyond the ring once the excess accuracy is counted.
    #expect(L08ArrivalLedger.evaluate(attempt(distance: 150, accuracy: 400), already: false) == .wrongPlace(metres: 150))
}

@Test func checkInIsOncePerSessionAndStampsOnce() {
    var ledger = L08ArrivalLedger()
    var stamps = L08StampBook()
    let first = ledger.checkIn(session: "s1", attempt())
    #expect(first == .checkedIn)
    do { let r0 = stamps.earn(session: "s1", from: first); #expect(r0) }
    let again = ledger.checkIn(session: "s1", attempt(now: 150))
    #expect(again == .duplicate)
    do { let r0 = stamps.earn(session: "s1", from: again); #expect(r0 == false) }
    do { let r0 = stamps.earn(session: "s1", from: .checkedIn); #expect(r0 == false) }
    #expect(stamps.count == 1)
    // A wrong place leaves the session open for a later, correct check-in.
    let away = ledger.checkIn(session: "s2", attempt(distance: 900))
    #expect(away == .wrongPlace(metres: 700))
    #expect(ledger.hasCheckedIn("s2") == false)
    do { let r0 = stamps.earn(session: "s2", from: away); #expect(r0 == false) }
    do { let r0 = ledger.checkIn(session: "s2", attempt()); #expect(r0 == .checkedIn) }
}

@Test func outcomesLandOnExistingCheckinStates() {
    let states = L08Clubs.pages.first { $0.id == "meetup-checkin" }?.states ?? []
    let outcomes: [L08ArrivalOutcome] = [.checkedIn, .duplicate, .tooEarly, .noLocation, .wrongPlace(metres: 5),
                                         .notRegistered, .ended, .wrongCode]
    for outcome in outcomes {
        if let state = outcome.pageState { #expect(states.contains(state)) }
        #expect(outcome.copy.zh.isEmpty == false && outcome.copy.en.isEmpty == false)
    }
    #expect(L08ArrivalOutcome.wrongPlace(metres: 1000).copy.zh == "还差 1.0 公里")
    #expect(L08ArrivalOutcome.wrongPlace(metres: 80).copy.en == "80 m to go")
}

@Test func medalThresholds() {
    #expect(L08StampBook.next(after: 0)?.level == 1)
    #expect(L08StampBook.next(after: 0)?.toGo == 1)
    #expect(L08StampBook.next(after: 7)?.level == 10)
    #expect(L08StampBook.next(after: 7)?.toGo == 3)
    #expect(L08StampBook.next(after: 50) == nil)
}

@Test func sharedLinksOpenTheCardOnly() {
    let custom = L08EventLink(URL(string: "chein://club-event?club=12&event=34")!)
    #expect(custom?.eventID == "34")
    #expect(custom?.clubID == "12")
    #expect(custom?.page.id == "club-event")
    #expect(custom?.page.params == ["activityId": "34", "clubId": "12"])
    let universal = L08EventLink(URL(string: "https://example.invalid/e/77")!)
    #expect(universal?.eventID == "77")
    #expect(universal?.clubID == nil)
    #expect(L08EventLink(URL(string: "chein://club-event?event=abc")!) == nil)
    #expect(L08EventLink(URL(string: "chein://club-event")!) == nil)
    #expect(L08EventLink(URL(string: "https://example.invalid/x/77")!) == nil)
    #expect(L08EventLink(URL(string: "chein://club-event?event=5&club=1;drop")!)?.clubID == nil)
}

@Test func loopStepsAreOrdered() {
    #expect(L08LoopStep.allCases == [.card, .registered, .arrived, .stamped, .team])
    #expect(L08LoopStep.arrived < .stamped)
}

@Test func clubPublishingIsSeparateFromAuthorQualification() {
    let admin = L08Perms.admin("admin-activities")
    let director = L08Perms.admin("admin")
    #expect(L08PublishRights(perms: admin, authorQualified: false).can(.club))
    #expect(L08PublishRights(perms: admin, authorQualified: false).can(.personal) == false)
    #expect(L08PublishRights(perms: director, authorQualified: true).can(.club) == false)
    #expect(L08PublishRights(perms: director, authorQualified: true).can(.personal))
    let guide = L08PublishRights(perms: .empty, authorQualified: false, guideCertified: true)
    #expect(guide.can(.club) == false && guide.can(.personal) == false)
    #expect(L08PublishRights(perms: .owner, authorQualified: false).can(.personal) == false)
}
