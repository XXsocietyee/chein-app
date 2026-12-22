import Testing
import CheinDesign
import CheinRoute
@testable import L08Clubs

// u3 · 12-22 connect: what `club-detail` hands to 发给朋友.

@Test func clubRequestKindIDTitleLink() throws {
    let request = try #require(L08SendToChat.request(clubID: "4021", club: L08Data.bund, picture: "club_apply_hero.jpg", lang: .zh))
    #expect(request.kind == .club)
    #expect(request.id == "4021")
    #expect(request.title == "外滩夜行俱乐部")
    #expect(request.line == "上海 · 兴趣社群 · 26 位成员")
    #expect(request.picture == "club_apply_hero.jpg")
    #expect(request.link == L08SendToChat.link(clubID: "4021"))
}

@Test func clubRequestEnglish() throws {
    let request = try #require(L08SendToChat.request(clubID: "4021", club: L08Data.bund, picture: nil, lang: .en))
    #expect(request.title == "Bund Night Walk Club")
    #expect(request.line == "Shanghai · Interest group · 26 members")
}

@Test func fixtureClubIDNeverLeaves() {
    #expect(L08SendToChat.request(clubID: "c1", club: L08Data.bund, picture: nil, lang: .zh) == nil)
    #expect(L08SendToChat.request(clubID: "0", club: L08Data.bund, picture: nil, lang: .zh) == nil)
    #expect(L08SendToChat.link(clubID: "c1") == nil)
}
