import Foundation

/// 答题以后它多做的那一下，和站着的样子比：挪开多少点、压扁拉长、歪几度、换成哪一张。
struct SRPetFlourish: Equatable, Sendable {
    enum Kind: Equatable, Sendable {
        case none
        /// 一般的：连跳两下。
        case hops
        /// 选择题：像句子一样被压扁，再弹起来。
        case press
        /// 选图：原地转一圈，和玩家画圈的方向一样。
        case spin(clockwise: Bool)
        /// 连线：欢呼完，转过身去看一眼合好的那一张。
        case glance
        /// 分类答错：帮着拽两下，没拽动。
        case tug
    }
    var x = 0.0, y = 0.0, scaleX = 1.0, scaleY = 1.0, degrees = 0.0, clip: DGPetClip?, isFlipped = false

    static let turns: [DGPetClip] = [.walkf, .walk, .walks, .walkq, .walkb, .walkq, .walks, .walk, .walkf]
    static let turnEach = 0.105, turnAfter = 1.25, tugAfter = 0.42, tugFor = 0.9, pressFor = 0.62, glanceFor = 1.3

    /// 从欢呼、垂头那一刻算过了 t 秒。
    static func at(_ t: Double, _ kind: Kind, first: Bool) -> SRPetFlourish {
        switch kind {
        case .none: return SRPetFlourish()
        case .hops: return first ? squeeze(t) + squeeze(t - 0.62) : SRPetFlourish()
        case .press:
            guard first else { return SRPetFlourish() }
            let flat = SRPetFlourish(scaleX: 1.2, scaleY: 0.6)
            return keys(t / pressFor, [(0, SRPetFlourish()), (0.2, flat), (0.42, flat), (0.7, SRPetFlourish(y: 26, scaleX: 0.94, scaleY: 1.08)), (1, SRPetFlourish())]) + squeeze(t - 0.62)
        case .spin(let clockwise):
            let i = Int(((t - turnAfter) / turnEach).rounded(.down))
            guard first, turns.indices.contains(i) else { return SRPetFlourish() }
            // 图只有半圈，另外半圈翻过来用；在背对着的那一格翻，正脸不翻。
            return SRPetFlourish(clip: turns[i], isFlipped: i == 0 || i == turns.count - 1 ? false : clockwise ? i > 4 : i <= 4)
        case .glance:
            let from = first ? 2.7 : 1.8
            return t >= from && t < from + glanceFor ? SRPetFlourish(clip: .walkq) : SRPetFlourish()
        case .tug:
            let steps = [0.0, 9, 1, 11, -3, 0].enumerated().map { (Double($0.offset) / 5, SRPetFlourish(x: $0.element, degrees: $0.element * 0.5)) }
            return keys((t - tugAfter) / tugFor, steps)
        }
    }
    /// 演到几秒才算完。
    static func length(_ kind: Kind, first: Bool) -> Double {
        switch kind {
        case .none, .tug: 0
        case .hops, .press: 1.14
        case .spin: turnAfter + turnEach * Double(turns.count)
        case .glance: (first ? 2.7 : 1.8) + glanceFor
        }
    }
    /// 跳一下 0.52 秒：起跳前压扁，半空拉长，落地再压一下。多高由 Pose.hop 管。
    private static func squeeze(_ t: Double) -> SRPetFlourish {
        keys(t / 0.52, [(0, SRPetFlourish()), (0.16, SRPetFlourish(scaleX: 1.08, scaleY: 0.9)), (0.48, SRPetFlourish(scaleX: 0.95, scaleY: 1.06)), (0.82, SRPetFlourish(scaleX: 1.07, scaleY: 0.92)), (1, SRPetFlourish())])
    }
    private static func keys(_ u: Double, _ list: [(Double, SRPetFlourish)]) -> SRPetFlourish {
        guard u > 0, u < 1, let i = list.lastIndex(where: { $0.0 <= u }), i + 1 < list.count else { return SRPetFlourish() }
        let a = list[i], b = list[i + 1], k = (u - a.0) / (b.0 - a.0)
        func mix(_ p: KeyPath<SRPetFlourish, Double>) -> Double { a.1[keyPath: p] + (b.1[keyPath: p] - a.1[keyPath: p]) * k }
        return SRPetFlourish(x: mix(\.x), y: mix(\.y), scaleX: mix(\.scaleX), scaleY: mix(\.scaleY), degrees: mix(\.degrees))
    }
    static func + (a: SRPetFlourish, b: SRPetFlourish) -> SRPetFlourish {
        SRPetFlourish(x: a.x + b.x, y: a.y + b.y, scaleX: a.scaleX * b.scaleX, scaleY: a.scaleY * b.scaleY, degrees: a.degrees + b.degrees)
    }
}

/// 答错时从哪儿露头。每种题底下空出来的地方不一样，数照各题的 pet.js 和 pet.css。
struct SRPetVisitSpot: Equatable, Sendable {
    /// 离边多远（负的是伸出屏幕）、多大、露头时还藏着多少。
    var side = 4.0, bottom = 0.0, scale = 0.9, sink = 46.0
    /// 从左下角出来，气泡朝右。
    var isLeft = false
    /// 不从底下探，从右边滑进来，整个站着。
    var slidesIn = false
    var bubble = 190.0
    /// 放不下气泡：给提示时在左上角出一条。
    var hidesBubble = false

    static let standard = SRPetVisitSpot()
    static let bamboo = SRPetVisitSpot(bottom: -6), dot = SRPetVisitSpot(side: -22, bottom: -6, bubble: 86)
    /// spare：图底下空着多少点。空得多就多露一点，最多 50。
    static func image(spare: Double) -> SRPetVisitSpot { let more = min(50, max(0, (spare - 38) / 0.72)); return SRPetVisitSpot(side: 8, scale: 0.72, sink: (50 - more) * 0.72, bubble: 210) }
    /// spare：最下面一行离屏幕底多远，不够一颗头就缩小。
    static func match(spare: Double) -> SRPetVisitSpot { SRPetVisitSpot(scale: spare < 46 ? 0.54 : 0.9, bubble: 240) }
    static func order(spare: Double, reduced: Bool = false) -> SRPetVisitSpot {
        let tight = spare < 70
        return SRPetVisitSpot(side: -17, bottom: tight ? min(0, spare - (reduced ? 58 : 46)) : 0, isLeft: true, bubble: 149, hidesBubble: tight)
    }
    static func sorting(spare: Double) -> SRPetVisitSpot { SRPetVisitSpot(bottom: min(40, max(0, spare - 50)).rounded(), bubble: 236) }
    /// trailing、top：字块盘右边离屏幕右边多远、上沿离屏幕底多高。
    static func spell(trailing: Double, top: Double) -> SRPetVisitSpot { SRPetVisitSpot(side: trailing - 8, bottom: top - 1, scale: 0.44, sink: 0, slidesIn: true, bubble: 210) }
}
