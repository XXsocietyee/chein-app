import XCTest
@testable import L22StoryRun

/// 宠物气泡的料。同一套数的 node 版在 node/PetBubble.mjs，那边还和网页的 css 逐项对。
final class SRPetBubbleToneTests: XCTestCase {
    private struct Ref: Decodable { var top: String, low: String, ink: String, number: String, mineBack: String, mineInk: String, mineRim: String }
    private struct All: Decodable { var stardust: Ref, paper: Ref, survival: Ref, cyber: Ref }

    func testSameColorsAsTheWeb() throws {
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../ref/bubble.json")
        let ref = try JSONDecoder().decode(All.self, from: Data(contentsOf: file))
        for (look, want) in [(DGLook.stardust, ref.stardust), (.paper, ref.paper), (.survival, ref.survival), (.cyber, ref.cyber)] {
            let tone = SRPetBubbleTone.of(look)
            for (mine, web) in [(tone.top, want.top), (tone.low, want.low), (tone.ink, want.ink), (tone.number, want.number), (tone.mineBack, want.mineBack), (tone.mineInk, want.mineInk), (tone.mineRim, want.mineRim)] {
                XCTAssertEqual(mine, SRGroundRGB(hex: web), "\(look) \(web)")
            }
        }
    }

    /// 四套 × 每种配色 × 浅深：料是实的，字底下只会是 surfaces 里那几种颜色；换了配色还要和后面分得开。
    func testReadableEverywhere() {
        for look in DGLook.allCases {
            let tone = SRPetBubbleTone.of(look)
            XCTAssertFalse(tone.isPlain)
            for isActive in [false, true] {
                for back in tone.surfaces(isActive: isActive) {
                    XCTAssertGreaterThanOrEqual(tone.ink.contrast(with: back), 4.5, "\(look) 字 \(back.hex)")
                    XCTAssertGreaterThanOrEqual(tone.number.contrast(with: back), 4.5, "\(look) 数字 \(back.hex)")
                }
            }
            XCTAssertGreaterThanOrEqual(tone.mineInk.contrast(with: tone.mineBack), 4.5, "\(look) 玩家那边")
            var grounds = DGPalette.allCases.map { SRGroundTone.make(look: look, palette: $0) }
            grounds += [SRGroundTone.make(look: look, base: "#f4f0e6", ink: "#1f1c18"), .make(look: look, base: "#0e0e0f", ink: "#f2f2f0")]
            for ground in grounds { for behind in [ground.sky, ground.ground].map({ SRGroundRGB(hex: $0) }) {
                XCTAssertGreaterThanOrEqual(max(tone.rim.over(tone.low).contrast(with: behind), tone.low.contrast(with: behind)), 2, "\(look) 在 \(behind.hex) 前")
            } }
        }
    }

    func testCutsNumbers() {
        func numbers(_ words: String) -> [String] { SRPetBubbleTone.cut(words).filter(\.isNumber).map(\.text) }
        XCTAssertEqual(numbers("掷到 11"), ["11"]); XCTAssertEqual(numbers("12 比 11"), ["12", "11"]); XCTAssertEqual(numbers("3 点"), ["3"]); XCTAssertEqual(numbers("没有数字"), [])
        XCTAssertEqual(numbers("还有 1.5 公里。"), ["1.5"]); XCTAssertEqual(numbers("3."), ["3"])
        XCTAssertEqual(SRPetBubbleTone.cut("掷到 11"), [.init(text: "掷到 ", isNumber: false), .init(text: "11", isNumber: true)])
        for words in ["", "7", "掷到 11", "12 比 11", "3 点", "没有数字", "第一行 3\n第二行 45！", "1.2.3"] { XCTAssertEqual(SRPetBubbleTone.cut(words).map(\.text).joined(), words) }
    }

    /// 没开掷骰：白底、#111 的字、没有边没有光。
    func testPlainIsTheOldLook() {
        let tone = SRPetBubbleTone.plain
        XCTAssertTrue(tone.isPlain); XCTAssertEqual(tone.top, .white); XCTAssertEqual(tone.low, .white); XCTAssertEqual(tone.ink.hex, "#111111"); XCTAssertEqual(tone.number, tone.ink)
        for isActive in [false, true] { XCTAssertTrue(tone.rings(isActive: isActive).isEmpty); XCTAssertTrue(tone.casts(isActive: isActive).isEmpty); XCTAssertNil(tone.shine(isActive: isActive)) }
    }

