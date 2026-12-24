import Testing
@testable import L18Publish

// 归属俱乐部 in the topic editor: no 去创建俱乐部 where creating is closed; a failed check is not closed.
@Test func clubCreateEntryForClosedAllowedAndAFailedCheck() {
    #expect(L18ClubEntry.offersCreate(.closed) == false)
    #expect(L18ClubEntry.offersCreate(.allowed) == true)
    #expect(L18ClubEntry.offersCreate(.unknown) == true)
    #expect(L18ClubEntry.offersCreate(nil) == false)
}

@Test func clubRowGoesOnlyWhenItOffersNothingAndPublishingNeedsNoClub() {
    let none: [L18PublishOption] = []
    let one: [L18PublishOption] = [L18PublishOption(id: 5, name: "外滩夜行俱乐部")]
    // A Chinese route without a club, creating closed: no row.
    #expect(L18ClubEntry.showsRow(.closed, owned: none, pass: false) == false)
    // A pass route (every US route) needs a club: the row stays.
    #expect(L18ClubEntry.showsRow(.closed, owned: none, pass: true) == true)
    // An owned club, creating allowed, a failed check, or clubs not read yet: the row stays.
    #expect(L18ClubEntry.showsRow(.closed, owned: one, pass: false) == true)
    #expect(L18ClubEntry.showsRow(.allowed, owned: none, pass: false) == true)
    #expect(L18ClubEntry.showsRow(.unknown, owned: none, pass: false) == true)
    #expect(L18ClubEntry.showsRow(.closed, owned: nil, pass: false) == true)
}
