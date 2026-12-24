import Foundation
import SRCore

/// 当着玩家的面再写一遍：快慢照当时的停顿来，停过的地方还会停。照原型 echo.js 的 `live`。
public struct StoryInkTimeline: Equatable, Sendable {
    public static let shortest = 1.5, longest = 5.2, bin = 4.0
    /// 写完以后墨干透要多久。
    public static let drying = 1.8

    public let duration: Double, end: Double
    private let marks: [Double]      // 写到第几格时花掉的时间
    private let pauses: [Double]     // 每一格停了多久，0...1

    /// `cut` 时照整句的快慢写，写到断的地方就停，所以比整句短。
    public init(length: Double, count: Int, dwell: [Int], cut: Double? = nil) {
        end = max(0, min(length, cut ?? length))
        let all = max(1, Int((max(0, length) / Self.bin).rounded(.up)) + 2)
        let pauses = (0..<all).map { i -> Double in
            guard !dwell.isEmpty else { return 0.08 }
            let d = dwell[min(dwell.count - 1, i * dwell.count / all)]
            return max(0.03, Double(min(9, max(0, d))) / 9)
        }
        self.pauses = pauses
        let used = max(1, Int((end / Self.bin).rounded(.up))), whole = max(used, Int((max(0, length) / Self.bin).rounded(.up)))
        var sum = 0.0, marks = [0.0]
        for i in 0..<used {
            let d = pauses[min(i, all - 1)], last = i == used - 1
            let share = last && end > 0 ? min(1, (end - Double(i) * Self.bin) / Self.bin) : 1 // 最后一格可能只写一截
            sum += (0.5 + 3.2 * d * d) * share
            marks.append(sum)
        }
        let left = (used..<max(used, whole)).reduce(0.0) { $0 + 0.5 + 3.2 * pauses[min($1, all - 1)] * pauses[min($1, all - 1)] }
        let total = max(sum + (cut == nil ? 0 : left), .ulpOfOne), span = Self.duration(count: count)
        self.marks = marks.map { $0 / total * span }
        duration = self.marks.last ?? span
    }

    /// 整句写多久只看字数。
    public static func duration(count: Int) -> Double { min(longest, max(shortest, Double(count) * 0.19)) }

    /// 开写后第 t 秒写到哪里。
    public func front(at t: Double) -> Double {
        if t <= 0 { return 0 }
        if t >= duration { return end }
        var low = 0, high = marks.count - 1
        while high - low > 1 { let mid = (low + high) / 2; if marks[mid] <= t { low = mid } else { high = mid } }
        let part = (t - marks[low]) / max(.ulpOfOne, marks[high] - marks[low])
        return min(end, (Double(low) + part) * Self.bin)
    }

    /// 写到这个位置是第几秒；没写到的是 nil。
    public func time(at place: Double) -> Double? {
        guard place <= end else { return nil }
        let p = max(0, place) / Self.bin, i = min(marks.count - 2, Int(p))
        let whole = i == marks.count - 2 ? max(.ulpOfOne, end / Self.bin - Double(i)) : 1
        return marks[i] + min(1, (p - Double(i)) / whole) * (marks[i + 1] - marks[i])
    }

    /// 在这个位置停了多久，0...1。
    public func pause(at place: Double) -> Double { pauses[min(pauses.count - 1, max(0, Int(place / Self.bin)))] }

    public func isDry(at t: Double) -> Bool { t >= duration + Self.drying }
}

/// 一个字此刻的样子。四种材料吃同一份进度，各有各的反应。
public struct StoryInkLook: Equatable, Sendable {
    public var body: Double     // 字本身有多实
    public var blur: Double     // 糊开几点
    public var halo: Double     // 停过的地方留下的一圈
    public var wet: Double      // 还没干的程度

    /// 笔尖前后多宽是过渡，照 kind.js 的 SOFT；多久干，照 WET。
    public static func soft(_ look: Look) -> Double { switch look { case .stardust: 13; case .paper: 9; case .survival, .cyber: 4 } }
    public static func drying(_ look: Look) -> Double { switch look { case .stardust: 1.1; case .paper: 1.5; case .survival: 0.2; case .cyber: 0.3 } }

