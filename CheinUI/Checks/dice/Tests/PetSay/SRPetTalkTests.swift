import XCTest
@testable import L22StoryRun

/// 宠物的话不被切。同一套规则的 node 版在 node/PetSay.mjs，那边连题里的气泡一起跑。
final class SRPetTalkTests: XCTestCase {
    private let screens: [(width: Double, height: Double)] = [(360, 780), (390, 844), (407, 880), (430, 932)]
    /// 系统字体标准和最大：正文那两档放大几倍。
    private let types: [(callout: Double, sub: Double)] = [(1, 1), (51.0 / 16, 49.0 / 15)]
    /// 真的字体会差一点，放宽 4% 再查一遍。
    private let rulers: [(String) -> Double] = [SRWrap.width, { SRWrap.width($0) * 1.04 }]
    private let long = "我刚才在抽屉最里面看见一张旧车票，上面的字都快磨没了，你帮我认认，是不是那天的？"

    private func spoken(_ pet: DGPet) -> [String] {
        let w = SRPetVisit.Words(), duel = DGRollKind.allCases.map { SRDuelLines.make(kind: $0, pet: pet, need: 11) }
        var all = SRPetModeLines.all.map { $0.replacingOccurrences(of: "{object}", with: "老式留声机").replacingOccurrences(of: "{verb}", with: "把它修好").replacingOccurrences(of: "{m}", with: "1280") }
        all += SRPetTopic.allCases.flatMap(SRPetTouchTalk.lines) + w.ok + w.again + w.bad + [SRPetVisit.Words.last, SRPetVisit.Words.hint]
        all += duel.flatMap { [$0.say, $0.edge, $0.wait, $0.ask, $0.again, $0.give, $0.keep, $0.none, $0.fooled(12), $0.share(12)] }
        all += SRPetPlayWay.allCases.flatMap { [$0.open, $0.none, $0.more ?? ""] }
        all += ["没心了，也走不动了。摇一摇，撞回来！", "按住屏幕，来回晃！", "没送到。点一下，再试一次。", "砸到我了！要不要看看写的什么？", "给阿蓬的，拿着。", long]
        return Set(all.filter { !$0.isEmpty }.map { SRPetWords.line($0, pet: pet) }).sorted()
    }
    private func bare(_ text: String) -> String { text.filter { !$0.isWhitespace } }

    /// 五只的每一句、四种宽、两种字号，都查一遍。规则不收主题，四套算出来是同一个框，这里不重复算；node 版四套都跑。
    private func each(_ run: (_ line: String, _ screen: (width: Double, height: Double), _ type: (callout: Double, sub: Double), _ ruler: (String) -> Double, _ tag: String) -> Void) {
        let lines = Set(DGPet.allCases.flatMap(spoken)).sorted()
        for screen in screens { for type in types { for ruler in rulers { for line in lines { run(line, screen, type, ruler, "\(screen.width) \(type.callout) \(line)") } } } }
    }
    private func check(_ parts: [[String]], _ line: String, letter: Double, widest: Double, ruler: (String) -> Double, _ tag: String) {
        XCTAssertEqual(bare(parts.flatMap { $0 }.joined()), bare(line), "字不改 " + tag); XCTAssertGreaterThanOrEqual(letter, 13)
        for lines in parts {
            XCTAssertLessThanOrEqual(lines.count, 4, tag); if !line.contains("…") { XCTAssertFalse(lines.joined().contains("…"), tag) }
            for row in lines { XCTAssertLessThanOrEqual(ruler(row) * letter, widest + 0.02 * letter, tag) }
        }
    }

