import Foundation

/// 轮到你掷时那一句：摇一摇手机 / 往上划，掷出去。每帧看一眼轮没轮到你、骰子在不在手上，别处不用告诉它什么时候收。
/// 字和时间都照小程序 run-duel/engine/guide.js，单位换成秒。
struct SRDuelGuide: Equatable, Sendable {
    static let shake = "摇一摇手机", swipe = "往上划，掷出去", again = "再试一次"
    /// 开了这么久一个读数都没有，就换成往上划。
    static let mute = 2.5
    /// 开局那两行大字一直没说读完了，也不再等。
    static let late = 6.0
    /// 开局那两行出齐以后留多久，再让位给这一句；让位要多久。减弱动态时那两行算 brief 秒出齐。
    static let read = 1.2, yield = 0.2, brief = 0.9
    /// 轮到你以后多久示范；停多久再晃一次、晃一次多久、最多示范几次。
    static let first = 0.6, rest = 4.0, swing = 1.2, shows = 2
    /// 骰子跟着晃多宽（场景单位）、小手机歪几度、宠物看你一眼多久。
    static let sway = 0.45, tilt = 17.0, glance = 0.9
    /// 没掷成放回去，多久以后字再回来：手指放下的、摇了一半的。
    static let backFromHand = 0.7, backFromShake = 0.9

    /// 读得到动作吗；上一把没回来吗；开局那两行读完了吗。
    var canShake: Bool, isRetry = false, isOpen: Bool
    private(set) var isOn = false
    /// 示范晃到哪：-1 到 1，不在示范就是 0。
    private(set) var lean = 0.0
    private var quiet = 0.0, waited = 0.0, untilShow = 0.0, showing: Double?, shown = 0, isTouched = false

    init(canShake: Bool, isOpen: Bool) { self.canShake = canShake; self.isOpen = isOpen; untilShow = isOpen ? Self.first : 0 }

    var text: String { isRetry ? Self.again : canShake ? Self.shake : Self.swipe }

    /// 手碰上骰子了：开局那两行不等了，示范不再出；这一下没掷成，隔一会儿字再回来。
    mutating func touch(byShake: Bool) {
        isOpen = true; isTouched = true
        quiet = byShake ? Self.backFromShake : Self.backFromHand
    }

    /// 每帧一次。mine：轮到你掷，骰子也站稳了；held：骰子在手上。返回 true 是这一刻开始示范。
    mutating func step(_ dt: Double, mine: Bool, held: Bool, reduced: Bool = false) -> Bool {
        guard mine else { hide(); waited = 0; return false }
        waited += dt
        if waited > Self.late { isOpen = true }
        if !held, quiet > 0 { quiet -= dt }
        isOn = isOpen && !held && quiet <= 0
        guard isOn, canShake, !reduced, !isTouched else { showing = nil; lean = 0; return false }
        if let t = showing {
            let next = t + dt
            guard next < Self.swing else { showing = nil; lean = 0; untilShow = Self.rest; return false }
            showing = next; lean = Self.wave(next / Self.swing)
            return false
        }
        guard shown < Self.shows else { return false }
        untilShow -= dt
        guard untilShow <= 0 else { return false }
        shown += 1; showing = 0
        return true
    }

    mutating func hide() { isOn = false; showing = nil; lean = 0 }

    /// 一次示范里歪多少，p 从 0 到 1：来回三下，两头轻中间重。
    static func wave(_ p: Double) -> Double { sin(.pi * p) * sin(.pi * 6 * p) }

    /// 开局那两行大字从进来到读完要多久。
    static func reading(_ lines: [String], reduced: Bool) -> Double {
        let ends = lines.enumerated().map { SRDuelLead.delay(line: $0.offset, index: max(0, $0.element.count - 1)) + SRDuelLead.length }
        return (reduced ? brief : ends.max() ?? 0) + read
    }
}