    /// `age`：写上去多少秒了；nil 是早就写好的。
    public init(_ look: Look, age: Double?, pause: Double) {
        let wet = age.map { exp(-max(0, $0) / Self.drying(look)) } ?? 0
        self.wet = wet
        switch look {
        case .stardust: // 先是一片水光，字慢慢浮出来；停久了过曝
            body = 1 - wet * 0.96; blur = wet * 5; halo = Self.ramp(0.10, 0.9, pause) * (1 - wet)
        case .paper:    // 墨先落下，再慢慢洇
            body = 1 - wet * 0.12; blur = 0; halo = Self.ramp(0.12, 0.6, pause) * (1 - wet * 0.55)
        case .survival: // 手过之处立刻留下；停得久拓得深
            body = 1; blur = 0; halo = 0.76 + 0.24 * pause
        case .cyber:    // 刚亮的时候闪几下；停久了烧白
            let tick = age.map { Int($0 * 26) } ?? 0
            let shake = [0.35, 1, 0.55, 0.2, 1, 0.7, 1][min(6, tick)]
            body = age == nil ? 1 : 1 - (1 - shake) * wet; blur = 0; halo = 0.5 + 0.5 * Self.ramp(0.45, 1, pause)
        }
    }

    static func ramp(_ a: Double, _ b: Double, _ x: Double) -> Double {
        let t = min(1, max(0, (x - a) / (b - a)))
        return t * t * (3 - 2 * t)
    }
}

// MARK: - 墨画在哪

/// 一句写在网页那一页的 (28, 282)，四边各多画 18 点。纹路按这个位置取，和网页落在同一处。一格 2 点。
public struct StoryInkMap: Equatable, Sendable {
    public static let left = 28.0, line = 282.0, pad = 18.0, bloomY = 516
    static let spread = 20.0, margin = 26.0, grain = 512
    /// 字一点画几个像素：跟着屏幕走，三倍屏就是 3。纹路、晕、撕边都按点算，不跟着变。
    public let density: Int
    public let columns: Int, rows: Int, top: Double, width: Int, height: Int, handY: Int
    /// 印刷体从图的第几行起；整句都写成的没有这一块，是 0。
    public let printY: Int
    /// 这一块多宽多高（点）。
    public let sheetWidth: Double, sheetHeight: Double

    /// 屏幕（或者分享图）的倍数取整。不到 2 按 2，分享图是 3.6，按 4。
    public static func density(_ scale: Double) -> Int { scale.isFinite ? Int(min(4, max(2, (scale - 0.01).rounded(.up)))) : 2 }

    public init(_ layout: StoryInkLayout, cut: Bool, density: Int = 2) {
        self.density = density
        let fine = density * 2   // 一格 2 点有几个像素
        top = 2 * ((Self.line - Self.margin) / 2).rounded(.down)
        columns = max(195, Int(((Self.left + layout.width + 34) / 2).rounded(.up)))
        rows = max(1, Int(((Self.line + layout.height + Self.margin - top) / 2).rounded(.up)))
        width = max(Self.grain * 2 + 6, columns * fine)
        handY = Self.bloomY + rows + 2
        printY = cut ? handY + rows * fine + 2 : 0
        height = handY + rows * fine * (cut ? 2 : 1) + (cut ? 2 : 0)
        sheetWidth = (layout.width + Self.pad * 2).rounded(.up)
        sheetHeight = (layout.height + Self.pad * 2).rounded(.up)
    }

    /// 给着色器的几个数，次序见 StoryInk.metal。
    public func uniforms(seconds: Double, isLight: Bool) -> [Float] {
        let all: [Double] = [Double(columns), Double(rows), Double(width), Double(height), Double(handY), Double(printY), top,
                             Self.left - Self.pad, Self.line - Self.pad, seconds, isLight ? 1 : 0, Double(density)]
        return all.map { Float($0) }
    }
}

/// 写到哪、停了多久、还有多湿。每一格高 3 个字节（第几行＋1、上下边的淡、停顿的淡），后面每一行字每一格宽 4 个字节（写到没有、停多久、多湿、盖没盖着）。
/// 几行字的底是连着算的，中间没有缝。照网页的 field()。
public struct StoryInkField: Equatable, Sendable {
    public let bytes: [UInt8]

