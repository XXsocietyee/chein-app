import Foundation
import SRCore

/// 罗盘上的小三角。度数从手机正前方起，顺时针。
public enum StoryCompass {
    /// 没有朝向时停在这里，网页一开始也是它。
    public static let rest = 0.0
    public static let seconds = 0.6
    public static let curve = (0.25, 0.1, 0.25, 1.0)

    /// 从现在的角度接着转到新的，走近的那边。结果可以小于 0 或大于 360，不会倒转一圈。
    public static func turn(from old: Double, to new: Double) -> Double {
        guard old.isFinite, new.isFinite else { return old.isFinite ? old : rest }
        var by = (new - old).truncatingRemainder(dividingBy: 360)
        if by > 180 { by -= 360 } else if by < -180 { by += 360 }
        return old + by
    }
}

/// 罗盘下面那一行。
public enum StoryHudLabel: Equatable, Sendable {
    case metres(Int), here, chapterDone, ending

    /// 这么近就算到了，和小程序的罗盘、宠物模式同一个数。
    public static let near = 50

    /// `hasStop`：这一章还有没做完的站。有站、不知道多远，就不写。
    public static func of(metres: Int?, hasStop: Bool, isEnding: Bool = false) -> StoryHudLabel? {
        if isEnding { return .ending }
        guard hasStop else { return .chapterDone }
        return metres.map { $0 > near ? .metres($0) : .here }
    }

    public func text(english: Bool) -> String {
        switch self {
        case .metres(let n): english ? "\(n) m" : "\(n) 米"
        case .here: english ? "Here" : "到了"
        case .chapterDone: english ? "All done" : "本章走完"
        case .ending: english ? "Ending" : "结局"
        }
    }

    public func spoken(english: Bool) -> String {
        switch self {
        case .metres(let n): english ? "\(n) metres to the next stop" : "离下一站 \(n) 米"
        case .here: english ? "You are at the next stop" : "下一站到了"
        case .chapterDone: english ? "This chapter is done" : "本章走完"
        case .ending: english ? "The ending" : "结局"
        }
    }
}

/// 「0/8」。总数不知道就没有。
public struct StoryHudProgress: Equatable, Sendable {
    public let done: Int, total: Int
    public init?(done: Int?, total: Int?) {
        guard let done, let total, total > 0 else { return nil }
        self.total = total; self.done = min(total, max(0, done))
    }
    public var text: String { "\(done)/\(total)" }
    public var share: Double { Double(done) / Double(total) }
    public func spoken(english: Bool) -> String { english ? "\(done) of \(total) stops done" : "走完 \(done) 站，共 \(total) 站" }
}

public enum StoryHudBag {
    /// 角上的件数：装着的东西、照片、线索。nil：这个主题没有背包，和菜单里那一行同一个条件。0 是有背包、没有东西，不写数。
    public static func count(_ read: StoryToolsRead) -> Int? {
        guard read.offers(.bag) else { return nil }
        let bag = StoryBagView(read)
        return bag.slots.filter { $0 != .empty }.count + bag.scraps.count
    }
}

/// 顶栏上那一行标题。
public enum StoryHudTitle {
    static let mark = "结局 · "
    public static func isEnding(_ chapter: String) -> Bool { chapter.hasPrefix(mark) }
    /// 「主题 · 章名」。
    public static func text(theme: String, chapter: String) -> String {
        let name = isEnding(chapter) ? String(chapter.dropFirst(mark.count)) : chapter
        return [theme, name].filter { !$0.isEmpty }.joined(separator: " · ")
    }
}

/// 宠物头像从静止的那张上裁哪一块。都是占一格的几成。
public struct StoryHudFace: Equatable, Sendable {
    public var x: Double, y: Double, width: Double
    /// 一格的高是宽的多少。
    public static let cell = 381.0 / 360

    /// 阿蓬是网页上量的。别的四只网页没有，按各自多高（`SRPetShape.tall`，从图里量的）同比例放：头顶上面留的、下巴下面露的都一样。
    public static func of(_ pet: Pet) -> StoryHudFace {
        let tall = switch pet { case .peng: 0.98; case .douya: 1.02; case .gudu: 0.76; case .mashu: 0.73; case .mian: 0.82 }
        let size = tall / 0.98, width = 0.4715 * size, head = 1 - (38 + 330 * tall) / 508
        return StoryHudFace(x: 0.5094 - width / 2, y: head - 0.0429 * size, width: width)
    }
}

/// 第二排的尺寸，网页 390 宽上量的。字跟系统字号长到 1.4 倍为止，按钮不变。
public struct StoryHudLayout: Equatable, Sendable {
    /// 这一排的上沿在返回钮上沿下面多少。
    public static let below = 47.0
    public static let compass = 46.0, disc = 42.0, icon = 20.0, gap = 8.0
    public static let labelGap = 5.0
    public static let pillPad = 10.0, pillLine = 3.0
    /// 红印在罗盘右边：左边、离这一排上沿、转过以后的下沿。
    public static let sealLeft = 76.0, sealTop = 46.0, sealBottom = 69.0
    static let label = 12.0, pill = 26.0, side = StoryBarLayout.side

    public var scale: Double
    public init(scale: Double) { self.scale = StoryBarLayout(scale: scale).scale }

    public var labelSize: Double { Self.label * scale }
    public var pillHeight: Double { Self.pill * max(1, scale) }

    /// 宽按宽的一头估：汉字一个字宽，数字和字母 0.66。
    func width(_ text: String) -> Double {
        text.unicodeScalars.reduce(0) { $0 + ($1.value > 0x2E7F ? 1 : 0.66) + 0.04 } * labelSize
    }
    func navWidth(_ label: String?) -> Double { max(Self.compass, label.map(width) ?? 0) }
    func pillWidth(_ progress: StoryHudProgress?) -> Double { progress.map { width($0.text) + Self.pillPad * 2 } ?? 0 }

    /// 一行放不下时，进度挪到按钮下面。`buttons` 是右边有几个圆的，`isRadar` 是罗盘长成雷达的时候。
    public func stacks(width: Double, label: String?, progress: StoryHudProgress?, buttons: Int, isRadar: Bool = false) -> Bool {
        guard progress != nil else { return false }
        let round = Double(buttons) * (Self.disc + Self.gap)
        return max(navWidth(label), isRadar ? StoryRadarLayout.size : 0) + Self.gap + pillWidth(progress) + round > width - Self.side * 2
    }
    public func height(hasLabel: Bool, stacked: Bool = false) -> Double {
        max(Self.compass + (hasLabel ? Self.labelGap + labelSize : 0), stacked ? Self.disc + Self.gap + pillHeight : 0)
    }
    /// 字大了罗盘那一格变宽，红印跟着往右让。
    public func sealLeft(label: String?) -> Double { max(Self.sealLeft, Self.side + navWidth(label) + Self.gap) }
}
