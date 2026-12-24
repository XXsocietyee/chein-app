import Foundation
import SRCore

// 章节封面的时间表和几何。原型出处：base.html 的 gatePyramid、gateDots、gatePaper（5844 行那一版）、gateFog、gateDust、gateCaption、pyramid。
// 时间一律是秒，从封面出现那一刻算起。

public struct StoryGateTimeline: Equatable, Sendable {
    public struct Beat: Equatable, Sendable {
        public var start: Double, length: Double
        public var end: Double { start + length }
        public init(_ start: Double, _ length: Double) { self.start = start; self.length = length }
        /// 0...1，没到是 0，过了是 1。
        public func progress(_ time: Double) -> Double { length <= 0 ? (time >= start ? 1 : 0) : min(1, max(0, (time - start) / length)) }
    }

    public let look: Look
    /// 画面的几拍，先后排好：星尘是升起或转一面；纸本是一字一拍再盖章；末世是写字、散开；城市是点阵聚拢。
    public let beats: [Beat]
    /// 章号、章名、简介、按钮开始出现的时刻。
    public let caption: Double

    public static let enter = 1.0, leave = 0.8
    /// 第一章的封面不放按钮：字出来以后停这么久，自己接着走。画没演完就等它演完。
    public static let stay = 1.6
    public var openAt: Double { max(end, caption + Self.stay) }
    /// CSS 的 ease：封面淡入淡出、字的深浅、雾散开都用它。
    public static let ease = StoryFrontCurve(0.25, 0.1, 0.25, 1)
    public static let captionLength = 0.9, captionDelays = [0, 0.12, 0.24, 0.4]
    /// 最后一样东西停下来的时刻；跳过就是直接到这里。
    public var end: Double { max(beats.map(\.end).max() ?? 0, caption + Self.captionDelays[3] + Self.captionLength) }

    /// `glyphs` 是纸本要写的字数或末世要写的数字位数。`writing` 是末世写完要多久（`StoryGateFog.writing`），不给就按位数估。
    public init(look: Look, chapterIndex: Int, glyphs: Int, writing: Double? = nil) {
        self.look = look
        let count = max(1, glyphs)
        switch look {
        case .stardust:
            beats = chapterIndex <= 0 ? [Beat(0, 1.4)] : [Beat(0.38, 0.65)]
            caption = chapterIndex <= 0 ? 1.1 : 0.64
        case .paper:
            let written = 0.3 + Double(count) * 0.52
            beats = (0..<count).map { Beat(0.3 + Double($0) * 0.52, 0.62) } + [Beat(written + 0.2, 0.42)]
            caption = written + 0.9
        case .survival:
            let write = Beat(0.5, writing.map { max(0.1, $0) } ?? 0.35 * Double(count)), clear = Beat(write.end + 0.5, 1.6)
            beats = [write, clear]
            caption = clear.start + 0.4
        case .cyber:
            let gather = Beat(0, StoryGateDots.settle(digits: count))
            beats = [gather]
            caption = max(1.73, gather.end)
        }
    }

    /// 现在画到哪一刻。跳过之后，或减弱动态，永远是最后一刻。
    public func clock(elapsed: Double, skipped: Bool) -> Double { skipped ? end : min(end, max(0, elapsed)) }

    public var sealStart: Double? { look == .paper ? beats.last?.start : nil }
}

// MARK: - 星尘：三角锥

public struct StoryGatePoint: Equatable, Sendable {
    public var x: Double, y: Double
    public init(_ x: Double, _ y: Double) { self.x = x; self.y = y }
}

public struct StoryPyramid: Equatable, Sendable {
    public struct Face: Equatable, Sendable {
        public var slot: Int
        /// 顶、右下、左下，在 `edge` × `height` 的框里。
        public var corners: [StoryGatePoint]
        public var shade: Double
        public var visible: Bool
        /// 越大越靠前。
        public var depth: Double
    }

    public let edge: Double, tiltX: Double
    public var height: Double { edge * 1.02 }
    /// 往前倾以后，底角会比 `height` 低一截；居中按这个高算。
    public var drawnHeight: Double { edge * 1.25 }
    /// 一面从顶到底的长度，贴图用。
    public var slant: Double { (height * height + inset * inset).squareRoot() }
    private var inset: Double { edge / (2 * 3.0.squareRoot()) }

