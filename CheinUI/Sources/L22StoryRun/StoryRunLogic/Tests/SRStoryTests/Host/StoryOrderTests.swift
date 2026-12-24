import Foundation
import SRCore
import SRSamples
import XCTest
@testable import SRStory

/// 业主定的先后，拿真的 `StoryHost`、`StoryEntranceTime` 走一遍，交给 `StoryOrder` 判。
/// 期望在 `CheinUI/Checks/order/cases.json`，一行一格。产品走不出来就让它红，不改期望。
final class StoryOrderTests: XCTestCase {
    private struct Case: Decodable {
        var id: String, look: StoryOrder.Look, scene: String, part: StoryOrder.Part, from: StoryOrder.Screen?, until: StoryOrder.Screen?
        var route: Bool, reduced: Bool, dice: Bool, expect: [StoryOrder.Screen], before: [StoryOrder.Screen]?, logic: String, eyes: String?
        func situation(before: Bool = false) -> StoryOrder.Situation {
            .init(look: look, part: part, from: before ? nil : from, until: before ? until : nil, hasRoute: route, isReduced: reduced, hasDice: dice)
        }
    }
    private struct Record: Decodable { var name: String, `case`: String, before: Bool?, rows: [String], say: [String] }
    private struct Span: Decodable { var length: Double, hold: Double }
    private struct Name: Decodable { var id: String, zh: String }
    private struct Book: Decodable { var names: [Name], entrance: [String: Span], cases: [Case], records: [Record] }

    private func load(file: String = #filePath) throws -> Book {
        var root = URL(fileURLWithPath: file); for _ in 0..<7 { root.deleteLastPathComponent() }
        return try JSONDecoder().decode(Book.self, from: Data(contentsOf: root.appendingPathComponent("Checks/order/cases.json")))
    }

    // MARK: 检查器自己

    func testTheTableAndTheRulesAgree() throws {
        let book = try load()
        XCTAssertEqual(Set(book.cases.map(\.id)).count, book.cases.count)
        XCTAssertEqual(book.names.map(\.id), StoryOrder.Screen.allCases.map(\.rawValue)); XCTAssertEqual(book.names.map(\.zh), StoryOrder.Screen.allCases.map(\.name))
        for one in book.cases {
            for (list, before) in [(one.expect, false), (one.before ?? [], true)] where !list.isEmpty {
                let s = one.situation(before: before)
                XCTAssertEqual(StoryOrder.expected(s), list, one.id)
                XCTAssertEqual(StoryOrder.check(rows(list), s), [], one.id)
            }
        }
    }

    /// 好的过、坏的红，说的话和 check.mjs 一字不差。
    func testEveryRecordIsJudgedTheSameAsInNode() throws {
        let book = try load()
        XCTAssertGreaterThan(book.records.filter { !$0.say.isEmpty }.count, 15)
        for one in book.records {
            let at = try XCTUnwrap(book.cases.first { $0.id == one.case }, one.name), (rows, said) = StoryOrder.read(one.rows.joined(separator: "\n"))
            XCTAssertEqual(said.isEmpty ? StoryOrder.check(rows, at.situation(before: one.before == true)) : said, one.say, one.name)
        }
    }

    private let first = StoryOrder.Situation(look: .stardust, part: .enter)
    private let right: [StoryOrder.Screen] = [.wallet, .entrance, .dice, .points, .fly, .gate, .words, .story]
    private func rows(_ list: [StoryOrder.Screen]) -> [StoryOrder.Row] { list.enumerated().map { .init($0.offset * 1000, $0.element) } }

    func testRightOrderPasses() { XCTAssertEqual(StoryOrder.check(rows(right), first), []) }
    func testOneMissingIsNamed() {
        for screen in right { XCTAssertEqual(StoryOrder.check(rows(right.filter { $0 != screen }), first), ["少了 \(screen.name)"]) }
    }
    func testOneExtraIsNamed() {
        var list = right; list.insert(.flight, at: 2)
        XCTAssertEqual(StoryOrder.check(rows(list), first), ["多了 飞行（第 2000 毫秒）"])
        XCTAssertEqual(StoryOrder.check(rows(right), .init(look: .stardust, part: .enter, hasRoute: false)), ["多了 路线图（第 4000 毫秒）"])
    }
    func testTwoSwappedAreNamed() {
        var list = right; list.swapAt(3, 4)
        XCTAssertEqual(StoryOrder.check(rows(list), first), ["路线图 跑到 点数 前面（第 3000 毫秒）"])
    }
    func testGoingBackIsNamed() {
        var list = right; list.insert(.fly, at: 6)
        XCTAssertEqual(StoryOrder.check(rows(list), first), ["路线图 第二次出现（第 6000 毫秒）"])
    }
    func testEarlyStoryIsNamedWithItsTime() {
        var list = right; list.insert(.story, at: 5)
        XCTAssertEqual(StoryOrder.check(rows(list), first), ["故事页第 5000 毫秒就露了，第一章开场还没放完"])
    }
    func testOnlyTheEntranceMayLieOnTop() {
        func over(_ a: StoryOrder.Screen, _ b: StoryOrder.Screen) -> [String] {
            var all = rows(right)
            if let i = all.firstIndex(where: { $0.screen == b }) { all.insert(.init(all[i].ms, a), at: i) }
            return StoryOrder.check(all, first)
        }
        XCTAssertEqual(over(.entrance, .dice), [])
        XCTAssertEqual(over(.dice, .points), ["第 3000 毫秒 骰子开场、点数 同时露着"])
        XCTAssertEqual(over(.gate, .words), ["第 6000 毫秒 第一章开场、第一章的字 同时露着"])
    }

