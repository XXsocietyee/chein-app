import CoreGraphics
import Foundation

/// 星尘的护照，照网页 book-stardust.js。
/// 画的是三块版，不是颜色：红是银墨印在哪，绿是烫银在哪，蓝是云母和水光在哪。纸、墨、箔由翻页那边的着色器按灯算。
struct SRPassportStardust: SRPassportArt {
    private typealias Kit = SRPassportPaperKit
    private typealias Ink = SRPassportStardustInk
    private typealias Things = SRPassportStardustThings

    private let t: SRPassportContent, W: Double, H: Double, scale: Double, seed: Int
    private let book: SRPassportBook, trail: [CGPoint]

    init(content: SRPassportContent, page: CGSize, scale: CGFloat) {
        t = content.downward; W = Double(page.width); H = Double(page.height); self.scale = Double(scale)
        seed = Kit.seed(content.title); book = content.book; trail = Kit.trail(t, W, H)
    }

    /// 双数是上面那面，单数是下面那面。先是各站，再是照片和章，最后是清点。
    var count: Int { book.count }

    /// 一面的三块版；stamped 是盖过章的，over 是贴在上面的东西。
    private struct Plates { var plain: CGContext, stamped: CGContext? = nil, over: CGContext? = nil }

    func sheet(_ index: Int) -> SRPassportSheet {
        let p = make(index)
        return SRPassportSheet(ink: p.plain.makeImage()!, stamped: (p.stamped ?? p.over)?.makeImage(), glow: nil, shine: nil)
    }
    func flat(_ index: Int) -> CGImage {
        let p = make(index), c = Ink.develop(p.stamped ?? p.plain, W, H, scale, index % 2 == 0)
        if let over = p.over?.makeImage() { Kit.picture(c, over, CGRect(x: 0, y: 0, width: W, height: H)) }
        return c.makeImage()!
    }
    private func make(_ index: Int) -> Plates {
        let up = index % 2 == 0
        if book.isTally(index) { return bag(up) }
        if book.isSeal(index) { return !up ? below() : t.hasPhotos ? above() : walk() }
        return visit(index, up)
    }

    // MARK: 每一页