    /// `elapsed`：写了几秒；nil 是早就写好的。`blank`：一个字都还没写。
    public init(_ layout: StoryInkLayout, map: StoryInkMap, look: Look, timeline: StoryInkTimeline, elapsed: Double?, blank: Bool = false) {
        let rows = map.rows, columns = map.columns, isStone = look == .survival
        let soft = StoryInkLook.soft(look), dry = StoryInkLook.drying(look), length = layout.length, lineHeight = layout.lineHeight
        let front: Double = blank ? 0 : elapsed.map { timeline.front(at: $0) } ?? timeline.end
        var out = [UInt8](repeating: 0, count: rows * 3 + max(1, layout.lines.count) * columns * 4)
        func byte(_ v: Double) -> UInt8 { UInt8(min(255, max(0, v * 255))) }
        func unit(_ v: Double) -> Double { min(1, max(0, v)) }

        for (index, line) in layout.lines.enumerated() where line.width > 0 && index < 255 {
            let isFirst = index == 0, isLast = index == layout.lines.count - 1, extra: Double = isStone ? 0 : StoryInkMap.spread
            let y = StoryInkMap.line + Double(index) * lineHeight
            let above: Double = isFirst ? extra : 0, below: Double = isLast ? extra : 0
            let head: Double = (y - above - map.top) / 2, foot: Double = (y + lineHeight + below - map.top) / 2
            let y0 = max(0, Int((head + 0.5).rounded(.down))), y1 = min(rows, Int((foot + 0.5).rounded(.down)))
            guard y0 < y1 else { continue }
            for row in y0..<y1 {
                let up = Double(row - y0), down = Double(y1 - 1 - row)
                var fade = 1.0
                if isStone {
                    if (isFirst && up < 2) || (isLast && down < 2) { fade = (min(up, down) + 0.7) / 3 }
                } else {
                    if isFirst { fade *= min(1, (up + 0.5) / 5) }
                    if isLast { fade *= min(1, (down + 0.5) / 5) }
                }
                let middle: Double = y + lineHeight / 2, here: Double = map.top + Double(row * 2 + 1)
                let far: Double = (here - middle) / (lineHeight * 0.72)
                out[row * 3] = UInt8(index + 1)
                out[row * 3 + 1] = byte(fade)
                out[row * 3 + 2] = byte(max(0, 1 - far * far) * 0.96)
            }
            let end = min(columns, Int(((StoryInkMap.left + line.width) / 2 + 9).rounded(.up)))
            for x in 3..<max(3, end) {
                let px = Double(x) * 2 + 1 - StoryInkMap.left, over = px - line.width
                let at = line.start + unit(px / line.width) * line.width
                var written = unit(0.5 + (front - at) / (2 * soft))
                if front >= length - 0.001 { written = 1 } else if front <= 0.5 { written = 0 }
                if over > 0, front < line.start + line.width { written = 0 }
                if isStone { written *= min(unit((px + 9) / 7), unit((10 - over) / 7)) }
                let bin = (at / StoryInkTimeline.bin).rounded(.down) * StoryInkTimeline.bin
                var pause = timeline.pause(at: at), wet = 0.0
                if let elapsed { // 还没写到的地方没有停顿；刚写的还湿着
                    if bin > front { pause = 0 }
                    let inked = timeline.time(at: min(front, bin + StoryInkTimeline.bin)) ?? elapsed
                    wet = exp(-max(0, elapsed - inked) / dry)
                }
                let c = rows * 3 + (index * columns + x) * 4
                out[c] = byte(written); out[c + 1] = byte(min(1, pause)); out[c + 2] = byte(wet); out[c + 3] = 1
            }
        }
        bytes = out
    }
}

/// 一张灰图：噪点、三种晕、手写体、印刷体拼在一起。着色器和 `StoryInkPress` 读同一张。
public struct StoryInkPlate: Equatable, Sendable {
    public let map: StoryInkMap, gray: [UInt8]

