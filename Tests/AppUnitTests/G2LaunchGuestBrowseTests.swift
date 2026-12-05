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

/// cloud-1205 onboarding: the first-launch flow shows once, behind one switch, and Skip leaves from any step.
final class FirstLaunchOnboardingTests: XCTestCase {
    private func defaults() -> UserDefaults {
        let name = "FirstLaunchOnboardingTests." + UUID().uuidString
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    func testFirstLaunchShowsTheFlow() {
        XCTAssertTrue(FirstLaunchOnboarding.shouldPresent(enabled: true, defaults: defaults(), arguments: []))
    }

    func testSeenNeverShowsAgain() {
        let store = defaults()
        FirstLaunchOnboarding.markSeen(defaults: store)
        XCTAssertTrue(store.bool(forKey: FirstLaunchOnboarding.seenKey))
        XCTAssertFalse(FirstLaunchOnboarding.shouldPresent(enabled: true, defaults: store, arguments: []))
    }

    func testTheSwitchTurnsItOff() {
        XCTAssertFalse(FirstLaunchOnboarding.shouldPresent(enabled: false, defaults: defaults(), arguments: []))
    }

    #if DEBUG
    func testUITestLaunchesSkipTheFlowUnlessTheyAskForIt() {
        XCTAssertFalse(FirstLaunchOnboarding.shouldPresent(enabled: true, defaults: defaults(), arguments: ["--uitesting-reset-language"]))
        XCTAssertTrue(FirstLaunchOnboarding.shouldPresent(enabled: true, defaults: defaults(),
                                                          arguments: ["--uitesting-reset-language", FirstLaunchOnboarding.uiTestArgument]))
    }

    func testResetArgumentClearsBothFirstRunFlags() {
        let store = defaults()
        FirstLaunchOnboarding.markSeen(defaults: store)
        store.set(true, forKey: WelcomeGuestLaunch.completedKey)
        FirstLaunchOnboarding.resetIfRequested(defaults: store, arguments: [])
        XCTAssertTrue(store.bool(forKey: FirstLaunchOnboarding.seenKey))
        FirstLaunchOnboarding.resetIfRequested(defaults: store, arguments: [FirstLaunchOnboarding.resetArgument])
        XCTAssertFalse(store.bool(forKey: FirstLaunchOnboarding.seenKey))
        XCTAssertFalse(store.bool(forKey: WelcomeGuestLaunch.completedKey))
    }
    #endif

    func testStepsFollowTheCoreLoop() {
        XCTAssertEqual(OnboardingStep.allCases, [.welcome, .stamps, .roam, .clubs, .consent])
        XCTAssertTrue(OnboardingStep.allCases.allSatisfy(\.showsSkip))
    }

    func testSkipLeavesFromEveryStepWithoutMovingThePage() {
        for step in OnboardingStep.allCases {
            var state = OnboardingState(step: step)
            XCTAssertEqual(OnboardingReducer.reduce(&state, .skip), .skip)
            XCTAssertEqual(state.step, step)
        }
    }

    func testContinueWalksToTheLastStepThenRegisters() {
        var state = OnboardingState()
        for _ in 0..<4 { XCTAssertNil(OnboardingReducer.reduce(&state, .tapPrimary)) }
        XCTAssertEqual(state.step, .consent)
        XCTAssertEqual(OnboardingReducer.reduce(&state, .tapPrimary), .register)
        XCTAssertEqual(OnboardingReducer.reduce(&state, .tapGuest), .guest)
    }

    func testFogClearingNeverGatesContinue() {
        var state = OnboardingState()
        XCTAssertNil(OnboardingReducer.reduce(&state, .demoCompleted(.welcome)))
        XCTAssertTrue(state.demoDone.contains(.welcome))
        XCTAssertEqual(state.step, .welcome)
    }

    func testPermissionStatesAreHonest() {
        XCTAssertEqual(FirstLaunchPermissionModel.state(RoamLocationSettingsSnapshot(authorization: .notDetermined, servicesEnabled: true)), .notAsked)
        XCTAssertEqual(FirstLaunchPermissionModel.state(RoamLocationSettingsSnapshot(authorization: .whenInUse, servicesEnabled: true)), .allowed)
        XCTAssertEqual(FirstLaunchPermissionModel.state(RoamLocationSettingsSnapshot(authorization: .denied, servicesEnabled: true)), .off)
        XCTAssertEqual(FirstLaunchPermissionModel.state(RoamLocationSettingsSnapshot(authorization: .whenInUse, servicesEnabled: false)), .off)
        XCTAssertEqual(FirstLaunchPermissionModel.state(RoamLocationSettingsSnapshot(authorization: .unknown, servicesEnabled: true)), .unknown)
        XCTAssertEqual(FirstLaunchPermissionModel.state(NativeNotificationPermissionAuthorization.notDetermined), .notAsked)
        XCTAssertEqual(FirstLaunchPermissionModel.state(NativeNotificationPermissionAuthorization.denied), .off)
        XCTAssertEqual(FirstLaunchPermissionModel.state(NativeNotificationPermissionAuthorization.unknown(99)), .unknown)
        XCTAssertTrue(OnboardingPermissionState.justAllowed(.notAsked, .allowed))
        XCTAssertFalse(OnboardingPermissionState.justAllowed(.unknown, .allowed))
    }
}
