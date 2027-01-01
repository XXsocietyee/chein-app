import XCTest
import SRCore
import SRSkins
import SRQuestions

final class QuestionBoardPaintTests: XCTestCase {
    func testEveryPaletteHasReadableButtonsAndBoard() {
        for look in Look.allCases {
            for palette in Palette.allCases {
                let skin = Skin.of(look, palette)
                let paint = QZBoardPaint(skin)
                XCTAssertGreaterThanOrEqual(QZChoiceDotPage.contrast(paint.ink, paint.surface), 4.5)
                for active in [true, false] {
                    let button = QZBoardPaint.confirm(skin, active: active)
                    XCTAssertEqual(button.fill.a, 1)
                    XCTAssertEqual(button.ink.a, 1)
                    XCTAssertGreaterThanOrEqual(QZChoiceDotPage.contrast(button.ink, button.fill), 4.5)
                }
                XCTAssertNotEqual(QZBoardPaint.confirm(skin, active: true).fill, QZBoardPaint.confirm(skin, active: false).fill)
            }
        }
    }
}
