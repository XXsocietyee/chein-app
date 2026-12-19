import Testing
import CheinRoute
@testable import L10Teams

@Test func pickupMaxNeverExceedsFour() {
    #expect(L10PickupRule.clampedMax(nil) == 4)
    #expect(L10PickupRule.clampedMax(5) == 4)
    #expect(L10PickupRule.clampedMax(1) == 2)
    #expect(L10PickupRule.clampedMax(3) == 3)
}

@MainActor @Test func pickupSampleRefusesFiveAndRepeatsJoinIdempotently() async {
    let sample = L10PickupSample()
    if case .notSent = await sample.createPickupTeam(activityID: 10, maxMembers: 5, title: nil) {} else { Issue.record("5 must not be sent") }
    #expect(await sample.joinPickupTeam(teamID: 31) == .done(teamID: 31, inviteCode: nil, alreadyJoined: false))
    #expect(await sample.joinPickupTeam(teamID: 31) == .done(teamID: 31, inviteCode: nil, alreadyJoined: true))
    guard case .loaded(let board) = await sample.pickupBoard(activityID: 10) else { Issue.record("no board"); return }
    #expect(board.myTeamID == 31)
    #expect(board.teams.allSatisfy { $0.maxMembers <= 4 })
}

@Test func regularAndPickupTeamsShareTheFourSeatCap() {
    #expect(L10TeamLimits.maxMembers == 4)
    #expect(L10TeamLimits.sizes == [2, 3, 4])
    #expect(L10PickupRule.memberRange.upperBound == L10TeamLimits.maxMembers)
}
