import Foundation
import Testing
import CheinDesign
@testable import L06Messages

// u3 · 12-22 connect: the pencil in 消息 opens 新消息 as a sheet; the chosen chat opens only after it is gone.

private let person = U3ImNewPerson(id: "31", name: CheinCopy(zh: "阿柚", en: "Ayou"), detail: CheinCopy(zh: "", en: ""),
                                   letter: "柚", conversation: 77)

@MainActor @Test func sheetOpensTheChatOnlyAfterItIsGone() {
    let session = L06Session(pageID: "im-list", state: "normal")
    var pending: (() -> Void)?
    var presented = true
    let actions = U3ImNewActions.live(session: session, rootTab: nil) { step in
        pending = step
        presented = false
    }
    // The sheet's pick: ✕ first, then the chat.
    actions.close()
    actions.openChat(person)
    #expect(presented == false)
    #expect(session.stack.count == 1)   // nothing pushed while the sheet is still on screen
    pending?()                           // onDismiss
    #expect(session.stack.count == 2)
    #expect(session.stack.last?.pageID == "im-chat")
    #expect(session.stack.last?.params["conversation"] == "77")
}

@MainActor @Test func closeAloneOpensNothing() {
    let session = L06Session(pageID: "im-list", state: "normal")
    var pending: (() -> Void)?
    let actions = U3ImNewActions.live(session: session, rootTab: nil) { step in pending = step }
    actions.close()
    pending?()
    #expect(session.stack.count == 1)
}

@MainActor @Test func routePageGoesBackOnceThenOpensTheChat() {
    let session = L06Session(pageID: "im-list", state: "normal")
    session.go("im-new")
    let leaving = U3ImNewLeave()
    let actions = U3ImNewActions.live(session: session, rootTab: nil, leavesForScan: false) { step in
        leaving.leave(session, then: step)
    }
    actions.close()
    actions.openChat(person)
    #expect(session.stack.map(\.pageID) == ["im-list", "im-chat"])
}