    /// `cloud`、`speck`：512 见方、0 到 1 的两种噪点。`hand`、`print`：一点 `density` 个像素的字，宽 `columns * 2 * density`、高 `rows * 2 * density`，从页面的 (0, top) 起。
    public init(_ map: StoryInkMap, look: Look, cloud: [Float], speck: [Float], hand: [UInt8], print: [UInt8]?) {
        self.map = map
        let w = map.width, n = StoryInkMap.grain, C = map.columns, R = map.rows, fine = map.density * 2, wide = C * fine
        var gray = [UInt8](repeating: 0, count: w * map.height)
        for y in 0..<n + 2 {
            let from = ((y + n - 1) % n) * n, to = y * w
            for x in 0..<n + 2 {
                let i = from + (x + n - 1) % n
                gray[to + x] = UInt8(min(255, max(0, cloud[i] * 255)))
                gray[to + n + 2 + x] = UInt8(min(255, max(0, speck[i] * 255)))
            }
        }
        for y in 0..<R * fine {
            gray.replaceSubrange((map.handY + y) * w..<(map.handY + y) * w + wide, with: hand[y * wide..<(y + 1) * wide])
            if let print, map.printY > 0 { gray.replaceSubrange((map.printY + y) * w..<(map.printY + y) * w + wide, with: print[y * wide..<(y + 1) * wide]) }
        }
        let isNeon = look == .cyber, small = Self.shrink(hand, C, R, fine)
        var glows: [(plane: [Float], gain: Float)] = [(Self.blur(small, C, R, radius: 1, times: 1), isNeon ? 520 : 290), (Self.blur(small, C, R, radius: 3, times: 3), isNeon ? 760 : 400)]
        if let print, map.printY > 0 { glows.append((Self.blur(Self.shrink(print, C, R, fine), C, R, radius: 2, times: 2), 400)) }
        for (i, glow) in glows.enumerated() {
            for y in 0..<R {
                let to = (StoryInkMap.bloomY + y) * w + i * (C + 2)
                for x in 0..<C { gray[to + x] = UInt8(min(255, max(0, glow.plane[y * C + x] * glow.gain))) }
            }
        }
        self.gray = gray
    }

    /// `k` 见方的像素并成一格。
    private static func shrink(_ from: [UInt8], _ w: Int, _ h: Int, _ k: Int) -> [Float] {
        let full = Float(k * k * 255)
        var out = [Float](repeating: 0, count: w * h)
        for y in 0..<h { for x in 0..<w {
            var sum = 0
            for v in 0..<k { let i = (y * k + v) * w * k + x * k; for u in 0..<k { sum += Int(from[i + u]) } }
            out[y * w + x] = Float(sum) / full
        } }
        return out
    }

    static func blur(_ from: [Float], _ w: Int, _ h: Int, radius r: Int, times: Int) -> [Float] {
        var a = from, b = from
        let k = Float(2 * r + 1)
        for _ in 0..<times {
            for y in 0..<h {
                var s: Float = 0
                for x in -r...r { s += a[y * w + min(w - 1, max(0, x))] }
                for x in 0..<w { b[y * w + x] = s / k; s += a[y * w + min(w - 1, x + r + 1)] - a[y * w + max(0, x - r)] }
            }
            for x in 0..<w {
                var s: Float = 0
                for y in -r...r { s += b[min(h - 1, max(0, y)) * w + x] }
                for y in 0..<h { a[y * w + x] = s / k; s += b[min(h - 1, y + r + 1) * w + x] - b[max(0, y - r) * w + x] }
            }
        }
        return a
    }
}

// MARK: - 写好的样子，不靠着色器

