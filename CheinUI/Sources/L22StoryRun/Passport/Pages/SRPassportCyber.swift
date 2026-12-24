import CoreGraphics
import Foundation

private typealias Kit = SRPassportSurvivalKit
private typealias Fig = SRPassportSurvivalFigures

/// 城市的护照：一张半透明的卡册。字、网、印刻在面上，江和街在更深的一层，路线自己发光。
/// 网页：proto/run/src/fin/book-cyber.js。底子（字、骰子、圆印、排法）和末世共用 SRPassportSurvivalKit、Figures、Spread。
struct SRPassportCyber: SRPassportArt {
    private typealias Lines = SRPassportCyberLines
    private typealias Etching = SRPassportCyberLines.Etching
    private let spread: SRPassportSurvivalSpread, lines: SRPassportCyberLines, glass: SRPassportCyberGlass

    init(content: SRPassportContent, page: CGSize, scale: CGFloat) {
        spread = SRPassportSurvivalSpread(content, page, scale); lines = SRPassportCyberLines(spread: spread)
        glass = SRPassportCyberGlass(page: page, scale: scale, seed: spread.seed)
    }

    var count: Int { spread.book.count }

    /// 一面板子刻了什么；over 是夹在里头的东西。
    private struct Side { var plate: SRPassportCyberGlass.Plate, over: CGImage? = nil }

    func sheet(_ index: Int) -> SRPassportSheet {
        let s = side(index), p = s.plate, upper = spread.face(at: index).upper
        return SRPassportSheet(ink: glass.layer { p.lines.at($0, $1) },
                               stamped: s.over ?? p.print.map { print in glass.layer(upper: upper) { x, y, v in SIMD3(print.at(x, y).y, min(1, p.halo?.at(x, v) ?? 0), 0) } },
                               glow: p.route.map { route in glass.layer(upper: upper) { x, y, v in let g = route.at(x, y); return SIMD3(g.x, min(1, p.gleam?.at(x, v) ?? 0), g.z) } },
                               shine: p.town.map { town in glass.layer { town.at($0, $1) } })
    }
    func flat(_ index: Int) -> CGImage {
        let s = side(index), upper = spread.face(at: index).upper, image = glass.plate(s.plate, upper: upper)
        guard let over = s.over else { return image }
        return spread.face(upper) { x in Kit.put(image, spread.rect(upper), in: x); Kit.put(over, spread.rect(upper), in: x) }
    }
    private func side(_ index: Int) -> Side {
        let face = spread.face(at: index), upper = face.upper
        switch face.kind {
        case .visit: return visit(index, upper)
        // 一张都没拍：上面那页是走过的那条线
        case .journey: return upper && !spread.content.hasPhotos ? walk() : Side(plate: journey(upper))
        case .tally: return !upper ? tally() : spread.content.tallyIsLine ? walk() : plain(true) { _ in }
        }
    }

    private func etch(_ upper: Bool, _ draw: (CGContext) -> Void) -> Etching {
        Etching(spread.page, spread.scale) { x in x.translateBy(x: 0, y: upper ? spread.page.height : 0); draw(x) }
    }
    /// 只有斜网和刻上去的字。
    private func plain(_ upper: Bool, _ draw: (CGContext) -> Void) -> Side {
        Side(plate: .init(lines: etch(upper) { x in lines.mesh(in: x); draw(x) }, town: nil, print: nil, halo: nil))
    }

