import Foundation

// 证据表的排版。照小程序 q-table/engine/layout.js：上面几条规则，下面一张表；表头不动，行放不下时在表里上下拖。
// 单位是点，从屏幕左上角算。字有多宽由外面量。

public struct QZTableLayout: Equatable, Sendable {
    /// 一条规则：编号、全文断成几行、折着时那一行。收成一排编号时 `x`、`width` 是它占的那一格。
    public struct Rule: Equatable, Sendable { public var key: String, lines: [String], short: String, x = 0.0, width = 0.0 }
    /// 一行：每一格断成几行，`y` 从第一行的上沿算。
    public struct Row: Equatable, Sendable { public var id: String, cells: [[String]], y = 0.0, height: Double }
    /// 字、字号、粗不粗 → 宽。
    public typealias Measure = (String, Double, Bool) -> Double

    /// 表离屏幕边、表的里边距、两列之间、一行至少多高、规则收成一排时多高、行至少露多少、表下面留给「全部恢复」。
    public static let side = 12.0, pad = 13.0, gap = 9.0, least = 44.0, chips = 38.0, view = 150.0, foot = 30.0
    static let sizes: [Double] = [17, 16, 15, 14, 13, 12]

    public var x: Double, width: Double, top: Double
    public var size = 0.0, lineHeight = 0.0, headSize = 0.0, headLineHeight = 0.0
    public var columnX: [Double] = [], columnWidth: [Double] = []
    public var head: [[String]] = [], headHeight = 0.0
    public var rows: [Row] = [], rules: [Rule] = []
    public var ruleSize: Double, ruleLineHeight: Double, keyWidth: Double
    /// 规则太占地方：每条只露一行，点了展开；还不够就收成一排编号。
    public var isFolded: Bool, isChips: Bool
    /// 表头的上沿、第一行的上沿、行露出来多高、一共多高、最多滚多少。
    public var tableTop: Double, body: Double, viewHeight: Double, total: Double, most: Double

    /// 外壳给的那一块 → 小程序外壳给 q-table 的那一块（q-shell/layout.js 的 below、under）：
    /// 题面底下空 52 写话，下面让开「确认」和它上面 14。
    public static func room(_ context: QZContext) -> (top: Double, bottom: Double) { (context.top + 52, context.bottom - 66) }

    public init(_ table: QZTable, context: QZContext, measure: Measure) {
        let room = Self.room(context)
        self.init(table, width: context.width, top: room.top, bottom: room.bottom, measure: measure)
    }

    public init(_ table: QZTable, width screen: Double, top: Double, bottom: Double, measure: Measure) {
        let left = Self.side, w = screen - Self.side * 2, inner = w - Self.pad * 2
        let rz: Double = screen < 350 ? 13 : 14, rlh = (rz * 1.5).rounded()
        let key = table.rules.reduce(0) { max($0, measure($1.k, rz, true)) } + 8
        let ruleRoom = w - 8 - key
        var rules: [Rule] = table.rules.map { rule in
            let full = Self.wrap(rule.t, ruleRoom) { measure($0, rz, false) }
            var short = rule.t
            if full.count > 1 {
                while !short.isEmpty, measure(short + "…", rz, false) > ruleRoom { short.removeLast() }
                short += "…"
            }
            return Rule(key: rule.k, lines: full, short: short)
        }
        let open = rules.reduce(0.0) { $0 + Double($1.lines.count) * rlh + 4 }
        let room = bottom - Self.foot - top, folded = open > room * 0.34
        var rulesHeight = rules.isEmpty ? 0 : (folded ? Double(rules.count) * (rlh + 4) : open) + 12

        x = left; width = w; self.top = top
        ruleSize = rz; ruleLineHeight = rlh; keyWidth = key; isFolded = folded
        isChips = false; tableTop = 0; body = 0; viewHeight = 0; total = 0; most = 0
        for z in Self.sizes {
            let lh = (z * 1.36).rounded(), columns = Self.columns(table, z, inner, measure)
            let hz: Double = z < 14 ? z - 1 : z, hlh = (hz * 1.3).rounded()
            let heads = table.columns.indices.map { c in Self.wrap(table.columns[c], columns[c]) { measure($0, hz, true) } }
            let lines = table.rows.map { row in columns.indices.map { c in Self.wrap(row.cells[c], columns[c]) { measure($0, z, false) } } }
            size = z; lineHeight = lh; headSize = hz; headLineHeight = hlh; columnWidth = columns; head = heads
            headHeight = Double(heads.map(\.count).max() ?? 0) * hlh + 14
            rows = zip(table.rows, lines).map { row, cells in
                Row(id: row.id, cells: cells, height: max(Self.least, Double(cells.map(\.count).max() ?? 0) * lh + 16))
            }
            total = rows.reduce(0) { $0 + $1.height }
            let isBroken = (lines + [heads]).contains { $0.contains { $0.count > 2 } }
            if rulesHeight + headHeight + total + 8 <= room, !isBroken { break }
        }
        isChips = folded && room - rulesHeight - headHeight - 8 < min(Self.view, total)
        if isChips {
            rulesHeight = Self.chips
            let each = w / Double(rules.count)
            for i in rules.indices { rules[i].x = left + each * Double(i); rules[i].width = each }
        }
        // 还有富余就把行撑开一点，一行最多多 18
        let spare = room - rulesHeight - headHeight - total - 8
        if spare > 0 {
            let many = Double(rows.count)
            for i in rows.indices { let more = min(18, spare / many); rows[i].height += more; total += more }
        }
        self.rules = rules
        var at = left + Self.pad
        for one in columnWidth { columnX.append(at); at += one + Self.gap }
        var y = 0.0
        for i in rows.indices { rows[i].y = y; y += rows[i].height }
        tableTop = top + rulesHeight
        viewHeight = min(total, room - rulesHeight - headHeight - 8)
        most = max(0, total - viewHeight)
        body = tableTop + headHeight
    }

