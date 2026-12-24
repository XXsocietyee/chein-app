import Foundation
import SRCore

// 分类的一帧画面要的全部数字，和着色器约好的排法。数字照 kinds/sorting/kind.js 的 draw / setup / step。
// 坐标是屏幕上的点；打包时换成「这张画布里、乘二」，和原型着色器用的一样。这里不知道对错。

public struct QZSortingPicture: Sendable {
    /// 一行字。`x` 是左边（`isTrailing` 时是右边），`y` 是这一行的中线。
    public struct Label: Equatable, Sendable {
        public var text: String, x: Double, y: Double, size: Double, isHead: Bool, isTrailing: Bool
    }
    /// 一句：上下沿、挪开多远、拽得多紧。
    public struct Band: Equatable, Sendable { public var top: Double, bottom: Double, shift: Double, heat: Double }

    public var look: Look, width: Double, left: Double, right: Double, top: Double, bottom: Double
    public var time = 0.0, intro = 1.0
    /// 裂到哪：高度，和沿线走了几成。
    public var frontY: Double, lit = 0.0
    public var win = 0.0, gold = 0.0, half: (left: Double, right: Double) = (0, 0)
    public var tip: (x: Double, y: Double), dot = 0.0
    /// 分条图：两半之间再让开多少；线是不是横着走。
    public var gap = 0.0, isAcross = false
    /// 一屏放不下时：纸往上走了多少（画的时候整张往上挪这么多）；是不是这种长纸。
    public var rolled = 0.0, isLong = false
    public var bands: [Band] = [], lines: [[QZSortingBoard.Point]] = [], labels: [Label] = []

    /// 画布从纸上面 16 点起，底下留给影子。
    public static let above = 16.0, below = 34.0
    public var canvasTop: Double { top - Self.above }
    public var canvasHeight: Double { bottom - top + Self.above + Self.below }
    /// 飞回故事的那一块比纸大一圈（原型 crop）。
    public static let margin = 13.0
    public var keepsakeTop: Double { top - Self.margin }
    public var keepsakeHeight: Double { bottom - top + Self.margin * 2 + 4 }

    public init(_ b: QZSortingBoard, dot: Double, wait: Double = 0) {
        let l = b.sheet, long = max(1, b.path.last?.along ?? 1), look = b.context.look
        self.look = look; width = b.context.width; left = l.left; right = l.right; top = l.top; bottom = l.bottom
        rolled = b.roll.y; isLong = b.roll.isOn
        time = b.time; intro = b.intro; frontY = b.frontY + wait; lit = b.front <= 0 ? 0 : max(0, b.front + wait) / long
        win = b.finish; gold = b.gold; half = b.half; tip = (b.tip.x, min(b.tip.y, l.bottom)); self.dot = dot
        bands = b.rows.map { Band(top: $0.top, bottom: $0.bottom, shift: $0.shift, heat: $0.heat) }
        lines = [b.path]
        labels = Self.labels(l)
    }

    static func labels(_ l: QZSortingLayout) -> [Label] {
        let size = l.headFont
        var out: [Label] = []
        for (k, lines) in l.headLines.enumerated() {
            for (i, t) in lines.enumerated() {
                out.append(Label(text: t.trimmingCharacters(in: .whitespaces), x: k == 0 ? l.left + 18 : l.right - 18, y: l.top + 19 + (Double(i) + 0.5) * size * 1.4, size: size, isHead: true, isTrailing: k > 0))
            }
        }
        for r in l.rows {
            for (i, t) in r.lines.enumerated() {
                out.append(Label(text: t.trimmingCharacters(in: .whitespaces), x: l.middle - r.width / 2, y: r.top + (Double(i) + 0.5) * l.fontSize * 1.4, size: l.fontSize, isHead: false, isTrailing: false))
            }
        }
        return out
    }

    /// 全分开以后的样子：两半让开，漆灌满，管子全亮。
    public mutating func finish() {
        let apart: Double = look == .paper ? 9 : look == .survival ? 5 : 0
        intro = 1; win = 1; gold = 1; lit = 1.02; frontY = bottom + 250; half = (-apart, apart); dot = 0
        for i in bands.indices { bands[i].heat = 0 }
    }

    /// 底色到边缘漫开多远。
    public var reach: Double {
        let p = min(1, max(0, (frontY - top) / max(1, bottom - top)))
        return (look == .paper ? 40 + 330 * p : 26 + 210 * p) + win * 260
    }