    /// 能点的换亮边；城市换黄灯。
    func testActiveEdge() {
        for look in DGLook.allCases { let tone = SRPetBubbleTone.of(look); XCTAssertNotEqual(tone.rings(isActive: true), tone.rings(isActive: false), "\(look)") }
        for look in [DGLook.stardust, .paper, .survival] { let tone = SRPetBubbleTone.of(look); XCTAssertEqual(tone.rings(isActive: true).last?.wash.color, tone.number) }
        XCTAssertEqual(SRPetBubbleTone.of(.cyber).rings(isActive: true).first?.wash.color.hex, "#c9b800")
        XCTAssertEqual(SRPetBubbleTone.of(.cyber).rings(isActive: false).first?.wash.color.hex, "#1fa6c6")
    }

    /// 毛边：每次一样，不飞出去，多大的框都画得出来，点不多。
    func testEdgeStaysPut() {
        for (w, h) in [(60.0, 30.0), (120, 46), (270, 122), (362, 200)] {
            for corners in [SRPetBubbleCorners(22), SRPetBubbleCorners(topLeft: 18, topRight: 18, bottomRight: 5, bottomLeft: 18), SRPetBubbleCorners(0)] {
                let ring = SRPetBubbleEdge.ring(width: w, height: h, corners: corners, inset: 0, seed: 11, wobble: 1.15, step: 4)
                XCTAssertEqual(ring, SRPetBubbleEdge.ring(width: w, height: h, corners: corners, inset: 0, seed: 11, wobble: 1.15, step: 4))
                XCTAssertGreaterThan(ring.count, 20); XCTAssertLessThan(ring.count, 400)
                for p in ring { XCTAssertTrue(p.x >= -1.2 && p.x <= w + 1.2 && p.y >= -1.2 && p.y <= h + 1.2, "\(w) \(p)") }
                for chip in SRPetBubbleEdge.chips(ring.count, seed: 11) { XCTAssertTrue(chip.lowerBound >= 0 && chip.upperBound < ring.count) }
            }
            for one in SRPetBubbleEdge.fibres(width: w, height: h) + SRPetBubbleEdge.scratches(width: w, height: h) { for p in [one.from, one.to] { XCTAssertTrue(p.x >= 4 && p.x <= w - 4 && p.y >= 4 && p.y <= h - 4) } }
        }
        XCTAssertTrue(SRPetBubbleEdge.ring(width: 2, height: 2, corners: .init(22), inset: 1, seed: 1, wobble: 1, step: 4).isEmpty)
    }

    /// 白底只在 SRPetBubbleSkin 里有；没开掷骰的那一页没有人去换料。源码在哪由 check.sh 告诉。
    func testNoOtherWhiteBubbles() throws {
        guard let root = ProcessInfo.processInfo.environment["DICE_SRC"] else { throw XCTSkip("要从 check.sh 跑") }
        func read(_ path: String) throws -> String { try String(contentsOfFile: root + "/" + path, encoding: .utf8) }
        for file in ["Pet/Body/SRPetController.swift", "Pet/Body/SRPetVisitView.swift", "Pet/Mode/SRPetModeView.swift", "Pet/Mode/SRPetModeCornerView.swift", "Pet/Play/SRPetPlayView.swift", "Heal/SRHealView.swift", "Questions/Shell/QZPetSay.swift", "Story/Front/StoryGreetCard.swift"] {
            let text = try read(file)
            for bad in [".fill(.white)", "background(.white", "bubbleFill"] { XCTAssertFalse(text.contains(bad), "\(file) \(bad)") }
        }
        XCTAssertTrue(try read("Pet/Body/SRPetBubbleSkin.swift").contains("static let defaultValue = SRPetBubbleTone.plain"))
        for file in ["L19QuestionPage.swift", "L19LivePlay.swift"] { XCTAssertFalse(try read("../L19Games/" + file).contains("petBubbles("), file) }
        XCTAssertTrue(try read("../L19Games/L19StoryRunHost.swift").contains(".petBubbles(look)"))
    }
}