    /// 走过的站：图是绕着星心一圈圈的银线刻进纸里的，边上一道带刻度的星弧；没有图就吸一块刻着站名的银板。站名和那一站的章是银墨印的。
    private func visit(_ index: Int, _ up: Bool) -> Plates {
        let p = plates(up), over = Kit.canvas(W, H, scale), side = book.front[index]
        Ink.ledger(p, W, H, scale)
        Kit.keep(p) {
            p.translateBy(x: 0, y: up ? -H : 0)
            for q in t.places(index, W, H) {
                let salt = seed + (q.stop + 1) * 7, stop = t.visited(q.stop)
                if let b = q.picture, let image = stop.image { etch(p, image, b, side) } else if let b = q.picture { mount(over, t.name(q.stop), b, salt, max(0, q.stop)) }
                if let b = q.name { write(p, t.name(q.stop), b, q.most, .black) }
                if let b = q.time { write(p, stop.day, b, W * 0.036, .semibold) }
                if let b = q.stamp {
                    let words = t.engraving(q.stop, side: b.width, W), image = SRPassportPaperStamp.image(stop: words.stop, date: t.date, route: words.route, ink: SIMD3(1, 40.0 / 255, 0), seed: salt, side: b.width, scale: scale)
                    Kit.keep(p) {
                        p.translateBy(x: b.midX, y: b.midY); p.setBlendMode(.normal); Kit.fill(p, Kit.ring(0, 0, b.width * 0.48), Kit.rgb(0, 0, 0, 0.6)); p.setBlendMode(.plusLighter)
                        p.rotate(by: q.turn); p.setAlpha(0.95); Kit.picture(p, image, CGRect(x: -b.width / 2, y: -b.height / 2, width: b.width, height: b.height))
                    }
                }
            }
        }
        // 都有图就没有贴在上面的东西，那一层不占地方
        return Plates(plain: p, over: side.stops.contains { t.stops[$0].image == nil } || side.stops.isEmpty ? over : nil)
    }
    /// 刻图。一站一面：外面到纸边，里面是一段很大的弧；两站一面：弧在底下；整面和线头那张：一道银框。
    private func etch(_ p: CGContext, _ image: CGImage, _ b: SRPassportBox, _ side: SRPassportSide?) {
        guard let side, !side.isWide else {
            let ringed = SRPassportPrints.ringed(image, CGSize(width: b.width, height: b.height), b.width / 2, b.height + W * 0.3, scale), marks = CGMutablePath()
            for i in 0...60 { let x = b.x + b.width * Double(i) / 60, l = W * (i % 5 == 0 ? 0.013 : 0.007); marks.addLines(between: [CGPoint(x: x, y: b.y), CGPoint(x: x, y: b.y + l)]); marks.addLines(between: [CGPoint(x: x, y: b.y + b.height), CGPoint(x: x, y: b.y + b.height - l)]) }
            Kit.keep(p) { p.setBlendMode(.normal); Kit.picture(p, ringed, Kit.rect(b)) }
            Kit.stroke(p, CGPath(rect: Kit.rect(b), transform: nil), Kit.rgb(255, 0, 0, 0.9), Ink.hair(0.7, scale)); Kit.stroke(p, marks, Kit.rgb(255, 0, 0, 0.6), Ink.hair(0.4, scale))
            return
        }
        let a = SRPassportPlaces.bleed(b, side, width: W, height: H), isPair = side.stops.count > 1, isLeft = a.x <= 0, r = W * (isPair ? 0.6 : 0.92)
        let x = isPair ? b.midX : isLeft ? a.x + a.width - r : a.x + r, y = isPair ? a.height - r : H / 2, middle = isPair ? Kit.turn / 4 : isLeft ? 0 : Kit.turn / 2, wide = asin(min(1, (isPair ? a.width : H) / 2 / r))
        let ringed = SRPassportPrints.ringed(image, CGSize(width: a.width, height: a.height), x - a.x, y - a.y, scale)
        Kit.keep(p) { p.clip(to: Kit.rect(a)); p.addPath(Kit.ring(x, y, r)); p.clip(); p.setBlendMode(.normal); Kit.picture(p, ringed, Kit.rect(a)) }
        // 星弧：两道细线，里面一圈刻度
        let arcs = CGMutablePath(), marks = CGMutablePath(), n = 48
        for q in [r, r - W * 0.006] { arcs.addLines(between: (0...n).map { i -> CGPoint in let t = middle - wide + wide * 2 * Double(i) / Double(n); return CGPoint(x: x + cos(t) * q, y: y + sin(t) * q) }) }
        for i in 0...n { let t = middle - wide + wide * 2 * Double(i) / Double(n), q = r - W * (i % 5 == 0 ? 0.02 : 0.012); marks.addLines(between: [CGPoint(x: x + cos(t) * r, y: y + sin(t) * r), CGPoint(x: x + cos(t) * q, y: y + sin(t) * q)]) }
        Kit.keep(p) { p.clip(to: Kit.rect(a)); Kit.stroke(p, arcs, Kit.rgb(255, 0, 0, 0.95), Ink.hair(0.7, scale)); Kit.stroke(p, marks, Kit.rgb(255, 0, 0, 0.6), Ink.hair(0.4, scale)) }
    }
    /// 走过的那条线是一串星，线头落在最后一站那张图上。
    private func walk() -> Plates {
        let p = plates(true), over = Kit.canvas(W, H, scale), g = t.walk(W, H), names = t.walkedNames
        Ink.orbits(p, W, H, scale); Ink.globe(p, W, H, scale)
        Kit.keep(p) {
            p.translateBy(x: 0, y: -H)
            Kit.layer(p) {
                Kit.keep(p) { p.setLineCap(.round); p.setLineJoin(.round); Kit.stroke(p, Kit.path(g), Kit.rgb(255, 0, 225), max(1.5 / scale, 1.15)) }
                p.setBlendMode(.destinationOut)
                for d in g.dots { Kit.fill(p, Kit.ring(d.x, d.y, W * 0.0145), Kit.rgb(0, 0, 0)) }
            }
            for (i, d) in g.dots.enumerated() {
                Kit.fill(p, Ink.star(d.x, d.y, W * 0.0052, W * 0.0165), Kit.rgb(255, 0, 0))
                write(p, names[i], d.name, g.most, .black, align: 0.5)
            }
            if let b = g.caption { write(p, names[names.count - 1], b, W * 0.045, .black, align: 0.5) }
            if let b = g.picture, let image = t.visited(t.stops.count - 1).image { etch(p, image, b, nil) }
        }
        if let b = g.picture, t.visited(t.stops.count - 1).image == nil { mount(over, names[names.count - 1], b, seed + 3, t.stops.count - 1) }
        return Plates(plain: p, over: g.picture != nil && t.stops.last?.image == nil ? over : nil)
    }
    /// 细字在深纸上显瘦，压两遍银；蓝版一起印，字里就掺了夜光。底下的线先压暗，字才清楚。
    private func write(_ p: CGContext, _ text: String, _ b: SRPassportBox, _ most: Double, _ face: Kit.Face, align: Double = 0) {
        Kit.keep(p) { p.setBlendMode(.normal); Kit.fill(p, CGPath(rect: Kit.rect(b), transform: nil), Kit.rgb(0, 0, 0, 0.6)) }
        for a in [1, 0.8] { Kit.lines(p, text, b, most, face, Kit.rgb(255, 0, 255, a), align: align) }
    }
    /// 没有图的那一站：一块银板，把站名刻满。
    private func mount(_ c: CGContext, _ name: String, _ b: SRPassportBox, _ salt: Int, _ index: Int) {
        let plate = Things.plate(CGSize(width: b.width, height: b.height), W, scale, salt) { c, r in
            Kit.nameCard(c, name, r, index, paper: false)
        }
        Kit.keep(c) { Kit.lift(c, 3, scale); Kit.picture(c, plate, Kit.rect(b)) }
    }