/// 把写好的一句算成一张图：和 StoryInk.metal 同一套算式，只是没有「还湿着」和「写了几秒」。
/// 早就写好的、分享图、着色器起不来，都用它。改了算式两边一起改。
public struct StoryInkPress {
    public struct Tint: Equatable, Sendable {
        public var r: Double, g: Double, b: Double
        public init(r: Double, g: Double, b: Double) { self.r = r; self.g = g; self.b = b }
        func mixed(_ to: Tint, _ k: Double) -> Tint { Tint(r: r + (to.r - r) * k, g: g + (to.g - g) * k, b: b + (to.b - b) * k) }
    }
    public struct Tints: Equatable, Sendable {
        public var ground: Tint, print: Tint, ink: Tint, neon: Tint, isLight: Bool
        public init(ground: Tint, print: Tint, ink: Tint, neon: Tint, isLight: Bool) {
            self.ground = ground; self.print = print; self.ink = ink; self.neon = neon; self.isLight = isLight
        }
    }
    struct Drop {
        var r = 0.0, g = 0.0, b = 0.0, a = 0.0
        mutating func over(_ c: Tint, _ amount: Double) {
            let k = min(1, max(0, amount)), rest = 1 - k
            r = c.r * k + r * rest; g = c.g * k + g * rest; b = c.b * k + b * rest; a = k + a * rest
        }
    }
    struct Spot { var written: Double, pause: Double }

    let look: Look, tints: Tints, map: StoryInkMap
    let gray: UnsafeBufferPointer<UInt8>, field: UnsafeBufferPointer<UInt8>

    /// 一点 `map.density` 个像素，预乘的 RGBA，宽 `sheetWidth * density`。
    public static func image(_ plate: StoryInkPlate, field: StoryInkField, look: Look, tints: Tints) -> (bytes: [UInt8], width: Int, height: Int) {
        let map = plate.map, scale = map.density, w = Int(map.sheetWidth) * scale, h = Int(map.sheetHeight) * scale
        var bytes = [UInt8](repeating: 0, count: w * h * 4)
        plate.gray.withUnsafeBufferPointer { gray in
            field.bytes.withUnsafeBufferPointer { cells in
                bytes.withUnsafeMutableBufferPointer { out in
                    let press = StoryInkPress(look: look, tints: tints, map: map, gray: gray, field: cells)
                    guard let base = out.baseAddress else { return }
                    DispatchQueue.concurrentPerform(iterations: h) { row in
                        let y = StoryInkMap.line - StoryInkMap.pad + (Double(row) + 0.5) / Double(scale)
                        for column in 0..<w {
                            let x = StoryInkMap.left - StoryInkMap.pad + (Double(column) + 0.5) / Double(scale)
                            let drop = press.drop(x, y), at = base + (row * w + column) * 4
                            // 灯光是加在背景上的，颜色会比透明度大；普通的图存不下，把透明度提到一样大
                            let r = min(1, max(0, drop.r)), g = min(1, max(0, drop.g)), b = min(1, max(0, drop.b))
                            let a = max(min(1, max(0, drop.a)), r, g, b)
                            at[0] = UInt8(r * 255 + 0.5); at[1] = UInt8(g * 255 + 0.5); at[2] = UInt8(b * 255 + 0.5); at[3] = UInt8(a * 255 + 0.5)
                        }
                    }
                }
            }
        }
        return (bytes, w, h)
    }

    func drop(_ x: Double, _ y: Double) -> Drop {
        switch look { case .paper: paper(x, y); case .survival: stone(x, y); case .cyber: neon(x, y); case .stardust: photo(x, y) }
    }

