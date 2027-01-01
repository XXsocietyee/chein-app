import Foundation

/// 故事里的字现在藏哪些。进题先全藏，往回收的时候别的字先回来，变成题的那几句等字归位再回来。
public enum QZStoryVeil: Equatable, Sendable { case none, words, all }

/// 没做完按返回：进来那一段倒着放，字从题里收回故事的原处。
public enum QZReturn {
    public static let seconds: Double = 0.6
    /// 题自己先退这么久；题面、提示退得一样快。
    public static let bodyFade: Double = 0.18
    public static let titleFade: Double = 0.22
    /// 别的正文从这时开始回来，字归位时刚好全在。
    public static let storyAt: Double = 0.3

    /// 收了 `t` 秒，相当于进来时的第几秒。两头慢，中间快。
    public static func moment(_ t: Double, _ kind: QZKind) -> Double {
        QZEnter.times(kind).done * (1 - QZEase.inOut(t / seconds))
    }

    /// 画哪一帧。进来的头一帧有几种题是淡的、带着线、头一个字已经抬起来，收到最后要和正文一模一样，所以末尾补实、归位、线退掉。
    public static func frame(_ enter: QZEnter, at t: Double, _ gait: (Double) -> Double = { $0 }) -> QZEnterFrame {
        var f = enter.frame(at: max(0, gait(moment(t, enter.kind))))
        f.stage = t >= seconds ? .done : .moving
        let whole = QZEase.part(t, 0.72 * seconds, 0.96 * seconds)
        for i in f.glyphs.indices {
            let g = enter.glyphs[f.glyphs[i].index]
            f.glyphs[i].alpha = max(f.glyphs[i].alpha, whole * g.alpha)
            f.glyphs[i].x = QZEase.mix(f.glyphs[i].x, g.x + g.width / 2, whole)
            f.glyphs[i].y = QZEase.mix(f.glyphs[i].y, g.y - g.size * 0.36, whole)
        }
        for i in f.strokes.indices { f.strokes[i].alpha *= 1 - whole }
        for i in f.bars.indices { f.bars[i].alpha *= 1 - whole }
        f.hole?.alpha *= 1 - whole
        f.lens?.alpha *= 1 - whole
        return f
    }
}

public extension QZShellLayout {
    /// 飞回故事时缩到多宽：正文行首外面那颗记号那么宽。
    static let markWidth: Double = 12
    /// 整件成品缩进那颗记号，两边的正中对正中。
    static func landing(item: QZRect, on mark: QZRect) -> Reading {
        let k = markWidth / max(1, item.width)
        return Reading(x: mark.x + mark.width / 2 - item.width * k / 2, y: mark.y + mark.height / 2 - item.height * k / 2, scale: k, replyTop: 0)
    }
}
