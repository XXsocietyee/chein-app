import XCTest
@testable import L22StoryRun

final class DieMarkTests: XCTestCase {
    private func every(_ body: (SRDieSkin, String) -> Void) {
        for look in DGLook.allCases { for palette in DGPalette.allCases { body(.make(look: look, palette: palette), "\(look) \(palette)") } }
    }
    func testNumbersAreReadableInEveryTheme() {
        every { skin, name in
            for state in [SRDieMark.State.passed(14), .failed(3), .lucky(20)] {
                for glowing in [false, true] {
                    let m = SRDieMark.make(skin: skin, state: state, glowing: glowing)
                    XCTAssertGreaterThanOrEqual(SRDieSkin.contrast(m.face, m.ink), 3, "\(name) \(state) \(glowing)")
                    if glowing { XCTAssertGreaterThanOrEqual(SRDieSkin.contrast(m.body, m.ink), 3, "\(name) \(state) 数字伸到外圈的那一截") }
                }
            }
        }
    }
    func testPassedIsGreenFailedIsRedAndTheyDiffer() {
        every { skin, name in
            for glowing in [false, true] {
                let ok = SRDieSkin.rgb(SRDieMark.make(skin: skin, state: .passed(14), glowing: glowing).ink), no = SRDieSkin.rgb(SRDieMark.make(skin: skin, state: .failed(3), glowing: glowing).ink)
                XCTAssertGreaterThan(ok.y, ok.x, name); XCTAssertGreaterThan(no.x, no.y, name)
            }
        }
    }
    /// 网页 skin.js 的 res()：红骰子没过、绿骰子过了，底翻成白的。
    func testSameHueTurnsWhite() {
        XCTAssertEqual(SRDieMark.make(skin: .make(look: .stardust, palette: .red), state: .failed(3)).body, "#f3f1ed")
        XCTAssertEqual(SRDieMark.make(skin: .make(look: .stardust, palette: .blue), state: .passed(14)).body, "#f3f1ed")
        let dark = SRDieSkin.make(look: .stardust, palette: .white)
        XCTAssertEqual(SRDieMark.make(skin: dark, state: .passed(14)).body, dark.body)
    }
}
