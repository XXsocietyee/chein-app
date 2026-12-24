import XCTest
import SRCore
import SRSkins
@testable import SRStory

final class StoryFrontTests: XCTestCase {
    private let widths = [375.0, 393, 402, 440]

    private func chapter(_ states: [StoryStop.State]) -> StoryChapter {
        StoryChapter(id: "c", number: 2, name: "簿子上的名字", blocks: [StoryBlock(id: "t", kind: .text("登记簿"))]
            + states.enumerated().map { StoryBlock(id: "s\($0.offset)", kind: .stop(StoryStop(id: $0.offset, name: "站\($0.offset)", state: $0.element))) })
    }

    // 缺数据不占位
    func testMissingFactsAreNotDrawn() {
        let facts = [StoryFact(.minutes, 8), StoryFact(.kilometers, 0.6), StoryFact(.stops, 0), StoryFact(.year, nil), StoryFact(.minutes, 9)]
        XCTAssertEqual(StoryFact.shown(facts).map(\.number), ["8", "0.6"])
        XCTAssertTrue(StoryFact.shown([StoryFact(.kilometers, 0.04), StoryFact(.minutes, .nan), StoryFact(.stops, -3)]).isEmpty)
        XCTAssertEqual(StoryFact(.kilometers, 2.96).number, "3")
        XCTAssertEqual(StoryFact(.year, 1987).number, "1987")
    }
    func testNoStopsNoRouteLine() {
        XCTAssertNil(StoryFrontText.route(stops: 0, minutes: 9))
        XCTAssertEqual(StoryFrontText.route(stops: 3, minutes: nil)?.zh, "本章要走 3 站")
        XCTAssertEqual(StoryFrontText.route(stops: 3, minutes: 9)?.zh, "本章要走 3 站 · 约 9 分钟")
        XCTAssertEqual(StoryFrontText.gateKicker(2, stops: 0).zh, "第二章")
        XCTAssertEqual(StoryFrontText.headingKicker(2, topic: " ").zh, "第二章")
        XCTAssertTrue(StoryGateBrush.sealText(topic: "", chapter: "").isEmpty)
        XCTAssertNil(StoryPyramid.image(1, in: []))
    }

    func testChapterNumbers() {
        XCTAssertEqual([1, 2, 10, 11, 23].map { StoryFrontText.chapter($0).zh }, ["第一章", "第二章", "第十章", "第 11 章", "第 23 章"])
        XCTAssertEqual(StoryFrontText.gateKicker(1, stops: 1).en, "Chapter 1 · 1 stop")
        XCTAssertEqual(StoryGateBrush.glyphs(11, english: false), ["第", "1", "1", "章"])
        XCTAssertEqual(StoryGateBrush.glyphs(11, english: true), ["11"])
    }

    // 接着上次只在有没走完的局时出现；只有一个最显眼
    func testActions() {
        XCTAssertEqual(StoryFrontAction.list(canResume: false, canGreet: false), [.start])
        XCTAssertEqual(StoryFrontAction.list(canResume: true, canGreet: true), [.resume, .start, .greet])
        XCTAssertEqual(StoryFrontAction.pinned([.resume, .start, .greet], largeType: true), [.resume])
        for pet in Pet.allCases { XCTAssertTrue(StoryFrontText.greet(pet).zh.contains(pet.name)) }
    }

    func testRouteHasAtMostOneNow() {
        XCTAssertEqual(StoryRouteMark.marks(chapter([.done(.none), .arrived, .open]), firstNumber: 4).map(\.state), [.done, .now, .ahead])
        XCTAssertEqual(StoryRouteMark.marks(chapter([.done(.none), .arrived, .open]), firstNumber: 4).map(\.number), [4, 5, 6])
        XCTAssertEqual(StoryRouteMark.marks(chapter([.locked("先走完上一章"), .open])).map(\.state), [.ahead, .now], "到不了的站不占「现在」")
        XCTAssertEqual(StoryRouteMark.marks(chapter([.done(.none)])).map(\.state), [.done])
    }

    func testNudgeComesBackEveryFiveSeconds() {
        XCTAssertEqual(StoryFrontNudge.wait(round: 0), 0.9)
        for round in 1...4 { XCTAssertEqual(StoryFrontNudge.wait(round: round) + StoryFrontNudge.length, 5, accuracy: 1e-9) }
    }

    func testCurveIsMonotonic() {
        let values = (0...50).map { StoryHeadingMove.curve.at(Double($0) / 50) }
        XCTAssertEqual(values.first, 0); XCTAssertEqual(values.last, 1)
        XCTAssertTrue(zip(values, values.dropFirst()).allSatisfy { $0 <= $1 })
    }