    public static let head = 32, bandSlots = 8
    /// 前 32 个是单个的数，接着 8 句各 4 个，再是每条线的点：横、竖、多久以前、沿线几成。
    public func packed() -> [Float] {
        let oy = canvasTop, code: Double = look == .stardust ? 0 : look == .paper ? 1 : look == .survival ? 2 : 3
        let drop: Double = look == .survival ? 5 : 0
        let rows = Double(min(Self.bandSlots, bands.count)), count = Double(min(3, lines.count)), across: Double = isAcross ? 1 : 0
        var d: [Double] = [code, time.truncatingRemainder(dividingBy: 60), intro, across]
        d += [left * 2, (top - oy) * 2, (right - left) * 2, (bottom - top) * 2]
        d += [half.left * 2, half.right * 2, drop * 2, drop * -0.8]
        d += [(frontY - oy) * 2, lit, win, gold]
        d += [dot * 2, reach * 2, gap, tip.x * 2]
        d += [(tip.y - oy) * 2, rows, count, 0]
        // 每条线从第几个点起、有几个点
        var start = 0
        for k in 0..<3 {
            let n = k < lines.count ? lines[k].count : 0
            d.append(Double(start)); d.append(Double(n)); start += n
        }
        while d.count < Self.head { d.append(0) }
        for k in 0..<Self.bandSlots {
            if k < bands.count {
                let r = bands[k]
                d += [(r.top - 8 - oy) * 2, (r.bottom + 8 - oy) * 2, r.shift * 2, r.heat]
            } else { d += [-9, -9, 0, 0] }
        }
        for line in lines.prefix(3) {
            let long = max(1e-6, line.last?.along ?? 1)
            for p in line { d += [p.x * 2, (p.y - oy) * 2, max(0, min(60, time - p.time)), p.along / long] }
        }
        return d.map { Float($0) }
    }
}

/// 三类以上的收尾：还是一整张，几类之间用玩家自己划的那几条线隔开，横过来。照 kind.js 的 strips / sig。
public enum QZSortingStrips {
    public static let samples = 60

    /// 玩家这一轮的线：从上到下取 61 个横坐标。
    public static func trace(_ path: [QZSortingBoard.Point], top: Double, bottom: Double) -> [Double] {
        guard path.count > 1 else { return [] }
        var out: [Double] = [], i = 1
        for k in 0...samples {
            let y = top + (bottom - top) * Double(k) / Double(samples)
            while i < path.count - 1, path[i].y < y { i += 1 }
            let a = path[i - 1], b = path[i], d = b.y - a.y
            out.append(a.x + (b.x - a.x) * (d > 0.01 ? min(1, max(0, (y - a.y) / d)) : 1))
        }
        return out
    }

