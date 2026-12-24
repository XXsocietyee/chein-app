import Foundation

/// 进游戏和结尾，一屏不少、不多、不乱、不提前露、不跳回。给一串「第几毫秒、哪一屏露出来了」，答哪里不对。
/// 只查先后，不管画面。`CheinUI/Checks/order/check.mjs` 是同一套规则，改一边就改另一边；两边读同一份 `cases.json` 核对。
public enum StoryOrder {
    /// 屏名和小程序的 `tests/playrun/story-page/order.js` 对得上的用同一个：dice、fly、gate、story。
    public enum Screen: String, CaseIterable, Codable, Sendable {
        case wallet, entrance, dice, points, fly, gate, words, story
        case lastRoll = "last-roll", ending, walked
        case passportIn = "passport-in", passportOpen = "passport-open", passportFlip = "passport-flip", passportStamp = "passport-stamp"
        case passportTurn = "passport-turn", passportDrop = "passport-drop", passportClose = "passport-close"
        /// 认得，但哪一格都不该有。
        case flight, card

        public var name: String {
            switch self {
            case .wallet: "票夹"
            case .entrance: "这一套的进场"
            case .dice: "骰子开场"
            case .points: "点数"
            case .fly: "路线图"
            case .gate: "第一章开场"
            case .words: "第一章的字"
            case .story: "故事页"
            case .lastRoll: "最后一掷"
            case .ending: "结局"
            case .walked: "走过的路线"
            case .passportIn: "护照飞进来"
            case .passportOpen: "护照掀开"
            case .passportFlip: "护照连翻"
            case .passportStamp: "护照盖章"
            case .passportTurn: "护照再翻"
            case .passportDrop: "护照落东西"
            case .passportClose: "护照合上"
            case .flight: "飞行"
            case .card: "纪念卡"
            }
        }
    }
    /// 哪套。四套先后一样，留着是为了说清楚是哪一格。
    public enum Look: String, CaseIterable, Codable, Sendable { case stardust, paper, survival, cyber }
    public enum Part: String, Codable, Sendable { case enter, ending }

    /// 这一局的情形。
    public struct Situation: Equatable, Sendable {
        public var look: Look, part: Part
        /// 接着玩从哪一屏接。nil 是第一次。
        public var from: Screen?
        /// 这一段在哪一屏退出。nil 是走完了。
        public var until: Screen?
        /// 有没有路线坐标。没有就跳过路线图和走过的路线，不算少。
        public var hasRoute: Bool, isReduced: Bool, hasDice: Bool
        public init(look: Look, part: Part, from: Screen? = nil, until: Screen? = nil, hasRoute: Bool = true, isReduced: Bool = false, hasDice: Bool = true) {
            self.look = look; self.part = part; self.from = from; self.until = until
            self.hasRoute = hasRoute; self.isReduced = isReduced; self.hasDice = hasDice
        }
    }

    /// 第几毫秒、哪一屏露出来了。同一毫秒的几条是同时露着。
    public struct Row: Equatable, Sendable {
        public var ms: Int, screen: Screen
        public init(_ ms: Int, _ screen: Screen) { self.ms = ms; self.screen = screen }
    }

    static let enter: [Screen] = [.wallet, .entrance, .dice, .points, .fly, .gate, .words, .story]
    static let ending: [Screen] = [.lastRoll, .ending, .walked, .passportIn, .passportOpen, .passportFlip, .passportStamp, .passportTurn, .passportDrop, .passportClose, .wallet]
    /// 减弱动态：字不走、书不翻，直接是最后的样子。有就要在该在的地方，没有不算少。
    static let still: Set<Screen> = [.words, .passportOpen, .passportFlip, .passportStamp, .passportTurn, .passportDrop, .passportClose]

    /// 业主定的先后，按情形裁好。
    public static func expected(_ s: Situation) -> [Screen] {
        guard s.hasDice else { return [.wallet] }
        var line = s.part == .enter ? enter : ending
        if let until = s.until, let i = line.firstIndex(of: until) { line = Array(line[...i]) }
        if let from = s.from, let i = line.firstIndex(of: from) { line = [.wallet, .entrance] + Array(line[i...]) }
        return s.hasRoute ? line : line.filter { $0 != .fly && $0 != .walked }
    }

