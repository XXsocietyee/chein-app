import Foundation
import SRCore

/// 选字的排版：上面一块匾，下面一盘字块。照 kinds/spell/kind.js 的 build、open。单位是点。
public struct QZSpellLayout: Equatable, Sendable {
    /// 匾上的一格：`index` 是服务器的格号，`isGap` 是缺口。隔断不占格。
    public struct Cell: Equatable, Sendable { public var index: Int, isGap: Bool, frame: QZRect, stub: QZStub? }
    /// 画面从哪到哪；匾、衬纸（纸本、星尘比匾大一圈）。
    public var canvas: QZRect, board: QZRect, sheet: QZRect, cells: [Cell]
    /// 字块，按候选字的次序。
    public var tiles: [QZRect]

    public init(slots: [QZSlot], pool: [String], rightToLeft: Bool = false, context: QZContext) {
        let shown = slots.filter { $0.kind != .separator }, n = max(1, shown.count), W = context.width
        // 字块盘贴着底：4 个以下一排，再多分几排。
        let p = max(1, pool.count), across = p <= 4 ? p : p <= 8 ? 4 : p <= 10 ? 5 : 6, down = (p + across - 1) / across
        let tile = min(across == 4 ? 66 : across == 5 ? 58 : 48, (W - 24 - Double(across - 1) * 10) / Double(across))
        let trayW = Double(across) * tile + Double(across - 1) * 10, trayH = Double(down) * tile + Double(down - 1) * 10
        let trayX = (W - trayW) / 2, trayY = context.bottom - trayH
        tiles = (0..<pool.count).map { QZRect(x: trayX + Double($0 % across) * (tile + 10), y: trayY + Double($0 / across) * (tile + 10), width: tile, height: tile) }
        // 匾：五个字以内一行，再多分两行。
        let top = context.top + 46, H = max(80, trayY - 12 - top), co = n <= 5 ? n : (n + 1) / 2, ro = (n + co - 1) / co
        let framed = context.look == .paper || context.look == .stardust
        // 灯牌：手要从第一个字左边起笔，左右各让出 `reach`，不碰系统从左边划回去的那一条
        let isLamp = context.isDice && context.look == .cyber, aside: Double = isLamp ? Self.reach * 2 : framed ? 86 : 64
        let wide = (min(168, (W - aside) / Double(co))).rounded(.down), room = (H - 84) / Double(ro)
        // 整块匾都是英文数字：格子高 1.75 倍（kind.js 的 tall）
        let latin = Self.isLatin(shown, pool), high = max(20, min(190, latin ? wide * 1.75 : 190, room).rounded(.down)), cell = max(20, latin ? wide : min(wide, high)), line = latin ? high : cell
        let bw = Double(co) * cell + 36, bh = Double(ro) * line + 26, bx = ((W - bw) / 2).rounded(), by = (top + (H - bh) / 2).rounded(), roomY = by - top
        canvas = QZRect(x: 0, y: top, width: W, height: H); board = QZRect(x: bx, y: by, width: bw, height: bh)
        switch context.look {
        case .paper: let e = max(0, min(64, roomY - 8)); sheet = QZRect(x: 15, y: by - e, width: W - 30, height: bh + e * 2)
        case .stardust: let e = max(0, min(40, roomY - 10)), s = max(0, min(24, bx - 6)); sheet = QZRect(x: bx - s, y: by - e, width: bw + s * 2, height: bh + e * 2)
        default: sheet = board
        }
        cells = shown.enumerated().map { i, slot in
            let k = i % co, r = i / co
            return Cell(index: slot.index, isGap: slot.isFillable, frame: QZRect(x: bx + 18 + Double(rightToLeft ? co - 1 - k : k) * cell, y: by + 13 + Double(r) * line, width: cell, height: line), stub: slot.isFillable ? slot.stub : nil)
        }
    }
    /// 灯牌第一个字离屏边多远：系统返回占 20 点，题里自己认的左边缘是 24，再留 20 点起笔。
    public static let reach = 44.0
    /// 缺的字手机不知道，看写着的字和候选字是不是全是英文数字。
    static func isLatin(_ shown: [QZSlot], _ pool: [String]) -> Bool {
        let all = (shown.map(\.char) + pool).joined().unicodeScalars
        return !all.isEmpty && all.allSatisfy { $0.value > 0x20 && $0.value < 0x7f }
    }
    public func cell(x: Double, y: Double) -> Int? { cells.firstIndex { let f = $0.frame; return x >= f.x && x < f.x + f.width && y >= f.y && y < f.y + f.height } }
}
