import Testing
@testable import L08Clubs

// club-admin repair pass (12-26): club-group-code countdown and how the page starts.

@Test func groupCodeCountdownStopsAtZero() {
    #expect(ClubGroupCodePage.tick(30) == 29)
    #expect(ClubGroupCodePage.tick(1) == 0)
    // A slow re-issue keeps 0s on screen, never a negative second.
    #expect(ClubGroupCodePage.tick(0) == 0)
    #expect(ClubGroupCodePage.tick(-3) == 0)
}

@Test func groupCodeStartsFromTheMostPreciseTarget() {
    // A session is issued straight away, with or without its theme or club.
    #expect(L08GroupCodeLive.start(clubID: "7", topicID: "3", activityID: "9") == .issue)
    #expect(L08GroupCodeLive.start(clubID: nil, topicID: nil, activityID: "9") == .issue)
    // A theme lists its sessions; a club lists its themes.
    #expect(L08GroupCodeLive.start(clubID: "7", topicID: "3", activityID: nil) == .sessions)
    #expect(L08GroupCodeLive.start(clubID: "7", topicID: nil, activityID: nil) == .themes)
    // Nothing to issue for: the missing-info state, never a code.
    #expect(L08GroupCodeLive.start(clubID: nil, topicID: nil, activityID: nil) == .invalid)
}
