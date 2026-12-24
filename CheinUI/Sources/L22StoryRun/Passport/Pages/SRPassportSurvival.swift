import CoreGraphics
import Foundation

private typealias Kit = SRPassportSurvivalKit
private typealias Fig = SRPassportSurvivalFigures

/// 末世的护照：一本传了很多手的临时通行证。帆布封皮、再生黄纸、两色没对准的粗网线、红铅笔、盖重了的红橡皮章。
/// 网页：proto/run/src/fin/book-survival.js。灯、弯、翻页的影子由翻页那边画，这里只有纸和纸上的东西。
struct SRPassportSurvival: SRPassportArt {
    private let spread: SRPassportSurvivalSpread, ink: SRPassportSurvivalInk, paper: SRPassportSurvivalPaper
    /// 空白页前面几面都一样，只算一次；洞也是。
    private let clean: (upper: CGImage, lower: CGImage), hole: CGImage

    init(content: SRPassportContent, page: CGSize, scale: CGFloat) {
        let spread = SRPassportSurvivalSpread(content, page, scale), ink = SRPassportSurvivalInk(spread: spread), hole = SRPassportSurvivalPaper(page: page, scale: scale, seed: spread.seed).hole()
        let old = SRPassportSurvivalPaper(page: page, scale: scale, seed: spread.seed &+ 38)
        func blank(_ upper: Bool) -> CGImage {
            let base = old.sheet(upper: upper, isBack: true), plates = spread.face(upper) { ink.plates(in: $0) }
            return spread.face(upper) { x in
                Kit.put(base, spread.rect(upper), in: x)
                x.setBlendMode(.multiply); x.setAlpha(0.46); Kit.put(plates, spread.rect(upper), in: x)
            }
        }
        clean = (blank(true), blank(false))
        self.spread = spread; self.ink = ink; self.hole = hole
        paper = SRPassportSurvivalPaper(page: page, scale: scale, seed: spread.seed)
    }

    var count: Int { spread.faces.count }

    func sheet(_ index: Int) -> SRPassportSheet {
        switch spread.faces[index] {
        case let .visas(i, upper): return only(upper) { x in visas(i, upper, in: x) }
        case .stops: return only(true) { things(true, in: $0) }
        case .things: return only(false) { things(false, in: $0) }
        case .blank: return only(true) { _ in }
        case .ending: return only(false) { spread.ending(SRPassportSurvivalInk.ink, in: $0) }
        case .photos: return SRPassportSheet(ink: journey(true, isStamped: false, on: ground(true)), stamped: nil, glow: nil, shine: nil)
        case .stamped:
            let base = ground(false)
            return SRPassportSheet(ink: journey(false, isStamped: false, on: base), stamped: journey(false, isStamped: true, on: base), glow: nil, shine: nil)
        }
    }

    /// 在空白页上画。烧穿的是同一个角，背面看它在上边。
    private func only(_ upper: Bool, _ draw: (CGContext) -> Void) -> SRPassportSheet {
        SRPassportSheet(ink: spread.face(upper) { x in
            Kit.put(upper ? clean.upper : clean.lower, spread.rect(upper), in: x)
            x.saveGState(); draw(x); x.restoreGState(); burn(upper, in: x)
        }, stamped: nil, glow: nil, shine: nil)
    }
    private func burn(_ upper: Bool, in x: CGContext) {
        let w = spread.page.width, h = spread.page.height, q = w * 0.2
        x.saveGState(); x.setBlendMode(.destinationOut)
        if upper { x.scaleBy(x: 1, y: -1) }
        Kit.put(hole, CGRect(x: w - q, y: h - q, width: q, height: q), in: x); x.restoreGState()
    }

    /// 走过的每一站盖着一枚，翻过去的就是这一趟。
    private func visas(_ i: Int, _ upper: Bool, in x: CGContext) {
        for v in spread.visas where v.spread == i && v.upper == upper {
            let image = Fig.stamp(stop: v.name, date: spread.content.date, route: spread.content.title, ink: SRPassportSurvivalInk.red, seed: v.seed, side: v.side, scale: spread.scale)
            x.saveGState(); x.translateBy(x: v.at.x, y: v.at.y); x.rotate(by: v.turn); x.setAlpha(v.alpha); x.setBlendMode(.multiply)
            Kit.put(image, CGRect(x: -v.side / 2, y: -v.side / 2, width: v.side, height: v.side), in: x); x.restoreGState()
        }
    }

    /// 纸和印上去的底纹、江、街。
    private func ground(_ upper: Bool) -> CGImage {
        let sheet = paper.sheet(upper: upper, isBack: false), road = ink.road
        let print = spread.face(upper) { x in ink.plates(in: x); ink.marks(in: x); if let road { ink.land(road, upper: upper, in: x) }; ink.hush(in: x) }
        return spread.face(upper) { x in Kit.put(sheet, spread.rect(upper), in: x); x.setBlendMode(.multiply); Kit.put(print, spread.rect(upper), in: x) }
    }
    /// 照片、路线、印那两页。
    private func journey(_ upper: Bool, isStamped: Bool, on base: CGImage) -> CGImage {
        spread.face(upper) { x in
            Kit.put(base, spread.rect(upper), in: x)
            if let road = ink.road { ink.route(road, upper: upper, isStamped: isStamped, in: x) }
            guard !upper else { return ink.cards(in: x) }
            if isStamped { ink.stamp(in: x) }
            ink.pinch(in: x); spread.words(SRPassportSurvivalInk.ink, in: x); spread.code(Kit.rgb(27, 24, 19, 0.84), in: x); burn(false, in: x)
        }
    }

