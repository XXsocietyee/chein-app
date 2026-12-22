import Foundation
import Testing
@testable import L18Publish

private let author = Studio2InviteFriend(id: "a", name: "林然")
private let qiao = Studio2InviteFriend(id: "f1", name: "乔乔")
private let zhou = Studio2InviteFriend(id: "f2", name: "周也")
private let xiao = Studio2InviteFriend(id: "f3", name: "小满")
private let late = Studio2InviteFriend(id: "f4", name: "阿北")

/// A fixed "now"; the sample lobby's code ends one day later.
private let t0 = Date(timeIntervalSince1970: 1_800_000_000)

private func lobby(_ friends: [Studio2InviteFriend] = [], expiresAt: Date = t0.addingTimeInterval(86_400)) -> Studio2InviteLobby {
    Studio2InviteLobby(storyTitle: "雨夜的来信", version: 4, author: author, code: "7K2M9Q", expiresAt: expiresAt, friends: friends)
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

// MARK: withdraw, renew and extend

private let later = Date(timeIntervalSince1970: 1_900_000_000)

@Test func studio2InviteWithdrawKeepsWhoJoined() {
    var l = lobby([qiao])
    #expect(l.canShare(now: t0))
    l.withdraw()
    #expect(l.withdrawn)
    #expect(!l.canShare(now: t0))
    #expect(l.friends == [qiao])
    #expect(l.canStart)
    #expect(l.code == "7K2M9Q")
}

@Test func studio2InviteNoOneJoinsAWithdrawnCode() {
    var l = lobby([qiao])
    l.withdraw()
    #expect(l.arrive(zhou) == false)
    #expect(l.friends == [qiao])
}

@Test func studio2InviteRenewAfterWithdrawNeedsANewCode() {
    var l = lobby([qiao])
    l.withdraw()
    #expect(l.apply(Studio2InviteRenewal(code: "7K2M9Q", expiresAt: later), now: t0) == false)
    #expect(l.apply(Studio2InviteRenewal(code: "0OOOOO", expiresAt: later), now: t0) == false)
    #expect(l.withdrawn)
    #expect(l.apply(Studio2InviteRenewal(code: "4XT8PN", expiresAt: later), now: t0) == true)
    #expect(!l.withdrawn)
    #expect(l.canShare(now: t0))
    #expect(l.code == "4XT8PN")
    #expect(l.expiresAt == later)
    #expect(l.friends == [qiao])
    #expect(l.arrive(zhou) == true)
}

@Test func studio2InviteExtendKeepsTheLiveCode() {
    var l = lobby([qiao])
    #expect(l.apply(Studio2InviteRenewal(code: "4XT8PN", expiresAt: later), now: t0) == false) // a live code never changes
    #expect(l.code == "7K2M9Q")
    #expect(l.apply(Studio2InviteRenewal(code: "7K2M9Q", expiresAt: later), now: t0) == true)
    #expect(l.code == "7K2M9Q")
    #expect(l.expiresAt == later)
    #expect(!l.withdrawn)
}

@Test func studio2InviteExpiryTextFollowsExpiresAt() {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: "Asia/Shanghai")!
    let now = cal.date(from: DateComponents(year: 2026, month: 12, day: 22, hour: 11, minute: 44))!
    let tomorrow = cal.date(byAdding: .day, value: Studio2InviteRules.expiresInDays, to: now)!
    #expect(Studio2InviteRules.expiryText(tomorrow, now: now, english: false, calendar: cal) == "明天 11:44 前有效")
    let tonight = cal.date(from: DateComponents(year: 2026, month: 12, day: 22, hour: 21, minute: 5))!
    #expect(Studio2InviteRules.expiryText(tonight, now: now, english: false, calendar: cal) == "今天 21:05 前有效")
    let later = cal.date(from: DateComponents(year: 2026, month: 12, day: 25, hour: 9, minute: 0))!
    #expect(Studio2InviteRules.expiryText(later, now: now, english: false, calendar: cal) == "12月25日 09:00 前有效")
    #expect(Studio2InviteRules.expiryText(tonight, now: now, english: true, calendar: cal) == "Valid until 21:05 today")
    #expect(!Studio2InviteRules.expiryText(tomorrow, now: now, english: false, calendar: cal).contains("24:00"))
}

