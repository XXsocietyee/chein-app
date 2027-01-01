import Foundation

/// 题面底下那句话有三四行时，题整块往下让，字和题不叠；让到底还放不下就缩一点。
/// 网页：连线临时让（kinds/match/kind.js:150 的 place），排序、分类开题时就按最长那句空好了（order/kind.js:88、:91，sorting/kind.js:161、:163）。
/// App 要等服务器回了才知道有几行，所以都改成临时让，空出来的一样多。
public struct QZShellYield: Equatable, Sendable {
    /// 往下挪多少，绕这一块的上沿缩多少。
    public var y: Double, scale: Double
    public init(y: Double = 0, scale: Double = 1) { self.y = y; self.scale = scale }

    /// 题这一块没让之前在哪：上沿、下沿、最下面一行字的底边，和字下面要空多少。
    public struct Box: Equatable, Sendable {
        public var top: Double, bottom: Double, lowest: Double, gap: Double
        /// 两行以内本来就空着地方，不用让。连线、排序没空这么多，几行都要算。
        public var hasRoomForTwo: Bool
        public init(top: Double, bottom: Double, lowest: Double, gap: Double, hasRoomForTwo: Bool = true) {
            self.top = top; self.bottom = bottom; self.lowest = lowest; self.gap = gap; self.hasRoomForTwo = hasRoomForTwo
        }
    }

    /// - asked: 题面底边。message: 那句话多高，没有就是 0。
    /// 最低到屏幕底上面 18 点，最小缩到七成，和连线一样。
    public static func target(_ box: Box, asked: Double, message: Double, screen: Double) -> QZShellYield {
        guard message > 0, !box.hasRoomForTwo || message > QZShellLayout.messageHeight + 0.5 else { return QZShellYield() }
        let y = max(0, asked + QZShellLayout.messageGap + message + box.gap - box.top)
        guard y > 0.5 else { return QZShellYield() }
        let tall = box.bottom - box.top, room = screen - 18 - box.top - y
        return QZShellYield(y: y, scale: tall > room ? max(0.7, room / max(1, tall)) : 1)
    }
    /// 原来在 `y` 的，现在在哪。
    public func place(_ y: Double, in box: Box) -> Double { box.top + self.y + (y - box.top) * scale }

    /// 现在能不能动：手还按着就不动（nil），等抬起来。往回收先等一小会儿：答错以后再碰，那句话马上就没了，可手才刚按下去。
    public static func wait(from now: QZShellYield, to goal: QZShellYield, isHeld: Bool) -> Double? {
        isHeld || now == goal ? nil : goal.y < now.y ? 0.2 : 0
    }
    /// 网页每一帧走剩下的五分之一，约 0.3 秒走完。
    public static let seconds = 0.3
}

// 各题排好的版 → 这一块在哪。`gap` 照网页各题空的那一截。
public extension QZShellYield.Box {
    /// 答错以后缝裂开，最下面那条往下掉（`sag`）。
    init(_ l: QZOrderLayout, sag: Double) {
        let foot = l.top + l.height + sag
        self.init(top: l.top, bottom: foot, lowest: foot, gap: 22, hasRoomForTwo: false)
    }
    init(_ l: QZSortingLayout) { self.init(top: l.top, bottom: l.bottom, lowest: l.rows.last?.bottom ?? l.bottom, gap: 8) }
    init(_ l: QZImageLayout) {
        let boxes = l.photos.map(\.bounds), foot = boxes.map { $0.y + $0.height }.max() ?? l.bottom
        self.init(top: boxes.map(\.y).min() ?? l.top, bottom: foot, lowest: foot, gap: 8)
    }
    init(_ l: QZSpellLayout) {
        let foot = l.tiles.map { $0.y + $0.height }.max() ?? l.sheet.y + l.sheet.height
        self.init(top: l.sheet.y, bottom: foot, lowest: foot, gap: 8)
    }
    /// 连线自己会为答错的话让，最多按两行算；提示那句它不知道。`own` 是它自己让了多少。
    init(_ l: QZMatchLayout, own: QZMatchYield) {
        let rows = max(l.leftCells.count, l.rightCells.count), top = l.top + own.y
        let last = max(l.rightCells.last?.lines.count ?? 0, l.leftCells.count == rows ? l.leftCells.last?.lines.count ?? 0 : 0)
        self.init(top: top, bottom: top + Double(rows) * l.row * own.scale,
                  lowest: top + ((Double(rows) - 0.5) * l.row + Double(last) * l.lineHeight / 2) * own.scale, gap: 20, hasRoomForTwo: false)
    }
}
