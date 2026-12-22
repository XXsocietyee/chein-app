import Foundation
import Testing
@testable import L06Messages

private func photo(_ address: String) -> U3ChatPhotosItem {
    U3ChatPhotosItem(id: "p-1", messageID: "m-1", senderID: "7", senderName: "阿柚", isMine: false,
                     picture: .remote(url: URL(string: address)!, thumbnail: nil), sentAt: Date(timeIntervalSince1970: 0))
}

/// 12-22: 发给朋友 from the share sheets.
@Test func aThemeGoesAsTextWhenTheChatTakesNoCard() {
    let theme = U3SendToChatItem(kind: .theme, id: "42", title: "老建筑年份线索", link: "https://share.example/t/42")
    #expect(U3SendToChatPayload.make(for: theme, cards: .routeOnly) == .route(topicID: "42"))
    #expect(U3SendToChatPayload.make(for: theme, cards: U3SendToChatCards(route: false)) == .text("老建筑年份线索\nhttps://share.example/t/42"))
}

@Test func aChatPictureBecomesAPickerItemOnlyWhenItCanBeShown() {
    let shown = U3ChatPhotosCapability.sendItem(photo("https://img.example/a.jpg"), title: "照片")
    #expect(shown?.kind == .photo)
    #expect(shown?.picture == .remote(URL(string: "https://img.example/a.jpg")!))
    #expect(U3ChatPhotosCapability.sendItem(photo("http://img.example/a.jpg"), title: "照片") == nil)
}
