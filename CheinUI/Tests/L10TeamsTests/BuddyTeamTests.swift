import Testing
@testable import L10Teams

// O10 (12-24): 搭子队 join / leave — full, already in, another team, left, disbanded, game ended.

private func board() -> L10BuddyBoard {
    L10BuddyBoard(teams: [
        L10BuddyTeam(id: 1, size: 3, lead: "lin", members: ["ah"]),
        L10BuddyTeam(id: 2, size: 2, lead: "zhou", members: ["qi"]),
        L10BuddyTeam(id: 3, size: 4, lead: "mo")
    ])
}

@Test func buddyTeamSizeIsTwoToFive() {
    #expect(L10BuddyTeam(id: 9, size: 1, lead: "a").size == 2)
    #expect(L10BuddyTeam(id: 9, size: 8, lead: "a").size == 5)
    #expect(L10BuddyTeam(id: 9, size: 3, lead: "a", members: ["a", "b", "b"]).members == ["a", "b"])
}

@Test func joiningFollowsTheRules() {
    var teams = board()
    #expect(teams.join(2, player: "me", verified: true, hasTicket: true) == .full)
    #expect(teams.join(1, player: "me", verified: false, hasTicket: true) == .needsVerification)
    #expect(teams.join(1, player: "me", verified: true, hasTicket: false) == .needsTicket)
    #expect(teams.join(1, player: "me", verified: true, hasTicket: true) == .joined)
    #expect(teams.join(1, player: "me", verified: true, hasTicket: true) == .alreadyIn)
    #expect(teams.join(3, player: "me", verified: true, hasTicket: true) == .onAnotherTeam(teamID: 1))
    #expect(teams.team(of: "me")?.id == 1)
    #expect(teams.team(of: "me")?.full == true)
    #expect(teams.join(42, player: "x", verified: true, hasTicket: true) == .disbanded)
}

@Test func leavingKeepsTheSpotOpenAndAllowsRejoin() {
    var teams = board()
    _ = teams.join(1, player: "me", verified: true, hasTicket: true)
    #expect(teams.leave(1, player: "me") == .left)
    #expect(teams.left["me"] == 1)
    #expect(teams.team(of: "me") == nil)
    #expect(teams.leave(1, player: "me") == .notMember)
    #expect(teams.join(3, player: "me", verified: true, hasTicket: true) == .joined)
    #expect(teams.left["me"] == nil)
}

@Test func theLeadLeavingDisbandsTheTeam() {
    var teams = board()
    #expect(teams.leave(1, player: "lin") == .disbanded(notified: ["ah"]))
    #expect(teams.team(of: "ah") == nil)
    #expect(teams.join(1, player: "me", verified: true, hasTicket: true) == .disbanded)
    #expect(teams.join(3, player: "ah", verified: true, hasTicket: true) == .joined)
}

@Test func theGameEndingDissolvesEveryTeam() {
    var teams = board()
    teams.end()
    #expect(teams.team(of: "zhou") == nil)
    #expect(teams.join(3, player: "me", verified: true, hasTicket: true) == .ended)
    #expect(teams.leave(3, player: "mo") == .notMember)
}

@Test func everyBuddyOutcomeHasCopy() {
    let joins: [L10BuddyJoin] = [.joined, .alreadyIn, .onAnotherTeam(teamID: 1), .full, .needsVerification,
                                  .needsTicket, .ended, .disbanded]
    for join in joins { #expect(!join.copy.zh.isEmpty && !join.copy.en.isEmpty) }
    let leaves: [L10BuddyLeave] = [.left, .disbanded(notified: []), .notMember]
    for leave in leaves { #expect(!leave.copy.zh.isEmpty && !leave.copy.en.isEmpty) }
}
