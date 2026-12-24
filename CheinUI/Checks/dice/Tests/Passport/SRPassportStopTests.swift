import XCTest
@testable import L22StoryRun

/// 停不停、几时落、标题的字、走过几站。同一套规矩在 Checks/mini-numbers/passport-stop.mjs 里和网页真的 tally.js 比过。
final class SRPassportStopTests: XCTestCase {
    private typealias T = SRPassportTimes
    /// 站、线索、东西、骰子各几样。
    private static let cases: [(name: String, stops: Int, clues: Int, items: Int, dice: Int)] = [
        ("没走完", 8, 1, 2, 2), ("走完", 8, 2, 4, 3), ("0 条线索", 8, 0, 4, 3), ("0 样东西", 4, 1, 0, 3), ("只有 1 站各一条", 1, 1, 1, 1),
        ("只有站", 3, 0, 0, 0), ("什么都没有", 0, 0, 0, 0), ("多得要挤", 12, 5, 6, 3),
    ]
    private func same(_ a: [Double], _ b: [Double], _ name: String, line: UInt = #line) {
        XCTAssertEqual(a.count, b.count, name, line: line)
        for (x, y) in zip(a, b) { XCTAssertEqual(x, y, accuracy: 0.6, name, line: line) }
    }

    // MARK: 停

    func testStopsOnceThePhotosHaveLanded() {
        var gate = SRPassportGate(isSealed: false), ms = 0.0
        for _ in 0..<2000 { ms = gate.step(to: ms + 16) }
        XCTAssertEqual(ms, T.Pass.long); XCTAssertTrue(gate.isHeld)
        XCTAssertTrue(gate.press(at: 1)); XCTAssertFalse(gate.isHeld)
        XCTAssertEqual(gate.step(to: ms + 16), ms + 16)
    }
    /// 停着的那一格：照片都在，章和影子还没来，印还没盖。
    func testTheHeldFrameIsNotStamped() {
        for look in DGLook.allCases {
            let p = SRPassportScript(look: look, camera: SRPassportCamera(width: 390, height: 844)).pose(SRPassportGate.at)
            XCTAssertFalse(p.isStamped); XCTAssertEqual(p.tool.opacity, 0); XCTAssertEqual(p.tool.shadow, 0)
            XCTAssertEqual(p.drops, [.landed, .landed, .landed]); XCTAssertEqual(p.low, 0); XCTAssertNil(p.tally)
        }
    }
    func testOnlyTheFirstPressCounts() {
        var gate = SRPassportGate(isSealed: false)
        XCTAssertFalse(gate.press(at: 0), "还没停，按不算")
        _ = gate.step(to: 9999)
        XCTAssertTrue(gate.press(at: 10)); XCTAssertFalse(gate.press(at: 10.1))
        XCTAssertFalse(gate.mayLeave(at: 10.1), "第二下不当成「回到票夹」"); XCTAssertTrue(gate.mayLeave(at: 10.7))
    }
    /// 切后台再回来，隔多久都还停在这儿。
    func testStaysHeldAcrossABreak() {
        var gate = SRPassportGate(isSealed: false), ms = gate.step(to: 9999)
        for dt in [16.0, 0, 34, 1_000_000] { ms = gate.step(to: ms + dt); XCTAssertEqual(ms, T.Pass.long); XCTAssertTrue(gate.isHeld) }
    }
    func testASealedPassportDoesNotStop() {
        var gate = SRPassportGate(isSealed: true), ms = 0.0
        while ms < T.Pass.long + 1000 { let next = gate.step(to: ms + 16); XCTAssertEqual(next, ms + 16); ms = next }
        XCTAssertFalse(gate.isHeld); XCTAssertTrue(gate.mayLeave(at: 0))
    }
    func testSealsAreKeptPerRun() throws {
        let name = "passport-stop-tests", defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defaults.removePersistentDomain(forName: name); defer { defaults.removePersistentDomain(forName: name) }
        let seals = SRPassportSeals(defaults)
        XCTAssertFalse(seals.has("a")); seals.add("a")
        XCTAssertTrue(seals.has("a")); XCTAssertFalse(seals.has("b"), "再走一局是另一本")
        seals.add(nil); XCTAssertFalse(seals.has(nil), "没有局号就不记")
    }

    // MARK: 清点

