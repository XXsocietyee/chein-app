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
