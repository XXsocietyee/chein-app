import Testing
import CheinDesign
import CheinRoute
@testable import L08Clubs

@Test func aLiveClubIsSharedByItsServerId() {
    let request = L08SendToChat.request(clubID: "731", club: L08Data.bund, picture: "club_apply_hero.jpg", lang: .zh)
    #expect(request?.kind == .club)
    #expect(request?.id == "731")
    #expect(request?.title == L08Data.bund.name.zh)
    #expect(request?.line.contains("位成员") == true)
}

@Test func aSampleClubIsNeverSent() {
    #expect(L08SendToChat.request(clubID: "bund", club: L08Data.bund, picture: nil, lang: .zh) == nil)
}

@MainActor @Test func theNextShareForgetsTheClub() {
    let session = L08Session()
    session.showShare(nil, friend: L08SendToChat.request(clubID: "731", club: L08Data.bund, picture: nil, lang: .zh))
    #expect(session.shareFriend != nil)
    session.showShare()
    #expect(session.shareFriend == nil)
}
