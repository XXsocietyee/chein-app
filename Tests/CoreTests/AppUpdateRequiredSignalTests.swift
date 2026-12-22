import XCTest
@testable import QuestifyCore

/// st-update: which responses raise and clear the 「更新后继续玩」 cover (review on #712: marker required, cleared
/// only by the refused path).
final class AppUpdateRequiredSignalTests: XCTestCase {
    private func json(_ text: String) -> Data { Data(text.utf8) }
    private let marked = #"{"code":426,"errorCode":"APP_VERSION_UNSUPPORTED","msg":"upgrade"}"#

    // MARK: classify

    func testPlainBusiness426AndPlainHTTP426ShowNothing() {
        XCTAssertEqual(AppUpdateRequiredSignal.classify(status: 200, body: json(#"{"code":426}"#)), .succeeded)
        XCTAssertEqual(AppUpdateRequiredSignal.classify(status: 426, body: Data()), .unrelated)
        XCTAssertEqual(AppUpdateRequiredSignal.classify(status: 426, body: json(#"{"code":426,"errorCode":"COMMENT_RETIRED"}"#)), .unrelated)
    }

    func testMarkerWith426RaisesTheCover() {
        XCTAssertEqual(AppUpdateRequiredSignal.classify(status: 200, body: json(marked)), .updateRequired)
        XCTAssertEqual(AppUpdateRequiredSignal.classify(status: 426, body: json(#"{"errorCode":"APP_VERSION_UNSUPPORTED"}"#)), .updateRequired)
        XCTAssertEqual(AppUpdateRequiredSignal.classify(status: 200, body: json(#"{"code":"426","errorCode":"APP_VERSION_UNSUPPORTED"}"#)), .updateRequired)
    }

    func testMarkerWithoutA426IsNotARefusal() {
        XCTAssertEqual(AppUpdateRequiredSignal.classify(status: 200, body: json(#"{"code":500,"errorCode":"APP_VERSION_UNSUPPORTED"}"#)), .succeeded)
        XCTAssertEqual(AppUpdateRequiredSignal.classify(status: 400, body: json(#"{"errorCode":"APP_VERSION_UNSUPPORTED"}"#)), .unrelated)
        XCTAssertEqual(AppUpdateRequiredSignal.classify(status: 200, body: json(#"{"code":426,"data":{"errorCode":"APP_VERSION_UNSUPPORTED"}}"#)), .succeeded)
    }

    func testOtherErrorsAreUnrelated() {
        for status in [400, 401, 403, 404, 409, 429, 500, 503] {
            XCTAssertEqual(AppUpdateRequiredSignal.classify(status: status, body: Data()), .unrelated, "\(status)")
        }
    }

    func testLargeBodiesAreNotParsed() {
        var big = #"{"code":426,"errorCode":"APP_VERSION_UNSUPPORTED","pad":""#
        big += String(repeating: "x", count: AppUpdateRequiredSignal.inspectLimit)
        big += #""}"#
        XCTAssertEqual(AppUpdateRequiredSignal.classify(status: 200, body: json(big)), .succeeded)
    }

    // MARK: raise / clear by path

    private final class Spy {
        let center = NotificationCenter()
        let tracker = AppUpdateRequiredSignal.Tracker()
        var required = 0, cleared = 0
        private var tokens: [NSObjectProtocol] = []
        init() {
            tokens.append(center.addObserver(forName: AppUpdateRequiredSignal.requiredName, object: nil, queue: nil) { [unowned self] _ in required += 1 })
            tokens.append(center.addObserver(forName: AppUpdateRequiredSignal.clearedName, object: nil, queue: nil) { [unowned self] _ in cleared += 1 })
        }
        deinit { tokens.forEach(center.removeObserver) }
        func send(_ status: Int, _ body: String, _ path: String) {
            AppUpdateRequiredSignal.observe(status: status, body: Data(body.utf8), path: path, tracker: tracker, center: center)
        }
    }

    func testPlain426sNeverPostAnything() {
        let spy = Spy()
        spy.send(426, "", "/api/square/post")
        spy.send(200, #"{"code":426}"#, "/api/comment/add")
        spy.send(200, #"{"code":200}"#, "/api/square/post")
        XCTAssertEqual(spy.required, 0)
        XCTAssertEqual(spy.cleared, 0)
    }

    func testAnotherPathSucceedingKeepsTheCover() {
        let spy = Spy()
        spy.send(426, marked, "/api/userInfo")
        XCTAssertEqual(spy.required, 1)
        spy.send(200, #"{"code":200}"#, "/api/config/features")
        spy.send(200, "", "/oss/public/cover.jpg")
        XCTAssertEqual(spy.cleared, 0)
        XCTAssertEqual(spy.tracker.refusedPaths, ["/api/userInfo"])
    }

    func testTheSamePathSucceedingClearsIt() {
        let spy = Spy()
        spy.send(426, marked, "/api/userInfo/")
        spy.send(500, "", "/api/userInfo")
        XCTAssertEqual(spy.cleared, 0)
        spy.send(200, #"{"code":200}"#, "/api/userInfo")
        XCTAssertEqual(spy.cleared, 1)
        XCTAssertTrue(spy.tracker.refusedPaths.isEmpty)
        spy.send(200, #"{"code":200}"#, "/api/userInfo")
        XCTAssertEqual(spy.cleared, 1, "no second clear once nothing is refused")
    }

    /// The CheinUI gate listens by these exact names (CheinUI/Sources/L15Account/L15AppUpdateGate.swift).
    func testNotificationNamesMatchTheUIGate() {
        XCTAssertEqual(AppUpdateRequiredSignal.requiredName.rawValue, "chein.appUpdate.required")
        XCTAssertEqual(AppUpdateRequiredSignal.clearedName.rawValue, "chein.appUpdate.cleared")
    }
}
