import SRCore
import SRSkins
import SwiftUI

/// 整屏背景：星尘的星点、纸本的纸纹、末世的天气、城市的夜光。减弱动态时停住，减弱透明时只剩底色。
struct SkinBackdrop: View {
    let skin: Skin
    let reducedMotion: Bool
    @Environment(\.accessibilityReduceTransparency) private var solid

    var body: some View {
        Group {
            if solid {
                Color(skin.ground)
            } else {
                TimelineView(.animation(minimumInterval: 1 / 30, paused: reducedMotion || !moves)) { timeline in
                    // 取余：时间戳太大，直接乘会丢小数
                    let time = reducedMotion || !moves ? 0 : timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3600)
                    Canvas(opaque: true) { context, size in draw(&context, Double(size.width), Double(size.height), time) }
                }
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    private var moves: Bool { skin.look == .stardust || skin.floor.rain > 0 || skin.floor.snow > 0 }

    private func draw(_ c: inout GraphicsContext, _ w: Double, _ h: Double, _ time: Double) {
        let all = Path(CGRect(x: 0, y: 0, width: w, height: h))
        c.fill(all, with: .linearGradient(Gradient(colors: skin.sky.map { Color($0) }), startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
        switch skin.look {
        case .stardust: stars(&c, w, h, time)
        case .paper: if let sheet = skin.sheet { paper(&c, w, h, sheet) }
        case .survival: weather(&c, w, h, time)
        case .cyber: lamps(&c, w, h)
        }
    }

    // MARK: 星尘

    private func stars(_ c: inout GraphicsContext, _ w: Double, _ h: Double, _ time: Double) {
        for i in 0..<220 {
            let near = chance(i), drift = time * (1 + near * 5)
            let x = chance(i + 1000) * w
            let y = (chance(i + 2000) * h + drift).truncatingRemainder(dividingBy: h)
            let r = 0.35 + near * near * 1.3, twinkle = 0.6 + 0.4 * sin(time * 1.3 + Double(i))
            c.fill(circle(x, y, r), with: .color(Color(skin.ink).opacity((0.18 + near * 0.6) * twinkle)))
        }
    }

    // MARK: 纸本

    private func paper(_ c: inout GraphicsContext, _ w: Double, _ h: Double, _ sheet: Skin.Sheet) {
        let area = w * h / (390 * 844)
        let span = sheet.length.upperBound - sheet.length.lowerBound, fade = sheet.alpha.upperBound - sheet.alpha.lowerBound
        // 深浅各分三档一起画，不必一根一根描
        for tone in 0..<6 {
            var path = Path()
            for i in stride(from: tone, to: Int(Double(sheet.count) * area), by: 6) {
                let x = chance(i) * w, y = chance(i + 5000) * h, turn = chance(i + 10000) * 2 * .pi
                let long = sheet.length.lowerBound + pow(chance(i + 15000), 1.6) * span
                let bend = turn + (chance(i + 20000) - 0.5) * 0.7
                let end = CGPoint(x: x + cos(turn) * long, y: y + sin(turn) * long)
                let middle = CGPoint(x: x + cos(bend) * long / 2, y: y + sin(bend) * long / 2)
                path.move(to: CGPoint(x: x, y: y))
                path.addQuadCurve(to: end, control: middle)
            }
            let alpha = sheet.alpha.lowerBound + Double(tone / 2) / 2 * fade
            c.stroke(path, with: .color(Color(tone % 2 == 0 ? sheet.fibre : sheet.fibreLight).opacity(alpha)), lineWidth: 0.8)
        }
        for i in 0..<Int(Double(sheet.specks) * area) {
            c.fill(circle(chance(i + 30000) * w, chance(i + 31000) * h, 0.3 + chance(i + 32000) * 0.5), with: .color(Color(sheet.fibre)))
        }
        for i in 0..<Int(Double(sheet.gold) * area) {
            let r = 0.5 + pow(chance(i + 42000), 5) * 4
            c.fill(circle(chance(i + 40000) * w, chance(i + 41000) * h, r), with: .color(Color(skin.accent).opacity(0.35 + chance(i + 43000) * 0.45)))
        }
        if sheet.isRuled {
            let rules: [(Double, Double, Double)] = [(24, 1.3, 0.5), (28, 0.6, 0.38)]
            for (inset, width, alpha) in rules {
                for x in [inset, w - inset] {
                    c.fill(Path(CGRect(x: x - width / 2, y: 0, width: width, height: h)), with: .color(Color(skin.accent).opacity(alpha)))
                }
            }
        }
        if sheet.isFoxed {
            let brown = Color(sheet.fibre)
            let edges: [(Double, Double)] = [(0, 34), (w, w - 34)]
            for (from, to) in edges {
                c.fill(Path(CGRect(x: min(from, to), y: 0, width: 34, height: h)),
                       with: .linearGradient(Gradient(colors: [brown.opacity(0.35), brown.opacity(0)]), startPoint: CGPoint(x: from, y: 0), endPoint: CGPoint(x: to, y: 0)))
            }
        }
    }

    // MARK: 末世

    private func weather(_ c: inout GraphicsContext, _ w: Double, _ h: Double, _ time: Double) {
        let ink = Color(skin.floor.ink)
        if skin.floor.sun > 0 {
            glow(&c, at: CGPoint(x: w * 0.82, y: h * 0.08), w * 0.9, Color(skin.ink).opacity(0.4))
        }
        for i in 0..<Int(220 * skin.floor.rain) {
            let near = 0.3 + chance(i) * 0.7, long = (14 + chance(i + 1000) * 28) * near * 1.3, fall = h + 60
            let start = chance(i + 2000) * fall
            let y = (start + time * 1500 * near).truncatingRemainder(dividingBy: fall) - 30
            let x = chance(i + 3000) * w * 1.4 - y * 0.3
            var drop = Path()
            drop.move(to: CGPoint(x: x, y: y))
            drop.addLine(to: CGPoint(x: x + long * 0.3, y: y - long))
            c.stroke(drop, with: .color(ink.opacity(0.14 + near * 0.22)), lineWidth: near * 1.3)
        }
        for i in 0..<Int(220 * skin.floor.snow) {
            let near = chance(i), fall = h + 12
            let start = chance(i + 2000) * fall
            let y = (start + time * (14 + near * 50)).truncatingRemainder(dividingBy: fall) - 6
            let sway = sin(time * 0.8 + Double(i)) * 14 * (0.4 + near)
            let x = chance(i + 1000) * w + sway
            c.fill(circle(x, y, 0.6 + near * 2.6), with: .color(.white.opacity(0.35 + near * 0.55)))
        }
    }

    // MARK: 城市

    /// 街上没对上焦的灯：强调色和第二色，越到夜里越亮。
    private func lamps(_ c: inout GraphicsContext, _ w: Double, _ h: Double) {
        for i in 0..<18 {
            let at = CGPoint(x: chance(i) * w, y: h * (0.3 + chance(i + 100) * 0.35))
            glow(&c, at: at, 14 + chance(i + 200) * 40, Color(i % 2 == 0 ? skin.accent : skin.accent2).opacity(0.08 + 0.16 * skin.floor.neon))
        }
    }

    // MARK: 画法

    private func glow(_ c: inout GraphicsContext, at: CGPoint, _ radius: Double, _ color: Color) {
        c.fill(circle(Double(at.x), Double(at.y), radius), with: .radialGradient(Gradient(colors: [color, color.opacity(0)]), center: at, startRadius: 0, endRadius: CGFloat(radius)))
    }

    private func circle(_ x: Double, _ y: Double, _ r: Double) -> Path {
        Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
    }

    /// 0～1，同一个号永远同一个数，每次重画位置才不跳。
    private func chance(_ i: Int) -> Double {
        let v = sin(Double(i) * 127.1 + 311.7) * 43758.5
        return v - v.rounded(.down)
    }
}

#Preview("二十套") {
    ScrollView {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 5), spacing: 8) {
            ForEach(Look.allCases, id: \.self) { look in
                ForEach(Palette.allCases, id: \.self) { palette in
                    let skin = Skin.of(look, palette)
                    VStack(spacing: 6) {
                        Text("失物").font(SkinFont.title(24))
                        Text("带子").font(SkinFont.body(look, 14))
                        Text("20").foregroundStyle(Color(skin.die.number)).padding(6).background(Color(skin.die.body), in: Circle())
                    }
                    .foregroundStyle(Color(skin.ink))
                    .frame(maxWidth: .infinity, minHeight: 150)
                    .background { SkinBackdrop(skin: skin, reducedMotion: true) }
                    .clipped()
                }
            }
        }
    }
}
