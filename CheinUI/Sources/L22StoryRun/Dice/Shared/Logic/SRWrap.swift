import Foundation

/// 断行，和网页 dice.js 的 WRAP 同一套算法、同一组数：不许留一个字单独成行，标点跟着上一个字算一个。
/// 放不下一行时先找句子断，再找逗号断，再匀开；数字和外文单词不拆。per 是一行最多几个字宽。
enum SRWrap {
    /// 宠物说话一行最多几个字。
    static let say = 13.0

    static func fold(_ text: String, per: Double) -> String { lines(text, per: per).joined(separator: "\n") }
    /// measure：这几个字有几个字宽。不给就按表估；要按真的字量，把量好的传进来。
    static func lines(_ text: String, per: Double, measure: (String) -> Double = SRWrap.width) -> [String] {
        text.split(separator: "\n", omittingEmptySubsequences: false).flatMap { row(String($0), max(2, per), measure) }
    }
    static func width(_ text: String) -> Double { text.reduce(0) { $0 + wide($1) } }

    private static let stop = Set("，。！？、；：…—～」』”’）》,.!?;:)]%"), open = Set("「『“‘（《(["), closers = Set("」』”’）》)")
    private static let ends = Set("。！？…!?"), pauses = Set("，、；：,;:—"), tails = Set("的了吗呢吧啊呀着过们得地么"), counts = Set("一二三四五六七八九十百千两半几第")
    private static let thin = Set(" ilj.,;:!'|"), fat = Set("mwMW@")

    private static func wide(_ c: Character) -> Double {
        guard let a = c.asciiValue, a >= 0x20, a < 0x7F else { return 1 }
        return thin.contains(c) ? 0.3 : fat.contains(c) ? 0.9 : c == "1" ? 0.5 : 0.58
    }
    private static func latin(_ c: Character, _ more: String) -> Bool {
        guard let a = c.asciiValue else { return false }
        return (48...57).contains(a) || (65...90).contains(a) || (97...122).contains(a) || more.contains(c)
    }
    private static func trim(_ t: String) -> String { var s = Substring(t); while s.last == " " { s.removeLast() }; return String(s) }
    /// 以 set 里的标点收尾，后面可以跟着引号、括号。
    private static func closes(_ t: String, _ set: Set<Character>) -> Bool {
        var s = Substring(trim(t))
        while let c = s.last { if set.contains(c) { return true }; guard closers.contains(c) else { return false }; s.removeLast() }
        return false
    }

    private static func units(_ p: String, _ per: Double, _ width: (String) -> Double) -> [String] {
        var u: [String] = [], glue = false
        for c in p {
            if let z = u.last, let e = z.last, glue || stop.contains(c) || c == " " || latin(c, "'%.:-") && latin(e, "'.:-") && width(z) + 1 <= per { u[u.count - 1].append(c) } else { u.append(String(c)) }
            glue = open.contains(c)
        }
        return u
    }

    private static func row(_ p: String, _ per: Double, _ width: (String) -> Double) -> [String] {
        if width(trim(p)) <= per + 0.01 { return [p] }
        let u = units(p, per, width), n = u.count, all = width(p)
        func text(_ i: Int, _ j: Int) -> String { trim(u[i..<j].joined()) }
        func lone(_ i: Int, _ j: Int) -> Bool { u[i..<j].joined().filter { $0 != " " && !stop.contains($0) && !open.contains($0) }.count < 2 }
        // 在第 j 个后面断有多不好：句末不扣，逗号扣一点，词中间扣得多。
        func price(_ j: Int) -> Double {
            let s = u[j - 1]
            if j == n || closes(s, ends) { return 0 }
            if closes(s, pauses) { return 0.12 }
            func cut(_ t: String) -> Bool { closes(t, ends) || closes(t, pauses) }
            var c = 0.5
            if let f = u[j].first, tails.contains(f) { c += 0.3 }
            if let l = trim(s).last, counts.contains(l) { c += 0.3 }
            if cut(u[j]) || j > 1 && cut(u[j - 2]) { c += 0.6 }
            return c
        }
        guard n > 1 else { return [p] }
        for strict in [true, false] {
            for K in 2...n {
                let mean = all / Double(K)
                var cost = [[Double]](repeating: [Double](repeating: 1e9, count: n + 1), count: K + 1), from = [[Int]](repeating: [Int](repeating: 0, count: n + 1), count: K + 1)
                cost[0][0] = 0
                for k in 1...K {
                    for j in k...n {
                        for i in stride(from: j - 1, through: k - 1, by: -1) {
                            let l = width(text(i, j))
                            if l > per + 0.01 && j - i > 1 { break }
                            if cost[k - 1][i] >= 1e9 || strict && lone(i, j) { continue }
                            let off = (l - mean) / per, c = cost[k - 1][i] + off * off + price(j)
                            if c < cost[k][j] { cost[k][j] = c; from[k][j] = i }
                        }
                    }
                }
                guard cost[K][n] < 1e9 else { continue }
                var out: [String] = [], j = n
                for k in stride(from: K, to: 0, by: -1) { let i = from[k][j]; out.insert(text(i, j), at: 0); j = i }
                return out
            }
        }
        return [p]
    }
}
