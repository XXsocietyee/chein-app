import CheinRoute
import Testing
@testable import L01Frame

/// roam@signed-out (`xcx-roam-root.js` `intro` / `passport('signed-out')`): 漫游护照 is selected, and every tile of the
/// guest passport opens 登录.
@Test func signedOutSelectsThePassportTab() {
    #expect(L01RoamIntroStates.passportTab.contains("signed-out"))
    #expect(!L01RoamIntroStates.startTab.contains("signed-out"))
}

@MainActor @Test func guestTilesOpenSignIn() {
    for tile in L01Fixtures.passportTiles {
        #expect(RoamPassportPane.tilePage(tile.page, guest: true) == "login")
        #expect(RoamPassportPane.tilePage(tile.page, guest: false) == tile.page)
    }
}

/// 漫游 after a read without 附近活动: the band keeps the events it shows, and never keeps an error or a skeleton.
@MainActor @Test func theBandKeepsItsEventsWhenTheyWereNotRead() {
    let event = L01LiveActivity(id: "1", title: "夜行", startDate: "", place: "", distanceMeters: nil, coverURL: nil)
    let shown: CheinLoad<L01LiveRoam> = .loaded(L01LiveRoam(tickets: [], activities: [event]))
    let bare: CheinLoad<L01LiveRoam> = .loaded(L01LiveRoam(tickets: [], activities: [], teams: 1))
    let unread: CheinLoad<L01LiveRoam> = .loaded(L01LiveRoam(tickets: [], activities: [], teams: 1, nearbyRead: false))
    #expect(RoamPage.keepsShown(shown, after: unread))
    #expect(RoamPage.keepsShown(shown, after: .failed(message: "")))
    #expect(!RoamPage.keepsShown(shown, after: bare))
    #expect(!RoamPage.keepsShown(bare, after: unread))
    #expect(!RoamPage.keepsShown(.loading, after: .failed(message: "")))
}
