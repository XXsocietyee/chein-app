import Foundation
import SRCore

/// 卡的转动：跟手、松手有惯性、停在正面或背面。数值照 base.html `finale` 的弹簧。角度用度。
public struct StoryCardSpin: Equatable, Sendable {
    public private(set) var angle: Double, speed = 0.0, target = 0.0, tilt = 0.0
    public private(set) var dragging = false
    /// 手指或手机倾斜的位置，0...1，中间 0.5；反光跟着它走。
    public private(set) var lightX = 0.5, lightY = 0.5
    private var leanX = 0.0, leanY = 0.0
    private var moved = 0.0, lastX = 0.0, lastTime = 0.0

    public enum Release: Equatable, Sendable { case none, flipped, settled }

    /// 进场时先转一圈半再停在正面；减弱动态直接是正面。
    public init(entering: Bool = false) { angle = entering ? -540 : 0 }

    public static func isBack(_ angle: Double) -> Bool { cos(angle * .pi / 180) < 0 }
    /// 停下来以后朝上的是不是背面；旁白按它念。
    public var restsOnBack: Bool { Self.isBack(target) }
    public func resting(lean: Double = 0) -> Bool {
        !dragging && abs(angle - target) < 0.05 && abs(speed) < 0.5 && lean == 0 && abs(tilt - tiltGoal) < 0.03
    }
    private var tiltGoal: Double { ((dragging ? lightY : 0.5 + leanY * 0.5) - 0.5) * -14 }

    public mutating func touch(x: Double, at time: Double) {
        dragging = true; moved = 0; lastX = x; lastTime = time; speed = 0
    }

    /// `x` 是卡面上的点（已除以缩放），`fx` `fy` 是手指在卡上的比例。`still` = 减弱动态：只记走了多远，不转。
    public mutating func drag(x: Double, at time: Double, fx: Double, fy: Double, still: Bool) {
        guard dragging else { return }
        let dx = x - lastX
        moved += abs(dx)
        if !still {
            angle += dx * 0.6
            if dx != 0 { speed = dx * 0.6 / max(0.008, time - lastTime) }
            lightX = min(1, max(0, fx)); lightY = min(1, max(0, fy))
        }
        if dx != 0 { lastTime = time }
        lastX = x
    }

    /// 几乎没动是点一下：翻面。动过就按惯性停到最近的一面。
    public mutating func release(at time: Double, still: Bool) -> Release {
        guard dragging else { return .none }
        dragging = false
        if moved < 6 { flip(still: still); return .flipped }
        if still { return .none }
        if time - lastTime > 0.1 { speed = 0 }
        let was = restsOnBack
        target = ((angle + speed * 0.35) / 180 + 0.5).rounded(.down) * 180
        return was == restsOnBack ? .settled : .flipped
    }
    /// 系统把手势拿走了：回到原来那一面。
    public mutating func cancel() { dragging = false; speed = 0 }

    public mutating func flip(still: Bool) {
        target += 180
        if still { angle = target; speed = 0 }
    }
    public mutating func lean(x: Double, y: Double) { leanX = min(1, max(-1, x)); leanY = min(1, max(-1, y)) }

    /// 走一帧。`hint` 是示范时让卡歪过去的角度。
    public mutating func step(_ seconds: Double, hint: Double = 0) {
        let dt = min(0.032, max(0, seconds))
        guard dt > 0 else { return }
        if !dragging {
            let n = max(1, Int((dt * 240).rounded(.up))), h = dt / Double(n)
            for _ in 0..<n {
                speed += (-90 * (angle - target - hint) - 13 * speed) * h
                angle += speed * h
            }
            lightX = 0.5 + leanX * 0.5; lightY = 0.5 + leanY * 0.5
            if hint == 0, abs(angle - target) < 0.05, abs(speed) < 0.5 { angle = target; speed = 0 }
        }
        tilt += (tiltGoal - tilt) * (1 - pow(0.9, dt * 60))
    }
}

/// 示范：卡停稳后自己歪一下露出背面，五秒没人碰再来一次；碰过就再也不演。时间由外面一帧帧喂，停喂就是暂停。
public struct StoryCardHint: Equatable, Sendable {
    public static let first = 0.6, again = 5.0, length = 1.0, reach = -34.0, times = 2
    public private(set) var played = 0, over: Bool
    private var clock = 0.0

    public init(still: Bool = false) { over = still }
    private var wait: Double { played == 0 ? Self.first : Self.again }
    public var playing: Bool { !over && clock >= wait }
    public mutating func touched() { over = true; clock = 0 }

    /// 返回这一刻要歪多少度；卡还在转（没停稳）时不计时。
    public mutating func tick(_ seconds: Double, settled: Bool) -> Double {
        guard !over, seconds > 0 else { return 0 }
        if !playing && !settled { return 0 }
        clock += min(0.25, seconds)
        guard clock >= wait else { return 0 }
        let p = (clock - wait) / Self.length
        if p >= 1 { played += 1; clock = 0; over = played >= Self.times; return 0 }
        return Self.reach * sin(.pi * p)
    }
}
