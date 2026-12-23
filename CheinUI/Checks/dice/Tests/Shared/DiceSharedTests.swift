import XCTest
@testable import L22StoryRun

final class DiceSharedTests: XCTestCase {
    func testLooksPalettesAndCaps() {
        XCTAssertEqual(DGLook.allCases.map(\.rawValue), ["stardust", "paper", "survival", "cyber"])
        XCTAssertEqual(DGPalette.standard.rawValue, "default")
        XCTAssertEqual(DGStat.allCases.map(\.cap), [5, 10, 5])
        XCTAssertEqual(DGPetClip.allCases.count, 13)
    }

    /// 屏幕 → 地面 → 屏幕，要回到原处。
    func testCameraRoundTrip() {
        for size in [(375.0, 667.0), (390, 844), (402, 874), (440, 956)] {
            let camera = DGCamera(width: size.0, height: size.1)
            for ratio in [0.4, 0.57, 0.93] {
                let y = camera.line(ratio)
                let p = camera.project(DGGround(distance: camera.distance(atScreenY: y), x: 0))
                XCTAssertEqual(p.y, y, accuracy: 0.001)
                XCTAssertEqual(p.x, size.0 / 2, accuracy: 0.001)
            }
        }
    }

    func testRandomRepeats() {
        var a = DGRandom(seed: 7), b = DGRandom(seed: 7)
        XCTAssertEqual((0..<20).map { _ in a.next() }, (0..<20).map { _ in b.next() })
    }
}
