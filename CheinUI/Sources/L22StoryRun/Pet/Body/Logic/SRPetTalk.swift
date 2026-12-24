import Foundation

/// 宠物说的话怎么摆进框里：分几行、要不要拆成两句、框多大、放哪。不碰界面，字有多宽从外面量好传进来。
/// 最多四行，字不小于 13，不缩字，不出「…」；太长就在标点那里拆开，一句说完再说下一句，字一个不改。
enum SRPetTalk {
    static let rows = 4, smallest = 13.0
    /// 框离屏幕两边至少多远。
    static let margin = 14.0

    /// 按系统字号放大以后，字有多大。
    static func letter(_ size: Double, grown: Double) -> Double { max(smallest, size * grown) }
    /// 浮在头顶的框，字最宽能到多少。side 是字到框边。
    static func widest(screen: Double, side: Double) -> Double { screen - margin * 2 - side * 2 }

    /// 一句话分成先后几段，每段几行。先照平常的宽 most 折；超过四行就放宽到 widest；还超过才拆。
    /// comfy：一行最多几个字读着舒服。measure：这几个字有几个字宽。
    static func parts(_ text: String, letter: Double, most: Double, widest: Double, comfy: Double = SRWrap.say, rows: Int = SRPetTalk.rows, measure: (String) -> Double = SRWrap.width) -> [[String]] {
        let size = max(1, letter), limit = max(size * 2, widest), usual = min(limit, max(size * 2, most)), rows = max(1, rows)
        func fold(_ t: String) -> [String]? {
            for wide in [min(usual, comfy * size), usual, limit] {
                let lines = SRWrap.lines(t, per: wide / size, measure: measure)
                if lines.count <= rows { return lines }
            }
            return nil
        }
        if let one = fold(text) { return [one] }
        // 没有标点又放不下的一截，只好四行四行地断。
        let bits: [String] = clauses(text).flatMap { bit in fold(bit) == nil ? chunks(bit, SRWrap.lines(bit, per: limit / size, measure: measure), rows) : [bit] }
        return join(bits) { fold($0) != nil }.map { fold($0) ?? SRWrap.lines($0, per: limit / size, measure: measure) }
    }

    /// 几段合起来要说多久；只有一段就是 0，照原来的时间。
    static func hold(_ parts: [[String]]) -> Double { parts.count < 2 ? 0 : parts.reduce(0) { $0 + seconds($1) } }
    static func seconds(_ lines: [String]) -> Double { SRPetTouchTalk.seconds(lines.joined()) }

    /// 框多大。line 是一行多高，side、above 是字到框边。
    static func box(_ lines: [String], letter: Double, line: Double, side: Double, above: Double, measure: (String) -> Double = SRWrap.width) -> (width: Double, height: Double) {
        ((lines.map(measure).max() ?? 0) * letter + side * 2, Double(lines.count) * line + above * 2)
    }

    // MARK: 拆句

    private static let ends = Set("。！？…!?；;"), pauses = Set("，、：,:—"), closers = Set("」』”’）》)")
    /// 每一截都带着自己的标点。数字、外文里的逗号冒号不算。
    static func clauses(_ text: String) -> [String] {
        let all = Array(text)
        var out: [String] = [], now = ""
        for (i, c) in all.enumerated() {
            now.append(c)
            guard i + 1 < all.count else { break }
            let next = all[i + 1]
            guard ends.contains(c) || pauses.contains(c) || closers.contains(c) && now.dropLast().last.map({ ends.contains($0) }) == true else { continue }
            if ends.contains(next) || pauses.contains(next) || closers.contains(next) || c.isASCII && next.isASCII && next != " " { continue }
            out.append(now); now = ""
        }
        if !now.isEmpty { out.append(now) }
        return out
    }
    private static func chunks(_ text: String, _ lines: [String], _ rows: Int) -> [String] {
        var left = Substring(text), out: [String] = []
        for i in stride(from: 0, to: lines.count, by: rows) {
            var need = lines[i..<min(lines.count, i + rows)].joined().filter { !$0.isWhitespace }.count, now = ""
            while let c = left.first, need > 0 || c.isWhitespace { now.append(c); left.removeFirst(); if !c.isWhitespace { need -= 1 } }
            out.append(now)
        }
        return out
    }
    /// 段数最少；一样少的，先挑断在句末的，再挑两段差不多长的。
    private static func join(_ bits: [String], fits: (String) -> Bool) -> [String] {
        let n = bits.count, all = Double(max(1, bits.joined().count))
        func text(_ i: Int, _ j: Int) -> String { bits[i..<j].joined().trimmingCharacters(in: .whitespaces) }
        guard n > 1 else { return bits }
        var can = [[Bool]](repeating: [Bool](repeating: false, count: n + 1), count: n)
        for i in 0..<n { for j in (i + 1)...n { can[i][j] = j == i + 1 || fits(text(i, j)); if !can[i][j] { break } } }
        for count in 1...n {
            var cost = [[Double]](repeating: [Double](repeating: 1e9, count: n + 1), count: count + 1), from = [[Int]](repeating: [Int](repeating: 0, count: n + 1), count: count + 1)
            cost[0][0] = 0
            for k in 1...count { for j in k...n { for i in (k - 1)..<j where can[i][j] && cost[k - 1][i] < 1e9 {
                let off = Double(text(i, j).count) / all - 1 / Double(count), last = text(i, j).last { !closers.contains($0) }
                let c = cost[k - 1][i] + off * off + (j == n || last.map { ends.contains($0) } == true ? 0 : 0.1)
                if c < cost[k][j] { cost[k][j] = c; from[k][j] = i }
            } } }
            guard cost[count][n] < 1e9 else { continue }
            var out: [String] = [], j = n
            for k in stride(from: count, to: 0, by: -1) { let i = from[k][j]; out.insert(text(i, j), at: 0); j = i }
            return out
        }
        return bits
    }

