import XCTest
import SRCore
@testable import SRStory

final class TextImageRevealTests: XCTestCase {
    /// 滚到底：图停在屏上哪儿都一样，停住以后一定翻满；退出再进、从半开的地方接也一样。没露头的、已经翻满的不动。
    func testAPictureNeverStaysHalfOpenOnceThePageRests() {
        for (width, viewport) in [(320.0, 568.0), (375, 667), (390, 844), (430, 932)] {
            let height = width / StoryImageReveal.frame
            for top in stride(from: -height, through: viewport, by: 7) {
                let sight = StoryImageSight(top: top, height: height, viewport: viewport)
                var page = StoryImageMemory()
                let held = page.hold("柜台", sight.progress)
                if sight.finishes(held: held) { page.hold("柜台", 1) }
                let now = page.progress("柜台")
                XCTAssertTrue(now == 0 || now == 1, "\(width) \(top) 停在 \(now)")
                // 图整张都在屏里（滚到底就是这样）：一定是满的
                if top >= 0, top + height <= viewport, top < viewport * 0.84 { XCTAssertEqual(now, 1, "\(width) \(top)") }
                // 再进：记着的还在，或者从头来，停下来都是满的
                var again = StoryImageMemory()
                if sight.finishes(held: again.hold("柜台", sight.progress)) { again.hold("柜台", 1) }
                XCTAssertEqual(again.progress("柜台"), now, "\(width) \(top)")
            }
            XCTAssertFalse(StoryImageSight(top: viewport * 0.9, height: height, viewport: viewport).finishes(held: 0), "还没翻的不提前翻")
            XCTAssertFalse(StoryImageSight(top: viewport + 1, height: height, viewport: viewport).finishes(held: 0.4), "看不见的不动")
        }
    }
    /// 故事页的底是场景图，不是配图：一张配图在正文里只有一行，不会同时又铺在底下。
    func testAPictureIsPlacedOnce() {
        let url = URL(string: "https://example.com/a.jpg")!
        let rows = StoryPageFlow.rows([StoryBlock(id: "a", kind: .text("柜台的灯还亮着。")), StoryBlock(id: "p", kind: .image(url, alt: "柜台", aspect: 4.0 / 3)), StoryBlock(id: "b", kind: .text("架子上只剩一只旧收音机。"))])
        XCTAssertEqual(rows.filter { if case .image(url, _, _) = $0.kind { true } else { false } }.map(\.id), ["p"])
    }

    func testEdgeFollowsLook() {
        XCTAssertEqual(Look.allCases.map { StoryRevealEdge(look: $0) }, [.soft, .flat, .melt, .slat])
    }

    func testGeometryAtQuarters() {
        XCTAssertEqual(StoryImageReveal.soft(0).clear, 0, accuracy: 1e-9)
        XCTAssertEqual(StoryImageReveal.soft(0.25).clear, 0.3375, accuracy: 1e-9)
        XCTAssertEqual(StoryImageReveal.soft(0.5).solid, 0.325, accuracy: 1e-9)
        XCTAssertEqual(StoryImageReveal.soft(1).solid, 1, accuracy: 1e-9)
        XCTAssertEqual([0, 0.25, 0.5, 1].map(StoryImageReveal.flat), [0, 0.25, 0.5, 1])
        XCTAssertEqual(StoryImageReveal.melt(0).max(), 0)
        XCTAssertEqual(StoryImageReveal.melt(1).min()!, 1, accuracy: 1e-9)
        // 与原型 WAVE 的第一个点对数：.5+.3sin(.6)+.2sin(2)
        XCTAssertEqual(StoryImageReveal.melt(0.5)[0], 0.8 - 0.6 * (0.5 + 0.3 * sin(0.6) + 0.2 * sin(2.0)), accuracy: 1e-9)
        XCTAssertGreaterThan(Set(StoryImageReveal.melt(0.5).map { Int($0 * 100) }).count, 10, "化霜的边不是平的")
        let slat = StoryImageReveal.slat(0.25)
        XCTAssertEqual(slat.count, 9)
        XCTAssertEqual(slat[0].upperBound, 0.45 / 9, accuracy: 1e-9)
        XCTAssertEqual(slat[8].upperBound, slat[8].lowerBound, accuracy: 1e-9, "上面的叶片晚开")
        for (i, s) in StoryImageReveal.slat(1).enumerated() { XCTAssertEqual(s.upperBound, Double(i + 1) / 9, accuracy: 1e-9) }
    }

    func testFourEdgesCoverAndOpenFully() {
        for e in StoryRevealEdge.allCases {
            XCTAssertEqual(StoryImageReveal.area(e, 0), 0, accuracy: 1e-9, "\(e)")
            XCTAssertEqual(StoryImageReveal.area(e, 1), 1, accuracy: 1e-9, "\(e)")
            for p in [0.25, 0.5] { let a = StoryImageReveal.area(e, p); XCTAssertTrue(a > 0.02 && a < 0.98, "\(e) \(p) \(a)") }
        }
    }

