import Testing
import CheinRoute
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
