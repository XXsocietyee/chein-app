import CoreGraphics
import Testing
import CheinDesign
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
        "invite-resume",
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

@Test func themeCardsOpenTheTopicTemplateAndGameCardsOpenThePlayTemplate() {
    #expect(L01TemplateCard.detailPage(theme: true) == "topic-template-detail")
    #expect(L01TemplateCard.detailPage(theme: false) == "template-detail")
    // allin-02: a live template without a game count or a length has no meta, so no dot stands alone.
    #expect(L01TemplateCard.line(tag: "城市定向", meta: "") == "城市定向")
    #expect(L01TemplateCard.line(tag: "城市定向", meta: "4 小时") == "城市定向 · 4 小时")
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

/// The server closed community writing: no + on 帖文, so the bar must not leave for it.
@MainActor @Test func closedWritingKeepsTheTabBarOnPosts() {
    let session = L01Session()
    session.boot(page: "post-feed", state: "normal")
    session.updateScroll(-120)
    #expect(session.plusVisible)
    session.postWritingClosed = true
    #expect(!session.plusVisible && !session.hidesDock)
    session.updateScroll(-200)
    #expect(!session.plusVisible && !session.hidesDock)
    #expect(session.dockCollapsed)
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
        #expect(session.composePresented)
        #expect(session.composeParams == params)
        #expect(session.stack.isEmpty)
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

@MainActor @Test func locationFixturesRequireExplicitPreview() {
    let session = L01Session()
    session.boot(page: "safety-share", state: "sharing")
    #expect(!session.sharing)
    #expect(session.shareEnds == nil)
    let nearby = L01Session()
    nearby.boot(page: "privacy-nearby", state: "visible")
    #expect(nearby.nearbyWho == 0)
    let preview = L01Session()
    preview.boot(page: "safety-share", state: "sharing", preview: L01LoginPresentation.preview.isPreview)
    #expect(preview.sharing)
    #expect(preview.shareEnds != nil)
    #expect(!L01LoginPresentation.unavailable.isPreview)
}

@MainActor @Test func accountSheetAndNearbyVisibilityStayInPreview() {
    let hosted = L01Session()
    hosted.boot(page: "onb-account", state: "acct-post")
    #expect(hosted.sheet == nil)
    let preview = L01Session()
    preview.boot(page: "privacy-nearby", state: "visible", preview: true)
    #expect(preview.nearbyWho == 1)
    preview.open("onb-account")
    #expect(preview.sheet != nil)
}

@MainActor @Test func merchantHomePageIsPreviewOnly() {
    let hosted = L01HomeFeed.pageOrder(preview: false)
    let preview = L01HomeFeed.pageOrder(preview: true)
    #expect(preview.contains("l01home.shop"))
    #expect(hosted == preview.filter { $0 != "l01home.shop" })
    #expect(hosted.drop(while: { $0 != "l01home.club" }).dropFirst().first == "l01home.pub")
}

@Test func cityLabelUsesTheHostSelectionWithOrWithoutSuffix() {
    #expect(L01HomeCity.selected(" 宁波 ") == "宁波市")
    #expect(L01HomeCity.selected("合肥") == "合肥市")
    #expect(L01HomeCity.short(L01HomeCity.selected("西安市"), .en) == "Xi’an")
    #expect(L01HomeCity.selected("") == L01HomeCity.fallback)
}

/// Decision 1 (12-24): the live home never invents a city. Nothing stored means nil (the bar says 选择城市).
@Test func liveHomeCityIsOnlyAStoredOrLocatedCity() {
    #expect(L01HomeCity.chosen("") == nil)
    #expect(L01HomeCity.chosen("  ") == nil)
    #expect(L01HomeCity.chosen("宁波") == "宁波市")
    #expect(L01HomeCity.chosen("杭州市") == "杭州市")
    #expect(L01HomeCity.choose.zh == "选择城市")
    #expect(L01HomeCity.choose.en == "Choose a city")
}

/// QA-259: the 漫游护照 官方活动 play (id-less `official-detail`) opens the host's roam official-event entry.
@Test func passportOfficialEventOpensTheHostedRoamEntry() {
    #expect(L01Fixtures.passportPlays.first { $0.id == "event" }?.page == "official-detail")
    #expect(L01HostedPage.sessionPath(for: "official-detail", params: [:]) == "roam-official-event")
    #expect(L01HostedPage.sessionPath(for: "official-detail", params: ["id": ""]) == "roam-official-event")
    #expect(L01HostedPage.sessionPath(for: "official-detail", params: ["id": "5"]) == nil)
    #expect(L01HostedPage.sessionPath(for: "official-routes", params: [:]) == nil)
}

// NATIVE-RULES R2, named exception (coordinator's review of batch 25, 12-24): a pushed page never shows the tab bar,
// as in the approved HTML; the five tab pages do. The bar returns with the last pop.
@MainActor @Test func pushedPageNeverShowsTheDock() {
    let session = L01Session()
    session.boot(page: "home", state: "normal")
    session.open("settings")
    #expect(session.stack == ["settings"])
    #expect(session.hidesDock)
    for id in ["checkout", "im-chat", "play-session", "topic-detail", "login"] {
        session.open(id)
        #expect(session.hidesDock)
        session.back()
        #expect(session.stack == ["settings"])
        #expect(session.hidesDock)
    }
    session.back()
    #expect(session.stack.isEmpty && !session.hidesDock)
}

@MainActor @Test func everyDepthOfThePushHidesTheDock() {
    let session = L01Session()
    session.boot(page: "home", state: "normal")
    session.open("order-list")
    #expect(session.hidesDock)
    session.open("checkout")
    #expect(session.hidesDock)
    session.back()
    #expect(session.hidesDock)
    session.back()
    #expect(session.stack.isEmpty && !session.hidesDock)
}

/// 票夹 and 我的订单 are pushed from 主页: neither shows the bar; 主页 shows it again after each pop.
@MainActor @Test func ticketWalletAndOrderListHideTheDock() {
    let session = L01Session()
    session.boot(page: "me", state: "normal")
    session.open("ticket-wallet")
    #expect(session.stack == ["ticket-wallet"])
    #expect(session.hidesDock)
    session.back()
    #expect(session.stack.isEmpty && !session.hidesDock)
    session.open("order-list")
    #expect(session.stack == ["order-list"])
    #expect(session.hidesDock)
    session.back()
    #expect(session.stack.isEmpty && !session.hidesDock)
}

/// A flow further down the stack keeps the bar hidden on every page it opens (no tab tap out of the flow).
@MainActor @Test func keptPageStaysHiddenInsideAHidingFlow() {
    for flow in ["checkout", "login", "onb-account"] {
        let session = L01Session()
        session.boot(page: "home", state: "normal")
        session.open(flow)
        session.open(flow == "checkout" ? "order-list" : "legal")
        #expect(session.hidesDock, "\(flow) → pushed page shows the bar")
        session.back()
        #expect(session.hidesDock)
        session.back()
        #expect(!session.hidesDock)
    }
    let onboarding = L01Session()
    onboarding.boot(page: "onb-account", state: "normal")
    onboarding.open("legal")
    #expect(onboarding.hidesDock)
}

@MainActor @Test func tabFromAKeptPageReturnsToThatTabsRoot() {
    for (tab, root) in [(CheinTab.home, "home"), (.roam, "roam"), (.clubs, "clubs"), (.posts, "post-feed")] {
        let session = L01Session()
        session.boot(page: "home", state: "normal")
        session.updateScroll(-120)
        #expect(session.dockCollapsed)
        session.open("notifications")
        // A pushed page shows no bar; the folded bar is the scroll state of the page below and stays with it.
        #expect(session.dockCollapsed && session.hidesDock)
        #expect(session.tab == .home)
        session.select(tab: tab)
        #expect(session.stack.isEmpty)
        #expect(session.rootID == root)
        #expect(session.tab == tab)
        #expect(!session.hidesDock && !session.dockCollapsed)
    }
}

/// A button on a scrolled 首页 (开始漫游, 先逛逛) opens its tab with one tap, although the bar is folded.
@MainActor @Test func aButtonOnAScrolledPageOpensItsTabWithOneTap() {
    let session = L01Session()
    session.boot(page: "home", state: "normal")
    session.updateScroll(-120)
    #expect(session.dockCollapsed)
    session.select(tab: .roam)
    #expect(session.rootID == "roam")
    #expect(session.tab == .roam)
    #expect(!session.dockCollapsed)
}

@MainActor @Test func pushingAHiddenPageLeavesTheRootScrollStateAlone() {
    let session = L01Session()
    session.boot(page: "home", state: "normal")
    session.updateScroll(-120)
    session.open("checkout")
    #expect(session.dockCollapsed && session.hidesDock)
}