    /// 走过的站：图嵌在卡里，靠字的那头散成斜的刻线，边上一道荧光；没有图就在口袋里插一张印着站名的。站名和那一站的章磨白刻在面上。
    private func visit(_ index: Int, _ upper: Bool) -> Side {
        let places = spread.places(index), front = spread.book.front[index], isSlanted = !front.isWide && front.stops.count == 1, w = Double(spread.page.width)
        var side = plain(upper) { x in
            spread.local(upper, in: x) {
                for p in places {
                    if let b = p.picture, spread.content.visited(p.stop).image == nil { Lines.pocket(Kit.rect(b).insetBy(dx: -3, dy: -3), { Kit.rgb(0, 0, 255, $0) }, hair: 1 / spread.scale, in: x) }
                    if let b = p.name { etched(spread.content.name(p.stop), b, p.most, in: x) }
                    if let b = p.time { etched(spread.content.visited(p.stop).day, b, w * 0.036, in: x) }
                    if let b = p.stamp { spread.visa(p, b, Lines.blue, alpha: 0.78, in: x) }
                }
            }
        }
        side.over = spread.face(upper) { x in
            spread.local(upper, in: x) { for p in places { if let b = p.picture { pushed(p.stop, b, slant: isSlanted ? (upper ? 1 : -1) : 0, in: x) } } }
        }
        return side
    }
    /// 走过的那条线自己发光，和盖章那页的路线同一道光；线头接在最后一站那张卡上。
    private func walk() -> Side {
        let g = spread.walk, names = spread.content.walkedNames, last = spread.content.stops.count - 1, w = Double(spread.page.width)
        func light(_ x: CGContext) {
            spread.local(true, in: x) {
                x.setStrokeColor(Lines.red); x.setLineWidth(max(2 / spread.scale, 1.15)); Kit.trace(g.bends.map { CGPoint(x: $0.x, y: $0.y) }, in: x); x.strokePath()
                x.setBlendMode(.normal)
                for d in g.dots { let at = CGPoint(x: d.x, y: d.y), r = CGFloat(w * 0.0075); x.setFillColor(Lines.black); Kit.dot(at, r + 1.5, in: x); x.setFillColor(Lines.red); Kit.dot(at, r, in: x) }
            }
        }
        var side = plain(true) { x in
            spread.local(true, in: x) {
                for (i, d) in g.dots.enumerated() { etched(names[i], d.name, g.most, align: 0.5, in: x) }
                if let b = g.caption { etched(names[names.count - 1], b, w * 0.045, align: 0.5, in: x) }
                if let b = g.picture, spread.content.visited(last).image == nil { Lines.pocket(Kit.rect(b).insetBy(dx: -3, dy: -3), { Kit.rgb(0, 0, 255, $0) }, hair: 1 / spread.scale, in: x) }
            }
        }
        side.plate.route = etch(true) { light($0) }
        side.plate.gleam = halo(0, [(1, 0.95), (4, 1.5)]) { light($0) }
        if let b = g.picture { side.over = spread.face(true) { x in spread.local(true, in: x) { pushed(last, b, slant: 0, in: x) } } }
        return side
    }
    /// 磨白刻上去的字，底下的斜网先压暗。
    private func etched(_ text: String, _ b: SRPassportBox, _ most: Double, align: CGFloat = 0, lead: Double = 1.2, in x: CGContext) {
        x.saveGState(); x.setBlendMode(.normal); x.setFillColor(Kit.rgb(0, 0, 0, 0.7)); x.fill(Kit.rect(b)); x.restoreGState()
        Kit.lines(text, b, most, Kit.bold, Lines.blue, align: align, lead: lead, in: x)
    }
    /// 一站的图：有图嵌进卡里，没有图插一张把站名排满的。slant 是散开的那一边：1 右、-1 左、0 不散。
    private func pushed(_ stop: Int, _ b: SRPassportBox, slant: CGFloat, in x: CGContext) {
        let grounds = [Kit.rgb(18, 22, 28), Kit.rgb(15, 42, 46), Kit.rgb(37, 24, 46)], size = CGSize(width: b.width, height: b.height)
        if let image = spread.content.visited(stop).image { return Kit.put(inlaid(image, size, slant), Kit.rect(b), in: x) }
        let image = Kit.picture(size, spread.scale) { y in
            spread.poster(spread.content.name(stop), CGRect(origin: .zero, size: size), ground: grounds[max(0, stop) % 3], ink: Kit.rgb(243, 230, 0), in: y)
        }
        Kit.put(sleeve(image, size), Kit.rect(b), in: x)
    }

