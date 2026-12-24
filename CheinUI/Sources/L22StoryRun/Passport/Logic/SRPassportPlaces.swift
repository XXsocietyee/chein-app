import Foundation

/// 页上的一块，从这一面的左上角量，单位是点。
struct SRPassportBox: Equatable {
    var x: Double, y: Double, width: Double, height: Double
    var midX: Double { x + width / 2 }
    var midY: Double { y + height / 2 }
    /// 这一点在不在里头，四边放宽 z。
    func has(_ a: Double, _ b: Double, near z: Double) -> Bool {
        let isAcross = a > x - z && a < x + width + z
        return isAcross && b > y - z && b < y + height + z
    }
}

/// 一站在这一面上：图、站名、几点到的、章各在哪。stop 是 -1 时一站都没有，写路线名。
struct SRPassportStopPlace: Equatable { var stop: Int, picture: SRPassportBox?, name: SRPassportBox?, time: SRPassportBox?, stamp: SRPassportBox?, most: Double, turn: Double }
/// 走过的那条线：一站一个点，名字在点底下，线头落在最后一站的图上。
struct SRPassportLineDot: Equatable { var x: Double, y: Double, name: SRPassportBox }
struct SRPassportLine: Equatable { var dots: [SRPassportLineDot], bends: [SRPassportBox], picture: SRPassportBox?, caption: SRPassportBox?, most: Double }
/// 清点下面那页：线索的纸条、几颗骰子、结局那句话。
struct SRPassportNotes: Equatable { var slip: SRPassportBox?, dice: [SRPassportBox], said: SRPassportBox? }
/// 一段字排好的样子：多大、每行几个字。
struct SRPassportLines: Equatable { var size: Double, rows: [Int] }

/// 每一面的东西摆在哪。四套用同一份，画法各是各的。
enum SRPassportPlaces {
    /// 四边留多少；原来最小的字有多大，都是页宽的几倍。
    static let pad = 0.055, least = 0.01645

    // MARK: 各站

    /// low 是下面那面，图换到右边。timed：这几站各有没有时刻。
    static func stops(_ side: SRPassportSide, low: Bool, timed: [Bool], width W: Double, height H: Double) -> [SRPassportStopPlace] {
        let m = W * SRPassportPlaces.pad, tall = H - m * 2
        var out: [SRPassportStopPlace] = []
        if side.isWide {
            let stop = side.stops.isEmpty ? -1 : side.stops[0], hasTime = timed.isEmpty ? false : timed[0], edge = W * 0.035, z = W * 0.4
            if !low {
                out.append(SRPassportStopPlace(stop: stop, picture: SRPassportBox(x: edge, y: edge, width: W - edge * 2, height: H - edge * 2), name: nil, time: nil, stamp: nil, most: 0, turn: 0))
                return out
            }
            let high = hasTime ? tall - W * 0.08 : tall
            out.append(SRPassportStopPlace(stop: stop, picture: nil, name: SRPassportBox(x: m, y: m, width: W * 0.45, height: high), time: hasTime ? SRPassportBox(x: m, y: m + high + W * 0.02, width: W * 0.45, height: W * 0.05) : nil,
                                           stamp: SRPassportBox(x: W - m - z, y: (H - z) / 2, width: z, height: z), most: W * 0.085, turn: 0.10))
            return out
        }
        if side.stops.count == 1 {
            let wide = W * 0.5, rest = W - m * 2 - wide - W * 0.04, hasTime = timed[0], x = low ? m : m + wide + W * 0.04, line = hasTime ? W * 0.05 : 0
            let head = W * 0.17, z = min(rest, tall - head - line - W * 0.015)
            out.append(SRPassportStopPlace(stop: side.stops[0], picture: SRPassportBox(x: low ? W - m - wide : m, y: m, width: wide, height: tall), name: SRPassportBox(x: x, y: m, width: rest, height: head),
                                           time: hasTime ? SRPassportBox(x: x, y: m + head, width: rest, height: line) : nil, stamp: SRPassportBox(x: x + (rest - z) / 2, y: m + tall - z, width: z, height: z), most: W * 0.062, turn: low ? -0.12 : 0.12))
            return out
        }
        let wide = (W - m * 2 - W * 0.04) / 2, high = W * 0.25, z = W * 0.2, y = m + high + W * 0.02, rest = tall - high - W * 0.02
        for i in 0..<side.stops.count {
            let x = m + Double(i) * (wide + W * 0.04), hasTime = timed[i], line = hasTime ? W * 0.05 : 0
            out.append(SRPassportStopPlace(stop: side.stops[i], picture: SRPassportBox(x: x, y: m, width: wide, height: high), name: SRPassportBox(x: x, y: y, width: wide - z - W * 0.015, height: rest - line),
                                           time: hasTime ? SRPassportBox(x: x, y: y + rest - line, width: wide - z - W * 0.015, height: line) : nil, stamp: SRPassportBox(x: x + wide - z, y: y + (rest - z) / 2, width: z, height: z), most: W * 0.045, turn: i == 0 ? 0.13 : -0.1))
        }
        return out
    }

