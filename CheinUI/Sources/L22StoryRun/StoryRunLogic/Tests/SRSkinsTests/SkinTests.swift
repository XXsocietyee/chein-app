import Foundation
import SRCore
import XCTest
@testable import SRSkins

final class SkinTests: XCTestCase {
    private var all: [Skin] { Look.allCases.flatMap { look in Palette.allCases.map { Skin.of(look, $0) } } }
    private func name(_ s: Skin) -> String { s.look.rawValue + "/" + s.palette.rawValue }

    func testTwentyDifferentSkins() {
        XCTAssertEqual(all.count, 20)
        for (i, a) in all.enumerated() {
            for b in all[(i + 1)...] {
                // 名字不算，颜色本身也得不一样
                XCTAssertFalse(a.ground == b.ground && a.ink == b.ink, "\(name(a)) \(name(b))")
                XCTAssertNotEqual(a.die, b.die, "\(name(a)) \(name(b))")
            }
        }
    }

    func testTextReadsOnItsGround() {
        for s in all {
            XCTAssertGreaterThanOrEqual(contrast(s.ink, s.ground), 4.5, name(s))
            XCTAssertGreaterThanOrEqual(contrast(s.ink, s.panel), 4.5, name(s))
            XCTAssertGreaterThanOrEqual(contrast(s.dim, s.ground), 4.5, name(s))
            for b in [s.primary, s.secondary, s.proceed] { XCTAssertGreaterThanOrEqual(contrast(b.ink, b.fill), 4.5, name(s)) }
        }
    }

    /// 对、错、提示写成字：浅底六套加深，纸本蓝按故事页真正的底算；其余十四套和发光用的一样。
    func testRightWrongHintWordsRead() {
        let light = all.filter(\.isLight)
        XCTAssertEqual(Set(light.map(name)), ["stardust/white", "paper/red", "paper/yellow", "paper/blue", "paper/white", "survival/white"])
        for s in light {
            let ground = s.look == .paper && s.palette == .blue ? RGBA(0xb08c62) : s.ground
            for c in [s.textRight, s.textWrong, s.textHint] { XCTAssertGreaterThanOrEqual(contrast(c, ground), 4.5, name(s)) }
            XCTAssertEqual(s.right, RGBA(0x34c759)); XCTAssertEqual(s.wrong, RGBA(0xff453a)); XCTAssertEqual(s.hint, RGBA(0xb8842b))
        }
        for s in all where !s.isLight { XCTAssertEqual([s.textRight, s.textWrong, s.textHint], [s.right, s.wrong, s.hint], name(s)) }
    }

    /// 网页自己就不到 3:1 的三处，等业主定，先照网页。改好一处就要从这里删掉一处，多出一处也会失败。
    func testDieNumbersReadOnTheDie() {
        let known: Set = ["stardust/default 掷之前", "paper/blue 没过", "survival/blue 没过"]
        var low: Set<String> = []
        for s in all {
            for (when, die) in [("掷之前", s.die), ("过了", s.dieWon), ("没过", s.dieLost)] where contrast(die.number, die.body) < 3 {
                low.insert(name(s) + " " + when)
            }
        }
        XCTAssertEqual(low, known)
    }

    func testOnlyFiveLuckIsGold() throws {
        for s in all {
            XCTAssertEqual(s.glow.lucky.count, 5, name(s))
            XCTAssertNil(s.glow.luckyFace(0))
            XCTAssertEqual(s.glow.luckyFace(5), s.glow.lucky[4])
            XCTAssertEqual(s.glow.luckyFace(9), s.glow.lucky[4])
            let faces = try (1...5).map { try XCTUnwrap(s.glow.luckyFace($0)) }
            for i in 1..<5 { XCTAssertGreaterThan(luminance(faces[i]), luminance(faces[i - 1]), name(s)) }
            // 色相，60° 记作 1：铜到橙都在 0.5 以下，金在 0.6 以上
            func hue(_ c: RGBA) -> Double { (c.g - c.b) / (c.r - c.b) }
            for face in faces.prefix(4) { XCTAssertLessThan(hue(face), 0.5, name(s)) }
            XCTAssertGreaterThan(hue(faces[4]), 0.6, name(s))
        }
    }

    func testEachLookHasItsOwnMaterial() {
        for s in all {
            switch (s.look, s.material) {
            case (.stardust, .dust), (.paper, .paper), (.survival, .pulse), (.cyber, .tube): break
            default: XCTFail(name(s))
            }
            XCTAssertEqual(s.sheet != nil, s.look == .paper, name(s))
        }
    }

    // MARK: 和网页逐项比

