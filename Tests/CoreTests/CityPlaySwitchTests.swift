import XCTest
@testable import QuestifyCore

/// City play (owner 12-22): one switch, on in Debug and compiled off in Release. Off admits no surface.
final class CityPlaySwitchTests: XCTestCase {
    func testOffAdmitsNoSurfaceAndOnAdmitsEach() {
        XCTAssertEqual(Set(CityPlaySwitch.Surface.allCases),
                       [.radioRow, .nearbyDuet, .localStudio, .teamCollaboration])
        for surface in CityPlaySwitch.Surface.allCases {
            XCTAssertFalse(CityPlaySwitch.admits(surface, switchOn: false), surface.rawValue)
            XCTAssertTrue(CityPlaySwitch.admits(surface, switchOn: true), surface.rawValue)
        }
    }

    func testSwitchIsCompiledOnOnlyInDebug() {
        #if DEBUG
        XCTAssertTrue(CityPlaySwitch.compiledOn)
        #else
        XCTAssertFalse(CityPlaySwitch.compiledOn)
        for surface in CityPlaySwitch.Surface.allCases { XCTAssertFalse(CityPlaySwitch.admits(surface)) }
        #endif
    }
}
