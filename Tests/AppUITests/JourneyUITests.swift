import XCTest

/// Wave-1224 T1: end-to-end player journeys on the DEBUG offline review world.
///
/// Every test launches the app with `--cheinui-preview` (App/CheinPreviewLaunch.swift): the CheinHost root inside
/// the app bundle, no AppSession, lane samples plus the gameplay fixture world. No request leaves the simulator, so
/// these runs never touch production or need TEST credentials. `--page/--state` deep-link to a start page; every
/// routed page carries `page.<id>` (`cheinPageMarker`), which is what each step asserts.
///
/// Each step: the page marker exists, the screen is not blank (enough visible elements, no "can't be opened"
/// fallback), and an XCTAttachment screenshot is kept. Mirrored by `maestro/journeys/*.yaml`.
final class JourneyUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
    }

    override func tearDown() {
        app?.terminate()
        app = nil
    }

    // MARK: - Journeys

    /// Onboarding first-run pages and the sign-in form are reachable and drawn.
    func testOnboardingAndLoginReachable() {
        launch(page: "onb-hero")
        expectPage("onb-hero", shot: "01 onboarding hero")

        launch(page: "login")
        expectPage("login", shot: "01 login")
        XCTAssertTrue(element("auth.phone").waitForExistence(timeout: 10), "login: phone field auth.phone missing")
    }

    /// 首页 → 全部主题 → topic card → 主题详情, then the bought-ticket topic: 开始游玩 (one tap from the dock) →
    /// 开局前准备 → play-session full-screen → Close → Leave → back on the topic.
    func testHomeTopicDetailStartPlayAndClose() {
        launch(page: "home")
        expectPage("home", shot: "02 home")
        tap("home.menu.topic-list")
        expectPage("topic-list", shot: "02 topic list")
        tap("topic.card")
        expectPage("topic-detail", shot: "02 topic detail")

        launch(page: "topic-detail", state: "applied")
        expectPage("topic-detail", shot: "02 topic detail applied")
        tap("topic.cta.primary")
        // 开局前准备: tick every prep item that is not ticked yet, then 开始游玩.
        for index in 0..<3 {
            let item = element("topic.prep.item.\(index)")
            XCTAssertTrue(item.waitForExistence(timeout: 10), "prep sheet item \(index) missing")
            if !item.isSelected { item.tap() }
        }
        shot("02 prep sheet ready")
        tap("topic.prep.start")
        let play = expectPage("play-session", shot: "02 play-session")
        expectFullScreen(play, "play-session")
        closeGame()
        XCTAssertTrue(page("topic-detail").waitForExistence(timeout: 15), "closing play-session did not return to the topic")
        shot("02 back on topic")
    }

    /// The embedded games (城市大富翁 · 城市迷雾 · 城市定向) open full-screen and close. Content is not exercised.
    func testEmbeddedGamesLaunchFullScreenAndClose() {
        for game in ["monopoly", "city-fog", "orienteering"] {
            launch(page: game)
            let root = expectPage(game, shot: "03 \(game)")
            expectFullScreen(root, game)
            closeGame()
            XCTAssertTrue(page("home").waitForExistence(timeout: 15), "\(game): close did not return to home")
            shot("03 \(game) closed")
        }
    }

    /// 漫游 tab, then the roam map.
    func testRoamMapOpens() {
        launch(page: "home")
        tap("tab.roam")
        expectPage("roam", shot: "04 roam tab")

        launch(page: "roam-map")
        expectPage("roam-map", shot: "04 roam map")
    }

    /// 首页 search pill → 搜索, with its query field.
    func testSearch() {
        launch(page: "home")
        tap("home.search")
        expectPage("search", shot: "05 search")
        let query = element("search.query")
        XCTAssertTrue(query.waitForExistence(timeout: 10), "search: query field search.query missing")
        query.tap()
        query.typeText("Shanghai")
        shot("05 search typed")
    }

    /// 俱乐部 tab → club card → club detail, then club detail as visitor / member / admin, and 导演台 by role:
    /// the admin sees the desk, a visitor gets the no-permission state.
    func testClubDetailByRoleAndDirectorDesk() {
        launch(page: "home")
        tap("tab.clubs")
        expectPage("clubs", shot: "06 clubs tab")
        tap("club.card")
        expectPage("club-detail", shot: "06 club detail from list")

        for (state, role) in [("guest", "visitor"), ("normal", "member"), ("admin", "admin")] {
            launch(page: "club-detail", state: state)
            expectPage("club-detail", shot: "06 club detail \(role)")
        }

        launch(page: "club-director", state: "normal")
        expectPage("club-director", shot: "06 director desk admin")
        XCTAssertFalse(text(containing: "Only the owner and this session's admins").exists,
                       "director desk (admin): showed the no-permission copy")

        launch(page: "club-director", state: "no-permission")
        expectPage("club-director", shot: "06 director desk visitor")
        XCTAssertTrue(text(containing: "Only the owner and this session's admins").waitForExistence(timeout: 10),
                      "director desk (visitor): no-permission copy missing")
    }

    /// Activity detail → 报名 → checkout; 报名成功 → 查看票夹 → the ticket in 票夹.
    func testEventRegistrationTicketInWallet() {
        launch(page: "activity-detail")
        expectPage("activity-detail", shot: "07 activity detail")
        let signup = element("activity.signup")
        XCTAssertTrue(signup.waitForExistence(timeout: 10), "activity detail: activity.signup missing")
        signup.tap()
        // With a ticket type preselected the dock opens checkout; without one it asks for a ticket type first.
        if page("checkout").waitForExistence(timeout: 8) {
            expectPage("checkout", shot: "07 checkout")
        } else {
            shot("07 signup asks for a ticket type")
        }

        launch(page: "checkout-success")
        expectPage("checkout-success", shot: "07 registration success")
        tap("checkout.success.wallet")
        expectPage("ticket-wallet", shot: "07 ticket in wallet")
    }

    /// 首页 passport → 漫游护照, then stamp pages.
    func testPassportAndStamps() {
        launch(page: "home")
        tap("home.passport")
        expectAnyPage(["stamp-set", "roam-passport", "passport-sets", "p3-stamp-album"], shot: "08 passport from home")

        launch(page: "roam-passport")
        expectPage("roam-passport", shot: "08 roam passport")
        launch(page: "passport-sets")
        expectPage("passport-sets", shot: "08 stamp sets")
        launch(page: "city-stamp")
        expectPage("city-stamp", shot: "08 city stamp")
    }

    /// Dock avatar → 主页 with the menu expanded → 频道 → messages, then a channel chat.
    func testMessagesAndChannel() {
        launch(page: "home")
        tap("dock.avatar")
        expectPage("me", shot: "09 me with dock menu")
        tap("dock.channel")
        expectAnyPage(["channel", "im-list"], shot: "09 channel from dock")

        launch(page: "im-list")
        expectPage("im-list", shot: "09 messages")
        launch(page: "channel-chat")
        expectPage("channel-chat", shot: "09 channel chat")
    }

    /// Merchant (light) side: the settings entry to the merchant side and the merchant intro page.
    func testMerchantSideEntry() {
        launch(page: "settings")
        expectPage("settings", shot: "10 settings merchant entry")
        let entry = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier IN %@", ["settings.switchToMerchant", "settings.becomeMerchant"]))
            .firstMatch
        XCTAssertTrue(entry.waitForExistence(timeout: 10) || scrollToFind(entry), "settings: no merchant entry")

        launch(page: "merchant-intro")
        expectPage("merchant-intro", shot: "10 merchant intro")
    }

    /// 设置, 法律条款, 隐私, 关于.
    func testSettingsAndLegal() {
        launch(page: "settings")
        expectPage("settings", shot: "11 settings")
        for id in ["legal", "privacy", "about"] {
            launch(page: id)
            expectPage(id, shot: "11 \(id)")
        }
    }

    /// 导入游戏.
    func testGameImport() {
        launch(page: "game-import")
        expectPage("game-import", shot: "12 game import")
    }

    /// Studio / creator entry: CheinUI has no page named studio; the creator home is 我的项目 (my-projects).
    func testStudioCreatorEntry() {
        launch(page: "my-projects")
        expectPage("my-projects", shot: "13 creator projects")
    }

    // MARK: - Helpers

    private func launch(page: String, state: String = "normal") {
        app?.terminate()
        let next = XCUIApplication()
        next.launchArguments += [
            "--cheinui-preview", "--page", page, "--state", state, "--en",
            "--uitesting-reset-language", "-AppleLanguages", "(en)", "-AppleLocale", "en_US",
        ]
        next.launch()
        app = next
    }

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any)[identifier].firstMatch
    }

    private func page(_ id: String) -> XCUIElement { element("page.\(id)") }

    private func text(containing fragment: String) -> XCUIElement {
        app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", fragment)).firstMatch
    }

    private func tap(_ identifier: String, file: StaticString = #filePath, line: UInt = #line) {
        let target = element(identifier)
        XCTAssertTrue(target.waitForExistence(timeout: 15) || scrollToFind(target),
                      "\(identifier) missing", file: file, line: line)
        target.tap()
    }

    /// Swipes up a few times until `target` is hittable (long feeds).
    private func scrollToFind(_ target: XCUIElement) -> Bool {
        for _ in 0..<5 {
            if target.exists && target.isHittable { return true }
            app.swipeUp()
        }
        return target.exists
    }

    @discardableResult
    private func expectPage(_ id: String, shot name: String, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let marker = page(id)
        let found = marker.waitForExistence(timeout: 20)
        shot(name)
        XCTAssertTrue(found, "page.\(id) never appeared", file: file, line: line)
        expectNotBlank(id, file: file, line: line)
        return marker
    }

    private func expectAnyPage(_ ids: [String], shot name: String, file: StaticString = #filePath, line: UInt = #line) {
        let markers = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier IN %@", ids.map { "page.\($0)" }))
            .firstMatch
        let found = markers.waitForExistence(timeout: 20)
        shot(name)
        XCTAssertTrue(found, "none of \(ids) appeared", file: file, line: line)
        expectNotBlank(ids.joined(separator: "|"), file: file, line: line)
    }

    /// Not blank: some text or controls are on screen and the lane fallback ("can't be opened") is not.
    private func expectNotBlank(_ id: String, file: StaticString, line: UInt) {
        let visible = app.staticTexts.count + app.buttons.count + app.images.count
        XCTAssertGreaterThan(visible, 2, "\(id): screen looks blank (\(visible) elements)", file: file, line: line)
        XCTAssertFalse(text(containing: "can't be opened right now").exists, "\(id): lane fallback page", file: file, line: line)
        XCTAssertFalse(text(containing: "这个页面暂时打不开").exists, "\(id): lane fallback page (zh)", file: file, line: line)
    }

    /// A full-screen game covers the window (within the safe-area rounding).
    private func expectFullScreen(_ marker: XCUIElement, _ id: String, file: StaticString = #filePath, line: UInt = #line) {
        let window = app.windows.firstMatch.frame
        let frame = marker.frame
        XCTAssertGreaterThanOrEqual(frame.width, window.width - 1, "\(id): not full width (\(frame) in \(window))", file: file, line: line)
        XCTAssertGreaterThanOrEqual(frame.height, window.height * 0.8, "\(id): not full height (\(frame) in \(window))", file: file, line: line)
        // Full-screen means the root dock is not on top of the game.
        let dock = element("tab.home")
        XCTAssertFalse(dock.exists && dock.isHittable, "\(id): the root dock is still showing over the game", file: file, line: line)
    }

    /// The game's system Close (`L19RunClose`, `.cancellationAction`) asks before leaving; a game that is not
    /// running yet only has Back.
    private func closeGame(file: StaticString = #filePath, line: UInt = #line) {
        let close = app.buttons["Close"].firstMatch
        let back = element("nav.back")
        let systemBack = app.navigationBars.buttons.element(boundBy: 0)
        if close.waitForExistence(timeout: 10) {
            close.tap()
            let alert = app.alerts.firstMatch
            if alert.waitForExistence(timeout: 5) {
                shot("leave game alert")
                alert.buttons["Leave"].tap()
            }
        } else if back.exists {
            back.tap()
        } else if systemBack.exists {
            systemBack.tap()
        } else {
            XCTFail("no Close or Back on the game", file: file, line: line)
        }
    }

    private func shot(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
