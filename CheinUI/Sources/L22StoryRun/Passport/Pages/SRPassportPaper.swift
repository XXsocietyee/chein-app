import CoreGraphics
import Foundation
import SRCore
import SwiftUI

/// 纸本的护照，照网页 book.js：淡虹彩的纸、满页的细波浪、扭索花、一种深靛的墨、木章印。
struct SRPassportPaper: SRPassportArt {
    private typealias Kit = SRPassportPaperKit
    private typealias Ink = SRPassportPaperInk
    private typealias Things = SRPassportPaperThings

    private let t: SRPassportContent, W: Double, H: Double, scale: Double, seed: Int
    private let visas: [SRPassportPaperKit.Visa], trail: [CGPoint]
    private static let ink = SIMD3(0.122, 0.176, 0.667)
    private var ink: CGColor { Kit.rgb(Self.ink.x * 255, Self.ink.y * 255, Self.ink.z * 255) }

    init(content: SRPassportContent, page: CGSize, scale: CGFloat) {
        // 线索条上的楷体要先登记
        _ = SkinFont.body(.paper)
        t = content.downward; W = Double(page.width); H = Double(page.height); self.scale = Double(scale)
        seed = Kit.seed(content.title); visas = Kit.visas(t, W, H); trail = Kit.trail(t, W, H)
    }

    /// 双数是上面那面，单数是下面那面。六个跨页盖着走过的站，然后是照片和章、空白、结局、清点。
    let count = 20

    func sheet(_ index: Int) -> SRPassportSheet {
        let up = index % 2 == 0
        switch index / 2 {
        case Kit.visaSpreads: return main(up)
        case Kit.visaSpreads + 2 where !t.ending.isEmpty: return last(up)
        case Kit.visaSpreads + 3: return bag(up)
        default: return visa(index / 2, up)
        }
    }

    // MARK: 每一页

    private func visa(_ spread: Int, _ up: Bool) -> SRPassportSheet {
        let c = paper(up)
        Ink.marks(c, W, H) { _, _ in false }
        c.setBlendMode(.normal)
        for v in visas where v.spread == spread && v.isUp == up {
            let image = SRPassportPaperStamp.image(stop: v.name, date: t.date, route: t.title, ink: Self.ink, seed: v.seed, side: v.size, scale: scale)
            Kit.keep(c) {
                c.translateBy(x: v.x, y: v.y); c.rotate(by: v.turn); c.setAlpha(v.alpha)
                Kit.picture(c, image, CGRect(x: -v.size / 2, y: -v.size / 2, width: v.size, height: v.size))
            }
        }
        return finish(c, up)
    }

    private func main(_ up: Bool) -> SRPassportSheet {
        let at = Kit.sealAt, x = at.x * W, y = at.y * H, r = at.r * W
        func page(_ isStamped: Bool) -> CGContext {
            let c = paper(up)
            Ink.road(c, t, trail, W, H, scale, ink, isStamped: isStamped)
            if !up { Ink.flower(c, W, H, scale) }
            Ink.marks(c, W, H) { a, b in
                let isWords = a < W * 0.45 && b > H * 0.1 && b < H * 0.76, isDie = a > W * 0.85 && b > H * 0.6, isSeal = hypot(a - x, b - y) < r + W * 0.012
                return b > 0 && (isWords || isDie || isSeal || b > H * 0.83)
            }
            c.setBlendMode(.normal)
            if up { return c }
            if isStamped { Kit.picture(c, printed(), CGRect(x: x - r / 0.96, y: y - r / 0.96, width: r / 0.48, height: r / 0.48)) } else { SRPassportPaperStamp.ghost(c, x, y, r, ink, scale) }
            Ink.gem(c, t, W, H, scale)
            Kit.words(c, t, W, H, ink)
            // 网页是 0.6，在浅纸上只有 3.3 倍，小字要 4.5
            Kit.code(c, t, W, H, ink.copy(alpha: 0.8)!)
            return c
        }
        var sheet = finish(page(false), up, hasFlower: !up)
        if !up { sheet.stamped = Ink.spine(page(true), W, H, scale, up) }
        return sheet
    }