    private func above() -> Plates {
        let p = plates(true)
        ground(p)
        Ink.road(p, t, trail, W, H, scale, isStamped: false)
        return Plates(plain: p)
    }

    private func below() -> Plates {
        func page(_ isStamped: Bool) -> CGContext {
            let p = plates(false)
            ground(p)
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
            return p
        }
        return Plates(plain: page(false), stamped: page(true))
    }

    /// 上面那页的东西自己会落下来；没有东西也没有图，就是走过的那条线。
    private func bag(_ up: Bool) -> Plates {
        if up, t.tallyIsLine { return walk() }
        let p = plates(up)
        Ink.ledger(p, W, H, scale)
        guard !up else { return Plates(plain: p) }
        let over = Kit.canvas(W, H, scale), g = t.notes(W, H)
        if let b = g.said { write(p, t.closing, b, W * 0.05, .semibold) }
        Things.found(over, t, g, W, scale, seed)
        return Plates(plain: p, over: over)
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

    // MARK: 会落下来的单件，影子和位置归翻书的那边

    /// 贴在上面那页的照片，0 和 1；没有就是 nil。
    func photo(_ index: Int, _ size: CGSize) -> CGImage? {
        let all = Kit.photos(t)
        guard all.indices.contains(index) else { return nil }
        return Things.plate(size, W, scale, seed + index) { Kit.photo($0, all[index], $1) }
    }
    /// 走过的一站；没有图就排站名。
    func stop(_ index: Int, _ size: CGSize) -> CGImage {
        let stop = t.stops[index]
        return Things.plate(size, W, scale, seed + index) { c, r in
            if let photo = stop.image { Kit.photo(c, photo, r) } else { Kit.nameCard(c, stop.name, r, index, paper: false) }
        }
    }
    func item(_ index: Int, _ size: CGSize) -> CGImage {
        let item = t.items[index], side = min(size.width, size.height)
        if item.picture == nil { return Things.label(item.name, size, W, scale, seed + 20 + index) }
        return Things.plate(CGSize(width: side, height: side), W, scale, seed + 20 + index) { Things.etch($0, item, $1, scale) }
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
