import SRCore
import XCTest
@testable import SRQuestions

final class ImageTests: XCTestCase {
    private let shapes: [[Double]] = [[1.33, 0.75], [1.5, 1.5, 0.66], [1.33, 1.33, 1.33, 1.33], [0.66, 0.66, 0.66, 0.66], [2.2, 0.45, 1, 1.5, 0.7], [1, 1.78, 0.56, 1.33, 0.75, 1.5], [0.45, 0.45, 0.45, 0.45, 0.45, 0.45], [2.2, 2.2, 2.2, 2.2, 2.2, 2.2]]
    private func board(_ look: Look = .paper, reduced: Bool = false, ratios: [Double] = [1.33, 0.75, 1, 1.5], confirmed: Int? = nil) -> QZImageBoard {
        QZImageBoard(items: ratios.indices.map { QZItem(id: "o\($0)", text: "") }, confirmed: confirmed, layout: QZImageLayout(ratios: ratios, context: QZContext(look: look)), look: look, reduced: reduced)
    }
    @discardableResult private func run(_ b: inout QZImageBoard, _ s: Double) -> [QZImageBoard.Cue] { var c: [QZImageBoard.Cue] = []; for _ in 0..<Int(s * 60) { b.step(1 / 60); c += b.takeCues() }; return c }
    private func submits(_ c: [QZImageBoard.Cue]) -> [Int] { c.compactMap { if case let .submit(i) = $0 { i } else { nil } } }
    /// 手绕着第 i 张走 `share` 圈，圈外多出 `out` 点。
    @discardableResult private func circle(_ b: inout QZImageBoard, _ i: Int, share: Double = 1.05, out: Double = 11, back: Bool = false) -> [QZImageBoard.Cue] {
        let r = b.layout.photos[i]; var c: [QZImageBoard.Cue] = []; let n = 80
        func at(_ k: Int) -> QZPoint { let a = -1.9 + (back ? -1 : 1) * Double(k) / Double(n) * share * .pi * 2, m = max(abs(cos(a)), abs(sin(a))), f = 0.9 + 0.1 / m; return r.world(cos(a) / m * f * (1 + out / r.halfWidth), sin(a) / m * f * (1 + out / r.halfHeight)) }
        b.down(x: at(0).x, y: at(0).y); for k in 1...n { let p = at(k); b.move(x: p.x, y: p.y); c += run(&b, 1 / 60) }; b.up(); return c + b.takeCues()
    }