    /// 每一列多宽：都放得下就平分富余，放不下按差多少分，最窄约三个字。
    static func columns(_ table: QZTable, _ z: Double, _ wide: Double, _ measure: Measure) -> [Double] {
        let limits: [(least: Double, want: Double)] = table.columns.indices.map { i in
            let widest = table.rows.reduce(max(measure(table.columns[i], z, true), z)) { max($0, measure($1.cells[i], z, false)) }
            return (least: min(z * 3.1, widest) + 1, want: widest + 1)
        }
        let least = limits.reduce(0) { $0 + $1.least }, over = limits.reduce(0) { $0 + $1.want - $1.least }
        let room = wide - gap * Double(limits.count - 1)
        if least >= room { return limits.map { $0.least * room / least } }
        if least + over <= room { return limits.map { $0.want + (room - least - over) / Double(limits.count) } }
        return limits.map { $0.least + (room - least) * ($0.want - $0.least) / over }
    }

    private static let neverFirst = Set("，。？！、：；」』》）”’…→%"), neverLast = Set("「『《（“‘")
    /// 断行，照 q-choice/engine/type.js 的 `wrap`。有两处小程序会伸到旁边那一列，这里不让：
    /// 比一列还宽的一串英文数字从中间断开；省略号放不下时带着前一个字一起换行。
    static func wrap(_ text: String, _ width: Double, _ measure: (String) -> Double) -> [String] {
        var tokens: [String] = [], last = 0
        for c in text {
            let group = c == "—" ? 2 : c == "…" ? 3 : c.isASCII && (c.isLetter || c.isNumber || ":.-".contains(c)) ? 1 : 0
            if group > 0, group == last { tokens[tokens.count - 1].append(c) } else { tokens.append(String(c)) }
            last = group
        }
        tokens = tokens.flatMap { $0.count > 1 && measure($0) > width ? $0.map { String($0) } : [$0] }
        var lines: [String] = [], s = ""
        for token in tokens {
            guard let first = token.first else { continue }
            let isMark = neverFirst.contains(first)
            if s.isEmpty || isMark && token.count == 1 || measure(s + token) <= width { s += token; continue }
            var next = token
            if s.count > 1, let end = s.last, isMark || neverLast.contains(end) { s.removeLast(); next = String(end) + token }
            lines.append(s)
            s = next.allSatisfy(\.isWhitespace) ? "" : next
        }
        if !s.isEmpty { lines.append(s) }
        return lines
    }
}

public extension QZShellYield.Box {
    /// 话有三四行时整块往下让。`bottom` 是「确认」的下沿：它跟着一起让，所以要一起算进去。
    init(_ l: QZTableLayout, bottom: Double) { self.init(top: l.top, bottom: bottom, lowest: l.body + l.viewHeight, gap: 8) }
}