    // ==== 算式 ====
    func ramp(_ a: Double, _ b: Double, _ x: Double) -> Double {
        let t: Double = min(1, max(0, (x - a) / (b - a)))
        return t * t * (3 - 2 * t)
    }
    func part(_ x: Double) -> Double { return x - floor(x) }
    /// 每块砖有多亮。着色器用单精度，各家显卡的 sin 末几位不同，所以哪块砖亮一点本来就各台不一样。
    func hash(_ x: Double) -> Double {
        let v: Float = sin(Float(x) * 12.9898) * 43758.5453
        return Double(v - floor(v))
    }
    /// 图里 (x, y) 像素处的灰，四格之间匀着取。
    func tex(_ x: Double, _ y: Double) -> Double {
        let ax: Double = x - 0.5, ay: Double = y - 0.5
        let x0: Int = Int(floor(ax)), y0: Int = Int(floor(ay))
        let fx: Double = ax - floor(ax), fy: Double = ay - floor(ay)
        let i: Int = y0 * map.width + x0, j: Int = i + map.width
        let up: Double = Double(gray[i]) * (1 - fx) + Double(gray[i + 1]) * fx
        let low: Double = Double(gray[j]) * (1 - fx) + Double(gray[j + 1]) * fx
        return (up * (1 - fy) + low * fy) / 255
    }
    func cloud(_ x: Double, _ y: Double) -> Double { return tex(part(x / 512) * 512 + 1, part(y / 512) * 512 + 1) }
    func speck(_ x: Double, _ y: Double) -> Double {
        let sx: Int = Int(floor(part(floor(x * 2) / 512) * 512 + 0.25)), sy: Int = Int(floor(part(floor(y * 2) / 512) * 512 + 0.25))
        return Double(gray[(sy + 1) * map.width + sx + 515]) / 255
    }
    func plane(_ x: Double, _ y: Double, _ scale: Double, _ fromX: Int, _ fromY: Int) -> Double {
        let w: Double = Double(map.columns) * 2, h: Double = Double(map.rows) * 2, v: Double = y - map.top
        if x < 0 || v < 0 || x > w || v > h { return 0 }
        let px: Double = min(w * scale - 0.501, max(0.5, x * scale)), py: Double = min(h * scale - 0.501, max(0.5, v * scale))
        return tex(Double(fromX) + px, Double(fromY) + py)
    }
    func hand(_ x: Double, _ y: Double) -> Double { return plane(x, y, Double(map.density), 0, map.handY) }
    func print(_ x: Double, _ y: Double) -> Double { return map.printY > 0 ? plane(x, y, Double(map.density), 0, map.printY) : 0 }
    func near(_ x: Double, _ y: Double) -> Double { return plane(x, y, 0.5, 0, 516) }
    func far(_ x: Double, _ y: Double) -> Double { return plane(x, y, 0.5, map.columns + 2, 516) }
    func printGlow(_ x: Double, _ y: Double) -> Double { return map.printY > 0 ? plane(x, y, 0.5, map.columns * 2 + 4, 516) : 0 }

    func cell(_ x: Int, _ y: Int) -> Spot {
        if y < 0 || y >= map.rows { return Spot(written: 0, pause: 0) }
        let n: Int = Int(field[y * 3])
        if n == 0 { return Spot(written: 0, pause: 0) }
        let c: Int = map.rows * 3 + ((n - 1) * map.columns + min(map.columns - 1, max(0, x))) * 4
        if field[c + 3] == 0 { return Spot(written: 0, pause: 0) }
        let w: Double = Double(field[c]) * Double(field[y * 3 + 1]) / 65025
        let p: Double = Double(field[c + 1]) * Double(field[y * 3 + 2]) / 65025
        return Spot(written: w, pause: p + 10.0 / 255)
    }
    func spot(_ x: Double, _ y: Double) -> Spot {
        let ax: Double = x / 2 - 0.5, ay: Double = (y - map.top) / 2 - 0.5
        let x0: Int = Int(floor(ax)), y0: Int = Int(floor(ay))
        let fx: Double = ax - floor(ax), fy: Double = ay - floor(ay)
        let a: Spot = cell(x0, y0), b: Spot = cell(x0 + 1, y0), c: Spot = cell(x0, y0 + 1), d: Spot = cell(x0 + 1, y0 + 1)
        let upW: Double = a.written * (1 - fx) + b.written * fx, lowW: Double = c.written * (1 - fx) + d.written * fx
        let upP: Double = a.pause * (1 - fx) + b.pause * fx, lowP: Double = c.pause * (1 - fx) + d.pause * fx
        return Spot(written: upW * (1 - fy) + lowW * fy, pause: upP * (1 - fy) + lowP * fy)
    }