    /// 右边的数是网页真的 tally.js 算出来的，四舍五入到毫秒。最后一条东西有六样：网页只摆四样，这里六样都摆，挤在那四样的同一会儿里落完。
    func testLandsWhenTheWebDoes() {
        func check(_ i: Int, _ stops: [Double], _ clue: Double?, _ items: [Double], _ dice: [Double], line: UInt = #line) {
            let c = Self.cases[i], t = SRPassportTally(stops: c.stops, clues: c.clues, items: c.items, dice: c.dice)
            same(t.stops, stops, c.name, line: line); same(t.clue.map { [$0] } ?? [], clue.map { [$0] } ?? [], c.name, line: line)
            same(t.items, items, c.name, line: line); same(t.dice, dice, c.name, line: line)
        }
        check(0, [0, 73, 145, 218, 291, 363, 436, 509], 703, [919, 994], [1135, 1210])
        check(1, [0, 68, 137, 205, 274, 342, 411, 479], 662, [866, 936, 1007, 1078], [1069, 1139, 1210])
        check(2, [0, 75, 149, 224, 299, 374, 448, 523], nil, [723, 800, 877, 955], [1056, 1133, 1210])
        check(3, [0, 110, 220, 330], 570, [], [1005, 1085, 1165])
        check(4, [0], 240, [640], [1040])
        check(5, [0, 110, 220], nil, [], [])
        check(6, [], nil, [], [])
        check(7, [0, 46, 91, 137, 183, 228, 274, 319, 365, 411, 456, 502], 662, [866, 908, 950, 993, 1035, 1078], [1069, 1139, 1210])
    }
    func testNothingLandsLateAndTheTitleOnlyCountsUp() {
        for c in Self.cases {
            let t = SRPassportTally(stops: c.stops, clues: c.clues, items: c.items, dice: c.dice)
            XCTAssertLessThanOrEqual((t.stops + t.items + t.dice + [t.clue ?? 0]).max() ?? 0, SRPassportTally.latest + 1e-9, c.name)
            XCTAssertNil(t.now(-1)); XCTAssertNil(t.now(SRPassportTally.shows))
            var at = -1, count = 0
            for ms in 0..<1440 {
                guard let now = t.now(Double(ms)), let i = t.beats.firstIndex(where: { $0.kind == now.kind }) else { XCTAssertTrue(t.beats.isEmpty, c.name); continue }
                XCTAssertTrue(i > at || (i == at && now.count >= count), "\(c.name) \(ms)")
                XCTAssertTrue((1...t.beats[i].count).contains(now.count), "\(c.name) \(ms)")
                at = i; count = now.count
            }
        }
    }
    func testThingsOnThePageUseTheSameTimes() {
        for c in Self.cases {
            let t = SRPassportTally(stops: c.stops, clues: c.clues, items: c.items, dice: c.dice)
            func all(_ hasImages: Bool) -> [SRPassportThing] { SRPassportLayout.tally(stops: c.stops, hasImages: hasImages, clues: c.clues, items: c.items, dice: c.dice, width: 359, height: 220) }
            XCTAssertEqual(all(true).map(\.at), c.items > 0 ? t.items : t.stops, c.name)
            XCTAssertEqual(all(false).map(\.at), t.items, "\(c.name)：图也没有，那一页印的是走过的那条线")
        }
    }

    // MARK: 字

    func testTitleWords() {
        func words(_ kind: SRPassportTally.Kind, _ n: Int, _ look: DGLook = .stardust, _ km: Double? = nil) -> String { SRPassportWords.tally(kind, n, look: look, stops: 8, kilometres: km) }
        XCTAssertEqual(words(.stop, 3), "走过 3 站"); XCTAssertEqual(words(.stop, 3, .stardust, 2.4), "走过 3 站\u{2002}0.9 公里")
        XCTAssertEqual(words(.stop, 3, .paper), "3 枚邮票"); XCTAssertEqual(words(.stop, 3, .survival), "3 块站牌"); XCTAssertEqual(words(.stop, 3, .cyber), "3 张车票")
        for look in DGLook.allCases { XCTAssertEqual([words(.clue, 2, look), words(.item, 2, look), words(.die, 3, look)], ["2 条线索", "2 件道具", "3 颗骰子"]) }
    }
    func testHowManyStopsWereWalked() {
        func line(_ done: [Bool]) -> String? { SRPassportWords.stations(walked: SRPassportWords.walked(done), of: done.count) }
        XCTAssertEqual(line(Array(repeating: true, count: 7) + [false]), "第 7 站 / 共 8 站")
        XCTAssertEqual(line(Array(repeating: true, count: 8)), "第 8 站 / 共 8 站")
        XCTAssertEqual(line([true]), "第 1 站 / 共 1 站")
        XCTAssertEqual(line([false, false, false]), "第 3 站 / 共 3 站", "一站都没标做完，和网页一样当全走过")
        XCTAssertNil(line([])); XCTAssertEqual(SRPassportWords.stations(walked: nil, of: 4), "第 4 站 / 共 4 站")
    }
}
