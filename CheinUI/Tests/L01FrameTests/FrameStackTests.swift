import CheinDesign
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

/// Review of 12-24 (batch 29): params and state are kept per stack entry. Member A, then a notification opens
/// member B: the covered page keeps A, and back shows A again.
@MainActor @Test func aPageOpenTwiceKeepsItsOwnParams() {
    let session = L01Session()
    session.boot(page: "post-feed", state: "normal")
    session.open("post-detail", params: ["id": "A"])
    session.open("post-detail", params: ["id": "B"])
    #expect(session.entry(at: 0, id: "post-detail").params == ["id": "A"])
    #expect(session.entry(at: 1, id: "post-detail").params == ["id": "B"])
    session.back()
    #expect(session.stack == ["post-detail"])
    #expect(session.entry(at: 0, id: "post-detail").params == ["id": "A"])
    session.open("post-detail", params: ["id": "B"])
    session.systemPath(Array(session.stackPath.prefix(1)))
    #expect(session.entry(at: 0, id: "post-detail").params == ["id": "A"])
}

@MainActor @Test func aRequestForTheLowerCopyGoesBackToIt() {
    let session = L01Session()
    session.boot(page: "post-feed", state: "normal")
    session.open("post-detail", params: ["id": "A"])
    session.open("post-detail", params: ["id": "B"])
    let placement = L01OpenPlacement.decide(stack: session.stack, rootID: session.rootID,
                                            entryParams: session.entries.map(\.params),
                                            page: "post-detail", requested: ["id": "A"])
    #expect(placement == .back(to: 0))
}

@MainActor @Test func stateChangesOnlyTheTopCopy() {
    let session = L01Session()
    session.boot(page: "home", state: "normal")
    session.open("post-detail", params: ["id": "A"])
    session.open("post-detail", params: ["id": "B"])
    session.setState("post-detail", "loading")
    #expect(session.entry(at: 1, id: "post-detail").state == "loading")
    #expect(session.entry(at: 0, id: "post-detail").state == "normal")
}

@Test func entriesFollowTheStack() {
    let a = L01StackEntry(id: "member", params: ["id": "A"], state: "normal")
    let b = L01StackEntry(id: "member", params: ["id": "B"], state: "normal")
    let two = L01FrameStack.fit([a], to: ["member", "member"], params: ["member": ["id": "B"]], states: [:], left: [:])
    #expect(two.entries == [a, b] && two.left.isEmpty)
    let one = L01FrameStack.fit(two.entries, to: ["member"], params: [:], states: [:], left: two.left)
    #expect(one.entries == [a])
    #expect(one.left == [L01FrameRoute(index: 1, id: "member"): b])
    // Several pops in one update: merged, not replaced.
    let none = L01FrameStack.fit(one.entries, to: [], params: [:], states: [:], left: one.left)
    #expect(none.entries.isEmpty)
    #expect(none.left == [L01FrameRoute(index: 0, id: "member"): a, L01FrameRoute(index: 1, id: "member"): b])
    // A page put in another's place takes the per-id values of its own push.
    #expect(L01FrameStack.fit([a], to: ["settings"], params: [:], states: ["settings": "live"], left: [:]).entries
        == [L01StackEntry(id: "settings", params: [:], state: "live")])
}

/// Review of 11:26: a closing page is still drawn while it slides out, so it keeps its values until a page takes
/// that same route again.
@MainActor @Test func aClosingPageKeepsItsValues() {
    let session = L01Session()
    session.boot(page: "post-feed", state: "normal")
    session.open("post-detail", params: ["id": "A"])
    session.back()
    #expect(session.stack.isEmpty)
    #expect(session.entry(at: 0, id: "post-detail").params == ["id": "A"])
}

@MainActor @Test func twoClosingPagesKeepTheirOwnValues() {
    let session = L01Session()
    session.boot(page: "post-feed", state: "normal")
    session.open("post-detail", params: ["id": "A"])
    session.open("post-detail", params: ["id": "B"])
    session.back()
    session.back()
    #expect(session.entry(at: 1, id: "post-detail").params == ["id": "B"])
    #expect(session.entry(at: 0, id: "post-detail").params == ["id": "A"])
}

