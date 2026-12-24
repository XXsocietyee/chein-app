import Foundation

/// 输赢大字：写什么、多大、放哪、什么颜色、停多久。只照服务器给的那一张写。放在骰子下面那块空地上：宠物、气泡在上半边，按钮等它退了才来。
/// 数照小程序 run-win/engine/word.js 和 run-duel/engine/beat.js 的 BIG，单位换成秒。
struct SRWinWord: Equatable, Sendable {
    var text: String, note: String, passed: Bool
    /// 念给旁白听的。
    var spoken: String { text.replacingOccurrences(of: "！", with: "") + (note.isEmpty ? "" : "，" + note) }

    /// 掷出 20 写「掷出 20」；落在幸运面上赢的，总数比门槛小，不写，免得看着像输。
    init(receipt: DGReceipt, need: Int) {
        passed = receipt.passed
        text = receipt.passed ? "你赢了！" : "你输了"
        note = receipt.critical ? "掷出 20" : receipt.passed && receipt.total < need ? "" : "\(receipt.total) 比 \(need)"
    }

    // MARK: 时刻

    /// 出来以后多久它开口；进来多久；停够多久；赢了点一下可以少停；退下去多久。
    static let talk = 0.42, enter = 0.34, rest = 1.2, fast = 0.6, leave = 0.2
    /// 从出来到让出地方，最少多久。
    static let least = enter + rest + leave

    /// 大字停够、退干净了才往下走：按钮、纸条、它的下一句都排在后面。shown、leaving 是出来、开始退的时刻。
    /// 返回还要等多久；0 是可以走了。hides 是现在就该叫它退。输了它正说着话，点了也让人读完。
    static func wait(now: Double, shown: Double, leaving: Double?, hurried: Bool, passed: Bool) -> (seconds: Double, hides: Bool) {
        if let leaving { return (max(0, leaving + leave - now), false) }
        let end = shown + enter + (hurried && passed ? fast : rest)
        return now >= end ? (leave, true) : (end - now, false)
    }

    // MARK: 位置

    struct Place: Equatable, Sendable { var y: Double, size: Double, height: Double }
    /// 主字、离底多远；矮屏另一组。小字多大，主字行高，两行隔多远，离骰子至少多远。
    static let size = 60.0, base = 44.0, lowSize = 46.0, lowBase = 26.0, low = 620.0, note = 22.0, line = 1.1, gap = 8.0, edge = 12.0

    /// 先定位置再定字号：骰子停得近、镜头又推近，剩下的地方小，字就跟着小。bottom 是屏幕底下系统占的那一条。
    static func place(tier: SRWinTier, die: (x: Double, y: Double, radius: Double), rival: (x: Double, y: Double, radius: Double)?, height: Double, bottom: Double) -> Place {
        // 镜头推得最近的那一刻，骰子底边到哪。
        let zoom = tier.zoom * (tier == .crit ? 1.03 : 1) + 0.03, foot = die.y + die.radius
        let eye = rival.map { tier == .lucky ? die.y : die.y * 0.45 + $0.y * 0.55 } ?? die.y
        let isLow = height < low, end = height - bottom - (isLow ? lowBase : base), top = max(foot, eye + (foot - eye) * zoom) + edge
        let size = max(32, min(isLow ? lowSize : Self.size, (end - top - gap - note) / line)).rounded(.down), tall = (size * line).rounded() + gap + note
        return Place(y: max(top, end - tall).rounded(), size: size, height: tall)
    }

    // MARK: 颜色

    /// 字是主题自己的墨色；星尘是银白，赢的外面有一圈绿光，输的暗一点、不发光。都不用红。
    /// 末世红、黄、蓝三种天色偏亮，浅字看不清，换成深的。
    struct Ink: Equatable, Sendable { var color: String, isDark: Bool, glows: Bool }
    static func ink(look: DGLook, palette: DGPalette, passed: Bool) -> Ink {
        let tone = SRGroundTone.make(look: look, palette: palette)
        if look == .survival, let deep = [DGPalette.red: "#383433", .yellow: "#1d1b18", .blue: "#3d3e3b"][palette] { return Ink(color: deep, isDark: true, glows: false) }
        if look == .stardust, !tone.isLight { return Ink(color: passed ? "#eef8f2" : "#d3d6de", isDark: false, glows: passed) }
        return Ink(color: tone.ink, isDark: tone.isLight, glows: false)
    }

    // MARK: 动

    /// 第 t 秒主字、小字各是什么样：赢的放大到位，输的落下来，都一次停住，不过头；小字晚一点从下面上来。
    static func pose(at t: Double, passed: Bool) -> (word: (opacity: Double, scale: Double, y: Double), note: (opacity: Double, y: Double)) {
        func ease(_ u: Double) -> Double { SRDuelLead.curve(u, 0.2, 0.8, 0.3, 1) }
        let u = min(1, max(0, t / enter)), a = ease(u / (passed ? 0.4 : 0.6)), b = ease((t - 0.42 * 0.28) / (0.42 * 0.72))
        return ((a, passed ? 0.6 + 0.4 * ease(u) : 1, passed ? 0 : -22 * (1 - ease(u))), (b, 10 * (1 - b)))
    }
}

extension SRWinTier {
    /// 镜头凑到几倍。
    var zoom: Double { switch self { case .edge: 1.17; case .win: 1.08; case .big: 1; case .crit: 1.24; case .lucky: 1.2; case .near: 1.13; case .far: 1.02 } }
}
