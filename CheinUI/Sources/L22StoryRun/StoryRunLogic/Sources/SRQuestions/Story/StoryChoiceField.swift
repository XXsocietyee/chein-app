import Foundation
import SRCore

/// 一段字这一帧的样子：写到哪、退掉多少，等回执时那道水光走到哪、多亮。
public struct QZStoryTone: Equatable, Sendable {
    public var written: Double, gone: Double, wave = 0.0, waveAt = 0.0
    public init(written: Double, gone: Double) { self.written = written; self.gone = gone }
}

/// 每一帧把「写到哪、停多久、多久以前、退掉多少」写成一小份数给着色器。一格 2 点，照 kinds/story/kind.js 的 field()。
/// 原型画成一整张图；这里只记每一行字，着色器自己拼回去，算出来是同一个数。排法：
/// 每一格高 6 个字节（最上面盖着的两行：第几行＋1、上下边的淡、停顿的淡）· 每一行 4 个字节（从第几格到第几格、是不是手写的、退掉多少）· 每一行每一格宽 3 个字节（写到没有、停了多久、还有多湿）。
public struct QZStoryField: Equatable, Sendable {
    public var rows: Int, columns: Int, lines: Int, bytes: [UInt8]

    static func soft(_ look: Look) -> Double { switch look { case .stardust: 13; case .paper: 9; case .survival, .cyber: 4 } }
    static func wet(_ look: Look) -> Double { switch look { case .stardust: 1.1; case .paper: 1.5; case .survival: 0.2; case .cyber: 0.3 } }
    static func isHand(_ kind: QZStoryRun.Kind) -> Bool { switch kind { case .option, .previous: true; case .title, .body, .hint: false } }
    /// 手写的几句往上下多盖一点，墨才晕得开；挨得近就少盖。
    static func spread(_ runs: [QZStoryRun]) -> Double {
        var gap = 20.0
        for (a, b) in zip(runs, runs.dropFirst()) where isHand(b.kind) { gap = min(gap, b.y - a.y - a.height) }
        return min(20, max(0, gap) / 2 + 1)
    }
    private static func byte(_ v: Double) -> UInt8 { UInt8(min(255, max(0, v))) }

    /// - flicker: 城市里被放弃的那几句闪几下灭掉；减弱动态时不闪。
    public init(_ runs: [QZStoryRun], tones: [QZStoryTone], map: QZStoryMap, look: Look, now: Double, flicker: Bool, spread: Double? = nil) {
        let R = map.rows, C = map.columns, soft = Self.soft(look), dry = Self.wet(look), stone = look == .survival, more = stone ? 0 : spread ?? Self.spread(runs)
        let count = runs.reduce(0) { $0 + $1.lines.count }, lineAt = R * 6, cellAt = lineAt + count * 4, beat = (now * 22).rounded(.down)
        var out = [UInt8](repeating: 0, count: max(1, cellAt + count * C * 3)), n = 0
        for (index, r) in runs.enumerated() {
            let tone = tones[index], hand = Self.isHand(r.kind), ex = hand ? more : 0; var gone = tone.gone
            if flicker, look == .cyber, case .option = r.kind, gone > 0.02, gone < 0.99 {
                let h = sin(beat * 12.9898 + Double(index) * 78.2) * 43758.5
                gone = h - h.rounded(.down) < gone * 0.85 ? 0.9 : gone * 0.55
            }
            for (li, l) in r.lines.enumerated() {
                defer { n += 1 }
                let first = li == 0, last = li == r.lines.count - 1, base = map.top
                let above: Double = first ? ex : 0, below: Double = last ? ex : 0
                let head = (l.y - above - base) / 2, foot = (l.y + r.lineHeight + below - base) / 2
                let y0 = max(0, Int((head + 0.5).rounded(.down))), y1 = min(R, Int((foot + 0.5).rounded(.down)))
                let start = (r.x / 2 - 2).rounded(.down), stop = ((r.x + l.width) / 2 + (hand ? 9 : 2)).rounded(.up)
                let x0 = max(0, hand ? 3 : Int(start)), x1 = min(C, Int(stop))
                guard y0 < y1, x0 < x1, n < 255, l.width > 0 else { continue }
                for y in y0..<y1 {
                    var fade = 1.0; let up = Double(y - y0), down = Double(y1 - 1 - y)
                    if stone, hand {
                        if (first && up < 2) || (last && down < 2) { fade = (min(up, down) + 0.7) / 3 }
                    } else if hand {
                        if first { fade *= min(1, (up + 0.5) / 5) }
                        if last { fade *= min(1, (down + 0.5) / 5) }
                    }
                    let dy = (Double(y) * 2 + 1 + base - l.y - r.lineHeight / 2) / (r.lineHeight * 0.72), a = y * 6
                    out[a + 3] = out[a]; out[a + 4] = out[a + 1]; out[a + 5] = out[a + 2]
                    out[a] = UInt8(n + 1); out[a + 1] = Self.byte(fade * 255); out[a + 2] = Self.byte(max(0, 1 - dy * dy) * 0.96 * 255)
                }
                let t = lineAt + n * 4
                out[t] = Self.byte(Double(x0)); out[t + 1] = Self.byte(Double(x1)); out[t + 2] = hand ? 1 : 0; out[t + 3] = Self.byte(gone * 255)
                for x in x0..<x1 {
                    let px = Double(x) * 2 + 1 - r.x, over = px - l.width, a = l.start + min(1, max(0, px / l.width)) * l.width
                    var w = min(1, max(0, 0.5 + (tone.written - a) / (2 * soft)))
                    if tone.written >= r.length { w = 1 } else if tone.written <= 0.5 { w = 0 }
                    if over > 0, tone.written < l.start + l.width { w = 0 }
                    if stone, hand { w *= min(min(1, max(0, (px - 1 + 10) / 7)), min(1, max(0, (10 - over) / 7))) }
                    let b = min(r.dwell.count - 1, Int(a / QZStoryRun.bin)); var age = exp(-max(0, now - r.inkedAt[b]) / dry)
                    if tone.wave > 0 { let d = (a - tone.waveAt) / 26; age = max(age, tone.wave * exp(-d * d)) }
                    let c = cellAt + (n * C + x) * 3
                    out[c] = Self.byte(w * 255); out[c + 1] = Self.byte(min(1, r.dwell[b]) * 255); out[c + 2] = Self.byte(age * 255)
                }
            }
        }
        rows = R; columns = C; lines = count; bytes = out
    }
}
