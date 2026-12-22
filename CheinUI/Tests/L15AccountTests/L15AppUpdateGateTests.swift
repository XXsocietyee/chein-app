import XCTest
@testable import L15Account

/// st-update D1 / D2 rules.
@MainActor
final class L15AppUpdateGateTests: XCTestCase {
    func testOneRefusalShowsTheCoverOnceAndSuccessHidesIt() {
        var state = L15AppUpdateState()
        XCTAssertFalse(state.showsCover)
        state.serverRefusedVersion()
        state.serverRefusedVersion() // a second 426 does not stack anything
        XCTAssertTrue(state.showsCover)
        state.requestSucceeded()
        XCTAssertFalse(state.showsCover)
    }

    func testAWalkScreenHoldsTheCoverUntilItLeaves() {
        var state = L15AppUpdateState()
        state.hold("l19.stage", on: true)
        state.serverRefusedVersion()
        XCTAssertFalse(state.showsCover)
        state.hold("l03.walk", on: true)
        state.hold("l19.stage", on: false)
        XCTAssertFalse(state.showsCover)
        state.hold("l03.walk", on: false)
        XCTAssertTrue(state.showsCover)
    }

    func testGateFollowsTheNotifications() {
        let center = NotificationCenter()
        let gate = L15AppUpdateGate(center: center)
        center.post(name: L15AppUpdateSignal.required, object: nil)
        XCTAssertTrue(gate.state.showsCover)
        center.post(name: L15AppUpdateSignal.hold, object: nil, userInfo: ["holder": "walk", "on": true])
        XCTAssertFalse(gate.state.showsCover)
        center.post(name: L15AppUpdateSignal.hold, object: nil, userInfo: ["holder": "walk"]) // malformed: ignored
        XCTAssertFalse(gate.state.showsCover)
        center.post(name: L15AppUpdateSignal.hold, object: nil, userInfo: ["holder": "walk", "on": false])
        center.post(name: L15AppUpdateSignal.cleared, object: nil)
        XCTAssertFalse(gate.state.showsCover)
    }

    /// Must equal Core `AppUpdateRequiredSignal` (Tests/CoreTests/AppUpdateRequiredSignalTests.swift).
    func testNamesMatchCore() {
        XCTAssertEqual(L15AppUpdateSignal.required.rawValue, "chein.appUpdate.required")
        XCTAssertEqual(L15AppUpdateSignal.cleared.rawValue, "chein.appUpdate.cleared")
        XCTAssertEqual(L15AppUpdateSignal.hold.rawValue, "chein.appUpdate.hold")
    }

    func testStoreURL() {
        XCTAssertEqual(L15AppUpdateGate.storeURL(appStoreID: "1234567890")?.absoluteString, "itms-apps://apps.apple.com/app/id1234567890")
        XCTAssertEqual(L15AppUpdateGate.storeURL(appStoreID: "")?.absoluteString, "itms-apps://apps.apple.com/")
        XCTAssertEqual(L15AppUpdateGate.storeURL(appStoreID: "$(QUESTIFY_APP_STORE_ID)")?.absoluteString, "itms-apps://apps.apple.com/")
        XCTAssertEqual(L15AppUpdateGate.storeURL(appStoreID: nil)?.absoluteString, "itms-apps://apps.apple.com/")
    }

    func testSettingsRowsOnlyWhenSignedInOfferedAndRegistered() {
        let offered = L15SettingsEntryOffer.offered(count: 4)
        XCTAssertTrue(L15SettingsEntries.shows(offered, signedIn: true, pageRegistered: true))
        XCTAssertFalse(L15SettingsEntries.shows(offered, signedIn: false, pageRegistered: true))
        XCTAssertFalse(L15SettingsEntries.shows(offered, signedIn: true, pageRegistered: false))
        XCTAssertFalse(L15SettingsEntries.shows(.hidden, signedIn: true, pageRegistered: true))
    }

    func testDeviceCountIsLeftOutWhenUnknown() {
        XCTAssertEqual(L15SettingsEntries.countText(.offered(count: 4)), "4")
        XCTAssertNil(L15SettingsEntries.countText(.offered(count: nil)))
        XCTAssertNil(L15SettingsEntries.countText(.offered(count: 0)))
        XCTAssertNil(L15SettingsEntries.countText(.hidden))
    }
}
