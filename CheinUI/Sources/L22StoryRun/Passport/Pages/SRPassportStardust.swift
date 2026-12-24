import CoreGraphics
import Foundation

/// 星尘的护照，照网页 book-stardust.js。
/// 先画三块版：红是银墨印在哪，绿是烫银在哪，蓝是云母和水光在哪；再一个像素一个像素地把纸、墨、箔算出来。
struct SRPassportStardust: SRPassportArt {
    private typealias Kit = SRPassportPaperKit
    private typealias Ink = SRPassportStardustInk

    private let t: SRPassportContent, W: Double, H: Double, scale: Double, seed: Int
    private let visas: [SRPassportPaperKit.Visa], trail: [CGPoint]

    init(content: SRPassportContent, page: CGSize, scale: CGFloat) {
        t = content; W = Double(page.width); H = Double(page.height); self.scale = Double(scale)
        seed = Kit.seed(content.title); visas = Kit.visas(content, W, H); trail = Kit.trail(content, W, H)
    }

    /// 纸面按翻的先后数：双数是下面那面，单数是翻过去以后的上面那面。六个跨页盖着走过的站，一页照片和章，一页清点，一页结局。
    var count: Int { t.ending.isEmpty ? 15 : 17 }

    func sheet(_ index: Int) -> SRPassportSheet {
        let up = index % 2 == 1, spread = (index + 1) / 2
        switch spread {
        case Kit.visaSpreads: return up ? above() : below()
        case Kit.visaSpreads + 1: return bag(up)
        case Kit.visaSpreads + 2: return last(up)
        default: return visa(spread, up)
        }
    }

    // MARK: 每一页

    private func visa(_ spread: Int, _ up: Bool) -> SRPassportSheet {
        let p = plates(up)
        Ink.ledger(p, W, H, scale)
        let shine = Ink.light(p)
        for v in visas where v.spread == spread && v.isUp == up {
            let image = SRPassportPaperStamp.image(stop: v.name, date: t.date, route: t.title, ink: SIMD3(1, 40.0 / 255, 0), seed: v.seed, side: v.size, scale: scale)
            Kit.keep(p) {
                p.translateBy(x: v.x, y: v.y); p.rotate(by: v.turn); p.setAlpha(v.alpha * 0.95)
                Kit.picture(p, image, CGRect(x: -v.size / 2, y: -v.size / 2, width: v.size, height: v.size))
            }
        }
        return SRPassportSheet(ink: Ink.develop(p, W, H, scale, up).makeImage()!, stamped: nil, glow: nil, shine: shine)
    }

    private func above() -> SRPassportSheet {
        let p = plates(true)
        ground(p)
        let shine = Ink.light(p)
        Ink.road(p, t, trail, W, H, scale, isStamped: false)
        let c = Ink.develop(p, W, H, scale, true)
        c.translateBy(x: 0, y: H)
        for (i, photo) in Kit.photos(t).enumerated() {
            let s = Kit.shots[i], size = CGSize(width: Kit.shotSize.w * W, height: Kit.shotSize.h * W)
            Kit.keep(c) {
                c.translateBy(x: s.x * W, y: s.y * W); c.rotate(by: s.turn * .pi / 180)
                SRPassportStardustThings.plate(c, size, W, scale, seed + i, shadows: [(0.034, 0.066, 0.093, 0.34), (0.026, 0.030, 0.045, 0.30), (0.005, 0.007, 0.013, 0.28)]) { Kit.photo(c, photo, $0) }
                SRPassportStardustThings.pin(c, 0, -size.height / 2 + W * 0.0214, W * 0.0205, scale)
            }
        }
        if let sticker = t.sticker { Kit.sticker(c, sticker, W, scale) }
        return SRPassportSheet(ink: c.makeImage()!, stamped: nil, glow: glow(true), shine: shine)
    }

    private func below() -> SRPassportSheet {
        var shine: CGImage?
        func page(_ isStamped: Bool) -> CGImage {
            let p = plates(false)
            ground(p)
            if !isStamped { shine = Ink.light(p) }
            Ink.road(p, t, trail, W, H, scale, isStamped: isStamped) {
                let at = Kit.sealAt, x = at.x * W, y = at.y * H, r = at.r * W
                // 箔底下的线压掉一点，印才清楚
                Kit.keep(p) { p.setBlendMode(.normal); Kit.fill(p, Kit.ring(x, y, r * 0.9), Kit.rgb(0, 0, 0, 0.66)) }
                Kit.keep(p) { p.translateBy(x: x, y: y); Kit.layer(p) { foil(p, r / 0.974, Kit.rgb(0, 255, 0)) } }
                // 终点那颗星嵌在印圈上，圈给它让一口
                if let end = trail.last { Kit.keep(p) { p.setBlendMode(.normal); Kit.fill(p, Kit.ring(end.x, end.y, W * 0.0155), Kit.rgb(0, 0, 0)) } }
            }
            Ink.gem(p, t, W, H, scale)
            // 细字在深纸上显瘦，再压一遍银；蓝版一起印，字里就掺了夜光
            for a in [1, 0.8] { Kit.words(p, t, W, H, Kit.rgb(255, 0, 255, a)) }
            for a in [0.6, 0.3] { Kit.code(p, t, W, H, Kit.rgb(255, 0, 0, a)) }
            return Ink.develop(p, W, H, scale, false).makeImage()!
        }
        let ink = page(false), stamped = page(true)
        return SRPassportSheet(ink: ink, stamped: stamped, glow: glow(false), shine: shine)
    }