    public init(edge: Double = 250, tiltX: Double = -10) { self.edge = edge; self.tiltX = tiltX }

    /// 第一章不转；之后每章从上一章那面转到这一章那面，正好一面（120 度）。
    public static func turn(chapterIndex: Int) -> (from: Double, to: Double) {
        let index = max(0, chapterIndex)
        return (Double(max(0, index - 1)) * 120, Double(index) * 120)
    }

    /// 三面放哪几章的图：上一章、这一章、下一章，各在自己的面上。
    public static func slots(chapterIndex: Int) -> [(slot: Int, chapter: Int)] {
        let index = max(0, chapterIndex)
        return [index - 1, index, index + 1].map { (($0 % 3 + 3) % 3, $0) }
    }

    /// 那一章的图；没有就用第一张（封面），一张都没有就是空的一面。
    public static func image(_ chapter: Int, in images: [URL]) -> URL? {
        images.indices.contains(chapter) ? images[chapter] : images.first
    }

    public static func rotation(chapterIndex: Int, progress: Double) -> Double {
        let turn = turn(chapterIndex: chapterIndex), t = min(1, max(0, progress))
        let eased = t < 0.5 ? 4 * t * t * t : 1 - pow(-2 * t + 2, 3) / 2
        return turn.from + (turn.to - turn.from) * eased
    }

    /// 停下来以后慢慢晃：左右 7 度。从 0 开始，不会跳一下。
    public static func sway(_ sinceSettled: Double) -> Double { sinceSettled <= 0 ? 0 : sin(sinceSettled / 1.8) * 7 }

    /// 转了 `rotation` 度时三面各在哪里，后面的排在前。
    public func faces(rotation: Double) -> [Face] {
        (0..<3).map { slot in
            let angle = Double(slot) * 120 - rotation
            let relative = ((angle.truncatingRemainder(dividingBy: 360)) + 540).truncatingRemainder(dividingBy: 360) - 180
            let corners = [project(0, -height, 0, angle), project(edge / 2, 0, inset, angle), project(-edge / 2, 0, inset, angle)]
            let a = corners[0], b = corners[1], c = corners[2]
            let area = (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x)
            return Face(slot: slot, corners: corners, shade: min(0.85, abs(relative) / 80), visible: area > 0, depth: -abs(relative))
        }.sorted { $0.depth < $1.depth }
    }

    private func project(_ x: Double, _ y: Double, _ z: Double, _ degrees: Double) -> StoryGatePoint {
        let turn = degrees * .pi / 180, tilt = tiltX * .pi / 180
        let x1 = x * cos(turn) + z * sin(turn), z1 = -x * sin(turn) + z * cos(turn)
        let y2 = y * cos(tilt) - z1 * sin(tilt) + height, z2 = y * sin(tilt) + z1 * cos(tilt)
        let far = 1100.0, k = far / (far - z2), eye = height * 0.3
        return StoryGatePoint(edge / 2 + x1 * k, eye + (y2 - eye) * k)
    }
}

/// 只用来撒点的小数列：同一个种子每次一样，画面不闪。和点数、输赢无关。
struct StoryFrontGrain {
    private var state: UInt64
    init(_ seed: UInt64) { state = seed &* 0x9E37_79B9_7F4A_7C15 | 1 }
    mutating func next() -> Double {
        state ^= state << 13; state ^= state >> 7; state ^= state << 17
        return Double(state >> 11) / Double(UInt64(1) << 53)
    }
}

/// 三角锥成形时被吸进去的星尘，之后剩下的慢慢绕（gateDust）。坐标在 390 × 844 的框里。
public struct StoryGateDust: Sendable {
    public struct Mote: Sendable { public var x, y, vx, vy, size, alpha: Double; var caught: Bool }
    public static let width = 390.0, height = 844.0, step = 1.0 / 60
    public private(set) var motes: [Mote]
    public private(set) var time = 0.0
    public let pull: Double
    /// 过了这一刻就不再动。
    public var end: Double { pull + 6 }
    private let centre: StoryGatePoint

