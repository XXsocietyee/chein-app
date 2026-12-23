import XCTest
@testable import L22StoryRun

final class SRPetModeKitTests: XCTestCase {
    private let text = "娘我已平平安安抵达沪上一切都好请勿挂念"
    private let need = [SRPetModeNeed(has: ["沪", "抵/达"], say: "到哪了"), SRPetModeNeed(has: ["平", "安"], say: "平安吗"), SRPetModeNeed(has: ["勿", "念/挂"], say: "又要挂念")]

    func testUnpackOnlyMovesForwardUnderAShakyHand() {
        var u = SRPetModeKit.Unpack(screws: 3), last = 0.0
        XCTAssertFalse(u.down(5, 150), "没松完掀不动")
        for p in u.places {
            u.down(p.x + 20, p.y)
            for a in stride(from: 0.0, through: 340, by: 10) {
                for b in [a, a - 4] { u.move(p.x + 20 * cos(b * .pi / 180), p.y + 20 * sin(b * .pi / 180)) }
                XCTAssertGreaterThanOrEqual(u.progress, last - 1e-9); last = u.progress
            }
            u.up(); XCTAssertGreaterThanOrEqual(u.progress, last - 1e-9)
        }
        XCTAssertEqual(u.left, 0); XCTAssertTrue(u.down(150, 200)); u.move(150, 120); XCTAssertTrue(u.isSolved); XCTAssertEqual(u.progress, 1)
    }
    func testUnpackByTapping() {
        for n in 1...5 { var u = SRPetModeKit.Unpack(screws: n), taps = 0; while !u.isSolved, taps < 40 { u.assist(); taps += 1 }; XCTAssertEqual(taps, n * 3 + 1) }
    }
    func testTrim() {
        var t = SRPetModeKit.Trim(text: text, keep: 6, need: need)
        XCTAssertTrue(t.down(10, 10)); t.move(60, 10); XCTAssertEqual(t.cut.count, 2)
        XCTAssertFalse(t.move(10, 10), "起手是删，这一划就只删"); t.up()
        XCTAssertTrue(t.down(10, 10)); XCTAssertEqual(t.cut.count, 1); XCTAssertEqual(t.submit(), .notReady)
        var b = SRPetModeKit.Trim(text: text, keep: 6, need: need); for i in 6..<19 { b.toggle(i) }
        XCTAssertEqual(b.submit(), .missing("到哪了"))
        var a = SRPetModeKit.Trim(text: text, keep: 6, need: need), taps = 0
        while !a.isSolved, taps < 60 { a.assist(); taps += 1 }
        XCTAssertTrue(a.isSolved); XCTAssertEqual(a.sentence.count, 6)
    }
    func testOverlay() {
        var o = SRPetModeKit.Overlay(height: 200)
        o.down(100, 100); o.move(100 + 0.16 * 306, 100 - 0.24 * 200); XCTAssertTrue(o.isFit)
        let p = o.progress; o.move(300, 90); o.move(302, 95); XCTAssertGreaterThanOrEqual(o.progress, p)
        o.move(0, 0); XCTAssertTrue(o.isSolved)
        var a = SRPetModeKit.Overlay(height: 200), taps = 0
        while !a.isSolved, taps < 20 { a.assist(); taps += 1 }
        XCTAssertTrue(a.isSolved)
    }
    func testDial() {
        var d = SRPetModeKit.Dial(answers: [2, 3, 9])
        d.down(0, 100); d.move(16); d.up(); XCTAssertEqual(d.values[0], 2)
        d.down(1, 50); d.up(); XCTAssertEqual(d.values[1], 1, "轻点加一")
        XCTAssertEqual(d.submit(), 1); d.nudge(1, 2); d.nudge(2, -1); XCTAssertNil(d.submit()); XCTAssertTrue(d.isSolved)
    }
    func testJoin() {
        for (c, r) in [(2, 2), (3, 2), (3, 3)] {
            var j = SRPetModeKit.Join(columns: c, rows: r, ratio: 0.66), last = 0.0
            XCTAssertEqual(Set(j.pieces.map(\.index)).count, c * r)
            while !j.isSolved {
                let p = j.pieces[j.pieces.count - 1]
                XCTAssertTrue(j.down(p.x + 5, p.y + 5)); j.move(p.homeX + 14, p.homeY - 2); guard j.up() else { return XCTFail("没吸住") }
                XCTAssertGreaterThan(j.progress, last); last = j.progress
            }
            var a = SRPetModeKit.Join(columns: c, rows: r, ratio: 0.66); for _ in 0..<(c * r) { a.assist() }; XCTAssertTrue(a.isSolved)
        }
        var j = SRPetModeKit.Join(columns: 2, rows: 2, ratio: 0.66); let p = j.pieces[3]
        j.down(p.x + 5, p.y + 5); j.move(900, 900); XCTAssertFalse(j.up()); XCTAssertLessThanOrEqual(j.pieces[3].x, 306 - j.pieceWidth + 20)
    }
}
