import XCTest
@testable import L22StoryRun

final class SRPetDyeTests: XCTestCase {
    private let pet = DGGround(distance: 39, x: -2.5), blue = (color: SIMD3<Double>(0.4, 0.45, 0.5), shine: 0.7)

    /// 颜色先提到最亮再用，多亮只看那颗自己的灯。
    func testLampTakesItsColourFromTheDie() {
        let l = SRPetDye.Lamp.make(place: DGVec3(5.5, 2.2, -34), light: blue, size: 1, gain: SRPetDye.his, pet: pet)
        XCTAssertEqual(l.color.z, 1, accuracy: 1e-9)
        XCTAssertEqual(l.color.x, 0.8, accuracy: 1e-9)
        XCTAssertGreaterThan(l.power, 0)
        XCTAssertEqual(SRPetDye.Lamp.make(place: l.place, light: (blue.color, 0), size: 1, gain: 2.4, pet: pet).power, 0)
        XCTAssertEqual(SRPetDye.Lamp.make(place: l.place, light: blue, size: 0, gain: 2.4, pet: pet).power, 0)
    }

    /// 输的红光也染，而且更重。
    func testRedIsHeavier() {
        func power(_ c: SIMD3<Double>) -> Double { SRPetDye.Lamp.make(place: DGVec3(0, 1.6, -14), light: (c, 0.5), size: 1, gain: SRPetDye.mine, pet: pet).power }
        XCTAssertGreaterThan(power(SIMD3(1, 0.29, 0.24)), power(SIMD3(1, 0.41, 0.24)) * 1.5)
    }

    /// 浅的地上只暗一点点，城市一直按深的算。
    func testDarkFollowsTheGround() {
        XCTAssertEqual(SRPetDye.dark(look: .stardust, ground: "#131416"), 0.26)
        XCTAssertEqual(SRPetDye.dark(look: .stardust, ground: "#e6e8eb"), 0.06)
        XCTAssertEqual(SRPetDye.dark(look: .cyber, ground: "#ffffff"), 0.26)
    }
}
