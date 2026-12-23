import Foundation
import Testing
@testable import L15Account

// The groups' entrance (`accountRise`) and the CheinHost state settings@howto, which opens 城瘾玩法 by itself.

@Test func reduceMotionShowsGroupsAtOnce() {
    #expect(AccountRiseTiming.startsShown(reduceMotion: true))
    #expect(!AccountRiseTiming.startsShown(reduceMotion: false))
}

@Test func riseStaggerStaysWithinTenGroups() {
    #expect(AccountRiseTiming.delay(-1) == 0)
    #expect(AccountRiseTiming.delay(0) == 0)
    #expect(AccountRiseTiming.delay(AccountRiseTiming.lastStep) == AccountRiseTiming.delay(40))
    #expect(AccountRiseTiming.settled > AccountRiseTiming.delay(AccountRiseTiming.lastStep))
}

@Test func howtoStateOpensItsSheetAfterTheEntrance() throws {
    let wait = try #require(L15SettingsHostSheet.howtoWait(state: "howto"))
    #expect(wait > AccountRiseTiming.settled)
    #expect(L15SettingsHostSheet.howtoWait(state: "normal") == nil)
    #expect(L15SettingsHostSheet.howtoWait(state: "widget-howto") == nil)
}

@Test func passwordStatesScrollToTheRowAfterTheEntrance() throws {
    #if DEBUG
    let set = try #require(L15SettingsHostSheet.passwordRowWait(state: "password-set"))
    let unset = try #require(L15SettingsHostSheet.passwordRowWait(state: "password-unset"))
    #expect(set == L15SettingsHostSheet.howtoWait(state: "howto"))
    #expect(unset == set)
    #endif
    #expect(L15SettingsHostSheet.passwordRowWait(state: "normal") == nil)
    #expect(L15SettingsHostSheet.passwordRowWait(state: "howto") == nil)
    #expect(L15SettingsHostSheet.passwordRow == "settings.loginPassword")
}