    // 三角锥每章只转一面
    func testPyramidTurnsOneFacePerChapter() {
        XCTAssertEqual(StoryPyramid.rotation(chapterIndex: 0, progress: 0), StoryPyramid.rotation(chapterIndex: 0, progress: 1))
        for index in 1...12 {
            let turn = StoryPyramid.turn(chapterIndex: index)
            XCTAssertEqual(turn.to - turn.from, 120)
            XCTAssertEqual(turn.from, StoryPyramid.turn(chapterIndex: index - 1).to)
            let front = StoryPyramid().faces(rotation: turn.to).last!
            XCTAssertEqual(front.slot, index % 3); XCTAssertTrue(front.visible); XCTAssertEqual(front.shade, 0, accuracy: 1e-9)
            XCTAssertEqual(StoryPyramid.slots(chapterIndex: index).first { $0.slot == front.slot }?.chapter, index)
            XCTAssertEqual(Set(StoryPyramid.slots(chapterIndex: index).map(\.slot)).count, 3)
            let steps = (0...40).map { StoryPyramid.rotation(chapterIndex: index, progress: Double($0) / 40) }
            XCTAssertTrue(zip(steps, steps.dropFirst()).allSatisfy { $0 <= $1 })
        }
    }

    // 四种封面的时间表单调且能跳过
    func testTimelines() {
        for look in Look.allCases {
            for index in [0, 1, 11] {
                for glyphs in 1...5 {
                    let line = StoryGateTimeline(look: look, chapterIndex: index, glyphs: glyphs)
                    XCTAssertTrue(zip(line.beats, line.beats.dropFirst()).allSatisfy { $0.start < $1.start && $0.end < $1.end })
                    XCTAssertGreaterThan(line.caption, line.beats[0].start)
                    XCTAssertGreaterThanOrEqual(line.end + 1e-9, line.caption + 1.3)
                    let clocks = stride(from: -1.0, through: line.end + 2, by: 0.05).map { line.clock(elapsed: $0, skipped: false) }
                    XCTAssertTrue(zip(clocks, clocks.dropFirst()).allSatisfy { $0 <= $1 })
                    XCTAssertEqual(line.clock(elapsed: 0, skipped: true), line.end)
                    XCTAssertTrue(line.beats.allSatisfy { $0.progress(line.end) == 1 })
                }
            }
        }
        XCTAssertEqual(StoryGateTimeline(look: .paper, chapterIndex: 1, glyphs: 3).caption, 2.76, accuracy: 1e-9)
        XCTAssertEqual(StoryGateTimeline(look: .cyber, chapterIndex: 1, glyphs: 2).caption, 1.73, accuracy: 1e-9)
        XCTAssertEqual(StoryGateTimeline(look: .stardust, chapterIndex: 1, glyphs: 1).caption, 0.64, accuracy: 1e-9)
        for look in Look.allCases {
            let line = StoryGateTimeline(look: look, chapterIndex: 0, glyphs: 1)
            XCTAssertGreaterThanOrEqual(line.openAt, line.end, "画没演完不走"); XCTAssertGreaterThanOrEqual(line.openAt - line.caption, 1.6)
        }
    }

    // 375 到 440 宽、最大字号：画不出界
    func testArtStaysInside() {
        for width in widths {
            for height in [560.0, 760, 860] {
                for large in [false, true] {
                    let layout = StoryGateLayout(width: width, height: height, largeType: large), w = layout.stageWidth, h = layout.stageHeight
                    XCTAssertGreaterThan(layout.captionHeight, height * 0.4)
                    XCTAssertLessThanOrEqual(layout.stageTop + h + layout.captionHeight, height)
                    let cone = StoryPyramid(edge: layout.pyramidEdge), left = (w - cone.edge) / 2, top = (h - cone.drawnHeight) / 2
                    for degrees in stride(from: 0.0, to: 360, by: 5) {
                        let faces = cone.faces(rotation: degrees)
                        XCTAssertTrue((1...2).contains(faces.filter(\.visible).count))
                        for face in faces where face.visible { for p in face.corners {
                            XCTAssertTrue((0...w).contains(left + p.x)); XCTAssertTrue((0...h).contains(top + p.y), "\(top + p.y) / \(h)")
                        } }
                    }
                    for number in [2, 11, 100] {
                        let dots = StoryGateDots(number: number, width: w, height: h), half = dots.cell / 2
                        for p in dots.ghost + dots.lit.map(\.home) {
                            XCTAssertTrue(p.x >= half - 0.01 && p.x <= w - half + 0.01 && p.y >= half - 0.01 && p.y <= h - half + 0.01)
                        }
                        let count = StoryGateBrush.glyphs(number, english: false).count
                        let brush = StoryGateBrush.layout(count: count, hasSeal: true, width: w, height: h)
                        XCTAssertGreaterThanOrEqual(brush.origins[0].x, 0); XCTAssertGreaterThanOrEqual(brush.origins[0].y, 0)
                        XCTAssertLessThanOrEqual(brush.origins.last!.y + brush.glyph, h)
                        XCTAssertLessThanOrEqual(brush.sealOrigin.x + brush.seal, w); XCTAssertLessThanOrEqual(brush.sealOrigin.y + brush.seal, h)
                    }
                }
            }
            XCTAssertLessThanOrEqual(width / StoryFrontLayout.coverAspect, 330)
        }
        XCTAssertGreaterThanOrEqual(StoryFrontLayout.actionHeight, StoryFrontLayout.hit)
    }