    /// 清点：站牌、纸条、东西、点数，用胶带和回形针固定在纸上。
    private func things(_ upper: Bool, in x: CGContext) {
        let w = spread.page.width, plate = SRPassportSurvivalSpread.Ticket(isPlate: true, paper: Kit.rgb(201, 204, 189), tint: Kit.rgb(96, 104, 84, 0.3), ink: Kit.rgb(42, 47, 38), grounds: [Kit.rgb(57, 68, 58), Kit.rgb(74, 67, 52), Kit.rgb(47, 61, 71)], letters: Kit.rgb(233, 228, 211))
        for (i, thing) in spread.things.enumerated() where thing.upper == upper {
            var r = SRGroundDice(spread.seed &+ 77 &+ UInt32(i)), image: CGImage, z: CGFloat = 0
            switch thing.kind {
            case let .stop(k, isBig): image = spread.ticket(k, isBig: isBig, thing.size, plate); z = isBig ? 5 : 1.6
            case let .echo(rows, step): image = spread.slip(rows, step, thing.size, paper: Kit.rgb(204, 207, 193), rag: 1, ink: SRPassportSurvivalInk.ink); z = 2.2
            case let .item(k): image = ink.print(spread.content.items[k], side: thing.size.width); z = k == 0 ? 4 : 2
            case let .die(k):
                // 印在纸上的点数，不用贴。
                spread.lay(SRPassportSurvivalSpread.dieInk(spread.content.dice[k], side: thing.size.width, color: SRPassportSurvivalInk.ink, seed: spread.seed &+ UInt32(k), scale: spread.scale), thing, 0, in: x)
                continue
            }
            spread.lay(aged(image, thing.size), thing, z, in: x)
            let wide = thing.size.width > w * 0.2, high = thing.size.height
            x.saveGState(); x.translateBy(x: thing.at.x + thing.size.width / 2, y: thing.at.y + high / 2); x.rotate(by: thing.turn * .pi / 180)
            if upper && wide || !upper && i % 3 == 1 { ink.clip(CGPoint(x: thing.size.width * (wide ? 0.24 : -0.16), y: -high / 2 + w * (wide ? 0.036 : 0.03)), w * (wide ? 0.82 : 0.62), 3, in: x) }
            else { ink.tape(CGPoint(x: CGFloat(r.roll() - 0.5) * thing.size.width * 0.12, y: -high / 2 + w * 0.006), CGSize(width: min(thing.size.width * 0.52, w * 0.13), height: w * 0.034), (r.roll() - 0.5) * 9, &r, in: x) }
            x.restoreGState()
        }
    }
    /// 贴久了，跟着纸一起黄。
    private func aged(_ image: CGImage, _ size: CGSize) -> CGImage {
        Kit.picture(size, spread.scale) { x in
            let r = CGRect(origin: .zero, size: size)
            Kit.put(image, r, in: x); x.setBlendMode(.sourceAtop); x.setFillColor(Kit.rgb(176, 128, 62, 0.15)); x.fill(r)
        }
    }

    // MARK: 封面、封底、桌面、章

    /// 封皮比纸宽出一圈：左右和下边各多出页宽的 1.3%。
    private var shell: CGSize { CGSize(width: spread.page.width * 1.026, height: spread.page.height + spread.page.width * 0.013) }

    /// 漏印的白漆：六角、爪印，两边是年份的两半；笔画里留着连版的筋。
    func cover() -> CGImage {
        let w = spread.page.width, z = w * 0.150, white = Kit.rgb(255, 255, 255), size = shell, year = String(spread.content.date.prefix { $0.isNumber })
        return paper.cloth(size, mask: Kit.picture(size, spread.scale) { x in
            x.translateBy(x: size.width / 2, y: size.height / 2); x.setFillColor(white); x.setStrokeColor(white)
            x.setLineWidth(w * 0.017); Kit.trace(Fig.hexagon(.zero, z), close: true, in: x); x.strokePath(); Fig.paw(CGPoint(x: 0, y: w * 0.004), z * 0.56, in: x)
            for (part, side) in [(String(year.prefix(2)), -1), (String(year.dropFirst(2)), 1)] as [(String, CGFloat)] {
                Kit.write(part, w * 0.165, Kit.bold, white, at: CGPoint(x: side * w * 0.305, y: w * 0.06), align: 0.5, in: x)
            }
            x.setBlendMode(.destinationOut)
            for at in [-0.357, -0.253, 0.253, 0.357] as [CGFloat] { x.fill(CGRect(x: (at - 0.0045) * w, y: -w * 0.2, width: w * 0.009, height: w * 0.4)) }
            for i in 0..<3 {
                x.saveGState(); x.rotate(by: CGFloat(i) * .pi / 3)
                for y in [-1.2, 0.84] as [CGFloat] { x.fill(CGRect(x: -w * 0.0055, y: y * z, width: w * 0.011, height: z * 0.36)) }
                x.restoreGState()
            }
        })
    }
    func back() -> CGImage { paper.cloth(shell, mask: nil) }
    func desk(_ size: CGSize) -> CGImage { paper.tin(size) }
    func seal() -> CGImage { SRPassportSurvivalSeal.picture(spread.page.width * Fig.seal.r * 2 * 200 / 144, spread.scale) }
}