    /// `placement` 是服务器认下的整份；`traces` 是每一轮的线，第几轮就放第几个。
    public static func picture(bins: [QZItem], items: [QZItem], placement: [String: String], traces: [[Double]], context: QZContext, measure: QZSortingLayout.Measure) -> QZSortingPicture {
        let top = context.top + 18, left = 24.0, right = context.width - 24, room = max(200, min(560, context.bottom - top))
        let isPaper = context.look == .paper
        // 原型缩到 12 号还放不下就由它超出去；这里先把空隙收紧，再不行才接着缩字
        var isTight = false
        var size = 17.0, labels: [QZSortingPicture.Label] = [], cuts: [(y: Double, round: Int)] = [], y = 0.0
        while true {
            y = top + 17; labels = []; cuts = []
            let before: Double = isPaper ? (isTight ? 14 : 17) : (isTight ? 11 : 13), all: Double = isPaper ? (isTight ? 42 : 48) : (isTight ? 36 : 41)
            let under: Double = isTight ? 22 : 27, between: Double = isTight ? 4 : 11
            for (k, bin) in bins.enumerated() {
                let mine = items.filter { placement[$0.id] == bin.id }
                if mine.isEmpty { continue }
                if !labels.isEmpty { cuts.append((y + before, max(0, k - 1))); y += all }
                let name = QZSortingLayout.wrap(bin.text, context.width - 88) { measure($0, QZSortingLayout.headSize, true) }.lines
                for (i, t) in name.enumerated() {
                    labels.append(.init(text: t.trimmingCharacters(in: .whitespaces), x: left + 20, y: y + 11 + Double(i) * 21, size: QZSortingLayout.headSize, isHead: true, isTrailing: false))
                }
                y += under + Double(max(0, name.count - 1)) * 21
                for (i, item) in mine.enumerated() {
                    let cell = QZSortingLayout.wrap(item.text, context.width - 98) { measure($0, size, false) }.lines
                    for (j, t) in cell.enumerated() {
                        labels.append(.init(text: t.trimmingCharacters(in: .whitespaces), x: left + 20, y: y + (Double(j) + 0.5) * size * 1.4, size: size, isHead: false, isTrailing: false))
                    }
                    y += Double(cell.count) * size * 1.4 + (i < mine.count - 1 ? between : 0)
                }
            }
            if y + 18 - top < room || size <= 8 { break }
            if size <= 12, !isTight { isTight = true } else { size -= 0.5 }
        }
        var p = QZSortingPicture(look: context.look, width: context.width, left: left, right: right, top: top, bottom: y + 18)
        p.labels = labels; p.isAcross = true
        p.gap = context.look == .paper ? 9 : context.look == .survival ? 10 : 0
        p.lines = cuts.map { cut -> [QZSortingBoard.Point] in
            var v = [Double](repeating: 0, count: samples + 1)
            if traces.indices.contains(cut.round), traces[cut.round].count == v.count { v = traces[cut.round] } else if let any = traces.first(where: { $0.count == samples + 1 }) { v = any }
            let sorted = v.sorted(), low = sorted[2], wide = max(40, sorted[samples - 2] - low)
            return v.enumerated().map { i, x -> QZSortingBoard.Point in
                let t = Double(i) / Double(samples)
                return QZSortingBoard.Point(x: left - 16 + (right - left + 32) * t, y: cut.y + 4 + min(1, max(0, (x - low) / wide)) * 18 - 9, time: -9, along: t)
            }
        }
        p.finish()
        // 几块之间的缝就是 gap，左右不再错开，不然只剩一条细缝
        p.half = (0, 0)
        p.lit = 3; p.frontY = p.bottom + 400; p.tip = (-300, -300)
        return p
    }

    /// 照一份归类把某一轮的线重画一遍：线怎么绕只看句子长短。`inside` 是划到这一类的。
    public static func round(_ k: Int, bins: [QZItem], items: [QZItem], done: [String: String], inside: Set<String>, context: QZContext, measure: @escaping QZSortingLayout.Measure) -> (picture: QZSortingPicture, trace: [Double])? {
        guard bins.count > 1, k >= 0, k < bins.count - 1 else { return nil }
        var still = context
        still.reduced = true
        var board = QZSortingBoard(bins: bins, items: items, confirmed: done, rounds: k, context: still, measure: measure)
        guard !board.rows.isEmpty else { return nil }
        for i in board.rows.indices {
            board.flip(i)
            if !inside.contains(board.rows[i].id) { board.flip(i) }
        }
        for _ in 0..<4 { board.step(1) }
        return (QZSortingPicture(board, dot: 0), trace(board.path, top: board.sheet.top, bottom: board.sheet.bottom))
    }

    /// 没有玩家的线可用时（重进、换手机）：照服务器认下的归类，重画每一轮。
    public static func replay(bins: [QZItem], items: [QZItem], placement: [String: String], context: QZContext, measure: @escaping QZSortingLayout.Measure) -> (traces: [[Double]], last: QZSortingPicture?) {
        var traces: [[Double]] = [], last: QZSortingPicture?
        for k in 0..<max(0, bins.count - 1) {
            let before = Set(bins.prefix(k).map(\.id)), done = placement.filter { before.contains($0.value) }
            let inside = Set(placement.filter { $0.value == bins[k].id }.keys)
            guard let made = round(k, bins: bins, items: items, done: done, inside: inside, context: context, measure: measure) else { traces.append([]); continue }
            traces.append(made.trace)
            var p = made.picture
            p.finish(); last = p
        }
        return (traces, last)
    }
}

extension QZSortingPicture {
    init(look: Look, width: Double, left: Double, right: Double, top: Double, bottom: Double) {
        self.look = look; self.width = width; self.left = left; self.right = right; self.top = top; self.bottom = bottom
        frontY = bottom + 250; tip = (left, top)
    }
}
