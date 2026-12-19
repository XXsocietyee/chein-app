import Testing
import CheinRoute
import CheinDesign
@testable import L08Clubs

@Test func clubLoopFeatureKeysMatchTheServerSwitches() {
    #expect(L08ClubLoopFeature.allCases.map(\.rawValue) == ["clubRsvp", "clubCalendarFeed", "clubMeetupCheckin", "localLegend"])
}

@MainActor @Test func clubLoopSampleReplyReplacesTheAnswer() async {
    let sample = L08ClubLoopSample()
    guard case .done(let first) = await sample.reply(activityID: 501, choice: .interested) else { Issue.record("no reply"); return }
    #expect(first.mine == .interested)
    guard case .done(let second) = await sample.reply(activityID: 501, choice: .going) else { Issue.record("no reply"); return }
    #expect(second.mine == .going)
    #expect(second.going == first.going + 1)
    #expect(second.interested == first.interested - 1)
}

@MainActor @Test func clubLoopSampleCheckinCarriesAccuracyOnlyForLocation() async {
    let sample = L08ClubLoopSample()
    guard case .checkedIn(let gps) = await sample.checkIn(activityID: 100) else { Issue.record("no stamp"); return }
    #expect(gps.accuracyM != nil)
    guard case .checkedIn(let code) = await sample.checkIn(activityID: 100, groupCode: "K7Q3MZ") else { Issue.record("no stamp"); return }
    #expect(code.accuracyM == nil && code.distanceM == nil)
}

// MARK: club-detail wiring (data only; nothing renders until the HTML review)

private func loopEvent(_ id: String) -> L08Event {
    let text = CheinCopy(zh: id, en: id)
    return L08Event(id: id, name: text, address: text, category: text, tag: text, signup: "—", stations: "—", km: "—",
                    live: false, completion: "—")
}

/// Every switch off: the detail page must read nothing.
@MainActor private final class L08ClubLoopOff: L08ClubLoopData {
    var reads = 0
    func isOn(_ feature: L08ClubLoopFeature) async -> Bool { false }
    func rsvp(activityID: Int) async -> CheinLoad<L08EventRsvp> { reads += 1; return .failed(message: L08ClubLoopFail.off) }
    func reply(activityID: Int, choice: L08RsvpChoice) async -> L08LoopWrite<L08EventRsvp> { reads += 1; return .off }
    func calendar(clubID: Int?, past: Bool) async -> CheinLoad<[L08CalendarRow]> { reads += 1; return .failed(message: L08ClubLoopFail.off) }
    func calendarSubscription(clubID: Int?) async -> CheinLoad<L08CalendarSubscription> { reads += 1; return .failed(message: L08ClubLoopFail.off) }
    func subscribeCalendar(clubID: Int?) async -> L08LoopWrite<L08CalendarSubscription> { reads += 1; return .off }
    func unsubscribeCalendar(clubID: Int?) async -> L08LoopWrite<L08CalendarSubscription> { reads += 1; return .off }
    func checkIn(activityID: Int) async -> L08CheckinOutcome { reads += 1; return .off }
    func checkIn(activityID: Int, groupCode: String) async -> L08CheckinOutcome { reads += 1; return .off }
    func medals() async -> CheinLoad<L08MedalBoard> { reads += 1; return .failed(message: L08ClubLoopFail.off) }
    func legendRow(kind: L08LegendPlaceKind, placeID: Int) async -> CheinLoad<L08LegendRow> { reads += 1; return .failed(message: L08ClubLoopFail.off) }
}

@MainActor @Test func clubDetailLoopFactsAreOffWithoutAProvider() async {
    let facts = await L08ClubLoopFacts.load(clubID: "7", events: [loopEvent("501")], data: nil)
    #expect(facts == .off)
}

@MainActor @Test func clubDetailLoopFactsReadNothingWhileTheSwitchesAreOff() async {
    let off = L08ClubLoopOff()
    let facts = await L08ClubLoopFacts.load(clubID: "7", events: [loopEvent("501"), loopEvent("502")], data: off)
    #expect(facts == .off)
    #expect(off.reads == 0)
}

@MainActor @Test func clubDetailLoopFactsCarryRsvpPerNumericEventAndTheCalendar() async {
    let events = [loopEvent("501"), loopEvent("fixture-e1"), loopEvent("502")]
    let facts = await L08ClubLoopFacts.load(clubID: "7", events: events, data: L08ClubLoopSample())
    #expect(Set(facts.rsvp.keys) == ["501", "502"])
    #expect(facts.rsvp["501"]?.activityID == 501)
    #expect(facts.calendar?.subscribed == false)
}

@MainActor @Test func clubDetailLoopFactsStopAtTheLimit() async {
    let events = (1...10).map { loopEvent(String(500 + $0)) }
    let facts = await L08ClubLoopFacts.load(clubID: "7", events: events, data: L08ClubLoopSample(), limit: 3)
    #expect(facts.rsvp.count == 3)
}
