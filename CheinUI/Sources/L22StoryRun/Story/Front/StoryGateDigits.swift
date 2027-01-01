import CoreText
import Foundation
import SRStory

/// 雾上要写的数字拆成一下一下的点。字形问系统要，同一个数字只算一次。
struct StoryGateDigits {
    let strokes: [StoryGatePoint], width: Double, height: Double
    var writing: Double { StoryGateFog.writing(strokes: strokes.count) }

    @MainActor private static var known: [Int: StoryGateDigits] = [:]

    @MainActor static func of(_ number: Int) -> StoryGateDigits {
        if let hit = known[number] { return hit }
        let made = StoryGateDigits(number)
        known[number] = made
        return made
    }

    private init(_ number: Int) {
        let letters = Array(String(number).utf16)
        guard let font = CTFontCreateUIFontForLanguage(.emphasizedSystem, StoryGateFog.fontSize, nil) else {
            strokes = []; width = 0; height = 0
            return
        }
        var glyphs = [CGGlyph](repeating: 0, count: letters.count), steps = [CGSize](repeating: .zero, count: letters.count)
        CTFontGetGlyphsForCharacters(font, letters, &glyphs, letters.count)
        CTFontGetAdvancesForGlyphs(font, .horizontal, glyphs, &steps, letters.count)
        let shape = CGMutablePath()
        var x: CGFloat = 0
        for (glyph, step) in zip(glyphs, steps) {
            // 字形的 y 朝上，画布的 y 朝下。
            var place = CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: x, ty: 0)
            if let outline = CTFontCreatePathForGlyph(font, glyph, &place) { shape.addPath(outline) }
            x += step.width
        }
        let box = shape.isEmpty ? .zero : shape.boundingBoxOfPath
        width = box.width; height = box.height
        strokes = StoryGateFog.strokes(width: box.width, height: box.height) { shape.contains(CGPoint(x: box.minX + $0.x, y: box.minY + $0.y)) }
    }
}
