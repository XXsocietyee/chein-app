import SRCore
import SRStory
import SwiftUI

/// 四套主题的底：星尘是星和薄云，纸本是纸纹和金屑，末世是天气，城市是夜里的楼。全部现画，不用图。
struct StoryFrontBackdrop: View {
    @Environment(\.storySkin) private var skin
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let stars = StoryFrontMark.scatter(90, seed: 7)
    private static let fibres = StoryFrontMark.scatter(260, seed: 21)
    private static let flecks = StoryFrontMark.scatter(46, seed: 33)
    private static let drops = StoryFrontMark.scatter(70, seed: 45)
    private static let towers = StoryFrontMark.scatter(14, seed: 57)
    private static let windows = StoryFrontMark.scatter(110, seed: 69)

    private var moves: Bool {
        guard !reduceMotion else { return false }
        return skin.look == .stardust || (skin.look == .survival && StoryFrontWeather(skin.pal) != .clear)
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !moves)) { timeline in
            // 减弱动态时停在同一刻。取余是为了让小数够细。
            let time = moves ? timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3600) : 0
            Canvas { context, size in
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(skin.ground))
                switch skin.look {
                case .stardust: stardust(context, size, time)
                case .paper: paper(context, size)
                case .survival: weather(context, size, time)
                case .cyber: city(context, size)
                }
            }
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    private func glow(_ context: GraphicsContext, _ centre: CGPoint, _ radius: CGFloat, _ color: Color) {
        let box = CGRect(x: centre.x - radius, y: centre.y - radius, width: radius * 2, height: radius * 2)
        context.fill(Path(ellipseIn: box), with: .radialGradient(Gradient(colors: [color, color.opacity(0)]), center: centre, startRadius: 0, endRadius: radius))
    }

    private func stardust(_ context: GraphicsContext, _ size: CGSize, _ time: Double) {
        glow(context, CGPoint(x: size.width * 0.15, y: size.height * 0.62), size.width * 0.6, skin.ink.opacity(0.07))
        glow(context, CGPoint(x: size.width * 0.9, y: size.height * 0.55), size.width * 0.55, skin.ink.opacity(0.06))
        for star in Self.stars {
            let radius = 0.4 + star.size * 1.1, blink = 0.75 + 0.25 * sin(time * (0.6 + star.turn) + star.phase * 6.28)
            context.fill(dot(CGPoint(x: star.x * size.width, y: star.y * size.height), radius), with: .color(skin.ink.opacity((0.18 + star.alpha * 0.55) * blink)))
        }
    }

    private func paper(_ context: GraphicsContext, _ size: CGSize) {
        for fibre in Self.fibres {
            let start = CGPoint(x: fibre.x * size.width, y: fibre.y * size.height), length = 6 + fibre.size * 22, angle = fibre.turn * 6.28
            var path = Path()
            path.move(to: start)
            path.addQuadCurve(to: CGPoint(x: start.x + cos(angle) * length, y: start.y + sin(angle) * length),
                              control: CGPoint(x: start.x + cos(angle + 0.3) * length / 2, y: start.y + sin(angle + 0.3) * length / 2))
            context.stroke(path, with: .color(skin.ink.opacity(0.04 + fibre.alpha * 0.06)), lineWidth: 0.6)
        }
        switch skin.pal {
        case .standard:
            for fleck in Self.flecks {
                let side = 0.8 + pow(fleck.size, 4) * 4, centre = CGPoint(x: fleck.x * size.width, y: fleck.y * size.height)
                var path = Path()
                for k in 0..<4 {
                    let angle = Double(k) / 4 * 6.28 + fleck.turn * 6.28, reach = side * (0.6 + (k % 2 == 0 ? fleck.phase : fleck.alpha) * 0.6)
                    let point = CGPoint(x: centre.x + cos(angle) * reach, y: centre.y + sin(angle) * reach)
                    if k == 0 { path.move(to: point) } else { path.addLine(to: point) }
                }
                path.closeSubpath()
                context.fill(path, with: .color(skin.accent.opacity(0.35 + fleck.alpha * 0.45)))
            }
        case .red:
            let right = Double(size.width), rules: [(Double, Double)] = [(24, 1.3), (28, 0.6), (right - 24, 1.3), (right - 28, 0.6)]
            for (x, width) in rules {
                var line = Path()
                line.move(to: CGPoint(x: x, y: 0)); line.addLine(to: CGPoint(x: x, y: size.height))
                context.stroke(line, with: .color(skin.accent.opacity(0.42)), lineWidth: width)
            }
        case .yellow:
            for x in [0, size.width] {
                context.fill(Path(CGRect(x: x == 0 ? 0 : x - 34, y: 0, width: 34, height: size.height)),
                             with: .linearGradient(Gradient(colors: [skin.inkSoft.opacity(0.2), skin.inkSoft.opacity(0)]), startPoint: CGPoint(x: x, y: 0),
                                                   endPoint: CGPoint(x: x == 0 ? 34 : x - 34, y: 0)))
            }
        case .blue, .white: break
        }
    }

    private func weather(_ context: GraphicsContext, _ size: CGSize, _ time: Double) {
        context.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(Gradient(colors: [skin.inkSoft.opacity(0.24), skin.inkSoft.opacity(0.08), skin.inkSoft.opacity(0)]),
                                                                                  startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
        switch StoryFrontWeather(skin.pal) {
        case .storm: streaks(context, size, time, speed: 0.9, lean: -0.36, length: 46, width: 1)
        case .sand: streaks(context, size, time, speed: 0.12, lean: 3.2, length: 9, width: 1.4)
        case .snow:
            for flake in Self.drops {
                let y = flake.fallen(time, speed: 0.05), x = flake.x + sin(time * 0.5 + flake.phase * 6.28) * 0.02
                context.fill(dot(CGPoint(x: x * size.width, y: y * size.height), 0.8 + flake.size * 1.8), with: .color(skin.ink.opacity(0.25 + flake.alpha * 0.45)))
            }
        case .clear: glow(context, CGPoint(x: size.width * 0.86, y: 0), size.width * 0.8, skin.ink.opacity(0.2))
        case .fog:
            for (index, bank) in Self.drops.prefix(6).enumerated() {
                let drift = sin(time * 0.06 + bank.phase * 6.28) * 0.12
                glow(context, CGPoint(x: (bank.x + drift) * size.width, y: (Double(index) + 0.5) / 6 * size.height), size.width * (0.45 + bank.size * 0.3), skin.ink.opacity(0.05))
            }
        }
    }

    private func streaks(_ context: GraphicsContext, _ size: CGSize, _ time: Double, speed: Double, lean: Double, length: Double, width: Double) {
        for drop in Self.drops {
            let y = drop.fallen(time, speed: speed) * (size.height + length * 2) - length, long = length * (0.4 + drop.size * 0.6)
            let across = size.width * 1.4, x = (drop.x * across + y * lean + across * 8).truncatingRemainder(dividingBy: across) - size.width * 0.2
            let norm = (1 + lean * lean).squareRoot()
            var line = Path()
            line.move(to: CGPoint(x: x, y: y)); line.addLine(to: CGPoint(x: x - lean / norm * long, y: y - long / norm))
            context.stroke(line, with: .color(skin.ink.opacity(0.08 + drop.alpha * 0.22)), lineWidth: width)
        }
    }

    private func city(_ context: GraphicsContext, _ size: CGSize) {
        glow(context, CGPoint(x: size.width * 0.5, y: size.height * 0.86), size.width * 0.8, skin.accent.opacity(0.07))
        let count = Double(Self.towers.count), wide = size.width / count
        for (index, tower) in Self.towers.enumerated() {
            let top = size.height * (0.74 - tower.size * 0.2), box = CGRect(x: Double(index) * wide, y: top, width: wide + 1, height: size.height - top)
            context.fill(Path(box), with: .color(skin.ink.opacity(0.025 + tower.alpha * 0.03)))
        }
        for window in Self.windows {
            let index = min(Self.towers.count - 1, Int(window.x * count)), top = size.height * (0.74 - Self.towers[index].size * 0.2)
            let row = (window.y * (size.height - top - 12) / 9).rounded(.down) * 9
            let box = CGRect(x: (Double(index) + 0.18 + (window.turn * 3).rounded(.down) * 0.24) * wide, y: top + 8 + row, width: wide * 0.14, height: 3)
            context.fill(Path(box), with: .color((window.phase > 0.7 ? skin.accent : skin.ink).opacity(0.08 + window.alpha * 0.2)))
        }
    }

    private func dot(_ centre: CGPoint, _ radius: Double) -> Path {
        Path(ellipseIn: CGRect(x: centre.x - radius, y: centre.y - radius, width: radius * 2, height: radius * 2))
    }
}