    /// `centre` 是三角锥的中心；不给就用原型的位置（高的四成）。
    public init(chapterIndex: Int, centre: StoryGatePoint? = nil) {
        pull = chapterIndex <= 0 ? 1.6 : 2.3
        let middle = centre ?? StoryGatePoint(Self.width / 2, Self.height * 0.4)
        self.centre = middle
        var grain = StoryFrontGrain(5)
        motes = (0..<150).map { _ in
            let a = grain.next() * 2 * .pi, d = 160 + grain.next() * 340
            return Mote(x: middle.x + cos(a) * d, y: middle.y + sin(a) * d * 0.8, vx: -sin(a) * (40 + grain.next() * 50),
                        vy: cos(a) * (40 + grain.next() * 50), size: 1 + grain.next() * 1.8, alpha: 0.45 + grain.next() * 0.5, caught: false)
        }
    }

    public mutating func advance(to target: Double) {
        let goal = min(target, end)
        while time + Self.step <= goal {
            time += Self.step
            let strength = 160_000 * (time < pull ? 1 : 0.12)
            for i in motes.indices {
                var m = motes[i]
                let dx = centre.x - m.x, dy = centre.y - m.y, d = (dx * dx + dy * dy).squareRoot() + 20, g = strength / (d * d)
                m.vx = (m.vx + dx / d * g * Self.step) * 0.985; m.vy = (m.vy + dy / d * g * Self.step) * 0.985
                m.x += m.vx * Self.step; m.y += m.vy * Self.step
                if d < 46, time < pull { m.caught = true }
                if m.caught { m.alpha = max(0, m.alpha - 0.04) }
                motes[i] = m
            }
        }
    }
}

// MARK: - 城市：点阵数字

public struct StoryGateDots: Equatable, Sendable {
    public struct Dot: Equatable, Sendable {
        public var home: StoryGatePoint, from: StoryGatePoint, delay: Double
        public func position(_ time: Double) -> StoryGatePoint {
            let e = 1 - pow(1 - alpha(time), 3)
            return StoryGatePoint(from.x + (home.x - from.x) * e, from.y + (home.y - from.y) * e)
        }
        public func alpha(_ time: Double) -> Double { min(1, max(0, time - delay)) }
    }
    public var lit: [Dot], ghost: [StoryGatePoint], cell: Double

    private static let font = [
        "01110100011001110101110011000101110", "00100011000010000100001000010001110", "01110100010000100010001000100011111",
        "11111000100010000010000011000101110", "00010001100101010010111110001000010", "11111100001111000001000011000101110",
        "00110010001000011110100011000101110", "11111000010001000100010000100001000", "01110100011000101110100011000101110",
        "01110100011000101111000010001001100",
    ].map(Array.init)

    public static func digits(_ number: Int) -> [Int] {
        let text = String(max(0, number))
        return (text.count < 2 ? "0" + text : text).compactMap(\.wholeNumberValue)
    }

    /// 最后一颗点落定的时刻。
    public static func settle(digits: Int) -> Double { 1 + 0.35 + Double(max(1, digits) * 5 - 1) * 0.03 }

    /// 居中放进 `width` × `height`；一格 21，放不下就缩。
    public init(number: Int, width: Double, height: Double) {
        let digits = Self.digits(number), columns = Double(digits.count * 6 - 1)
        cell = max(1, min(21, width * 0.94 / columns, height * 0.96 / 7))
        let x0 = (width - columns * cell) / 2 + cell / 2, y0 = (height - 7 * cell) / 2 + cell / 2
        var grain = StoryFrontGrain(UInt64(max(0, number)) + 11), lit: [Dot] = [], ghost: [StoryGatePoint] = []
        for (k, digit) in digits.enumerated() {
            for row in 0..<7 {
                for column in 0..<5 {
                    let home = StoryGatePoint(x0 + Double(k * 6 + column) * cell, y0 + Double(row) * cell)
                    guard Self.font[digit][row * 5 + column] == "1" else { ghost.append(home); continue }
                    let from = StoryGatePoint(home.x + (grain.next() - 0.5) * 60, home.y + 260 + grain.next() * 200)
                    lit.append(Dot(home: home, from: from, delay: grain.next() * 0.35 + Double(k * 5 + column) * 0.03))
                }
            }
        }
        self.lit = lit; self.ghost = ghost
    }
}

