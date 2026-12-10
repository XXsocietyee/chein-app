import XCTest
import SwiftUI
@testable import Questify

/// cloud-1209 gameplay pieces: the prototype look tokens (`design/prototype-web` palettes.css / palettes.js /
/// gameskin.css), the 圣诞 look behind `NativeR2Flags.gameplayPieces`, and the finale card layout rule.
@MainActor final class Cloud1209GameplayPiecesTests: XCTestCase {
    private let flagKey = "nativeR2.gameplayPieces"

    override func tearDown() {
        UserDefaults.standard.removeObject(forKey: flagKey)
        super.tearDown()
    }

    func testFlagIsOffByDefaultAndKeepsTheEarlierPalette() {
        UserDefaults.standard.removeObject(forKey: flagKey)
        XCTAssertFalse(NativeR2Flags.gameplayPieces)
        let paper = CYThemeLook(style: .paper)
        XCTAssertEqual(paper.colors.bg, CYRGB(hex: 0x1D1B18))
        XCTAssertEqual(paper.prototypeColors.bg, CYRGB(hex: 0x1C1A18))
    }

    func testFlagOnPaintsThePrototypePalette() {
        UserDefaults.standard.set(true, forKey: flagKey)
        let paper = CYThemeLook(style: .paper, palette: .blue)
        XCTAssertEqual(paper.colors.bg, CYRGB(hex: 0xB08C62))
        XCTAssertEqual(paper.colors.a, CYRGB(hex: 0x8E2A1E))
        // 牛皮纸 is a light page in the prototype although its ground is mid-tone.
        XCTAssertEqual(paper.colorScheme, .light)
        // 白天 (cyber white) stays dark in the prototype.
        XCTAssertEqual(CYThemeLook(style: .cyber, palette: .white).colorScheme, .dark)
    }

    func testTwentyPalettesCopiedFromThePrototype() {
        XCTAssertEqual(CYThemeLook.prototypeTable(.stardust, .white).mute, CYRGB(hex: 0x575E6C))
        XCTAssertEqual(CYThemeLook.prototypeTable(.survival, .black).mute, CYRGB(hex: 0xCACED2))
        XCTAssertEqual(CYThemeLook.prototypeTable(.cyber, .red).bg, CYRGB(hex: 0x2A2442))
        XCTAssertEqual(CYThemeLook.prototypeTable(.cyber, .yellow).b, CYRGB(hex: 0xFF6583))
        XCTAssertEqual(CYThemeLook.prototypeTable(.paper, .red).a, CYRGB(hex: 0xB02C24))
        var seen = Set<String>()
        for style in CYThemeLook.Style.allCases {
            XCTAssertEqual(Set(CYThemeLook.prototypePaletteOrder(style)), Set(CYThemeLook.Palette.allCases))
            for palette in CYThemeLook.Palette.allCases {
                let bg = CYThemeLook.prototypeTable(style, palette).bg
                seen.insert("\(bg.r)-\(bg.g)-\(bg.b)")
            }
        }
        XCTAssertEqual(seen.count, 20)
    }

    func testLookTokensPerStyle() {
        let survival = CYThemeLook(style: .survival).prototype
        XCTAssertEqual(survival.gameRadius, 10)
        XCTAssertEqual(survival.cutCorner, 10)
        XCTAssertEqual(survival.gameFace, .mono)
        let paper = CYThemeLook(style: .paper, palette: .red).prototype
        XCTAssertEqual(paper.gameRadius, 5)
        XCTAssertTrue(paper.lineUsesAccent)
        XCTAssertEqual(paper.displayFace.design, .serif)
        XCTAssertEqual(CYThemeLook(style: .stardust).prototype.gameRadius, 26)
        XCTAssertEqual(CYThemeLook(style: .cyber).prototype.gameRadius, 14)
    }

    func testXmasPaletteIsOnlyReadBehindTheFlag() {
        UserDefaults.standard.removeObject(forKey: flagKey)
        let off = CYThemeLook(style: "PAPER", palette: "XMAS")
        XCTAssertEqual(off?.isXmas, false)
        XCTAssertEqual(off?.style, .paper)
        XCTAssertEqual(off?.paletteSet, false)

        UserDefaults.standard.set(true, forKey: flagKey)
        let on = CYThemeLook(style: "STARDUST", palette: "xmas")
        XCTAssertEqual(on?.isXmas, true)
        XCTAssertEqual(on?.style, .stardust)
        XCTAssertEqual(on?.colors.bg, CYRGB(hex: 0x1A2550))
        XCTAssertEqual(on?.colorScheme, .dark)
    }

    func testXmasPaletteSurvivesTheWireTokens() {
        let tokens = PlayThemeLookTokens(style: "STARDUST", palette: "XMAS", neon: nil)
        XCTAssertEqual(tokens?.palette, "XMAS")
        // The editor never offers it.
        XCTAssertFalse(CYThemeLook.Palette.allCases.map(\.rawValue).contains("XMAS"))
    }

    func testFinaleCardRows() {
        XCTAssertEqual(CYXmasFinaleCard.rows(5), [2, 3])
        XCTAssertEqual(CYXmasFinaleCard.rows(2), [2])
        XCTAssertEqual(CYXmasFinaleCard.rows(4), [2, 2])
        XCTAssertEqual(CYXmasFinaleCard.rows(6), [3, 3])
        XCTAssertEqual(CYXmasFinaleCard.rows(0), [])
    }

    func testYokeChartBands() {
        XCTAssertEqual(CYXmasKnitBackground.yokeStitch(row: 0, column: 3), "r")
        XCTAssertEqual(CYXmasKnitBackground.yokeStitch(row: 1, column: 1), "w")
        XCTAssertEqual(CYXmasKnitBackground.yokeStitch(row: 9, column: 1), "w")   // the snowflake's middle bar
        XCTAssertEqual(CYXmasKnitBackground.yokeStitch(row: 9, column: 0), "n")
        XCTAssertEqual(CYXmasKnitBackground.yokeStitch(row: 30, column: 4), "n")
    }

    func testLineEntranceDurations() {
        XCTAssertEqual(CYGameplayLineEntrance.duration(.paper, characters: 100, lines: 4, speed: 1), 4.6, accuracy: 0.001)
        XCTAssertEqual(CYGameplayLineEntrance.laterSpeed(.cyber), 1.8)
        XCTAssertGreaterThan(CYGameplayLineEntrance.duration(.stardust, characters: 60, lines: 3, speed: 1), 0.9)
    }
}
