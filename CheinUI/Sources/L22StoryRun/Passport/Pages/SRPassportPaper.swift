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
    private let book: SRPassportBook, trail: [CGPoint]
    private static let ink = SIMD3(0.122, 0.176, 0.667)
    private var ink: CGColor { Kit.rgb(Self.ink.x * 255, Self.ink.y * 255, Self.ink.z * 255) }

    init(content: SRPassportContent, page: CGSize, scale: CGFloat) {
        // 线索条上的楷体要先登记
        _ = SkinFont.body(.paper)
        t = content.downward; W = Double(page.width); H = Double(page.height); self.scale = Double(scale)
        seed = Kit.seed(content.title); book = content.book; trail = Kit.trail(t, W, H)
    }

    /// 双数是上面那面，单数是下面那面。先是各站，再是照片和章，最后是清点。
    var count: Int { book.count }

    func sheet(_ index: Int) -> SRPassportSheet {
        let up = index % 2 == 0
        return book.isTally(index) ? bag(up) : book.isSeal(index) ? main(up) : visit(index, up)
    }

    // MARK: 每一页

    /// 走过的站：图照钞票的雕线印进纸里，一直印到纸边，靠字的那头化开；站名是墨印的，旁边盖着那一站的木章。没有图就贴一枚印着站名的大邮票。
    private func visit(_ index: Int, _ up: Bool) -> SRPassportSheet {
        let places = t.places(index, W, H), side = book.front[index]
        return finish(printed(up, over: places.flatMap { [$0.picture, $0.name, $0.time, $0.stamp].compactMap { $0 } }) { c in
            for p in places {
                let salt = seed + (p.stop + 1) * 7
                if let b = p.picture, let image = t.visited(p.stop).image {
                    engrave(c, image, SRPassportPlaces.bleed(b, side, width: W, height: H), side, salt)
                } else if let b = p.picture {
                    let turn = p.name == nil ? 0 : p.turn * 0.12
                    stick(c, Things.postage(t.name(p.stop), CGSize(width: b.width, height: b.height), W, scale, salt, max(0, p.stop)), b, turn)
                }
                if let b = p.name { Kit.lines(c, t.name(p.stop), b, p.most, .black, ink) }
                if let b = p.time { Kit.lines(c, t.visited(p.stop).day, b, W * 0.036, .medium, ink) }
                if let b = p.stamp {
                    let words = t.engraving(p.stop, side: b.width, W), image = SRPassportPaperStamp.image(stop: words.stop, date: t.date, route: words.route, ink: Self.ink, seed: salt, side: b.width, scale: scale)
                    Kit.keep(c) { c.translateBy(x: b.midX, y: b.midY); c.rotate(by: p.turn); c.setAlpha(0.9); Kit.picture(c, image, CGRect(x: -b.width / 2, y: -b.height / 2, width: b.width, height: b.height)) }
                }
            }
        }, up)
    }
    /// 走过的那条线：钢笔画的，起点空心，线头落在最后一站那张雕线的图上。
    private func walk(_ up: Bool) -> CGContext {
        let g = t.walk(W, H), names = t.walkedNames
        return printed(up, over: g.dots.map(\.name) + [g.picture, g.caption].compactMap { $0 }) { c in
            Kit.keep(c) { c.setLineCap(.round); c.setLineJoin(.round); Kit.stroke(c, Kit.path(g), ink, W * 0.0042) }
            for (i, d) in g.dots.enumerated() {
                Kit.fill(c, Kit.ring(d.x, d.y, W * 0.0085), i == 0 ? Kit.rgb(238, 243, 253) : ink)
                if i == 0 { Kit.stroke(c, Kit.ring(d.x, d.y, W * 0.0085), ink, W * 0.0042) }
                Kit.lines(c, names[i], d.name, g.most, .black, ink, align: 0.5)
            }
            if let b = g.caption { Kit.lines(c, names[names.count - 1], b, W * 0.045, .black, ink, align: 0.5) }
            if let b = g.picture, let image = t.visited(t.stops.count - 1).image {
                Kit.picture(c, SRPassportPrints.engraved(image, CGSize(width: b.width, height: b.height), W, scale, seed + 3, Self.ink) { _, _ in 1 }, Kit.rect(b))
                Kit.stroke(c, CGPath(rect: Kit.rect(b), transform: nil), ink, W * 0.0042)
            } else if let b = g.picture { stick(c, Things.postage(names[names.count - 1], CGSize(width: b.width, height: b.height), W, scale, seed + 3, t.stops.count - 1), b, 0.012) }
        }
    }
    private func engrave(_ c: CGContext, _ image: CGImage, _ b: SRPassportBox, _ side: SRPassportSide, _ salt: Int) {
        let isLeft = b.x <= 0, isWide = side.isWide, isPair = side.stops.count > 1
        let print = SRPassportPrints.engraved(image, CGSize(width: b.width, height: b.height), W, scale, salt, Self.ink) { u, v in
            if isWide { return 1 - 0.9 * Kit.smooth(0.86, 1, v) }
            let edge = Kit.smooth(0, isPair ? 0.08 : 0.2, isLeft ? 1 - u : u)
            return isPair ? edge * Kit.smooth(0, 0.14, 1 - v) : edge
        }
        Kit.picture(c, print, Kit.rect(b))
    }
    /// 印好底纹的一面，坐标从这一面的左上角起。over 那几块底下不印小图标。
    private func printed(_ up: Bool, over boxes: [SRPassportBox], _ draw: (CGContext) -> Void) -> CGContext {
        let c = paper(up), top = up ? -H : 0, z = W * 0.02
        Ink.marks(c, W, H) { a, b in boxes.contains { $0.has(a, b - top, near: z) } }
        c.setBlendMode(.normal)
        Kit.keep(c) { c.translateBy(x: 0, y: top); draw(c) }
        return c
    }
    /// 贴在纸上，带影子。
    private func stick(_ c: CGContext, _ image: CGImage, _ b: SRPassportBox, _ turn: Double) {
        Kit.keep(c) {
            c.translateBy(x: b.midX, y: b.midY); c.rotate(by: turn); Kit.lift(c, 1.6, scale)
            Kit.picture(c, image, CGRect(x: -b.width / 2, y: -b.height / 2, width: b.width, height: b.height))
        }
    }

    private func main(_ up: Bool) -> SRPassportSheet {
        // 一张都没拍：上面那页印走过的那条线
        if up, !t.hasPhotos { return finish(walk(true), true) }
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
            if isStamped { Kit.picture(c, pressed(), CGRect(x: x - r / 0.96, y: y - r / 0.96, width: r / 0.48, height: r / 0.48)) } else { SRPassportPaperStamp.ghost(c, x, y, r, ink, scale) }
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

    /// 上面那页的东西自己会落下来；没有东西也没有图，就是走过的那条线。
    private func bag(_ up: Bool) -> SRPassportSheet {
        if up, t.tallyIsLine { return finish(walk(true), true) }
        let g = t.notes(W, H)
        return finish(printed(up, over: up ? [] : g.dice + [g.slip, g.said].compactMap { $0 }) { c in
            if !up { Things.found(c, t, g, W, scale, seed, Self.ink) }
        }, up)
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
    /// 走过的一站：带齿孔的小邮票；没有图就排站名。最后那枚大的写站名和第几站。
    func stop(_ index: Int, _ size: CGSize) -> CGImage { Things.stub(t, index, size, scale, seed) }
    func item(_ index: Int, _ size: CGSize) -> CGImage { 
        let item = t.items[index]
        return item.picture == nil ? Things.label(item.name, size, scale, seed + index) : Things.rubbing(item, Double(min(size.width, size.height)), scale, seed + index)
    }

    // MARK: 章、封皮、桌面

    /// 木柄邮戳：座、颈、柄三件排在一张里，翻页那边一件件放。
    func seal() -> CGImage { SRPassportPaperSeal.picture() }
    /// 木章印下去的那一枚，透明底；正中压在下面那面的 (0.683 W, 0.455 H)，边长是 0.46875 W。
    private func pressed() -> CGImage {
        SRPassportPaperStamp.image(stop: t.stops.last?.name ?? "", date: t.date, route: t.title, ink: Self.ink, seed: seed, side: Kit.sealAt.r * 2 * W / 0.96, scale: scale)
    }
    /// 封皮四边比纸多出 0.013 W，靠中缝那边不多；顶边是中缝。
    func cover() -> CGImage { Ink.cover(t, W, H, scale, seed, hasFlower: true) }
    func back() -> CGImage { Ink.cover(t, W, H, scale, seed, hasFlower: false) }
    func desk(_ size: CGSize) -> CGImage { SRPassportPaperDesk.draw(t, Double(size.width), Double(size.height), scale, seed) }
}
