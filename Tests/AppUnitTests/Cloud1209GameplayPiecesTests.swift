import XCTest
import SwiftUI
@testable import Questify

/// cloud-1209 gameplay merge: the opening and reading pieces kept from #235 (behind `NativeR2Flags.gameplayPieces`),
/// painted with #151's `CYThemeLook`, and the rule that 圣诞 never leaks onto another topic.
@MainActor final class Cloud1209GameplayPiecesTests: XCTestCase {
    private let flagKey = "nativeR2.gameplayPieces"

    override func tearDown() {
        UserDefaults.standard.removeObject(forKey: flagKey)
        super.tearDown()
    }

    func testFlagIsOnByDefault() {
        UserDefaults.standard.removeObject(forKey: flagKey)
        XCTAssertTrue(NativeR2Flags.gameplayPieces)
        UserDefaults.standard.set(false, forKey: flagKey)
        XCTAssertFalse(NativeR2Flags.gameplayPieces)
    }

    /// The emergency sheet dials what works where the phone is, not what the account or the build says.
    func testEmergencyNumbersFollowWhereThePhoneIs() {
        func numbers(_ zone: String, _ market: RegionalMarket?) -> [String] {
            PlayEmergencyHelp.numbers(for: PlayEmergencyHelp.market(timeZone: zone, playerMarket: market))
        }
        XCTAssertEqual(numbers("America/Los_Angeles", .china), ["911"])
        XCTAssertEqual(numbers("America/Indiana/Knox", .china), ["911"])
        XCTAssertEqual(numbers("Pacific/Honolulu", nil), ["911"])
        XCTAssertEqual(numbers("Asia/Shanghai", .unitedStates), ["110", "120"])
        XCTAssertEqual(numbers("Asia/Urumqi", nil), ["110", "120"])
        // Any other place keeps the player's own market, and none without one.
        XCTAssertEqual(numbers("Europe/Paris", .unitedStates), ["911"])
        XCTAssertEqual(numbers("America/Sao_Paulo", .china), ["110", "120"])
        XCTAssertEqual(numbers("Europe/Paris", nil), [])
    }

    func testLineEntranceDurations() {
        XCTAssertEqual(CYGameplayLineEntrance.duration(.paper, characters: 100, lines: 4, speed: 1), 4.6, accuracy: 0.001)
        XCTAssertEqual(CYGameplayLineEntrance.laterSpeed(.cyber), 1.8)
        XCTAssertEqual(CYGameplayLineEntrance.laterSpeed(nil), 1.6)
        XCTAssertGreaterThan(CYGameplayLineEntrance.duration(.stardust, characters: 60, lines: 3, speed: 1), 0.9)
    }

    func testRouteSketchPointsFitTheFrameNorthUp() {
        XCTAssertTrue(CYGameplayRouteSketch.unitPoints([]).isEmpty)
        XCTAssertTrue(CYGameplayRouteSketch.unitPoints([(31.2, 121.4)]).isEmpty)
        let points = CYGameplayRouteSketch.unitPoints([(31.20, 121.40), (31.22, 121.41), (31.24, 121.40)])
        XCTAssertEqual(points.count, 3)
        for point in points {
            XCTAssertTrue((0.1...0.9).contains(point.x))
            XCTAssertTrue((0.1...0.9).contains(point.y))
        }
        // North is up: the northern stop sits higher (smaller y) than the southern one.
        XCTAssertLessThan(points[2].y, points[0].y)
    }

    func testXmasComesOnlyFromTheTopicLook() {
        // The server look of a 圣诞寻树 topic paints 圣诞.
        let hunt = CYThemeLook(style: "STARDUST", palette: "XMAS")
        XCTAssertEqual(hunt?.isXmas, true)
        // A look without a palette never falls back to XMAS through a chapter atmosphere.
        let open = CYThemeLook(style: "STARDUST")
        XCTAssertEqual(open?.resolved(chapterPalette: "XMAS").isXmas, false)
        XCTAssertEqual(open?.resolved(chapterPalette: "XMAS").palette, .black)
        // A chapter mood never picks XMAS either.
        XCTAssertEqual(CYThemeEdge.palette(for: "XMAS"), .black)
        XCTAssertFalse(CYThemeEdge.look(mood: "xmas", ambient: nil).isXmas)
        // The editor never offers it.
        XCTAssertFalse(ProjectEditLook.palettes.map(\.value).contains("XMAS"))
    }
}
