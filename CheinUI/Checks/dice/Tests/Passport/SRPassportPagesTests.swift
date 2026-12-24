import XCTest
@testable import L22StoryRun

/// 每一面放什么、摆在哪。面数和每一站放哪，同一份规矩在 node/Passport.mjs 里和小程序的 model.js 对过数。
final class SRPassportPagesTests: XCTestCase {
    private typealias P = SRPassportPlaces
    /// 屏宽 320、390、430。
    private static let screens = [(320.0, 568.0), (390, 844), (430, 932)]
    private func page(_ screen: (Double, Double)) -> (W: Double, H: Double) { let c = SRPassportCamera(width: screen.0, height: screen.1); return (c.width, c.height) }

    // MARK: 排页

    func testEveryStopAppearsOnce() {
        for n in 0...24 {
            let sides = SRPassportBook.arrange(n)
            XCTAssertEqual(sides.count, n == 0 ? 0 : n <= 8 ? n + n % 2 : 2 * ((n + 3) / 4), "\(n) 站")
            XCTAssertEqual(sides.count % 2, 0, "\(n) 站，不是整跨页")
            XCTAssertEqual(sides.enumerated().filter { !($0.element.isWide && $0.offset % 2 == 1) }.flatMap(\.element.stops), Array(0..<n), "\(n) 站")
            XCTAssertEqual(sides.filter(\.isWide).count, n <= 8 && n % 2 == 1 ? 2 : 0)
            XCTAssertTrue(sides.allSatisfy { (1...(n > 8 ? 2 : 1)).contains($0.stops.count) })
        }
        XCTAssertEqual(SRPassportBook.arrange(9).map(\.stops), [[0], [1], [2], [3, 4], [5, 6], [7, 8]], "装不满的几面放在最前")
    }

    func testTheHandGoesThroughEverySide() {
        for total in 0...25 {
            let book = SRPassportBook(stops: total), all = book.turns.flatMap { [book.face($0, low: false), book.face($0, low: true)] }
            XCTAssertEqual(all, Array((total > 1 ? 0 : 2)..<book.count), "\(total) 站")
            XCTAssertEqual(book.turns[book.sealPage], 0); XCTAssertEqual(book.turns.last, SRPassportScript.last)
        }
    }

    /// 开场连翻的都是真的页；一秒半以内要用的最多四张纸；先看见的那一面是清楚的。
    func testRiffleShowsRealPages() {
        for total in 0...25 {
            let book = SRPassportBook(stops: total)
            func faces(_ spreads: ClosedRange<Int>) -> Set<Int> { Set(spreads.flatMap { [book.face($0, low: false), book.face($0, low: true)] }) }
            XCTAssertLessThanOrEqual(faces(SRPassportScript.first...0).count, SRPassportBook.most); XCTAssertLessThanOrEqual(faces(0...SRPassportScript.last).count, SRPassportBook.most)
            XCTAssertTrue(faces(SRPassportScript.first...(-1)).union(faces(1...2)).allSatisfy { $0 < book.front.count })
            XCTAssertTrue(faces(0...0).allSatisfy(book.isSeal)); XCTAssertTrue(faces(3...3).allSatisfy(book.isTally))
            XCTAssertFalse(faces(SRPassportScript.first...SRPassportScript.first).contains(where: book.isRough))
            XCTAssertFalse(faces(0...0).union(faces(3...3)).contains(where: book.isRough))
        }
    }

    // MARK: 摆放

    private func check(_ b: SRPassportBox?, _ page: (W: Double, H: Double), _ name: String, line: UInt = #line) {
        guard let b else { return }
        XCTAssertGreaterThan(b.width, 0, name, line: line); XCTAssertGreaterThan(b.height, 0, name, line: line)
        XCTAssertGreaterThanOrEqual(min(b.x, b.y), -0.01, name, line: line)
        XCTAssertLessThanOrEqual(b.x + b.width, page.W + 0.01, name, line: line); XCTAssertLessThanOrEqual(b.y + b.height, page.H + 0.01, name, line: line)
    }
    private func overlaps(_ a: SRPassportBox, _ b: SRPassportBox) -> Bool { a.x + 0.01 < b.x + b.width && b.x + 0.01 < a.x + a.width && a.y + 0.01 < b.y + b.height && b.y + 0.01 < a.y + a.height }
    /// 整句放得下、一个字不少、不小于原来最小的字。
    private func check(_ text: String, in b: SRPassportBox, _ most: Double, lead: Double = 1.2, _ W: Double, _ name: String, line: UInt = #line) {
        let set = P.rows(text, width: b.width, height: b.height, most: most, lead: lead)
        XCTAssertEqual(set.rows.joined(), text, name, line: line)
        XCTAssertGreaterThanOrEqual(set.size, P.least * W, name, line: line)
        XCTAssertLessThanOrEqual(Double(set.rows.count) * set.size * lead, b.height + 0.01, name, line: line)
        for row in set.rows { XCTAssertLessThanOrEqual(P.longest([row]) * set.size, b.width + 0.01, name, line: line) }
    }
    private static let long = "很久以前关门的临街旧书店"