    /// 纸：边上积一圈，横着有飞白。
    func paper(_ x: Double, _ y: Double) -> Drop {
        let n: Double = cloud(x * 1.1, y * 1.1), n2: Double = cloud(x * 3.3 + 40, y * 3.3 + 40)
        let fd: Spot = spot(x + (n - 0.5) * 9 + (n2 - 0.5) * 5, y + (n2 - 0.5) * 4)
        let w: Double = ramp(0.3, 0.7, fd.written), dw: Double = fd.pause
        let close: Double = near(x, y), wide: Double = far(x, y)
        var o: Drop = Drop()
        let spread: Double = wide * (0.45 + 1.5 * dw) - 0.16 + (n - 0.5) * 0.22
        let ha: Double = ramp(0.10, 0.42, spread) * ramp(0.12, 0.6, dw)
        let rim: Double = ramp(0, 0.5, ha) * (1 - ramp(0.5, 1, ha))
        o.over(tints.ink, (ha * 0.15 + rim * 0.12) * (0.45 + 0.55 * w))
        let fiber: Double = 0.50 + 0.22 * cloud(x * 2.2, y * 8) + 0.1 * n2
        o.over(tints.print, print(x, y) * (1 - w) * fiber)
        let gr: Double = 0.34 * ramp(0.10, 0.9, dw) + 0.08, th: Double = 0.86 - gr + (n2 - 0.5) * 0.22
        let streak: Double = ramp(0.60, 0.80, cloud(x * 3, y * 9)) * (1 - ramp(0.03, 0.14, dw))
        let k: Double = max(hand(x, y) * (1 - 0.55 * streak), ramp(th, th + 0.14, close) * 0.20) * w
        let ed: Double = ramp(0.25, 0.6, k) * (1 - ramp(0.6, 1, close * 1.25))
        o.over(tints.ink, k * (0.84 + 0.16 * cloud(x * 1.9, y * 1.9) + 0.1 * ed))
        return o
    }

    /// 石：一整片干墨，边沿着噪点撕开，字和裂缝是空的。
    func stone(_ x: Double, _ y: Double) -> Drop {
        let n: Double = cloud(x * 1.4, y * 1.4), n2: Double = cloud(x * 5.7, y * 5.7), wh: Double = speck(x, y)
        let fd: Spot = spot(x + (n2 - 0.5) * 9, y + (n - 0.5) * 7 + (n2 - 0.5) * 5)
        let w: Double = ramp(0.42, 0.58, fd.written), hd: Double = ramp(0.012, 0.03, fd.pause), dw: Double = max(0, fd.pause - 0.04)
        let light: Tint = tints.isLight ? Tint(r: 1, g: 1, b: 1) : Tint(r: 0, g: 0, b: 0)
        var o: Drop = Drop()
        let eb: Double = print(x - 0.6, y - 0.6) - print(x + 0.6, y + 0.6)
        o.over(light, max(0, -eb) * (1 - w) * 0.5)
        let worn: Double = wh > 0.16 ? 1 : 0.55
        o.over(tints.print, print(x, y) * (1 - w) * worn * (0.56 + 0.2 * n2))
        let gn: Double = n2 * 0.38 + cloud(x * 0.7 + 20, y * 0.7 + 20) * 0.20 + wh * 0.36
        let de: Double = (0.76 + 0.5 * dw) * w, pit: Double = wh > 0.07 ? 1 : 0.35
        let full: Double = hd * ramp(gn * 0.86, gn * 0.86 + 0.26, de) * pit
        let kn: Double = ramp(0.30, 0.62, hand(x, y) + (n2 - 0.5) * 0.22)
        let e2: Double = hand(x - 0.8, y - 1) - hand(x + 0.8, y + 1)
        let cr: Double = abs(cloud(x * 0.42 + 160, y * 0.62 + 10) - 0.5), vein: Double = 1 - ramp(0.008, 0.021, cr)
        let stain: Double = hd * (1 - w) * dw * ramp(0.62, 0.9, gn + 0.12) * 0.5
        o.over(tints.ink, max(full * (1 - vein * 0.92) * (1 - kn), stain) * 0.97)
        o.over(light, kn * w * max(0, e2) * 0.7)
        return o
    }