    func testEveryValueMatchesTheWebPage() throws {
        // 测试目标没登记资源，直接按源码位置读
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Resources/web-skins.json")
        let web = try JSONDecoder().decode(Web.self, from: Data(contentsOf: file)).skins
        XCTAssertEqual(web.count, 20)
        for w in web {
            let look = try XCTUnwrap(Look(rawValue: w.look)), palette = try XCTUnwrap(Palette(rawValue: w.palette))
            let s = Skin.of(look, palette), n = name(s), g = s.glow, f = s.floor
            let mine: [String: RGBA] = [
                "ground": s.ground, "ink": s.ink, "dim": s.dim, "line": s.line, "accent": s.accent, "right": s.right, "wrong": s.wrong,
                "mute": s.mute, "accent2": s.accent2, "glass": s.glass, "card": s.card, "panel": s.panel, "control": s.control,
                "primaryFill": s.primary.fill, "primaryInk": s.primary.ink, "secondaryFill": s.secondary.fill, "secondaryInk": s.secondary.ink,
                "proceedFill": s.proceed.fill, "proceedInk": s.proceed.ink, "veil": s.veil, "hint": s.hint,
                "unlit": g.number, "idle": g.idle, "won": g.won, "lost": g.lost, "crit": g.crit, "luckyShine": g.luckyShine,
                "floorBase": f.base, "floorLit": f.lit, "floorInk": f.ink,
            ]
            XCTAssertEqual(Set(mine.keys), Set(w.colors.keys), n)
            for (key, value) in w.colors { XCTAssertEqual(mine[key], try color(value), "\(n) \(key)") }
            for (when, die, theirs) in [("die", s.die, w.die), ("dieWon", s.dieWon, w.dieWon), ("dieLost", s.dieLost, w.dieLost)] {
                XCTAssertEqual([die.body, die.number, die.edge, die.facet, die.outline],
                               try [theirs.body, theirs.number, theirs.edge, theirs.facet, theirs.outline].map(color), "\(n) \(when)")
            }
            XCTAssertEqual(g.lucky, try w.lucky.map(color), n)
            XCTAssertEqual(s.sky, try w.sky.map(color), n)
            XCTAssertEqual(g.shade, w.shade, n)
            XCTAssertEqual(s.isLight, w.isLight, n)
            XCTAssertEqual(f.isLight, w.floor.isLight, n)
            XCTAssertEqual([f.pool, f.wet, f.rain, f.snow, f.sun, f.neon], [w.floor.pool, w.floor.wet, w.floor.rain, w.floor.snow, w.floor.sun, w.floor.neon], n)
            guard let sheet = s.sheet, let page = w.sheet else { XCTAssertEqual(s.sheet == nil, w.sheet == nil, n); continue }
            XCTAssertEqual([sheet.fibre, sheet.fibreLight], try [page.fibre, page.fibreLight].map(color), n)
            XCTAssertEqual([sheet.length.lowerBound, sheet.length.upperBound], page.length, n)
            XCTAssertEqual([sheet.alpha.lowerBound, sheet.alpha.upperBound], page.alpha, n)
            XCTAssertEqual([sheet.count, sheet.gold, sheet.specks], [page.count, page.gold, page.specks], n)
            XCTAssertEqual([sheet.isRuled, sheet.isFoxed], [page.isRuled, page.isFoxed], n)
        }
    }

    // MARK: 工具

    private struct Web: Decodable {
        struct Die: Decodable { var body: String, number: String, edge: String, facet: String, outline: String }
        struct Floor: Decodable { var pool: Double, isLight: Bool, wet: Double, rain: Double, snow: Double, sun: Double, neon: Double }
        struct Sheet: Decodable {
            var fibre: String, fibreLight: String, count: Int, length: [Double], alpha: [Double], gold: Int, specks: Int, isRuled: Bool, isFoxed: Bool
        }
        struct Item: Decodable {
            var look: String, palette: String, isLight: Bool, colors: [String: String], die: Die, dieWon: Die, dieLost: Die
            var lucky: [String], shade: Double, floor: Floor, sky: [String], sheet: Sheet?
        }
        var skins: [Item]
    }

    private func color(_ text: String) throws -> RGBA {
        let parts = text.split(separator: " ")
        return RGBA(try XCTUnwrap(UInt32(parts[0], radix: 16)), parts.count > 1 ? try XCTUnwrap(Double(parts[1])) : 1)
    }

    private func luminance(_ c: RGBA) -> Double {
        func linear(_ v: Double) -> Double { v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear(c.r) + 0.7152 * linear(c.g) + 0.0722 * linear(c.b)
    }

    private func contrast(_ a: RGBA, _ b: RGBA) -> Double {
        let x = luminance(a), y = luminance(b)
        return (max(x, y) + 0.05) / (min(x, y) + 0.05)
    }
}
