import XCTest
@testable import QuestifyCore

/// st-update: which responses raise and clear the 「更新后继续玩」 cover.
final class AppUpdateRequiredSignalTests: XCTestCase {
    private func json(_ text: String) -> Data { Data(text.utf8) }

    func testHTTP426RaisesWhateverTheBody() {
        XCTAssertEqual(AppUpdateRequiredSignal.classify(status: 426, body: Data()), .updateRequired)
        XCTAssertEqual(AppUpdateRequiredSignal.classify(status: 426, body: json(#"{"code":200}"#)), .updateRequired)
    }

    func testBusinessCode426InsideA200EnvelopeRaises() {
        XCTAssertEqual(AppUpdateRequiredSignal.classify(status: 200, body: json(#"{"code":426,"msg":"upgrade"}"#)), .updateRequired)
        XCTAssertEqual(AppUpdateRequiredSignal.classify(status: 200, body: json(#"{"code":"426"}"#)), .updateRequired)
    }

    func testSuccessClears() {
        XCTAssertEqual(AppUpdateRequiredSignal.classify(status: 200, body: json(#"{"code":200,"data":{"n":426}}"#)), .succeeded)
        XCTAssertEqual(AppUpdateRequiredSignal.classify(status: 204, body: Data()), .succeeded)
        XCTAssertEqual(AppUpdateRequiredSignal.classify(status: 200, body: json("[426]")), .succeeded)
    }

    func testOtherErrorsNeitherRaiseNorClear() {
        for status in [400, 401, 403, 404, 409, 429, 500, 503] {
            XCTAssertEqual(AppUpdateRequiredSignal.classify(status: status, body: json(#"{"code":426}"#)), .unrelated, "\(status)")
        }
    }

    func testLargeBodiesAreNotParsed() {
        var big = #"{"code":426,"pad":""#
        big += String(repeating: "x", count: AppUpdateRequiredSignal.inspectLimit)
        big += #""}"#
        XCTAssertEqual(AppUpdateRequiredSignal.classify(status: 200, body: json(big)), .succeeded)
    }

    func testObservePostsOneNotificationPerResponse() {
        let center = NotificationCenter()
        var required = 0, cleared = 0
        let a = center.addObserver(forName: AppUpdateRequiredSignal.requiredName, object: nil, queue: nil) { _ in required += 1 }
        let b = center.addObserver(forName: AppUpdateRequiredSignal.clearedName, object: nil, queue: nil) { _ in cleared += 1 }
        defer { center.removeObserver(a); center.removeObserver(b) }
        AppUpdateRequiredSignal.observe(status: 426, body: Data(), center: center)
        AppUpdateRequiredSignal.observe(status: 500, body: Data(), center: center)
        AppUpdateRequiredSignal.observe(status: 200, body: json(#"{"code":200}"#), center: center)
        XCTAssertEqual(required, 1)
        XCTAssertEqual(cleared, 1)
    }

    /// The CheinUI gate listens by these exact names (CheinUI/Sources/L15Account/L15AppUpdateGate.swift).
    func testNotificationNamesMatchTheUIGate() {
        XCTAssertEqual(AppUpdateRequiredSignal.requiredName.rawValue, "chein.appUpdate.required")
        XCTAssertEqual(AppUpdateRequiredSignal.clearedName.rawValue, "chein.appUpdate.cleared")
    }
}