@Test func studio2InviteRenewalMustEndInTheFuture() {
    var l = lobby([qiao])
    #expect(l.apply(Studio2InviteRenewal(code: "7K2M9Q", expiresAt: t0), now: t0) == false)
    #expect(l.apply(Studio2InviteRenewal(code: "7K2M9Q", expiresAt: t0.addingTimeInterval(-60)), now: t0) == false)
}

@Test func studio2InviteACodeThatRanOutLooksDead() {
    let ends = t0.addingTimeInterval(3_600)
    var l = lobby([qiao], expiresAt: ends)
    let after = ends.addingTimeInterval(60)
    #expect(!l.isExpired(now: t0))
    #expect(l.canShare(now: t0))
    #expect(l.isExpired(now: ends)) // runs out at expiresAt itself
    #expect(l.isExpired(now: after))
    #expect(l.isDead(now: after))
    #expect(!l.canShare(now: after)) // copy, QR and share off
    #expect(!l.withdrawn)
    #expect(l.canStart) // people already in can still play
    #expect(l.arrive(zhou, now: after) == false) // nobody joins on a dead code
    #expect(l.friends == [qiao])
    l.withdraw()
    #expect(!l.isExpired(now: after)) // withdrawn wins: one state, not two
    #expect(l.isDead(now: after))
}

@Test func studio2InviteRenewARunOutCode() {
    let ends = t0.addingTimeInterval(3_600), after = ends.addingTimeInterval(60)
    let tomorrow = after.addingTimeInterval(86_400)
    // The contract does not say yet whether the server answers with a new code or the same one extended: take both.
    var a = lobby([qiao], expiresAt: ends)
    #expect(a.apply(Studio2InviteRenewal(code: "4XT8PN", expiresAt: tomorrow), now: after) == true)
    #expect(a.code == "4XT8PN")
    #expect(a.canShare(now: after))
    var b = lobby([qiao], expiresAt: ends)
    #expect(b.apply(Studio2InviteRenewal(code: "7K2M9Q", expiresAt: tomorrow), now: after) == true)
    #expect(b.code == "7K2M9Q")
    #expect(b.canShare(now: after))
    #expect(b.friends == [qiao])
    // Once live again, a different code is refused (延长 keeps the letters).
    #expect(b.apply(Studio2InviteRenewal(code: "4XT8PN", expiresAt: tomorrow.addingTimeInterval(60)), now: after) == false)
}

// MARK: testers and faces

