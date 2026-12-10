import SwiftUI

// Owner decision 1 / 4 (2026-12-06): the prototype's materials, drawn natively once per size (static `Canvas`, no
// timeline, no image assets).
// - `CYPaperTexture`: the five 纸本 papers (`web/src/world/paper.js` PAPER): 乌金笺 gold flecks, 牛皮纸 short dense
//   fibres and bark specks, 红格信笺 vermilion double rules, 旧纸 foxed margins, 宣纸 long bast fibres.
// - `CYKnitTexture`: the 圣诞 knitted sweater (`xmas.js` knitFabric): every stitch a V of two lit loops, plain navy
//   wool, and one ivory / berry Fair Isle yoke band at the very top only (never behind the reading column).
// Both stay quiet enough that story text keeps ≥ 4.5:1 (prototype rule: story text vs paper ≥ 7:1).

/// Deterministic 0…1 noise for procedural textures.
enum CYTextureNoise {
    static func unit(_ n: Int, _ salt: Int) -> Double {
        var x = UInt64(bitPattern: Int64(n &* 747_796_405 &+ salt &* 2_891_336_453 &+ 1_013_904_223))
        x = ((x >> ((x >> 28) &+ 4)) ^ x) &* 277_803_737
        x = (x >> 22) ^ x
        return Double(x % 10_000) / 10_000.0
    }
}

/// One of the five 纸本 papers, full bleed. `tile` (pop-ups, cards) leaves out the edge foxing and the side rules.
struct CYPaperTexture: View {
    let paper: CYThemeLook.Paper
    var tile = false

    /// `paper.js` PAPER: the sheet colour, fibre count per phone screen, fibre length, alpha, dark / light fibre colours.
    struct Spec {
        let base: CYRGB
        let fibres: Int
        let length: ClosedRange<Double>
        let alpha: ClosedRange<Double>
        let dark: CYRGB
        let light: CYRGB
        let cloud: Double
    }

    static func spec(_ paper: CYThemeLook.Paper) -> Spec {
        switch paper {
        case .wujin: return Spec(base: CYRGB(hex: 0x1C1A18), fibres: 240, length: 6...26, alpha: 0.05...0.10,
                                 dark: CYRGB(hex: 0x564A3A), light: CYRGB(hex: 0x786C56), cloud: 0.035)
        case .kraft: return Spec(base: CYRGB(hex: 0xD2B286), fibres: 900, length: 2...10, alpha: 0.10...0.20,
                                 dark: CYRGB(hex: 0x8C6840), light: CYRGB(hex: 0xECD4B0), cloud: 0.03)
        case .ruled: return Spec(base: CYRGB(hex: 0xF2EAD8), fibres: 420, length: 8...34, alpha: 0.07...0.14,
                                 dark: CYRGB(hex: 0xBEAE90), light: CYRGB(hex: 0xFFFCF4), cloud: 0.025)
        case .aged: return Spec(base: CYRGB(hex: 0xE4D0A6), fibres: 520, length: 4...18, alpha: 0.08...0.15,
                                dark: CYRGB(hex: 0xAA8C60), light: CYRGB(hex: 0xF4E8CC), cloud: 0.045)
        case .xuan: return Spec(base: CYRGB(hex: 0xF4F0E6), fibres: 380, length: 24...96, alpha: 0.06...0.12,
                                dark: CYRGB(hex: 0xB4AA96), light: CYRGB(hex: 0xFFFFFF), cloud: 0.055)
        }
    }