    /// 嵌进卡里的图。越往外刻线之间的空越宽，最后只剩细线，收在一道荧光上。
    private func inlaid(_ image: CGImage, _ size: CGSize, _ slant: CGFloat) -> CGImage {
        let w = spread.page.width, r = w * 0.02, gap = w * 0.0105, lean = size.height * 0.3, wide = size.width, high = size.height, end = wide - gap * 0.55
        return Kit.picture(size, spread.scale) { x in
            x.saveGState(); x.addPath(CGPath(roundedRect: CGRect(origin: .zero, size: size), cornerWidth: r, cornerHeight: r, transform: nil)); x.clip()
            Kit.fill(image, CGRect(origin: .zero, size: size), in: x); x.restoreGState()
            x.setStrokeColor(Kit.rgb(168, 242, 250, 0.85)); x.setLineWidth(1)
            guard slant != 0 else {
                x.addPath(CGPath(roundedRect: CGRect(origin: .zero, size: size).insetBy(dx: 0.5, dy: 0.5), cornerWidth: r, cornerHeight: r, transform: nil)); x.strokePath()
                return
            }
            if slant < 0 { x.translateBy(x: wide, y: 0); x.scaleBy(x: -1, y: 1) }
            x.saveGState(); x.setBlendMode(.destinationOut); x.setFillColor(Kit.rgb(0, 0, 0))
            for i in 0...13 {
                let z = gap * (0.12 + 0.74 * CGFloat(i + 1) / 14), from = end - CGFloat(13 - i) * gap - z, to = i < 13 ? from + z : wide + lean + 1
                Kit.trace([CGPoint(x: from, y: 0), CGPoint(x: to, y: 0), CGPoint(x: to - (i < 13 ? lean : 0), y: high), CGPoint(x: from - lean, y: high)], close: true, in: x)
            }
            x.fillPath(); x.restoreGState()
            x.setStrokeColor(Kit.rgb(237, 255, 107)); x.setLineWidth(w * 0.0048); Kit.trace([CGPoint(x: end, y: 0), CGPoint(x: end - lean, y: high)], in: x); x.strokePath()
        }
    }

    /// 光晕用的小图：整本一张，三个点一个像素就够。
    private func halo(_ channel: Int, _ blur: [(Int, Float)], _ draw: (CGContext) -> Void) -> SRPassportCyberGlass.Halo {
        let h = spread.page.height, base = Etching(CGSize(width: spread.page.width, height: h * 2), 1 / 3) { x in x.translateBy(x: 0, y: h); draw(x) }
        let all = blur.map { r, k in base.glow(channel, r).map { $0 * k } }
        return .init(base, all.dropFirst().reduce(all[0]) { zip($0, $1).map(+) }, half: h)
    }
    private func routeHalo() -> SRPassportCyberGlass.Halo? { lines.road == nil ? nil : halo(0, [(1, 0.95), (4, 1.5)]) { lines.route(in: $0) } }
    private func sealHalo() -> SRPassportCyberGlass.Halo? { lines.seal(sealSide).map { seal in halo(1, [(3, 1)]) { lines.stamp(seal, in: $0) } } }
    private var sealSide: CGFloat { Fig.seal.r * 2 * spread.page.width / 0.96 }
    /// 照片、路线、印那两页。印是荧光墨，盖下去才有；路线一直亮着。
    private func journey(_ upper: Bool) -> SRPassportCyberGlass.Plate {
        let face = etch(upper) { x in
            lines.mesh(in: x)
            guard !upper else { return }
            lines.rose(in: x); lines.gem(in: x); spread.words(Lines.blue, in: x); spread.code(Kit.rgb(0, 0, 255, 0.97), in: x); spread.credit(lines.road, Kit.rgb(0, 0, 255, 0.8), in: x)
        }
        var plate = SRPassportCyberGlass.Plate(lines: face, town: etch(upper) { x in lines.town(in: x); lines.marks(in: x) }, print: nil, halo: nil, isJourney: true)
        if let gleam = routeHalo() { plate.route = etch(upper) { lines.route(in: $0) }; plate.gleam = gleam }
        if !upper, let seal = lines.seal(sealSide) { plate.print = etch(upper) { lines.stamp(seal, in: $0) }; plate.halo = sealHalo() }
        return plate
    }

