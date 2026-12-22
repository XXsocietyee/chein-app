import Foundation
import Testing
@testable import L18Publish

private let author = Studio2InviteFriend(id: "a", name: "林然")
private let qiao = Studio2InviteFriend(id: "f1", name: "乔乔")
private let zhou = Studio2InviteFriend(id: "f2", name: "周也")
private let xiao = Studio2InviteFriend(id: "f3", name: "小满")
private let late = Studio2InviteFriend(id: "f4", name: "阿北")

private func lobby(_ friends: [Studio2InviteFriend] = []) -> Studio2InviteLobby {
    Studio2InviteLobby(storyTitle: "雨夜的来信", version: 4, author: author, code: "7K2M9Q", expiresAt: Date(), friends: friends)
}

/// A fixed sequence, so codes made in tests are repeatable.
private struct Steps: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return state
    }
}

// MARK: code alphabet and formatting

@Test func studio2InviteAlphabetLeavesOutLookAlikes() {
    let alphabet = Set(Studio2InviteCode.alphabet)
    for c in "0O1IL" { #expect(!alphabet.contains(c)) }
    #expect(alphabet.count == 31)
    #expect(Studio2InviteCode.alphabet.count == 31) // no duplicates
    #expect(Studio2InviteCode.length == 6)
}

@Test func studio2InviteValidCodes() {
    #expect(Studio2InviteCode.isValid("7K2M9Q"))
    #expect(Studio2InviteCode.isValid("4XT8PN"))
    #expect(!Studio2InviteCode.isValid("7K2M9"))
    #expect(!Studio2InviteCode.isValid("7K2M9QQ"))
    #expect(!Studio2InviteCode.isValid("7K2M0Q"))
    #expect(!Studio2InviteCode.isValid("7K2MIQ"))
    #expect(!Studio2InviteCode.isValid("7k2m9q"))
    #expect(!Studio2InviteCode.isValid(""))
}

@Test func studio2InviteNormalizesTypedCodes() {
    #expect(Studio2InviteCode.normalized(" 7k2-m9q ") == "7K2M9Q")
    #expect(Studio2InviteCode.normalized("7K2 M9Q") == "7K2M9Q")
    #expect(Studio2InviteCode.normalized("７K2M9Q") == nil) // full-width digit is not in the alphabet
    #expect(Studio2InviteCode.normalized("7K2M0Q") == nil)
    #expect(Studio2InviteCode.normalized("TEAM-7K3Q-9M") == nil)
}

@Test func studio2InviteSpellsCodeForVoiceOver() {
    #expect(Studio2InviteCode.spelled("7K2M9Q") == "7 K 2 M 9 Q")
}

@Test func studio2InviteMadeCodesAreValid() {
    var g = Steps(state: 20_261_222)
    for _ in 0..<500 {
        #expect(Studio2InviteCode.isValid(Studio2InviteCode.make(using: &g)))
    }
}

// MARK: withdraw and renew

@Test func studio2InviteWithdrawKeepsWhoJoined() {
    var l = lobby([qiao])
    #expect(l.canShare)
    l.withdraw()
    #expect(l.withdrawn)
    #expect(!l.canShare)
    #expect(l.friends == [qiao])
    #expect(l.canStart)
    #expect(l.code == "7K2M9Q")
}

@Test func studio2InviteNoOneJoinsAWithdrawnCode() {
    var l = lobby([qiao])
    l.withdraw()
    #expect(!l.arrive(zhou))
    #expect(l.friends == [qiao])
}

@Test func studio2InviteRenewNeedsANewValidCode() {
    var l = lobby([qiao])
    l.withdraw()
    #expect(!l.renew(with: "7K2M9Q"))
    #expect(!l.renew(with: "0OOOOO"))
    #expect(l.withdrawn)
    #expect(l.renew(with: "4XT8PN"))
    #expect(!l.withdrawn)
    #expect(l.canShare)
    #expect(l.code == "4XT8PN")
    #expect(l.friends == [qiao])
    #expect(l.arrive(zhou))
}

// MARK: seats

@Test func studio2InviteFourSeatsIncludingTheAuthor() {
    var l = lobby()
    #expect(l.openSeats == 3)
    #expect(l.arrive(qiao))
    #expect(!l.arrive(qiao)) // already in
    #expect(!l.arrive(author))
    #expect(l.arrive(zhou))
    #expect(!l.isFull)
    #expect(l.arrive(xiao))
    #expect(l.isFull)
    #expect(l.openSeats == 0)
    #expect(!l.arrive(late))
    #expect(l.friends.count == 3)
}

@Test func studio2InviteFriendSeatsFillInOrder() {
    var inv = Studio2InviteInvitation(code: "7K2M9Q", author: author, storyTitle: "雨夜的来信", chapters: 4, seated: [author, qiao])
    #expect(inv.phase == .open)
    #expect(inv.seats == [.person(author, isAuthor: true), .person(qiao, isAuthor: false), .empty, .empty])
    inv.joined = true
    #expect(inv.phase == .joined)
    #expect(inv.seats == [.person(author, isAuthor: true), .person(qiao, isAuthor: false), .me, .empty])
}

@Test func studio2InviteFriendSeesFull() {
    var inv = Studio2InviteInvitation(code: "7K2M9Q", author: author, storyTitle: "雨夜的来信", chapters: 4, seated: [author, qiao, zhou, xiao])
    #expect(inv.phase == .full)
    #expect(!inv.seats.contains(.empty))
    #expect(!inv.seats.contains(.me))
    inv = Studio2InviteInvitation(code: "7K2M9Q", author: author, storyTitle: "雨夜的来信", chapters: 4, seated: [author])
    inv.full = true
    #expect(inv.phase == .full)
}

@Test func studio2InviteFriendPhasesFollowTheCode() {
    var inv = Studio2InviteInvitation(code: "7K2M9Q", author: author, storyTitle: "雨夜的来信", chapters: 4, seated: [author], signedIn: false)
    #expect(inv.phase == .signedOut)
    inv.status = .expired
    #expect(inv.phase == .expired)
    inv.status = .withdrawn
    #expect(inv.phase == .withdrawn)
    inv.status = .started
    inv.joined = true
    #expect(inv.phase == .started)
}

// MARK: start rule

@Test func studio2InviteStartNeedsOneFriend() {
    var l = lobby()
    #expect(!l.canStart)
    l.arrive(qiao)
    #expect(l.canStart)
    l.withdraw()
    #expect(l.canStart) // people already in can still play
}

// MARK: the real build shows nothing made up

@MainActor
@Test func studio2InviteLiveSourceIsNotOpen() async {
    let live = Studio2InviteLive()
    if case .notOpen = await live.lobby(draftID: "d1") {} else { Issue.record("lobby should be not open") }
    if case .notOpen = await live.invitation(code: "7K2M9Q") {} else { Issue.record("invitation should be not open") }
    #expect(await live.renew(draftID: "d1") == nil)
    #expect(await live.join(code: "7K2M9Q") == .notOpen)
    #expect(!(await live.start(draftID: "d1")))

    let model = Studio2InviteModel(draftID: "d1", state: "iv-wait", source: live)
    await model.load()
    #expect(model.phase == .notOpen)
    #expect(model.lobby == nil)

    let join = Studio2InviteJoinModel(code: "7k2-m9q", state: "iv-open", source: live)
    #expect(join.code == "7K2M9Q")
    await join.load()
    #expect(join.phase == .notOpen)
    #expect(join.invitation == nil)
}

#if DEBUG
@MainActor
@Test func studio2InviteSampleWithdrawAndRenew() async {
    let model = Studio2InviteModel(draftID: "d1", state: "iv-one", source: Studio2InviteSample(state: "iv-one"))
    await model.load()
    #expect(model.phase == .ready)
    #expect(model.lobby?.canStart == true)
    model.flipped = true
    await model.withdraw()
    #expect(model.lobby?.withdrawn == true)
    #expect(model.flipped == false)
    #expect(model.lobby?.friends.count == 1)
    await model.renew()
    #expect(model.lobby?.withdrawn == false)
    #expect(model.lobby.map { Studio2InviteCode.isValid($0.code) && $0.code != "7K2M9Q" } == true)
    model.stop()
}
#endif