    /// 印进纸里的图往外一直印到纸边：靠字的那一边不动，别的几边放到头。
    static func bleed(_ b: SRPassportBox, _ side: SRPassportSide, width W: Double, height H: Double) -> SRPassportBox {
        if side.isWide { return SRPassportBox(x: 0, y: 0, width: W, height: H) }
        let isLeft = b.midX < W / 2, x = isLeft ? 0 : b.x, right = isLeft ? b.x + b.width : W
        return SRPassportBox(x: x, y: 0, width: right - x, height: side.stops.count == 1 ? H : b.y + b.height)
    }

    // MARK: 走过的那条线

    /// n 站，longest 是最长的名字几个字宽。hasPicture：线头那张图在不在（一站都没有时没有）。最后一行总是从左往右，走到图上停。
    static func line(_ n: Int, longest: Double, hasPicture: Bool, width W: Double, height H: Double) -> SRPassportLine {
        let m = W * SRPassportPlaces.pad, tall = H - m * 2, count = max(1, hasPicture && n > 1 ? n - 1 : n), hasCaption = hasPicture && n > 1
        let side = W * 0.36, right = hasPicture ? W - m - side - W * 0.03 : W - m, edge = W * 0.02, room = right - m - edge * 2, head = W * 0.03
        var best = 0.0, columns = 1, rows = 1
        for c in 1...count {
            var q = 1
            while q * c < count { q += 1 }
            for r in 1...4 {
                let each = (longest / Double(r)).rounded(.up), z = min(room / Double(c) * 0.94 / max(1, each), (tall / Double(q) - head) / (Double(r) * 1.2), W * 0.045)
                if z > best * 1.06 { best = z; columns = c; rows = q }
            }
        }
        let step = min(tall / Double(rows), W * 0.2), cell = room / Double(columns) * 0.94, top = m + (tall - step * Double(rows)) / 2
        var dots: [SRPassportLineDot] = [], bends: [SRPassportBox] = []
        for row in 0..<rows {
            let from = row * columns, here = min(columns, count - from), isRight = (rows - 1 - row) % 2 == 0, y = top + Double(row) * step + W * 0.012
            if row > 0 { bends.append(SRPassportBox(x: isRight ? m : right, y: y, width: 0, height: 0)) }
            for i in 0..<here {
                let u = (Double(i) + 0.5) / Double(here), x = m + edge + (isRight ? u : 1 - u) * room
                dots.append(SRPassportLineDot(x: x, y: y, name: SRPassportBox(x: x - cell / 2, y: y + W * 0.016, width: cell, height: step - head)))
                bends.append(SRPassportBox(x: x, y: y, width: 0, height: 0))
            }
            bends.append(SRPassportBox(x: isRight ? right : m, y: y, width: 0, height: 0))
        }
        let cap = hasCaption ? W * 0.075 : 0, picture = SRPassportBox(x: W - m - side, y: m + cap, width: side, height: tall - cap)
        if hasPicture { bends.append(SRPassportBox(x: picture.x, y: bends[bends.count - 1].y, width: 0, height: 0)) }
        return SRPassportLine(dots: dots, bends: bends, picture: hasPicture ? picture : nil, caption: hasCaption ? SRPassportBox(x: picture.x, y: m, width: side, height: cap - W * 0.01) : nil, most: best)
    }

