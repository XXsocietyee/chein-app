import Testing
@testable import L15Account

// profile-edit: a nickname the server refuses is called taken only when it is.

@Test func onlyATakenMessageSaysTaken() {
    #expect(ProfileKitForm.isTaken("该昵称已被占用"))
    #expect(ProfileKitForm.isTaken("昵称已存在"))
    #expect(ProfileKitForm.isTaken("Nickname is already taken"))
    #expect(!ProfileKitForm.isTaken("昵称包含违规内容"))
    #expect(!ProfileKitForm.isTaken("Nickname not allowed"))
    #expect(!ProfileKitForm.isTaken(nil))
}

@Test func aRefusedNameKeepsTheServersReason() {
    #expect(L15ALive.copy(.nameRefused(taken: false, message: "昵称包含违规内容")).zh == "昵称包含违规内容")
    #expect(L15ALive.copy(.nameRefused(taken: false, message: nil)).zh == "昵称不符合规则")
    #expect(L15ALive.copy(.nameRefused(taken: true, message: nil)).zh == "这个昵称已被占用，换一个试试")
}

@Test func theEnglishPageNeverShowsTheChineseReason() {
    #expect(L15ALive.copy(.nameRefused(taken: false, message: "昵称包含违规内容")).en == "This nickname doesn't meet the rules.")
    #expect(L15ALive.copy(.rejected(message: "昵称包含违规内容")).en == "Not accepted. Check and try again")
    #expect(L15ALive.copy(.rejected(message: "Too long")).en == "Too long")
    #expect(L15ALive.copy(.rejected(message: "")).en == "Not accepted. Check and try again")
}
