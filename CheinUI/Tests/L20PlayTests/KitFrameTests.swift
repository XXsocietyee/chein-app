import CheinRoute
import Testing
@testable import L20Play

// The kit's frame for the L20 pages a live player sees (PAGE-STANDARD.md D, round two of #939).

@Test func kitFrameOnlyForLivePagesInTheAppStack() {
    for page in ["poi-challenge", "play-circle", "studio2-test"] {
        #expect(L20Play.usesKitFrame(page, hosted: true, inStack: true))
        // Previews and the review host keep the lane's own frame.
        #expect(!L20Play.usesKitFrame(page, hosted: false, inStack: true))
        #expect(!L20Play.usesKitFrame(page, hosted: true, inStack: false))
    }
    for page in ["play-kit", "play-hub", "fe-play", "free-explore", "station-reveal"] {
        #expect(!L20Play.usesKitFrame(page, hosted: true, inStack: true))
    }
}

@Test func framedSessionPushesAndLeavesThroughThePresenter() {
    let session = L20Session(pageID: "studio2-test", state: "gate")
    session.framed = true
    var left = 0
    session.leave = { left += 1 }
    session.open("play-circle", state: "normal", params: ["topicId": "7"])
    // A real push: the page under it stays as it was, nothing is swapped in place.
    #expect(session.pageID == "studio2-test")
    #expect(session.pushed?.pageID == "play-circle")
    #expect(session.pushed?.params == ["topicId": "7"])
    #expect(!session.canGoBack)
    session.back()
    #expect(left == 1)
}

@Test func unframedSessionStillSwapsInPlace() {
    let session = L20Session(pageID: "play-hub", state: "normal")
    session.open("fe-play", state: "pack")
    #expect(session.pageID == "fe-play")
    #expect(session.pushed == nil)
    #expect(session.canGoBack)
    session.back()
    #expect(session.pageID == "play-hub")
}

@Test func testReportHandsTheChapterToItsEditorOnce() {
    Studio2TestReturn.set(draftID: "d1", chapterID: "c4")
    #expect(Studio2TestReturn.take(draftID: "d1") == "c4")
    #expect(Studio2TestReturn.take(draftID: "d1") == nil)
    // Another draft's editor never takes it, and the value is gone after.
    Studio2TestReturn.set(draftID: "d1", chapterID: "c2")
    #expect(Studio2TestReturn.take(draftID: "d2") == nil)
    #expect(Studio2TestReturn.take(draftID: "d1") == nil)
    Studio2TestReturn.set(draftID: "d1", chapterID: "c2")
    Studio2TestReturn.clear()
    #expect(Studio2TestReturn.take(draftID: "d1") == nil)
}
