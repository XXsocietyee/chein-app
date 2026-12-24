import Foundation
import SRCore
import SRSamples
import XCTest
@testable import L22StoryRun

/// 从主题配置里的 petStops 一路走到开玩：服务器的回应 → 解析 → 交给宠物模式 → 收下零件 → 开玩。
/// 哪一环漏接，玩家就只看得到宠物和一块空地。和小程序的 playrun-pet-games.test.js 是同一张表。
final class SRPetLegTests: XCTestCase {
    private typealias Config = [String: JSONValue]
    private static let talk: JSONValue = .object(["open": .string("里面好像有人。"), "more": .string("还有吗？"), "items": .array([
        .object(["q": .string("你是谁"), "say": .string("我替人看门的。"), "back": .array([.object(["t": .string("辛苦了"), "say": .string("头一回有人这么说。")])])]),
        .object(["q": .string("看见谁了"), "say": .string("走得很慢的一个人。")]),
    ])])
    private let stops: [String: Config] = [
        "turn": ["thing": .string("gramo"), "part": .string("crank")], "code": ["thing": .string("telegraph"), "part": .string("knob")], "strike": ["thing": .string("clock"), "part": .string("hand")],
        "catch": ["thing": .string("rail"), "part": .string("rope"), "count": .number(7)], "hide": ["thing": .string("portico"), "part": .string("wing")], "toss": ["thing": .string("mailbox"), "part": .string("stamp"), "count": .number(7)],
        "hop": ["word": .string("剪刀"), "part": .string("coin")], "fit": ["thing": .string("safe"), "part": .string("key")], "pose": ["thing": .string("camera"), "part": .string("lens")],
        "light": ["thing": .string("sign")], "watch": ["thing": .string("tree")], "dice": ["word": .string("灯")], "d20": ["thing": .string("safe"), "dc": .number(8)], "ask": ["thing": .string("radio"), "ask": talk],
    ]

    /// 编成服务器发下来的那份字，再照 App 的读法读回来。
    private func run(_ stop: Config?, deeds: [Int] = []) throws -> RunState {
        var config = LocalRun.Config(); config.petPaper = "card"; config.petStops = [stop == nil ? 2 : 1: .object(stop ?? ["thing": .string("gate")])]
        var state = LocalRun(config).run; state.deeds = deeds
        return try JSONDecoder().decode(RunState.self, from: JSONEncoder().encode(state))
    }
    private func stage(_ play: String, meters: Int? = nil, deeds: [Int] = []) throws -> (stop: SRPetModeStop, machine: SRPetModeMachine) {
        var config = try XCTUnwrap(stops[play]); config["play"] = .string(play)
        let run = try run(config, deeds: deeds), stop = StoryHostPetLeg.stop(run, left: meters, total: meters), done = run.deeds.contains(stop.number)
        return (stop, SRPetModeMachine(leg: stop.leg, hasPart: done, isDone: done))
    }

    func testTheTableIsEveryGameTheServerCanName() {
        XCTAssertEqual(Set(stops.keys), Set(SRPetModeGame.allCases.filter { !$0.isKit }.map(\.rawValue))); XCTAssertEqual(stops.count, 14)
    }

    func testEveryGameIsPlayableFromTheServerReply() throws {
        for play in stops.keys.sorted() {
            var (stop, m) = try stage(play)
            let needsPart = stop.leg.part != nil, game = try XCTUnwrap(SRPetModeGame(rawValue: play), play)
            XCTAssertEqual(m.send(.open), [.enter, .cheer, .say(.here)] + (needsPart ? [.dig] : []), play)
            XCTAssertNotNil(stop.objectName, "\(play)：立着的东西没有名字")
            if needsPart { XCTAssertNotNil(stop.part, play); XCTAssertEqual(m.send(.tapPet), [.takePart], play) }
            XCTAssertTrue(m.canStart && m.hasPart, "\(play)：没有能点的零件")
            XCTAssertTrue(SRPetModeAsk.open(m.leg).contains(.ahead), "\(play)：到了以后快捷回复没了")
            XCTAssertEqual(m.send(.pick), [.startGame(game)], play)
            if game == .ask { XCTAssertNotNil(stop.talk) } else {
                let round = try XCTUnwrap(SRPetModeRounds.make(stop, camera: DGCamera(width: 393, height: 852), level: 0, seed: 7), "\(play)：开不出来")
                XCTAssertNotNil(round.base, play)
            }
            XCTAssertEqual(m.send(.gameSolved), [.say(.done), .sendDeed], play)
            XCTAssertEqual(stop.carry, .card, play)
        }
    }

    func testSettingsReachTheGame() throws {
        XCTAssertEqual(try stage("catch").stop.count, 7); XCTAssertEqual(try stage("toss").stop.count, 7); XCTAssertEqual(try stage("d20").stop.need, 8)
        XCTAssertEqual(try stage("hop").stop.objectName, "剪刀"); XCTAssertEqual(try stage("dice").stop.objectName, "灯")
    }

    /// 「问」：作者的话一句句问完，催的那句只说一次，编号就是第几句。
    func testTalkComesFromTheAuthor() throws {
        let person = try XCTUnwrap(stage("ask").stop.talk)
        var a = SRPetPlayAsk(person)
        XCTAssertEqual(person.name, "收音机"); XCTAssertEqual(a.begin(), "里面好像有人。"); XCTAssertEqual(a.questions.map(\.id), ["0", "1"])
        XCTAssertNotNil(a.ask("0")); XCTAssertEqual(a.answer()?.say, "我替人看门的。"); XCTAssertEqual(a.replies.map(\.text), ["辛苦了"])
        XCTAssertNotNil(a.reply(0)); XCTAssertEqual(a.answer()?.say, "头一回有人这么说。")
        XCTAssertNotNil(a.ask("1")); XCTAssertEqual(a.answer()?.nag, "还有吗？"); XCTAssertTrue(a.canFinish); XCTAssertTrue(a.finish())
    }

    func testFarAwayStillWalksAndDoneStopsStayDone() throws {
        var far = try stage("turn", meters: 300).machine
        XCTAssertEqual(far.send(.open), [.enter, .say(.hello)]); XCTAssertFalse(far.isArrived)
        var done = try stage("turn", deeds: [1]).machine
        XCTAssertEqual(done.send(.open), [.enter, .cheer, .say(.here)], "做成过的不再刨"); XCTAssertTrue(done.isDone)
    }

    /// 没给米数也能玩，但整趟只告诉服务器一件事：赢了，一次。出去就是回到刚才读的那一行。
    func testPlayingWithoutMetersOnlySendsTheDeed() throws {
        var m = try stage("turn").machine, all: [SRPetModeEffect] = []
        m.readingAnchor = "第三段"
        for event in [SRPetModeEvent.open, .pick, .gameSolved, .pick, .gameSolved, .close] { all += m.send(event) }
        XCTAssertEqual(all.filter { $0 == .sendDeed }.count, 1); XCTAssertEqual(all.last, .restoreReading("第三段"))
    }

    /// 这一站没配：有宠物、有快捷回复，没有零件，也不说到了。
    func testAnEmptyStopOnlyKeepsCompany() throws {
        let run = try run(nil), stop = StoryHostPetLeg.stop(run, left: nil, total: nil)
        XCTAssertEqual(run.leg, .empty)
        var m = SRPetModeMachine(leg: stop.leg)
        XCTAssertEqual(m.send(.open), [.enter, .say(.hello)]); XCTAssertFalse(m.canStart); XCTAssertEqual(SRPetModeAsk.open(m.leg), [.spin, .who, .tired])
    }
}
