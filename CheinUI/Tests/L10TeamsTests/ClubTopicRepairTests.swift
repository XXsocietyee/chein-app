import Foundation
import Testing
@testable import L10Teams

// club-topic group (pickup-teams): what a failed nearby read shows, and the rules of the pick-up data a mistake would
// break silently.

@MainActor @Suite struct ClubTopicRepairTests {
    @Test func signedOutReadShowsTheSignInLockNotARetry() {
        #expect(PickupTeamsView.failedState(L10TeamsDataMessage.nearbySignedOut) == "signed-out")
        #expect(PickupTeamsView.failedState(L10TeamsDataMessage.signedOut) == "signed-out")
    }

    @Test func noAreaAndOtherFailuresKeepTheirStates() {
        #expect(PickupTeamsView.failedState(L10TeamsDataMessage.locationNeeded) == "no-area")
        #expect(PickupTeamsView.failedState(L10TeamsDataMessage.offline) == "error")
        #expect(PickupTeamsView.failedState(nil) == "error")
    }

    @Test func createSheetSizeStaysWithinTwoToFour() {
        #expect(L10PickupRule.clampedMax(nil) == 4)
        #expect(L10PickupRule.clampedMax(9) == 4)
        #expect(L10PickupRule.clampedMax(1) == 2)
        #expect(L10PickupRule.clampedMax(3) == 3)
    }

    @Test func repeatedJoinIsReportedAsAlreadyJoined() async {
        let data = L10PickupSample()
        #expect(await data.joinPickupTeam(teamID: 31) == .done(teamID: 31, inviteCode: nil, alreadyJoined: false))
        #expect(await data.joinPickupTeam(teamID: 31) == .done(teamID: 31, inviteCode: nil, alreadyJoined: true))
    }

    @Test func createOutsideTheRangeIsNotSent() async {
        let data = L10PickupSample()
        if case .notSent = await data.createPickupTeam(activityID: 1, maxMembers: 5, title: nil) {} else {
            Issue.record("a team of 5 must not be sent")
        }
        #expect(data.joinedTeamID == nil)
    }
}
