import XCTest

/// G6-perf: launch and scroll metrics, recorded in docs/parity-g6/perf.md.
/// Each measure block relaunches the app several times, so these run only when the environment sets
/// `CY_PERF_METRICS=1` (a perf run on a device or simulator), not on every UI shard.
final class G6PerformanceMetricsTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
        try XCTSkipUnless(ProcessInfo.processInfo.environment["CY_PERF_METRICS"] == "1",
                          "Set CY_PERF_METRICS=1 to record launch and scroll metrics.")
    }

    /// Cold launch to the first frame of the shipped root (no fixture arguments).
    func testColdLaunchToFirstFrame() {
        measure(metrics: [XCTApplicationLaunchMetric(waitUntilResponsive: true)]) {
            XCUIApplication().launch()
        }
    }

    /// Home feed scroll: hitch ratio and deceleration on the offline home fixture (lists, covers and shelves).
    func testHomeFeedScrollHitches() {
        let app = XCUIApplication()
        app.launchArguments = ["--uitesting-reset-language", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN",
                               "--uitesting-module", "home-feed"]
        app.launch()
        let list = app.collectionViews.firstMatch
        XCTAssertTrue(list.waitForExistence(timeout: 30), app.debugDescription)
        let options = XCTMeasureOptions()
        options.invocationOptions = [.manuallyStop]
        measure(metrics: [XCTOSSignpostMetric.scrollingAndDecelerationMetric], options: options) {
            list.swipeUp(velocity: .fast)
            stopMeasuring()
            list.swipeDown(velocity: .fast)
        }
    }
}