    func testEveryPointOnlyOpens() {
        for e in StoryRevealEdge.allCases { for x in stride(from: 0.02, to: 1, by: 0.12) { for up in stride(from: 0.02, to: 1, by: 0.05) {
            var last = 0.0
            for k in 0...50 { let v = StoryImageReveal.shown(e, Double(k) / 50, x: x, up: up); XCTAssertGreaterThanOrEqual(v, last - 1e-9); last = v }
        } } }
    }

    func testProgressComesFromPositionOnly() {
        func p(_ top: Double) -> Double { StoryImageSight(top: top, height: 292, viewport: 800).progress }
        XCTAssertEqual(p(800), 0); XCTAssertEqual(p(672), 0, accuracy: 1e-9)
        XCTAssertEqual(p(528), 0.5, accuracy: 1e-9); XCTAssertEqual(p(384), 1, accuracy: 1e-9); XCTAssertEqual(p(-500), 1)
        XCTAssertEqual(StoryImageSight(top: 9, height: 9, viewport: 0).progress, 1, "不在滚动里就直接完整")
    }

    func testNeverCoversBack() {
        var m = StoryImageMemory(); var last = 0.0
        for top in [700.0, 600, 650, 500, 780, 400, 900, 384, 1200] {
            let v = m.hold("a", StoryImageSight(top: top, height: 292, viewport: 800).progress)
            XCTAssertGreaterThanOrEqual(v, last); last = v
        }
        XCTAssertEqual(m.progress("a"), 1); XCTAssertEqual(m.progress("b"), 0)
        XCTAssertEqual(m.hold("b", 0, still: true), 1)
    }

    func testPictureNeverShowsItsEdge() {
        let spare = (StoryImageReveal.pictureScale - 1) / 2
        for top in stride(from: -400.0, through: 900, by: 10) { XCTAssertLessThan(abs(StoryImageSight(top: top, height: 292, viewport: 800).drift), spare) }
        let a = StoryImageSight(top: 600, height: 292, viewport: 800).drift, b = StoryImageSight(top: 100, height: 292, viewport: 800).drift
        XCTAssertTrue(a > 0 && b < 0 && (a - b) * 292 < 500, "走得比页面慢")
    }

    func testBadAspectFallsBack() {
        for a in [0, -1, .nan, .infinity] as [Double] { XCTAssertEqual(StoryImageReveal.aspect(a), 4.0 / 3, accuracy: 1e-9) }
        XCTAssertEqual(StoryImageReveal.aspect(1.5), 1.5)
    }

    func testHintLeavesOnceOpening() {
        XCTAssertEqual(StoryRevealHint.opacity(0), 1); XCTAssertEqual(StoryRevealHint.opacity(0.35), 0); XCTAssertEqual(StoryRevealHint.opacity(1), 0)
    }
}

final class TextTimelineTests: XCTestCase {
    static let short = "门开着。", mid = "灯亮了一下，又灭了。她把那只旧箱子推到柜台下面，没有回头；雨还在下……"
    static let long = String(repeating: mid, count: 6)

    static func plan(_ s: String, per: Int = 20) -> StoryTextPlan {
        let c = Array(s)
        return StoryTextPlan(chars: c, lines: stride(from: 0, to: c.count, by: per).map { a in
            let r = a..<min(c.count, a + per); return StoryTextLine(range: r, edges: (0...r.count).map { Double($0) * 16 })
        }, lineHeight: 30)
    }
    /// 把一个时刻压成每个字的可见程度。
    private func seen(_ t: StoryTextTimeline, _ p: StoryTextPlan, _ at: Double) -> [Double] {
        p.chars.indices.map { i in
            let row = p.lines.firstIndex { $0.range.contains(i) }!, l = p.lines[row], k = i - l.range.lowerBound
            switch t.look {
            case .stardust: return t.focus(line: row, at: at)
            case .paper: return t.written(line: row, at: at) * l.width >= l.edges[k + 1] - 1e-6 ? 1 : 0
            case .survival, .cyber: return t.shown(char: i, at: at)
            }
        }
    }

