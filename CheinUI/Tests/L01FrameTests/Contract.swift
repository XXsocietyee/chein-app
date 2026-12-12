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
