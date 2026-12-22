import Foundation
import Testing
import CheinRoute
import L06Messages
@testable import CheinApp

@MainActor @Test func theAppRootHandsTheRequestToThePickerUnchanged() {
    let request = CheinSendToChatRequest(kind: .club, id: "731", title: "外滩夜行俱乐部", line: "上海", picture: "https://img.example/c.jpg",
                                         link: "https://share.example/c/731")
    let item = U3SendToChatAppHost.item(request)
    #expect(item == U3SendToChatItem(kind: .club, id: "731", title: "外滩夜行俱乐部", line: "上海",
                                     picture: .remote(URL(string: "https://img.example/c.jpg")!), link: "https://share.example/c/731"))
}