@Test func studio2InviteUpTo36Testers() {
    var l = lobby()
    #expect(Studio2InviteRules.maxTesters == 36)
    #expect(l.openPlaces == 36)
    #expect(l.arrive(qiao) == true)
    #expect(l.arrive(qiao) == false) // already in
    #expect(l.arrive(author) == false)
    for i in 2...36 { #expect(l.arrive(Studio2InviteFriend(id: "t\(i)", name: "T\(i)")) == true) }
    #expect(l.friends.count == 36)
    #expect(l.isFull)
    #expect(l.openPlaces == 0)
    #expect(l.arrive(late) == false)
    #expect(l.people.first == author)
}

@Test func studio2InviteThreeFacesThenMore() {
    #expect(Studio2InviteRules.faces([author]).shown == [author])
    #expect(Studio2InviteRules.faces([author]).more == 0)
    #expect(Studio2InviteRules.faces([author, qiao, zhou]).more == 0)
    let crowd = [author, qiao, zhou, xiao, late]
    #expect(Studio2InviteRules.faces(crowd).shown == [author, qiao, zhou])
    #expect(Studio2InviteRules.faces(crowd).more == 2)
    var l = lobby((1...12).map { Studio2InviteFriend(id: "t\($0)", name: "T\($0)") })
    #expect(Studio2InviteRules.faces(l.people).more == 10) // 13 people: 3 faces and +10
    l.friends = []
    #expect(Studio2InviteRules.faces(l.people).more == 0)
}

@Test func studio2InviteFriendSeesWhoIsIn() {
    var inv = Studio2InviteInvitation(code: "7K2M9Q", author: author, storyTitle: "雨夜的来信", chapters: 4, inside: [author, qiao])
    #expect(inv.phase == .open)
    #expect(inv.people == [.person(author), .person(qiao)])
    inv.joined = true
    #expect(inv.phase == .joined)
    #expect(inv.people == [.person(author), .me, .person(qiao)])
}

@Test func studio2InviteFriendSeesFull() {
    let testers = (1...36).map { Studio2InviteFriend(id: "t\($0)", name: "T\($0)") }
    var inv = Studio2InviteInvitation(code: "7K2M9Q", author: author, storyTitle: "雨夜的来信", chapters: 4, inside: [author] + testers)
    #expect(inv.phase == .full)
    inv = Studio2InviteInvitation(code: "7K2M9Q", author: author, storyTitle: "雨夜的来信", chapters: 4, inside: [author] + testers.dropLast())
    #expect(inv.phase == .open) // 35 testers: one place left
    inv.full = true
    #expect(inv.phase == .full)
    inv.joined = true
    #expect(inv.phase == .joined)
}

@Test func studio2InviteFriendSignedOut() {
    let inv = Studio2InviteInvitation(code: "7K2M9Q", author: author, storyTitle: "雨夜的来信", chapters: 4, inside: [author], signedIn: false)
    #expect(inv.phase == .signedOut)
}

// MARK: start rule

@Test func studio2InviteStartNeedsOneFriend() {
    var l = lobby()
    #expect(!l.canStart)
    l.withdraw()
    #expect(!l.canStart) // withdrawn with nobody in: grey
    l = lobby()
    l.arrive(qiao)
    #expect(l.canStart)
    l.withdraw()
    #expect(l.canStart) // people already in can still play
}

// MARK: an invalid link never reaches the server

@MainActor
private final class Studio2InviteCountingSource: Studio2InviteSource {
    var invitationCalls = 0
    func lobby(draftID: String) async -> Studio2InviteLoad<Studio2InviteLobby> { .notOpen }
    func arrivals(code: String) -> AsyncStream<Studio2InviteFriend> { AsyncStream { $0.finish() } }
    func withdraw(code: String) async -> Bool { false }
    func renew(draftID: String) async -> Studio2InviteRenewal? { nil }
    func start(draftID: String) async -> Bool { false }
    func invitation(code: String) async -> Studio2InviteLoad<Studio2InviteInvitation> {
        invitationCalls += 1
        return .unusable
    }
    func join(code: String) async -> Studio2InviteJoinResult { .unusable }
    func leave(code: String) async -> Bool { false }
}

@MainActor
@Test func studio2InviteInvalidLinkDoesNotCountAsATry() async {
    let source = Studio2InviteCountingSource()
    for bad in ["", "7K2M0Q", "TEAM-7K3Q-9M", "7K2M9"] {
        let model = Studio2InviteJoinModel(code: bad, state: "iv-open", source: source)
        await model.load()
        #expect(model.phase == .unusable)
    }
    #expect(source.invitationCalls == 0)
    let valid = Studio2InviteJoinModel(code: "7k2-m9q", state: "iv-open", source: source)
    await valid.load()
    #expect(source.invitationCalls == 1)
    #expect(valid.phase == .unusable) // the server's one answer for wrong, expired or withdrawn
}

// MARK: a slow refresh never puts an old code back

@MainActor
private final class Studio2InviteSlowSource: Studio2InviteSource {
    var reads = 0
    var code = "7K2M9Q"
    let ends = Date().addingTimeInterval(86_400)
    func lobby(draftID: String) async -> Studio2InviteLoad<Studio2InviteLobby> {
        reads += 1
        let answer = Studio2InviteLobby(storyTitle: "雨夜的来信", version: 4, author: author, code: code, expiresAt: ends, friends: [qiao])
        if reads > 1 { try? await Task.sleep(for: .milliseconds(300)) } // the refresh is slow and answers with what it read
        return .loaded(answer)
    }
    func arrivals(code: String) -> AsyncStream<Studio2InviteFriend> { AsyncStream { $0.finish() } }
    func withdraw(code: String) async -> Bool { true }
    func renew(draftID: String) async -> Studio2InviteRenewal? {
        code = "4XT8PN"
        return Studio2InviteRenewal(code: code, expiresAt: ends.addingTimeInterval(60))
    }
    func start(draftID: String) async -> Bool { false }
    func invitation(code: String) async -> Studio2InviteLoad<Studio2InviteInvitation> { .notOpen }
    func join(code: String) async -> Studio2InviteJoinResult { .notOpen }
    func leave(code: String) async -> Bool { false }
}

@MainActor
@Test func studio2InviteSlowRefreshDoesNotUndoANewCode() async {
    let source = Studio2InviteSlowSource()
    let model = Studio2InviteModel(draftID: "d1", state: "iv-one", source: source)
    await model.load()
    #expect(model.lobby?.code == "7K2M9Q")
    let refresh = Task { await model.refresh() } // reads 7K2M9Q, answers late
    try? await Task.sleep(for: .milliseconds(50))
    await model.withdraw()
    await model.renew() // 换一个新码 while the read is on its way
    #expect(model.lobby?.code == "4XT8PN")
    await refresh.value
    #expect(model.lobby?.code == "4XT8PN") // the older answer is dropped
    #expect(model.lobby?.withdrawn == false)
    model.stop()
}

// MARK: the real build shows nothing made up

@MainActor
@Test func studio2InviteLiveSourceIsNotOpen() async {
    let live = Studio2InviteLive()
    if case .notOpen = await live.lobby(draftID: "d1") {} else { Issue.record("lobby should be not open") }
    if case .notOpen = await live.invitation(code: "7K2M9Q") {} else { Issue.record("invitation should be not open") }
    #expect(await live.renew(draftID: "d1") == nil)
    #expect(await live.join(code: "7K2M9Q") != .joined)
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
@Test func studio2InviteSampleExtendWithdrawAndRenew() async {
    let model = Studio2InviteModel(draftID: "d1", state: "iv-soon", source: Studio2InviteSample(state: "iv-soon"))
    await model.load()
    #expect(model.phase == .ready)
    let before = model.lobby?.expiresAt ?? .distantPast
    await model.renew() // live: 延长
    #expect(model.lobby?.code == "7K2M9Q")
    #expect((model.lobby?.expiresAt ?? .distantPast) > before)
    model.flipped = true
    await model.withdraw()
    #expect(model.lobby?.withdrawn == true)
    #expect(model.flipped == false)
    #expect(model.lobby?.friends.count == 1)
    await model.renew() // withdrawn: 换一个新码
    #expect(model.lobby?.withdrawn == false)
    #expect(model.lobby.map { Studio2InviteCode.isValid($0.code) && $0.code != "7K2M9Q" } == true)
    model.stop()
}

@MainActor
@Test func studio2InviteSampleRunOutCodeGetsANewOne() async {
    let model = Studio2InviteModel(draftID: "d1", state: "iv-expired", source: Studio2InviteSample(state: "iv-expired"))
    await model.load()
    #expect(model.phase == .ready)
    #expect(model.isExpired)
    #expect(model.isDead)
    #expect(model.flipped == false)
    #expect(model.lobby?.canStart == true)
    await model.renew() // 换一个新码
    #expect(!model.isDead)
    #expect(model.lobby.map { Studio2InviteCode.isValid($0.code) && $0.code != "7K2M9Q" } == true)
    let code = model.lobby?.code
    await model.renew() // now live again: 延长 keeps the code
    #expect(model.lobby?.code == code)
    model.stop()
}

@MainActor
@Test func studio2InviteSampleUnusableAndBlocked() async {
    let unusable = Studio2InviteJoinModel(code: "7K2M9Q", state: "iv-unusable", source: Studio2InviteSample(state: "iv-unusable"))
    await unusable.load()
    #expect(unusable.phase == .unusable)
    let blocked = Studio2InviteJoinModel(code: "7K2M9Q", state: "iv-blocked", source: Studio2InviteSample(state: "iv-blocked"))
    await blocked.load()
    #expect(blocked.phase == .blocked)
    #expect(Studio2InviteRules.wrongTries == 5 && Studio2InviteRules.blockMinutes == 15)
}
#endif
