import XCTest

enum CaptureContrast {
    static func hasDetail(_ pixels: some Collection<UInt8>) -> Bool {
        guard let low = pixels.min(), let high = pixels.max(), high - low >= 32 else { return false }
        let midpoint = low + (high - low) / 2
        let dark = pixels.reduce(0) { $0 + ($1 < midpoint ? 1 : 0) }
        let minimum = max(2, pixels.count / 200)
        return min(dark, pixels.count - dark) >= minimum
    }
}

final class CaptureContrastTests: XCTestCase {
    func testRejectsBlankAndIsolatedNoise() {
        XCTAssertFalse(CaptureContrast.hasDetail([]))
        XCTAssertFalse(CaptureContrast.hasDetail([UInt8](repeating: 255, count: 1000)))
        XCTAssertFalse(CaptureContrast.hasDetail([UInt8](repeating: 0, count: 999) + [255]))
        XCTAssertFalse(CaptureContrast.hasDetail([80, 100, 80, 100]))
    }

    func testAcceptsLightAndDarkPages() {
        for background: UInt8 in [0, 255] {
            let ink = [UInt8](repeating: 255 - background, count: 50)
            XCTAssertTrue(CaptureContrast.hasDetail([UInt8](repeating: background, count: 950) + ink))
        }
    }
}
