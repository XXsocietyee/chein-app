import Foundation
import Testing
import CheinApp
import CheinDesign
import CheinRoute
@testable import L01Frame

/// QA-349: `CheinRoute` keeps one exit per frame. Every test that reads or sets the frames' exits runs here, one at a
/// time, and ends with no exit registered, so none leaks into another test.
@Suite(.serialized) @MainActor struct FrameExitTests {
    @Test func switchingRootReplacesPushedPagesAndDismissesBothSheets() {
        let dock: [String: CheinTab] = ["home": .home, "roam": .roam, "clubs": .clubs, "post-feed": .posts]
        for target in ["home", "roam", "clubs", "post-feed", "template", "me", "channel"] {
            let session = L01Session()
            session.boot(page: target == "home" ? "clubs" : "home", state: "normal")
            session.dockCollapsed = true
            session.roamTab = 1
            session.open("post-detail", params: ["id": "p1"])
            session.open("post-compose", fromCard: true)
            #expect(session.composePresented)
            session.composePresented = false
            session.presentSheet(.share)
            session.presentSheet(.qr)
            session.dismissSheet()
            #expect(CheinRoute.hasExit)
            #expect(session.sheet == .share)
            #expect(session.coveredSheets.isEmpty)

            session.switchRoot(target, nil, nil)

            #expect(session.rootID == target)
            #expect(session.stack.isEmpty)
            #expect(!CheinRoute.hasExit)
            #expect(!session.cardOrigin)
            #expect(!session.dockCollapsed)
            #expect(!session.hidesDock)
            #expect(session.sheet == nil)
            #expect(session.coveredSheets.isEmpty)
            #expect(!session.composePresented)
            if let tab = dock[target] { #expect(session.tab == tab) }
            if target == "roam" { #expect(session.roamTab == 0) }
            session.back()
            #expect(session.currentID == target)
        }
    }

    @Test func rootStateAndBilingualOutcomeSurviveNavigation() {
        let session = L01Session()
        session.boot(page: "clubs", state: "signed-out")
        session.open("friend-profile")
        session.switchRoot("me", "signed-out", nil)
        #expect(session.state(for: "me") == "signed-out")
        #expect(session.outcome == nil)

        session.switchRoot("clubs", nil, nil)
        #expect(session.state(for: "clubs") == "signed-out")
        session.switchRoot("me", "normal", nil)
        #expect(session.state(for: "me") == "normal")
        #expect(session.state(for: "clubs") == "signed-out")

        session.open("post-compose")
        #expect(session.composePresented)
        let result = CheinCopy(zh: "已发布到 帖文", en: "Published to Posts")
        session.switchRoot("post-feed", nil, result)
        #expect(session.currentID == "post-feed")
        #expect(session.outcome == result)
    }

    @Test func invalidRootLeavesTheCurrentFlowIntact() {
        let session = L01Session()
        session.boot(page: "roam", state: "normal")
        session.roamTab = 1
        session.open("channel-info", params: ["id": "c2"])
        session.presentSheet(.server)
        session.presentSheet(.invite)
        let states = session.states
        let oldMessage = CheinCopy(zh: "已复制", en: "Copied")
        session.toast(oldMessage)
        for id in ["", "channel-info", "unknown-root"] {
            session.switchRoot(id, "signed-out", CheinCopy(zh: "已退出", en: "Left"))
            #expect(session.rootID == "roam")
            #expect(session.roamTab == 1)
            #expect(session.tab == .roam)
            #expect(session.stack == ["channel-info"])
            #expect(CheinRoute.hasExit)
            #expect(session.states == states)
            #expect(session.sheet == .invite)
            #expect(session.coveredSheets == [.server])
            #expect(session.outcome == oldMessage)
        }
    }

    /// `exitRoute()` runs its exit on the next main-queue turn.
    private func nextMainTurn() async {
        await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in DispatchQueue.main.async { done.resume() } }
    }

    private func mainFrame(with page: String) -> L01Session {
        let main = L01Session()
        main.boot(page: "post-feed", state: "normal")
        main.open(page)
        return main
    }

    @Test func aReleasedSecondFrameGivesTheExitBackToTheMainFrame() async {
        let main = mainFrame(with: "post-detail")
        do {
            let second = L01Session()
            second.stack = ["login"]
            #expect(CheinRoute.hasExit)
            withExtendedLifetime(second) {}
        }
        #expect(CheinRoute.hasExit)
        #expect(CheinRoute.exitRoute())
        await nextMainTurn()
        #expect(main.stack.isEmpty)
        #expect(main.currentID == "post-feed")
        #expect(!CheinRoute.hasExit)
    }

    @Test func aLivingSecondFrameWithTwoPagesPopsOnlyItsOwnTop() async {
        let main = mainFrame(with: "post-detail")
        let second = L01Session()
        second.stack = ["login", "legal"]
        #expect(CheinRoute.exitRoute())
        await nextMainTurn()
        #expect(second.stack == ["login"])
        #expect(main.stack == ["post-detail"])
        second.stack = []
        main.back()
        #expect(!CheinRoute.hasExit)
    }

    @Test func theMainFrameChangingItsStackDoesNotTakeTheExitBack() async {
        let main = mainFrame(with: "post-detail")
        do {
            let second = L01Session()
            second.stack = ["login", "legal"]
            main.open("topic-list")
            #expect(main.stack == ["post-detail", "topic-list"])
            #expect(CheinRoute.exitRoute())
            await nextMainTurn()
            #expect(second.stack == ["login"])
            #expect(main.stack == ["post-detail", "topic-list"])
            withExtendedLifetime(second) {}
        }
        #expect(CheinRoute.exitRoute())
        await nextMainTurn()
        #expect(main.stack == ["post-detail"])
        main.back()
        #expect(!CheinRoute.hasExit)
    }

    @Test func noExitOnceTheMainStackIsEmptyAndTheSecondFrameEnded() {
        let main = mainFrame(with: "post-detail")
        do {
            let second = L01Session()
            second.stack = ["login"]
            main.back()
            #expect(CheinRoute.hasExit)
            withExtendedLifetime(second) {}
        }
        #expect(!CheinRoute.hasExit)
        #expect(!CheinRoute.exitRoute())
        withExtendedLifetime(main) {}
    }

    @Test func aDelayedExitNeverPopsAReplacementFrame() async {
        let main = mainFrame(with: "post-detail")
        let revision = CheinRoute.exitRevision
        #expect(CheinRoute.exitRoute())
        let replacement = L01Session()
        replacement.stack = ["login"]
        #expect(CheinRoute.exitRevision != revision)
        await nextMainTurn()
        #expect(replacement.stack == ["login"])
        #expect(main.stack == ["post-detail"])
        // The main frame updating its exit while the replacement lives is no change in force: a pending exit still runs.
        let inForce = CheinRoute.exitRevision
        main.open("topic-list")
        #expect(CheinRoute.exitRevision == inForce)
        replacement.stack = []
        #expect(CheinRoute.exitRevision != inForce)
        main.stack = []
        #expect(!CheinRoute.hasExit)
    }

    @Test func aHostedFrameLeavesThePageAroundItInsteadOfShowingItsRoots() {
        let hosted = L01FrameShell.l01Preboot(page: "login", state: "normal", hosted: true)
        var leaves = 0
        hosted.hostedLeave = { leaves += 1 }
        #expect(hosted.stack == ["login"])

        hosted.back()
        #expect(leaves == 1)
        #expect(hosted.currentID == "login")

        hosted.finishLogin(authenticated: true)
        #expect(leaves == 2)
        #expect(hosted.currentID == "login")
        #expect(hosted.rootID == "home")

        hosted.open("me")
        #expect(leaves == 3)
        #expect(hosted.currentID == "login")

        // Deeper pages still go back one at a time.
        hosted.open("legal")
        #expect(hosted.stack == ["login", "legal"])
        hosted.back()
        #expect(hosted.stack == ["login"])
        #expect(leaves == 3)
        hosted.open("legal")
        hosted.stack.append("login")
        hosted.finishLogin(authenticated: true)
        #expect(hosted.stack == ["login", "legal"])
        #expect(leaves == 3)
    }

    @Test func aRootPageALaneOpensOnPurposeStaysReachable() {
        let hosted = L01FrameShell.l01Preboot(page: "me", state: "normal", hosted: true)
        var leaves = 0
        hosted.hostedLeave = { leaves += 1 }
        #expect(hosted.hostsRoot)
        #expect(hosted.currentID == "me")
        #expect(!CheinRoute.hasExit)

        hosted.open("login")
        hosted.back()
        #expect(hosted.currentID == "me")
        #expect(leaves == 0)

        hosted.open("login")
        hosted.finishLogin(authenticated: true)
        #expect(hosted.currentID == "me")
        #expect(leaves == 0)

        hosted.open("channel")
        #expect(leaves == 1)
        #expect(hosted.currentID == "me")
    }

    @Test func aHostedFrameSwitchesTheAppsTabThroughTheFrameBelow() {
        let hosted = L01FrameShell.l01Preboot(page: "login", state: "normal", hosted: true)
        var leaves = 0
        var tabs: [String] = []
        hosted.hostedLeave = { leaves += 1 }
        hosted.hostedRootTab = { tabs.append($0) }

        hosted.open("roam")
        #expect(tabs == ["roam"])
        #expect(leaves == 0)
        #expect(hosted.rootID == "home")
        #expect(hosted.currentID == "login")

        hosted.switchRoot("clubs", nil, nil)
        #expect(tabs == ["roam", "clubs"])
        #expect(hosted.rootID == "home")

        // Back and a finished sign-in still leave the page around it.
        hosted.back()
        hosted.finishLogin(authenticated: true)
        #expect(leaves == 2)
        #expect(tabs == ["roam", "clubs"])
    }

    @Test func aHostedFrameThatLivesOnAfterLeavingNoLongerHoldsTheExit() async {
        let main = mainFrame(with: "post-detail")
        let hosted = L01FrameShell.l01Preboot(page: "login", state: "normal", hosted: true)
        var leaves = 0
        hosted.hostedLeave = { leaves += 1 }
        hosted.back()
        #expect(leaves == 1)
        // Still alive (a popped page the stack keeps for a moment), but the main frame's exit is in force.
        #expect(hosted.stack == ["login"])
        #expect(CheinRoute.exitRoute())
        await nextMainTurn()
        #expect(main.stack.isEmpty)
        #expect(leaves == 1)
        #expect(!CheinRoute.hasExit)

        // Off screen and back again (`L01FrameShell` onDisappear / onAppear): only a hosted frame drops its exit.
        hosted.syncExit()
        #expect(CheinRoute.hasExit)
        hosted.dropHostedExit()
        #expect(!CheinRoute.hasExit)
        let own = mainFrame(with: "post-detail")
        own.dropHostedExit()
        #expect(CheinRoute.hasExit)
        own.back()
        #expect(!CheinRoute.hasExit)
    }

    /// Counts each way out (the in-place, lane and local backs are `@Sendable`, so no captured `var`).
    @MainActor private final class LeaveCounts {
        var laneBacks = 0, dismissed = 0, lanePops = 0, localBacks = 0, exits = 0
    }

    @Test func aHostedFrameLeavesInPlaceOnlyForItsOwnPage() {
        let n = LeaveCounts()
        let popLane: @MainActor @Sendable () -> Void = { n.lanePops += 1 }
        let backLocally: @MainActor @Sendable () -> Void = { n.localBacks += 1 }
        func leave(_ inPlace: CheinInPlacePage?, presented: Bool, lanePop: Bool = true, localBack: Bool = true) {
            L01HostedLeave.run(page: "login", inPlace: inPlace, isPresented: presented, dismiss: { n.dismissed += 1 },
                               lanePop: lanePop ? popLane : nil,
                               localBack: localBack ? backLocally : nil) { n.exits += 1 }
        }

        // In place with the same id: the lane's one-step back, once; `dismiss` does not run.
        leave(CheinInPlacePage(id: "login") { n.laneBacks += 1 }, presented: true)
        #expect(n.laneBacks == 1)
        #expect(n.dismissed == 0 && n.lanePops == 0 && n.localBacks == 0 && n.exits == 0)

        // In place with another id (a page a lane inside it pushed later): ignored, `dismiss` closes this page,
        // not the inherited lane pop.
        leave(CheinInPlacePage(id: "post-detail") { n.laneBacks += 1 }, presented: true)
        #expect(n.laneBacks == 1)
        #expect(n.dismissed == 1)
        #expect(n.lanePops == 0)

        // Not presented: the inherited lane pop, then the local back, then the exit below.
        leave(nil, presented: false)
        #expect(n.lanePops == 1)
        leave(nil, presented: false, lanePop: false)
        #expect(n.localBacks == 1)
        leave(nil, presented: false, lanePop: false, localBack: false)
        #expect(n.exits == 1)
        #expect(n.dismissed == 1 && n.laneBacks == 1 && n.lanePops == 1 && n.localBacks == 1)
    }

    @Test func theAppsOwnFrameKeepsItsRootsAfterSignIn() {
        let session = L01Session()
        session.boot(page: "home", state: "normal")
        session.stack = ["login"]
        session.back()
        #expect(session.currentID == "home")
        session.stack = ["login"]
        session.finishLogin(authenticated: true)
        #expect(session.stack.isEmpty && session.rootID == "me")
        #expect(!CheinRoute.hasExit)
    }
}

@MainActor @Test func publishedPostStaysInItsOwnSignedInSession() throws {
    let session = L01Session()
    let old = session.posts
    let post = CheinLocalPost(id: "np1", text: "夜行", topic: "#城市", place: "外滩", photos: ["fe-night.jpg"], visibility: 0, review: false)
    old.save(post)
    old.save(post)
    old.save(CheinLocalPost(id: "np2", text: "审核中", topic: "", place: "", photos: [], visibility: 0, review: true))
    #expect(session.publishedCards.count == 1)
    old.edit(id: post.id, text: "新正文")
    let card = try #require(session.publishedCards.first)
    #expect(card.body.zh == "#城市 新正文")
    #expect(card.photos == 1)
    #expect(card.mine)
    session.switchRoot("me", "signed-out", nil)
    old.save(post)
    #expect(session.posts !== old)
    #expect(session.publishedCards.isEmpty)
    #expect(session.posts.edits.isEmpty)
    old.remove(id: post.id)
    #expect(old.post(id: post.id) == nil)
}

@Test func sessionPagesNeverForwardFixtureIdentifiersOrMoneyActions() {
    for id in ["order-list", "order-detail", "refund"] {
        #expect(CheinSessionPage.path(for: id) == "subpackageMember/order/order")
    }
    #expect(CheinSessionPage.path(for: "im-list") == "subpackageB/pages/im/list/index")
    #expect(CheinSessionPage.path(for: "ticket-detail") == "subpackageMember/signup/index")
    #expect(CheinSessionPage.path(for: "coupon-detail") == "subpackageMember/coupon-wallet/index")
    #expect(CheinSessionPage.path(for: "publish-topic") == "pages/publish/topicadd/topicadd")
    #expect(CheinSessionPage.path(for: "post-compose") == "post-compose")
    #expect(CheinSessionPage.path(for: "post-detail") == "pages/square/list/index")
    for id in ["withdraw-apply", "checkout", "checkout-success", "im-chat", "order-detail?id=1", "pages/deregister/index"] {
        #expect(CheinSessionPage.path(for: id) == nil)
    }
}

@Test func sessionRoutesUseFixedParentsAndRejectQueryStrings() {
    #expect(CheinSessionPage.path(for: "participation-detail") == "subpackageMember/mycanyu/mycanyu")
    #expect(CheinSessionPage.path(for: "report-detail") == "subpackageMember/report-mine/index")
    #expect(CheinSessionPage.path(for: "video-bounty") == "subpackageA/pages/video-bounty/index")
    #expect(CheinSessionPage.path(for: "video-bounty?topicId=1") == nil)
    #expect(CheinSessionPage.path(for: "my-teams") == "subpackageRoam/my-teams/index")
    #expect(CheinSessionPage.path(for: "roam-nearby") == "subpackageRoam/nearby/index")
    #expect(CheinSessionPage.path(for: "search-results") == "pages/search2/index")
    for id in ["badges", "p3-badge-wall"] {
        #expect(CheinSessionPage.path(for: id) == "subpackageP3/pages/badge-wall/index/index")
    }
    for id in ["report-detail?reportId=1", "my-teams?ownerId=1", "club-enroll?clubId=1", "search-results?keyword=x", "free-explore"] {
        #expect(CheinSessionPage.path(for: id) == nil)
    }
}

@Test func passPagesRejectPrototypePurchasesAndGiftTokens() {
    #expect(CheinSessionPage.path(for: "market-pass") == "subpackageMember/market/passes/index")
    #expect(CheinSessionPage.path(for: "market-pass-order") == "subpackageMember/market/pass-order/index")
    for id in ["market-gift?token=x", "market-pass-order?orderNo=1", "pass-reveal?paid=1"] {
        #expect(CheinSessionPage.path(for: id) == nil)
    }
}

@Test func hostedDestinationsUseOnlyKnownPages() {
    let destinations = [
        "home-feed": "pages/index/index",
        "topic-list": "pages/index/index",
        "roam": "pages/roam/index",
        "roam-map": "pages/roam/index",
        "roam-start": "roam-start",
        "roam-passport": "roam-passport",
        "clubs": "pages/talent/list/index",
        "post-feed": "pages/square/list/index",
        "template": "pages/template/index",
        "template-shelf": "pages/template/index",
        "impact-month": "subpackageTools/monthly-recap/index",
        "impact-memory": "subpackageRoam/history/index",
        "onb-stamp": "subpackageP3/pages/stamp-camera/index/index",
        "notifications": "notifications",
        "notify-settings": "notify-settings",
        "scan-entry": "scan-entry",
        "follow-list": "follow-list",
        "follow-list-followers": "follow-list-followers",
        "user-profile-self": "user-profile-self",
        "my-posts": "my-posts",
        "journey-xmas": "subpackageJourney/pages/xmas/index",
        "play-circle": "pages/play/circle/index",
        "poi-challenge": "pages/play/poi-challenge/index",
    ]
    for (id, destination) in destinations {
        #expect(CheinSessionPage.path(for: id) == destination)
        #expect(CheinSessionPage.path(for: id + "?id=1") == nil)
    }
    for id in ["home", "city-picker", "onb-hero", "widgets-gallery", "user-profile"] {
        #expect(CheinSessionPage.path(for: id) == nil)
    }
}

/// R2 named exception (coordinator's review of batch 25, 12-24): the 24 pages that used to keep the tab bar on a
/// push (QA-221) hide it like every other pushed page; the tab page under them shows it again after the pop.
@MainActor @Test func formerDockPagesHideTheDockWhenPushed() {
    let former = [
        "notifications", "notify-settings", "my-likes", "topic-list", "official-inbox", "official-mine",
        "roam-history", "roam-passport", "p3-badge-wall", "social-privacy", "club-mine", "club-badges",
        "club-calendar", "my-teams", "participation-list", "order-list", "coupon-wallet",
        "points-history", "settings", "about", "legal", "growth", "badges", "report-list"
    ]
    #expect(former.count == 24)
    for id in former {
        #expect(CheinLane.owner[id] != nil, "\(id) is not a page id")
        #expect(!L01Frame.rootIDs.contains(id), "\(id) is a root tab, never pushed")
        let session = L01Session()
        session.boot(page: "home", state: "normal")
        session.open(id)
        #expect(session.stack == [id])
        #expect(session.hidesDock, "\(id) shows the tab bar when pushed")
        session.back()
        #expect(session.stack.isEmpty && !session.hidesDock)
    }
}
