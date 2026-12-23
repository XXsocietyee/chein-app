import Foundation
import SRCore

/// 捋过的痕迹：每一条上、每一行是什么时候被走过的。跟着条走，不跟着位置走。
/// 末世是一下一下拍上去的，另外记每一下拍在哪。照 kind.js 的 sweep()、dab()。
public struct QZOrderTrace: Equatable, Sendable {
    public struct Dab: Equatable, Sendable {
        /// 从这一条的左上角算。
        public var x: Double, y: Double, seed: Double
    }
    /// 两点一行，从条的上沿往上 10 点开始。
    public static let step = 2.0, never = 1e6
    /// 按题面给的次序，一条一份。
    public private(set) var rows: [[Double]], dabs: [[Dab]]
    private var next: Double?, count = 0
    private let perStrip: Int

    public init(strips: Int, row: Double) {
        perStrip = Int(((row + QZOrderLayout.pad * 2) / Self.step).rounded(.up)) + 1
        rows = Array(repeating: Array(repeating: Self.never, count: perStrip), count: strips)
        dabs = Array(repeating: [], count: strips)
    }

    public mutating func reset() {
        guard next != nil || rows.contains(where: { $0.contains { $0 < Self.never } }) else { return }
        for i in rows.indices { rows[i] = Array(repeating: Self.never, count: perStrip); dabs[i] = [] }
        next = nil
    }

    /// 前沿从 `from` 走到 `to`。返回末世这一下拍了几下。
    @discardableResult
    public mutating func advance(from: Double, to: Double, toolX: Double, time: Double, strips: [QZOrderBoard.Strip], layout: QZOrderLayout, look: Look) -> Int {
        for s in strips {
            let y0 = s.y + s.dropY - QZOrderLayout.pad
            for k in 0..<perStrip where rows[s.index][k] >= Self.never && y0 + Double(k) * Self.step < to { rows[s.index][k] = time }
        }
        guard look == .survival else { return 0 }
        var at = next ?? from - 4, made = 0
        while at + 19 < to {
            at += 19; made += 1
            pat(x: toolX + (random() - 0.5) * 9, y: at, strips: strips, layout: layout)
        }
        next = at
        let end = layout.top + layout.height + 8 + (strips.map(\.dropY).max() ?? 0)
        if to > end { made += 1; pat(x: toolX, y: end - 12, strips: strips, layout: layout) }
        return made
    }

    private mutating func pat(x: Double, y: Double, strips: [QZOrderBoard.Strip], layout: QZOrderLayout) {
        let r = layout.column * 0.6, seed = (random() * 400).rounded(.down)
        for s in strips {
            let y0 = s.y + s.dropY
            if y + r < y0 - QZOrderLayout.pad || y - r > y0 + layout.row + QZOrderLayout.pad { continue }
            dabs[s.index].append(Dab(x: x - layout.left, y: y - y0, seed: seed))
        }
    }

    /// 每次都一样的乱数，好测。
    private mutating func random() -> Double { count += 1; return QZOrderNoise.white(Double(count * 7), Double(count / 64 + 3)) }

    /// 给着色器的一串数：先是每一行的时刻，再是每一下的 x、y、种子。
    public func packed(_ strip: Int) -> [Float] {
        rows[strip].map(Float.init) + dabs[strip].flatMap { [Float($0.x), Float($0.y), Float($0.seed)] }
    }
}

/// 掉下来的渣、火星、水纹。
public struct QZOrderBits: Equatable, Sendable {
    public struct Bit: Equatable, Sendable {
        public internal(set) var x: Double, y: Double, vx: Double, vy: Double, age: Double
        public let life: Double, size: Double, isSpark: Bool
        public var fade: Double { max(0, 1 - age / life) }
    }
    public struct Ring: Equatable, Sendable { public let x: Double, y: Double, born: Double, strength: Double }
    public static let ringLife = 1.5
    public private(set) var bits: [Bit] = [], rings: [Ring] = []
    private var seed: UInt64 = 7
    public init() {}
    public var isEmpty: Bool { bits.isEmpty && rings.isEmpty }

    public mutating func random() -> Double { seed = (seed * 16807) % 2147483647; return Double(seed) / 2147483647 }
    public mutating func dust(x: Double, y: Double, count: Int, width: Double, height: Double = 4) {
        for _ in 0..<count {
            bits.append(Bit(x: x + (random() - 0.5) * width, y: y + (random() - 0.5) * height, vx: (random() - 0.5) * 26, vy: random() * 30,
                            age: 0, life: 0.5 + random() * 0.5, size: 0.6 + random() * 1.5, isSpark: false))
        }
    }
    public mutating func spark(x: Double, y: Double, count: Int) {
        for _ in 0..<count {
            let a = random() * 6.3, v = 40 + random() * 170
            bits.append(Bit(x: x, y: y, vx: cos(a) * v, vy: sin(a) * v - 40, age: 0, life: 0.2 + random() * 0.35, size: 1.1, isSpark: true))
        }
    }
    public mutating func ring(x: Double, y: Double, strength: Double, time: Double) { rings.append(Ring(x: x, y: y, born: time, strength: strength)) }

    public mutating func step(_ dt: Double, time: Double) {
        for i in bits.indices {
            bits[i].age += dt; bits[i].vy += (bits[i].isSpark ? 260 : 420) * dt
            bits[i].x += bits[i].vx * dt; bits[i].y += bits[i].vy * dt
        }
        bits.removeAll { $0.age >= $0.life }
        rings.removeAll { time - $0.born >= Self.ringLife }
    }
}