    func testStartsHiddenOnlyGrowsEndsWhole() {
        for look in Look.allCases { for s in [Self.short, Self.mid, Self.long] {
            let p = Self.plan(s), t = StoryTextTimeline(look: look, plan: p, speed: StoryTextPace.reading.speed(look: look, count: p.chars.count))
            XCTAssertGreaterThan(t.total, 0)
            XCTAssertLessThan(seen(t, p, 0).reduce(0, +), 1.01, "\(look)")
            var last = [Double](repeating: 0, count: p.chars.count)
            for k in 0...80 { let v = seen(t, p, t.total * Double(k) / 80); for i in v.indices { XCTAssertGreaterThanOrEqual(v[i], last[i] - 1e-6, "\(look)") }; last = v }
            for v in last { XCTAssertEqual(v, 1, accuracy: 1e-6, "\(look)") }
            XCTAssertEqual(t.mist(at: t.total), 0, accuracy: 1e-6)
            for i in p.chars.indices { XCTAssertEqual(t.wet(char: i, at: t.total), 0, accuracy: 1e-6) }
        } }
    }

    func testDurationsMatchPrototype() {
        let p = Self.plan(String(repeating: "字", count: 40))
        XCTAssertEqual(StoryTextTimeline(look: .stardust, plan: p, speed: 1).total, 0.28 + 0.9, accuracy: 1e-9)
        XCTAssertEqual(StoryTextTimeline(look: .survival, plan: p, speed: 1).total, 0.86 + 0.7, accuracy: 1e-9)
        let long = Self.plan(String(repeating: "字", count: 400))
        XCTAssertEqual(StoryTextTimeline(look: .survival, plan: long, speed: 1.4).total, 1 + 0.7, accuracy: 1e-9, "长段有上限")
        let c = StoryTextTimeline(look: .cyber, plan: p, speed: 1).total
        XCTAssertTrue(c > 40 * 0.018 && c < 40 * 0.052)
        let w = StoryTextTimeline(look: .paper, plan: p, speed: 1).total
        XCTAssertTrue(w > 40 * 0.05 * 0.78 + 0.7 && w < 40 * 0.05 * 1.28 + 0.7 + 0.11)
    }

    func testThemesAreNotOneFade() {
        let p = Self.plan(Self.mid)
        let half = Look.allCases.map { l -> [Int] in let t = StoryTextTimeline(look: l, plan: p, speed: 1); return seen(t, p, t.total * 0.4).map { Int($0 * 10) } }
        XCTAssertEqual(Set(half).count, 4)
    }

    func testPenPausesAtPunctuation() {
        let p = Self.plan("甲乙，丙丁"), t = StoryTextTimeline(look: .paper, plan: p, speed: 1)
        var still = 0.0; let dt = 0.002
        for k in 0..<400 { let a = t.written(line: 0, at: Double(k) * dt), b = t.written(line: 0, at: Double(k + 1) * dt); if a == b, abs(a - 0.6) < 1e-6 { still += dt } }
        XCTAssertEqual(still, 0.12, accuracy: 0.01)
    }

    func testReduceMotionAndEmpty() {
        for look in Look.allCases {
            let p = Self.plan(Self.mid), t = StoryTextTimeline(look: look, plan: p, speed: 1, still: true)
            XCTAssertEqual(t.total, 0); XCTAssertTrue(t.finished(at: 0)); XCTAssertEqual(seen(t, p, 0).min(), 1); XCTAssertEqual(t.mist(at: 0), 0)
            XCTAssertEqual(StoryTextTimeline(look: look, plan: Self.plan(""), speed: 1).total, 0)
        }
    }

    func testSameEveryTime() {
        for look in Look.allCases { XCTAssertEqual(StoryTextTimeline(look: look, plan: Self.plan(Self.mid), speed: 1), StoryTextTimeline(look: look, plan: Self.plan(Self.mid), speed: 1)) }
    }

    func testPace() {
        XCTAssertEqual(StoryTextPace.opening.speed(look: .paper, count: 90), 1); XCTAssertEqual(StoryTextPace.opening.speed(look: .paper, count: 91), 1.8)
        XCTAssertEqual(Look.allCases.map { StoryTextPace.reading.speed(look: $0, count: 500) }, [1.6, 2.4, 1.4, 1.8])
    }

    func testPlaysOnceAndOnePen() {
        var m = StoryTextMemory()
        XCTAssertFalse(m.hasPlayed("a")); XCTAssertTrue(m.play("a")); XCTAssertFalse(m.play("a")); XCTAssertTrue(m.hasPlayed("a"))
        XCTAssertEqual(m.wait(now: 10), 0); m.write(until: 11)
        XCTAssertEqual(m.wait(now: 10), 1.12, accuracy: 1e-9); XCTAssertEqual(m.wait(now: 11), 0)
        m.write(until: 99); XCTAssertEqual(m.wait(now: 10), 2.5); m.liftPen(); XCTAssertEqual(m.wait(now: 10), 0)
        let p = Self.plan(Self.short), t = StoryTextTimeline(look: .paper, plan: p, speed: 1, wait: 1)
        XCTAssertEqual(t.written(line: 0, at: 0.99), 0)
    }
}