    func testStopsHavePictureNameAndSeal() {
        for screen in Self.screens { let page = page(screen); for total in [0, 1, 2, 8, 9, 10, 12, 24] { for hasTime in [false, true] {
            let book = SRPassportBook(stops: total)
            for (i, side) in book.front.enumerated() {
                let places = P.stops(side, low: i % 2 == 1, timed: side.stops.map { _ in hasTime }, width: page.W, height: page.H), name = "\(total) 站第 \(i) 面 \(screen)"
                XCTAssertFalse(places.isEmpty, name)
                for p in places {
                    let boxes = [p.picture, p.name, p.time, p.stamp].compactMap { $0 }
                    XCTAssertFalse(boxes.isEmpty, "\(name) 只有底纹"); XCTAssertEqual(p.time != nil, hasTime && p.name != nil && p.stop >= 0, name)
                    if !side.isWide { XCTAssertNotNil(p.picture, name); XCTAssertNotNil(p.stamp, name) }
                    if let b = p.name { check(Self.long, in: b, p.most, page.W, name) }
                }
                let all = places.flatMap { [$0.picture, $0.name, $0.time, $0.stamp] }.compactMap { $0 }
                for (k, b) in all.enumerated() { check(b, page, name); for c in all.dropFirst(k + 1) { XCTAssertFalse(overlaps(b, c), name) } }
            }
        } } }
    }

    func testTheLineEndsOnTheLastPicture() throws {
        for screen in Self.screens { let page = page(screen); for n in [0, 1, 2, 8, 9, 10, 12] { for name in ["邮局", Self.long] {
            let g = P.line(n, longest: P.longest([name]), hasPicture: n > 0, width: page.W, height: page.H), tag = "\(n) 站 \(name) \(screen)"
            XCTAssertEqual(g.dots.count, max(1, n > 1 ? n - 1 : n), tag); XCTAssertEqual(g.caption != nil, n > 1, tag)
            for d in g.dots { check(d.name, page, tag); check(name, in: d.name, g.most, page.W, tag); if let b = g.picture { XCTAssertFalse(overlaps(d.name, b), tag) } }
            check(g.picture, page, tag); check(g.caption, page, tag)
            let end = try XCTUnwrap(g.bends.last)
            if let b = g.picture { XCTAssertEqual(end.x, b.x, accuracy: 0.01, tag); XCTAssertTrue((b.y...(b.y + b.height)).contains(end.y), tag) }
        } } }
    }

    func testTheBagFitsTwelve() {
        for screen in Self.screens { let page = page(screen); for n in 1...12 {
            let all = P.items(n, width: page.W, height: page.H)
            XCTAssertEqual(all.count, n)
            for (k, b) in all.enumerated() {
                check(b, page, "\(n) 件"); for c in all.dropFirst(k + 1) { XCTAssertFalse(overlaps(b, c), "\(n) 件") }
                check("一只写了名字的旧皮箱", in: P.label(width: b.width, height: b.height), b.height * 0.28, page.W, "\(n) 件")
            }
        } }
        XCTAssertTrue(P.items(0, width: 359, height: 220).isEmpty)
    }

    /// 少哪样，别的排开占满：至少有一样时，占到的上下边都到头。
    func testNotesFillTheSide() {
        let said = String(repeating: "灯没有关，门也没有锁。", count: 6).prefix(60)
        for screen in Self.screens { let page = page(screen); for clue in [false, true] { for dice in 0...3 { for hasSaid in [false, true] where clue || dice > 0 || hasSaid {
            let g = P.notes(hasClue: clue, dice: dice, hasSaid: hasSaid, width: page.W, height: page.H), all = [g.slip, g.said].compactMap { $0 } + g.dice, tag = "\(clue) \(dice) \(hasSaid)"
            XCTAssertEqual(g.dice.count, dice); for b in all { check(b, page, tag) }
            XCTAssertGreaterThan((all.map { $0.y + $0.height }.max() ?? 0) - (all.map(\.y).min() ?? 0), page.H * 0.45, tag)
            if let b = g.said { check(String(said), in: b, page.W * 0.05, lead: 1.4, page.W, tag); for c in g.dice + [g.slip].compactMap({ $0 }) { XCTAssertFalse(overlaps(b, c), tag) } }
            if let b = g.slip { for c in g.dice { XCTAssertFalse(overlaps(b, c), tag) } }
        } } } }
    }

