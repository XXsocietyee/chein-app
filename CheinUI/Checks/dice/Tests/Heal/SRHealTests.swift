import XCTest
@testable import L22StoryRun

final class SRHealTests: XCTestCase {
    static let screens = [(375.0, 667.0), (390, 844), (402, 874), (440, 956)]
    enum Way: String, CaseIterable { case tilt, shake, finger, hands_off, on_table }

    private func input(_ way: Way, _ t: Double, _ dt: Double, _ phase: Double) -> SRHealInput {
        switch way {
        case .tilt: return .tilt(x: sin(t * 2.4 + phase) * 0.6, y: 0.5 + 0.5 * sin(t * 1.7 + phase * 2), shake: DGVec3(0, 0, 0))
        case .shake: let on = (t * 0.9 + phase).truncatingRemainder(dividingBy: 1) < 0.5; return .tilt(x: 0, y: 0.75, shake: on ? DGVec3(cos(t * 19 + phase) * 14, sin(t * 16) * 12, 0) : DGVec3(0, 0, 0))
        case .finger:
            func at(_ t: Double) -> (Double, Double) { (sin(t * 15 + phase) * 55, sin(t * 11 + phase * 3) * 45) }
            return .finger(dx: at(t + dt).0 - at(t).0, dy: at(t + dt).1 - at(t).1)
        case .hands_off: return .none
        case .on_table: return .tilt(x: 0, y: 0, shake: DGVec3(0, 0, 0))
        }
    }

    private func play(_ config: SRHealConfig, _ way: Way, seed: UInt64, fps: Double = 60, limit: Double = 240) -> (time: Double, world: SRHealWorld, events: [SRHealEvent]) {
        var world = SRHealWorld(config: config, seed: seed), t = 0.0, events: [SRHealEvent] = []
        let dt = 1 / fps, phase = Double(seed % 97) * 0.13
        while !world.finished, t < limit { events += world.step(dt, input: input(way, t, dt, phase)); t += dt }
        return (t, world, events)
    }

    /// 五种玩法 × 三种归零 × 四种屏，各 200 个种子：都能过，而且不拖。
    func testEveryWayFinishes() {
        for way in Way.allCases { for stats in [[DGStat.hp], [.stamina], [.hp, .stamina]] {
            var times = [Double](repeating: 0, count: 200)
            let lock = NSLock()
            DispatchQueue.concurrentPerform(iterations: 200) { i in
                let s = Self.screens[i % 4], r = play(.standard(stats, width: s.0, height: s.1), way, seed: UInt64(i + 1))
                lock.lock(); times[i] = r.world.finished ? r.time : .infinity; lock.unlock()
            }
            times.sort()
            print("恢复球 \(way.rawValue) \(stats.map(\.rawValue)) 中位 \(Int(times[100])) 秒，九成 \(Int(times[180].isFinite ? times[180] : -1)) 秒，最慢 \(times[199].isFinite ? Int(times[199]) : -1) 秒")
            XCTAssertTrue(times[199].isFinite, "\(way) \(stats) 有过不去的")
            XCTAssertLessThan(times[100], stats.count == 2 ? 40 : 25, "\(way) \(stats)")
            XCTAssertLessThan(times[180], stats.count == 2 ? 60 : 40, "\(way) \(stats)")
        } }
    }

    func testStaysInsideAndFinite() {
        for (i, s) in Self.screens.enumerated() {
            var world = SRHealWorld(config: .standard([.stamina], width: s.0, height: s.1), seed: UInt64(i)), r = DGRandom(seed: 4)
            for k in 0..<4000 {
                let wild = Double.random(in: -400...400, using: &r)
                let input: SRHealInput = switch k % 6 { case 0: .finger(dx: wild, dy: -wild); case 1: .tilt(x: wild, y: wild, shake: DGVec3(wild, wild, wild)); case 2: .poke(x: wild, y: wild); case 3: .tilt(x: .nan, y: .infinity, shake: DGVec3(.nan, 0, 0)); case 4: .poke(x: .nan, y: .nan); default: .none }
                _ = world.step(k % 50 == 0 ? 30 : k % 37 == 0 ? .nan : 1 / 60, input: input)
                let b = world.ball
                XCTAssertTrue([b.x, b.y, b.velocityX, b.velocityY, b.turn].allSatisfy(\.isFinite))
                XCTAssertTrue(b.x >= 0 && b.x <= s.0 && b.y >= 100 && b.y <= s.1, "\(b)")
                XCTAssertLessThanOrEqual(hypot(b.velocityX, b.velocityY), SRHealWorld.fastest * 1.6)
            }
        }
    }

