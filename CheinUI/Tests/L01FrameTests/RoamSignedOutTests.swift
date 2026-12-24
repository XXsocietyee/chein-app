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
