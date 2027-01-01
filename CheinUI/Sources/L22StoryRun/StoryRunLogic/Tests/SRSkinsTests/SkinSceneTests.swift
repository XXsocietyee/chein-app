import SRCore
import XCTest
@testable import SRSkins

final class SkinSceneTests: XCTestCase {
    func testCityReading() throws {
        let chapter = try XCTUnwrap(URL(string: "https://example.invalid/chapter"))
        let topic = try XCTUnwrap(URL(string: "https://example.invalid/cover"))
        let read = SkinScene.Street.reading
        XCTAssertEqual(read(true, chapter, topic), .flat)
        XCTAssertEqual(read(false, chapter, topic), .own(chapter))
        XCTAssertEqual(read(false, nil, topic), .own(topic))
        XCTAssertEqual(read(false, nil, nil), .street)
    }

    func testOnlySurvivalHasWeatherAndEachPaletteIsDifferent() {
        for look in Look.allCases { for p in Palette.allCases { XCTAssertEqual(SkinScene.weather(.of(look, p)) != nil, look == .survival) } }
        let all = Palette.allCases.compactMap { SkinScene.weather(.of(.survival, $0)) }
        XCTAssertEqual(all.filter(\.hasBolt).count, 1); XCTAssertEqual(all.filter(\.hasSun).count, 1); XCTAssertEqual(all.filter(\.hasHaze).count, 1)
        XCTAssertEqual(all.filter { $0.drops > 0 }.count, 2); XCTAssertEqual(all.filter { $0.flakes > 0 }.count, 1)
    }

    func testChanceIsEvenAndSteady() {
        let v = (0..<20000).map(SkinScene.chance)
        XCTAssertEqual(v.reduce(0, +) / 20000, 0.5, accuracy: 0.02)
        for tenth in 0..<10 { XCTAssertEqual(Double(v.filter { Int($0 * 10) == tenth }.count) / 20000, 0.1, accuracy: 0.02) }
        XCTAssertEqual(SkinScene.chance(77), SkinScene.chance(77))
    }

    func testStarsFlyTowardsYouAndStayOnScreen() {
        var seen = 0
        for i in 0..<SkinScene.starCount {
            guard let a = SkinScene.star(i, width: 390, height: 844, time: 100), let b = SkinScene.star(i, width: 390, height: 844, time: 100.1) else { continue }
            seen += 1
            XCTAssert((0...1).contains(a.alpha)); XCTAssertLessThanOrEqual(a.radius, 1.6)
            // 离中心越来越远，除非刚好绕回最远处
            let far = { (s: SkinScene.Star) in hypot(s.x - 195, s.y - 422) }
            if far(b) < far(a) - 0.001 { XCTAssertGreaterThan(far(a), far(b) * 5) }
        }
        XCTAssertGreaterThan(seen, 60)
    }

    func testLightningNeverFlashesMoreThanThreeTimesASecond() {
        var rises: [Double] = [], last = 0.0
        for i in 0..<(600 * 200) {
            let t = Double(i) / 200, level = SkinScene.strike(time: t)?.level ?? 0
            if level > 0.9, last <= 0.9 { rises.append(t) }
            last = level
        }
        XCTAssertGreaterThan(rises.count, 50)
        for t in rises { XCTAssertLessThanOrEqual(rises.filter { $0 >= t && $0 < t + 1 }.count, 3) }
    }

    func testBoltIsTheSameEveryFrame() {
        for id in 0..<20 {
            let a = SkinScene.bolt(id, width: 390, height: 844), b = SkinScene.bolt(id, width: 390, height: 844)
            XCTAssertEqual(a.flatMap { $0.map(\.x) }, b.flatMap { $0.map(\.x) })
            XCTAssertGreaterThan(a[0].last!.y, 844 * 0.9)
        }
    }

    func testStreetPictures() {
        XCTAssertEqual(SkinScene.Street.still(.standard, chapter: 4).lastPathComponent, "city-default-1.jpg")
        XCTAssertEqual(SkinScene.Street.still(.red, chapter: -1).lastPathComponent, "city-red-2.jpg")
        XCTAssertEqual(SkinScene.Street.loop(.blue).lastPathComponent, "city-blue-loop.mp4")
        XCTAssertTrue(SkinScene.Street.credit.contains("Glen Fox"))
    }
}
