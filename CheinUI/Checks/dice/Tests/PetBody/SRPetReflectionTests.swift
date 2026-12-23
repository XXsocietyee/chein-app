import XCTest
@testable import L22StoryRun

final class SRPetReflectionTests: XCTestCase {
    func testOnlyOnWetGround() {
        XCTAssertTrue(SRPetReflection.strips(time: 1, wet: 0).isEmpty)
        XCTAssertTrue(SRPetReflection.strips(time: 1, wet: 0.3).isEmpty)
        XCTAssertFalse(SRPetReflection.strips(time: 1, wet: 0.45).isEmpty)
    }
    func testStripsJoinUpFadeAndStaySmooth() {
        for i in 0..<200 {
            let s = SRPetReflection.strips(time: Double(i) * 0.05, wet: 1)
            XCTAssertEqual(s[0].low, 0); XCTAssertEqual(s.last!.high, 1 - SRPetPlace.foot, accuracy: 1e-9)
            for (a, b) in zip(s, s.dropFirst()) {
                XCTAssertEqual(a.high, b.low, accuracy: 1e-12); XCTAssertGreaterThan(a.alpha, b.alpha)
                XCTAssertLessThan(abs(a.shift - b.shift) * 170, 0.9)   // 最大的宠物一格宽约 170 点，相邻两条错开不到一个点
            }
        }
    }
    func testStillWaterWhenMotionIsReduced() {
        XCTAssertEqual(SRPetReflection.strips(time: 1, wet: 1, still: true), SRPetReflection.strips(time: 9, wet: 1, still: true))
        XCTAssertNotEqual(SRPetReflection.strips(time: 1, wet: 1), SRPetReflection.strips(time: 2, wet: 1))
    }
}
