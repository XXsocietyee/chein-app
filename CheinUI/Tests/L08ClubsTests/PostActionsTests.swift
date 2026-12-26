import Testing
import CheinDesign
@testable import L08Clubs

private func livePost(id: String = "7", likes: Int = 3, liked: Bool = false, reposted: Bool = false, reposts: Int = 2,
                      follows: Bool? = false, member: Int? = 31, author: Int? = 31) -> L08Post {
    L08LiveMap.post(L08LivePost(id: id, author: "阿柚", when: "", text: "hi", imageURL: "", likes: likes, liked: liked,
                                pinned: false, edited: false, notice: false, authorID: author, reposted: reposted,
                                reposts: reposts, followsAuthor: follows, followMemberID: member))
}

private let allOpen = L08PostActionsOpen(like: true, repost: true, follow: true)

/// Live controls are hidden (not dead) when the build cannot send them; samples always show them.
@Test func postActionsHiddenWhenTheWriteIsClosed() {
    #expect(!L08PostActRules.likeShown(live: true, open: .closed))
    #expect(!L08PostActRules.repostShown(live: true, open: .closed))
    #expect(L08PostActRules.likeShown(live: false, open: .closed))
    #expect(L08PostActRules.repostShown(live: false, open: .closed))
    #expect(L08PostActRules.likeShown(live: true, open: allOpen))
    #expect(!L08PostActRules.quoteShown(live: true))
    #expect(!L08PostActRules.followShown(livePost(), open: .closed, viewerID: "5", followed: []))
}

/// A second tap waits: one like / repost at a time, one follow per author.
@Test func postActionsSendOneWriteAtATime() {
    var state = L08PostActsState()
    let first: Bool = state.begin(.like(true), postID: "7")
    let again: Bool = state.begin(.like(true), postID: "7")
    let other: Bool = state.begin(.repost(true), postID: "8")
    #expect(first && !again && !other)
    #expect(state.busy(.like(false), postID: "7"))
    let follow: Bool = state.begin(.follow(31), postID: "7")
    let followAgain: Bool = state.begin(.follow(31), postID: "9")
    #expect(follow && !followAgain)
    state.end(.like(true), postID: "7", result: .unknown(message: nil))
    #expect(!state.busy(.like(true), postID: "7"))
    let next: Bool = state.begin(.repost(true), postID: "8")
    #expect(next)
}

/// The rows change only after `.done`; a refusal, a lost answer or a guest leave them as they were.
@Test func postActionsApplyOnlyAfterTheServerAnswer() {
    let rows: [L08Post] = [livePost()]
    for result in [L08WriteResult.rejected(message: "x"), .notSent(message: nil), .unknown(message: nil), .signedOut] {
        let same: [L08Post] = L08PostActRules.applying(result, .like(true), postID: "7", to: rows)
        #expect(same[0].liked == false && same[0].likes == 3)
    }
    let liked: [L08Post] = L08PostActRules.applying(.done, .like(true), postID: "7", to: rows)
    #expect(liked[0].liked && liked[0].likes == 4)
    // The server was already at the target: `.done`, and the count does not move twice.
    let again: [L08Post] = L08PostActRules.applying(.done, .like(true), postID: "7", to: liked)
    #expect(again[0].likes == 4)
    let unliked: [L08Post] = L08PostActRules.applying(.done, .like(false), postID: "7", to: liked)
    #expect(!unliked[0].liked && unliked[0].likes == 3)
}

@Test func repostAndUndoUseTheServerCount() {
    let rows: [L08Post] = [livePost(reposts: 2)]
    #expect(L08PostActRules.repostCount(rows[0], sample: ["7"]) == 2)
    let on: [L08Post] = L08PostActRules.applying(.done, .repost(true), postID: "7", to: rows)
    #expect(L08PostActRules.reposted(on[0], sample: []) && L08PostActRules.repostCount(on[0], sample: []) == 3)
    let off: [L08Post] = L08PostActRules.applying(.done, .repost(false), postID: "7", to: on)
    #expect(!L08PostActRules.reposted(off[0], sample: []) && L08PostActRules.repostCount(off[0], sample: []) == 2)
}

/// + only when the read says the viewer does not follow, never on the viewer's own post; ✓ stays after a follow,
/// on every post by that author.
@Test func followBadgeRules() {
    #expect(L08PostActRules.followShown(livePost(), open: allOpen, viewerID: "5", followed: []))
    #expect(!L08PostActRules.followShown(livePost(), open: allOpen, viewerID: "31", followed: []))
    #expect(!L08PostActRules.followShown(livePost(follows: true), open: allOpen, viewerID: "5", followed: []))
    #expect(!L08PostActRules.followShown(livePost(follows: nil), open: allOpen, viewerID: "5", followed: []))
    #expect(!L08PostActRules.followShown(livePost(member: nil, author: nil), open: allOpen, viewerID: "5", followed: []))
    let rows: [L08Post] = [livePost(id: "1"), livePost(id: "2"), livePost(id: "3", member: 40, author: 40)]
    let after: [L08Post] = L08PostActRules.applying(.done, .follow(31), postID: "1", to: rows)
    #expect(after[0].acts?.followsAuthor == true && after[1].acts?.followsAuthor == true)
    #expect(after[2].acts?.followsAuthor == false)
    #expect(L08PostActRules.followShown(after[1], open: allOpen, viewerID: "5", followed: [31]))
}

/// Our own short texts: never the server's message; a guest is offered sign-in; a lost answer re-reads.
@Test func postActionNotices() {
    #expect(L08PostActRules.notice(.rejected(message: "server text"), .like(true)) == .say(L08PostActCopy.refused))
    #expect(L08PostActRules.notice(.notSent(message: "server text"), .repost(true)) == .say(L08PostActCopy.notSent))
    #expect(L08PostActRules.notice(.signedOut, .follow(3)) == .signIn)
    #expect(L08PostActRules.notice(.unknown(message: nil), .repost(false)) == .unconfirmed(L08PostActCopy.unconfirmed))
    #expect(L08PostActRules.notice(.done, .like(true)) == .none)
    #expect(L08PostActRules.notice(.done, .repost(false)) == .say(L08PostActCopy.repostUndone))
}

/// An answer that comes back under another account or club is dropped.
@Test func postActionScopeChangesWithTheAccount() {
    #expect(L08PostActScope(clubID: "4", viewer: "5") == L08PostActScope(clubID: "4", viewer: "5"))
    #expect(L08PostActScope(clubID: "4", viewer: "5") != L08PostActScope(clubID: "4", viewer: "6"))
    #expect(L08PostActScope(clubID: "4", viewer: "5") != L08PostActScope(clubID: "4", viewer: nil))
    #expect(L08PostActScope(clubID: "4", viewer: "5") != L08PostActScope(clubID: "9", viewer: "5"))
}