    // MARK: 清点

    /// 背包里的东西排成几格，每格一样大。side 是有图的那样多大，写名字的签可以宽一点。
    static func items(_ n: Int, width W: Double, height H: Double) -> [SRPassportBox] {
        let m = W * SRPassportPlaces.pad, gap = W * 0.025, wide = W - m * 2, tall = H - m * 2
        var out: [SRPassportBox] = [], best = 0.0, columns = 1, rows = 1
        if n <= 0 { return out }
        for c in 1...n {
            var q = 1
            while q * c < n { q += 1 }
            let z = min((wide - gap * Double(c - 1)) / Double(c), (tall - gap * Double(q - 1)) / Double(q))
            if z > best + 0.001 { best = z; columns = c; rows = q }
        }
        let long = min((wide - gap * Double(columns - 1)) / Double(columns), best * 1.5)
        for i in 0..<n {
            let row = (i - i % columns) / columns, here = min(columns, n - row * columns), all = Double(here) * long + Double(here - 1) * gap
            out.append(SRPassportBox(x: (W - all) / 2 + Double(i % columns) * (long + gap), y: m + (tall - Double(rows) * best - Double(rows - 1) * gap) / 2 + Double(row) * (best + gap), width: long, height: best))
        }
        return out
    }

    /// 少哪样，别的排开占满。
    static func notes(hasClue: Bool, dice: Int, hasSaid: Bool, width W: Double, height H: Double) -> SRPassportNotes {
        let m = W * SRPassportPlaces.pad, a = W - m * 2, b = H - m * 2, isAlone = !hasClue && dice == 0, top = hasSaid ? b * 0.6 : b, n = Double(max(1, dice))
        let said = SRPassportBox(x: m, y: isAlone ? m : m + b * 0.66, width: a, height: isAlone ? b : b * 0.34), slip = SRPassportBox(x: m, y: m, width: dice > 0 ? a * 0.62 : a, height: top)
        var all: [SRPassportBox] = []
        if hasClue {
            // 纸条右边一颗错一颗往下排，六角挨着六角
            let room = a * 0.34, z = min(W * 0.2, room / (dice > 1 ? 1.82 : 1), top / (1 + 0.44 * (n - 1))), x = m + a - room + (room - z * (dice > 1 ? 1.82 : 1)) / 2, y = m + (top - z * (1 + 0.44 * (n - 1))) / 2
            for i in 0..<dice { all.append(SRPassportBox(x: x + (i % 2 == 1 ? z * 0.82 : 0), y: y + Double(i) * z * 0.44, width: z, height: z)) }
        } else {
            let z = min(top * 0.92, a / n * 0.86, W * 0.3)
            for i in 0..<dice { all.append(SRPassportBox(x: m + a * (Double(i) + 0.5) / n - z / 2, y: m + (top - z) / 2, width: z, height: z)) }
        }
        return SRPassportNotes(slip: hasClue ? slip : nil, dice: all, said: hasSaid ? said : nil)
    }

    /// 章里这几个字刻出来有没有原来最小的字那么大。room 是一行多宽、most 是最大的字、turns 是小到多少就折成两行，都是半径的几倍。
    static func engraves(_ units: Double, side: Double, width W: Double, room: Double, most: Double, turns: Double) -> Bool {
        let one = room / max(1, units), two = room / max(1, (units / 2).rounded(.up))
        return min(most, one >= turns ? one : two) * side * 0.48 >= SRPassportPlaces.least * W
    }
    /// 一枚签上写名字的那一块：左边留着穿绳的孔。
    static func label(width: Double, height: Double) -> SRPassportBox { SRPassportBox(x: width * 0.16, y: height * 0.1, width: width * 0.78, height: height * 0.8) }

