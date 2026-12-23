import XCTest
@testable import L22StoryRun

final class SRPetModeLookTests: XCTestCase {
    func testEveryColourSetIsReadable() {
        for look in DGLook.allCases { for palette in DGPalette.allCases {
            let c = SRPetModeColors(.make(look: look, palette: palette)), name = "\(look) \(palette)"
            XCTAssertGreaterThanOrEqual(c.ink.contrast(with: c.ground), 4.5, name)
            XCTAssertGreaterThanOrEqual(c.ink.contrast(with: c.panel), 4.5, name)
            XCTAssertGreaterThanOrEqual(c.accent.contrast(with: c.ground), 3, name)
        } }
    }
    func testEveryThingAndPartHasADrawing() {
        for thing in SRPetModeThing.allCases {
            let art = SRPetModeArt.of(thing), text = SRPetModeArt.text(thing)
            XCTAssertEqual(art.strokes.count, text.split(separator: ";").filter { !$0.hasPrefix("@") }.count, "\(thing) 有一笔没认出来")
            if thing.size.spin != nil { XCTAssertTrue(art.strokes.contains { $0.move == .spin }, "\(thing)") }
            if thing.size.hand != nil { XCTAssertTrue(art.strokes.contains { $0.move == .hand }, "\(thing)") }
        }
        for part in SRPetModePart.allCases { XCTAssertEqual(SRPetModeArt.of(part).strokes.count, SRPetModeArt.text(part).split(separator: ";").count, "\(part)") }
        XCTAssertTrue(SRPetModeArt("乱写;r;r b 1").strokes.isEmpty)
    }
    func testMaterials() { for look in DGLook.allCases { XCTAssertEqual(SRPetModeMaterial.all(look).count, 3) } }
}