    var body: some View {
        Canvas(opaque: true, rendersAsynchronously: true) { context, size in
            Self.paint(paper, tile: tile, into: &context, size: size)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    static func paint(_ paper: CYThemeLook.Paper, tile: Bool, into context: inout GraphicsContext, size: CGSize) {
        guard size.width > 1, size.height > 1 else { return }
        let spec = spec(paper)
        let rect = CGRect(origin: .zero, size: size)
        let area = Double(size.width * size.height) / (390 * 844)
        context.fill(Path(rect), with: .color(spec.base.swiftUIColor))
        // Formation: a few large soft clouds, light and dark (rice paper held to the light is the cloudiest).
        for n in 0..<9 {
            let cx = CYTextureNoise.unit(n, 1) * size.width, cy = CYTextureNoise.unit(n, 2) * size.height
            let radius = (0.18 + 0.3 * CYTextureNoise.unit(n, 3)) * max(size.width, size.height)
            let tint: Color = n.isMultiple(of: 2) ? .white : .black
            let shading = GraphicsContext.Shading.radialGradient(
                Gradient(colors: [tint.opacity(spec.cloud * 1.6), tint.opacity(0)]),
                center: CGPoint(x: cx, y: cy), startRadius: 0, endRadius: radius)
            context.fill(Path(ellipseIn: CGRect(x: cx - radius, y: cy - radius, width: radius * 2, height: radius * 2)), with: shading)
        }
        // Fibres: two batched strokes (a half-shade darker, a half-shade lighter than the sheet).
        var dark = Path(), light = Path()
        let count = Int(Double(spec.fibres) * area)
        for n in 0..<count {
            let x = CYTextureNoise.unit(n, 11) * size.width, y = CYTextureNoise.unit(n, 12) * size.height
            let length = spec.length.lowerBound + pow(CYTextureNoise.unit(n, 13), 1.6) * (spec.length.upperBound - spec.length.lowerBound)
            let angle = CYTextureNoise.unit(n, 14) * .pi * 2
            let bend = (CYTextureNoise.unit(n, 15) - 0.5) * (paper == .xuan ? 0.5 : 0.7)
            let end = CGPoint(x: x + cos(angle) * length, y: y + sin(angle) * length)
            let control = CGPoint(x: x + cos(angle + bend) * length * 0.5, y: y + sin(angle + bend) * length * 0.5)
            if CYTextureNoise.unit(n, 16) < 0.55 {
                dark.move(to: CGPoint(x: x, y: y)); dark.addQuadCurve(to: end, control: control)
            } else {
                light.move(to: CGPoint(x: x, y: y)); light.addQuadCurve(to: end, control: control)
            }
        }
        let alpha = (spec.alpha.lowerBound + spec.alpha.upperBound) / 2
        context.stroke(dark, with: .color(spec.dark.swiftUIColor.opacity(alpha)), lineWidth: paper == .xuan ? 0.7 : 0.8)
        context.stroke(light, with: .color(spec.light.swiftUIColor.opacity(alpha)), lineWidth: paper == .xuan ? 0.7 : 0.8)
        switch paper {
        case .kraft:
            // A few tiny dark bark specks.
            var specks = Path()
            for n in 0..<Int(90 * area) {
                let s = 0.4 + 0.9 * CYTextureNoise.unit(n, 21)
                specks.addRect(CGRect(x: CYTextureNoise.unit(n, 22) * size.width, y: CYTextureNoise.unit(n, 23) * size.height,
                                      width: s, height: s * (0.5 + CYTextureNoise.unit(n, 24))))
            }
            context.fill(specks, with: .color(CYRGB(hex: 0x4E341A).swiftUIColor.opacity(0.22)))
        case .wujin:
            // Sparse gold-leaf flecks, mostly tiny, a rare larger flake.
            var gold = Path()
            for n in 0..<Int(70 * area) {
                let s = 0.5 + pow(CYTextureNoise.unit(n, 31), 5) * 4.5
                let cx = CYTextureNoise.unit(n, 32) * size.width, cy = CYTextureNoise.unit(n, 33) * size.height
                let corners = 3 + Int(CYTextureNoise.unit(n, 34) * 3)
                for k in 0..<corners {
                    let a = Double(k) / Double(corners) * .pi * 2 + CYTextureNoise.unit(n, 35 + k)
                    let r = s * (0.4 + 0.8 * CYTextureNoise.unit(n, 41 + k))
                    let point = CGPoint(x: cx + cos(a) * r, y: cy + sin(a) * r)
                    if k == 0 { gold.move(to: point) } else { gold.addLine(to: point) }
                }
                gold.closeSubpath()
            }
            context.fill(gold, with: .color(CYRGB(hex: 0xDDB060).swiftUIColor.opacity(0.6)))
        case .aged where !tile:
            // Foxing and a sun-browned margin at the left and right edges only; the writing area stays clean.
            let margin: CGFloat = 34
            for (x0, sign) in [(CGFloat(0), CGFloat(1)), (size.width, CGFloat(-1))] {
                context.fill(Path(CGRect(x: min(x0, x0 + sign * margin), y: 0, width: margin, height: size.height)),
                             with: .linearGradient(Gradient(colors: [CYRGB(hex: 0x966830).swiftUIColor.opacity(0.2), .clear]),
                                                   startPoint: CGPoint(x: x0, y: 0), endPoint: CGPoint(x: x0 + sign * margin, y: 0)))
            }
            for n in 0..<Int(46 * area) {
                let side = CYTextureNoise.unit(n, 51) < 0.5
                let d = pow(CYTextureNoise.unit(n, 52), 1.8) * 26
                let x = side ? d : size.width - d, y = CYTextureNoise.unit(n, 53) * size.height
                let r = 1.2 + pow(CYTextureNoise.unit(n, 54), 3) * 10
                context.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                             with: .radialGradient(Gradient(colors: [CYRGB(hex: 0x925C28).swiftUIColor.opacity(0.18), .clear]),
                                                   center: CGPoint(x: x, y: y), startRadius: 0, endRadius: r))
            }
        case .ruled where !tile:
            // The printed vermilion 朱丝栏 frame: a double rule down each side.
            var outer = Path(), inner = Path()
            for x in [24, size.width - 24] { outer.move(to: CGPoint(x: x, y: 0)); outer.addLine(to: CGPoint(x: x, y: size.height)) }
            for x in [28, size.width - 28] { inner.move(to: CGPoint(x: x, y: 0)); inner.addLine(to: CGPoint(x: x, y: size.height)) }
            context.stroke(outer, with: .color(CYRGB(hex: 0xB22E24).swiftUIColor.opacity(0.5)), lineWidth: 1.3)
            context.stroke(inner, with: .color(CYRGB(hex: 0xB22E24).swiftUIColor.opacity(0.38)), lineWidth: 0.6)
        default:
            break
        }
    }
}

/// The 圣诞 knitted sweater surface. `yoke` adds the one Fair Isle band (stripes, dots, snowflakes) at the top.
struct CYKnitTexture: View {
    var yoke = false
    /// The reading wash (dark centre column) that keeps white text over 4.5:1 on any stitch.
    var readingWash = true

