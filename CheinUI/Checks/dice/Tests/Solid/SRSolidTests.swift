import XCTest
@testable import L22StoryRun

/// 实心材质只算数的那一层。逐层的数由 node/Solid.mjs 和小程序对。
final class SRSolidTests: XCTestCase {
    private let finishes = DGLook.allCases.map { SRSolidTone.Finish.look($0) }

    func testFourLooksDiffer() {
        for stat in DGStat.allCases { for isLight in [false, true] {
            let all = finishes.map { SRSolidTone.stack(stat, $0, isLight: isLight) }
            for i in all.indices { for j in all.indices where i < j { XCTAssertNotEqual(all[i], all[j], "\(stat) \(isLight) \(i) \(j)") } }
        } }
    }
    func testNoOutline() {
        // 描边只用来做外面的光和影子，都很淡；条里的一格一层都没有。
        for stat in DGStat.allCases { for isLight in [false, true] { for look in DGLook.allCases {
            for layer in SRSolidTone.stack(stat, .look(look), isLight: isLight) where layer.halo > 0 { XCTAssertLessThan(layer.alpha ?? 1, 0.5) }
            XCTAssertTrue(SRSolidTone.cell(stat, look, isLight: isLight).allSatisfy { $0.halo == 0 })
        } } }
    }
    func testInsideBox() {
        // 光和影子不出小图的边。
        let room = (SRSolidTone.box - SRSolidTone.long) / 2
        for stat in DGStat.allCases { for isLight in [false, true] { for finish in finishes + [.lit] {
            for layer in SRSolidTone.stack(stat, finish, isLight: isLight) where layer.halo > 0 {
                XCTAssertLessThanOrEqual(layer.halo / 2 + max(abs(layer.x), abs(layer.y)), room)
            }
        } } }
    }
    func testHandleKeepsNoRing() {
        for look in DGLook.allCases where look != .cyber {
            let layers = SRSolidTone.handle(ink: "#1f1c18", look: look, isLight: true)
            XCTAssertFalse(layers.isEmpty)
            XCTAssertFalse(layers.contains { $0.color == .white && $0.halo == 0 })
        }
    }
    func testFigureContrast() {
        // 浅色外观的大数字不描边，也有 3 倍对比。
        for look in DGLook.allCases { for palette in DGPalette.allCases {
            let tone = SRGroundTone.make(look: look, palette: palette)
            guard tone.isLight else { continue }
            for stat in DGStat.allCases {
                let number = SRSolidTone.figure(stat, isLight: true)
                for back in [tone.sky, tone.ground] { XCTAssertGreaterThanOrEqual(number.contrast(with: SRGroundRGB(hex: back)), 3, "\(look) \(palette) \(stat)") }
            }
        } }
    }
}
