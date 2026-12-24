import Foundation

/// 清点的几拍：站、线索、东西、骰子，每样几时落、标题几时数到几。照 tally.js，从清点开始那一刻算，毫秒。
struct SRPassportTally: Equatable {
    enum Kind: Equatable { case stop, clue, item, die }
    /// 标题从 at 起数，每 step 毫秒加一，数到 count。
    struct Beat: Equatable { var kind: Kind, at: Double, count: Int, step: Double }
    /// 数到这里标题换回地点和日期；最后一样最晚这时候落；东西最多摆几样。四样以上挤在原来四样的那一会儿里落完，整段不变长。
    static let shows = 1440.0, latest = 1210.0, most = 12

    private(set) var beats: [Beat] = []
    /// 每一站、每样东西、每颗骰子几时落。线索只有一张条子，没有线索是 nil。
    private(set) var stops: [Double] = [], items: [Double] = [], dice: [Double] = [], clue: Double?

    init(stops n: Int, clues: Int, items count: Int, dice rolls: Int) {
        let pace = min(110, 620 / Double(max(1, n))), things = min(Self.most, count)
        if n > 0 { beats.append(Beat(kind: .stop, at: 0, count: n, step: pace)); stops = (0..<n).map { Double($0) * pace } }
        // 站都落完，歇一下；剩下的时间几样平分，一拍至少 150。
        var at = Double(n) * pace + 130
        let groups = [clues, things, rolls].filter { $0 > 0 }.count, step = max(150, (Self.shows - at) / Double(max(1, groups)))
        func beat(_ kind: Kind, _ count: Int) -> Double {
            let start = at
            beats.append(Beat(kind: kind, at: start, count: count, step: min(90, step / 2 / Double(count))))
            at += step
            return start
        }
        if clues > 0 { clue = beat(.clue, clues) }
        if things > 0 { let start = beat(.item, things); items = (0..<things).map { start + Double($0) * min(80, 240 / Double(max(1, things - 1))) } }
        if rolls > 0 { let start = beat(.die, rolls); dice = (0..<rolls).map { start + Double($0) * 80 } }
        // 东西太多就整个压紧，最后一样落完还剩一口气。
        let last = (stops + items + dice + [clue ?? 0]).max() ?? 0
        guard last > Self.latest else { return }
        let k = Self.latest / last
        stops = stops.map { $0 * k }; items = items.map { $0 * k }; dice = dice.map { $0 * k }; clue = clue.map { $0 * k }
        beats = beats.map { Beat(kind: $0.kind, at: $0.at * k, count: $0.count, step: $0.step * k) }
    }

    /// 这一刻标题在数什么、数到几。还没开始、数完了是 nil。
    func now(_ t: Double) -> (kind: Kind, count: Int)? {
        guard t >= 0, t < Self.shows, let beat = beats.last(where: { t >= $0.at }) else { return nil }
        return (beat.kind, min(beat.count, 1 + Int((t - beat.at) / beat.step)))
    }
}

/// 护照上几句跟着数走的字。
enum SRPassportWords {
    /// 清点的标题。站那一句后面跟着走了几公里，没有公里数就不写。
    static func tally(_ kind: SRPassportTally.Kind, _ n: Int, look: DGLook, stops: Int, kilometres: Double?) -> String {
        switch kind {
        case .clue: return "\(n) 条线索"
        case .item: return "\(n) 件道具"
        case .die: return "\(n) 颗骰子"
        case .stop:
            let head = switch look { case .stardust: "走过 \(n) 站"; case .paper: "\(n) 枚邮票"; case .survival: "\(n) 块站牌"; case .cyber: "\(n) 张车票" }
            return head + (kilometres.map { String(format: "\u{2002}%.1f 公里", $0 * Double(n) / Double(max(1, stops))) } ?? "")
        }
    }
    /// 走过几站：做完的那几站。一站都没标做完，就当全走过了，和 book.js 的 words 一样。
    static func walked(_ done: [Bool]) -> Int { let n = done.filter { $0 }.count; return n > 0 ? n : done.count }
    /// 页上那一行。没给走过几站就当全走过了；一站都没有就不写。
    static func stations(walked: Int?, of total: Int) -> String? {
        total > 0 ? "第 \(min(total, max(0, walked ?? total))) 站 / 共 \(total) 站" : nil
    }
}
