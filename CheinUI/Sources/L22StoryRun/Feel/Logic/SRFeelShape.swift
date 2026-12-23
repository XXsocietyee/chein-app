import Foundation

struct SRFeelPoint: Equatable, Sendable { var x: Double, y: Double }

/// 心、星、闪电的样子。中心在 (0, 0)，原来是画在 24 × 24 里的。
struct SRFeelShape: Sendable {
    struct Grain: Equatable, Sendable { var x: Double, y: Double, angle: Double, speed: Double, radius: Double, phase: Double }
    /// 描边一圈 121 个点，头尾重合；里面撒 240 颗。
    var line: [SRFeelPoint], grains: [Grain]
    /// 图形的中心在 24 格里的哪一行。
    var middle: Double

    static let heart = "M12 20.5s-7.5-4.6-7.5-10.2A4.3 4.3 0 0 1 12 7.6a4.3 4.3 0 0 1 7.5 2.7c0 5.6-7.5 10.2-7.5 10.2z"
    static let star = "M12 3l2.4 5.6 6.1.6-4.6 4 1.4 6-5.3-3.2L6.7 19.2l1.4-6-4.6-4 6.1-.6z"
    static let bolt = "M13.5 2.5 5 13.5h5.5L9.5 21.5 19 10h-6z"
    private static let made: [DGStat: SRFeelShape] = Dictionary(uniqueKeysWithValues: DGStat.allCases.map { ($0, build($0)) })

    static func make(_ stat: DGStat) -> SRFeelShape { made[stat]! }

    private static func build(_ stat: DGStat) -> SRFeelShape {
        let middle: Double = stat == .hp ? 13.4 : stat == .luck ? 11.6 : 12
        let outline = SRFeelPath.points(stat == .hp ? heart : stat == .luck ? star : bolt)
        var far = [0.0]
        for i in outline.indices.dropFirst() { far.append(far[i - 1] + hypot(outline[i].x - outline[i - 1].x, outline[i].y - outline[i - 1].y)) }
        var k = 0
        let line = (0...120).map { i -> SRFeelPoint in
            let want = far.last! * Double(i) / 120
            while k < far.count - 2, far[k + 1] < want { k += 1 }
            let t = far[k + 1] > far[k] ? (want - far[k]) / (far[k + 1] - far[k]) : 0
            return SRFeelPoint(x: outline[k].x + (outline[k + 1].x - outline[k].x) * t - 12, y: outline[k].y + (outline[k + 1].y - outline[k].y) * t - middle)
        }
        var r = DGRandom(seed: 7), grains: [Grain] = []
        while grains.count < 240 {
            let p = SRFeelPoint(x: Double.random(in: 0...24, using: &r) - 12, y: Double.random(in: 0...24, using: &r) - middle)
            guard contains(line, p) else { continue }
            grains.append(Grain(x: p.x, y: p.y, angle: .random(in: 0...(2 * .pi), using: &r), speed: .random(in: 30...210, using: &r), radius: .random(in: 0.7...2.3, using: &r), phase: .random(in: 0...9, using: &r)))
        }
        return SRFeelShape(line: line, grains: grains, middle: middle)
    }

    static func contains(_ line: [SRFeelPoint], _ p: SRFeelPoint) -> Bool {
        var inside = false
        for i in 0..<line.count - 1 {
            let a = line[i], b = line[i + 1]
            if (a.y > p.y) != (b.y > p.y), p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x { inside.toggle() }
        }
        return inside
    }
}

/// 把 SVG 的 d 变成一串点。只认这三个图形用到的：M L H S C A Z，大小写都行。
enum SRFeelPath {
    static func points(_ d: String) -> [SRFeelPoint] {
        var tokens: [String] = [], number = ""
        func flush() { if !number.isEmpty { tokens.append(number); number = "" } }
        for c in d {
            if c.isLetter { flush(); tokens.append(String(c)) }
            else if c == " " || c == "," { flush() }
            else { if c == "-" || c == "." && number.contains(".") { flush() }; number.append(c) }
        }
        flush()
        var out: [SRFeelPoint] = [], at = SRFeelPoint(x: 0, y: 0), start = at, handle: SRFeelPoint?, i = 0, command: Character = "M"
        func next() -> Double { defer { i += 1 }; return i < tokens.count ? Double(tokens[i]) ?? 0 : 0 }
        while i < tokens.count {
            if tokens[i].first!.isLetter { command = tokens[i].first!; i += 1 }
            let base = command.isLowercase ? at : SRFeelPoint(x: 0, y: 0)
            func point() -> SRFeelPoint { let x = next(), y = next(); return SRFeelPoint(x: base.x + x, y: base.y + y) }
            var bend: SRFeelPoint?
            switch command.lowercased() {
            case "m": at = point(); start = at; out.append(at); command = command == "m" ? "l" : "L"
            case "l": at = point(); out.append(at)
            case "h": at.x = base.x + next(); out.append(at)
            case "c", "s":
                let a = command.lowercased() == "c" ? point() : handle.map { SRFeelPoint(x: 2 * at.x - $0.x, y: 2 * at.y - $0.y) } ?? at, b = point(), e = point()
                for k in 1...24 { let t = Double(k) / 24, u = 1 - t, w = (u * u * u, 3 * u * u * t, 3 * u * t * t, t * t * t)
                    out.append(SRFeelPoint(x: w.0 * at.x + w.1 * a.x + w.2 * b.x + w.3 * e.x, y: w.0 * at.y + w.1 * a.y + w.2 * b.y + w.3 * e.y)) }
                at = e; bend = b
            case "a":
                let r = next(); _ = next(); _ = next(); let large = next() != 0, sweep = next() != 0, e = point()
                out += arc(from: at, to: e, radius: r, large: large, sweep: sweep); at = e
            default: if at != start { out.append(start) }; at = start
            }
            handle = bend
        }
        return out
    }

    private static func arc(from a: SRFeelPoint, to b: SRFeelPoint, radius: Double, large: Bool, sweep: Bool) -> [SRFeelPoint] {
        let dx = (b.x - a.x) / 2, dy = (b.y - a.y) / 2, half = hypot(dx, dy)
        guard half > 0 else { return [] }
        let r = max(radius, half), h = (r * r - half * half).squareRoot() * (large == sweep ? -1 : 1)
        let c = SRFeelPoint(x: a.x + dx - dy / half * h, y: a.y + dy + dx / half * h)
        let from = atan2(a.y - c.y, a.x - c.x)
        var turn = atan2(b.y - c.y, b.x - c.x) - from
        if sweep, turn < 0 { turn += 2 * .pi } else if !sweep, turn > 0 { turn -= 2 * .pi }
        return (1...20).map { k in let t = from + turn * Double(k) / 20; return SRFeelPoint(x: c.x + cos(t) * r, y: c.y + sin(t) * r) }
    }
}