    // MARK: 字

    /// 一段字放进一块地方：先用 most，放不下就换行、缩小，一个字不丢。units 是每个字几个字号宽，stuck 是不能站在行首的（逗号、句号）。lead 是行高。
    static func set(_ units: [Double], stuck: [Bool], width: Double, height: Double, most: Double, lead: Double) -> SRPassportLines {
        var size = most
        if units.isEmpty { return SRPassportLines(size: size, rows: []) }
        while size > 0.5 {
            let rows = SRPassportPlaces.wrap(units, stuck: stuck, limit: width / size)
            if Double(rows.count) * lead * size <= height && SRPassportPlaces.widest(units, rows: rows) * size <= width + 0.001 {
                // 行数不变，让几行差不多长，最后不剩一两个字
                var limit = width / size, even = rows
                while limit > 1 {
                    limit -= 0.5
                    let next = SRPassportPlaces.wrap(units, stuck: stuck, limit: limit)
                    if next.count > rows.count || SRPassportPlaces.widest(units, rows: next) > limit { break }
                    even = next
                }
                return SRPassportLines(size: size, rows: even)
            }
            size *= 0.97
        }
        return SRPassportLines(size: size, rows: [units.count])
    }
    static func wrap(_ units: [Double], stuck: [Bool], limit: Double) -> [Int] {
        var out: [Int] = [], here = 0, long = 0.0
        for i in 0..<units.count {
            if here > 0 && long + units[i] > limit {
                if stuck[i] && here > 1 {
                    // 标点不站在行首：把前一个字一起带下来
                    out.append(here - 1); here = 1; long = units[i - 1]
                } else { out.append(here); here = 0; long = 0 }
            }
            here += 1; long += units[i]
        }
        out.append(here)
        return out
    }
    static func widest(_ units: [Double], rows: [Int]) -> Double {
        var best = 0.0, at = 0
        for n in rows {
            var long = 0.0
            for i in at..<(at + n) { long += units[i] }
            at += n; best = max(best, long)
        }
        return best
    }
}

extension SRPassportPlaces {
    /// 每个字占几个字号宽：汉字一个，拉丁字母、数字按最宽的粗体算六成多。
    static func unit(_ letter: Character) -> Double { !letter.isASCII || "MW@%mw".contains(letter) ? 1 : 0.68 }
    static func longest(_ names: [String]) -> Double { names.map { $0.reduce(0.0) { $0 + unit($1) } }.max() ?? 1 }
    /// 一段字排好的几行。换行的地方当空格接上。
    static func rows(_ text: String, width: Double, height: Double, most: Double, lead: Double = 1.2) -> (size: Double, rows: [String]) {
        let letters = Array(flat(text)), units = letters.map(unit), stuck = letters.map { "，。、！？…；：」』）》,.!?;:)".contains($0) }
        let line = set(units, stuck: stuck, width: width, height: height, most: most, lead: lead)
        var at = 0, out: [String] = []
        for n in line.rows { out.append(String(letters[at..<(at + n)]).trimmingCharacters(in: .whitespaces)); at += n }
        return (line.size, out)
    }
    static func flat(_ text: String) -> String {
        text.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.joined(separator: " ")
    }
}

/// 护照上能露出来的线索：手上的那几条里最后一条。
enum SRPassportClue {
    /// secrets 是题目的答案和过关句。一条线索就是它、或者把它整句写在里面，就不印，往前找。
    static func last(_ clues: [String], secrets: [String]) -> String {
        let hidden = secrets.map(plain).filter { !$0.isEmpty }
        return clues.last { clue in
            let text = plain(clue)
            return !text.isEmpty && !hidden.contains { text == $0 || ($0.count >= 4 && text.contains($0)) }
        }?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }
    private static func plain(_ text: String) -> String { text.filter { !$0.isWhitespace && !$0.isPunctuation } }
}
