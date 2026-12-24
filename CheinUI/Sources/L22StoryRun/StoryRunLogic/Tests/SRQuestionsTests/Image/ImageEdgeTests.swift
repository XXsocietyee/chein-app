import SRCore
import XCTest
@testable import SRQuestions

/// 图片题：示范、旁白、留在故事里的那一圈，最右边也不出屏。
final class ImageEdgeTests: XCTestCase {
    func testTheCircleStaysOnScreen() {
        for width in [320.0, 375, 390, 430] { for look in Look.allCases { for n in 2...6 { for shape in [0.45, 0.75, 1, 4.0 / 3, 2.2] {
            let l = QZImageLayout(ratios: (0..<n).map { $0 % 2 == 0 ? shape : 4.0 / 3 }, context: QZContext(look: look, width: width, top: 122, bottom: width * 1.95))
            for (i, photo) in l.photos.enumerated() { for d in QZLoop.around(photo, i, look: look) {
                XCTAssertGreaterThan(d.x - d.r / 2, 6, "\(width) \(look) \(n) \(shape)"); XCTAssertLessThan(d.x + d.r / 2, width - 6, "\(width) \(look) \(n) \(shape)")
            } }
        } } } }
    }
}