    // MARK: 走一遍

    /// 纯逻辑看不见的：章名怎么走过去、护照的后六步。画面上录的那份要全。
    private static let unseen: Set<StoryOrder.Screen> = [.words, .passportOpen, .passportFlip, .passportStamp, .passportTurn, .passportDrop, .passportClose]

    /// 一个人拿着手机：能进来、按现在这一屏的按钮、退出。每次换屏都记下来。
    private struct Player {
        var local = LocalRun(), host = StoryHost(), rows: [StoryOrder.Row] = [], ms = 0
        let one: Case, span: Span
        /// 第一章的开场看完过。主机存在本机，退出再进还在。
        var hasOpened = false
        /// 路线图、结局、走过的路线看完过没有。也存在本机。
        var seen = StoryHost.Seen()
        /// 每个按钮按两下。
        var isTwice = false
        /// 走着走着切到后台再回来。
        var isAway = false
        /// 头十秒没有网。
        var isOffline = false

        init(_ one: Case, _ span: Span) { self.one = one; self.span = span }

        func chapters() -> [StoryChapter] {
            let now = local.run.road.over ? 9 : local.run.road.now
            return StoryWeave.chapters(StorySample.chapters(pet: .peng, road: .hidden) { $0 < now ? .done(.none) : $0 == now ? .open : .locked("") }, run: local.run)
        }
        /// 照 `StoryRunView` 画的那样，这一步屏上是哪一屏。飞行从票夹进来是空的，不算。
        var screen: StoryOrder.Screen? {
            switch host.stage {
            case .flight: nil
            case .opening: local.run.phase == .start ? .dice : .points
            case .route: .fly
            case .gate: .gate
            case .story: host.cover == .roll(.end) ? .lastRoll : .story
            case .ending: .ending
            case .road: .walked
            case .passport: .passportIn
            case .card: .card
            }
        }
        mutating func note() { if let screen, rows.last?.screen != screen { rows.append(.init(ms, screen)) } }

        private mutating func land(_ snapshot: RunSnapshot?) {
            host.hasRoute = one.route
            host.landed(snapshot, chapters: snapshot == nil ? [] : chapters(), finished: false, hasOpened: hasOpened, seen: seen)
        }

        /// 从票夹点进来，到进场走完。
        mutating func enter() {
            seen = host.seen; host = StoryHost()
            rows.append(.init(ms, .wallet)); ms += 100
            rows.append(.init(ms, .entrance))
            var time = StoryEntranceTime(length: span.length, hold: span.hold), frame = 0, wasShown = false
            let start = ms, ready = isOffline ? 600 : 30
            while !time.isDone, frame < 5000 {
                if frame == ready { for _ in 0..<(isTwice ? 2 : 1) { land(.on(local.run)) } } else if frame < ready, isOffline { land(nil) }
                // 后台待了十分钟，回来只当过了一帧
                time.pass(isAway && frame == 60 ? 600 : 1 / 60, canReveal: host.stage != .flight)
                if isAway, frame == 60 { host.changed(local.run) }
                frame += 1; ms = start + Int(Double(frame) * 1000 / 60)
                if host.stage == .flight { XCTAssertLessThanOrEqual(time.ms, max(span.hold, 0), "\(one.id)：底下没备好，进场不能再往下露") }
                // 过了 hold 底下那一屏就露出来了，进场还盖在上面
                let isShown = time.ms > span.hold
                if isShown, !wasShown, !time.isDone, let screen { rows.append(.init(ms, .entrance)); rows.append(.init(ms, screen)) }
                wasShown = isShown
            }
            XCTAssertTrue(time.isDone, "\(one.id)：进场没走完"); ms += 1
            note()
        }