    func testFrameRateDoesNotMatter() {
        for seed in 1...20 as ClosedRange<UInt64> {
            var a = SRHealWorld(config: .standard([.hp], width: 390, height: 844), seed: seed), b = a
            for _ in 0..<300 {   // 五秒，手机歪着不动
                let tilt = SRHealInput.tilt(x: 0.3, y: 0.7, shake: DGVec3(0, 0, 0))
                _ = a.step(1 / 60, input: tilt); _ = b.step(1 / 120, input: tilt); _ = b.step(1 / 120, input: tilt)
            }
            XCTAssertEqual(a.ball.x, b.ball.x, accuracy: 0.5); XCTAssertEqual(a.ball.y, b.ball.y, accuracy: 0.5)
            XCTAssertEqual(a.targets.map(\.hits), b.targets.map(\.hits))
        }
    }

    func testEventsAddUp() {
        for stats in [[DGStat.hp], [.stamina], [.hp, .stamina]] {
            let r = play(.standard(stats, width: 390, height: 844), .tilt, seed: 3)
            var world = r.world
            XCTAssertEqual(r.events.filter { $0 == .done }.count, 1)
            XCTAssertEqual(r.events.last, .done)
            let full: [Int] = r.events.compactMap { if case .filled(let i) = $0 { i } else { nil } }
            XCTAssertEqual(full.sorted(), Array(world.targets.indices), "每格只满一次")
            XCTAssertEqual(world.step(1, input: .none), [], "满了以后不再出事件")
        }
    }

    func testTargetsFit() {
        for s in Self.screens { for hp in 1...5 { for stamina in 1...5 { for stats in [[DGStat.hp], [.stamina], [.hp, .stamina]] {
            let world = SRHealWorld(config: .standard(stats, width: s.0, height: s.1, hp: hp, stamina: stamina), seed: 1), reach = world.size * 9
            XCTAssertEqual(world.targets.count, (stats.contains(.hp) ? hp : 0) + (stats.contains(.stamina) ? stamina : 0))
            for (i, a) in world.targets.enumerated() {
                XCTAssertTrue(a.x - reach > 16 && a.x + reach < s.0 - 16 && a.y - reach > SRHealWorld.top && a.y + reach < s.1 - 28, "\(s) \(stats) \(hp) \(stamina)")
                XCTAssertGreaterThan(hypot(a.x - world.pet.x, a.y - world.pet.y), reach + SRHealWorld.petRadius)
                for b in world.targets.dropFirst(i + 1) { XCTAssertGreaterThan(hypot(a.x - b.x, a.y - b.y), reach * 2 + 6, "\(s) \(stats) \(hp) \(stamina)") }
            }
        } } } }
    }

    func testSession() {
        var s = SRHealSession(stats: [.hp], healsHp: 2, healsStamina: 5)
        XCTAssertEqual(s.submit(), [.submit(what: "hp", seq: 2)])
        XCTAssertEqual(s.submit(), [], "不重复提交")
        XCTAssertEqual(s.failed(), [.refetchState])
        XCTAssertEqual(s.failed(), []); XCTAssertEqual(s.phase, .retry)
        XCTAssertEqual(s.submit(), [.submit(what: "hp", seq: 2)], "重试还是同一个 seq")
        _ = s.failed()
        XCTAssertEqual(s.stateFetched(stillZero: true), []); XCTAssertEqual(s.phase, .retry)
        _ = s.submit(); _ = s.failed()
        XCTAssertEqual(s.stateFetched(stillZero: false), [.close], "其实已经补上了，直接收场")
        XCTAssertEqual(s.accepted(), []); XCTAssertEqual(s.submit(), [])
        var both = SRHealSession(stats: [.hp, .stamina], healsHp: 1, healsStamina: 2)
        XCTAssertEqual(both.submit(), [.submit(what: "all", seq: 3)])
        XCTAssertEqual(both.accepted(), [.close])
    }

    /// 旁白的「帮我」：一直点它也能撞满，不用摇、不用拖。
    func testHelpFinishes() {
        for stats in [[DGStat.hp], [.stamina], [.hp, .stamina]] { for seed in 1...40 {
            var w = SRHealWorld(config: .standard(stats, width: 390, height: 844), seed: UInt64(seed)), left = w.hitsLeft, t = 0
            while !w.finished, t < 60 * 60 { if t % 90 == 0 { _ = w.help() }; _ = w.step(1 / 60, input: .none); XCTAssertLessThanOrEqual(w.hitsLeft, left); left = w.hitsLeft; t += 1 }
            XCTAssertTrue(w.finished, "\(stats) \(seed)"); XCTAssertEqual(w.hitsLeft, 0); XCTAssertEqual(w.help(), [])
        } }
    }
}