    /// 清点：线索的纸条插在刻出来的口袋里，点数是荧光墨，结局那句话刻在底下。
    private func tally() -> Side {
        var side = plain(false) { x in
            for thing in spread.things { if case .clue = thing.kind { Lines.pocket(CGRect(origin: thing.at, size: thing.size).insetBy(dx: -3.6, dy: -3.6), { Kit.rgb(0, 0, 255, $0) }, hair: 1 / spread.scale, in: x) } }
            spread.said(Lines.blue, in: x)
        }
        side.over = spread.face(false) { x in
            for thing in spread.things {
                switch thing.kind {
                case let .clue(rows, step): spread.lay(spread.slip(rows, step, thing.size, paper: Kit.rgb(236, 238, 235), rag: 0.15, ink: Kit.rgb(20, 24, 28)), thing, 2.2, in: x)
                case let .die(k): spread.lay(SRPassportSurvivalSpread.dieInk(spread.content.dice[k], side: thing.size.width, color: Kit.rgb(237, 255, 107), seed: spread.seed &+ UInt32(k), scale: spread.scale), thing, 0, in: x)
                }
            }
        }
        return side
    }

    // MARK: 会落下来的单件，影子和位置归翻页那边

    /// 插在夹层里的照片，外沿一圈透明的边，朝灯的上边亮；0 和 1，没有就是 nil。
    func photo(_ index: Int, _ size: CGSize) -> CGImage? {
        let shots = spread.shots()
        return shots.indices.contains(index) ? sleeve(shots[index], size) : nil
    }
    private func sleeve(_ image: CGImage, _ size: CGSize) -> CGImage {
        let w = spread.page.width, b = w * 0.0085, r = CGRect(origin: .zero, size: size), tint = SRPassportCyberGlass.tint
        return Kit.picture(size, spread.scale) { x in
            let outer = CGPath(roundedRect: r, cornerWidth: w * 0.018, cornerHeight: w * 0.018, transform: nil), inner = CGPath(roundedRect: r.insetBy(dx: b, dy: b), cornerWidth: w * 0.0115, cornerHeight: w * 0.0115, transform: nil)
            x.setFillColor(CGColor(srgbRed: CGFloat(tint.x) * 0.36 + 0.045, green: CGFloat(tint.y) * 0.36 + 0.045, blue: CGFloat(tint.z) * 0.36 + 0.045, alpha: 1)); x.addPath(outer); x.fillPath()
            x.saveGState(); x.addPath(inner); x.clip(); Kit.fill(image, r.insetBy(dx: b, dy: b), in: x)
            x.setStrokeColor(Kit.rgb(0, 0, 0, 0.15)); x.setLineWidth(3); x.addPath(inner); x.strokePath(); x.restoreGState()
            x.addPath(outer); x.clip()
            for (a, c, light) in [(CGPoint(x: 0, y: 0.7), CGPoint(x: size.width, y: 0.7), 0.80), (CGPoint(x: 0.7, y: 0), CGPoint(x: 0.7, y: size.height), 0.36), (CGPoint(x: size.width - 0.7, y: 0), CGPoint(x: size.width - 0.7, y: size.height), 0.10), (CGPoint(x: 0, y: size.height - 0.7), CGPoint(x: size.width, y: size.height - 0.7), 0.10)] {
                x.setStrokeColor(Kit.rgb(168, 242, 250, light)); x.setLineWidth(1.2); Kit.trace([a, c], in: x); x.strokePath()
            }
        }
    }
    /// 一样东西连它的口袋：东西缩到九成，外面一圈刻出来的线。
    private func pocketed(_ size: CGSize, _ draw: (CGContext, CGRect) -> Void) -> CGImage {
        Kit.picture(size, spread.scale) { x in
            draw(x, CGRect(origin: .zero, size: size).insetBy(dx: size.width * 0.05, dy: size.height * 0.05))
            Lines.pocket(CGRect(origin: .zero, size: size).insetBy(dx: 1, dy: 1), { Kit.rgb(230, 255, 255, $0) }, hair: 1 / spread.scale, in: x)
        }
    }
    /// 走过的一站：打过孔的车票；没有图就排站名。最后那张大的写站名和第几站。
    func stop(_ index: Int, _ size: CGSize) -> CGImage {
        let ticket = SRPassportSurvivalSpread.Ticket(isPlate: false, paper: Kit.rgb(236, 238, 237), tint: Kit.rgb(20, 60, 70, 0.16), ink: Kit.rgb(20, 24, 28), grounds: [Kit.rgb(18, 22, 28), Kit.rgb(15, 42, 46), Kit.rgb(37, 24, 46)], letters: Kit.rgb(243, 230, 0))
        return pocketed(size) { x, r in Kit.put(spread.ticket(index, isBig: size.width > spread.page.width * 0.25, r.size, ticket), r, in: x) }
    }
    /// 热敏纸小票：图打成一格格的点，上下是撕纸的锯齿。
    func item(_ index: Int, _ size: CGSize) -> CGImage {
        let item = spread.content.items[index]
        if item.picture == nil { return label(item.name, size) }
        let edge = min(size.width, size.height)
        let side = edge * 0.9, n = max(4, Int((side * spread.scale).rounded())), (light, alpha) = spread.relief(item, n, part: 0.64)
        var r = SRGroundDice(Kit.seed(item.name) ^ spread.seed)
        let near = SRPassportSurvivalField(&r, 64), fine = SRPassportSurvivalField(&r, 128), k = 512 / Double(n), dot = max(1, Int((Double(n) / 170).rounded())), e = max(1, Int((Double(n) / 220).rounded())), order: [Float] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
        let paper = Kit.pixels(CGSize(width: n, height: n), 1) { px, py in
            let i = Int(px), j = Int(py), o = j * n + i, u = Double(i) * k, v = Double(j) * k, x = Float(i) / Float(n), y = Float(j) / Float(n)
            let teeth = abs(Kit.fract(x * 34) - 0.5) * 0.016
            guard x > 0.15, x < 0.85, y > 0.025 + teeth, y < 0.975 - teeth else { return SIMD4(repeating: 0) }
            var isOn = false
            if i >= e, j >= e, i < n - e, j < n - e {
                let at = (j / dot * dot) * n + i / dot * dot, need = order[(j / dot % 4) * 4 + i / dot % 4] / 16 + 0.03, tone = alpha[at] > 0.4 ? 1 - (0.1 + light[at] * 0.92) : 0
                let l = light[o - e] * alpha[o - e], g = light[o + e] * alpha[o + e], t = light[o - e * n] * alpha[o - e * n], b = light[o + e * n] * alpha[o + e * n]
                isOn = tone > need || hypot(g - l, b - t) * 1.5 + hypot(alpha[o + e] - alpha[o - e], alpha[o + e * n] - alpha[o - e * n]) * 0.9 > 0.5
            }
            let fade = Float(0.84 + 0.16 * near.value(3, v / 9)) - 0.22 * Kit.step(0.62, 0.9, Float(near.value(9, Double(x) * 14))), fibre = Float(fine.value(u * 0.9, v * 0.13) * 0.5 + fine.value(u * 0.16, v * 0.8 + 40) * 0.5)
            return SIMD4(Kit.dim(Kit.blend(SIMD3(0.925, 0.933, 0.918), SIMD3(0.149, 0.157, 0.204), isOn ? fade : 0), 0.98 + fibre * 0.03), 1)
        }
        return pocketed(CGSize(width: edge, height: edge)) { x, r in Kit.put(paper, CGRect(x: r.midX - side / 2, y: r.midY - side / 2, width: side, height: side), in: x) }
    }