    /// 一行一条「毫秒 屏名」，空行和 # 开头的不算。看不懂的行说出来。
    public static func read(_ text: String) -> (rows: [Row], said: [String]) {
        var rows: [Row] = [], said: [String] = []
        for (i, raw) in text.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n").enumerated() {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.isEmpty || line.hasPrefix("#") { continue }
            let parts = line.split(separator: " ")
            if parts.count == 2, parts[0].allSatisfy({ $0.isASCII && $0.isNumber }), let ms = Int(parts[0]), let screen = Screen(rawValue: String(parts[1])) {
                rows.append(Row(ms, screen))
            } else {
                said.append("第 \(i + 1) 行看不懂：\(line)")
            }
        }
        return (rows, said)
    }

    /// 空的就是对。
    /// - unseen: 这份记录本来就看不见的屏（纯逻辑看不见字怎么走、书怎么翻），没有不算少。画面上录的不许填。
    public static func check(_ all: [Row], _ s: Situation, unseen: Set<Screen> = []) -> [String] {
        guard !all.isEmpty else { return ["记录是空的"] }
        let want = expected(s), loose = unseen.union(s.isReduced ? still : [])
        var said: [String] = []
        for (a, b) in zip(all, all.dropFirst()) where b.ms < a.ms { said.append("第 \(b.ms) 毫秒记在第 \(a.ms) 毫秒后面，记录的时间倒着走") }
        guard said.isEmpty else { return said }

        var rows = all
        // 结尾从最后一掷算起，前面怎么进来的归进游戏那几格
        if s.part == .ending, s.from == nil { rows = Array(rows.drop { [.wallet, .entrance, .story].contains($0.screen) }) }
        // 退出以前那一段：末了回到票夹、直接杀掉都行
        if s.until != nil, rows.count > 1, rows.last?.screen == .wallet { rows.removeLast() }

        let seen = flat(rows, under: under(want), &said)
        let kept = wanted(seen, want, loose, &said)
        let line = once(kept, want, &said)
        let place = line.enumerated().map { i, row in
            let isFirst = i == 0 || count(want, row.screen) < 2
            return (isFirst ? want.firstIndex(of: row.screen) : want.lastIndex(of: row.screen)) ?? 0
        }
        for i in line.indices.dropFirst() where place[i - 1] > place[i] {
            said.append("\(line[i - 1].screen.name) 跑到 \(line[i].screen.name) 前面（第 \(line[i - 1].ms) 毫秒）")
        }
        return said
    }

    /// 能露在进场底下的那一屏：进场后面紧接着的，第一次玩就是骰子开场。
    private static func under(_ want: [Screen]) -> Screen? {
        guard let i = want.firstIndex(of: .entrance), i + 1 < want.count else { return nil }
        return want[i + 1]
    }

    /// 排成一列，连着的同一屏算一次。同时露着两屏，只有进场叠在它后面那一屏上面可以，别的都算错。
    private static func flat(_ rows: [Row], under: Screen?, _ said: inout [String]) -> [Row] {
        var line: [Row] = [], i = 0
        while i < rows.count {
            let ms = rows[i].ms
            var group: [Row] = []
            while i < rows.count, rows[i].ms == ms {
                let row = rows[i]
                if !group.contains(where: { $0.screen == row.screen }) { group.append(row) }
                i += 1
            }
            if group.count > 1 {
                if let under, group.count == 2, group.contains(where: { $0.screen == .entrance }), group.contains(where: { $0.screen == under }) {
                    if group[0].screen != .entrance { group.reverse() }
                } else {
                    said.append("第 \(ms) 毫秒 \(group.map(\.screen.name).joined(separator: "、")) 同时露着")
                }
            }
            for row in group where line.last?.screen != row.screen { line.append(row) }
        }
        return line
    }

    /// 提前露的故事页、不该有的屏挑出来；该有的没有，说少了。
    private static func wanted(_ seen: [Row], _ want: [Screen], _ loose: Set<Screen>, _ said: inout [String]) -> [Row] {
        var line: [Row] = []
        for (i, row) in seen.enumerated() {
            // 第一章开场、第一章的字还在后面，故事页就露了
            let isEarly = want.contains(.story) && row.screen == .story && [Screen.gate, .words].contains { late in
                !seen[..<i].contains { $0.screen == late } && seen[i...].contains { $0.screen == late }
            }
            if isEarly { said.append("故事页第 \(row.ms) 毫秒就露了，第一章开场还没放完") } else { line.append(row) }
        }
        for row in line where !want.contains(row.screen) { said.append("多了 \(row.screen.name)（第 \(row.ms) 毫秒）") }
        let names = seen.map(\.screen)
        for (i, screen) in want.enumerated() where want.firstIndex(of: screen) == i && !loose.contains(screen) && count(names, screen) < count(want, screen) {
            said.append("少了 \(screen.name)")
        }
        return line.filter { want.contains($0.screen) }
    }

    /// 该有一次的留头一次；该有两次的（票夹）留头尾两次。其余都是跳回去了。
    private static func once(_ line: [Row], _ want: [Screen], _ said: inout [String]) -> [Row] {
        var out: [Row] = []
        for (i, row) in line.enumerated() {
            let isAgain = line[..<i].contains { $0.screen == row.screen }, comesBack = line[(i + 1)...].contains { $0.screen == row.screen }
            if !isAgain || (count(want, row.screen) > 1 && !comesBack) { out.append(row) } else { said.append("\(row.screen.name) 第二次出现（第 \(row.ms) 毫秒）") }
        }
        return out
    }

    private static func count(_ list: [Screen], _ screen: Screen) -> Int { list.reduce(0) { $0 + ($1 == screen ? 1 : 0) } }
}