        /// 按现在这一屏的按钮。点两下的是同一个按钮，第二下时屏已经换了。
        /// 返回 false：没有按钮了。
        mutating func press(_ split: RunStats? = nil) throws -> Bool {
            guard let now = screen, now != .story else { return false }
            if now == .passportIn { ms += 1000; rows.append(.init(ms, .wallet)); return false }
            for _ in 0..<(isTwice ? 2 : 1) {
                ms += 1000
                switch now {
                case .dice: try local.step(.start(pet: .peng)) { 14 }
                case .points:
                    if let split = split ?? local.run.suggest { try local.step(.points(split)) { 0 } }
                    host.opened(local.run)
                case .fly: host.routeSeen()
                case .gate: hasOpened = true; host.gateOpened(); host.changed(local.run)
                case .lastRoll:
                    try local.step(.roll(.end)) { 20 }
                    if local.run.phase == .ask { try local.step(.accept(.end)) { 0 } }
                    host.closed(local.run)
                case .ending: host.endingRead()
                case .walked: host.roadSeen()
                default: XCTFail("\(one.id)：\(now.name) 不该停在这里")
                }
                note()
                if isAway { ms += 1000; host.changed(local.run); note() }
            }
            return true
        }
        /// 一直按到那一屏；不给就按到底。
        mutating func go(to stop: StoryOrder.Screen? = nil) throws {
            var left = 20
            while left > 0, stop == nil || screen != stop { left -= 1; if try !press() { return } }
            XCTAssertGreaterThan(left, 0, "\(one.id)：按了二十下还没到头")
        }
        /// 退出，这一段收好；下一段从头记。
        mutating func leave() -> [StoryOrder.Row] {
            let past = rows + [.init(ms + 1000, .wallet)]
            rows = []; ms = 0
            return past
        }

        /// 八站都走完，最后一掷刚盖上来，从这里开始记。
        mutating func walkToTheLastRoll() throws {
            try local.step(.start(pet: .peng)) { 14 }
            let split = try XCTUnwrap(local.run.suggest)
            try local.step(.points(split)) { 0 }
            for stop in 1...8 {
                try local.arrive(stop: stop, kind: "choice", clean: true)
                while !local.run.zero.isEmpty { let seq = local.run.heals.hp + local.run.heals.sta; try local.step(.heal(what: "all", seq: seq)) { 0 } }
                guard stop == 3 else { continue }
                try local.step(.roll(.mid)) { 19 }
                if local.run.phase == .ask { try local.step(.accept(.mid)) { 0 } }
            }
            XCTAssertEqual(local.run.rollable, .end)
            hasOpened = true; host = StoryHost(); land(.on(local.run))
            for _ in 0..<(isTwice ? 2 : 1) { host.next(local.run, chapters: chapters(), finished: false) }
            XCTAssertEqual(host.cover, .roll(.end), one.id)
            rows = []; note()
        }
    }

    /// 四套各一格。
    private func each(_ scene: String, _ body: (inout Player) throws -> Void) throws {
        let book = try load(), all = book.cases.filter { $0.id == "\($0.look.rawValue)-\(scene)" }
        XCTAssertEqual(all.map(\.look).sorted { $0.rawValue < $1.rawValue }, StoryOrder.Look.allCases.sorted { $0.rawValue < $1.rawValue }, scene)
        for one in all {
            XCTAssertEqual(one.logic, "walk", one.id)
            var player = Player(one, try XCTUnwrap(book.entrance[one.reduced ? "reduced" : one.look.rawValue]))
            try body(&player)
            judge(player.rows, one)
        }
    }
    private func judge(_ rows: [StoryOrder.Row], _ one: Case, before: Bool = false) {
        let said = StoryOrder.check(rows, one.situation(before: before), unseen: Self.unseen)
        XCTAssertEqual(said, [], "\(one.id) \(one.scene)\(before ? "，退出以前" : "")：\(rows.map { "\($0.ms) \($0.screen.rawValue)" }.joined(separator: " → "))")
    }

    // MARK: 进游戏

    func testFirst() throws { try each("first") { $0.enter(); try $0.go() } }
    func testOffline() throws { try each("offline") { $0.isOffline = true; $0.enter(); try $0.go() } }
    func testBackground() throws { try each("background") { $0.isAway = true; $0.enter(); try $0.go() } }
    func testTwice() throws { try each("twice") { $0.isTwice = true; $0.enter(); try $0.go() } }
    func testReduced() throws { try each("reduced") { $0.enter(); try $0.go() } }
    func testNoRoute() throws { try each("no-route") { $0.enter(); try $0.go() } }