    /// 没有图的东西：一张塑料行李签，左边一条黑底的条码，名字写全。
    private func label(_ name: String, _ size: CGSize) -> CGImage {
        var r = SRGroundDice(Kit.seed(name) ^ spread.seed)
        return pocketed(size) { x, box in
            let edge = CGPath(roundedRect: box, cornerWidth: box.height * 0.08, cornerHeight: box.height * 0.08, transform: nil), dark = Kit.rgb(20, 24, 28)
            x.saveGState(); x.addPath(edge); x.clip(); x.setFillColor(Kit.rgb(236, 238, 235)); x.fill(box)
            x.setFillColor(dark)
            var at = box.minY + box.height * 0.08
            while at < box.maxY - box.height * 0.1 { let thick = box.height * CGFloat(0.012 + r.roll() * 0.03); x.fill(CGRect(x: box.minX + box.width * 0.035, y: at, width: box.width * 0.085, height: thick)); at += thick + box.height * CGFloat(0.015 + r.roll() * 0.025) }
            let b = SRPassportPlaces.label(width: Double(box.width), height: Double(box.height))
            Kit.lines(name, SRPassportBox(x: b.x + Double(box.minX), y: b.y + Double(box.minY), width: b.width, height: b.height), Double(box.height) * 0.28, Kit.bold, dark, align: 0.5, in: x)
            x.restoreGState()
        }
    }

