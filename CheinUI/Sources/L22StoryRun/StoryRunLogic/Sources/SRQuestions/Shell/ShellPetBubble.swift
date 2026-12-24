import Foundation

/// 宠物在题里说话的气泡长什么样、贴在哪（proto/run/site/pet.css:7、run.css:208 和各题的 pet.css）。
/// 从宠物那张 150 × 159 的图的右下角量，跟着宠物一起缩放。网页的盒子比图往右多出 26，已经减掉。
public struct QZPetBubble: Equatable, Sendable {
    /// 哪个角是尖的。
    public enum Tip: Equatable, Sendable { case bottomRight, bottomLeft }
    /// 气泡的右边在图的右边往左多少。有 `left` 就看 `left`：气泡的左边在图的右边往右多少。
    public var right = 92.0, left: Double?, bottom = 66.0
    /// 最宽，连里面的空；nil 是一行到底。
    public var width: Double? = 190
    public var type = QZShellType(size: 15, leading: 1.4)
    public var padX = 15.0, padY = 11.0
    public var round = 18.0, sharp = 5.0, tip = Tip.bottomRight
    /// 宠物缩得太小时，气泡自己放大回来。
    public var grow = 1.0

    /// 字最宽多少。
    public var room: Double? { width.map { $0 - padX * 2 } }

    /// 宠物缩小了气泡也跟着小：字在屏幕上不到 13 就再放大这么多倍。`scale` 是系统字号放大了多少。
    public func lift(spot: QZPetSpot, scale: Double) -> Double { max(1, 13 / max(0.1, type.size * scale * spot.scale * grow)) }
    /// 字最宽能到多少，另一头离屏幕边至少 14。和 `room` 一样，按图自己的点算。
    public func widest(spot: QZPetSpot, screen: Double) -> Double {
        let free = left.map { spot.edge - $0 * spot.scale } ?? screen - spot.edge - right * spot.scale
        return (free - 14) / max(0.1, spot.scale * grow) - padX * 2
    }

    static func wrong(_ kind: QZKind, isDot: Bool, spot: QZPetSpot) -> QZPetBubble {
        var b = QZPetBubble()
        switch kind {
        case .spell:
            b.right = 106; b.bottom = 44; b.width = 210; b.grow = 1 / spot.scale
        case .order:
            b.left = 6; b.bottom = 55; b.width = 149; b.tip = .bottomLeft
        case .match where spot.scale < 0.6:
            b.right = 98; b.bottom = 50; b.width = nil; b.type = QZShellType(size: 23, leading: 1.2)
            b.padX = 20; b.padY = 8; b.round = 22; b.sharp = 6
        case .match:
            b.bottom = 54; b.width = nil; b.padX = 14; b.padY = 8
        case .sorting:
            b.bottom = 60; b.width = 236
        case .choice where isDot:
            b.right = 72; b.bottom = 61; b.width = 86; b.type = QZShellType(size: 14, leading: 1.35)
            b.padX = 8; b.padY = 6; b.round = 14; b.sharp = 4
        case .choice:
            b.bottom = 61; b.padX = 14; b.padY = 7
        case .image:
            // 宠物往下藏多少，气泡就往上抬多少，在屏幕上不动
            b.right = 106; b.bottom = spot.sink + 4; b.width = nil; b.type = QZShellType(size: 19, leading: 1.4)
            b.padX = 14; b.padY = 6; b.round = 16; b.sharp = 4
        case .story: break
        }
        return b
    }

    /// 答对。`low`：回应太长，它站到「继续」右边，话在它头顶、按钮上面，这是气泡下沿离屏幕底边多远。
    static func right(low: Double?, spot: QZPetSpot, width: Double) -> QZPetBubble {
        var b = QZPetBubble()
        guard let low else { return b }
        b.right = 22 / spot.scale - 26; b.bottom = (low - spot.bottom) / spot.scale; b.width = width; b.grow = 1 / spot.scale
        b.padX = 13; b.padY = 6; b.round = 15; b.sharp = 4
        return b
    }
    /// 右边留 35，左边留 28；再宽的屏也不超过 327。
    static func lowWidth(_ layout: QZShellLayout) -> Double { min(327, layout.width - 63) }
    /// 站在「继续」右边时气泡放多高：最好让开它举起来的手（离底 120），回应太近就往下让，最低也比按钮高 8（离底 104）。
    /// 一行放不下就折，最多四行；还碰到回应就是 nil，不说。
    static func above(_ line: String, base: Double, replyBottom: Double?, layout: QZShellLayout, scale: Double) -> Double? {
        let k = min(1.3, max(1, scale)), size = 15 * k
        let rows = QZText.wrap(line, lowWidth(layout) - 26, { $0.reduce(0.0) { $0 + ($1.isASCII ? 0.55 : 1.0) * size } }).count
        guard rows > 0, rows < 5 else { return nil }
        let height = Double(rows) * 21 * k + 12, most = layout.height - (replyBottom ?? 0) - 4 - height
        return most < base + 104 ? nil : min(base + 120, most)
    }
}

public extension QZPetVisit {
    /// 它现在这句话的气泡。站的地方改了，跟着变。
    var bubble: QZPetBubble {
        switch entrance {
        case .fromRight: .right(low: bubbleBottom, spot: spot, width: bubbleWidth)
        case .fromBelow: .wrong(kind, isDot: isDot, spot: spot)
        }
    }
}