// MARK: - 纸本：毛笔章号和印

public enum StoryGateBrush {
    /// 要写的字：中文「第二章」竖着写；英文只写数字。
    public static func glyphs(_ number: Int, english: Bool) -> [String] {
        english ? [String(number)] : StoryFrontText.chapter(number).zh.filter { $0 != " " }.map(String.init)
    }

    public static let curve = StoryFrontCurve(0.45, 0.05, 0.4, 1)

    public struct Layout: Equatable, Sendable {
        public var glyph: Double, seal: Double
        /// 每个字的左上角。
        public var origins: [StoryGatePoint]
        public var sealOrigin: StoryGatePoint
    }

    /// 字 84、印 92、中间隔 22；一起居中，放不下就整体缩。没有印就只居中字。
    public static func layout(count: Int, hasSeal: Bool, width: Double, height: Double) -> Layout {
        let n = Double(max(1, count)), tall = n * 84 + (n - 1) * 2, wide = 84 + (hasSeal ? 22 + 92 : 0.0)
        // 盖章时印会放大到一倍半，留出余地。
        let k = max(0.01, min(1, width * 0.86 / wide, height * 0.94 / tall))
        let x = (width - wide * k) / 2, y = (height - tall * k) / 2
        return Layout(glyph: 84 * k, seal: 92 * k, origins: (0..<max(1, count)).map { StoryGatePoint(x, y + Double($0) * 86 * k) },
                      sealOrigin: StoryGatePoint(x + 106 * k, max(0, y + (tall - 98) * k)))
    }

    static let stamp = StoryFrontCurve(0.3, 1.5, 0.5, 1)

    /// 印压下去：先大后小再定住（@keyframes press）。
    public static func press(_ progress: Double) -> (scale: Double, degrees: Double, opacity: Double) {
        let p = min(1, max(0, progress))
        if p <= 0 { return (1.5, -6, 0) }
        // 网页的 cubic-bezier(.3, 1.5, .5, 1)，两段各走一遍：按下去会过头一点再回来。
        if p < 0.6 { let k = stamp.at(p / 0.6); return (1.5 - 0.54 * k, -6 + 3 * k, min(1, k)) }
        let k = stamp.at((p - 0.6) / 0.4)
        return (0.96 + 0.04 * k, -3, 1 - 0.05 * k)
    }

    /// 印上的字：主题名前四个字；没给主题名就用章名。空的就不盖。
    public static func sealText(topic: String, chapter: String) -> [String] {
        let name = StoryFrontText.clean(topic).isEmpty ? chapter : topic
        return name.filter { $0.isLetter || $0.isNumber }.prefix(4).map(String.init)
    }

    /// 每个字的中心，0...1。竖着排，从右到左两列。
    public static func sealCells(_ count: Int) -> [StoryGatePoint] {
        guard count > 0 else { return [] }
        let columns = count > 2 ? 2 : 1, rows = (count + columns - 1) / columns, pad = 0.12, room = 1 - pad * 2
        return (0..<count).map { i in
            let column = columns - 1 - i / rows
            return StoryGatePoint(pad + room / Double(columns) * (Double(column) + 0.5), pad + room / Double(rows) * (Double(i % rows) + 0.5))
        }
    }

    /// 刻得不齐的边，和没吃上印泥的小点。都在 0...1 里。
    public static func sealShape() -> (edge: [StoryGatePoint], gaps: [(at: StoryGatePoint, radius: Double)]) {
        var grain = StoryFrontGrain(92)
        let pad = 0.06, room = 1 - pad * 2
        let edge = (0..<40).map { k -> StoryGatePoint in
            let u = Double(k % 10) / 10, j = (grain.next() - 0.5) * 0.025
            switch k / 10 {
            case 0: return StoryGatePoint(pad + u * room, pad + j)
            case 1: return StoryGatePoint(1 - pad + j, pad + u * room)
            case 2: return StoryGatePoint(1 - pad - u * room, 1 - pad + j)
            default: return StoryGatePoint(pad + j, 1 - pad - u * room)
            }
        }
        let gaps = (0..<200).map { _ in (at: StoryGatePoint(grain.next(), grain.next()), radius: pow(grain.next(), 3) * 0.02) }
        return (edge, gaps)
    }
}

