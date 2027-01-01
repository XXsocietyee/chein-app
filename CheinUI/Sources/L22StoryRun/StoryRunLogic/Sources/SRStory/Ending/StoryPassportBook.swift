import Foundation

/// 各站那几页的一面：放哪几站（从 0 数）。isWide：这一站占整跨页，上面放图，下面放字和章。
struct SRPassportSide: Equatable, Sendable { var stops: [Int], isWide = false }

/// 各站排法沿用 b22-pages 的 SRPassportBook。最后一站独占盖章页。
public struct StoryPassportBook: Equatable, Sendable {
    public enum Page: Equatable, Sendable {
        case stops([Int]), seal, medals, summary, route, inventory
    }
    public let pages: [Page]
    public let seal: Int

    public init(stops: Int, medals: Bool, summary: Bool, route: Bool) {
        let sides = Self.arrange(stops - 1)
        var pages = [Page]()
        for i in stride(from: 0, to: sides.count, by: 2) {
            pages.append(.stops(sides[i].stops + (sides[i].isWide ? [] : sides[i + 1].stops)))
        }
        seal = pages.count
        pages.append(.seal)
        if medals { pages.append(.medals) }
        if summary { pages.append(.summary) }
        if route { pages.append(.route) }
        pages.append(.inventory)
        self.pages = pages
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
}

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
