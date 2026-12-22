import Testing
@testable import CheinRoute

@Test func anEventOrClubNeedsALinkBeforeAFriendCanOpenIt() {
    #expect(CheinSendToChatRequest(kind: .theme, id: "1", title: "主题").opensForFriend)
    #expect(!CheinSendToChatRequest(kind: .event, id: "1", title: "活动").opensForFriend)
    #expect(!CheinSendToChatRequest(kind: .club, id: "1", title: "俱乐部").opensForFriend)
    #expect(CheinSendToChatRequest(kind: .club, id: "1", title: "俱乐部", link: "https://share.example/c/1").opensForFriend)
}

@Test func onlyPlainServerIdsCount() {
    #expect(CheinSendToChatRequest.isServerID("990101"))
    for bad in ["", "0", "012", "-3", "a1", "1234567890123456789"] { #expect(!CheinSendToChatRequest.isServerID(bad)) }
}

@Test func thePickerOpensOnlyAfterTheShareSheetIsGone() {
    let theme = CheinSendToChatRequest(kind: .theme, id: "990101", title: "老建筑年份线索")
    var handover = CheinSendToChatHandover()
    handover.choose(theme)
    #expect(handover.open == nil)
    handover.shareSheetClosed()
    #expect(handover.open == theme)
    #expect(handover.chosen == nil)
}

@Test func closingTheShareSheetWithoutAChoiceOpensNothing() {
    let theme = CheinSendToChatRequest(kind: .theme, id: "990101", title: "老建筑年份线索")
    var handover = CheinSendToChatHandover()
    handover.shareSheetClosed()
    #expect(handover.open == nil)
    // A choice opens the picker once: the next share sheet starts clean.
    handover.choose(theme)
    handover.shareSheetClosed()
    handover.open = nil
    handover.shareSheetClosed()
    #expect(handover.open == nil)
}