    func testFloatingBubble() {
        each { line, screen, type, ruler, tag in
            let say = SRPetPlace.say(width: screen.width, height: screen.height), letter = SRPetTalk.letter(say.letter, grown: type.callout), widest = SRPetTalk.widest(screen: screen.width, side: say.side)
            let parts = SRPetTalk.parts(line, letter: letter, most: min(widest, say.most * type.callout), widest: widest - 1, measure: ruler)
            check(parts, line, letter: letter, widest: widest, ruler: ruler, tag)
            for lines in parts {
                let box = SRPetTalk.box(lines, letter: letter, line: say.line * type.callout, side: say.side, above: say.above, measure: ruler)
                for x in [0, screen.width * 0.29, screen.width] { for y in [150.0, 460] {
                    let at = SRPetPlace.bubble(head: (x, y), width: box.width, height: box.height, screen: screen.width, top: 118, shift: 0, gap: 10)
                    XCTAssertGreaterThanOrEqual(at.x - box.width / 2, 13.9, tag); XCTAssertLessThanOrEqual(at.x + box.width / 2, screen.width - 13.9, tag)
                    XCTAssertGreaterThanOrEqual(at.y - box.height / 2, 117.9, tag); XCTAssertLessThanOrEqual(at.y + box.height / 2, screen.height - 216, "碰到底下的按钮 " + tag)
                } }
            }
        }
    }
    func testCornerAndLowAndChat() {
        each { line, screen, type, ruler, tag in
            let corner = SRPetTalk.letter(16, grown: type.callout), wide = screen.width - 70
            check(SRPetTalk.parts(line, letter: corner, most: min(wide, 164 * type.callout), widest: wide - 1, measure: ruler), line, letter: corner, widest: wide, ruler: ruler, tag)

            let low = SRPetTalk.letter(15, grown: type.sub), room = screen.width - 66
            let parts = SRPetTalk.parts(line, letter: low, most: room, widest: room - 1, comfy: .infinity, measure: ruler)
            check(parts, line, letter: low, widest: room, ruler: ruler, tag)
            for lines in parts {
                let box = SRPetTalk.box(lines, letter: low, line: low * 1.2, side: 13, above: 6, measure: ruler), bottom = SRPetTalk.lowBottom(height: box.height, floor: 96)
                XCTAssertTrue(bottom + box.height <= 96 - 52 || bottom >= 96, "碰到「继续」 " + tag)
            }

            let rows = SRPetPlayAsk.rows(letter: corner), chat = screen.width - 60
            let said = SRPetTalk.parts(line, letter: corner, most: min(chat, 242 * type.callout), widest: chat - 1, comfy: .infinity, rows: rows, measure: ruler)
            check(said, line, letter: corner, widest: chat, ruler: ruler, tag)
            for lines in said { XCTAssertLessThanOrEqual(Double(lines.count) * corner * 1.3 + 18, 228, tag) }
        }
    }
    /// 四十个字：标准字号一框放下，最大字号拆在标点处，时间够一段一段说完。
    func testTheLongLine() {
        XCTAssertEqual(long.count, 40)
        for screen in screens {
            let widest = SRPetTalk.widest(screen: screen.width, side: 18)
            let one = SRPetTalk.parts(long, letter: 16, most: 234, widest: widest - 1), big = SRPetTalk.parts(long, letter: 51, most: widest, widest: widest - 1)
            XCTAssertEqual(one.count, 1); XCTAssertEqual(SRPetTalk.hold(one), 0); XCTAssertGreaterThan(big.count, 1)
            for part in big.dropLast() { XCTAssertTrue("，。！？".contains(part.last?.last ?? " ")) }
            XCTAssertEqual(SRPetTalk.hold(big), big.reduce(0) { $0 + SRPetTalk.seconds($1) }, accuracy: 1e-9)
        }
    }
    func testClausesKeepTheirMarks() {
        XCTAssertEqual(SRPetTalk.clauses("他说「再来一次！」我说好，11:45 见。"), ["他说「再来一次！」", "我说好，", "11:45 见。"])
        let none = String(repeating: "长", count: 60), parts = SRPetTalk.parts(none, letter: 51, most: 290, widest: 290)
        XCTAssertEqual(parts.flatMap { $0 }.joined(), none); XCTAssertTrue(parts.allSatisfy { $0.count <= 4 })
    }
    /// 快捷话一屏全看得见，最多两行，底下那一排不动。
    func testChipsNeverScroll() {
        let all = SRPetModeAsk.allCases.compactMap { SRPetModeLines.ask[$0] }
        for screen in screens { for type in types { for skip in 0..<3 { for cookie in [0.0, 62] { for part in [0.0, 74] {
            let letter = SRPetTalk.chipLetter(grown: type.sub), widths = all.dropFirst(skip).map { SRWrap.width($0) * letter + 25 }, room = screen.width - 32, slot = room - 62 - cookie - part
            let seats = SRPetTalk.chips(widths, room: room, slot: slot), rows = seats.above + (seats.inside.isEmpty ? [] : [seats.inside])
            XCTAssertEqual(rows.flatMap { $0 }, Array(widths.indices)); XCTAssertLessThanOrEqual(rows.count, 2); XCTAssertGreaterThanOrEqual(letter, 13)
            func wide(_ row: [Int]) -> Double { row.reduce(0) { $0 + widths[$1] } + 8 * Double(max(0, row.count - 1)) }
            for row in seats.above { XCTAssertLessThanOrEqual(wide(row), room + 0.01) }
            XCTAssertLessThanOrEqual(wide(seats.inside), slot + 0.01)
        } } } } }
    }
    func testLeadStaysAboveThirteen() {
        let usual = ["跟我摇骰子", "决定你的点数"]
        for screen in screens { for type in [34.0, 60] {
            let width = screen.width - 48, same = SRPetTalk.lead(usual, width: width, type: type), more = SRPetTalk.lead([long], width: width, type: type)
            XCTAssertEqual(same.lines, usual); XCTAssertEqual(same.size, min(type, 42, width / 6 * 0.98), accuracy: 1e-9)
            XCTAssertEqual(more.lines.joined(), long); XCTAssertGreaterThanOrEqual(more.size, 13); XCTAssertLessThanOrEqual(more.lines.count, 4)
            XCTAssertLessThanOrEqual(Double(more.lines.count) * more.size * SRDuelType.lead, 42 * SRDuelType.lead * 2 + 0.6)
        } }
    }
}
