import L22StoryRun
import CheinDesign
import CheinRoute
import Foundation
import SRCore
import SRStory
import SwiftUI
import XCTest
@testable import L19Games

/// 真的在玩时，菜单和卡片拿到什么、哪几行出现、按了以后怎么办。
@MainActor
final class StoryToolsHostTests: XCTestCase {
    private let scope = L19PlayScope.topic(7)

    private func station(_ id: Int, _ name: String, passed: String = "", done: Bool = false, chapter: Int? = nil) -> L19PlayStation {
        L19PlayStation(id: id, name: name, address: "", story: "", passed: passed, done: done, locked: false, lockReason: nil, chapterID: chapter)
    }

    private func play(pet: String? = "douya") -> L19PlayRead {
        let stations = [station(91, "失物柜台", passed: " 旧收音机 ", done: true, chapter: 31), station(85, "登记簿", passed: "先别看", chapter: 32), station(99, "阁楼")]
        let chapters = [L19PlayChapter(id: 31, number: 1, title: "一", text: nil, pictureURL: "https://example.com/1.jpg", narration: nil, open: true),
                        L19PlayChapter(id: 32, number: 2, title: "二", text: nil, pictureURL: "https://example.com/2.jpg", narration: nil, open: false)]
        return L19PlayRead(scope: scope, title: "最后一件失物", summary: "", mode: .story, availability: .active, stations: stations, doneCount: 1,
                           activityID: nil, chapters: chapters, pet: pet)
    }

    // MARK: 拼出来的那份

    func testReadUsesOnlyWhatThePlayHas() {
        let read = L19StoryToolsPlan.read(play(), key: "k")
        XCTAssertEqual(read.scope, "k")
        XCTAssertEqual(read.topic, "最后一件失物")
        XCTAssertEqual(read.stops.map(\.id), [1, 2, 3], "站序从 1 数，不是服务器编号")
        XCTAssertEqual(read.stops.map(\.chapterID), ["31", "32", ""])
        XCTAssertEqual(read.stops.map(\.pass), ["旧收音机", nil, nil], "没做完的站不带过关的话")
        XCTAssertEqual(read.covers, ["31": URL(string: "https://example.com/1.jpg")!], "没开的章没有图")
        XCTAssertEqual(read.chapterID, "32")
        XCTAssertEqual(read.pet, .douya)
        XCTAssertTrue(read.stops.allSatisfy { $0.photo == nil && $0.hints == nil && $0.score == nil && $0.answer == nil && !$0.claimed })
        XCTAssertNil(read.run); XCTAssertNil(read.bag); XCTAssertNil(read.seconds); XCTAssertNil(read.ending); XCTAssertNil(read.you)
        XCTAssertTrue(read.people.isEmpty && read.settings.isEmpty && read.medals.isEmpty && read.past.isEmpty && read.clues.isEmpty)
        XCTAssertEqual(L19StoryToolsPlan.read(play(pet: "不认识"), key: "k").pet, .peng)
    }

    func testRowsWithoutHostDataNeverClaimZero() {
        let read = L19StoryToolsPlan.read(play(), key: "k")
        XCTAssertEqual(L19StoryToolsPlan.rows(read, hosted: false), [.clues, .rewards])
        XCTAssertEqual(L19StoryToolsPlan.note(.clues, read)?.zh, "1 条")
        XCTAssertEqual(L19StoryToolsPlan.note(.rewards, read)?.zh, "1 / 3")
    }

