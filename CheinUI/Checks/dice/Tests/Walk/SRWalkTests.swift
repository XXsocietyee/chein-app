import XCTest
@testable import L22StoryRun

/// 宠物模式和回故事那几处，照小程序手机上测出来的逐条钉住。
final class SRWalkTests: XCTestCase {
    private let leg = SRPetModeLeg(hasGame: true, object: "radio", part: "knob", game: "turn", metersLeft: 300, metersTotal: 300)

    // MARK: 饼干

    func testFarAwayItWalksBackToEat() {
        let home = DGGround(distance: 11, x: 0), far = DGGround(distance: 40, x: 9)
        var m = SRPetModeMachine(leg: leg), s = SRPetModeSnack()
        _ = m.send(.open); XCTAssertEqual(m.cookies, 3)
        XCTAssertEqual(m.send(.feed), [.eat]); XCTAssertEqual(m.cookies, 2, "点下去数字就变")
        XCTAssertFalse(s.fed(at: far, home: home, atMouth: false, isInHand: false), "先走回来"); XCTAssertEqual(s.owed, 1)
        XCTAssertTrue(s.arrived()); XCTAssertEqual(s.owed, 0); XCTAssertFalse(s.arrived(), "只吃一块")
    }
    func testNearOrAtItsMouthItEatsRightAway() {
        let home = DGGround(distance: 11, x: 0)
        var s = SRPetModeSnack()
        XCTAssertTrue(s.fed(at: DGGround(distance: 12, x: 0.5), home: home, atMouth: false, isInHand: false))
        XCTAssertTrue(s.fed(at: DGGround(distance: 40, x: 9), home: home, atMouth: true, isInHand: false), "递到嘴边")
        XCTAssertFalse(s.fed(at: home, home: home, atMouth: false, isInHand: true), "拎在手里：放下来再吃"); XCTAssertEqual(s.owed, 1)
        XCTAssertFalse(s.fed(at: home, home: home, atMouth: false, isInHand: false), "前一块还没吃，排着"); XCTAssertEqual(s.owed, 2)
        XCTAssertTrue(s.arrived()); XCTAssertTrue(s.arrived()); XCTAssertFalse(s.arrived())
    }

    // MARK: 捡到东西

    func testFindingThePartIsToldOnce() {
        var m = SRPetModeMachine(leg: leg), digs = 0
        for e in [SRPetModeEvent.open, .distance(160), .distance(150), .distance(90), .distance(120), .tapPet, .distance(60), .distance(40), .tapPet, .close, .open, .distance(30)] { digs += m.send(e).filter { $0 == .dig }.count }
        XCTAssertEqual(digs, 1, "收下以后再进来也不再提")
    }

    // MARK: 底下那排问话

    func testChipsStayInsideTheScreen() {
        let all = SRPetModeAsk.allCases.compactMap { SRPetModeLines.ask[$0] }
        for width in [320.0, 375, 390, 430] { for grown in [1, 49.0 / 15] { for cookie in [0.0, 62] { for part in [0.0, 74] {
            let widths = all.map { SRWrap.width($0) * SRPetTalk.chipLetter(grown: grown) * 1.04 + SRPetTalk.chipSide * 2 + 1 }, room = width - 32, slot = room - 62 - cookie - part
            let seats = SRPetTalk.chips(widths, room: room, slot: slot)
            XCTAssertEqual((seats.above + [seats.inside]).flatMap { $0 }, Array(widths.indices), "一句不少")
            func wide(_ r: [Int]) -> Double { r.reduce(0) { $0 + widths[$1] } + SRPetTalk.chipGap * Double(max(0, r.count - 1)) }
            for row in seats.above { XCTAssertLessThanOrEqual(wide(row), room + 0.01, "\(width) \(grown)") }
            if !seats.inside.isEmpty { XCTAssertLessThanOrEqual(wide(seats.inside), slot + 0.01, "\(width) \(grown)") }
        } } } }
    }

    // MARK: 查源码写法

    private func read(_ path: String) throws -> String {
        guard let root = ProcessInfo.processInfo.environment["DICE_SRC"] else { throw XCTSkip("要从 check.sh 跑") }
        return try String(contentsOfFile: root + "/" + path, encoding: .utf8)
    }
    /// 圆圈画在话的下面一层，不盖字；故事页里宠物那一面没有齿轮，也就不会从那里换成故事页。
    func testRingsAreUnderTheWordsAndTheGearIsNotWired() throws {
        let view = try read("Pet/Mode/SRPetModeView.swift")
        let ring = try XCTUnwrap(view.range(of: "world: scene.world, isFront: true)")), words = try XCTUnwrap(view.range(of: "SRPetModeSpeech(scene: scene, world: scene.world)"))
        XCTAssertLessThan(ring.lowerBound, words.lowerBound)
        for file in ["Host/StoryHostPet.swift", "Host/StoryRunView.swift"] { XCTAssertFalse(try read(file).contains("onSettings"), file) }
    }
    /// 顶上那几样收起来只改透明，位置一直占着，回来时不会先在左再到右；城市的方形切角和别的圆，一直是同一个形状。
    func testTheBarOnlyFades() throws {
        let bar = try read("Story/Bar/StoryBarView.swift"), at = try XCTUnwrap(bar.range(of: "struct StoryBarAway")), body = bar[at.lowerBound...].prefix(260)
        XCTAssertTrue(body.contains("opacity(isAway ? 0 : 1)")); XCTAssertFalse(body.contains("offset")); XCTAssertFalse(body.contains("if isAway"))
        XCTAssertEqual(bar.components(separatedBy: ".modifier(StoryBarAway(isAway: asked))").count, 3)
        let host = try read("Host/StoryRunView.swift")
        XCTAssertTrue(host.contains("isUncovering: Bool { isAsking && (isReturning || veil == .none) }"), "按了就一起回来，不等成品飞到")
        XCTAssertTrue(host.contains("if knock.ready(), host.cover == nil { visitPet() }"))
    }
    /// 图上的渐隐用系统渐变，没有一条条色块叠出来的。
    func testFadesUseSystemGradients() throws {
        for file in ["Story/Text/StoryImageView.swift", "Story/Stop/StoryStopCard.swift", "Story/Front/StoryChapterGate.swift"] {
            let text = try read(file)
            XCTAssertTrue(text.contains("LinearGradient") || text.contains(".linearGradient("), file); XCTAssertFalse(text.contains("stride(from: 0, to: size.height"), file)
        }
    }
}