    private func bag(_ up: Bool) -> SRPassportSheet {
        let c = paper(up)
        Ink.marks(c, W, H) { _, _ in false }
        c.setBlendMode(.normal)
        if !up { Things.found(c, t, W, H, scale, seed, Self.ink) }
        return finish(c, up)
    }

    /// 上面一朵花托着徽章，下面是结局原文。
    private func last(_ up: Bool) -> SRPassportSheet {
        let c = paper(up)
        Ink.marks(c, W, H) { a, b in b > 0 && a < W * 0.97 && b > H * 0.08 && b < H * 0.94 }
        Ink.rose(c, W * 0.5, -H * 0.5, W * 0.078, W * 0.30, scale)
        c.setBlendMode(.normal)
        if !up { Kit.ending(c, t.ending, W, H, ink, ink) }
        return finish(c, up)
    }

    /// 纸和满页的波浪，后面的线都一层层压深。
    private func paper(_ up: Bool) -> CGContext {
        let c = Kit.canvas(W, H, scale)
        Ink.sheet(c, W, H, scale, up)
        if up { c.translateBy(x: 0, y: H) }
        c.setBlendMode(.multiply)
        Ink.waves(c, W, H, scale, seed + 7, Kit.gradient([(0, Kit.rgb(138, 112, 214, 0.15)), (0.38, Kit.rgb(84, 146, 214, 0.15)), (0.62, Kit.rgb(72, 170, 168, 0.15)), (0.84, Kit.rgb(112, 172, 118, 0.15)), (1, Kit.rgb(196, 156, 92, 0.15))]),
                  from: CGPoint(x: 0, y: H * 0.3), to: CGPoint(x: W, y: -H * 0.3))
        return c
    }

    private func finish(_ c: CGContext, _ up: Bool, hasFlower: Bool = false) -> SRPassportSheet {
        SRPassportSheet(ink: Ink.spine(c, W, H, scale, up), stamped: nil, glow: nil, shine: Ink.shine(W, H, scale, seed + 7, up, hasFlower: hasFlower))
    }

    // MARK: 会落下来的单件，影子和位置归翻书的那边

    /// 贴在上面那页的照片，0 和 1；没有就是 nil。
    func photo(_ index: Int, _ size: CGSize) -> CGImage? {
        let all = Kit.photos(t)
        guard all.indices.contains(index) else { return nil }
        return Things.print(all[index], size, W, scale)
    }
    /// 走过的一站：带齿孔的小邮票；没有照片就排站名。最后那枚大的写站名和第几站。
    func stop(_ index: Int, _ size: CGSize) -> CGImage { Things.stub(t, index, size, scale, seed) }
    func item(_ index: Int, _ size: CGSize) -> CGImage { Things.rubbing(t.items[index], Double(size.width), scale, seed + index) }

    // MARK: 章、封皮、桌面

    /// 木柄邮戳：座、颈、柄三件排在一张里，翻页那边一件件放。
    func seal() -> CGImage { SRPassportPaperSeal.picture() }
    /// 木章印下去的那一枚，透明底；正中压在下面那面的 (0.683 W, 0.455 H)，边长是 0.46875 W。
    private func printed() -> CGImage {
        SRPassportPaperStamp.image(stop: t.stops.last?.name ?? "", date: t.date, route: t.title, ink: Self.ink, seed: seed, side: Kit.sealAt.r * 2 * W / 0.96, scale: scale)
    }
    /// 封皮四边比纸多出 0.013 W，靠中缝那边不多；顶边是中缝。
    func cover() -> CGImage { Ink.cover(t, W, H, scale, seed, hasFlower: true) }
    func back() -> CGImage { Ink.cover(t, W, H, scale, seed, hasFlower: false) }
    func desk(_ size: CGSize) -> CGImage { SRPassportPaperDesk.draw(t, Double(size.width), Double(size.height), scale, seed) }
}
