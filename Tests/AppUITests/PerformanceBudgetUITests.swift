import XCTest

/// O6 (wave-1224) performance budgets, measured on the simulator.
///
/// Budgets: core actions (open a page, start a game, submit an answer, open the map, open the theme picker) P95 < 1.5 s;
/// cold launch to interactive < 2 s; scrolling without hitches. The app marks each action with a Points of Interest
/// interval (`CheinPerf`, subsystem `Questify.CheinUI`), which `XCTOSSignpostMetric` reads here.
///
/// The Questify app covers cold launch, home scroll and a push. The theme picker, the embedded play session and the
/// nearby map open straight from the CheinHost review build (`--page <id>`), which must be installed on the same
/// simulator; those tests skip unless the runner sets `TEST_RUNNER_CHEIN_PERF_HOST=1` (`.github/workflows/perf-budgets.yml`).
final class PerformanceBudgetUITests: XCTestCase {
    private static let subsystem = "Questify.CheinUI"
    private static let category = "PointsOfInterest"
    private static let hostBundle = "invalid.example.chein.host"

    override func setUp() { continueAfterFailure = false }

    /// `TEST_RUNNER_CHEIN_PERF_BASELINE=1`: a build from before the app's signposts existed. Only the system metrics
    /// (launch, clock, scroll) are taken, so the same test file measures the before and after builds alike.
    private var baseline: Bool { ProcessInfo.processInfo.environment["CHEIN_PERF_BASELINE"] == "1" }

    private func signpost(_ name: String) -> [XCTMetric] {
        baseline ? [] : [XCTOSSignpostMetric(subsystem: Self.subsystem, category: Self.category, name: name)]
    }

    private func requireSignposts() throws {
        if baseline { throw XCTSkip("Baseline build has no app signposts for this action") }
    }

    private func options(_ iterations: Int = 5, manual: Bool = false) -> XCTMeasureOptions {
        let options = XCTMeasureOptions()
        options.iterationCount = iterations
        if manual { options.invocationOptions = [.manuallyStop] }
        return options
    }

    private func questify() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(en)", "-CheinFrameMeter", "NO"]
        return app
    }

    // MARK: Questify app

    /// Cold launch → first interactive frame (budget 2 s).
    func testColdLaunch() {
        measure(metrics: [XCTApplicationLaunchMetric(waitUntilResponsive: true) as XCTMetric] + signpost("launch.cold"), options: options()) {
            questify().launch()
        }
    }

    /// Home scroll: hitch time while dragging and decelerating (budget: no hitches).
    func testHomeScroll() {
        let app = questify()
        app.launch()
        let home = app.buttons["Home"].firstMatch
        XCTAssertTrue(home.waitForExistence(timeout: 15))
        home.tap()
        let scroll = app.scrollViews.firstMatch
        XCTAssertTrue(scroll.waitForExistence(timeout: 10))
        measure(metrics: [XCTOSSignpostMetric.scrollDraggingMetric, XCTOSSignpostMetric.scrollDecelerationMetric], options: options(manual: true)) {
            scroll.swipeUp(velocity: .fast)
            stopMeasuring()
            scroll.swipeDown(velocity: .fast)
        }
    }

    /// Open a page: tap → the pushed page's first frame (budget P95 1.5 s).
    func testOpenPage() throws {
        let app = questify()
        app.launch()
        let home = app.buttons["Home"].firstMatch
        XCTAssertTrue(home.waitForExistence(timeout: 15))
        home.tap()
        let entry = app.buttons["Nearby events"].firstMatch
        guard entry.waitForExistence(timeout: 10) else { throw XCTSkip("Home has no Nearby events entry in this build") }
        measure(metrics: signpost("page.open") + [XCTClockMetric()], options: options(10, manual: true)) {
            entry.tap()
            XCTAssertTrue(app.buttons["Back"].firstMatch.waitForExistence(timeout: 10))
            stopMeasuring()
            app.buttons["Back"].firstMatch.tap()
            XCTAssertTrue(entry.waitForExistence(timeout: 10))
        }
    }

    // MARK: CheinHost pages

    private func host(_ page: String) throws -> XCUIApplication {
        guard ProcessInfo.processInfo.environment["CHEIN_PERF_HOST"] == "1" else {
            throw XCTSkip("CheinHost is not installed for this run (set TEST_RUNNER_CHEIN_PERF_HOST=1)")
        }
        let app = XCUIApplication(bundleIdentifier: Self.hostBundle)
        app.launchArguments = ["--page", page, "--state", "normal", "--en", "-CheinFrameMeter", "NO"]
        return app
    }

    /// Theme picker: first body → first frame (budget P95 1.5 s).
    func testThemePickerOpen() throws {
        let app = try host("theme-picker")
        measure(metrics: signpost("themePicker.open") + [XCTClockMetric()], options: options(5, manual: true)) {
            app.launch()
            XCTAssertTrue(app.buttons.firstMatch.waitForExistence(timeout: 15))
            stopMeasuring()
            app.terminate()
        }
    }

    /// Play session start: the game web view is made → the embedded game page finished loading (budget P95 1.5 s).
    func testPlaySessionStart() throws {
        try requireSignposts()
        let app = try host("play-session")
        measure(metrics: signpost("game.start"), options: options(5)) {
            app.launch()
            XCTAssertTrue(app.webViews.firstMatch.waitForExistence(timeout: 15))
            // `game.start` ends on the page's load event, after the web view exists.
            _ = app.staticTexts["never-present-o6"].waitForExistence(timeout: 6)
            app.terminate()
        }
    }

    /// Nearby map: first body → camera settled on the search region (budget P95 1.5 s).
    func testMapOpen() throws {
        try requireSignposts()
        let app = try host("roam-nearby")
        measure(metrics: signpost("map.open"), options: options(5)) {
            app.launch()
            XCTAssertTrue(app.maps.firstMatch.waitForExistence(timeout: 15))
            _ = app.staticTexts["never-present-o6"].waitForExistence(timeout: 3)
            app.terminate()
        }
    }
}
