import Foundation
import SRCore
import SRSkins

/// 四种材料的颜色，全从主题调出来（kind.js 的 colors()）。
public struct QZSortingInk: Equatable, Sendable {
    /// 底、字、点缀（漆、管子左边）、管子右边、撕开以后洇的颜色。
    public var sheet: RGBA, text: RGBA, warm: RGBA, cool: RGBA, wash: RGBA
    /// 洇的颜色再亮多少倍。
    public var boost: Double
    public init(_ skin: Skin) {
        let bg = skin.ground, light = skin.isLight
        text = skin.deep; warm = skin.gold; cool = skin.gold; wash = skin.gold; boost = 1
        switch skin.look {
        case .paper:
            sheet = light ? bg.mixed(RGBA(0xfffdf4), 0.62) : bg.mixed(RGBA(0xffffff), 0.11)
            wash = RGBA(light ? 0xb9cad3 : 0xffd08a); boost = light ? 1 : 1.62
        case .survival:
            sheet = light ? bg.mixed(skin.ink, 0.2) : bg.mixed(RGBA(0x2b3238), 0.6).mixed(RGBA(0xa9b0ae), 0.3)
            warm = RGBA(light ? 0xc8912c : 0xf0b950)
        case .cyber:
            sheet = RGBA(0x171a26).mixed(light ? RGBA(0x343847) : bg, 0.35)
            text = RGBA(0xffffff); warm = Self.tube(skin.palette); cool = RGBA(0x35b6ff)
        case .stardust:
            sheet = RGBA(0xf4f2ec); text = RGBA(0x111111)
        }
    }
    /// 分类左边那根灯管，网页给它单独配了一套，比别的题偏玫红。
    static func tube(_ palette: Palette) -> RGBA {
        switch palette {
        case .standard: RGBA(0xff3f6c)
        case .white: RGBA(0xff4f5e)
        case .blue: RGBA(0xff4f8b)
        case .red: RGBA(0xff7a2f)
        case .yellow: RGBA(0xff4d6d)
        }
    }
}

public extension QZContext {
    /// 题面和纸之间留两行回应、提示的地方（kind.js 的 room()，两行 21.75 高），纸从它下面起。
    var sortingDesk: QZContext { var c = self; c.top += 43.5; return c }
}

/// 起笔的那个点多大（kind.js:131）。
public enum QZSortingDot {
    public static func goal(_ stage: QZSortingBoard.Stage, isDragging: Bool) -> Double { stage == .draw || stage == .back ? (isDragging ? 6 : 8) : 0 }
    public static func pulse(_ time: Double) -> Double { 7.5 + 1.6 * sin(time * 3.4) }
}

public enum QZSortingPet {
    public static let cue = QZPetCue(right: ["我就说能分开。", "一拉就开，痛快！", "哇，好利索。"], rightAfterMiss: ["这回松手了。", "你看，拉开了吧。"],
                                     wrong: ["我也拽不动……", "嘿哟！还粘着呢。", "咦，拉不开。"], waitRight: 1.5, waitWrong: 1.75)
    /// 题下面有空就多探一点，没空只露个头。`bottom` 是纸的下沿，`screen` 是屏幕多高。
    public static func spot(bottom: Double, screen: Double) -> QZPetSpot { QZPetSpot(right: 4, bottom: min(40, max(0, screen - 50 - bottom)).rounded()) }
}

/// 减弱动态时的示范：从起笔处分两股，绕过第一句的左边和右边。
public enum QZSortingGuide {
    public static func branches(_ l: QZSortingLayout) -> [[(x: Double, y: Double)]] {
        guard let r = l.rows.first else { return [] }
        let gap = min(62, (l.right - l.left) / 2 - 17 - r.width / 2), reach = r.width / 2 - gap + 13
        return [-1.0, 1.0].map { side -> [(x: Double, y: Double)] in
            let edge = l.middle + side * reach, x = ((side < 0 ? l.left : l.right) + edge) / 2 - side * 8
            return [(l.middle, l.start - 8), (x, r.top - 5), (x, r.bottom + 5)]
        }
    }
}

/// 旁白念的话。只说玩家怎么分的、服务器说了什么。
public enum QZSortingVoice {
    public static let pull = "分开", waiting = "在等结果", unsent = "没送到，线还在", idle = "还没分"
    public static func side(_ side: Int, bins: [QZItem], round: Int) -> String {
        guard side != 0, bins.indices.contains(round) else { return idle }
        return side > 0 ? bins[round].text : others(bins, round)
    }
    public static func others(_ bins: [QZItem], _ round: Int) -> String { bins.dropFirst(round + 1).map(\.text).joined(separator: "、") }
    public static func task(_ bins: [QZItem], _ round: Int) -> String {
        guard bins.indices.contains(round) else { return "" }
        return round + 1 < bins.count ? "左边 \(bins[round].text)，右边 \(others(bins, round))" : "左边 \(bins[round].text)"
    }
    public static func progress(_ round: Int, _ count: Int) -> String { count > 2 ? "第 \(round + 1) 次，共 \(max(count - 1, round + 1)) 次" : "" }
    /// 外壳念完「不对。」以后补一句拽住的是哪句。服务器没说就不念。
    public static func wrong(_ text: String?) -> String { text.map { "拽住的是：\($0)" } ?? "" }
}