    /// 回到分点那一屏，不重掷，分法留着。
    func testPointsBack() throws {
        let suite = "order.\(UUID().uuidString)", defaults = try XCTUnwrap(UserDefaults(suiteName: suite)); defer { defaults.removePersistentDomain(forName: suite) }
        try each("points-back") { p in
            p.enter(); try p.go(to: .points)
            let rolled = p.local.run.start, scope = try XCTUnwrap(StoryPlaceScope(account: p.one.id, run: "1")), kept = try XCTUnwrap(p.local.run.suggest)
            StorySplitDefaults(defaults).save(kept, scope)
            judge(p.leave(), p.one, before: true)
            p.enter()
            XCTAssertEqual(p.screen, .points, p.one.id); XCTAssertEqual(p.local.run.start, rolled, "\(p.one.id)：重掷了")
            let split = StorySplitDefaults(defaults).load(scope); XCTAssertEqual(split, kept, "\(p.one.id)：分法没留住")
            _ = try p.press(split); XCTAssertEqual(p.local.run.stat, kept, p.one.id)
            try p.go()
            XCTAssertEqual(p.local.run.start, rolled, "\(p.one.id)：重掷了")
        }
    }
    func testDepartBack() throws { try each("depart-back") { try back(&$0, at: .fly) } }
    /// 看完路线图、停在第一章开场退出：路线图看过了，再进不重放。
    func testGateBack() throws { try each("gate-back") { try back(&$0, at: .gate) } }
    private func back(_ p: inout Player, at stop: StoryOrder.Screen) throws {
        p.enter(); try p.go(to: stop); judge(p.leave(), p.one, before: true)
        p.enter(); try p.go()
    }

    // MARK: 结尾

    func testEndRoute() throws { try each("end-route") { try $0.walkToTheLastRoll(); try $0.go() } }
    func testEndNoRoute() throws { try each("end-no-route") { try $0.walkToTheLastRoll(); try $0.go() } }
    func testEndTwice() throws { try each("end-twice") { $0.isTwice = true; try $0.walkToTheLastRoll(); try $0.go() } }
    /// 结局、走过的路线都看过了，再进接着护照。
    func testEndPassportBack() throws {
        try each("end-passport-back") { p in
            try p.walkToTheLastRoll(); try p.go(to: .passportIn); judge(p.leave(), p.one, before: true)
            p.enter(); try p.go()
        }
    }

    // MARK: 走不到的，要在画面上看

    /// 一格一条，跳过时说清楚为什么走不到、看什么。
    private func eyes(_ id: String) throws {
        let one = try XCTUnwrap(load().cases.first { $0.id == id }, id)
        XCTAssertEqual(one.logic, "eyes", id)
        let look = try XCTUnwrap(one.eyes, id)
        throw XCTSkip("\(id) \(one.scene)：\(look)")
    }
    func testEyesWordsStardust() throws { try eyes("stardust-eyes-words") }
    func testEyesWordsPaper() throws { try eyes("paper-eyes-words") }
    func testEyesWordsSurvival() throws { try eyes("survival-eyes-words") }
    func testEyesWordsCyber() throws { try eyes("cyber-eyes-words") }
    func testEyesStartTwiceStardust() throws { try eyes("stardust-eyes-start-twice") }
    func testEyesStartTwicePaper() throws { try eyes("paper-eyes-start-twice") }
    func testEyesStartTwiceSurvival() throws { try eyes("survival-eyes-start-twice") }
    func testEyesStartTwiceCyber() throws { try eyes("cyber-eyes-start-twice") }
    func testEyesPassportStardust() throws { try eyes("stardust-eyes-passport") }
    func testEyesPassportPaper() throws { try eyes("paper-eyes-passport") }
    func testEyesPassportSurvival() throws { try eyes("survival-eyes-passport") }
    func testEyesPassportCyber() throws { try eyes("cyber-eyes-passport") }
    func testEyesHomeTwiceStardust() throws { try eyes("stardust-eyes-home-twice") }
    func testEyesHomeTwicePaper() throws { try eyes("paper-eyes-home-twice") }
    func testEyesHomeTwiceSurvival() throws { try eyes("survival-eyes-home-twice") }
    func testEyesHomeTwiceCyber() throws { try eyes("cyber-eyes-home-twice") }
    func testEyesNoDiceStardust() throws { try eyes("stardust-no-dice") }
    func testEyesNoDicePaper() throws { try eyes("paper-no-dice") }
    func testEyesNoDiceSurvival() throws { try eyes("survival-no-dice") }
    func testEyesNoDiceCyber() throws { try eyes("cyber-no-dice") }
}
