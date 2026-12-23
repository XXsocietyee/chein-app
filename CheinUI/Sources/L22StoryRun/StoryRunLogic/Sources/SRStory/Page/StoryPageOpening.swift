import Foundation

/// 一章打开的样子：章名和第一句先停在屏幕正中，写完了一起走到上面，别的才跟着出来（网页 openChapter 外面那一层）。
public enum StoryPageOpening {
    /// 走上去：1.25 秒。
    public static let rise = 1.25
    public static let riseCurve = (0.65, 0.0, 0.2, 1.0)
    /// 章名自己浮出来（没有上一章的名字可走时）：等 0.2 秒，从下面 10、糊 8 到位。
    public static let titleRise = 10.0, titleBlur = 8.0, titleSeconds = 1.1
    /// 其余的行从下面 14 上来。
    public static let restRise = 14.0, restSeconds = 0.9
    public static let softCurve = (0.2, 0.8, 0.2, 1.0)
    /// 顶栏、宠物这些再晚 0.45 秒；背景 1.1 秒亮起来。
    public static let barDelay = 0.45, barSeconds = 0.9, backdropSeconds = 1.1

    public static func wait(isLight: Bool) -> Double { isLight ? 0.26 : 0.2 }
    /// 从打开到走上去等多久：第一句写多久就等多久，最多 0.9 秒，再停 0.3 秒。
    public static func hold(isLight: Bool, writing: Double) -> Double { wait(isLight: isLight) + 0.3 + min(max(0, writing), 0.9) }
    /// 要往下挪多少，章名到第一句这一块才在屏幕正中。放不下就不挪。
    public static func lift(top: Double, bottom: Double, height: Double) -> Double { max(0, height / 2 - (top + bottom) / 2) }
    /// 第几样东西晚多久出来，从 0 数；第九样以后一起。
    public static func restDelay(_ index: Int) -> Double { 0.16 + Double(min(max(0, index), 8)) * 0.04 }
}

/// 纸本的折痕：每四段一道，横贯整页。
public enum StoryPageFold {
    public static let every = 4, height = 1.0, after = 30.0
    /// 这一行后面有没有折痕。`rows` 是一章从上到下的行。
    public static func rows(_ rows: [StoryPageRow]) -> Set<String> {
        var out: Set<String> = [], count = 0
        for row in rows {
            guard case .text(let words) = row.kind, !words.isEmpty else { continue }
            count += 1
            if count % every == 0 { out.insert(row.id) }
        }
        return out
    }
}

/// 纸本翻动时的弯：滑得越快，前面那条边卷得越明显，停下来慢慢平（网页 paperSheet）。
public struct StoryPaperCurl: Equatable, Sendable {
    public private(set) var bottom = 0.0, top = 0.0
    private var speed = 0.0, last: Double?, at = 0.0

    public init() {}

    public var lift: Double { max(bottom, top) * 0.9 }
    public var isFlat: Bool { max(bottom, top) < 0.004 }

    /// `offset` 是滚到哪，`now` 秒。每一帧问一次。
    public mutating func step(offset: Double, at now: Double) {
        guard let last else { self.last = offset; at = now; return }
        let ms = min(64, max(8, (now - at) * 1000))
        speed += ((offset - last) / ms - speed) * 0.3
        self.last = offset; at = now
        let amount = min(1, abs(speed) / 2.4), down = speed > 0.02 ? amount : 0, up = speed < -0.02 ? amount : 0
        bottom += (down - bottom) * (down > bottom ? 0.35 : 0.09)
        top += (up - top) * (up > top ? 0.35 : 0.09)
    }
}