// MARK: - 末世：雾上写字

public enum StoryGateFog {
    /// 手指从左上往右下抹：格子每 6 点一个，半径 9（按原型）。`progress` 时已经抹过的那些。
    public static func wiped(width: Double, height: Double, progress: Double) -> [StoryGatePoint] {
        guard progress > 0, width > 0, height > 0 else { return [] }
        let limit = (height * 0.6 + width * 0.4) * min(1, progress)
        var points: [StoryGatePoint] = []
        for y in stride(from: 0.0, through: height, by: 6) {
            for x in stride(from: 0.0, through: width, by: 6) where y * 0.6 + x * 0.4 <= limit { points.append(StoryGatePoint(x, y)) }
        }
        return points
    }
    public static let radius = 9.0
    /// 数字按这么大写，每一帧抹 14 下，一秒 60 帧。
    public static let fontSize = 230.0, perSecond = 840.0

    /// 要抹的每一下，按手指走的先后排好：格子里落在笔画上的那些点。`inside` 由界面用字形来答。
    public static func strokes(width: Double, height: Double, inside: (StoryGatePoint) -> Bool) -> [StoryGatePoint] {
        wiped(width: width, height: height, progress: 1).filter(inside).sorted { $0.y * 0.6 + $0.x * 0.4 < $1.y * 0.6 + $1.x * 0.4 }
    }
    public static func writing(strokes: Int) -> Double { Double(strokes) / perSecond }

    /// 写完以后雾散到一半。
    public static func opacity(clear: Double) -> Double { 1 - 0.5 * StoryGateTimeline.ease.at(clear) }
}

// MARK: - 版式

public struct StoryGateLayout: Equatable, Sendable {
    /// 画的那一块（三角锥、字、点阵都在里面）。
    public var stageTop: Double, stageHeight: Double, stageWidth: Double
    /// 下面写字那块最多能占的高；超过就能滚。
    public var captionHeight: Double
    public static let side = 30.0, bottom = 18.0

    /// `height` 是安全区里的高。大字号时把画缩小，让给字。
    public init(width: Double, height: Double, largeType: Bool) {
        let room = max(0, height)
        stageTop = room * (largeType ? 0.02 : 0.13)
        stageHeight = min(320, room * (largeType ? 0.24 : 0.42))
        stageWidth = max(0, width - 2 * Self.side)
        captionHeight = max(0, room - stageTop - stageHeight - 8 - Self.bottom)
    }

    /// 四种画在网页里的高低不一样：字从 150 开始，雾上的数字中心在 273，点阵中心在 310（都按 844 高的屏）。
    public func lift(_ look: Look) -> Double {
        let full: Double = switch look {
        case .stardust: 0
        case .paper: -28
        case .survival: -33
        case .cyber: 4
        }
        return full * stageHeight / 320
    }

    /// 三角锥的边长：250，放不下就缩。
    public var pyramidEdge: Double { min(250, stageWidth * 0.76, stageHeight / 1.25) }
}

// MARK: - 四种底

/// 底上的一粒：星、纸纤维、雨、窗。位置都是 0...1。
public struct StoryFrontMark: Equatable, Sendable {
    public var x: Double, y: Double, size: Double, turn: Double, alpha: Double, phase: Double

    public static func scatter(_ count: Int, seed: UInt64) -> [StoryFrontMark] {
        var grain = StoryFrontGrain(seed)
        return (0..<max(0, count)).map { _ in
            StoryFrontMark(x: grain.next(), y: grain.next(), size: grain.next(), turn: grain.next(), alpha: grain.next(), phase: grain.next())
        }
    }

    /// 一直往下落，从底出去又从顶进来。
    public func fallen(_ time: Double, speed: Double) -> Double { (y + time * speed * (0.7 + size * 0.6)).truncatingRemainder(dividingBy: 1) }
}

/// 末世的五种天气，跟着配色走（WEATHER_OF）。
public enum StoryFrontWeather: Equatable, Sendable {
    case storm, sand, clear, snow, fog
    public init(_ pal: Palette) {
        switch pal {
        case .standard: self = .storm
        case .red: self = .sand
        case .yellow: self = .clear
        case .blue: self = .snow
        case .white: self = .fog
        }
    }
}
