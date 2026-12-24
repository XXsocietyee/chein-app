import Testing
import CheinDesign
@testable import L08Clubs

private func post(authorID: Int?, mine: Bool = false) -> L08Post {
    L08Post(
        id: "9", author: CheinCopy(zh: "阿柚", en: "Ayou"), when: CheinCopy(zh: "刚刚", en: "Just now"), mine: mine,
        text: CheinCopy(zh: "你好", en: "Hi"), bodyOverride: nil, likes: 0, liked: false, comments: [],
        notice: false, edited: false, pinned: false, symbol: "text.bubble", showsImage: false, authorID: authorID
    )
}

/// QA-257: a live club post's avatar opens the author's member 主页, the same page as the name.
@Test func liveClubPostAuthorOpensTheMemberProfileById() {
    #expect(L08PostAuthor.memberID(of: post(authorID: 31), live: true) == "31")
    #expect(L08PostAuthor.memberID(of: post(authorID: nil), live: true) == nil)
    #expect(L08PostAuthor.memberID(of: post(authorID: 0), live: true) == nil)
    #expect(L08PostAuthor.memberID(of: post(authorID: 31), live: false) == nil)
}

/// The sample-only follow badge no longer sits over a live post's avatar.
@Test func followBadgeNeverCoversALivePostAvatar() {
    #expect(!L08PostAuthor.showsFollowBadge(post(authorID: 31), live: true))
    #expect(L08PostAuthor.showsFollowBadge(post(authorID: nil), live: false))
    #expect(!L08PostAuthor.showsFollowBadge(post(authorID: nil, mine: true), live: false))
}

/// Club detail's ⋯: every member who doesn't own the club, a signed-in non-member, never a signed-out guest.
@Test func clubMoreMenuIsNotForSignedOutGuests() {
    for state in ["guest", "guest-review", "pending", "rejected"] {
        #expect(!L08Role(state: state).showsMore(signedIn: false))
        #expect(L08Role(state: state).showsMore(signedIn: true))
    }
    for state in ["normal", "member-nopost", "admin"] {
        #expect(L08Role(state: state).showsMore(signedIn: false))
        #expect(L08Role(state: state).showsMore(signedIn: true))
    }
    #expect(!L08Role(state: "owner").showsMore(signedIn: true))
}