    func testDotsLandOnTheNumber() {
        XCTAssertEqual(StoryGateDots.digits(2), [0, 2]); XCTAssertEqual(StoryGateDots.digits(100), [1, 0, 0])
        for number in 1...30 {
            let dots = StoryGateDots(number: number, width: 330, height: 320), line = StoryGateTimeline(look: .cyber, chapterIndex: number - 1, glyphs: 2)
            XCTAssertEqual(dots.lit.count + dots.ghost.count, 70)
            for dot in dots.lit { XCTAssertEqual(dot.position(line.beats[0].end), dot.home); XCTAssertEqual(dot.alpha(line.beats[0].end), 1) }
        }
    }

    func testFogWipesEverythingByTheEnd() {
        let counts = stride(from: 0.0, through: 1, by: 0.1).map { StoryGateFog.wiped(width: 120, height: 180, progress: $0).count }
        XCTAssertEqual(counts.first, 0); XCTAssertEqual(counts.last, 21 * 31)
        XCTAssertTrue(zip(counts, counts.dropFirst()).allSatisfy { $0 <= $1 })
        XCTAssertEqual(StoryGateFog.opacity(clear: 1), 0.5)
    }

    // 星尘绕着中心转，不散掉；同样的时刻永远是同样的画面；到点就停。
    func testDustStaysAroundAndStops() {
        var dust = StoryGateDust(chapterIndex: 1), again = dust
        let first = dust.motes.map(\.x)
        dust.advance(to: 1); dust.advance(to: dust.pull); again.advance(to: again.pull)
        XCTAssertNotEqual(dust.motes.map(\.x), first)
        XCTAssertEqual(dust.motes.map(\.x), again.motes.map(\.x))
        dust.advance(to: 100)
        XCTAssertEqual(dust.time, dust.end, accuracy: StoryGateDust.step * 2)
        XCTAssertTrue(dust.motes.allSatisfy { hypot($0.x - 195, $0.y - 337.6) < 700 })
        XCTAssertLessThan(StoryGateDust(chapterIndex: 0).pull, dust.pull)
    }

    func testSeal() {
        XCTAssertEqual(StoryGateBrush.sealText(topic: "最后一件失物", chapter: ""), ["最", "后", "一", "件"])
        let cells = StoryGateBrush.sealCells(4)
        XCTAssertGreaterThan(cells[0].x, cells[2].x); XCTAssertLessThan(cells[0].y, cells[1].y)
        XCTAssertEqual(StoryGateBrush.press(1).scale, 1, accuracy: 1e-9); XCTAssertEqual(StoryGateBrush.press(0).opacity, 0)
        XCTAssertEqual(StoryGateBrush.sealShape().edge.count, 40)
    }

    func testBackdropIsSteady() {
        XCTAssertEqual(StoryFrontMark.scatter(40, seed: 3), StoryFrontMark.scatter(40, seed: 3))
        for mark in StoryFrontMark.scatter(40, seed: 3) { XCTAssertTrue((0..<1).contains(mark.fallen(321, speed: 1.1))) }
        XCTAssertEqual(StoryFrontWeather(.blue), .snow)
    }

    /// 章封面：二十种配色，底下的图哪怕最不利的一粒，章名、「第几章 · 几站」、简介都有 4.5；压的那层从头一行字上面起一直到底，往上化开不留边。
    func testGateWordsStandOutOnAnyPicture() {
        for look in Look.allCases { for palette in Palette.allCases {
            let skin = Skin.of(look, palette), veil = StoryGateVeil(skin), tag = "\(look) \(palette)"
            XCTAssertLessThan(veil.amount, 1, tag)
            for word in StoryGateVeil.words(skin) { for dot in [RGBA(0x000000), RGBA(0x808080), RGBA(0xffffff), skin.ground] + skin.sky {
                XCTAssertGreaterThanOrEqual(StoryGateVeil.contrast(of: word, on: dot, veil.color, veil.amount), 4.5, tag)
            } }
            XCTAssertEqual(veil.stops().first ?? 1, 0, accuracy: 1e-9); XCTAssertEqual(veil.stops().last ?? 0, veil.amount, accuracy: 1e-9)
        } }
        for (width, height) in [(320.0, 568.0), (375, 667), (390, 763), (430, 839)] {
            let layout = StoryGateLayout(width: width, height: height, largeType: false), top = height - layout.captionHeight - StoryGateLayout.bottom, veil = StoryGateVeil(.of(.cyber, .standard))
            for y in stride(from: top, through: height, by: 4) { XCTAssertEqual(veil.opacity(at: y, top: top), veil.amount, accuracy: 1e-9, "\(width) 字这一块压足") }
            XCTAssertEqual(veil.opacity(at: top - StoryGateVeil.gap - StoryGateVeil.fade, top: top), 0, "\(width) 上面的画不动")
        }
    }
}
