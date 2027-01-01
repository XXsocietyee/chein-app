#if canImport(UIKit)
import QuartzCore
import UIKit

/// 全场只用这一只钟。点一下就赶到下一个落点：什么都不跳过，只是快。
@MainActor final class SRDuelClock {
    private(set) var now = 0.0
    /// 减弱动态：会动的直接到头，停顿缩短，先后不变。
    var reduced = false
    private(set) var rushing = false
    /// 这会儿有大动作，外面说了算；没有就省着跑。
    var lively = false
    var onFrame: ((Double) -> Void)?

    private struct Wait { var at: Double, order: Int, run: () -> Void }
    private struct Tween { var id: Int, time: Double, length: Double, step: (Double) -> Void, done: () -> Void }
    private var waits: [Wait] = [], tweens: [Tween] = [], count = 0, link: CADisplayLink?, last: Double?

    var isBusy: Bool { !waits.isEmpty || !tweens.isEmpty }

    func start() {
        guard link == nil else { return }
        let link = CADisplayLink(target: Beat(self), selector: #selector(Beat.tick(_:)))
        link.preferredFrameRateRange = Self.fast
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    /// 离开这一场：等着的全部作废。
    func stop() {
        link?.invalidate()
        link = nil; last = nil; onFrame = nil
        waits.removeAll(); tweens.removeAll()
    }

    /// exact：时间表已经替减弱动态算过了，不再缩。
    func after(_ seconds: Double, exact: Bool = false, _ run: @escaping () -> Void) {
        count += 1
        let wait = rushing ? min(seconds, 0.04) : reduced && !exact ? min(seconds, 0.12) : seconds
        waits.append(Wait(at: now + wait, order: count, run: run))
    }

    func tween(_ seconds: Double, _ step: @escaping (Double) -> Void, done: @escaping () -> Void = {}) {
        if reduced || seconds <= 0 { step(1); done(); return }
        count += 1
        step(0)
        tweens.append(Tween(id: count, time: 0, length: seconds, step: step, done: done))
    }

    func hurry() {
        guard !rushing else { return }
        rushing = true
        let order = waits.indices.sorted { (waits[$0].at, waits[$0].order) < (waits[$1].at, waits[$1].order) }
        for (i, k) in order.enumerated() { waits[k].at = min(waits[k].at, now + 0.016 + Double(i) * 0.022) }
    }
    func calm() { rushing = false }

    fileprivate func frame(_ link: CADisplayLink) {
        // 切到后台回来只当过了一帧，不会一下子全演完。
        let dt = min(0.05, max(0, link.timestamp - (last ?? link.timestamp)))
        last = link.timestamp
        now += dt
        for id in tweens.map(\.id) {
            guard let i = tweens.firstIndex(where: { $0.id == id }) else { continue }
            tweens[i].time += dt * (rushing ? 5 : 1)
            let t = tweens[i], u = min(1, t.time / t.length)
            if u >= 1 { tweens.remove(at: i) }
            t.step(u)
            if u >= 1 { t.done() }
        }
        while let i = waits.indices.filter({ waits[$0].at <= now }).min(by: { (waits[$0].at, waits[$0].order) < (waits[$1].at, waits[$1].order) }) {
            waits.remove(at: i).run()
        }
        onFrame?(dt)
        let want = lively || !tweens.isEmpty ? Self.fast : Self.slow
        if self.link != nil, link.preferredFrameRateRange != want { link.preferredFrameRateRange = want }
    }

    private static let fast = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
    private static let slow = CAFrameRateRange(minimum: 24, maximum: 60, preferred: 30)

    /// CADisplayLink 会抓住目标不放，隔一层，免得谁也放不掉谁。
    private final class Beat: NSObject {
        weak var clock: SRDuelClock?
        init(_ clock: SRDuelClock) { self.clock = clock }
        @MainActor @objc func tick(_ link: CADisplayLink) { clock?.frame(link) }
    }
}
#endif
