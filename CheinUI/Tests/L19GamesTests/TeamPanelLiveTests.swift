import CheinDesign
import CheinRoute
import Foundation
import Testing
@testable import L19Games

// ui-1 live-team: the 队伍 panel from live parts (L19TeamPanelData.swift). Each part stands alone, a value the server
// does not send is left out, and the broadcast limits hold.

private func member(_ id: Int, _ name: String?, arrived: Bool = false, leader: Bool = false, me: Bool = false) -> L19TeamMemberRead {
    L19TeamMemberRead(id: id, name: name, arrived: arrived, isLeader: leader, isMe: me)
}

private let team = L19TeamRead(
    members: [
        member(11, "阿柚", arrived: true, leader: true),
        member(12, "老周", arrived: true),
        member(13, "我自己", me: true),
        member(14, nil),
    ],
    total: 6,
    canBroadcast: false,
    broadcast: "我们到了"
)

@Test func liveTeamMapsMembersInServerOrder() {
    let info = L19TeamPanelInfo.live(team: team, rank: 3, contact: nil, positions: nil, left: 5)
    let mates = info.team?.mates ?? []
    #expect(mates.map(\.id) == ["11", "12", "13", "14"])
    #expect(mates.map(\.arrived) == [true, true, false, false])
    #expect(mates[0].name == CheinCopy(zh: "阿柚", en: "阿柚"))
    // My own avatar is 我; a member without a name is 队友, never an invented name.
    #expect(mates[2].isMe && mates[2].name == L19TeamPanelCopy.me)
    #expect(mates[3].name == L19TeamPanelCopy.teammate)
    #expect(info.team?.rank == 3)
    // The whole team when the server sends it (members are capped at eight).
    #expect(info.team?.teamReach == 6)
    #expect(info.live && !info.wholeSession && !info.opensSheets)
}

@Test func liveTeamLeavesOutWhatTheServerDoesNotSend() {
    let info = L19TeamPanelInfo.live(team: team, rank: nil, contact: nil, positions: nil, left: 5)
    // No team name, no stop, no rank, no distance, no whole-session reach.
    #expect(info.team?.name == nil)
    #expect(info.team?.stop == nil)
    #expect(info.team?.rank == nil)
    #expect(info.team?.sessionReach == nil)
    #expect(info.team?.mates.allSatisfy { $0.metersAway == nil } == true)
    #expect(L19TeamPanelCopy.summary(info.team!) == nil)
    #expect(info.contact == nil)
}

@Test func missingRankDoesNotHideMembers() {
    var parts = L19TeamPanelParts()
    parts.take(.loaded(team))
    parts.rank = nil
    let info = parts.info(left: 5)
    #expect(info.team?.mates.count == 4)
    #expect(info.team?.rank == nil)
}

@Test func contactStandsWithoutATeam() {
    var parts = L19TeamPanelParts()
    parts.take(.empty)
    parts.contact = L19TeamContactRead(merchant: true, name: "  ", phone: "021-6431 2291")
    let info = parts.info(left: 5)
    #expect(info.team == nil)
    #expect(info.contact?.kind == .shop)
    // An empty name falls back to 商家, the number is only dialled.
    #expect(info.contact?.name == L19TeamPanelCopy.shopName)
    #expect(info.contact?.phone == "021-6431 2291")
}

@Test func emptyTeamShowsOnlyHoldToEnd() {
    let info = L19TeamPanelInfo.live(team: L19TeamRead(members: [], total: nil, canBroadcast: true, broadcast: nil),
                                     rank: 1, contact: nil, positions: nil, left: 5)
    #expect(info.team == nil && info.contact == nil && !info.broadcastAllowed)
}

@Test func failedTeamReadKeepsTheTeamShown() {
    let shown = L19TeamPanelInfo.live(team: team, rank: 2, contact: nil, positions: nil, left: 4)
    var parts = L19TeamPanelParts(kept: shown)
    parts.take(.failed(message: ""))
    let info = parts.info(left: 4)
    #expect(info.team?.mates.count == 4)
    #expect(info.team?.rank == 2)
}

@Test func onlyTheCaptainSends() {
    let member = L19TeamPanelInfo.live(team: team, rank: nil, contact: nil, positions: nil, left: 5)
    #expect(!member.broadcastAllowed)
    #expect(member.senderBlocked == L19TeamPanelCopy.leaderOnly)
    let captain = L19TeamRead(members: team.members, total: nil, canBroadcast: true, broadcast: nil)
    let info = L19TeamPanelInfo.live(team: captain, rank: nil, contact: nil, positions: nil, left: 5)
    #expect(info.broadcastAllowed && info.senderBlocked == nil && info.broadcastLeft == 5)
    #expect(info.team?.teamReach == 4)
}