    /// `xmas.js` KNIT_COL: navy body, darker navy, ivory, berry red, gold.
    enum Wool: CaseIterable {
        case navy, ivory, berry
        var color: CYRGB {
            switch self {
            case .navy: return CYRGB(hex: 0x1F2B5E)
            case .ivory: return CYRGB(hex: 0xEFE7D6)
            case .berry: return CYRGB(hex: 0xB8333A)
            }
        }
    }
    static let gap = CYRGB(hex: 0x0D1430)
    static let stitch = CGSize(width: 9, height: 8)
    private static let flake = ["...w...", ".w.w.w.", "..www..", "wwwwwww", "..www..", ".w.w.w.", "...w..."]

    /// `xmas.js` knitChart yoke rows (row → column → wool). Rows outside the band are plain navy.
    static func yokeWool(row: Int, column c: Int) -> Wool {
        switch row {
        case 0, 2, 16, 18: return .berry
        case 1: return c % 4 == 1 ? .ivory : .berry
        case 17: return c % 4 == 3 ? .ivory : .berry
        case 4, 14: return c % 6 == 0 || c % 6 == 3 ? .ivory : .navy
        case 6...12:
            let k = c % 10
            guard (1...7).contains(k) else { return .navy }
            let line = Array(flake[row - 6])
            return line[k - 1] == "w" ? .ivory : .navy
        default: return .navy
        }
    }