    // MARK: 不露答案

    func testAnswersAndPassLinesNeverShow() {
        let secrets = ["录音机", "灯又亮了，门开着。", ""]
        XCTAssertEqual(SRPassportClue.last(["雨伞是黑的", "船票是十一年前的"], secrets: secrets), "船票是十一年前的", "最后一条")
        XCTAssertEqual(SRPassportClue.last(["雨伞是黑的", "录音机"], secrets: secrets), "雨伞是黑的", "答案不算线索")
        XCTAssertEqual(SRPassportClue.last(["雨伞是黑的", " 灯又亮了，门开着！"], secrets: secrets), "雨伞是黑的", "标点、空格不同也认得出")
        XCTAssertEqual(SRPassportClue.last(["老板说：灯又亮了，门开着。快去。"], secrets: secrets), "", "过关句整句写在里面")
        XCTAssertEqual(SRPassportClue.last(["柜子上有一台录音机"], secrets: secrets), "柜子上有一台录音机", "短的词碰巧出现不算")
        XCTAssertEqual(SRPassportClue.last(["", "  \n"], secrets: []), ""); XCTAssertEqual(SRPassportClue.last([], secrets: secrets), "")
    }

    // MARK: 手

    func testFlipsToTheFirstStopAndBack() {
        let camera = SRPassportCamera(width: 390, height: 844), book = SRPassportBook(stops: 8)
        var h = SRPassportHand(camera: camera, isStiff: false, spreads: book.turns)
        func settle() { for _ in 0..<360 where h.isBusy { h.step(1 / 120.0) }; XCTAssertFalse(h.isBusy) }
        XCTAssertEqual(h.page, book.turns.count - 1)
        for page in (0..<(book.turns.count - 1)).reversed() { h.go(-1); settle(); XCTAssertEqual(h.page, page); XCTAssertEqual(h.low, book.turns[page]) }
        for page in 1..<book.turns.count { h.go(1); settle(); XCTAssertEqual(h.page, page); XCTAssertEqual(h.shown.last?.back, book.turns[page]) }
    }
    /// 停在前面哪一页要合上，都是一把翻到最后，和翻一张一样久。
    func testLeavingGoesStraightToTheEnd() {
        let camera = SRPassportCamera(width: 390, height: 844), book = SRPassportBook(stops: 12)
        for page in 0..<(book.turns.count - 1) {
            var h = SRPassportHand(camera: camera, isStiff: false, spreads: book.turns, page: page), t = 0.0
            h.finish(long: SRPassportTimes.settle)
            h.step(0.2)
            XCTAssertEqual(h.shown.last?.front, book.turns[page]); XCTAssertEqual(h.shown.last?.back, SRPassportScript.last); XCTAssertEqual(h.low, SRPassportScript.last)
            while h.isBusy, t < 2 { h.step(0.01); t += 0.01 }
            XCTAssertLessThanOrEqual(t, SRPassportTimes.settle / 1000); XCTAssertEqual(h.page, book.turns.count - 1); XCTAssertEqual(h.shown.map(\.back), [SRPassportScript.last])
        }
    }
    /// 停在盖章那一页：上片就是它，照片照旧贴在上片上；翻到别的页就不是。
    func testTheSealPageKeepsItsPhotos() {
        let camera = SRPassportCamera(width: 390, height: 844), book = SRPassportBook(stops: 8), script = SRPassportScript(look: .paper, camera: camera)
        func pose(_ page: Int) -> SRPassportPose { script.held(SRPassportHand(camera: camera, isStiff: false, spreads: book.turns, page: page)) }
        XCTAssertEqual(pose(book.sealPage).top, 0); XCTAssertTrue(pose(book.sealPage).leaves.isEmpty)
        XCTAssertEqual(pose(0).top, SRPassportBook.own); XCTAssertEqual(pose(0).low, SRPassportBook.own); XCTAssertEqual(pose(1).leaves.map(\.back), [SRPassportBook.own + 1])
    }
}
