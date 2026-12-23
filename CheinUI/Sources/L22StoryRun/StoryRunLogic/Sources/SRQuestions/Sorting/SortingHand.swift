import Foundation

/// 手指的消息怎么交给 `QZSortingBoard`。抬起的消息会丢（两半拉开、换下一轮、被系统打断），丢了也要能接着画：
/// 起点变了就是新的一笔，上一笔当场收掉；按下去的时候还在演，演完手还在动就从那里接上。
public struct QZSortingHand: Sendable {
    public private(set) var isDown = false
    /// 第几笔。晚到的「抬起」带着它，对不上就不理，免得把刚起头的下一笔掐掉。
    public private(set) var stroke = 0
    private var start = (x: 0.0, y: 0.0), isTaken = false
    public init() {}

    /// `isOpen`：外壳这会儿让不让动。返回 true：这一笔从现在起算数（玩家动了手）。
    public mutating func touch(from: (x: Double, y: Double), now: (x: Double, y: Double), isOpen: Bool, board: inout QZSortingBoard) -> Bool {
        if isDown, from.x != start.x || from.y != start.y { lift(cancelled: true, board: &board) }
        let isFirst = !isDown
        if isFirst { isDown = true; start = from; isTaken = false; stroke += 1 }
        var began = false
        if !isTaken, isOpen, board.isOpen {
            isTaken = true; began = true
            let at = isFirst ? from : now
            board.down(x: at.x, y: at.y)
        }
        if isTaken { board.move(x: now.x, y: now.y) }
        return began
    }

    /// `stroke` 给了就只收那一笔。
    public mutating func lift(cancelled: Bool = false, stroke only: Int? = nil, board: inout QZSortingBoard) {
        guard isDown, only == nil || only == stroke else { return }
        isDown = false
        if isTaken { board.up(cancelled: cancelled) }
    }
}

/// 一帧隔了多久，就往前走多久：隔得久的拆成几小步，每步不超过 0.05 秒。原型的示范按真的钟走（kind.js 的 demo()）。
public enum QZSortingPace {
    /// 切到后台再回来，不补那一大段。
    public static let longest = 0.5
    public static func slices(_ elapsed: Double) -> [Double] {
        let all = min(longest, max(0.001, elapsed)), n = max(1, Int((all / 0.05 - 1e-9).rounded(.up)))
        return Array(repeating: all / Double(n), count: n)
    }
}