@Test func distanceOnlyForATeammateOnTheWay() {
    let info = L19TeamPanelInfo.live(team: team, rank: nil, contact: nil, positions: [11: 50, 13: 80, 14: 210], left: 5)
    let mates = info.team?.mates ?? []
    #expect(mates[0].metersAway == nil) // arrived
    #expect(mates[2].metersAway == nil) // me
    #expect(mates[3].metersAway == 210)
}

@Test func pollKeepsRankContactAndDistances() {
    let shown = L19TeamPanelInfo.live(team: team, rank: 2,
                                      contact: L19TeamContactRead(merchant: false, name: "外滩夜行俱乐部", phone: "02163210419"),
                                      positions: [14: 210], left: 5)
    let polled = L19TeamPanelParts.polled(team, keeping: shown, left: 4)
    #expect(polled.team?.rank == 2)
    #expect(polled.contact?.kind == .host)
    #expect(polled.team?.mates.last?.metersAway == 210)
    #expect(polled.broadcastLeft == 4)
    #expect(L19TeamPanelParts.polled(nil, keeping: shown, left: 4).team == nil)
}

@Test func captainLineShowsOnceAndNotOnTheFirstRead() {
    var watch = L19TeamMessageWatch()
    #expect(watch.next(team) == nil) // what is already there is not new
    #expect(watch.next(team) == nil) // the same line again
    let next = L19TeamRead(members: team.members, total: 6, canBroadcast: false, broadcast: "  下一站集合  ")
    let message = watch.next(next)
    #expect(message?.text == "下一站集合")
    #expect(message?.from == CheinCopy(zh: "阿柚", en: "阿柚"))
    #expect(watch.next(next) == nil)
}

@Test func myOwnCaptainLineIsNotAMessage() {
    var watch = L19TeamMessageWatch()
    let mine = L19TeamRead(members: [member(1, "我", leader: true, me: true), member(2, "陈")], total: nil, canBroadcast: true, broadcast: nil)
    _ = watch.next(mine)
    let after = L19TeamRead(members: mine.members, total: nil, canBroadcast: true, broadcast: "等等我")
    #expect(watch.next(after) == nil)
}

@MainActor @Test func ledgerCountsFivePerSessionAndClearsOnAnotherOwner() {
    let ledger = L19TeamBroadcastLedger()
    let scope = L19PlayScope.activity(7)
    ledger.adopt(owner: "1:1")
    for _ in 0..<5 {
        #expect(ledger.begin(scope))
        ledger.finish(scope, .sent)
    }
    #expect(ledger.left(scope) == 0)
    #expect(ledger.left(.activity(8)) == 5)
    ledger.adopt(owner: "1:1")
    #expect(ledger.left(scope) == 0)
    // Sign-out or another account clears it.
    ledger.adopt(owner: nil)
    #expect(ledger.left(scope) == 5)
    ledger.adopt(owner: "2:1")
    #expect(ledger.left(scope) == 5)
}

@MainActor @Test func ledgerSendsOneAtATimeAndKeepsTheKeyOnRetry() {
    let ledger = L19TeamBroadcastLedger()
    let scope = L19PlayScope.activity(7)
    ledger.adopt(owner: "1:1")
    var made = 0
    let make: () -> String = { made += 1; return "k\(made)" }
    #expect(ledger.begin(scope))
    #expect(!ledger.begin(scope)) // one in flight
    let first = ledger.key(for: "我们到了", scope: scope, make: make)
    ledger.finish(scope, .unknown(nil))
    #expect(ledger.left(scope) == 5) // not counted until it is known
    #expect(ledger.key(for: "我们到了", scope: scope, make: make) == first)
    // Another text is another message.
    #expect(ledger.key(for: "等等我", scope: scope, make: make) != first)
    ledger.finish(scope, .refused("导演关掉了队员广播"))
    #expect(ledger.pendingMessage(scope) == nil)
    #expect(ledger.left(scope) == 5)
}

@Test func broadcastLimitsStay() {
    #expect(L19TeamBroadcastRules.maxLength == 50)
    #expect(L19TeamBroadcastRules.perSession == 5)
    #expect(L19TeamBroadcastRules.wholeSessionGap == 600)
    let long = String(repeating: "广", count: 70)
    var watch = L19TeamMessageWatch()
    _ = watch.next(L19TeamRead(members: team.members, total: nil, canBroadcast: false, broadcast: nil))
    let message = watch.next(L19TeamRead(members: team.members, total: nil, canBroadcast: false, broadcast: long))
    #expect(message?.text.count == 50)
}