    func testRowsWithHostDataFollowTheWebOrder() {
        var read = L19StoryToolsPlan.read(play(), key: "k")
        read.stops[1].hints = []
        read.bag = StoryThemeBag()
        read.people = [StoryToolsPerson(id: "a", name: "船长")]
        read.settings = [StoryToolsSetting(.motion, isOn: true), StoryToolsSetting(.voice, isOn: false)]
        XCTAssertEqual(L19StoryToolsPlan.rows(read, hosted: true), [.cast, .hints, .clues, .evidence, .rewards, .bag, .record, .settings])
        XCTAssertEqual(L19StoryToolsPlan.note(.hints, read)?.zh, "登记簿")
        XCTAssertEqual(L19StoryToolsPlan.note(.settings, read)?.zh, "动态效果 · 语音")
        read.stops[1].hints = nil
        XCTAssertFalse(L19StoryToolsPlan.rows(read, hosted: true).contains(.hints), "没读到提示记录，不说「还没用」")
        XCTAssertFalse(L19StoryToolsPlan.shows(.recap, read, hosted: true))
        read.ending = "物归原主"
        XCTAssertTrue(L19StoryToolsPlan.shows(.recap, read, hosted: true))
    }

    func testOnlyTheSixCardsAndTheMenuAreReplaced() {
        let cards: [L19Sheet: StoryToolsKind] = [.bag: .bag, .cast: .cast, .hints: .hints, .clues: .clues, .record: .record, .evidence: .evidence]
        for (sheet, kind) in cards { XCTAssertEqual(L19StoryToolsPlan.place(of: sheet), .card(kind)) }
        XCTAssertEqual(L19StoryToolsPlan.place(of: .tools), .menu)
        XCTAssertEqual(L19StoryToolsPlan.place(of: .freeMenu), .menu)
        for sheet in [L19Sheet.share, .stop, .qr, .guide, .chapters, .peers, .music, .item, .broadcast, .teamPos, .board, .station] {
            XCTAssertNil(L19StoryToolsPlan.place(of: sheet))
        }
    }

    /// 网页量到的：有小字的行 68.4，没有的 48.3（后面各加一条 1 的线），单独一块 67.5。
    func testMenuRowHeights() {
        XCTAssertEqual(L19StoryMenuFace.row(note: true), 68.4, accuracy: 0.05)
        XCTAssertEqual(L19StoryMenuFace.row(note: false), 48.3, accuracy: 0.1)
        XCTAssertEqual(L19StoryMenuFace.pill, 67.5, accuracy: 0.05)
    }

    // MARK: 读和写

    func testDefaultsAreEmptyAndCannot() async {
        let bare = BareHost(), desk = L19StoryToolsDesk()
        guard case .empty = await bare.l19StoryTools(scope: scope) else { return XCTFail("默认应当是 .empty") }
        let reply = await bare.l19StoryToolsAct(scope: scope, act: .recover)
        XCTAssertEqual(reply, .unavailable)
        await desk.load(play(), from: bare)
        XCTAssertFalse(desk.hosted)
        XCTAssertEqual(desk.keeper.phase, .ready)
        XCTAssertEqual(desk.keeper.read?.topic, "最后一件失物")
        let said = await desk.send(.recover, play(), to: bare)
        XCTAssertEqual(said, .said(L19StoryMenuCopy.cannot))
    }

    func testHostDataWinsAndFailureKeepsTheLastOne() async {
        let host = ToolsHost(), desk = L19StoryToolsDesk(), key = L19StoryToolsPlan.key(account: "a", scope: scope)
        host.next = .failed(message: "")
        await desk.load(play(), from: host)
        XCTAssertEqual(desk.phase(key), .failed)
        XCTAssertNil(desk.read(key), "第一次就没读到：不拿拼的顶上")
        host.next = .loaded(StoryToolsRead(scope: "主机自己的写法", topic: "主机的", stops: []))
        await desk.load(play(), from: host)
        XCTAssertTrue(desk.hosted)
        XCTAssertEqual(desk.read(key)?.topic, "主机的")
        host.next = .failed(message: "")
        await desk.load(play(), from: host)
        XCTAssertEqual(desk.phase(key), .failed)
        XCTAssertEqual(desk.read(key)?.topic, "主机的")
    }

