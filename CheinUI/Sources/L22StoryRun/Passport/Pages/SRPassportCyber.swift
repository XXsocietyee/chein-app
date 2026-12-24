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

    var count: Int { SRPassportSurvivalSpread.count }

    func sheet(_ index: Int) -> SRPassportSheet {
        let face = spread.face(at: index), upper = face.upper
        switch face.kind {
        case .journey: return journey(upper)
        case let .visas(i): return plain(upper) { lines.visas(i, upper, in: $0) }
        case .ending where !upper: return plain(upper) { spread.ending(Lines.blue, in: $0) }
        case .tally where !upper: return tally()
        default: return plain(upper) { _ in }
        }
    }

    private func etch(_ upper: Bool, _ draw: (CGContext) -> Void) -> Etching {
        Etching(spread.page, spread.scale) { x in x.translateBy(x: 0, y: upper ? spread.page.height : 0); draw(x) }
    }
    /// 只有斜网和刻上去的字。
    private func plain(_ upper: Bool, _ draw: (CGContext) -> Void) -> SRPassportSheet {
        let face = etch(upper) { x in lines.mesh(in: x); draw(x) }
        return SRPassportSheet(ink: glass.plate(.init(lines: face, town: nil, print: nil, halo: nil), upper: upper), stamped: nil, glow: nil, shine: glass.shine(face))
    }

    /// 光晕用的小图：整本一张，三个点一个像素就够。
    private func halo(_ channel: Int, _ blur: [(Int, Float)], _ draw: (CGContext) -> Void) -> SRPassportCyberGlass.Halo {
        let h = spread.page.height, base = Etching(CGSize(width: spread.page.width, height: h * 2), 1 / 3) { x in x.translateBy(x: 0, y: h); draw(x) }
        let all = blur.map { r, k in base.glow(channel, r).map { $0 * k } }
        return .init(base, all.dropFirst().reduce(all[0]) { zip($0, $1).map(+) }, half: h)
    }
    /// 照片、路线、印那两页。印是荧光墨，盖下去才有，所以画在 stamped 里；一直亮着的路线在 glow 里。
    private func journey(_ upper: Bool) -> SRPassportSheet {
        let face = etch(upper) { x in
            lines.mesh(in: x)
            guard !upper else { return }
            lines.rose(in: x); lines.gem(in: x); spread.words(Lines.blue, in: x); spread.code(Kit.rgb(0, 0, 255, 0.97), in: x); spread.credit(lines.road, Kit.rgb(0, 0, 255, 0.8), in: x)
        }
        var plate = SRPassportCyberGlass.Plate(lines: face, town: etch(upper) { x in lines.town(in: x); lines.marks(in: x) }, print: nil, halo: nil, isJourney: true)
        var sheet = SRPassportSheet(ink: glass.plate(plate, upper: upper), stamped: nil, glow: nil, shine: glass.shine(face))
        if lines.road != nil { sheet.glow = glass.glow(etch(upper) { lines.route(in: $0) }, halo(0, [(1, 0.95), (4, 1.5)]) { lines.route(in: $0) }, upper: upper) }
        if !upper, let seal = lines.seal(Fig.seal.r * 2 * spread.page.width / 0.96) {
            plate.print = etch(upper) { lines.stamp(seal, in: $0) }; plate.halo = halo(1, [(3, 1)]) { lines.stamp(seal, in: $0) }
            sheet.stamped = glass.plate(plate, upper: upper)
        }
        return sheet
    }

    /// 清点：纸条插在刻出来的口袋里，点数是荧光墨。
    private func tally() -> SRPassportSheet {
        var sheet = plain(false) { x in
            for thing in spread.things { if case .echo = thing.kind { Lines.pocket(CGRect(origin: thing.at, size: thing.size).insetBy(dx: -3.6, dy: -3.6), { Kit.rgb(0, 0, 255, $0) }, hair: 1 / spread.scale, in: x) } }
        }
        let ink = sheet.ink
        sheet.ink = spread.face(false) { x in
            Kit.put(ink, spread.rect(false), in: x)
            for thing in spread.things { if case let .echo(rows, step) = thing.kind { spread.lay(spread.slip(rows, step, thing.size, paper: Kit.rgb(236, 238, 235), rag: 0.15, ink: Kit.rgb(20, 24, 28)), thing, 2.2, in: x) } }
        }
        if !spread.content.dice.isEmpty {
            sheet.glow = spread.face(false) { x in
                for thing in spread.things { if case let .die(k) = thing.kind { spread.lay(SRPassportSurvivalSpread.dieInk(spread.content.dice[k], side: thing.size.width, color: Kit.rgb(237, 255, 107), seed: spread.seed &+ UInt32(k), scale: spread.scale), thing, 0, in: x) } }
            }
        }
        return sheet
    }

    // MARK: 会落下来的单件，影子和位置归翻页那边

    /// 插在夹层里的照片，外沿一圈透明的边，朝灯的上边亮；0 和 1，没有就是 nil。
    func photo(_ index: Int, _ size: CGSize) -> CGImage? {
        let shots = spread.shots(), w = spread.page.width, b = w * 0.0085, r = CGRect(origin: .zero, size: size), tint = SRPassportCyberGlass.tint
        guard shots.indices.contains(index) else { return nil }
        return Kit.picture(size, spread.scale) { x in
            let outer = CGPath(roundedRect: r, cornerWidth: w * 0.018, cornerHeight: w * 0.018, transform: nil), inner = CGPath(roundedRect: r.insetBy(dx: b, dy: b), cornerWidth: w * 0.0115, cornerHeight: w * 0.0115, transform: nil)
            x.setFillColor(CGColor(srgbRed: CGFloat(tint.x) * 0.36 + 0.045, green: CGFloat(tint.y) * 0.36 + 0.045, blue: CGFloat(tint.z) * 0.36 + 0.045, alpha: 1)); x.addPath(outer); x.fillPath()
            x.saveGState(); x.addPath(inner); x.clip(); Kit.fill(shots[index], r.insetBy(dx: b, dy: b), in: x)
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
    /// 走过的一站：打过孔的车票；没有照片就排站名。最后那张大的写站名和第几站。
    func stop(_ index: Int, _ size: CGSize) -> CGImage {
        let ticket = SRPassportSurvivalSpread.Ticket(isPlate: false, paper: Kit.rgb(236, 238, 237), tint: Kit.rgb(20, 60, 70, 0.16), ink: Kit.rgb(20, 24, 28), grounds: [Kit.rgb(18, 22, 28), Kit.rgb(15, 42, 46), Kit.rgb(37, 24, 46)], letters: Kit.rgb(243, 230, 0))
        return pocketed(size) { x, r in Kit.put(spread.ticket(index, isBig: size.width > spread.page.width * 0.25, r.size, ticket), r, in: x) }
    }
    /// 热敏纸小票：图打成一格格的点，上下是撕纸的锯齿。
    func item(_ index: Int, _ size: CGSize) -> CGImage {
        let item = spread.content.items[index], side = min(size.width, size.height) * 0.9, n = max(4, Int((side * spread.scale).rounded())), (light, alpha) = spread.relief(item, n, part: 0.64)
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
        return pocketed(size) { x, r in Kit.put(paper, CGRect(x: r.midX - side / 2, y: r.midY - side / 2, width: side, height: side), in: x) }
    }

    // MARK: 封面、封底、桌面、章

    /// 封皮左右和下边各比板子多出页宽的 1.3%，顶边是中缝。
    private var shell: CGSize { CGSize(width: spread.page.width * 1.026, height: spread.page.height + spread.page.width * 0.013) }

    func cover() -> CGImage {
        let w = spread.page.width, size = shell, year = String(spread.content.date.prefix { $0.isNumber })
        return glass.shell(size, Etching(size, spread.scale) { x in
            x.translateBy(x: size.width / 2, y: size.height / 2)
            lines.facets(.zero, w * 0.245, layers: 30, twist: 0.062, in: x)
            x.setFillColor(Lines.blue); Fig.paw(CGPoint(x: 0, y: w * 0.006), w * 0.036, in: x)
            for (part, side) in [(String(year.prefix(2)), -1), (String(year.dropFirst(2)), 1)] as [(String, CGFloat)] {
                Kit.write(part, w * 0.085, Kit.bold, Lines.blue, at: CGPoint(x: side * w * 0.395, y: w * 0.034), align: 0.5, in: x)
            }
        })
    }
    func back() -> CGImage { glass.shell(shell, nil) }
    func desk(_ size: CGSize) -> CGImage { glass.road(size) }

    /// 圆章，边长是印的半径的 2.1 倍：一块透明的塑料，隔着它看得见底面的荧光墨。侧面是一圈圈叠上去的边，顶上一道反光。
    func seal() -> CGImage {
        let side = Fig.seal.r * 2.1 * spread.page.width, r = side * 0.475, z = side * 0.91, high = side * 0.04, green = lines.seal(z), tint = SRPassportCyberGlass.tint
        return Kit.picture(CGSize(width: side, height: side), spread.scale) { x in
            x.translateBy(x: side / 2, y: side / 2 + high / 2)
            x.setFillColor(CGColor(srgbRed: CGFloat(tint.x) * 0.33, green: CGFloat(tint.y) * 0.33, blue: CGFloat(tint.z) * 0.33, alpha: 0.30)); Kit.dot(.zero, r, in: x)
            if let green {
                x.beginTransparencyLayer(auxiliaryInfo: nil); Kit.put(green, CGRect(x: -z / 2, y: -z / 2, width: z, height: z), in: x)
                x.setBlendMode(.sourceIn); x.setFillColor(Kit.rgb(218, 235, 63)); x.fill(CGRect(x: -side / 2, y: -side / 2, width: side, height: side)); x.endTransparencyLayer()
            }
            func ring(_ y: CGFloat, _ low: Double, _ high: Double) {
                let box = CGRect(x: -r + 0.8, y: y - r + 0.8, width: (r - 0.8) * 2, height: (r - 0.8) * 2)
                x.saveGState(); x.addEllipse(in: box); x.setLineWidth(1.2); x.replacePathWithStrokedPath(); x.clip()
                Kit.linear([Kit.rgb(168, 242, 250, high), Kit.rgb(168, 242, 250, low)], [0, 1], from: CGPoint(x: -r * 0.34, y: y - r * 0.94), to: CGPoint(x: 0, y: y), in: x); x.restoreGState()
            }
            for i in 0..<10 { ring(-CGFloat(i) / 10 * high, 0.05, 0.39) }
            ring(-high, 0.16, 0.96)
            x.addEllipse(in: CGRect(x: -r, y: -high - r, width: r * 2, height: r * 2)); x.clip()
            x.setFillColor(Kit.rgb(184, 235, 255, 0.035)); x.fill(CGRect(x: -side / 2, y: -side / 2 - high, width: side, height: side))
            // 斜着的一条灯管
            x.rotate(by: atan2(0.78, 0.62)); x.setFillColor(Kit.rgb(184, 235, 255, 0.10)); x.fill(CGRect(x: -side * 0.455, y: -side, width: side * 0.32, height: side * 2))
        }
    }
}
