import Foundation

/// 各站那几页的一面：放哪几站（从 0 数）。isWide：这一站占整跨页，上面放图，下面放字和章。
struct SRPassportSide: Equatable { var stops: [Int], isWide = false }

/// 书的先后：封面 → 各站 → 盖章那一跨页 → 清点那一跨页。一面都不空。
/// 跨页的号还是时间表那一套：负的是开场连翻，0 是盖章，1、2 是盖完章翻过去的两张，3 是清点；手翻时各站从 own 数起。
struct SRPassportBook: Equatable {
    /// own：手翻时第一站是第几号。ring：开场连翻轮着用几个跨页，加上盖章那一页正好四张纸。most：显卡里最多留几面。
    static let own = 100, ring = 3, most = 8
    let total: Int, sides: [SRPassportSide]

    init(stops: Int) {
        total = stops
        sides = SRPassportBook.arrange(stops - 1)
    }

    /// 除了最后一站的那 n 站怎么排，双数是上面那面。n ≤ 8 一面一站，单数时第一站占整跨页；n ≥ 9 一面两站，装不满的几面放最前、一面一站。
    static func arrange(_ n: Int) -> [SRPassportSide] {
        var out: [SRPassportSide] = []
        if n <= 0 { return out }
        var one = n, i = 0
        if n > 8 {
            var faces = 2
            while faces * 2 < n { faces += 2 }
            one = faces * 2 - n
        } else if n % 2 == 1 {
            out.append(SRPassportSide(stops: [0], isWide: true))
            out.append(SRPassportSide(stops: [0], isWide: true))
            i = 1
        }
        while i < n {
            if i < one { out.append(SRPassportSide(stops: [i], isWide: false)); i += 1 } else { out.append(SRPassportSide(stops: [i, i + 1], isWide: false)); i += 2 }
        }
        return out
    }

    /// 只有一站时前面没有各站的页，开场连翻的就是这一站自己的一跨页，手翻不到。一站都没有时 stops 是空的，写路线名。
    var front: [SRPassportSide] {
        if sides.isEmpty {
            let only = SRPassportSide(stops: total > 0 ? [total - 1] : [], isWide: true)
            return [only, only]
        }
        return sides
    }
    /// 一共几面。
    var count: Int { front.count + 4 }
    /// 前面各站占几个跨页。
    var spreads: Int { front.count / 2 }
    /// 手翻的每一页是哪个跨页；倒数第二页是盖章，最后一页是清点。
    var turns: [Int] {
        var out: [Int] = []
        if !sides.isEmpty { for i in 0..<spreads { out.append(SRPassportBook.own + i) } }
        out.append(0); out.append(SRPassportScript.last)
        return out
    }
    var sealPage: Int { turns.count - 2 }

    /// 一个跨页的上页或下页是第几面。
    func face(_ spread: Int, low: Bool) -> Int {
        let half = low ? 1 : 0, all = front.count, n = spreads
        if spread >= SRPassportBook.own { return min(spread - SRPassportBook.own, n - 1) * 2 + half }
        if spread >= SRPassportScript.last { return all + 2 + half }
        if spread == 0 { return all + half }
        if spread > 0 { return (spread - 1) % n * 2 + half }
        return (n - 1 - (-1 - spread) % min(SRPassportBook.ring, n)) * 2 + half
    }
    func isSeal(_ face: Int) -> Bool { face >= front.count && face < front.count + 2 }
    func isTally(_ face: Int) -> Bool { face >= front.count + 2 }
    /// 掀开以后先看见的那一面要清楚；别的在开场只有翻过去的那一下看得见，先备半张分辨率的。
    func isRough(_ face: Int) -> Bool {
        let seen = self.face(SRPassportScript.first, low: false)
        return face < front.count && (face < seen || face > seen + 1)
    }
}