    var body: some View {
        Canvas(opaque: true, rendersAsynchronously: true) { context, size in
            Self.paint(yoke: yoke, readingWash: readingWash, into: &context, size: size)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    static func paint(yoke: Bool, readingWash: Bool, into context: inout GraphicsContext, size: CGSize) {
        guard size.width > 1, size.height > 1 else { return }
        context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(gap.swiftUIColor))
        let s = stitch.width, r = stitch.height
        let columns = Int(ceil(size.width / s)) + 1, rows = Int(ceil(size.height / r)) + 1
        // Batched: per wool, a body path and a lit (upper) path, in three brightness buckets for fibre variation.
        var bodies: [Wool: [Path]] = [:], lights: [Wool: Path] = [:]
        for wool in Wool.allCases { bodies[wool] = [Path(), Path(), Path()]; lights[wool] = Path() }
        for row in 0..<rows {
            for column in 0..<columns {
                let wool = yoke && row < 19 ? yokeWool(row: row, column: column) : .navy
                let cx = CGFloat(column) * s + s / 2 + (row.isMultiple(of: 2) ? -0.4 : 0.4)
                let cy = CGFloat(row) * r + r / 2
                let bucket = Int(CYTextureNoise.unit(row &* 131 &+ column, 7) * 3)
                for side: CGFloat in [-1, 1] {
                    let loop = CGRect(x: -s * 0.27, y: -r * 0.78, width: s * 0.54, height: r * 1.56)
                    let place = CGAffineTransform(translationX: cx + side * s * 0.23, y: cy).rotated(by: side * -0.5)
                    bodies[wool]?[bucket].addPath(Path(ellipseIn: loop), transform: place)
                    let lit = CGRect(x: -s * 0.16, y: -r * 0.66, width: s * 0.32, height: r * 0.7)
                    lights[wool]?.addPath(Path(ellipseIn: lit), transform: place)
                }
            }
        }
        for wool in Wool.allCases {
            let base = wool.color.swiftUIColor
            for (bucket, path) in (bodies[wool] ?? []).enumerated() {
                context.fill(path, with: .color(base.opacity(1)))
                if bucket != 1 { context.fill(path, with: .color((bucket == 0 ? Color.black : Color.white).opacity(0.05))) }
            }
            context.fill(lights[wool] ?? Path(), with: .color(Color.white.opacity(wool == .navy ? 0.07 : 0.16)))
        }
        // A soft warm lamp from the top left; the fabric falls into shadow at the bottom right.
        context.fill(Path(CGRect(origin: .zero, size: size)), with: .radialGradient(
            Gradient(stops: [.init(color: CYRGB(hex: 0xFFECC8).swiftUIColor.opacity(0.08), location: 0),
                             .init(color: .clear, location: 0.5),
                             .init(color: CYRGB(hex: 0x040612).swiftUIColor.opacity(0.4), location: 1)]),
            center: CGPoint(x: size.width * 0.2, y: size.height * 0.1), startRadius: 0, endRadius: size.height * 1.05))
        guard readingWash else { return }
        let wash = CYRGB(hex: 0x080C1E).swiftUIColor
        context.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(
            Gradient(stops: [.init(color: wash.opacity(0.2), location: 0), .init(color: wash.opacity(0.46), location: 0.12),
                             .init(color: wash.opacity(0.46), location: 0.88), .init(color: wash.opacity(0.2), location: 1)]),
            startPoint: .zero, endPoint: CGPoint(x: size.width, y: 0)))
    }
}

/// The three frozen springs (design system v3 §10.2, owner 2026-12-05): soft 260/26 for large surfaces, standard
/// 400/30 for controls and panels, bouncy 300/20 for small pieces (< 48 pt). Entrances may overshoot, exits never.
extension CYMotion {
    static let springSoft = Animation.interpolatingSpring(mass: 1, stiffness: 260, damping: 26)
    static let springStandard = Animation.interpolatingSpring(mass: 1, stiffness: 400, damping: 30)
    static let springBouncy = Animation.interpolatingSpring(mass: 1, stiffness: 300, damping: 20)
    /// The 圣诞 card lands a beat after its sheet.
    static let springSoftLate = springSoft.delay(Delay.heroBand)
}

/// 圣诞寻树 tones (the xmas palette's wool, paper and route colours) for the route picker and the card.
enum CYXmasTone {
    /// Route outline, route letters and tree numbers.
    static let night = CYRGB(hex: 0x0B1030)
    /// Tree marks.
    static let ivory = CYRGB(hex: 0xF2E6CF)
    static let navy = CYRGB(hex: 0x1A2550)
    static let wool = CYRGB(hex: 0x22305C)
    static let frost = CYRGB(hex: 0xAEB8D6)
    static let berry = CYRGB(hex: 0xE9545B)
    static let berryDeep = CYRGB(hex: 0x8E1F2A)
    static let gold = CYRGB(hex: 0xE2B65A)
    /// The printed card: warm paper, brown ink, the date line, the header shade.
    static let cardPaper = CYRGB(hex: 0xF7F1E3)
    static let cardInk = CYRGB(hex: 0x2E2416)
    static let cardSub = CYRGB(hex: 0x6E5426)
    static let shade = CYRGB(hex: 0x0A0C1C)
    /// Route colours (prototype `XROUTE_COL`): sky, rose, lilac, mint, apricot, frost.
    static let routeHex: [UInt32] = [0x7CC8FF, 0xFF8FB1, 0xB9A2FF, 0x7FE3C4, 0xFFB27A, 0xE6E9F2]
    /// Route colours by route index.
    static func route(_ index: Int) -> Color { CYRGB(hex: XmasRouteStyle.color(at: index)).swiftUIColor }
}
