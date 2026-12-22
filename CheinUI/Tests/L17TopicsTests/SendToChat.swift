import Testing
import CheinRoute
@testable import L17Topics

@Test func aLiveThemeIsSharedByItsServerId() {
    let request = L17SendToChat.request(serverID: 990101, title: "老建筑年份线索", line: "上海 · 城市定向 · 3 章", picture: nil)
    #expect(request?.kind == .theme)
    #expect(request?.id == "990101")
    #expect(request?.opensForFriend == true)
    #expect(L17SendToChat.request(serverID: 0, title: "老建筑年份线索", line: "", picture: nil) == nil)
    #expect(L17SendToChat.request(serverID: 990101, title: "", line: "", picture: nil) == nil)
}

@Test func onlyTheThemesOwnShareCarriesAFriendItem() {
    #expect(L17Presented.share("海报") == .share("海报", friend: nil))
    #expect(L17Presented.share("海报").id == "share")
}

/// The page presents its own share, so the friend picker can follow over the same page, also inside a cover.
@MainActor @Test func aThemePagePresentsItsOwnShare() {
    let request = L17SendToChat.request(serverID: 990101, title: "老建筑年份线索", line: "", picture: nil)
    var session = L17Session(pageState: "normal")
    session.stage.engage()
    session.present(.share("老建筑年份线索", friend: request))
    #expect(session.stage.pageShare == L17PageShare(text: "老建筑年份线索", friend: request))
    session.dismissSheet()
    #expect(session.stage.pageShare == nil)
    session.present(.buy)
    #expect(session.stage.pageShare == nil)
    session.present(.share("海报"))
    #expect(session.stage.pageShare == nil)
}
