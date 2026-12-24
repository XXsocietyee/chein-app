import Testing
@testable import L01Frame

/// FRAME-STACK-29: `session.stack` stays the truth; the system stack shows it as root + path, and a system pop writes back.

@Test func appFrameRootIsTheTabAndThePathIsTheWholeStack() {
    let stack = ["settings", "legal"]
    #expect(L01FrameStack.root(stack: stack, rootID: "me", hosted: false, hostsRoot: false) == "me")
    #expect(L01FrameStack.path(stack: stack, hosted: false, hostsRoot: false)
        == [L01FrameRoute(index: 0, id: "settings"), L01FrameRoute(index: 1, id: "legal")])
    #expect(L01FrameStack.root(stack: [], rootID: "home", hosted: false, hostsRoot: false) == "home")
    #expect(L01FrameStack.path(stack: [], hosted: false, hostsRoot: false).isEmpty)
}

@Test func hostedFrameRootIsItsFirstPage() {
    let stack = ["impact-month", "login"]
    #expect(L01FrameStack.root(stack: stack, rootID: "home", hosted: true, hostsRoot: false) == "impact-month")
    #expect(L01FrameStack.path(stack: stack, hosted: true, hostsRoot: false) == [L01FrameRoute(index: 1, id: "login")])
    #expect(L01FrameStack.path(stack: ["impact-month"], hosted: true, hostsRoot: false).isEmpty)
}

@Test func hostedRootFrameShowsItsTabUnderTheWholeStack() {
    let stack = ["settings"]
    #expect(L01FrameStack.root(stack: stack, rootID: "me", hosted: true, hostsRoot: true) == "me")
    #expect(L01FrameStack.path(stack: stack, hosted: true, hostsRoot: true) == [L01FrameRoute(index: 0, id: "settings")])
}

@Test func aPageTwiceInTheStackIsTwoRoutes() {
    let path = L01FrameStack.path(stack: ["post-detail", "member", "post-detail"], hosted: false, hostsRoot: false)
    #expect(path.count == 3)
    #expect(path[0] != path[2])
    #expect(Set(path).count == 3)
    // Popping the top copy keeps the lower one.
    #expect(L01FrameStack.popCount(stack: ["post-detail", "member", "post-detail"], hosted: false, hostsRoot: false,
                                   next: Array(path.prefix(2))) == 1)
}

@Test func popCountReadsOnlyAPop() {
    let stack = ["a", "b", "c"]
    let path = L01FrameStack.path(stack: stack, hosted: false, hostsRoot: false)
    #expect(L01FrameStack.popCount(stack: stack, hosted: false, hostsRoot: false, next: Array(path.prefix(2))) == 1)
    #expect(L01FrameStack.popCount(stack: stack, hosted: false, hostsRoot: false, next: Array(path.prefix(1))) == 2)
    #expect(L01FrameStack.popCount(stack: stack, hosted: false, hostsRoot: false, next: []) == 3)
    #expect(L01FrameStack.popCount(stack: stack, hosted: false, hostsRoot: false, next: path) == 0)
    #expect(L01FrameStack.popCount(stack: stack, hosted: false, hostsRoot: false, next: [L01FrameRoute(index: 0, id: "x")]) == 0)
}

@MainActor @Test func systemPopOfOneAndOfTwoPages() {
    let session = L01Session()
    session.boot(page: "me", state: "normal")
    session.open("settings")
    session.open("order-list")
    session.open("checkout")
    session.systemPath(Array(session.stackPath.prefix(2)))
    #expect(session.stack == ["settings", "order-list"])
    session.open("checkout")
    session.systemPath(Array(session.stackPath.prefix(1)))
    #expect(session.stack == ["settings"])
    #expect(!session.cardOrigin)
    session.systemPath([])
    #expect(session.stack.isEmpty && session.rootID == "me" && !session.hidesDock)
}

@MainActor @Test func systemPopNeverLeavesAHostedFramesFirstPage() {
    let session = L01FrameShell.l01Preboot(page: "impact-month", state: "normal", hosted: true)
    session.open("login")
    #expect(session.stackRoot == "impact-month")
    session.systemPath([])
    #expect(session.stack == ["impact-month"])
    session.systemPop(5)
    #expect(session.stack == ["impact-month"])
}

@MainActor @Test func prebootPutsThePageOnThePathBeforeTheFirstFrame() {
    let session = L01FrameShell.l01Preboot(page: "settings", state: "normal", hosted: false)
    #expect(session.stackRoot == "home")
    #expect(session.stackPath == [L01FrameRoute(index: 0, id: "settings")])
    let tab = L01FrameShell.l01Preboot(page: "roam", state: "normal", hosted: false)
    #expect(tab.stackRoot == "roam" && tab.stackPath.isEmpty)
}

/// The bar belongs to the tab page's layer: a push covers it, the tab page itself keeps it.
@MainActor @Test func theRootLayerKeepsItsBarUnderAPush() {
    let session = L01Session()
    session.boot(page: "home", state: "normal")
    session.open("settings")
    #expect(session.hidesDock)
    #expect(!session.rootHidesDock)
    let feed = L01Session()
    feed.boot(page: "post-feed", state: "normal")
    feed.plusVisible = true
    #expect(feed.rootHidesDock && feed.hidesDock)
}