    private func bag(_ up: Bool) -> SRPassportSheet {
        let p = plates(up)
        Ink.ledger(p, W, H, scale)
        let shine = Ink.light(p), c = Ink.develop(p, W, H, scale, up), dice = Kit.rng(seed + 41)
        let turns = t.stops.map { _ in (dice() - 0.5) * 3.2 }
        if up { SRPassportStardustThings.stops(c, t, W, H, scale, seed, turns) } else { SRPassportStardustThings.finds(c, t, W, H, scale, seed, dice) }
        return SRPassportSheet(ink: c.makeImage()!, stamped: nil, glow: nil, shine: shine)
    }

    private func last(_ up: Bool) -> SRPassportSheet {
        let p = plates(up)
        Ink.orbits(p, W, H, scale)
        Ink.sphere(p, W * 0.5, -H * 0.5, H * 0.41, scale, 0.34)
        let shine = Ink.light(p)
        if !up { for _ in 0..<2 { Kit.ending(p, t.ending, W, H, Kit.rgb(255, 0, 255), Kit.rgb(255, 0, 0)) } }
        return SRPassportSheet(ink: Ink.develop(p, W, H, scale, up).makeImage()!, stamped: nil, glow: nil, shine: shine)
    }

    /// 黑底，三块版往上加。上面那面把中缝挪到底边。
    private func plates(_ up: Bool) -> CGContext {
        let p = Kit.canvas(W, H, scale)
        p.setFillColor(Kit.rgb(0, 0, 0)); p.fill(CGRect(x: 0, y: 0, width: W, height: H))
        if up { p.translateBy(x: 0, y: H) }
        p.setBlendMode(.plusLighter)
        return p
    }

    private func ground(_ p: CGContext) { Ink.orbits(p, W, H, scale); Ink.globe(p, W, H, scale); Ink.marks(p, W, H) }

    private func glow(_ up: Bool) -> CGImage? {
        guard trail.count > 1 else { return nil }
        let p = plates(up)
        Ink.road(p, t, trail, W, H, scale, isStamped: false)
        return Ink.light(p)
    }

    // MARK: 章、封皮、桌面

    private func foil(_ c: CGContext, _ r: Double, _ color: CGColor) {
        SRPassportPaperStamp.plate(c, stop: t.stops.last?.name ?? "", date: t.date, route: t.title, r: r, tilt: SRPassportPaperStamp.tilt(seed), color: color, paw: Kit.paw(0, 0.56 * r, 0.062 * r))
    }

    /// 烫银的那一枚，透明底；正中压在下面那面的 (0.683 W, 0.455 H)，边长是 0.4725 W。
    func seal() -> CGImage {
        let r = Kit.sealAt.r * W, side = r * 2.1, c = Kit.canvas(side, side, scale)
        Kit.keep(c) { c.translateBy(x: side / 2, y: side / 2); foil(c, r / 0.974, Kit.rgb(255, 255, 255)) }
        c.setBlendMode(.sourceIn)
        c.drawLinearGradient(Kit.gradient([(0, Kit.rgb(201, 208, 228)), (0.26, Kit.rgb(246, 248, 255)), (0.42, Kit.rgb(170, 179, 204)), (0.6, Kit.rgb(223, 228, 242)), (0.78, Kit.rgb(251, 252, 255)), (1, Kit.rgb(159, 169, 198))]),
                             start: .zero, end: CGPoint(x: side, y: side), options: [])
        return c.makeImage()!
    }

    /// 封皮四边比纸多出 0.013 W，靠中缝那边不多；顶边是中缝。
    func cover() -> CGImage { SRPassportStardustCover.front(t, W, H, scale, seed) }
    func back() -> CGImage { SRPassportStardustCover.back(W, H, scale) }
    func desk(_ size: CGSize) -> CGImage { SRPassportStardustCover.desk(t, Double(size.width), Double(size.height), scale, seed) }
}