    func testAnotherAccountNeverSeesTheOldOne() async {
        let host = ToolsHost(), desk = L19StoryToolsDesk()
        host.next = .loaded(StoryToolsRead(scope: "", topic: "主机的", stops: []))
        await desk.load(play(), from: host)
        let other = L19StoryToolsPlan.key(account: "b", scope: scope)
        XCTAssertNil(desk.read(other))
        XCTAssertEqual(desk.phase(other), .loading)
        XCTAssertNotEqual(L19StoryToolsPlan.key(account: "a", scope: .topic(7)), L19StoryToolsPlan.key(account: "a", scope: .activity(7)))
    }

    func testActs() async {
        let host = ToolsHost(), desk = L19StoryToolsDesk(), key = L19StoryToolsPlan.key(account: "a", scope: scope)
        host.next = .loaded(StoryToolsRead(scope: "", topic: "旧的", stops: []))
        await desk.load(play(), from: host)
        host.reply = .done(StoryToolsRead(scope: "", topic: "新的", stops: []))
        let done = await desk.send(.use(.theme("tea")), play(), to: host)
        XCTAssertEqual(done, .done)
        XCTAssertEqual(desk.read(key)?.topic, "新的")
        XCTAssertNil(desk.busy)
        host.reply = .refused("背包满了")
        let refused = await desk.send(.take(.theme("tea")), play(), to: host)
        XCTAssertEqual(refused, .said(CheinCopy(zh: "背包满了", en: "背包满了")))
        let reads = host.reads
        host.reply = .unknown
        let unknown = await desk.send(.drop(.theme("tea")), play(), to: host)
        XCTAssertEqual(unknown, .said(L19StoryMenuCopy.noReply))
        XCTAssertEqual(host.reads, reads + 1, "不知道结果就重读，不再发一次")
        XCTAssertEqual(host.acts, [.use(.theme("tea")), .take(.theme("tea")), .drop(.theme("tea"))])
        _ = await desk.send(.reload, play(), to: host)
        XCTAssertEqual(host.reads, reads + 2)
        XCTAssertEqual(host.acts.count, 3, "重读不当成动作发出去")
    }
}

@MainActor
private final class BareHost: L19GamesData {
    var l19SignedIn: Bool { true }
    func l19Play(scope: L19PlayScope) async -> CheinLoad<L19PlayRead> { .empty }
    func l19Arrive(scope: L19PlayScope, stationID: Int) async -> L19CommandOutcome { .unavailable(.notOpen) }
    func l19Answer(scope: L19PlayScope, stationID: Int, answer: String) async -> L19CommandOutcome { .unavailable(.notOpen) }
    func l19Scan(scope: L19PlayScope, stationID: Int, code: String) async -> L19CommandOutcome { .unavailable(.notOpen) }
    func l19Scanner(onCode: @escaping (String) -> Void) -> AnyView? { nil }
}

@MainActor
private final class ToolsHost: L19GamesData {
    var next: CheinLoad<StoryToolsRead> = .empty
    var reply: L19StoryToolsReply = .unavailable
    var reads = 0
    var acts: [StoryToolsAct] = []

    var l19SignedIn: Bool { true }
    var l19AccountKey: String? { "a" }
    func l19Play(scope: L19PlayScope) async -> CheinLoad<L19PlayRead> { .empty }
    func l19Arrive(scope: L19PlayScope, stationID: Int) async -> L19CommandOutcome { .unavailable(.notOpen) }
    func l19Answer(scope: L19PlayScope, stationID: Int, answer: String) async -> L19CommandOutcome { .unavailable(.notOpen) }
    func l19Scan(scope: L19PlayScope, stationID: Int, code: String) async -> L19CommandOutcome { .unavailable(.notOpen) }
    func l19Scanner(onCode: @escaping (String) -> Void) -> AnyView? { nil }
    func l19StoryTools(scope: L19PlayScope) async -> CheinLoad<StoryToolsRead> { reads += 1; return next }
    func l19StoryToolsAct(scope: L19PlayScope, act: StoryToolsAct) async -> L19StoryToolsReply { acts.append(act); return reply }
}
