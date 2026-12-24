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

    var count: Int { SRPassportSurvivalSpread.count }

    func sheet(_ index: Int) -> SRPassportSheet {
        let face = spread.face(at: index), upper = face.upper
        switch face.kind {
        case let .visas(i): return only(upper) { visas(i, upper, in: $0) }
        case .journey:
            let base = ground(upper)
            return SRPassportSheet(ink: journey(upper, isStamped: false, on: base), stamped: upper ? nil : journey(upper, isStamped: true, on: base), glow: nil, shine: nil)
        case .ending where !upper: return only(upper) { spread.ending(SRPassportSurvivalInk.ink, in: $0) }
        case .tally where !upper: return only(upper) { found(in: $0) }
        default: return only(upper) { _ in }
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
    /// 路线和印那两页。
    private func journey(_ upper: Bool, isStamped: Bool, on base: CGImage) -> CGImage {
        spread.face(upper) { x in
            Kit.put(base, spread.rect(upper), in: x)
            if let road = ink.road { ink.route(road, upper: upper, isStamped: isStamped, in: x) }
            guard !upper else { return }
            if isStamped { ink.stamp(in: x) }
            ink.pinch(in: x); spread.words(SRPassportSurvivalInk.ink, in: x); spread.code(Kit.rgb(27, 24, 19, 0.84), in: x); spread.credit(ink.road, Kit.rgb(27, 24, 19, 0.7), in: x); burn(false, in: x)
        }
    }

    /// 清点：纸条用胶带固定，点数直接印在纸上。
    private func found(in x: CGContext) {
        for thing in spread.things {
            switch thing.kind {
            case let .echo(rows, step):
                let slip = spread.slip(rows, step, thing.size, paper: Kit.rgb(204, 207, 193), rag: 1, ink: SRPassportSurvivalInk.ink)
                spread.lay(slip, thing, 2.2, in: x)
                var r = SRGroundDice(spread.seed &+ 77)
                ink.tape(CGPoint(x: thing.at.x + thing.size.width / 2, y: thing.at.y + spread.page.width * 0.006), CGSize(width: spread.page.width * 0.13, height: spread.page.width * 0.034), 2, &r, in: x)
            case let .die(k):
                spread.lay(SRPassportSurvivalSpread.dieInk(spread.content.dice[k], side: thing.size.width, color: SRPassportSurvivalInk.ink, seed: spread.seed &+ UInt32(k), scale: spread.scale), thing, 0, in: x)
            }
        }
    }

    // MARK: 会落下来的单件，影子和位置归翻页那边

    /// 贴在上页的照片，0 和 1；没有就是 nil。
    func photo(_ index: Int, _ size: CGSize) -> CGImage? { ink.photo(index, size) }
    /// 走过的一站：磨旧的铁皮站牌；没有照片就排站名。最后那块大的写站名和第几站。
    func stop(_ index: Int, _ size: CGSize) -> CGImage {
        let isBig = size.width > spread.page.width * 0.25
        let plate = SRPassportSurvivalSpread.Ticket(isPlate: true, paper: Kit.rgb(201, 204, 189), tint: Kit.rgb(96, 104, 84, 0.3), ink: Kit.rgb(42, 47, 38), grounds: [Kit.rgb(57, 68, 58), Kit.rgb(74, 67, 52), Kit.rgb(47, 61, 71)], letters: Kit.rgb(233, 228, 211))
        return ink.fixed(spread.ticket(index, isBig: isBig, size, plate), size, index, isClip: isBig)
    }
    func item(_ index: Int, _ size: CGSize) -> CGImage { ink.fixed(ink.print(spread.content.items[index], side: size.width), size, index + 1, isClip: index == 1) }

    // MARK: 封面、封底、桌面、章

    /// 封皮左右和下边各比纸多出页宽的 1.3%，顶边是中缝。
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
    /// 边长是印的半径的 2.1 倍，翻页那边就按这么大放。
    func seal() -> CGImage { SRPassportSurvivalSeal.picture(spread.page.width * Fig.seal.r * 2.1, spread.scale) }
}