    func testPhotosFitAndNeverOverlap() {
        for ar in shapes { for look in Look.allCases { for w in [375.0, 393, 402, 440] { for bottom in [640.0, 720, 800] {
            let l = QZImageLayout(ratios: ar, context: QZContext(look: look, width: w, bottom: bottom)), tag = "\(ar) \(look) \(w) \(bottom)"
            for (i, p) in l.photos.enumerated() {
                let b = p.bounds; XCTAssertEqual(p.halfWidth / p.halfHeight, ar[i], accuracy: 0.001, tag); XCTAssertGreaterThanOrEqual(min(p.halfWidth, p.halfHeight) * 2, 36, tag)
                XCTAssertGreaterThanOrEqual(b.x, 4, tag); XCTAssertLessThanOrEqual(b.x + b.width, w - 4, tag); XCTAssertGreaterThanOrEqual(b.y, l.top - 6, tag); XCTAssertLessThanOrEqual(b.y + b.height, bottom + 6, tag)
                for q in l.photos[(i + 1)...] { let c = q.bounds; XCTAssertTrue(b.x + b.width <= c.x || c.x + c.width <= b.x || b.y + b.height <= c.y || c.y + c.height <= b.y, tag) }
            }
        } } } }
    }
    func testCirclingAnyPhotoAnswersItOnce() {
        for look in Look.allCases { for back in [false, true] { for ar in shapes.prefix(6) { for i in ar.indices {
            var b = board(look, ratios: ar); run(&b, 0.2); let c = circle(&b, i, back: back) + run(&b, 2), tag = "\(look) \(ar) 第 \(i) 张 \(back)"
            XCTAssertEqual(submits(c), [i], tag); XCTAssertTrue(b.isWaiting, tag); XCTAssertTrue(b.isClosed); XCTAssertEqual(b.payload(i), .pick(index: i, optionID: "o\(i)"))
            if let a = b.stroke.first, let z = b.stroke.last { XCTAssertLessThan(hypot(a.x - z.x, a.y - z.y), 14, tag + " 接口合不上") }
        } } } }
    }
    func testAlmostClosedCountsHalfDoesNot() {
        var a = board(); XCTAssertEqual(submits(circle(&a, 0, share: 0.86)), [0]); var b = board(); XCTAssertEqual(submits(circle(&b, 0, share: 0.5) + run(&b, 2)), []); XCTAssertEqual(b.stage, .play); XCTAssertTrue(b.stroke.isEmpty, "没合上就退掉")
    }
    func testCirclingTwoPhotosIsNotAnAnswer() {
        var b = board(ratios: [1.33, 1.33]); let A = b.layout.photos[0].bounds, B = b.layout.photos[1].bounds, x0 = min(A.x, B.x) - 8, x1 = max(A.x + A.width, B.x + B.width) + 8, y0 = min(A.y, B.y) - 8, y1 = max(A.y + A.height, B.y + B.height) + 8
        b.down(x: x0, y: y0); var c: [QZImageBoard.Cue] = []
        for (p, q) in [((x0, y0), (x1, y0)), ((x1, y0), (x1, y1)), ((x1, y1), (x0, y1)), ((x0, y1), (x0, y0)), ((x0, y0), (x1, y0))] { for k in 1...25 { let t = Double(k) / 25; b.move(x: p.0 + (q.0 - p.0) * t, y: p.1 + (q.1 - p.1) * t); c += run(&b, 1 / 60) } }; b.up(); XCTAssertEqual(submits(c + run(&b, 1)), [])
    }
    func testLookingOpensTheLensAndNeverAnswers() {
        var b = board(); run(&b, 0.2); let p = b.layout.photos[2]; b.down(x: p.x, y: p.y); run(&b, 0.5); XCTAssertGreaterThan(b.lens.radius, 55); XCTAssertEqual(b.lens.atX, p.x)
        for k in 0..<40 { b.move(x: p.x + Double(k % 8) * 3 - 12, y: p.y + Double(k / 8) * 3) }; b.up(); XCTAssertEqual(submits(run(&b, 1)), []); XCTAssertEqual(b.lens.radius, 0)
        b.down(x: p.x, y: p.y); b.up(); run(&b, 0.8); XCTAssertGreaterThan(b.lens.radius, 40, "点一下也看得到"); run(&b, 1.5); XCTAssertEqual(b.lens.radius, 0)
        let top = b.layout.photos[0]; b.down(x: top.x, y: top.y); run(&b, 0.6); XCTAssertGreaterThanOrEqual(b.lens.x - b.lens.radius * 0.71, 9); XCTAssertGreaterThanOrEqual(b.lens.y - b.lens.radius, 77)
    }
    func testWaitingShowsNothingThenWrongLeavesAMark() {
        for look in Look.allCases {
            var b = board(look); circle(&b, 1); run(&b, 6); XCTAssertEqual(b.broken, 0); XCTAssertEqual(b.won, 0); XCTAssertEqual(b.spoiled, [0, 0, 0, 0]); circle(&b, 2); XCTAssertEqual(b.picked, 1, "等回执时不能换")
            b.receive(QZVerdict(.wrong)); run(&b, 0.5); XCTAssertGreaterThan(b.broken, 0.4); run(&b, 1.4); XCTAssertEqual(b.stage, .play); XCTAssertGreaterThan(b.spoiled[1], 0); XCTAssertEqual(b.spoiled[2], 0); XCTAssertTrue(b.stroke.isEmpty)
            XCTAssertEqual(submits(circle(&b, 1)), [1], "还能再圈")
        }
    }
    func testTheHandGoesFirstWhileTheWrongOneIsStillBreaking() { var b = board(); circle(&b, 0); b.receive(QZVerdict(.wrong)); run(&b, 0.5); b.down(x: 5, y: 5); XCTAssertFalse(b.isDragging, "先让人看清错在哪"); XCTAssertEqual(b.picked, 0); run(&b, 0.4); XCTAssertEqual(b.stage, .wrong); XCTAssertEqual(submits(circle(&b, 3)), [3]) }
    func testRightPushesInAndSettles() {
        for look in Look.allCases { for ar in shapes { for reduced in [false, true] { for reply in [0.0, 60, 200] {
            let l = QZImageLayout(ratios: ar, context: QZContext(look: look)); var b = QZImageBoard(items: ar.indices.map { QZItem(id: "o\($0)", text: "") }, layout: l, look: look, reduced: reduced, replyHeight: reply)
            b.choose(0); b.receive(QZVerdict(.right)); let c = run(&b, 3); XCTAssertEqual(b.stage, .settled); XCTAssertEqual(c.filter { $0 == .settled }.count, 1); XCTAssertEqual(b.others, 0)
            let q = l.photos[0].bounds, m = b.camera; XCTAssertGreaterThanOrEqual(q.x * m.zoom + m.x, 8); XCTAssertLessThanOrEqual((q.x + q.width) * m.zoom + m.x, l.width - 8); XCTAssertLessThanOrEqual((q.y + q.height) * m.zoom + m.y, l.bottom - 76 - reply + 1, "\(ar)"); XCTAssertFalse(b.step(1 / 60))
        } } } }
    }
    func testRefusedAndOffline() { var b = board(); circle(&b, 0); b.setUnsent(true); run(&b, 3); XCTAssertTrue(b.isUnsent); XCTAssertTrue(b.isClosed); b.release(); run(&b, 1); XCTAssertEqual(b.stage, .play); XCTAssertTrue(b.stroke.isEmpty); XCTAssertEqual(b.spoiled[0], 0); XCTAssertEqual(submits(circle(&b, 0)), [0]) }
    func testReopening() { let b = board(confirmed: 2); XCTAssertEqual(b.stage, .settled); XCTAssertEqual(b.picked, 2); XCTAssertFalse(b.stroke.isEmpty) }
    /// 点了一张没圈：两秒没动把那一张圈给他看，不交；一共最多两次，手一碰就收。
    func testATapThenTwoStillSecondsCirclesThatPhoto() {
        for width in [320.0, 375, 390, 430] { for look in Look.allCases {
            let ar = [1.33, 0.75, 1, 1.5]; var b = QZImageBoard(items: ar.indices.map { QZItem(id: "o\($0)", text: "") }, layout: QZImageLayout(ratios: ar, context: QZContext(look: look, width: width)), look: look, reduced: false); b.isDice = true
            let p = b.layout.photos[2]
            b.down(x: p.x, y: p.y); b.up(); run(&b, 1.9); XCTAssertFalse(b.isDemonstrating, "\(look) \(width)")
            run(&b, 1.1); XCTAssertTrue(b.isDemonstrating); let m = b.stroke.reduce(QZPoint(0, 0)) { QZPoint($0.x + $1.x / Double(b.stroke.count), $0.y + $1.y / Double(b.stroke.count)) }
            XCTAssertEqual(b.layout.hit(m), 2, "圈的是点的那一张")
            b.down(x: p.x, y: p.y); XCTAssertFalse(b.isDemonstrating, "手一碰就收"); b.up(); var third = false; for _ in 0..<540 { b.step(1 / 60); third = third || b.isDemonstrating }
            XCTAssertFalse(third, "最多两次"); XCTAssertEqual(submits(b.takeCues()), [])
        } }
        var off = board(); let p = off.layout.photos[2]; off.down(x: p.x, y: p.y); off.up(); var shown = false; for _ in 0..<540 { off.step(1 / 60); shown = shown || off.isDemonstrating }; XCTAssertFalse(shown, "没开掷骰照旧")
    }
    /// 赢的那一刻照片不断：成品和题里收尾停住的那一刻摆在同一处、同样大，四种宽都一样，换过去看不出来。等照片也不会等到站卡又弹回来。
    func testTheKeepsakeStandsWhereTheWinningPhotoStopped() {
        XCTAssertLessThan(QZImageWait.limit, 1.5); XCTAssertGreaterThan(QZImageWait.limit, 0.5)
        for width in [320.0, 375, 390, 430] { for look in Look.allCases {
            let c = QZContext(look: look, width: width), ar = [1.33, 0.75, 1, 1.5], items = ar.indices.map { QZItem(id: "o\($0)", text: "") }
            var d = QZImageDesk(items: items, ratios: ar, context: c, height: 844, phase: .playing); _ = d.choose(1)
            _ = d.sync(phase: .sending, refusals: 0); XCTAssertNil(d.loop); let events = d.sync(phase: .right(QZVerdict(.right)), refusals: 0)
            XCTAssertTrue(events.contains(.feel(.right))); let first = d.loop; XCTAssertNotNil(first, "这一刻就能先画成品")
            for _ in 0..<240 { _ = d.tick(1 / 60) }
            XCTAssertTrue(d.isSettled); XCTAssertEqual(d.loop, first, "演完还是同一份，先画的用得上")
            guard let loop = first else { continue }
            let p = loop.photo, m = d.board.camera, still = QZImageStill.place(loop, context: c), x = p.x * m.zoom + m.x, y = p.y * m.zoom + m.y
            XCTAssertTrue(x > still.x && x < still.x + still.width && y > still.y && y < still.y + still.height, "\(look) \(width)")
        } }
    }
    func testDemoTakesTurnsAndNeverAnswers() {
        var b = board(); XCTAssertTrue(b.isDemonstrating); XCTAssertEqual(submits(run(&b, 5)), []); XCTAssertFalse(b.isDemonstrating); XCTAssertTrue(b.stroke.isEmpty); run(&b, 4.4); XCTAssertTrue(b.isDemonstrating, "五秒没动再来一次")
        b.down(x: 5, y: 5); XCTAssertFalse(b.isDemonstrating); b.up(); var r = board(reduced: true); run(&r, 0.3); XCTAssertEqual(r.stroke.count, 66)
        // 减弱动态：一直摆到手碰上；放开五秒没动，再摆下一张
        let first = r.stroke; run(&r, 20); XCTAssertEqual(r.stroke, first); XCTAssertTrue(r.isDemonstrating)
        r.down(x: 5, y: 5); XCTAssertFalse(r.isDemonstrating); r.up(); run(&r, 3); XCTAssertTrue(r.stroke.isEmpty); run(&r, 4); XCTAssertEqual(r.stroke.count, 66); XCTAssertNotEqual(r.stroke, first)
    }
    func testEndedBreaksThenStops() {
        for look in Look.allCases { for reduced in [false, true] {
            var b = board(look, reduced: reduced); let name = "\(look) \(reduced)"; circle(&b, 1); b.receive(QZVerdict(.ended)); let c = b.takeCues() + run(&b, 4)
            XCTAssertEqual(c.filter { $0 == .refused }.count, 1, name); XCTAssertEqual(c.filter { $0 == .settled }.count, 1, name); XCTAssertFalse(c.contains(.right), name)
            XCTAssertEqual(b.stage, .settled, name); XCTAssertEqual(b.won, 0, name); XCTAssertEqual(b.others, 1, name); XCTAssertGreaterThan(b.spoiled[1], 0, name); XCTAssertTrue(b.stroke.isEmpty, name)
            XCTAssertEqual(submits(circle(&b, 2)), [], name + " 结束了不能再圈")
        } }
    }
    func testOneOrNoPhotosDoesNotCrash() { for n in 0...1 { var b = board(ratios: Array(repeating: 1, count: n)); run(&b, 8); b.choose(0); XCTAssertEqual(b.isWaiting, n == 1) } }
}