    // MARK: 旁边的选项

    /// 一排排不下就换行，不横着滑，也不缩。返回每一行是第几个。
    static func flow(_ widths: [Double], room: Double, gap: Double) -> [[Int]] {
        var out: [[Int]] = [], used = 0.0
        for (i, w) in widths.enumerated() {
            if !out.isEmpty, used + gap + w <= room + 0.01 { out[out.count - 1].append(i); used += gap + w } else { out.append([i]); used = w }
        }
        return out
    }
    /// 快捷话的字跟着系统变大，到这里为止：再大两行就摆不下，会一路盖到宠物身上。
    static let chipMost = 21.0, chipSide = 12.0, chipGap = 8.0
    static func chipLetter(grown: Double) -> Double { min(chipMost, max(smallest, 15 * grown)) }
    /// 快捷话摆哪：球和零件中间放得下就都在中间；放不下，中间留得下的几个留下，前面的排到上面一行；上面一行也不够，就全在上面排两行。
    /// room 是整排多宽，slot 是球和零件中间那一截多宽。球、饼干、零件都不挪。
    static func chips(_ widths: [Double], room: Double, slot: Double) -> (above: [[Int]], inside: [Int]) {
        func long(_ r: Range<Int>) -> Double { widths[r].reduce(0, +) + chipGap * Double(max(0, r.count - 1)) }
        let n = widths.count
        if long(0..<n) <= slot { return ([], Array(0..<n)) }
        // 中间留下的越多，上面一行越短；这样还摆不下，就不用再试了。
        if let k = (0..<n).first(where: { $0 > 0 && long($0..<n) <= slot }), long(0..<k) <= room { return ([Array(0..<k)], Array(k..<n)) }
        return (flow(widths, room: room, gap: chipGap), [])
    }

    // MARK: 站在「继续」右边

    /// 话放在按钮底下那条空里，离底 7；高过那条空就挪到它头顶上，不盖按钮。floor 是「继续」上沿离底多高，按钮高 52。
    static func lowBottom(height: Double, floor: Double) -> Double { height <= floor - 52 - 7 - 2 ? 7 : floor + 28 }

    // MARK: 开局那两行大字

    /// 作者写长了就多折几行，不一直缩下去。最高还是原来两行最大那么高，不碰骰子。
    static func lead(_ lines: [String], width: Double, type: Double, measure: (String) -> Double = SRWrap.width) -> (lines: [String], size: Double) {
        let whole = min(type, 42, width / Double(max(1, lines.map(\.count).max() ?? 1)) * 0.98)
        guard whole < 24 else { return (lines, whole) }
        for size in stride(from: 24.0, through: smallest, by: -0.5) {
            let folded = lines.flatMap { SRWrap.lines($0, per: width / size * 0.98, measure: measure) }
            if folded.count <= rows, Double(folded.count) * size * SRDuelType.lead <= 42 * SRDuelType.lead * 2 + 0.5 { return (folded, size) }
        }
        return (lines, whole)
    }
}