    // MARK: 封面、封底、桌面、章

    /// 封皮左右和下边各比板子多出页宽的 1.3%，顶边是中缝。
    private var shell: CGSize { CGSize(width: spread.page.width * 1.026, height: spread.page.height + spread.page.width * 0.013) }

    /// 上五分之四是面上的线，下五分之一是里头透出来的那团光。
    func cover() -> CGImage {
        let w = spread.page.width, size = shell, year = String(spread.content.date.prefix { $0.isNumber })
        return glass.cover(size, Etching(size, spread.scale) { x in
            x.translateBy(x: size.width / 2, y: size.height / 2)
            lines.facets(.zero, w * 0.245, layers: 30, twist: 0.062, in: x)
            x.setFillColor(Lines.blue); Fig.paw(CGPoint(x: 0, y: w * 0.006), w * 0.036, in: x)
            for (part, side) in [(String(year.prefix(2)), -1), (String(year.dropFirst(2)), 1)] as [(String, CGFloat)] {
                Kit.write(part, w * 0.085, Kit.bold, Lines.blue, at: CGPoint(x: side * w * 0.395, y: w * 0.034), align: 0.5, in: x)
            }
        }, routeHalo(), sealHalo())
    }
    func back() -> CGImage { glass.shell(shell, nil) }
    func desk(_ size: CGSize) -> CGImage { glass.road(size) }

    /// 圆章底面的荧光墨，边长是印的半径的 2.1 倍，透明底；塑料和一圈圈亮边在着色器里画。
    func seal() -> CGImage {
        let side = Fig.seal.r * 2.1 * spread.page.width, z = sealSide
        return Kit.picture(CGSize(width: side, height: side), spread.scale) { x in
            if let green = lines.seal(z) { Kit.put(green, CGRect(x: (side - z) / 2, y: (side - z) / 2, width: z, height: z), in: x) }
        }
    }
}
