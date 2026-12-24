import CheinRoute
import Testing
@testable import L20Play

// lane-back-1224: inside a stack every native L20 page opens the next one as a real push.

@Test func nativePagesPushInsideAStack() {
    #expect(L20Play.pushesInStack(inStack: true, entry: nil))
    // Outside a stack (previews) the pages still swap in place.
    #expect(!L20Play.pushesInStack(inStack: false, entry: nil))
    // A borrowed page (another screen shown for this id) keeps its own back.
    #expect(!L20Play.pushesInStack(inStack: true, entry: "ticket-wallet"))
}

@Test func reachedFromTheFramePlayHubAndStationRevealPush() {
    for page in ["play-hub", "station-reveal"] {
        let session = L20Session(pageID: page, state: "normal")
        session.framed = true
        var left = 0
        session.leave = { left += 1 }
        session.open("play-recap", state: "normal", params: ["i": "0"])
        // Nothing swapped in place: the system back pops the pushed page, the first page leaves through the stack.
        #expect(session.pageID == page)
        #expect(session.pushed?.pageID == "play-recap")
        #expect(!session.canGoBack)
        session.back()
        #expect(left == 1)
    }
}

@Test func pushedPagesShareThePlayRecords() {
    let hub = L20Session(pageID: "play-hub", state: "normal")
    let run = L20Session(pageID: "fe-play", state: "pack", log: hub.log)
    run.playStart("explore", title: "老城", page: "fe-play")
    #expect(hub.playRun?.mode == "explore")
    let record = run.playFinish("explore", title: "老城", km: "1.2", line: "", stats: [], stamps: nil, seals: nil)
    let recap = L20Session(pageID: "play-recap", state: "normal", log: run.log)
    #expect(recap.playRecap(for: "normal").title == record.title)
    #expect(hub.playHistory.count == run.playHistory.count)
    #expect(hub.playRun == nil)
    // A new chain starts with its own records.
    #expect(L20Session(pageID: "play-hub", state: "normal").log !== hub.log)
}

@Test func anOverlayHoldsTheEdgeSwipe() {
    #expect(L20Play.blocksSwipe(dialog: true, seal: false, hero: false))
    #expect(L20Play.blocksSwipe(dialog: false, seal: true, hero: false))
    #expect(L20Play.blocksSwipe(dialog: false, seal: false, hero: true))
    #expect(!L20Play.blocksSwipe(dialog: false, seal: false, hero: false))
}

// ui-1 on #1102: one header row on a push. The title and the tool go into the system bar beside its back.
@Test func aPushedPageHasOneHeaderRow() {
    // PlayScreen pages (play-hub, play-recap): system title and tool, as the kit's frame.
    #expect(L20Header.screen(kitFrame: false, systemBar: true, clear: false) == .systemBar)
    // A picture page keeps its picture up to the top edge under a clear bar.
    #expect(L20Header.screen(kitFrame: false, systemBar: true, clear: true) == .clearSystemBar)
    // At the bottom of a stack and in previews outside one: unchanged.
    #expect(L20Header.screen(kitFrame: false, systemBar: false, clear: false) == .drawn)
    #expect(L20Header.screen(kitFrame: false, systemBar: false, clear: true) == .drawnClear)
    // The kit's frame is unchanged.
    #expect(L20Header.screen(kitFrame: true, systemBar: false, clear: false) == .systemBar)
}

@Test func stationRevealPushedHasOnlyTheSystemBar() {
    // station-reveal draws `PlayNav(title: nil)` above its own large title (Reveal.swift).
    for state in ["normal", "review", "f-empty"] {
        let session = L20Session(pageID: "station-reveal", state: state)
        #expect(session.state == state)
        #expect(L20Header.nav(systemBar: true, glass: false) == .systemBar)
    }
    // Not pushed: its drawn row stays.
    #expect(L20Header.nav(systemBar: false, glass: false) == .drawn)
    // The glass rows over a picture (fe-play, the camera pages) keep a clear bar on a push.
    #expect(L20Header.nav(systemBar: true, glass: true) == .clearSystemBar)
}