    /// 灯管：芯白、边是霓虹色，照亮后面的砖。
    func neon(_ x: Double, _ y: Double) -> Drop {
        let fd: Spot = spot(x, y), w: Double = ramp(0.4, 0.6, fd.written), dw: Double = fd.pause, tube: Double = hand(x, y)
        let fr: Double = ramp(0.1, 0.45, fd.written) * (1 - ramp(0.55, 0.98, fd.written))
        let fk: Double = 1 + (hash(floor(x / 9)) >= 0.42 ? 0 : -0.75) * fr
        let li: Double = w * fk, gw: Double = (far(x, y) * 1.25 + near(x, y) * 0.35) * (1 + 0.5 * dw)
        let hc: Tint = tints.neon.mixed(Tint(r: 1, g: 0.93, b: 0.86), ramp(0.45, 1, dw) * 0.42)
        var o: Drop = Drop()
        if gw > 0 {
            let row: Double = floor(y / 13), bx: Double = x + part(row / 2) * 34
            let mx: Double = part(bx / 34) * 34, my: Double = part(y / 13) * 13
            let mo: Double = ramp(0, 1.3, min(min(mx, 34 - mx), min(my, 13 - my)))
            let one: Double = 0.75 + 0.5 * hash(floor(bx / 34) + row * 7)
            let rough: Double = 0.62 + 0.55 * cloud(x * 2.6, y * 2.6)
            let br: Double = (0.42 + 0.58 * mo) * rough * one
            var lw: Double = 0
            for i in -3..<4 {
                let e: Spot = spot(x + Double(i) * 6, y)
                if e.pause >= 0.02 { lw += ramp(0.4, 0.6, e.written) }
            }
            let gf: Double = lw / 7 * (fk * 0.6 + 0.4), lit: Double = gw * gf * br * 0.95
            o.r = hc.r * lit
            o.g = hc.g * lit
            o.b = hc.b * lit
            o.a = min(0.6, max(0, gw * gf * 0.30))
        }
        o.over(Tint(r: 0.01, g: 0.01, b: 0.01), ramp(0.25, 0.9, dw) * (1 - w) * printGlow(x, y) * 0.55)
        o.over(tints.print, print(x, y) * (1 - w) * 0.60)
        let tb: Double = ramp(0.05, 0.30, tube)
        o.over(Tint(r: 0.42, g: 0.44, b: 0.50), tb * w * (1 - li) * 0.75)
        o.over(hc.mixed(Tint(r: 1, g: 1, b: 1), ramp(0.30, 0.85, tube) * 0.92), tb * li)
        return o
    }

    /// 显影：字边实、里头有细颗粒，停久的地方过曝。
    func photo(_ px: Double, _ py: Double) -> Drop {
        let sway: Double = 0.55 * ramp(0.1, 0.6, spot(px, py).written)
        let x: Double = px + (sin(py * 0.06) + sin(py * 0.021)) * sway, y: Double = py + cos(px * 0.05) * sway
        let n: Double = cloud(x * 0.9, y * 0.9), n2: Double = cloud(x * 3.1, y * 3.1), wh: Double = speck(x, y)
        let fd: Spot = spot(x + (n - 0.5) * 12, y + (n2 - 0.5) * 5)
        let w: Double = ramp(0.2, 0.8, fd.written), dw: Double = fd.pause, wide: Double = far(x, y)
        var o: Drop = Drop()
        let grain: Double = 0.45 + 1.1 * cloud(x * 2.1 + 130, y * 2.1 + 130)
        let lv: Double = wide * ramp(0.12, 0.55, fd.written) * grain + (n - 0.5) * 0.03
        o.over(tints.ink, dw >= 0.02 ? ramp(0.05, 0.11, lv) * w * 0.035 : 0)
        let gr: Double = n2 * 0.5 + wh * 0.5
        let ha: Double = (wide * 1.15 * ramp(0.10, 0.9, dw) + near(x, y) * 0.16) * w
        o.over(tints.ink, ha * (0.62 + 0.3 * wh) * 0.62)
        o.over(tints.ink, ramp(0.12, 0.7, dw) * (1 - w) * printGlow(x, y) * 0.34 * (0.5 + gr))
        o.over(tints.print, print(x, y) * (0.46 + 0.26 * gr) * (1 - ramp(0, 0.55, w)))
        o.over(tints.ink, hand(x, y) * ramp(gr * 0.72, gr * 0.72 + 0.34, w * 1.12) * (1 - 0.10 * wh))
        return o
    }
    // ==== 到这里 ====
}
