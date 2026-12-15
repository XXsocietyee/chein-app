import CoreGraphics
import Testing
@testable import L01Frame

enum L01FrameContract {
    static let ids = [
        "home",
        "roam",
        "clubs",
        "post-feed",
        "template",
        "me",
        "channel",
        "login",
        "onb-hero",
        "onb-location",
        "onb-stamp",
        "onb-account",
        "impact-month",
        "impact-memory",
        "safety-share",
        "privacy-nearby",
        "widgets-gallery"
    ]
}

@Test func listsEveryAssignedPageInOrder() {
    #expect(L01Frame.pages.map(\.id) == L01FrameContract.ids)
}

@Test func everyPageDeclaresStates() {
    #expect(L01Frame.pages.count == L01FrameContract.ids.count)
    for page in L01Frame.pages {
        #expect(page.states.isEmpty == false)
        #expect(page.title.isEmpty == false)
    }
}

@MainActor @Test func postDockFollowsScrollDirectionAndResetsOnTabSwitch() {
    let session = L01Session()
    session.boot(page: "post-feed", state: "normal")
    session.updateScroll(-60)
    #expect(!session.plusVisible)
    session.updateScroll(-80)
    #expect(session.plusVisible && session.hidesDock)
    session.updateScroll(-77)
    #expect(session.plusVisible)
    session.updateScroll(-68)
    #expect(!session.plusVisible)
    session.updateScroll(-100)
    session.open("home")
    #expect(!session.plusVisible)
    session.open("post-feed")
    #expect(!session.hidesDock)
}

@MainActor @Test func slowPostScrollAccumulatesWithoutFlickering() {
    let session = L01Session()
    session.boot(page: "post-feed", state: "normal")
    for offset in 1...120 { session.updateScroll(-CGFloat(offset)) }
    #expect(session.plusVisible && session.hidesDock)
    session.updateScroll(-115)
    #expect(session.plusVisible)
    session.updateScroll(-112)
    #expect(!session.plusVisible)
}

@MainActor @Test func postShortcutsCarryThePrototypeParameters() {
    let parameters = [[:], ["photo": "1"], ["poll": "1"]]
    for (index, params) in parameters.enumerated() {
        let session = L01Session()
        session.boot(page: "post-feed", state: "normal")
        let actions = session.fabMenu().items
        #expect(actions.count == 3)
        guard actions.indices.contains(index) else { return }
        actions[index].action()
        #expect(session.stack == ["post-compose"])
        #expect(session.params["post-compose"] == params)
    }
}

@MainActor @Test func loginOnlyResumesAfterVerifiedSuccessWhilePresented() {
    let session = L01Session()
    session.boot(page: "home", state: "normal")
    session.stack = ["ticket-wallet", "login"]
    session.finishLogin(authenticated: false)
    #expect(session.stack == ["ticket-wallet", "login"])
    session.finishLogin(authenticated: true)
    #expect(session.stack == ["ticket-wallet"])
    session.finishLogin(authenticated: true)
    #expect(session.stack == ["ticket-wallet"])
    session.stack = ["login"]
    session.finishLogin(authenticated: true)
    #expect(session.stack.isEmpty && session.rootID == "me")
}
