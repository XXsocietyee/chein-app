import CheinDesign
import Foundation
import Testing
@testable import L19Games

// ui-1 team-panel: the 队伍广播 rules kept from zz-team-broadcast.js (owner 12-19) and the B1 avatar letters.

@Test func teamBroadcastKeepsFiftyCharacters() {
    let long = String(repeating: "城", count: 60)
    #expect(L19TeamBroadcastRules.clip(long).count == 50)
    #expect(L19TeamBroadcastRules.clip("我们到了") == "我们到了")
}

@Test func teamBroadcastNeedsTextBroadcastsLeftAndTheDirector() {
    #expect(L19TeamBroadcastRules.canSend("我们到了", left: 5, allowed: true))
    #expect(!L19TeamBroadcastRules.canSend("   ", left: 5, allowed: true))
    #expect(!L19TeamBroadcastRules.canSend("我们到了", left: 0, allowed: true))
    #expect(!L19TeamBroadcastRules.canSend("我们到了", left: 5, allowed: false))
    #expect(L19TeamBroadcastRules.perSession == 5)
}

@Test func wholeSessionOpensOncePerTenMinutes() {
    let now = Date(timeIntervalSince1970: 1_000_000)
    #expect(L19TeamBroadcastRules.wholeSessionOpen(lastWholeSession: nil, now: now))
    #expect(!L19TeamBroadcastRules.wholeSessionOpen(lastWholeSession: now.addingTimeInterval(-9 * 60), now: now))
    #expect(L19TeamBroadcastRules.wholeSessionOpen(lastWholeSession: now.addingTimeInterval(-10 * 60), now: now))
}

@Test func avatarLettersFollowTheB1Phone() {
    #expect(L19TeamBroadcastRules.initial(CheinCopy(zh: "阿柚", en: "Ayou"), lang: .zh) == "柚")
    #expect(L19TeamBroadcastRules.initial(CheinCopy(zh: "老周", en: "Lao Zhou"), lang: .zh) == "周")
    #expect(L19TeamBroadcastRules.initial(CheinCopy(zh: "阿柚", en: "Ayou"), lang: .en) == "A")
}

@Test func summaryCountsArrivedAndOnTheWay() {
    let team = L19TeamPanelTeam(
        name: CheinCopy(zh: "三队", en: "Team 3"), stop: 1,
        mates: [
            L19TeamPanelMate(id: "a", name: CheinCopy(zh: "阿柚", en: "Ayou"), arrived: true),
            L19TeamPanelMate(id: "b", name: CheinCopy(zh: "陈", en: "Chen"), arrived: false, metersAway: 210),
        ],
        rank: nil, teamReach: 2, sessionReach: nil
    )
    #expect(L19TeamPanelCopy.summary(team)?.zh == "1 人到了第 1 站，1 人在路上")
    var unknown = team
    unknown.stop = nil
    // no stop from the server → no summary line, never a made-up one
    #expect(L19TeamPanelCopy.summary(unknown) == nil)
}

@Test func emptyPanelHasNoTeamNoContactNoBroadcast() {
    let empty = L19TeamPanelInfo.empty
    #expect(empty.team == nil)
    #expect(empty.contact == nil)
    #expect(!empty.broadcastAllowed)
}
