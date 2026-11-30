import XCTest
@testable import Questify

/// G2-launch: MP guest-browse rule. Only the first run shows the welcome; a returning guest opens on the tabs.
final class G2LaunchGuestBrowseTests: XCTestCase {
    private func defaults() -> UserDefaults {
        let name = "G2LaunchGuestBrowseTests." + UUID().uuidString
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    func testFirstRunShowsTheWelcome() {
        XCTAssertFalse(WelcomeGuestLaunch.startsAsGuest(defaults: defaults(), arguments: []))
    }

    func testReturningGuestOpensOnTheTabs() {
        let store = defaults()
        store.set(true, forKey: WelcomeGuestLaunch.completedKey)
        XCTAssertTrue(WelcomeGuestLaunch.startsAsGuest(defaults: store, arguments: []))
    }

    func testTheKeyIsTheOneWelcomeViewWrites() {
        XCTAssertEqual(WelcomeGuestLaunch.completedKey, "onboarding.completed.v1")
    }

    #if DEBUG
    func testUITestLaunchesKeepTheWelcome() {
        let store = defaults()
        store.set(true, forKey: WelcomeGuestLaunch.completedKey)
        XCTAssertFalse(WelcomeGuestLaunch.startsAsGuest(defaults: store, arguments: ["--uitesting-reset-language"]))
    }
    #endif
}