@MainActor @Test func aReplacedPageNeverReadsItsSuccessor() {
    let session = L01Session()
    session.params["x"] = ["id": "x"]
    session.params["y"] = ["id": "y"]
    session.stack = ["x"]
    session.stack = ["y"]
    #expect(session.entry(at: 0, id: "x").params == ["id": "x"])
    #expect(session.entry(at: 0, id: "y").params == ["id": "y"])
}

@MainActor @Test func aNewPushOnTheSameRouteTakesTheNewValues() {
    let session = L01Session()
    session.boot(page: "post-feed", state: "normal")
    session.open("post-detail", params: ["id": "A"])
    session.back()
    session.open("post-detail", params: ["id": "C"])
    #expect(session.entry(at: 0, id: "post-detail").params == ["id": "C"])
    #expect(session.leftEntries[L01FrameRoute(index: 0, id: "post-detail")] == nil)
}

@MainActor @Test func stopSharingPutsThePageOnTheStackBackToNormal() {
    let session = L01Session()
    session.boot(page: "home", state: "normal")
    session.open("safety-share")
    session.setState("safety-share", "sharing")
    session.sharing = true
    session.stopSharing(CheinCopy(zh: "已结束", en: "Ended"))
    #expect(session.entry(at: 0, id: "safety-share").state == "normal")
}

/// Review of 11:26: a DEBUG open request with a state changes the copy it lands on, never a copy lower down.
@MainActor @Test func anOpenRequestStateGoesToTheRightCopy() {
    let back = L01Session()
    back.boot(page: "post-feed", state: "normal")
    back.open("post-detail", params: ["id": "A"])
    back.open("checkout")
    L01OpenPlacement.carryOut(.back(to: 0), page: "post-detail", params: ["state": "error"], openOver: nil, on: back)
    #expect(back.stack == ["post-detail"])
    #expect(back.entry(at: 0, id: "post-detail").state == "error")
    let open = L01Session()
    open.boot(page: "post-feed", state: "normal")
    open.open("post-detail", params: ["id": "A"])
    L01OpenPlacement.carryOut(.open, page: "post-detail", params: ["id": "B", "state": "error"], openOver: nil, on: open)
    #expect(open.entry(at: 0, id: "post-detail").state == "normal")
    #expect(open.entry(at: 1, id: "post-detail").state == "error")
}

/// An account that ends signs the frame out: every pushed page closes, and with it every entry of the old account.
@MainActor @Test func anAccountChangeLeavesNoOldEntry() {
    let session = L01Session()
    session.boot(page: "post-feed", state: "normal")
    session.open("post-detail", params: ["id": "A"])
    session.open("post-detail", params: ["id": "B"])
    #expect(session.entries.count == 2)
    session.accountChanged(from: .signedIn(L01CurrentAccount(id: 7, nickname: "a")), to: .signedOut)
    #expect(session.stack.isEmpty)
    #expect(session.entries.isEmpty)
}

/// A hosted frame's first page keeps its own entry under the pages it opens; a tab page keeps its per-id values.
@MainActor @Test func aHostedFirstPageAndATabKeepTheirValues() {
    let hosted = L01FrameShell.l01Preboot(page: "impact-month", state: "first-month", hosted: true)
    hosted.open("impact-month")
    hosted.setState("impact-month", "error")
    #expect(hosted.entry(at: 1, id: "impact-month").state == "error")
    #expect(hosted.entry(at: 0, id: "impact-month").state == "first-month")
    hosted.systemPath([])
    #expect(hosted.stack == ["impact-month"] && hosted.entry(at: 0, id: "impact-month").state == "first-month")
    let tab = L01Session()
    tab.boot(page: "roam", state: "map")
    tab.open("post-detail", params: ["id": "A"])
    #expect(tab.state(for: "roam") == "map")
}
